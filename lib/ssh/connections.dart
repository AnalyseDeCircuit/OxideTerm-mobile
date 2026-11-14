import 'dart:async';
import 'dart:convert';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../terminal/mobile_terminal.dart';
import '../workspace/host_profile.dart';
import '../workspace/session_info.dart';
import 'known_hosts.dart';

enum ConnectionFailure {
  network,
  authentication,
  trust,
  cancelled,
  unsupportedKey,
  jumpHost,
  channel,
}

enum TrustDecision { once, save, replace }

abstract interface class ConnectionPrompts {
  Future<TrustDecision?> trust(KnownHostInfo current, KnownHostInfo? previous);
  Future<String?> password(HostProfile host);
  Future<List<String>?> challenge(
    HostProfile host,
    SSHUserInfoRequest request,
    int round,
  );
}

class SshConnection {
  SshConnection(this.host);
  final id = const Uuid().v4();
  final HostProfile host;
  ConnectionStatus status = ConnectionStatus.connecting;
  ConnectionFailure? failure;
  bool everConnected = false;
  SSHClient? client;
  final List<SSHClient> _chain = [];
  int _generation = 0;
  Future<void>? _attempt;
  Timer? _heartbeat;
  bool _probing = false;
}

class TerminalSession {
  TerminalSession(this.connection);
  final id = const Uuid().v4();
  final SshConnection connection;
  final terminal = MobileTerminal();
  SSHSession? _channel;
  final List<StreamSubscription<String>> _output = [];
  bool exited = false;
  int? exitCode;
  bool opening = false;
  ConnectionFailure? failure;
  TerminalSessionInfo get info => TerminalSessionInfo(
    id: id,
    connectionId: connection.id,
    host: connection.host,
    command: '',
    status: connection.status,
    exited: exited,
    exitCode: exitCode,
  );
}

/// Owns transports and their consumers independently of navigation routes.
class SshConnections extends ChangeNotifier {
  SshConnections({required this.knownHosts, required this.findHost});
  final KnownHosts knownHosts;
  final HostProfile? Function(String id) findHost;
  final List<SshConnection> _connections = [];
  final List<TerminalSession> _sessions = [];
  List<TerminalSession> get sessions => List.unmodifiable(_sessions);
  bool _disposed = false;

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
  }) {
    if (connection._attempt != null) return connection._attempt!;
    final attempt = _connect(connection, prompts, password);
    connection._attempt = attempt;
    return attempt.whenComplete(() => connection._attempt = null);
  }

  Future<void> _connect(
    SshConnection connection,
    ConnectionPrompts prompts,
    String? password,
  ) async {
    _release(connection);
    final generation = ++connection._generation;
    connection.status = ConnectionStatus.connecting;
    connection.failure = null;
    _notify();
    bool current() =>
        !_disposed &&
        _connections.contains(connection) &&
        connection._generation == generation;
    try {
      final pending = _dial(
        connection,
        connection.host,
        prompts,
        current,
        {},
        password,
      );
      password = null;
      final client = await pending;
      if (!current()) {
        client.close();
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
      if (!current()) return;
      connection._heartbeat = Timer.periodic(
        const Duration(seconds: 20),
        (_) => check(connection),
      );
    } on _ConnectionRejected catch (error) {
      if (current()) _fail(connection, error.reason);
    } on SSHAuthError {
      if (current()) _fail(connection, ConnectionFailure.authentication);
    } catch (_) {
      if (current()) _fail(connection, ConnectionFailure.network);
    } finally {
      password = null;
    }
  }

  Future<SSHClient> _dial(
    SshConnection owner,
    HostProfile host,
    ConnectionPrompts prompts,
    bool Function() current,
    Set<String> visited,
    String? initialPassword,
  ) async {
    if (!visited.add(host.id)) {
      throw const _ConnectionRejected(ConnectionFailure.jumpHost);
    }
    if (host.authentication == Authentication.key) {
      throw const _ConnectionRejected(ConnectionFailure.unsupportedKey);
    }
    SSHSocket socket;
    if (host.jumpHostId != null) {
      final jump = findHost(host.jumpHostId!);
      if (jump == null) {
        throw const _ConnectionRejected(ConnectionFailure.jumpHost);
      }
      final gateway = await _dial(owner, jump, prompts, current, visited, null);
      if (!current()) {
        throw const _ConnectionRejected(ConnectionFailure.cancelled);
      }
      socket = await gateway
          .forwardLocal(host.address, host.port)
          .timeout(const Duration(seconds: 20));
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
    final client = SSHClient(
      socket,
      username: host.username,
      keepAliveInterval: null,
      onVerifyHostKey: (algorithm, fingerprint) async {
        final candidate = KnownHostInfo(
          address: host.address,
          port: host.port,
          algorithm: algorithm,
          fingerprint: utf8.decode(fingerprint),
        );
        final previous = knownHosts.find(host.address, host.port);
        if (previous?.algorithm == algorithm &&
            previous?.fingerprint == candidate.fingerprint) {
          return current();
        }
        final decision = await prompts.trust(candidate, previous);
        if (!current()) return false;
        final accepted = previous == null
            ? decision == TrustDecision.once || decision == TrustDecision.save
            : decision == TrustDecision.replace;
        if (!accepted) {
          rejected = ConnectionFailure.trust;
          return false;
        }
        if (decision != TrustDecision.once) await knownHosts.save(candidate);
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
                answer = await prompts.password(host);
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
              final answer = await prompts.challenge(host, request, ++round);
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
      session.terminal.inputEnabled = true;
      session.terminal.onOutput = (data) {
        if (current() && session.terminal.inputEnabled) {
          try {
            channel.write(Uint8List.fromList(utf8.encode(data)));
          } catch (_) {
            _fail(connection, ConnectionFailure.network);
          }
        }
      };
      session.terminal.onResize = (width, height, pixelWidth, pixelHeight) {
        if (!current() || !session.terminal.inputEnabled) return;
        try {
          channel.resizeTerminal(width, height, pixelWidth, pixelHeight);
        } catch (_) {
          _fail(connection, ConnectionFailure.network);
        }
      };
      for (final stream in [channel.stdout, channel.stderr]) {
        session._output.add(
          stream
              .cast<List<int>>()
              .transform(const Utf8Decoder(allowMalformed: true))
              .listen(
                (text) {
                  if (current()) session.terminal.write(text);
                },
                onError: (Object _) {
                  if (current()) _fail(connection, ConnectionFailure.network);
                },
              ),
        );
      }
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

  Future<void> check(SshConnection connection) async {
    if (connection._probing ||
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
  }

  void disconnect(SshConnection connection) {
    ++connection._generation;
    _release(connection);
    connection.status = ConnectionStatus.disconnected;
    _notify();
  }

  void closeSession(TerminalSession session) {
    _sessions.remove(session);
    _closeChannel(session);
    session.terminal.dispose();
    if (!_sessions.any((s) => s.connection == session.connection)) {
      disconnect(session.connection);
      _connections.remove(session.connection);
    }
    _notify();
  }

  void _fail(SshConnection connection, ConnectionFailure failure) {
    if (_disposed || !_connections.contains(connection)) return;
    ++connection._generation;
    _release(connection);
    connection.status = ConnectionStatus.disconnected;
    connection.failure = failure;
    _notify();
  }

  void _closeChannel(TerminalSession session) {
    session.terminal.inputEnabled = false;
    session.terminal.clearModifiers();
    session.terminal.onOutput = null;
    session.terminal.onResize = null;
    final channel = session._channel;
    session._channel = null;
    channel?.close();
    for (final subscription in session._output) {
      unawaited(subscription.cancel());
    }
    session._output.clear();
  }

  void _release(SshConnection connection) {
    connection._heartbeat?.cancel();
    connection._heartbeat = null;
    for (final session in _sessions.where((s) => s.connection == connection)) {
      _closeChannel(session);
    }
    for (final client in connection._chain.reversed) {
      client.close();
    }
    connection._chain.clear();
    connection.client = null;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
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
