import 'package:dartssh2/dartssh2.dart';
import 'package:file_selector/file_selector.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../design/page_parts.dart';
import '../files/local_files.dart';
import '../files/sftp_transfers.dart';
import '../l10n/generated/app_localizations.dart';
import '../settings/app_settings.dart';
import '../ssh/connections.dart';
import '../workspace/session_info.dart';
import 'connection_sheets.dart';
import 'file_sheets.dart';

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
      final target = await transfers.existing(
        session,
        p.posix.join(directory, name),
      );
      FileConflictChoice? choice;
      if (target != null) {
        if (!context.mounted) return;
        choice = await showDesignSheet<FileConflictChoice>(
          context,
          palette: settings.palette,
          builder: (ctx) => FileConflictSheet(
            name: name,
            size: fileSize(ctx, target.size ?? 0),
            palette: settings.palette,
            transparency: settings.transparency,
            onChoose: (choice) => Navigator.pop(ctx, choice),
          ),
        );
        if (choice == null) return;
      }
      imported = await localFiles.importUpload(selected);
      if (session.client != client ||
          session.path != directory ||
          !context.mounted) {
        await localFiles.removeUpload(imported);
        return;
      }
      await transfers.upload(
        session,
        imported,
        overwrite: choice == FileConflictChoice.overwrite,
        keepBoth: choice == FileConflictChoice.keepBoth,
      );
    } catch (error) {
      if (imported != null) {
        await localFiles.removeUpload(imported);
      }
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
      await showDesignSheet<void>(
        context,
        palette: settings.palette,
        builder: (ctx) => FilePreviewSheet(
          name: entry.filename,
          size: fileSize(ctx, (attributes ?? entry.attr).size ?? 0),
          content: preview.binary
              ? AppLocalizations.of(ctx).previewBinary
              : preview.content,
          truncated: preview.truncated,
          palette: settings.palette,
          transparency: settings.transparency,
          onExport: () {
            Navigator.pop(ctx);
            if (session.connection.status == ConnectionStatus.connected) {
              transfers.download(session, path, entry.filename);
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
