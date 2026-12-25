import 'package:dartssh2/dartssh2.dart';
import 'package:file_selector/file_selector.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../design/page_parts.dart';
import '../files/local_files.dart';
import '../files/remote_file_ops.dart';
import '../files/remote_text_document.dart';
import '../files/sftp_transfers.dart';
import '../l10n/generated/app_localizations.dart';
import '../settings/app_settings.dart';
import '../ssh/connections.dart';
import '../workspace/session_info.dart';
import 'connection_sheets.dart';
import 'file_sheets.dart';
import 'remote_image_preview_page.dart';
import 'remote_text_editor_page.dart';

String fileSize(BuildContext context, num bytes) {
  const units = ['B', 'KiB', 'MiB', 'GiB', 'TiB'];
  var unit = 0;
  var value = bytes.toDouble();
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  final format = NumberFormat.decimalPattern(
    Localizations.localeOf(context).toString(),
  )..maximumFractionDigits = unit == 0 ? 0 : 1;
  return '${format.format(value)} ${units[unit]}';
}

String fileFailureText(BuildContext context, FileFailure failure) {
  final s = AppLocalizations.of(context);
  return switch (failure) {
    FileFailure.permission => s.filePermissionDenied,
    FileFailure.missing => s.fileMissing,
    FileFailure.unsupported => s.fileUnsupported,
    FileFailure.changed => s.fileChanged,
    FileFailure.conflict => s.fileConflict,
    FileFailure.io => s.fileOperationFailed,
  };
}

FileTransfer? visibleTransfer(Iterable<FileTransfer> tasks) =>
    tasks.where((t) => t.active).firstOrNull ??
    tasks.where((t) => t.state != TransferState.complete).firstOrNull ??
    tasks.lastOrNull;

Future<void> confirmDisconnect(
  BuildContext context,
  SshConnections connections,
  SftpTransfers? transfers,
  SshConnection connection,
  AppSettings settings,
) => showDesignSheet<void>(
  context,
  palette: settings.palette,
  builder: (ctx) => DisconnectSheet(
    name: connection.host.name,
    connectionId: connection.id,
    terminals: connections.sessions
        .where((s) => s.connection == connection)
        .map((s) => s.connection.host.name)
        .toList(),
    directories: connections.directories
        .where((s) => s.connection == connection)
        .map((s) => s.path)
        .toList(),
    transfers: [
      ...?transfers?.tasks
          .where((t) => t.connection == connection && t.active)
          .map((t) => t.name),
      for (final session in connections.sessions)
        if (session.connection == connection)
          if (session.fileTransfer case final transfer? when transfer.active)
            transfer.name ??
                (transfer.upload
                    ? AppLocalizations.of(ctx).upload
                    : AppLocalizations.of(ctx).download),
    ],
    tunnels: connection.tunnels
        .where((instance) => instance.active)
        .map((instance) => instance.rule.label)
        .toList(),
    palette: settings.palette,
    transparency: settings.transparency,
    onDisconnect: () {
      Navigator.pop(ctx);
      connections.disconnect(connection);
    },
  ),
);

class FileActions {
  const FileActions(
    this.context,
    this.settings,
    this.transfers,
    this.localFiles,
  );
  final BuildContext context;
  final AppSettings settings;
  final SftpTransfers transfers;
  final LocalFiles localFiles;

  void report(Object error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          fileFailureText(
            context,
            error is FileFailure ? error : fileFailure(error),
          ),
        ),
      ),
    );
  }

  Future<void> upload(SftpSession session) async {
    LocalUpload? imported;
    try {
      final selected = await openFile();
      if (selected == null || !context.mounted) return;
      final directory = session.path;
      final client = session.client;
      if (client == null) return;
      final name = localFiles.safeName(selected.name);
      bool sameDirectory() =>
          context.mounted &&
          session.client == client &&
          session.path == directory;
      var changed = false;
      while (sameDirectory()) {
        final target = await transfers.inspectUploadTarget(
          session,
          p.posix.join(directory, name),
        );
        if (!sameDirectory()) return;
        final needsAnswer = changed || target.attributes != null;
        final choice = needsAnswer
            ? await _confirmTarget(target, name, changed: changed)
            : null;
        if (!sameDirectory() || (needsAnswer && choice == null)) return;
        imported ??= await localFiles.importUpload(selected);
        if (!sameDirectory()) return;
        try {
          await transfers.upload(
            session,
            imported,
            approvedTarget: choice == FileConflictChoice.overwrite
                ? target
                : null,
            keepBoth: choice == FileConflictChoice.keepBoth,
          );
          imported = null;
          return;
        } on FileFailure catch (error) {
          if (error != FileFailure.conflict) rethrow;
          // Never transfer a new remote version under the previous answer.
          changed = true;
        }
      }
    } catch (error) {
      report(error);
    } finally {
      if (imported != null) await localFiles.removeUpload(imported);
    }
  }

  Future<FileConflictChoice?> _confirmTarget(
    UploadTarget target,
    String name, {
    required bool changed,
  }) => showDesignSheet<FileConflictChoice>(
    context,
    palette: settings.palette,
    builder: (ctx) => _targetSheet(
      ctx,
      target,
      name,
      changed: changed,
      allowKeepBoth: true,
      onChoose: (choice) => Navigator.pop(ctx, choice),
    ),
  );

  Widget _targetSheet(
    BuildContext ctx,
    UploadTarget target,
    String name, {
    required bool changed,
    required bool allowKeepBoth,
    required ValueChanged<FileConflictChoice?> onChoose,
  }) => FileConflictSheet(
    name: name,
    size: target.attributes == null
        ? null
        : fileSize(ctx, target.attributes!.size ?? 0),
    targetChanged: changed,
    canConfirm: target.canConfirm,
    allowKeepBoth: allowKeepBoth,
    palette: settings.palette,
    transparency: settings.transparency,
    onChoose: onChoose,
  );

  Future<void> retryTransfer(FileTransfer task) async {
    try {
      if (!task.needsConfirmation) {
        await transfers.restart(task);
        return;
      }
      final inspection = transfers.inspectConflict(task);
      final approval = await showDesignSheet<UploadTarget>(
        context,
        palette: settings.palette,
        builder: (sheet) => FutureBuilder<UploadTarget>(
          future: inspection,
          builder: (ctx, snapshot) {
            if (snapshot.data case final target?) {
              return _targetSheet(
                ctx,
                target,
                task.name,
                changed: true,
                allowKeepBoth: false,
                onChoose: (choice) => Navigator.pop(
                  sheet,
                  choice == FileConflictChoice.overwrite ? target : null,
                ),
              );
            }
            final s = AppLocalizations.of(ctx), palette = settings.palette;
            final error = snapshot.error;
            return SheetFrame(
              palette: palette,
              transparency: settings.transparency,
              children: [
                sheetTitle(s.reconfirmUpload, palette, badge: task.name),
                if (error == null)
                  const Center(child: CircularProgressIndicator())
                else
                  sheetNote(
                    fileFailureText(
                      ctx,
                      error is FileFailure ? error : fileFailure(error),
                    ),
                    palette,
                  ),
                ActionButton(
                  label: error == null ? s.cancel : s.close,
                  palette: palette,
                  onPressed: () => Navigator.pop(sheet),
                ),
              ],
            );
          },
        ),
      );
      if (approval != null && context.mounted) {
        await transfers.confirmUpload(task, approval);
      }
    } catch (error) {
      report(error);
    }
  }

  Future<void> createDirectory(
    SftpSession session,
    Future<void> Function() onRefresh,
  ) async {
    final client = session.client;
    if (client == null) return;
    final s = AppLocalizations.of(context);
    final name = await _promptEntryName(title: s.newFolder);
    if (name == null || !context.mounted) return;
    try {
      await RemoteFileOpsService(SftpRemoteFileOpsBackend(client))
          .createDirectory(session.path, name);
      if (context.mounted) await onRefresh();
    } catch (error) {
      report(error);
    }
  }

  Future<void> createFile(
    SftpSession session,
    Future<void> Function() onRefresh,
  ) async {
    final client = session.client;
    if (client == null) return;
    final s = AppLocalizations.of(context);
    final name = await _promptEntryName(title: s.newFile);
    if (name == null || !context.mounted) return;
    try {
      await RemoteFileOpsService(SftpRemoteFileOpsBackend(client))
          .createEmptyFile(session.path, name);
      if (context.mounted) await onRefresh();
    } catch (error) {
      report(error);
    }
  }

  Future<void> manageEntry(
    SftpSession session,
    SftpName raw,
    RemoteEntry entry,
    Future<void> Function() onRefresh,
  ) async {
    final client = session.client;
    if (client == null) return;
    final palette = settings.palette;
    final action = await showDesignSheet<String>(
      context,
      palette: palette,
      builder: (ctx) {
        final s = AppLocalizations.of(ctx);
        return SheetFrame(
          palette: palette,
          transparency: settings.transparency,
          children: [
            sheetTitle(entry.name, palette, badge: entry.permissions),
            if (!entry.directory && !entry.symbolicLink) ...[
              ActionButton(
                label: s.download,
                palette: palette,
                onPressed: () => Navigator.pop(ctx, 'download'),
              ),
              const SizedBox(height: 8),
            ],
            ActionButton(
              label: s.rename,
              palette: palette,
              onPressed: () => Navigator.pop(ctx, 'rename'),
            ),
            const SizedBox(height: 8),
            ActionButton(
              label: s.filePermissions,
              palette: palette,
              onPressed: () => Navigator.pop(ctx, 'chmod'),
            ),
            const SizedBox(height: 8),
            ActionButton(
              label: s.delete,
              palette: palette,
              danger: true,
              onPressed: () => Navigator.pop(ctx, 'delete'),
            ),
          ],
        );
      },
    );
    if (action == null || !context.mounted) return;
    final fullPath = p.posix.join(session.path, entry.name);
    final ops = RemoteFileOpsService(SftpRemoteFileOpsBackend(client));
    try {
      switch (action) {
        case 'download':
          await download(session, fullPath, entry.name);
        case 'rename':
          final s = AppLocalizations.of(context);
          final next = await _promptEntryName(
            title: s.rename,
            initial: entry.name,
          );
          if (next == null || next == entry.name || !context.mounted) return;
          await ops.renameEntry(session.path, entry.name, next);
          if (context.mounted) await onRefresh();
        case 'chmod':
          final currentMode = raw.attr.mode?.value;
          final mode = await _promptPermissions(
            entry.name,
            initial: currentMode == null
                ? '0644'
                : RemoteFileOpsService.formatOctalMode(currentMode),
          );
          if (mode == null || !context.mounted) return;
          await ops.chmod(fullPath, mode);
          if (context.mounted) await onRefresh();
        case 'delete':
          final confirmed = await _confirmDelete(
            entry.name,
            isDirectory: entry.directory && !entry.symbolicLink,
          );
          if (!confirmed || !context.mounted) return;
          await ops.deleteEntry(
            fullPath,
            isDirectory: entry.directory,
            isSymbolicLink: entry.symbolicLink,
          );
          if (context.mounted) await onRefresh();
      }
    } catch (error) {
      report(error);
    }
  }

  Future<String?> _promptEntryName({
    required String title,
    String initial = '',
  }) {
    final controller = TextEditingController(text: initial);
    final p = settings.palette;
    return showDesignSheet<String>(
      context,
      palette: p,
      builder: (ctx) {
        String? error;
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final s = AppLocalizations.of(ctx);
            return SheetFrame(
              palette: p,
              transparency: settings.transparency,
              children: [
                sheetTitle(title, p),
                InlineField(
                  controller: controller,
                  label: title,
                  hint: title,
                  palette: p,
                  align: TextAlign.start,
                  onChanged: (_) {
                    if (error != null) setSheetState(() => error = null);
                  },
                ),
                if (error != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    error!,
                    style: TextStyle(fontSize: 12, color: p.colors['danger']),
                  ),
                ],
                const SizedBox(height: 12),
                sheetActions([
                  ActionButton(
                    label: s.cancel,
                    palette: p,
                    onPressed: () => Navigator.pop(ctx),
                  ),
                  ActionButton(
                    label: s.save,
                    palette: p,
                    primary: true,
                    onPressed: () {
                      final value = controller.text.trim();
                      if (!RemoteFileOpsService.isValidEntryName(value)) {
                        setSheetState(() => error = s.invalidFileName);
                        return;
                      }
                      Navigator.pop(ctx, value);
                    },
                  ),
                ]),
              ],
            );
          },
        );
      },
    ).whenComplete(controller.dispose);
  }

  Future<int?> _promptPermissions(String name, {required String initial}) {
    final controller = TextEditingController(text: initial);
    final p = settings.palette;
    return showDesignSheet<int>(
      context,
      palette: p,
      builder: (ctx) {
        String? error;
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final s = AppLocalizations.of(ctx);
            return SheetFrame(
              palette: p,
              transparency: settings.transparency,
              children: [
                sheetTitle(s.filePermissions, p, badge: name),
                InlineField(
                  controller: controller,
                  label: s.filePermissions,
                  hint: '0644',
                  palette: p,
                  mono: true,
                  align: TextAlign.start,
                  keyboardType: TextInputType.number,
                  onChanged: (_) {
                    if (error != null) setSheetState(() => error = null);
                  },
                ),
                if (error != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    error!,
                    style: TextStyle(fontSize: 12, color: p.colors['danger']),
                  ),
                ],
                const SizedBox(height: 12),
                sheetActions([
                  ActionButton(
                    label: s.cancel,
                    palette: p,
                    onPressed: () => Navigator.pop(ctx),
                  ),
                  ActionButton(
                    label: s.save,
                    palette: p,
                    primary: true,
                    onPressed: () {
                      final parsed = RemoteFileOpsService.parseOctalMode(
                        controller.text,
                      );
                      if (parsed == null) {
                        setSheetState(() => error = s.invalidPermissions);
                        return;
                      }
                      Navigator.pop(ctx, parsed);
                    },
                  ),
                ]),
              ],
            );
          },
        );
      },
    ).whenComplete(controller.dispose);
  }

  Future<bool> _confirmDelete(String name, {required bool isDirectory}) async {
    final p = settings.palette;
    final confirmed = await showDesignSheet<bool>(
      context,
      palette: p,
      builder: (ctx) {
        final s = AppLocalizations.of(ctx);
        return SheetFrame(
          palette: p,
          transparency: settings.transparency,
          children: [
            sheetTitle(s.delete, p, badge: name),
            sheetNote(
              isDirectory ? s.deleteFolderWarning : s.deleteFileWarning,
              p,
            ),
            const SizedBox(height: 12),
            sheetActions([
              ActionButton(
                label: s.cancel,
                palette: p,
                onPressed: () => Navigator.pop(ctx, false),
              ),
              ActionButton(
                label: s.delete,
                palette: p,
                danger: true,
                onPressed: () => Navigator.pop(ctx, true),
              ),
            ]),
          ],
        );
      },
    );
    return confirmed == true;
  }

  Future<void> download(SftpSession session, String path, String name) async {
    try {
      await transfers.download(session, path, name);
    } catch (error) {
      report(error);
    }
  }

  Future<void> batchDownload(
    SftpSession session,
    List<RemoteEntry> entries,
  ) async {
    for (final entry in entries) {
      if (entry.directory || entry.symbolicLink) continue;
      try {
        await transfers.download(
          session,
          p.posix.join(session.path, entry.name),
          entry.name,
        );
      } catch (error) {
        report(error);
      }
    }
  }

  Future<void> batchDelete(
    SftpSession session,
    List<RemoteEntry> entries,
    Future<void> Function() onRefresh,
  ) async {
    final client = session.client;
    if (client == null || entries.isEmpty) return;
    final palette = settings.palette;
    final confirmed = await showDesignSheet<bool>(
      context,
      palette: palette,
      builder: (ctx) {
        final s = AppLocalizations.of(ctx);
        return SheetFrame(
          palette: palette,
          transparency: settings.transparency,
          children: [
            sheetTitle(
              s.delete,
              palette,
              badge: s.selectedCount(entries.length),
            ),
            sheetNote(s.deleteFolderWarning, palette),
            const SizedBox(height: 12),
            sheetActions([
              ActionButton(
                label: s.cancel,
                palette: palette,
                onPressed: () => Navigator.pop(ctx, false),
              ),
              ActionButton(
                label: s.delete,
                palette: palette,
                danger: true,
                onPressed: () => Navigator.pop(ctx, true),
              ),
            ]),
          ],
        );
      },
    );
    if (confirmed != true || !context.mounted) return;
    final ops = RemoteFileOpsService(SftpRemoteFileOpsBackend(client));
    try {
      for (final entry in entries) {
        await ops.deleteEntry(
          p.posix.join(session.path, entry.name),
          isDirectory: entry.directory,
          isSymbolicLink: entry.symbolicLink,
        );
      }
      if (context.mounted) await onRefresh();
    } catch (error) {
      report(error);
    }
  }

  Future<void> remoteFile(
    SftpSession session,
    String path,
    SftpName entry, {
    SftpFileAttrs? attributes,
  }) async {
    try {
      final sizeBytes = (attributes ?? entry.attr).size ?? 0;
      if (isPreviewableImageName(entry.filename) &&
          sizeBytes > 0 &&
          sizeBytes <= maxRemoteImageBytes &&
          session.client != null) {
        final ops = RemoteFileOpsService(
          SftpRemoteFileOpsBackend(session.client!),
        );
        final bytes = await ops.readImageBytes(path);
        if (!context.mounted) return;
        await Navigator.push<void>(
          context,
          MaterialPageRoute(
            builder: (_) => RemoteImagePreviewPage(
              path: path,
              bytes: bytes,
              sizeLabel: fileSize(context, sizeBytes),
              settings: settings,
              onDownload: () => download(session, path, entry.filename),
            ),
          ),
        );
        return;
      }
      final preview = await transfers.preview(session, path);
      if (!context.mounted) return;
      final canEdit =
          !preview.binary &&
          sizeBytes <= maxRemoteTextBytes &&
          session.client != null;
      await showDesignSheet<void>(
        context,
        palette: settings.palette,
        builder: (ctx) => FilePreviewSheet(
          name: entry.filename,
          size: fileSize(ctx, sizeBytes),
          content: preview.binary
              ? AppLocalizations.of(ctx).previewBinary
              : preview.content,
          truncated: preview.truncated,
          palette: settings.palette,
          transparency: settings.transparency,
          onEdit: !canEdit
              ? null
              : () {
                  Navigator.pop(ctx);
                  final client = session.client;
                  if (client == null || !context.mounted) return;
                  Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => RemoteTextEditorPage(
                        path: path,
                        service: RemoteTextService(
                          SftpRemoteTextBackend(client),
                        ),
                        settings: settings,
                        onDownload: () {
                          if (session.connection.status ==
                              ConnectionStatus.connected) {
                            download(session, path, entry.filename);
                          }
                        },
                      ),
                    ),
                  );
                },
          onExport: () {
            Navigator.pop(ctx);
            if (session.connection.status == ConnectionStatus.connected) {
              download(session, path, entry.filename);
            }
          },
        ),
      );
    } catch (error) {
      report(error);
    }
  }

  Future<void> localFile(StagedFile file) async {
    try {
      final preview = await localFiles.preview(file);
      if (!context.mounted) return;
      await showDesignSheet<void>(
        context,
        palette: settings.palette,
        builder: (ctx) => FilePreviewSheet(
          name: file.name,
          size: fileSize(ctx, file.size),
          local: true,
          content: preview.binary
              ? AppLocalizations.of(ctx).previewBinary
              : preview.content,
          truncated: preview.truncated,
          palette: settings.palette,
          transparency: settings.transparency,
          onExport: () => share(file, anchor: ctx),
          onDelete: () async {
            Navigator.pop(ctx);
            await delete(file);
          },
        ),
      );
    } catch (error) {
      report(error);
    }
  }

  Future<void> share(StagedFile file, {BuildContext? anchor}) async {
    try {
      final box = (anchor ?? context).findRenderObject() as RenderBox;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.file.path)],
          sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } catch (error) {
      report(error);
    }
  }

  Future<void> delete(StagedFile file) async {
    await showDesignSheet<void>(
      context,
      palette: settings.palette,
      builder: (ctx) => SheetFrame(
        palette: settings.palette,
        transparency: settings.transparency,
        children: [
          sheetTitle(file.name, settings.palette),
          sheetNote(AppLocalizations.of(ctx).deleteLocalNote, settings.palette),
          sheetActions([
            ActionButton(
              label: AppLocalizations.of(ctx).cancel,
              palette: settings.palette,
              onPressed: () => Navigator.pop(ctx),
            ),
            ActionButton(
              label: AppLocalizations.of(ctx).delete,
              palette: settings.palette,
              danger: true,
              onPressed: () async {
                try {
                  await localFiles.remove(file);
                  if (ctx.mounted) Navigator.pop(ctx);
                } catch (error) {
                  report(error);
                }
              },
            ),
          ]),
        ],
      ),
    );
  }
}
