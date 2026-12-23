import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../design/components.dart';
import '../design/page_parts.dart';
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
import 'jump_path_page.dart' show jumpConnectionFailure;
import '../files/sftp_transfers.dart';
import 'file_actions.dart';
import 'highlight_page.dart';
import 'quick_commands.dart';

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
    this.onTunnels,
  });
  final SshConnections connections;
  final TerminalSession session;
  final AppSettings settings;
  final Workspace workspace;
  final ConnectionPrompts prompts;
  final TerminalSession Function(HostProfile host) onNewConnection;
  final SftpTransfers? transfers;
  final ValueChanged<SshConnection>? onTunnels;
  @override
  State<TerminalScreen> createState() => _TerminalScreenState();
}

class _TerminalScreenState extends State<TerminalScreen> {
  late TerminalSession _active = widget.session;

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
