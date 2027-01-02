import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../design/components.dart';
import '../design/page_parts.dart';
import '../files/local_files.dart';
import '../l10n/generated/app_localizations.dart';
import '../protocols/ble_client.dart';
import '../protocols/mosh_client.dart';
import '../settings/app_settings.dart';
import '../ssh/connections.dart';
import '../terminal/terminal_file_channel.dart';
import '../workspace/host_profile.dart';
import '../workspace/session_info.dart';
import '../workspace/workspace.dart';
import 'terminal_page.dart';
import 'tunnels_page.dart';
import 'jump_path_page.dart' show jumpConnectionFailure;
import '../files/sftp_transfers.dart';
import 'file_actions.dart';
import 'highlight_page.dart';
import 'quick_commands.dart';
import 'resource_lists.dart';

class TerminalScreen extends StatefulWidget {
  const TerminalScreen({
    super.key,
    required this.connections,
    required this.session,
    required this.settings,
    required this.workspace,
    required this.prompts,
    required this.onNewConnection,
    this.transfers,
    this.localFiles,
    this.onTunnels,
  });
  final SshConnections connections;
  final TerminalSession session;
  final AppSettings settings;
  final Workspace workspace;
  final ConnectionPrompts prompts;
  final TerminalSession Function(HostProfile host) onNewConnection;
  final SftpTransfers? transfers;
  final LocalFiles? localFiles;
  final ValueChanged<SshConnection>? onTunnels;
  @override
  State<TerminalScreen> createState() => _TerminalScreenState();
}

class _TerminalScreenState extends State<TerminalScreen> {
  late TerminalSession _active = widget.session;
  bool _sidePanelOpen = false;
  String _sidePanelTab = 'commands';

  SftpSession? _panelSftp(SshConnection connection, {bool create = false}) {
    final existing = widget.connections.directories
        .where((d) => d.connection == connection)
        .firstOrNull;
    if (existing != null || !create) return existing;
    return widget.connections.createSftp(connection.host, reuse: connection);
  }

  Widget _buildSidePanel(BuildContext context, TerminalSession session) {
    final s = AppLocalizations.of(context);
    final palette = widget.settings.palette;
    final isSsh = session.protocol == SessionProtocol.ssh;
    final connection = session.connection;
    final activeTab = !isSsh ? 'commands' : _sidePanelTab;
    return Material(
      color: palette.background,
      child: Column(
        children: [
          Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: palette.hairline, width: .5),
              ),
            ),
            child: Row(
              children: [
                if (isSsh)
                  GroupChip(
                    s.files,
                    palette: palette,
                    selected: activeTab == 'sftp',
                    onPressed: () {
                      setState(() => _sidePanelTab = 'sftp');
                      if (connection.status == ConnectionStatus.connected) {
                        _panelSftp(connection, create: true);
                      }
                    },
                  ),
                if (isSsh) const SizedBox(width: 6),
                GroupChip(
                  s.quickCommands,
                  palette: palette,
                  selected: activeTab == 'commands',
                  onPressed: () => setState(() => _sidePanelTab = 'commands'),
                ),
                if (isSsh) ...[
                  const SizedBox(width: 6),
                  GroupChip(
                    s.portTunnels,
                    palette: palette,
                    selected: activeTab == 'tunnels',
                    onPressed: () => setState(() => _sidePanelTab = 'tunnels'),
                  ),
                ],
                const Spacer(),
                SmallIconButton(
                  icon: 'close',
                  label: s.close,
                  onPressed: () => setState(() => _sidePanelOpen = false),
                ),
              ],
            ),
          ),
          Expanded(
            child: switch (activeTab) {
              'sftp' => _buildSideSftp(context, connection),
              'tunnels' => TunnelsPage(
                host: connection.host,
                connection: connection,
                workspace: widget.workspace,
                connections: widget.connections,
                settings: widget.settings,
                connect: (conn) =>
                    widget.connections.connect(conn, widget.prompts),
                disconnect: (ctx, conn) => confirmDisconnect(
                  ctx,
                  widget.connections,
                  widget.transfers,
                  conn,
                  widget.settings,
                ),
              ),
              _ => _buildSideQuickCommands(context, session),
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSideQuickCommands(
    BuildContext context,
    TerminalSession session,
  ) {
    final s = AppLocalizations.of(context);
    final palette = widget.settings.palette;
    final hostId = session.protocol == SessionProtocol.ssh
        ? session.connection.host.id
        : null;
    final commands = widget.workspace.quickCommands
        .where((c) => c.hostId == null || c.hostId == hostId)
        .toList();
    if (commands.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: EmptySurface(s.commandListEmpty, palette: palette),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: commands.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final item = commands[index];
        return SurfaceGroup(
          palette: palette,
          child: ResourceRow(
            name: item.name,
            detail: item.body,
            icon: item.favorite ? 'star' : 'terminal',
            palette: palette,
            onTap: () {
              session.terminal.paste(item.body);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  duration: const Duration(seconds: 1),
                  content: Text(s.insert),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildSideSftp(BuildContext context, SshConnection connection) {
    final s = AppLocalizations.of(context);
    final palette = widget.settings.palette;
    final connected = connection.status == ConnectionStatus.connected;
    final sftp = _panelSftp(connection);
    if (!connected) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: EmptySurface(s.disconnected, palette: palette),
        ),
      );
    }
    if (sftp == null) {
      return Center(
        child: ActionButton(
          label: s.openSftp,
          palette: palette,
          primary: true,
          onPressed: () {
            _panelSftp(connection, create: true);
            setState(() {});
          },
        ),
      );
    }
    final parentPath = sftp.path == '/' || sftp.path == '.'
        ? null
        : p.posix.dirname(sftp.path);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 6),
          child: Row(
            children: [
              if (parentPath != null)
                SmallIconButton(
                  icon: 'back',
                  label: parentPath,
                  onPressed: () =>
                      unawaited(widget.connections.navigate(sftp, parentPath)),
                ),
              Expanded(
                child: Text(
                  sftp.path,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontFamily: widget.settings.font,
                    color: palette.secondary,
                  ),
                ),
              ),
              if (widget.transfers != null && widget.localFiles != null)
                SmallIconButton(
                  icon: 'upload',
                  label: s.upload,
                  onPressed: sftp.client == null
                      ? null
                      : () => FileActions(
                          context,
                          widget.settings,
                          widget.transfers!,
                          widget.localFiles!,
                        ).upload(sftp),
                ),
            ],
          ),
        ),
        Hairline(palette: palette),
        Expanded(
          child: sftp.loading
              ? Center(
                  child: EmptySurface(s.directoryLoading, palette: palette),
                )
              : sftp.entries.isEmpty
              ? Center(
                  child: EmptySurface(s.noDirectoryEntries, palette: palette),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(10),
                  itemCount: sftp.entries.length,
                  separatorBuilder: (_, _) => Hairline(palette: palette),
                  itemBuilder: (context, index) {
                    final entry = sftp.entries[index];
                    final isDir = entry.attr.isDirectory;
                    final fullPath = p.posix.join(sftp.path, entry.filename);
                    return ResourceRow(
                      name: entry.filename,
                      detail: isDir
                          ? s.files
                          : entry.attr.size == null
                          ? ''
                          : fileSize(context, entry.attr.size!),
                      icon: isDir ? 'folder' : 'file',
                      palette: palette,
                      height: 46,
                      onTap: sftp.client == null
                          ? null
                          : () async {
                              if (isDir) {
                                await widget.connections.navigate(
                                  sftp,
                                  fullPath,
                                );
                              } else if (widget.transfers != null &&
                                  widget.localFiles != null) {
                                await FileActions(
                                  context,
                                  widget.settings,
                                  widget.transfers!,
                                  widget.localFiles!,
                                ).remoteFile(sftp, fullPath, entry);
                              }
                            },
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _openHighlights(TerminalSession session) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final settings = widget.settings;
    final manage = await showDesignSheet<bool>(
      context,
      palette: settings.palette,
      builder: (_) => HighlightSessionSheet(
        settings: settings,
        getOverride: () => session.highlightOverride,
        setOverride: (value) {
          if (mounted) setState(() => session.highlightOverride = value);
        },
      ),
    );
    if (manage == true && mounted) {
      await openHighlights(
        context,
        settings,
        AppLocalizations.of(context).terminal,
      );
    }
  }

  void _close(TerminalSession session) {
    widget.connections.closeSession(session);
    if (widget.connections.sessions.isEmpty) {
      Navigator.pop(context);
    } else if (_active == session) {
      setState(() => _active = widget.connections.sessions.first);
    }
  }

  Future<void> _disconnect() => confirmDisconnect(
    context,
    widget.connections,
    widget.transfers,
    _active.connection,
    widget.settings,
  );

  TerminalFileTransfer? _picking;

  Future<void> _chooseUploads(TerminalFileTransfer transfer) async {
    if (identical(_picking, transfer)) return;
    setState(() => _picking = transfer);
    try {
      final files = await openFiles();
      if (files.isEmpty) {
        transfer.cancel();
      } else {
        transfer.accept(files);
      }
    } catch (_) {
      transfer.cancel();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).localStorageFailed),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _picking = null);
    }
  }

  Widget? _fileTransfer(BuildContext context, TerminalSession session) {
    final transfer = session.fileTransfer;
    if (transfer == null) return null;
    final s = AppLocalizations.of(context);
    final p = widget.settings.palette;
    final state = transfer.state;
    final action = transfer.upload ? s.upload : s.downloadLocal;
    final text = switch (state) {
      TerminalFileState.waiting => action,
      TerminalFileState.running => transfer.name ?? action,
      TerminalFileState.complete => s.transferComplete,
      TerminalFileState.cancelled => s.terminalTransferCancelled,
      TerminalFileState.failed => s.transferInterrupted,
      TerminalFileState.unsupported => s.fileUnsupported,
      TerminalFileState.storageUnavailable => s.localStorageFailed,
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: GlassSurface(
        palette: p,
        transparency: widget.settings.transparency,
        elevated: true,
        radius: 18,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 8, 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (state == TerminalFileState.waiting)
                    Flexible(
                      child: TextAction(
                        transfer.upload ? s.chooseFiles : s.download,
                        palette: p,
                        onPressed: _picking != null
                            ? null
                            : transfer.upload
                            ? () => _chooseUploads(transfer)
                            : transfer.accept,
                      ),
                    ),
                  TextAction(
                    transfer.active ? s.cancel : s.close,
                    palette: p,
                    onPressed: transfer.active
                        ? transfer.cancel
                        : () {
                            setState(session.dismissFileTransfer);
                          },
                  ),
                ],
              ),
              if (state == TerminalFileState.running)
                LinearProgressIndicator(
                  value: transfer.total > 0
                      ? (transfer.bytes / transfer.total).clamp(0.0, 1.0)
                      : null,
                  minHeight: 2,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget? _moshFallbackBar(BuildContext context, TerminalSession session) {
    if (session.protocol != SessionProtocol.mosh) return null;
    final profile = session.moshProfile;
    final failure = session.moshFailure;
    if (profile == null ||
        (failure != MoshLaunchFailure.serverNotFound &&
            failure != MoshLaunchFailure.invalidBootstrap &&
            failure != MoshLaunchFailure.udpNoResponse)) {
      return null;
    }
    final s = AppLocalizations.of(context);
    final p = widget.settings.palette;
    final message = switch (failure) {
      MoshLaunchFailure.serverNotFound => s.moshServerMissing,
      MoshLaunchFailure.udpNoResponse => s.moshUdpNoResponse,
      _ => s.moshInvalidBootstrap,
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: GlassSurface(
        palette: p,
        transparency: widget.settings.transparency,
        elevated: true,
        radius: 18,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  message,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              TextAction(
                s.switchToSsh,
                palette: p,
                onPressed: () {
                  final next = widget.onNewConnection(
                    profile.toBootstrapHost(),
                  );
                  widget.connections.closeSession(session);
                  if (mounted) setState(() => _active = next);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.connections, widget.settings]),
    builder: (context, _) {
      final s = AppLocalizations.of(context);
      final connection = _active.connection;
      final isSsh = _active.protocol == SessionProtocol.ssh;
      final moshReason = switch (_active.moshFailure) {
        MoshLaunchFailure.serverNotFound => s.moshServerMissing,
        MoshLaunchFailure.invalidBootstrap => s.moshInvalidBootstrap,
        MoshLaunchFailure.udpNoResponse => s.moshUdpNoResponse,
        MoshLaunchFailure.network => s.connectionFailed,
        MoshLaunchFailure.cancelled => s.connectionCancelled,
        MoshLaunchFailure.sshFailed || null => null,
      };
      final bleReason = switch (_active.bleFailure) {
        BleFailure.permissionDenied => s.blePermissionDenied,
        BleFailure.bluetoothOff => s.bleBluetoothOff,
        BleFailure.unsupported => s.bleBluetoothUnsupported,
        BleFailure.scanFailed => s.bleScanFailed,
        BleFailure.deviceNotFound => s.bleNotFound,
        BleFailure.connectFailed =>
          connection.everConnected ? s.bleDisconnected : s.bleConnectFailed,
        BleFailure.serviceInvalid => s.bleServiceInvalid,
        BleFailure.inspectFailed => s.bleServiceInspectFailed,
        BleFailure.writeFailed || BleFailure.disconnected => s.bleDisconnected,
        BleFailure.deviceIdMismatch => s.bleDeviceMismatch,
        null => null,
      };
      final reason =
          bleReason ??
          moshReason ??
          switch (_active.failure ?? connection.failure) {
            ConnectionFailure.network =>
              connection.everConnected
                  ? s.sessionInterrupted
                  : s.connectionFailed,
            ConnectionFailure.authentication => s.authenticationFailed,
            ConnectionFailure.trust => s.connectionBlocked,
            ConnectionFailure.cancelled => s.connectionCancelled,
            ConnectionFailure.unsupportedKey => s.keyRequired,
            ConnectionFailure.jumpHost => s.jumpUnavailable,
            ConnectionFailure.forwardingDenied => s.jumpForwardingDenied,
            ConnectionFailure.channel => s.shellFailed,
            ConnectionFailure.storage => s.secureStorageFailed,
            ConnectionFailure.refused => s.connectionRefused,
            ConnectionFailure.unreachable => s.hostUnreachable,
            ConnectionFailure.networkPermission => s.networkPermissionDenied,
            ConnectionFailure.timeout => s.connectionTimedOut,
            ConnectionFailure.handshake => s.sshHandshakeFailed,
            null => null,
          };
      final detail =
          moshReason == null &&
              reason != null &&
              connection.socketErrorCode != null
          ? s.connectionSystemError(reason, connection.socketErrorCode!)
          : reason;
      final failure = detail == null
          ? null
          : isSsh
          ? jumpConnectionFailure(s, connection, detail)
          : detail;
      final waitingNetwork =
          _active.protocol == SessionProtocol.mosh &&
          _active.moshLinkState == MoshLinkState.waitingForNetwork;
      final session = _active;
      final isBle = session.protocol == SessionProtocol.ble;
      final override = session.highlightOverride;
      final global = widget.settings.highlights;
      return TerminalPage(
        session: _active.info,
        sessions: widget.connections.sessions.map((s) => s.info).toList(),
        liveTerminal: _active.terminal,
        highlights: override == null
            ? global
            : global.copyWith(
                custom: override.custom,
                semantic: override.semantic,
                mode: override.mode,
              ),
        microconEnabled:
            isBle && widget.connections.microconEnabled(session.id),
        onToggleMicrocon: isBle
            ? () => widget.connections.toggleMicrocon(session)
            : null,
        onHighlights: () => _openHighlights(session),
        onQuickCommand: () => showQuickCommands(
          context,
          widget.workspace,
          widget.settings,
          target: isSsh ? connection.host : null,
        ),
        background: widget.settings.terminalBackground,
        backgroundStrength: widget.settings.terminalBackgroundStrength,
        backgroundFit: widget.settings.terminalBackgroundFit,
        backgroundAlignment: widget.settings.terminalBackgroundAlignment,
        transferActive: _active.fileTransfer?.active == true,
        transferBar:
            _fileTransfer(context, _active) ??
            _moshFallbackBar(context, _active),
        fontSize: widget.settings.fontSize,
        cursorType: widget.settings.cursorType,
        cursorBlink: widget.settings.cursorBlink,
        palette: widget.settings.palette,
        transparency: widget.settings.transparency,
        expandedKeys: widget.settings.expandedKeys,
        hardwareKeyboard: widget.settings.hardwareKeyboard,
        statusMessage: _active.opening
            ? s.connecting
            : waitingNetwork
            ? s.moshWaitingNetwork
            : failure,
        onBack: () => Navigator.pop(context),
        onSwitch: (info) => setState(
          () => _active = widget.connections.sessions.firstWhere(
            (s) => s.id == info.id,
          ),
        ),
        onCloseSession: (info) => _close(
          widget.connections.sessions.firstWhere((s) => s.id == info.id),
        ),
        onReconnect: () {
          switch (_active.protocol) {
            case SessionProtocol.telnet:
              unawaited(widget.connections.reconnectTelnet(_active));
            case SessionProtocol.mosh:
              unawaited(
                widget.connections.reconnectMosh(_active, widget.prompts),
              );
            case SessionProtocol.ble:
              unawaited(widget.connections.reconnectBle(_active));
            case SessionProtocol.ssh:
              if (connection.status == ConnectionStatus.connected) {
                unawaited(widget.connections.openShell(_active));
              } else {
                unawaited(
                  widget.connections.connect(connection, widget.prompts),
                );
              }
          }
        },
        onDisconnect: isSsh ? _disconnect : () async => _close(_active),
        tunnelCount: isSsh
            ? connection.tunnels.where((t) => t.active).length
            : 0,
        onTunnels: !isSsh || widget.onTunnels == null
            ? null
            : () => widget.onTunnels!(connection),
        onNewTerminal: !isSsh || connection.status != ConnectionStatus.connected
            ? null
            : () async {
                final session = await widget.connections.newShell(connection);
                if (mounted) setState(() => _active = session);
              },
        onFontSizeStep: (delta) {
          final next = (delta == 0 ? 13.0 : widget.settings.fontSize + delta)
              .clamp(8.0, 32.0);
          unawaited(widget.settings.setFontSize(next));
        },
        sidePanelOpen: _sidePanelOpen,
        onToggleSidePanel: () =>
            setState(() => _sidePanelOpen = !_sidePanelOpen),
        sidePanel: _buildSidePanel(context, _active),
        onNewConnection: () {
          switch (_active.protocol) {
            case SessionProtocol.telnet when _active.telnetProfile != null:
              setState(
                () => _active = widget.connections.openTelnet(
                  _active.telnetProfile!,
                ),
              );
            case SessionProtocol.mosh when _active.moshProfile != null:
              setState(
                () => _active = widget.connections.openMosh(
                  _active.moshProfile!,
                  widget.prompts,
                ),
              );
            case SessionProtocol.ble when _active.bleProfile != null:
              final next = widget.connections.openBle(_active.bleProfile!);
              if (next == null) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(s.bleDeviceAlreadyOpen)));
              } else {
                setState(() => _active = next);
              }
            default:
              setState(() => _active = widget.onNewConnection(connection.host));
          }
        },
      );
    },
  );
}
