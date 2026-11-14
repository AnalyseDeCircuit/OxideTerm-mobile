import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/generated/app_localizations.dart';
import '../settings/app_settings.dart';
import '../ssh/connections.dart';
import '../workspace/host_profile.dart';
import '../workspace/session_info.dart';
import 'terminal_page.dart';
import '../files/sftp_transfers.dart';
import 'file_actions.dart';

class TerminalScreen extends StatefulWidget {
  const TerminalScreen({
    super.key,
    required this.connections,
    required this.session,
    required this.settings,
    required this.prompts,
    required this.onNewConnection,
    this.transfers,
    this.onTunnels,
  });
  final SshConnections connections;
  final TerminalSession session;
  final AppSettings settings;
  final ConnectionPrompts prompts;
  final TerminalSession Function(HostProfile host) onNewConnection;
  final SftpTransfers? transfers;
  final ValueChanged<SshConnection>? onTunnels;
  @override
  State<TerminalScreen> createState() => _TerminalScreenState();
}

class _TerminalScreenState extends State<TerminalScreen> {
  late TerminalSession _active = widget.session;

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

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.connections, widget.settings]),
    builder: (context, _) {
      final s = AppLocalizations.of(context);
      final connection = _active.connection;
      final reason = switch (_active.failure ?? connection.failure) {
        ConnectionFailure.network =>
          connection.everConnected ? s.sessionInterrupted : s.connectionFailed,
        ConnectionFailure.authentication => s.authenticationFailed,
        ConnectionFailure.trust => s.connectionBlocked,
        ConnectionFailure.cancelled => s.connectionCancelled,
        ConnectionFailure.unsupportedKey => s.keyRequired,
        ConnectionFailure.jumpHost => s.jumpUnavailable,
        ConnectionFailure.channel => s.shellFailed,
        ConnectionFailure.storage => s.secureStorageFailed,
        ConnectionFailure.refused => s.connectionRefused,
        ConnectionFailure.unreachable => s.hostUnreachable,
        ConnectionFailure.networkPermission => s.networkPermissionDenied,
        ConnectionFailure.timeout => s.connectionTimedOut,
        ConnectionFailure.handshake => s.sshHandshakeFailed,
        null => null,
      };
      final failure = reason != null && connection.socketErrorCode != null
          ? s.connectionSystemError(reason, connection.socketErrorCode!)
          : reason;
      return TerminalPage(
        session: _active.info,
        sessions: widget.connections.sessions.map((s) => s.info).toList(),
        liveTerminal: _active.terminal,
        fontSize: widget.settings.fontSize,
        cursorType: widget.settings.cursorType,
        cursorBlink: widget.settings.cursorBlink,
        palette: widget.settings.palette,
        transparency: widget.settings.transparency,
        expandedKeys: widget.settings.expandedKeys,
        hardwareKeyboard: widget.settings.hardwareKeyboard,
        statusMessage: _active.opening ? s.connecting : failure,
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
          if (connection.status == ConnectionStatus.connected) {
            unawaited(widget.connections.openShell(_active));
          } else {
            unawaited(widget.connections.connect(connection, widget.prompts));
          }
        },
        onDisconnect: _disconnect,
        tunnelCount: connection.tunnels.where((t) => t.active).length,
        onTunnels: widget.onTunnels == null
            ? null
            : () => widget.onTunnels!(connection),
        onNewTerminal: connection.status != ConnectionStatus.connected
            ? null
            : () async {
                final session = await widget.connections.newShell(connection);
                if (mounted) setState(() => _active = session);
              },
        onNewConnection: () =>
            setState(() => _active = widget.onNewConnection(connection.host)),
      );
    },
  );
}
