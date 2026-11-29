import 'package:dartssh2/dartssh2.dart';
import 'package:file_selector/file_selector.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../design/page_parts.dart';
import '../files/local_files.dart';
import '../files/remote_text_document.dart';
import '../files/sftp_transfers.dart';
import '../l10n/generated/app_localizations.dart';
import '../settings/app_settings.dart';
import '../ssh/connections.dart';
import '../workspace/session_info.dart';
import 'connection_sheets.dart';
import 'file_sheets.dart';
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

  Future<void> download(SftpSession session, String path, String name) async {
    try {
      await transfers.download(session, path, name);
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
      final preview = await transfers.preview(session, path);
      if (!context.mounted) return;
      final sizeBytes = (attributes ?? entry.attr).size ?? 0;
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
