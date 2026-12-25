import 'dart:async';

import 'package:dartssh2/dartssh2.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../design/navigation_dock.dart';
import '../files/local_files.dart';
import '../files/sftp_transfers.dart';
import '../l10n/generated/app_localizations.dart';
import '../settings/app_settings.dart';
import '../ssh/connections.dart';
import '../workspace/host_profile.dart';
import '../workspace/session_info.dart';
import '../workspace/workspace.dart';
import 'file_actions.dart';
import 'jump_path_page.dart' show jumpConnectionFailure;
import 'files_page.dart';

SftpSessionInfo directoryInfo(
  BuildContext context,
  SftpSession session,
  SshConnections connections,
  SftpTransfers transfers, {
  List<RemoteEntry> entries = const [],
}) => SftpSessionInfo(
  id: session.id,
  connectionId: session.connection.id,
  host: session.connection.host,
  path: session.path,
  status: session.connection.status,
  shared: connections.sessions.any((s) => s.connection == session.connection),
  entries: entries,
  transfer: transferInfo(
    context,
    visibleTransfer(transfers.tasks.where((t) => t.belongsTo(session))),
  ),
);

String _permissions(SftpFileAttrs attrs) {
  final mode = attrs.mode?.value;
  if (mode == null) return '—';
  final result = StringBuffer(
    attrs.isDirectory
        ? 'd'
        : attrs.isSymbolicLink
        ? 'l'
        : '-',
  );
  for (var shift = 8; shift >= 0; shift--) {
    result.write(mode & (1 << shift) == 0 ? '-' : 'xwr'[shift % 3]);
  }
  return result.toString();
}

TransferInfo? transferInfo(BuildContext context, FileTransfer? task) {
  if (task == null) return null;
  final s = AppLocalizations.of(context);
  return TransferInfo(
    name: task.name,
    progress: task.total == 0
        ? (task.state == TransferState.complete ? 1 : 0)
        : task.bytes / task.total,
    speed: '${fileSize(context, task.bytesPerSecond)}/s',
    upload: task.upload,
    interrupted:
        task.state == TransferState.interrupted ||
        task.state == TransferState.failed,
    complete: task.state == TransferState.complete,
    needsConfirmation: task.needsConfirmation,
    message: task.needsConfirmation
        ? s.fileConflict
        : task.failure != null
        ? (task.failure == FileFailure.changed && task.canResume
              ? s.resumeUnsafe
              : fileFailureText(context, task.failure!))
        : switch (task.state) {
            TransferState.queued => s.transferQueued,
            TransferState.complete => s.transferComplete,
            _ => null,
          },
  );
}

class FilesScreen extends StatefulWidget {
  const FilesScreen({
    super.key,
    required this.connections,
    required this.transfers,
    required this.localFiles,
    required this.session,
    required this.settings,
    required this.prompts,
    required this.onTab,
    required this.onNewConnection,
    this.workspace,
    this.onTunnels,
  });
  final SshConnections connections;
  final SftpTransfers transfers;
  final LocalFiles localFiles;
  final SftpSession session;
  final AppSettings settings;
  final ConnectionPrompts prompts;
  final ValueChanged<int> onTab;
  final SftpSession Function(HostProfile host) onNewConnection;
  final Workspace? workspace;
  final ValueChanged<SshConnection>? onTunnels;
  @override
  State<FilesScreen> createState() => _FilesScreenState();
}

class _FilesScreenState extends State<FilesScreen> {
  late SftpSession _active = widget.session;
  List<SftpName>? _listing;
  String? _listingLocale;
  List<RemoteEntry> _entries = [];

  List<RemoteEntry> _directoryEntries(
    BuildContext context,
    SftpSession session,
  ) {
    final locale = Localizations.localeOf(context).toString();
    if (identical(_listing, session.entries) && _listingLocale == locale) {
      return _entries;
    }
    _listing = session.entries;
    _listingLocale = locale;
    final date = DateFormat.yMd(locale).add_Hm();
    return _entries = session.entries
        .map(
          (e) => RemoteEntry(
            name: e.filename,
            permissions: _permissions(e.attr),
            detail: e.attr.modifyTime == null
                ? ''
                : date.format(
                    DateTime.fromMillisecondsSinceEpoch(
                      e.attr.modifyTime! * 1000,
                    ),
                  ),
            directory: e.attr.isDirectory,
            symbolicLink: e.attr.isSymbolicLink,
            size: e.attr.isDirectory || e.attr.size == null
                ? ''
                : fileSize(context, e.attr.size!),
          ),
        )
        .toList();
  }

  FileActions get _actions => FileActions(
    context,
    widget.settings,
    widget.transfers,
    widget.localFiles,
  );

  void _close(SftpSession session) {
    widget.connections.closeSftp(session);
    if (widget.connections.directories.isEmpty) {
      Navigator.pop(context);
    } else if (_active == session) {
      setState(() => _active = widget.connections.directories.first);
    }
  }

  Future<void> _entry(RemoteEntry entry) async {
    final session = _active;
    final path = p.posix.join(session.path, entry.name);
    try {
      final raw = session.entries.firstWhere((e) => e.filename == entry.name);
      final attrs = entry.symbolicLink
          ? await session.client!.stat(path)
          : raw.attr;
      if (!mounted) return;
      if (attrs.isDirectory) {
        await widget.connections.navigate(session, path);
      } else if (attrs.isFile) {
        await _actions.remoteFile(session, path, raw, attributes: attrs);
      } else {
        _actions.report(FileFailure.unsupported);
      }
    } catch (error) {
      _actions.report(error);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      widget.connections,
      widget.transfers,
      widget.settings,
      if (widget.workspace != null) widget.workspace!,
    ]),
    builder: (context, _) {
      final session = _active;
      final connection = session.connection;
      final s = AppLocalizations.of(context);
      final connected = connection.status == ConnectionStatus.connected;
      final task = visibleTransfer(
        widget.transfers.tasks.where((t) => t.belongsTo(session)),
      );
      final reason = session.failure != null
          ? fileFailureText(context, session.failure!)
          : switch (connection.failure) {
              ConnectionFailure.storage => s.secureStorageFailed,
              ConnectionFailure.authentication => s.authenticationFailed,
              ConnectionFailure.trust => s.connectionBlocked,
              ConnectionFailure.cancelled => s.connectionCancelled,
              ConnectionFailure.unsupportedKey => s.keyRequired,
              ConnectionFailure.jumpHost => s.jumpUnavailable,
              ConnectionFailure.forwardingDenied => s.jumpForwardingDenied,
              ConnectionFailure.refused => s.connectionRefused,
              ConnectionFailure.unreachable => s.hostUnreachable,
              ConnectionFailure.networkPermission => s.networkPermissionDenied,
              ConnectionFailure.timeout => s.connectionTimedOut,
              ConnectionFailure.handshake => s.sshHandshakeFailed,
              ConnectionFailure.network =>
                connection.everConnected
                    ? s.sessionInterrupted
                    : s.connectionFailed,
              _ => null,
            };
      final detail = reason != null && connection.socketErrorCode != null
          ? s.connectionSystemError(reason, connection.socketErrorCode!)
          : reason;
      final failure = detail == null
          ? null
          : jumpConnectionFailure(s, connection, detail);
      final workspace = widget.workspace;
      final savedHost =
          workspace != null &&
          workspace.hosts.any((h) => h.id == connection.host.id);
      return FilesPage(
        session: directoryInfo(
          context,
          session,
          widget.connections,
          widget.transfers,
          entries: _directoryEntries(context, session),
        ),
        sessions: widget.connections.directories
            .map(
              (sf) => directoryInfo(
                context,
                sf,
                widget.connections,
                widget.transfers,
              ),
            )
            .toList(),
        palette: widget.settings.palette,
        transparency: widget.settings.transparency,
        loading: session.loading,
        statusMessage: failure,
        bookmarked:
            savedHost &&
            workspace.hasSftpBookmark(connection.host.id, session.path),
        bookmarks: savedHost
            ? workspace.sftpBookmarksForHost(connection.host.id)
            : const [],
        onToggleBookmark: savedHost && session.client != null
            ? () => unawaited(
                workspace.toggleSftpBookmark(connection.host.id, session.path),
              )
            : null,
        onBack: () => Navigator.pop(context),
        onSwitch: (info) => setState(
          () => _active = widget.connections.directories.firstWhere(
            (sf) => sf.id == info.id,
          ),
        ),
        onClose: () => _close(session),
        onCloseOther: (info) => _close(
          widget.connections.directories.firstWhere((sf) => sf.id == info.id),
        ),
        onNavigate: (path) =>
            unawaited(widget.connections.navigate(session, path)),
        onRefresh: () => widget.connections.navigate(session, session.path),
        onEntry: session.client == null ? null : _entry,
        onCreateDirectory: session.client == null
            ? null
            : () => unawaited(
                _actions.createDirectory(
                  session,
                  () => widget.connections.navigate(session, session.path),
                ),
              ),
        onCreateFile: session.client == null
            ? null
            : () => unawaited(
                _actions.createFile(
                  session,
                  () => widget.connections.navigate(session, session.path),
                ),
              ),
        onEntryActions: session.client == null
            ? null
            : (entry) {
                final raw = session.entries
                    .where((e) => e.filename == entry.name)
                    .firstOrNull;
                if (raw == null) return;
                unawaited(
                  _actions.manageEntry(
                    session,
                    raw,
                    entry,
                    () => widget.connections.navigate(session, session.path),
                  ),
                );
              },
        onBatchDownload: session.client == null
            ? null
            : (selected) =>
                  unawaited(_actions.batchDownload(session, selected)),
        onBatchDelete: session.client == null
            ? null
            : (selected) => unawaited(
                _actions.batchDelete(
                  session,
                  selected,
                  () => widget.connections.navigate(session, session.path),
                ),
              ),
        onDownload: session.client == null
            ? null
            : (entry) => _actions.download(
                session,
                p.posix.join(session.path, entry.name),
                entry.name,
              ),
        onReconnect: () => connected
            ? unawaited(
                session.client == null
                    ? widget.connections.openSftp(session)
                    : widget.connections.navigate(session, session.path),
              )
            : unawaited(widget.connections.connect(connection, widget.prompts)),
        onDisconnect: () => confirmDisconnect(
          context,
          widget.connections,
          widget.transfers,
          connection,
          widget.settings,
        ),
        tunnelCount: connection.tunnels.where((t) => t.active).length,
        onTunnels: widget.onTunnels == null
            ? null
            : () => widget.onTunnels!(connection),
        onNewConnection: () =>
            setState(() => _active = widget.onNewConnection(connection.host)),
        onCancelTransfer: task == null
            ? null
            : () => widget.transfers.cancel(task),
        onRestartTransfer: task == null
            ? null
            : () => _actions.retryTransfer(task),
        onResumeTransfer: task == null || !task.canResume
            ? null
            : () => widget.transfers.resume(task),
        dock: NavigationDock(
          palette: widget.settings.palette,
          transparency: widget.settings.transparency,
          selectedIndex: 1,
          onSelected: widget.onTab,
          actionIcon: 'upload',
          actionLabel: s.upload,
          onAction: !connected || session.client == null
              ? null
              : () => _actions.upload(session),
        ),
      );
    },
  );
}
