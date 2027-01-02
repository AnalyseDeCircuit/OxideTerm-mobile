import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../files/local_files.dart';
import '../l10n/generated/app_localizations.dart';
import '../protocols/ble_client.dart';
import '../protocols/ble_stream_codec.dart';
import '../protocols/microcon_helper.dart';
import '../protocols/mosh_client.dart';
import '../protocols/telnet_client.dart';
import '../terminal/highlight.dart';
import '../terminal/mobile_terminal.dart';
import '../terminal/terminal_file_channel.dart';
import '../workspace/ble_profile.dart';
import '../workspace/host_profile.dart';
import '../workspace/mosh_profile.dart';
import '../workspace/session_info.dart';
import '../workspace/telnet_profile.dart';
import '../workspace/tunnel_rule.dart';
import 'known_hosts.dart';
import 'credentials.dart';
import 'local_forward.dart';
import 'proxy_socket.dart';
import 'remote_forward.dart';

enum ConnectionFailure {
  network,
  refused,
  unreachable,
  networkPermission,
  timeout,
  handshake,
  authentication,
  trust,
  cancelled,
  unsupportedKey,
  jumpHost,
  forwardingDenied,
  channel,
  storage,
}

enum TrustDecision { once, save, replace }

enum TunnelStatus { starting, running, stopping, interrupted, failed }

enum TunnelFailure { bind, occupied, target, denied, stopUnconfirmed }

class TunnelInstance {
  TunnelInstance._(this.rule);
  final TunnelRule rule;
  TunnelStatus status = TunnelStatus.starting;
  TunnelFailure? failure;
  Future<void> Function()? _closeForward;
  Future<void>? _opening;
  Future<void>? _closing;

  bool get active =>
      status == TunnelStatus.starting ||
      status == TunnelStatus.running ||
      status == TunnelStatus.stopping ||
      failure == TunnelFailure.stopUnconfirmed;

  Future<void> _close() => _closing ??= () async {
    final closeForward = _closeForward;
    _closeForward = null;
    await closeForward?.call();
    await _opening;
  }();
}

typedef JumpStep = ({int index, int hopCount});

abstract interface class ConnectionPrompts {
  Future<TrustDecision?> trust(
    KnownHostInfo current,
    KnownHostInfo? previous, {
    JumpStep? step,
  });
  Future<(String, bool)?> password(
    HostProfile host, {
    bool canRemember = true,
    JumpStep? step,
  });
  Future<List<String>?> challenge(
    HostProfile host,
    SSHUserInfoRequest request,
    int round, {
    JumpStep? step,
  });
}

class SshConnection {
  SshConnection(this.host, {this.protocol = SessionProtocol.ssh});
  final id = const Uuid().v4();
  // Mutable so a reused BLE session picks up an edited profile's identity.
  HostProfile host;
  final SessionProtocol protocol;
  ConnectionStatus status = ConnectionStatus.connecting;
  ConnectionFailure? failure;
  int? socketErrorCode;
  bool everConnected = false;
  int? failedPathIndex;
  int pathHopCount = 0;
  SSHClient? client;
  String? hostKey;
  List<HostProfile> _resolvedHops = const [];

  HostProfile get transferHost {
    if (host.jumpHostId == null) return host;
    return HostProfile(
      id: host.id,
      name: host.name,
      address: host.address,
      port: host.port,
      username: host.username,
      authentication: host.authentication,
      keyId: host.keyId,
      useEmptyPassword: host.useEmptyPassword,
      proxyChain: [
        for (final hop in _resolvedHops) JumpHop.snapshot(hop, hop.id),
      ],
    );
  }

  final List<SSHClient> _chain = [];
  int _generation = 0;
  Future<void>? _attempt;
  Timer? _heartbeat;
  bool _probing = false;
  final _tunnels = <String, TunnelInstance>{};
  final _temporaryRules = <String, TunnelRule>{};
  int _tunnelViews = 0;
  Iterable<TunnelInstance> get tunnels => _tunnels.values;
  Iterable<TunnelRule> get temporaryRules => _temporaryRules.values;
  TunnelInstance? tunnel(String id) => _tunnels[id];
}

class TerminalSession {
  TerminalSession(
    this.connection, {
    this.telnetProfile,
    this.moshProfile,
    this.bleProfile,
  });
  final id = const Uuid().v4();
  final SshConnection connection;
  final TelnetProfile? telnetProfile;
  final MoshProfile? moshProfile;
  BleProfile? bleProfile;
  SessionProtocol get protocol => connection.protocol;
  final terminal = MobileTerminal();
  ({bool custom, bool semantic, SemanticMode mode})? highlightOverride;
  SSHSession? _channel;
  TerminalFileChannel? _fileChannel;
  StreamSubscription<String>? _stderr;
  TelnetClient? _telnet;
  StreamSubscription<Uint8List>? _telnetOut;
  MoshClientSession? _mosh;
  StreamSubscription<Uint8List>? _moshOut;
  StreamSubscription<MoshLinkState>? _moshStateSub;
  BleConnection? _ble;
  BleStreamCodec? _bleCodec;
  Object? _bleAttempt;
  TerminalFileTransfer? _interruptedTransfer;
  TerminalFileTransfer? get fileTransfer =>
      _fileChannel?.transfer ?? _interruptedTransfer;

  void dismissFileTransfer() {
    _interruptedTransfer = null;
    _fileChannel?.dismiss();
  }

  bool exited = false;
  int? exitCode;
  bool opening = false;
  ConnectionFailure? failure;
  TelnetFailure? telnetFailure;
  MoshLaunchFailure? moshFailure;
  MoshLinkState? moshLinkState;
  BleFailure? bleFailure;
  TerminalSessionInfo get info => TerminalSessionInfo(
    id: id,
    connectionId: connection.id,
    host: connection.host,
    command: '',
    status: connection.status,
    protocol: protocol,
    exited: exited,
    exitCode: exitCode,
  );
}

enum FileFailure { permission, missing, unsupported, changed, conflict, io }

FileFailure fileFailure(Object error) => error is SftpStatusError
    ? switch (error.code) {
        SftpStatusCode.permissionDenied => FileFailure.permission,
        SftpStatusCode.noSuchFile => FileFailure.missing,
        SftpStatusCode.opUnsupported => FileFailure.unsupported,
        _ => FileFailure.io,
      }
    : FileFailure.io;

class SftpSession {
  SftpSession(this.connection, {this.path = '.'});
  final id = const Uuid().v4();
  final SshConnection connection;
  SftpClient? client;
  String path;
  List<SftpName> entries = [];
  bool loading = true;
  FileFailure? failure;
  int _request = 0;
  int _opening = 0;
}

/// Owns transports and their consumers independently of navigation routes.
class SshConnections extends ChangeNotifier {
  SshConnections({
    required this.knownHosts,
    required this.findHost,
    this.credentials,
    this.unlockKey,
    this.localFiles,
    this.localizations,
  });
  final Credentials? credentials;
  final LocalFiles? Function()? localFiles;
  final AppLocalizations Function()? localizations;
  final Future<(String, bool)?> Function(PrivateKeyInfo, bool, bool, JumpStep?)?
  unlockKey;
  final KnownHosts knownHosts;
  final HostProfile? Function(String id) findHost;
  final List<SshConnection> _connections = [];
  final List<TerminalSession> _sessions = [];
  List<TerminalSession> get sessions => List.unmodifiable(_sessions);
  final List<SftpSession> _directories = [];
  final Map<String, SshConnection> _transfers = {};
  List<SftpSession> get directories => List.unmodifiable(_directories);
  List<SshConnection> get connections => List.unmodifiable(_connections);
  bool _disposed = false;

  late final MicroConHelper _microcon = MicroConHelper(
    sessions: () => [
      for (final session in _sessions)
        if (session.protocol == SessionProtocol.ble)
          MicroConSession(
            id: session.id,
            deviceName: switch (session.bleProfile?.deviceName.trim()) {
              final name? when name.isNotEmpty => name,
              _ => null,
            },
            deviceAddress: switch (session.bleProfile?.deviceId.trim()) {
              final address? when address.isNotEmpty => address,
              _ => null,
            },
            connected:
                session._ble != null &&
                !session.exited &&
                session.connection.status == ConnectionStatus.connected,
            link: session._ble,
          ),
    ],
    strings: () {
      final resolve = localizations;
      if (resolve == null) {
        throw StateError('Microcon Helper requires app localizations');
      }
      return resolve();
    },
  );

  bool microconEnabled(String sessionId) => _microcon.isEnabled(sessionId);

  void toggleMicrocon(TerminalSession session) {
    if (session.protocol != SessionProtocol.ble) return;
    final drained = _microcon.toggle(session.id);
    if (drained.parts.isNotEmpty) {
      final attempt = session._bleAttempt;
      if (attempt != null && session.terminal.inputEnabled) {
        for (final part in drained.parts) {
          if (part.isEcho) {
            session.terminal.write(part.text);
          } else {
            _forwardBleInput(session, part.text, attempt);
          }
        }
      }
    }
    _notify();
  }

  void _routeTerminalInput(
    TerminalSession session,
    String data,
    void Function(String text) forward,
  ) {
    if (session.protocol != SessionProtocol.ble) {
      forward(data);
      return;
    }
    if (!_microcon.isEnabled(session.id)) {
      _microcon.trackInput(session.id, data);
      forward(data);
      return;
    }
    final result = _microcon.interceptInput(session.id, data);
    for (final part in result.parts) {
      if (part.isEcho) {
        session.terminal.write(part.text);
      } else {
        forward(part.text);
      }
    }
    for (final line in result.commands) {
      unawaited(_runMicroconCommand(session, line));
    }
  }

  void _forwardBleInput(TerminalSession session, String data, Object attempt) {
    if (_disposed ||
        !_sessions.contains(session) ||
        !identical(session._bleAttempt, attempt) ||
        !session.terminal.inputEnabled) {
      return;
    }
    final link = session._ble;
    final codec = session._bleCodec;
    final profile = session.bleProfile;
    if (link == null || codec == null || profile == null) return;
    final bytes = codec.encodeInput(data);
    if (bytes.isEmpty) return;
    if (profile.localEcho) {
      final echo = codec.decodeLocalEcho(bytes);
      if (echo.isNotEmpty) session.terminal.write(echo);
    }
    unawaited(
      link.send(bytes).catchError((Object error) {
        if (_disposed ||
            !_sessions.contains(session) ||
            !identical(session._bleAttempt, attempt)) {
          return;
        }
        final failure = error is BleException
            ? error.failure
            : BleFailure.writeFailed;
        unawaited(_failBle(session, link, attempt, failure));
      }),
    );
  }

  Future<void> _runMicroconCommand(TerminalSession session, String line) async {
    try {
      final link = session._ble;
      final text = await _microcon.runCommand(line, terminalId: session.id);
      if (_disposed || !_sessions.contains(session) || session.exited) return;
      if (session.protocol != SessionProtocol.ble) return;
      if (!_microcon.isEnabled(session.id)) return;
      if (link == null || !identical(session._ble, link)) return;
      if (text.isEmpty) return;
      session.terminal.write(microConCrlf('$text\n'));
    } catch (_) {
      // Input callbacks cannot await command output; protocol failures are
      // already rendered as text, so this only contains teardown races.
    }
  }

  SshConnection openTunnelConnection(HostProfile host) {
    final connection = SshConnection(host)
      ..status = ConnectionStatus.disconnected;
    _connections.add(connection);
    retainTunnelView(connection);
    _notify();
    return connection;
  }

  void retainTunnelView(SshConnection connection) => connection._tunnelViews++;

  void releaseTunnelView(SshConnection connection) {
    if (_disposed) return;
    connection._tunnelViews--;
    _releaseUnused(connection);
    _notify();
  }

  void saveTemporaryTunnel(SshConnection connection, TunnelRule rule) {
    if (connection.host.id != rule.hostId || !rule.valid) {
      throw ArgumentError('Invalid tunnel rule');
    }
    connection._temporaryRules[rule.id] = rule;
    _notify();
  }

  void removeTemporaryTunnel(SshConnection connection, String id) {
    connection._temporaryRules.remove(id);
    _notify();
  }

  void forgetInactiveTunnel(String hostId, String ruleId) {
    for (final connection in _connections.toList()) {
      final instance = connection.tunnel(ruleId);
      if (connection.host.id == hostId &&
          instance != null &&
          !instance.active) {
        connection._tunnels.remove(ruleId);
        _releaseUnused(connection);
      }
    }
    _notify();
  }

  Future<void> startTunnel(SshConnection connection, TunnelRule rule) async {
    final client = connection.client;
    final previous = connection.tunnel(rule.id);
    if (_disposed ||
        !_connections.contains(connection) ||
        connection.status != ConnectionStatus.connected ||
        client == null ||
        connection.host.id != rule.hostId ||
        !rule.valid ||
        previous?.active == true) {
      return;
    }
    final instance = TunnelInstance._(rule);
    connection._tunnels[rule.id] = instance;
    bool current() =>
        !_disposed &&
        connection.client == client &&
        identical(connection.tunnel(rule.id), instance) &&
        (instance.status == TunnelStatus.starting ||
            instance.status == TunnelStatus.running);
    void targetStatus(bool reachable) {
      if (!current()) return;
      final failure = reachable ? null : TunnelFailure.target;
      if (instance.failure != failure) {
        instance.failure = failure;
        _notify();
      }
    }

    Future<void> open() async {
      try {
        await previous?._closing?.catchError((Object _) {});
        if (!current()) return;
        final bind = TunnelRule.bindAddress(rule.bindHost)!;
        switch (rule.type) {
          case TunnelType.local:
            final server = await ServerSocket.bind(bind, rule.bindPort);
            if (!current()) {
              await server.close();
              return;
            }
            instance._closeForward = LocalForward(
              client,
              rule,
              server,
              targetStatus,
              () {
                if (!current()) return;
                instance.status = TunnelStatus.failed;
                instance.failure = TunnelFailure.bind;
                unawaited(instance._close().catchError((Object _) {}));
                _releaseUnused(connection);
                _notify();
              },
            ).close;
          case TunnelType.remote:
            if (connection.tunnels.any(
              (other) =>
                  other != instance &&
                  other.active &&
                  other.rule.type == TunnelType.remote &&
                  other.rule.bindPort == rule.bindPort &&
                  TunnelRule.bindAddress(other.rule.bindHost) == bind,
            )) {
              instance.status = TunnelStatus.failed;
              instance.failure = TunnelFailure.occupied;
              return;
            }
            final pending = client.forwardRemote(
              host: bind.address,
              port: rule.bindPort,
            );
            // A timed-out request may still succeed on the server. Retire any
            // late grant rather than leave a listener without an owner.
            var timedOut = false;
            unawaited(
              pending.then<void>((grant) async {
                if (timedOut && connection.client == client) {
                  await _settleLateRemote(connection, client, grant, instance);
                }
              }, onError: (Object _) {}),
            );
            final grant = await pending.timeout(
              const Duration(seconds: 10),
              onTimeout: () {
                timedOut = true;
                throw TimeoutException('Remote forwarding request');
              },
            );
            if (!current()) {
              if (grant != null && connection.client == client) {
                await RemoteForward(client, grant, rule, (_) {}).close();
              }
              return;
            }
            if (grant == null) {
              instance.status = TunnelStatus.failed;
              instance.failure = TunnelFailure.denied;
              return;
            }
            instance._closeForward = RemoteForward(
              client,
              grant,
              rule,
              targetStatus,
            ).close;
          case TunnelType.dynamic:
            final proxy = await client.forwardDynamic(
              bindHost: bind.address,
              bindPort: rule.bindPort,
            );
            if (!current()) {
              await proxy.close();
              return;
            }
            instance._closeForward = proxy.close;
        }
        instance.status = TunnelStatus.running;
      } catch (error) {
        if (rule.type == TunnelType.remote &&
            connection.client == client &&
            (error is TimeoutException ||
                instance.status == TunnelStatus.stopping)) {
          instance.status = TunnelStatus.failed;
          instance.failure = TunnelFailure.stopUnconfirmed;
          return;
        }
        if (current()) {
          instance.status = TunnelStatus.failed;
          instance.failure =
              (error is SocketException &&
                      (error.osError?.errorCode == 48 ||
                          error.osError?.errorCode == 98)) ||
                  _connections.any(
                    (c) => c.tunnels.any(
                      (other) =>
                          other.status == TunnelStatus.running &&
                          other.rule.type != TunnelType.remote &&
                          other.rule.bindPort == rule.bindPort &&
                          TunnelRule.bindAddress(other.rule.bindHost) ==
                              TunnelRule.bindAddress(rule.bindHost),
                    ),
                  )
              ? TunnelFailure.occupied
              : TunnelFailure.bind;
        }
      } finally {
        _releaseUnused(connection);
        _notify();
      }
    }

    instance._opening = open();
    _notify();
    await instance._opening;
  }

  Future<void> _settleLateRemote(
    SshConnection connection,
    SSHClient client,
    SSHRemoteForward? grant,
    TunnelInstance instance,
  ) async {
    try {
      if (grant != null) {
        await RemoteForward(client, grant, instance.rule, (_) {}).close();
      }
      if (connection.client == client &&
          identical(connection.tunnel(instance.rule.id), instance)) {
        instance.failure = TunnelFailure.denied;
        _releaseUnused(connection);
        _notify();
      }
    } catch (_) {
      // The connection still owns an unconfirmed listener; only disconnect is safe.
    }
  }

  Future<void> stopTunnel(SshConnection connection, String id) async {
    final instance = connection.tunnel(id);
    if (instance == null || instance.failure == TunnelFailure.stopUnconfirmed) {
      return;
    }
    final client = connection.client;
    instance.status = TunnelStatus.stopping;
    _notify();
    try {
      await instance._close();
    } catch (_) {
      if (connection.client != null && connection.client == client) {
        instance.status = TunnelStatus.failed;
        instance.failure = TunnelFailure.stopUnconfirmed;
      }
    } finally {
      if (identical(connection.tunnel(id), instance) &&
          instance.failure != TunnelFailure.stopUnconfirmed) {
        connection._tunnels.remove(id);
      }
      _releaseUnused(connection);
      _notify();
    }
  }

  SftpSession createSftp(
    HostProfile host, {
    SshConnection? reuse,
    String path = '.',
  }) {
    final connection = reuse ?? SshConnection(host);
    if (reuse == null) _connections.add(connection);
    final session = SftpSession(connection, path: path);
    _directories.add(session);
    _notify();
    if (connection.status == ConnectionStatus.connected) {
      unawaited(openSftp(session));
    }
    return session;
  }

  void retainTransfer(String id, SshConnection connection) =>
      _transfers[id] = connection;

  SshConnection restoreTransferConnection(HostProfile host) {
    final connection = SshConnection(host)
      ..status = ConnectionStatus.disconnected;
    _connections.add(connection);
    return connection;
  }

  void releaseTransfer(String id) {
    final connection = _transfers.remove(id);
    if (connection != null) _releaseUnused(connection);
  }

  Future<void> openSftp(SftpSession session) async {
    final previous = session.client;
    session.client = null;
    if (previous != null) {
      unawaited(previous.close().catchError((Object _) {}));
    }
    final generation = session.connection._generation;
    final opening = ++session._opening;
    bool current() =>
        !_disposed &&
        _directories.contains(session) &&
        session.connection._generation == generation &&
        session._opening == opening;
    session.loading = true;
    session.failure = null;
    _notify();
    try {
      final pending = session.connection.client!.sftp();
      unawaited(
        pending.then((client) {
          if (!current()) unawaited(client.close());
        }, onError: (Object _) {}),
      );
      final client = await pending.timeout(const Duration(seconds: 20));
      if (!current()) return;
      session.client = client;
      await navigate(session, session.path);
    } catch (error) {
      if (current()) {
        ++session._opening;
        session.loading = false;
        session.failure = fileFailure(error);
        _notify();
      }
    }
  }

  Future<void> navigate(SftpSession session, String path) async {
    final client = session.client;
    if (client == null) return;
    final request = ++session._request;
    bool current() =>
        !_disposed &&
        _directories.contains(session) &&
        session.client == client &&
        request == session._request;
    session.loading = true;
    session.failure = null;
    _notify();
    try {
      final absolute = await client
          .absolute(path)
          .timeout(const Duration(seconds: 30));
      final entries = await client
          .listdir(absolute)
          .timeout(const Duration(seconds: 30));
      entries.removeWhere(
        (e) =>
            e.filename == '.' ||
            e.filename == '..' ||
            e.filename.contains('/') ||
            e.filename.contains('\u0000'),
      );
      // Links remain links; following one is an explicit navigation operation.
      entries.sort((a, b) {
        if (a.attr.isDirectory != b.attr.isDirectory) {
          return a.attr.isDirectory ? -1 : 1;
        }
        return a.filename.toLowerCase().compareTo(b.filename.toLowerCase());
      });
      if (!current()) return;
      session.path = absolute;
      session.entries = entries;
    } catch (error) {
      if (current()) {
        session.failure = fileFailure(error);
        if (error is SftpAbortError) {
          session.client = null;
          session.loading = false;
          _notify();
        }
      }
    } finally {
      if (current()) {
        session.loading = false;
        _notify();
      }
    }
  }

  void closeSftp(SftpSession session) {
    _directories.remove(session);
    final client = session.client;
    session.client = null;
    ++session._request;
    if (client != null) unawaited(client.close().catchError((Object _) {}));
    _releaseUnused(session.connection);
    _notify();
  }

  void _releaseUnused(SshConnection connection) {
    if (!_connections.contains(connection)) return;
    if (_sessions.any((s) => s.connection == connection) ||
        _directories.any((s) => s.connection == connection) ||
        _transfers.containsValue(connection) ||
        connection._tunnelViews > 0 ||
        connection.tunnels.any((tunnel) => tunnel.active)) {
      return;
    }
    if (connection.status != ConnectionStatus.disconnected) {
      disconnect(connection);
    }
    if (!connection.tunnels.any((t) => t.status == TunnelStatus.interrupted)) {
      _connections.remove(connection);
    }
  }

  TerminalSession create(HostProfile host) {
    final connection = SshConnection(host);
    _connections.add(connection);
    final session = TerminalSession(connection);
    _sessions.add(session);
    notifyListeners();
    return session;
  }

  Future<void> connect(
    SshConnection connection,
    ConnectionPrompts prompts, {
    String? password,
    Map<String, String> hopPasswords = const {},
  }) {
    if (_disposed || !_connections.contains(connection)) return Future.value();
    if (connection.status == ConnectionStatus.connected) return Future.value();
    if (connection._attempt != null) return connection._attempt!;
    final attempt = _connect(connection, prompts, password, hopPasswords);
    connection._attempt = attempt;
    return attempt.whenComplete(() => connection._attempt = null);
  }

  Future<void> _connect(
    SshConnection connection,
    ConnectionPrompts prompts,
    String? password,
    Map<String, String> hopPasswords,
  ) async {
    _release(connection);
    final generation = ++connection._generation;
    connection.status = ConnectionStatus.connecting;
    connection.failure = null;
    connection.socketErrorCode = null;
    connection.failedPathIndex = null;
    _notify();
    bool current() =>
        !_disposed &&
        _connections.contains(connection) &&
        connection._generation == generation;
    try {
      final pending = _authenticatePath(
        connection,
        prompts,
        current,
        password: password,
        hopPasswords: hopPasswords,
      );
      password = null;
      final client = await pending;
      if (!current()) {
        unawaited(_closeClient(client));
        return;
      }
      connection.client = client;
      connection.status = ConnectionStatus.connected;
      connection.everConnected = true;
      _notify();
      for (final session
          in _sessions.where((s) => s.connection == connection).toList()) {
        await openShell(session);
      }
      for (final session
          in _directories.where((s) => s.connection == connection).toList()) {
        await openSftp(session);
      }
      if (!current()) return;
      connection._heartbeat = Timer.periodic(
        const Duration(seconds: 20),
        (_) => check(connection),
      );
    } catch (error) {
      final (failure, code) = _classifyConnectionError(error);
      if (current()) _fail(connection, failure, socketErrorCode: code);
    } finally {
      password = null;
    }
  }

  (ConnectionFailure, int?) _classifyConnectionError(Object error) {
    Object cause = error;
    if (cause is SSHAuthAbortError) cause = cause.reason ?? cause;
    if (cause is SSHSocketError) cause = cause.error;
    final code = cause is SocketException ? cause.osError?.errorCode : null;
    final failure = switch (cause) {
      _ConnectionRejected(:final reason) => reason,
      SSHChannelOpenError(code: 1) => ConnectionFailure.forwardingDenied,
      SSHChannelOpenError(code: 2) => ConnectionFailure.unreachable,
      SSHChannelOpenError() => ConnectionFailure.channel,
      SocketException() => switch ((Platform.isIOS || Platform.isMacOS, code)) {
        (_, 1 || 13) => ConnectionFailure.networkPermission,
        (true, 61) || (false, 111) => ConnectionFailure.refused,
        (true, 51 || 65) ||
        (false, 101 || 113) => ConnectionFailure.unreachable,
        (true, 60) || (false, 110) => ConnectionFailure.timeout,
        _ => ConnectionFailure.network,
      },
      TimeoutException() => ConnectionFailure.timeout,
      SSHHandshakeError() ||
      SSHInternalError() ||
      SSHPacketError() => ConnectionFailure.handshake,
      SSHAuthError() => ConnectionFailure.authentication,
      _ => ConnectionFailure.network,
    };
    return (failure, code);
  }

  Future<(ConnectionFailure, int?)?> testPath(
    HostProfile host,
    ConnectionPrompts prompts, {
    String? password,
    Map<String, String> hopPasswords = const {},
    Set<String> ignoreSavedPasswords = const {},
    required bool Function() active,
  }) async {
    final owner = SshConnection(host);
    try {
      await _authenticatePath(
        owner,
        prompts,
        () => !_disposed && active(),
        password: password,
        hopPasswords: hopPasswords,
        rememberPasswords: false,
        ignoreSavedPasswords: ignoreSavedPasswords,
      );
      return null;
    } catch (error) {
      return (_classifyConnectionError(error).$1, owner.failedPathIndex);
    } finally {
      for (final client in owner._chain.reversed) {
        await _closeClient(client);
      }
      owner._chain.clear();
    }
  }

  Future<SSHClient> _authenticatePath(
    SshConnection owner,
    ConnectionPrompts prompts,
    bool Function() current, {
    String? password,
    required Map<String, String> hopPasswords,
    bool rememberPasswords = true,
    Set<String> ignoreSavedPasswords = const {},
  }) async {
    final entered = Map.of(hopPasswords);
    hopPasswords = const {};
    final hops = resolveJumpPath(owner.host, findHost);
    if (hops == null) {
      throw const _ConnectionRejected(ConnectionFailure.jumpHost);
    }
    final path = [...hops, owner.host];
    owner.pathHopCount = hops.length;
    SSHClient? gateway;
    try {
      for (var i = 0; i < path.length; i++) {
        if (!current()) {
          throw const _ConnectionRejected(ConnectionFailure.cancelled);
        }
        final host = path[i];
        final isTarget = i == hops.length;
        owner.failedPathIndex = hops.isEmpty && rememberPasswords ? null : i;
        final pending = _dial(
          owner,
          host,
          prompts,
          current,
          gateway,
          isTarget ? password : entered.remove(host.id),
          isTarget: isTarget,
          rememberPasswords: rememberPasswords,
          useSavedPassword: !ignoreSavedPasswords.contains(host.id),
        );
        if (isTarget) password = null;
        gateway = await pending;
      }
      owner.failedPathIndex = null;
      owner._resolvedHops = hops;
      return gateway!;
    } finally {
      entered.clear();
      password = null;
    }
  }

  Future<SSHClient> _dial(
    SshConnection owner,
    HostProfile host,
    ConnectionPrompts prompts,
    bool Function() current,
    SSHClient? gateway,
    String? initialPassword, {
    required bool isTarget,
    required bool rememberPasswords,
    required bool useSavedPassword,
  }) async {
    final step = owner.failedPathIndex == null
        ? null
        : (index: owner.failedPathIndex!, hopCount: owner.pathHopCount);
    if (host.authentication == Authentication.key &&
        (credentials == null || unlockKey == null || host.keyId == null)) {
      throw const _ConnectionRejected(ConnectionFailure.unsupportedKey);
    }
    SSHSocket socket;
    if (gateway != null) {
      final pending = gateway.forwardLocal(host.address, host.port);
      var expired = false;
      unawaited(
        pending.then((channel) {
          if (expired) channel.destroy();
        }, onError: (Object _) {}),
      );
      socket = await pending.timeout(
        const Duration(seconds: 20),
        onTimeout: () {
          expired = true;
          throw TimeoutException('Opening forwarded SSH channel');
        },
      );
    } else if (host.proxy case final proxy? when proxy.valid) {
      final proxyPass =
          proxy.username != null && proxy.username!.trim().isNotEmpty
          ? await credentials?.proxyPassword(host.id)
          : null;
      socket = await connectThroughProxy(
        proxy: proxy,
        targetHost: host.address,
        targetPort: host.port,
        password: proxyPass,
        timeout: const Duration(seconds: 20),
      );
    } else {
      socket = await SSHSocket.connect(
        host.address,
        host.port,
        timeout: const Duration(seconds: 20),
      );
    }
    if (!current()) {
      socket.destroy();
      throw const _ConnectionRejected(ConnectionFailure.cancelled);
    }
    var round = 0;
    ConnectionFailure? rejected;
    SSHIdentity? identity;
    if (host.authentication == Authentication.key) {
      try {
        identity = credentials!.identity(
          host.keyId!,
          (key, failed) async {
            final answer = await unlockKey!(
              key,
              failed,
              rememberPasswords,
              step,
            );
            if (answer == null) rejected = ConnectionFailure.cancelled;
            return answer == null
                ? null
                : (answer.$1, rememberPasswords && answer.$2);
          },
          current,
          onFailure: (failure) {
            rejected = switch (failure) {
              KeyMaterialFailure.cancelled => ConnectionFailure.cancelled,
              KeyMaterialFailure.storage => ConnectionFailure.storage,
              KeyMaterialFailure.missing => ConnectionFailure.unsupportedKey,
              _ => ConnectionFailure.authentication,
            };
          },
        );
      } catch (_) {
        socket.destroy();
        throw const _ConnectionRejected(ConnectionFailure.unsupportedKey);
      }
    }
    var usedSavedPassword = false;
    final client = SSHClient(
      socket,
      username: host.username,
      identities: identity == null ? null : [identity],
      keepAliveInterval: null,
      onVerifyHostKey: (algorithm, fingerprint) async {
        if (!current()) return false;
        final candidate = KnownHostInfo(
          address: host.address,
          port: host.port,
          algorithm: algorithm,
          fingerprint: utf8.decode(fingerprint),
        );
        final previous = knownHosts.find(host.address, host.port);
        if (previous?.algorithm == algorithm &&
            previous?.fingerprint == candidate.fingerprint) {
          if (isTarget) {
            owner.hostKey = '$algorithm:${candidate.fingerprint}';
          }
          return current();
        }
        final decision = await prompts.trust(candidate, previous, step: step);
        if (!current()) return false;
        final accepted = previous == null
            ? decision == TrustDecision.once || decision == TrustDecision.save
            : decision == TrustDecision.replace;
        if (!accepted) {
          rejected = ConnectionFailure.trust;
          return false;
        }
        if (decision != TrustDecision.once) await knownHosts.save(candidate);
        if (isTarget) {
          owner.hostKey = '$algorithm:${candidate.fingerprint}';
        }
        return current();
      },
      onPasswordRequest: host.authentication == Authentication.password
          ? () async {
              if (!current()) return null;
              String? answer;
              if (initialPassword != null) {
                answer = initialPassword;
                initialPassword = null;
              } else if (host.useEmptyPassword) {
                answer = '';
              } else {
                if (useSavedPassword &&
                    !usedSavedPassword &&
                    credentials != null) {
                  usedSavedPassword = true;
                  try {
                    answer = await credentials!.password(host);
                  } catch (_) {
                    rejected = ConnectionFailure.storage;
                    return null;
                  }
                }
                try {
                  if (answer == null) {
                    final response = await prompts.password(
                      host,
                      canRemember: rememberPasswords,
                      step: step,
                    );
                    if (!current()) return null;
                    answer = response?.$1;
                    if (rememberPasswords && response?.$2 == true) {
                      await credentials?.savePassword(host, answer);
                    }
                  }
                } catch (_) {
                  rejected = ConnectionFailure.storage;
                  return null;
                }
              }
              if (answer == null) rejected = ConnectionFailure.cancelled;
              return current() ? answer : null;
            }
          : null,
      onUserInfoRequest:
          host.authentication == Authentication.keyboardInteractive
          ? (request) async {
              if (!current()) return null;
              if (request.prompts.isEmpty) return <String>[];
              final answer = await prompts.challenge(
                host,
                request,
                ++round,
                step: step,
              );
              if (answer == null) rejected = ConnectionFailure.cancelled;
              return current() ? answer : null;
            }
          : null,
    );
    owner._chain.add(client);
    unawaited(
      client.done.then(
        (_) {
          if (current() && owner.status == ConnectionStatus.connected) {
            _fail(owner, ConnectionFailure.network);
          }
        },
        onError: (Object _) {
          if (current() && owner.status == ConnectionStatus.connected) {
            _fail(owner, ConnectionFailure.network);
          }
        },
      ),
    );
    try {
      await client.authenticated.timeout(const Duration(minutes: 3));
      if (!current()) {
        throw const _ConnectionRejected(ConnectionFailure.cancelled);
      }
      return client;
    } catch (_) {
      if (rejected != null) throw _ConnectionRejected(rejected!);
      rethrow;
    } finally {
      initialPassword = null;
    }
  }

  Future<TerminalSession> newShell(SshConnection connection) async {
    final session = TerminalSession(connection);
    _sessions.add(session);
    _notify();
    await openShell(session);
    return session;
  }

  Future<void> openShell(TerminalSession session) async {
    final connection = session.connection;
    if (session.opening || connection.status != ConnectionStatus.connected) {
      return;
    }
    session.opening = true;
    session.exited = false;
    session.failure = null;
    session.exitCode = null;
    final generation = connection._generation;
    _closeChannel(session);
    session._interruptedTransfer = null;
    _notify();
    bool current() =>
        !_disposed &&
        _sessions.contains(session) &&
        connection._generation == generation;
    try {
      final pending = connection.client!.shell(
        pty: SSHPtyConfig(
          type: 'xterm-256color',
          width: session.terminal.viewWidth,
          height: session.terminal.viewHeight,
        ),
      );
      var expired = false;
      unawaited(
        pending.then((channel) {
          if (expired) channel.close();
        }, onError: (Object _) {}),
      );
      final channel = await pending.timeout(
        const Duration(seconds: 20),
        onTimeout: () {
          expired = true;
          throw TimeoutException('Opening SSH terminal');
        },
      );
      if (!current()) {
        channel.close();
        return;
      }
      session._channel = channel;
      final files = TerminalFileChannel(
        stdout: channel.stdout,
        send: channel.write,
        terminal: (text) {
          if (current() && session._channel == channel) {
            session.terminal.write(text);
          }
        },
        localFiles: () => localFiles?.call(),
        source: connection.host.name,
        changed: () {
          if (current() && session._channel == channel) _notify();
        },
      );
      session._fileChannel = files;
      session.terminal.inputEnabled = true;
      session.terminal.onOutput = (data) {
        if (!current() || !session.terminal.inputEnabled || files.busy) return;
        _routeTerminalInput(session, data, (text) {
          if (!current() || !session.terminal.inputEnabled || files.busy) {
            return;
          }
          try {
            channel.write(Uint8List.fromList(utf8.encode(text)));
          } catch (_) {
            _fail(connection, ConnectionFailure.network);
          }
        });
      };
      session.terminal.onResize = (width, height, pixelWidth, pixelHeight) {
        if (!current() || !session.terminal.inputEnabled) return;
        try {
          channel.resizeTerminal(width, height, pixelWidth, pixelHeight);
        } catch (_) {
          _fail(connection, ConnectionFailure.network);
        }
      };
      unawaited(
        files.run().catchError((Object _) {
          if (current() && session._channel == channel) {
            _fail(connection, ConnectionFailure.network);
          }
        }),
      );
      session._stderr = channel.stderr
          .cast<List<int>>()
          .transform(const Utf8Decoder(allowMalformed: true))
          .listen(
            (text) {
              if (current() && session._channel == channel) {
                session.terminal.write(text);
              }
            },
            onError: (Object _) {
              if (current() && session._channel == channel) {
                _fail(connection, ConnectionFailure.network);
              }
            },
          );
      unawaited(
        channel.done.then(
          (_) {
            if (!current() || session._channel != channel) return;
            session.terminal.inputEnabled = false;
            session.terminal.clearModifiers();
            session.exited = true;
            session.exitCode = channel.exitCode;
            _notify();
          },
          onError: (Object _) {
            if (current()) _fail(connection, ConnectionFailure.network);
          },
        ),
      );
    } catch (_) {
      if (current()) {
        session.exited = true;
        session.failure = ConnectionFailure.channel;
      }
    } finally {
      session.opening = false;
      _notify();
    }
  }

  TerminalSession openTelnet(TelnetProfile profile) {
    final carrier = SshConnection(
      HostProfile(
        id: profile.id,
        name: profile.name,
        address: profile.address,
        port: profile.port,
        username: '',
        authentication: Authentication.password,
        groupId: profile.groupId,
      ),
      protocol: SessionProtocol.telnet,
    );
    _connections.add(carrier);
    final session = TerminalSession(carrier, telnetProfile: profile);
    _sessions.add(session);
    _notify();
    unawaited(reconnectTelnet(session));
    return session;
  }

  Future<void> reconnectTelnet(TerminalSession session) async {
    final profile = session.telnetProfile;
    if (profile == null || !_sessions.contains(session)) return;
    final connection = session.connection;
    final generation = ++connection._generation;
    bool current() =>
        !_disposed &&
        _sessions.contains(session) &&
        connection._generation == generation;
    _closeChannel(session);
    connection.status = ConnectionStatus.connecting;
    connection.failure = null;
    connection.socketErrorCode = null;
    session.opening = true;
    session.exited = false;
    session.exitCode = null;
    session.failure = null;
    session.telnetFailure = null;
    _notify();
    try {
      final client = await TelnetClient.connect(
        host: profile.address,
        port: profile.port,
        inputLineEnding: profile.inputLineEnding,
        outputLineEnding: profile.outputLineEnding,
        columns: session.terminal.viewWidth,
        rows: session.terminal.viewHeight,
      );
      if (!current()) {
        unawaited(client.close());
        return;
      }
      session._telnet = client;
      connection.status = ConnectionStatus.connected;
      connection.everConnected = true;
      session.terminal.inputEnabled = true;
      session.terminal.onOutput = (text) {
        if (!current() || !session.terminal.inputEnabled) return;
        _routeTerminalInput(session, text, (data) {
          if (!current() || !session.terminal.inputEnabled) return;
          client.sendText(data);
        });
      };
      session.terminal.onResize = (width, height, _, _) {
        if (current() && session.terminal.inputEnabled) {
          client.resize(width, height);
        }
      };
      session._telnetOut = client.stdout.listen((bytes) {
        if (current() && session._telnet == client) {
          session.terminal.write(utf8.decode(bytes, allowMalformed: true));
        }
      });
      unawaited(
        client.done.whenComplete(() {
          if (!current() || session._telnet != client) return;
          session.terminal.inputEnabled = false;
          session.terminal.clearModifiers();
          session.exited = true;
          connection.status = ConnectionStatus.disconnected;
          _notify();
        }),
      );
    } on TelnetException catch (e) {
      if (current()) {
        session.telnetFailure = e.failure;
        connection.socketErrorCode = e.socketErrorCode;
        connection.status = ConnectionStatus.disconnected;
        connection.failure = switch (e.failure) {
          TelnetFailure.timeout => ConnectionFailure.timeout,
          TelnetFailure.refused => ConnectionFailure.refused,
          TelnetFailure.unreachable => ConnectionFailure.unreachable,
          TelnetFailure.network => ConnectionFailure.network,
        };
      }
    } catch (_) {
      if (current()) {
        session.telnetFailure = TelnetFailure.network;
        connection.status = ConnectionStatus.disconnected;
        connection.failure = ConnectionFailure.network;
      }
    } finally {
      if (current()) {
        session.opening = false;
        _notify();
      }
    }
  }

  TerminalSession? openBle(BleProfile profile) {
    final deviceKey = profile.deviceId.trim().toLowerCase();
    final existing = _sessions
        .where(
          (session) =>
              session.protocol == SessionProtocol.ble &&
              session.bleProfile?.deviceId.trim().toLowerCase() == deviceKey,
        )
        .firstOrNull;
    if (existing != null) {
      if (!existing.exited) return null;
      // A dead link for the same device is reused so tapping the host
      // reconnects the existing terminal instead of being blocked as
      // "already open". The freshest saved profile wins, including its
      // display identity in session titles.
      existing.bleProfile = profile;
      existing.connection.host = _bleHost(profile);
      unawaited(reconnectBle(existing));
      return existing;
    }
    final carrier = SshConnection(
      _bleHost(profile),
      protocol: SessionProtocol.ble,
    );
    _connections.add(carrier);
    final session = TerminalSession(carrier, bleProfile: profile);
    _sessions.add(session);
    _notify();
    unawaited(reconnectBle(session));
    return session;
  }

  HostProfile _bleHost(BleProfile profile) => HostProfile(
    id: profile.id,
    name: profile.name,
    address: profile.deviceName.trim().isEmpty
        ? profile.deviceId
        : profile.deviceName,
    port: 0,
    username: '',
    authentication: Authentication.password,
    groupId: profile.groupId,
  );

  Future<void> reconnectBle(TerminalSession session) async {
    final profile = session.bleProfile;
    if (profile == null || !_sessions.contains(session)) return;
    final connection = session.connection;
    final generation = ++connection._generation;
    bool current() =>
        !_disposed &&
        _sessions.contains(session) &&
        connection._generation == generation;
    _closeChannel(session);
    connection.status = ConnectionStatus.connecting;
    connection.failure = null;
    connection.socketErrorCode = null;
    session.opening = true;
    session.exited = false;
    session.exitCode = null;
    session.failure = null;
    session.bleFailure = null;
    _notify();
    final attempt = Object();
    session._bleAttempt = attempt;
    BleConnection? link;
    try {
      if (!isBleDeviceIdForCurrentPlatform(profile.deviceId)) {
        throw const BleException(BleFailure.deviceIdMismatch);
      }
      final codec = BleStreamCodec(profile);
      session._bleCodec = codec;
      link = await BleConnection.connect(
        profile,
        onData: (bytes) {
          if (current() && identical(session._bleAttempt, attempt)) {
            final text = codec.decodeOutput(bytes);
            if (text.isNotEmpty) session.terminal.write(text);
          }
        },
        onClosed: () {
          if (!current() || !identical(session._bleAttempt, attempt)) return;
          _markBleFailed(session, BleFailure.disconnected);
          _notify();
        },
      );
      if (!current() || !identical(session._bleAttempt, attempt)) {
        unawaited(link.close());
        link = null;
        return;
      }
      session._ble = link;
      connection.status = ConnectionStatus.connected;
      connection.everConnected = true;
      session.terminal.inputEnabled = true;
      session.terminal.onOutput = (text) {
        if (!current() ||
            !identical(session._bleAttempt, attempt) ||
            !session.terminal.inputEnabled) {
          return;
        }
        _routeTerminalInput(session, text, (data) {
          _forwardBleInput(session, data, attempt);
        });
      };
      session.terminal.onResize = null;
    } on BleException catch (e) {
      if (current()) {
        _markBleFailed(session, e.failure);
      }
    } catch (_) {
      if (current()) {
        _markBleFailed(session, BleFailure.connectFailed);
      }
    } finally {
      if (link != null && !identical(session._ble, link)) {
        unawaited(link.close());
      }
      if (current()) {
        session.opening = false;
        _notify();
      }
    }
  }

  void _markBleFailed(TerminalSession session, BleFailure failure) {
    _microcon.onLinkClosed(session.id);
    session._bleAttempt = null;
    session._bleCodec?.dispose();
    session._bleCodec = null;
    session._ble = null;
    session.terminal.inputEnabled = false;
    session.terminal.clearModifiers();
    session.exited = true;
    session.bleFailure = failure;
    session.connection.status = ConnectionStatus.disconnected;
  }

  Future<void> _failBle(
    TerminalSession session,
    BleConnection link,
    Object attempt,
    BleFailure failure,
  ) async {
    if (!identical(session._bleAttempt, attempt)) return;
    _markBleFailed(session, failure);
    _notify();
    await link.close();
  }

  TerminalSession openMosh(MoshProfile profile, ConnectionPrompts prompts) {
    final carrier = SshConnection(
      profile.toBootstrapHost(),
      protocol: SessionProtocol.mosh,
    );
    _connections.add(carrier);
    final session = TerminalSession(carrier, moshProfile: profile);
    _sessions.add(session);
    _notify();
    unawaited(reconnectMosh(session, prompts));
    return session;
  }

  Future<void> reconnectMosh(
    TerminalSession session,
    ConnectionPrompts prompts,
  ) async {
    final profile = session.moshProfile;
    if (profile == null || !_sessions.contains(session)) return;
    final connection = session.connection;
    final generation = ++connection._generation;
    bool current() =>
        !_disposed &&
        _sessions.contains(session) &&
        connection._generation == generation;
    _closeChannel(session);
    connection.status = ConnectionStatus.connecting;
    connection.failure = null;
    connection.socketErrorCode = null;
    session.opening = true;
    session.exited = false;
    session.exitCode = null;
    session.failure = null;
    session.moshFailure = null;
    session.moshLinkState = MoshLinkState.connecting;
    _notify();
    SSHClient? bootstrapClient;
    try {
      bootstrapClient = await _dial(
        connection,
        profile.toBootstrapHost(),
        prompts,
        current,
        null,
        null,
        isTarget: true,
        rememberPasswords: true,
        useSavedPassword: true,
      );
      if (!current()) return;
      final execChannel = await bootstrapClient.execute(
        buildMoshBootstrapCommand(profile),
      );
      final stdoutBytes = <int>[];
      final stderrBytes = <int>[];
      await Future.wait([
        execChannel.stdout.forEach(stdoutBytes.addAll),
        execChannel.stderr.forEach(stderrBytes.addAll),
        execChannel.done,
      ]).timeout(const Duration(seconds: 15));
      final exitCode = execChannel.exitCode;
      final clientToClose = bootstrapClient;
      bootstrapClient = null;
      unawaited(_closeClient(clientToClose));
      if (!current()) return;

      final server = parseMoshBootstrapOutput(
        stdout: utf8.decode(stdoutBytes, allowMalformed: true),
        stderr: utf8.decode(stderrBytes, allowMalformed: true),
        exitCode: exitCode,
        connectHost: profile.udpHostOverride?.trim().isNotEmpty == true
            ? profile.udpHostOverride!.trim()
            : profile.address,
      );
      final mosh = await MoshClientSession.connect(
        server: server,
        ipFamily: profile.ipFamily,
        columns: session.terminal.viewWidth,
        rows: session.terminal.viewHeight,
      );
      if (!current()) {
        unawaited(mosh.close());
        return;
      }
      session._mosh = mosh;
      session.moshLinkState = mosh.state;
      connection.status = ConnectionStatus.connected;
      connection.everConnected = true;
      session.terminal.inputEnabled = true;
      session.terminal.onOutput = (text) {
        if (!current() || !session.terminal.inputEnabled) return;
        _routeTerminalInput(session, text, (data) {
          if (!current() || !session.terminal.inputEnabled) return;
          mosh.send(utf8.encode(data));
        });
      };
      session.terminal.onResize = (width, height, _, _) {
        if (current() && session.terminal.inputEnabled) {
          mosh.resize(width, height);
        }
      };
      session._moshOut = mosh.stdout.listen((bytes) {
        if (current() && session._mosh == mosh) {
          session.terminal.write(utf8.decode(bytes, allowMalformed: true));
        }
      });
      session._moshStateSub = mosh.states.listen((state) {
        if (current() && session._mosh == mosh) {
          session.moshLinkState = state;
          _notify();
        }
      });
      unawaited(
        mosh.done.whenComplete(() {
          if (!current() || session._mosh != mosh) return;
          session.terminal.inputEnabled = false;
          session.terminal.clearModifiers();
          session.moshLinkState = MoshLinkState.closed;
          session.exited = true;
          connection.status = ConnectionStatus.disconnected;
          _notify();
        }),
      );
    } on MoshLaunchException catch (e) {
      if (current()) {
        session.moshFailure = e.failure;
        session.moshLinkState = MoshLinkState.closed;
        connection.status = ConnectionStatus.disconnected;
      }
    } catch (e) {
      if (current()) {
        final (failure, code) = _classifyConnectionError(e);
        connection.failure = failure;
        connection.socketErrorCode = code;
        session.moshFailure = failure == ConnectionFailure.cancelled
            ? MoshLaunchFailure.cancelled
            : MoshLaunchFailure.sshFailed;
        session.moshLinkState = MoshLinkState.closed;
        connection.status = ConnectionStatus.disconnected;
      }
    } finally {
      if (bootstrapClient != null) {
        unawaited(_closeClient(bootstrapClient));
      }
      if (current()) {
        session.opening = false;
        _notify();
      }
    }
  }

  void rehomeMoshSessions() {
    for (final session in _sessions) {
      final mosh = session._mosh;
      if (mosh != null && !session.exited) {
        unawaited(mosh.rehome().catchError((Object _) {}));
      }
    }
  }

  Future<void> check(SshConnection connection) async {
    if (connection.protocol != SessionProtocol.ssh ||
        connection._probing ||
        connection.status != ConnectionStatus.connected) {
      return;
    }
    connection._probing = true;
    final generation = connection._generation;
    try {
      await connection.client!.ping().timeout(const Duration(seconds: 10));
    } catch (_) {
      if (connection._generation == generation) {
        _fail(connection, ConnectionFailure.network);
      }
    } finally {
      connection._probing = false;
    }
  }

  void checkAll() {
    for (final connection in _connections) {
      unawaited(check(connection));
    }
    rehomeMoshSessions();
  }

  void disconnect(SshConnection connection) {
    ++connection._generation;
    _release(connection);
    connection.status = ConnectionStatus.disconnected;
    connection.socketErrorCode = null;
    _notify();
  }

  void closeSession(TerminalSession session) {
    _sessions.remove(session);
    if (session.protocol == SessionProtocol.ble) {
      _microcon.removeTerminal(session.id);
    }
    _closeChannel(session);
    session.terminal.dispose();
    _releaseUnused(session.connection);
    _notify();
  }

  void _fail(
    SshConnection connection,
    ConnectionFailure failure, {
    int? socketErrorCode,
  }) {
    if (_disposed || !_connections.contains(connection)) return;
    ++connection._generation;
    _release(connection);
    connection.status = ConnectionStatus.disconnected;
    connection.failure = failure;
    connection.socketErrorCode = socketErrorCode;
    _notify();
  }

  void _closeChannel(TerminalSession session) {
    if (session.protocol == SessionProtocol.ble) {
      _microcon.onLinkClosed(session.id);
      _microcon.clearInput(session.id);
    }
    session.terminal.inputEnabled = false;
    session.terminal.clearModifiers();
    session.terminal.onOutput = null;
    session.terminal.onResize = null;
    final channel = session._channel;
    session._channel = null;
    final files = session._fileChannel;
    session._fileChannel = null;
    files?.close();
    session._interruptedTransfer =
        files?.transfer ?? session._interruptedTransfer;
    channel?.close();
    unawaited(session._stderr?.cancel());
    session._stderr = null;
    final telnet = session._telnet;
    session._telnet = null;
    unawaited(session._telnetOut?.cancel());
    session._telnetOut = null;
    if (telnet != null) unawaited(telnet.close());
    final mosh = session._mosh;
    session._mosh = null;
    unawaited(session._moshOut?.cancel());
    session._moshOut = null;
    unawaited(session._moshStateSub?.cancel());
    session._moshStateSub = null;
    if (mosh != null) unawaited(mosh.close());
    session._bleAttempt = null;
    session._bleCodec?.dispose();
    session._bleCodec = null;
    final ble = session._ble;
    session._ble = null;
    if (ble != null) unawaited(ble.close());
  }

  void _release(SshConnection connection) {
    connection._heartbeat?.cancel();
    connection._heartbeat = null;
    for (final instance in connection.tunnels.where(
      (tunnel) => tunnel.active,
    )) {
      instance.status = TunnelStatus.interrupted;
      instance.failure = null;
      unawaited(instance._close().catchError((Object _) {}));
    }
    for (final session in _sessions.where((s) => s.connection == connection)) {
      _closeChannel(session);
    }
    for (final session in _directories.where(
      (s) => s.connection == connection,
    )) {
      final client = session.client;
      session.client = null;
      ++session._request;
      session.loading = false;
      if (client != null) unawaited(client.close().catchError((Object _) {}));
    }
    for (final client in connection._chain.reversed) {
      unawaited(_closeClient(client));
    }
    connection._chain.clear();
    connection.client = null;
  }

  Future<void> _closeClient(SSHClient client) async {
    try {
      await client.close();
    } on SocketException {
      // A peer can disappear before channel-close packets are written.
      // Still release the transport when a graceful shutdown cannot finish.
      client.socket.destroy();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _microcon.dispose();
    for (final connection in _connections) {
      ++connection._generation;
      _release(connection);
    }
    for (final session in _sessions) {
      session.terminal.dispose();
    }
    super.dispose();
  }
}

class _ConnectionRejected implements Exception {
  const _ConnectionRejected(this.reason);
  final ConnectionFailure reason;
}
