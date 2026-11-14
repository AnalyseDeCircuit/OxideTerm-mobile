import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../terminal/mobile_terminal.dart';
import '../workspace/host_profile.dart';
import '../workspace/session_info.dart';
import 'known_hosts.dart';
import 'credentials.dart';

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
  channel,
  storage,
}

enum TrustDecision { once, save, replace }

abstract interface class ConnectionPrompts {
  Future<TrustDecision?> trust(KnownHostInfo current, KnownHostInfo? previous);
  Future<(String, bool)?> password(HostProfile host);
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
  int? socketErrorCode;
  bool everConnected = false;
  SSHClient? client;
  String? hostKey;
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
  });
  final Credentials? credentials;
  final Future<(String, bool)?> Function(PrivateKeyInfo, bool)? unlockKey;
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
    if (_sessions.any((s) => s.connection == connection) ||
        _directories.any((s) => s.connection == connection) ||
        _transfers.containsValue(connection)) {
      return;
    }
    disconnect(connection);
    _connections.remove(connection);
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
  }) {
    if (_disposed || !_connections.contains(connection)) return Future.value();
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
    connection.socketErrorCode = null;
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
    } on _ConnectionRejected catch (error) {
      if (current()) _fail(connection, error.reason);
    } catch (error) {
      Object cause = error;
      if (cause is SSHAuthAbortError) cause = cause.reason ?? cause;
      if (cause is SSHSocketError) cause = cause.error;
      final code = cause is SocketException ? cause.osError?.errorCode : null;
      final failure = switch (cause) {
        SocketException() => switch ((
          Platform.isIOS || Platform.isMacOS,
          code,
        )) {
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
      if (current()) _fail(connection, failure, socketErrorCode: code);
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
    if (host.authentication == Authentication.key &&
        (credentials == null || unlockKey == null || host.keyId == null)) {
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
    SSHIdentity? identity;
    if (host.authentication == Authentication.key) {
      try {
        identity = credentials!.identity(
          host.keyId!,
          (key, failed) async {
            final answer = await unlockKey!(key, failed);
            if (answer == null) rejected = ConnectionFailure.cancelled;
            return answer;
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
        final candidate = KnownHostInfo(
          address: host.address,
          port: host.port,
          algorithm: algorithm,
          fingerprint: utf8.decode(fingerprint),
        );
        final previous = knownHosts.find(host.address, host.port);
        if (previous?.algorithm == algorithm &&
            previous?.fingerprint == candidate.fingerprint) {
          if (host.id == owner.host.id) {
            owner.hostKey = '$algorithm:${candidate.fingerprint}';
          }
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
        if (host.id == owner.host.id) {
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
                if (!usedSavedPassword && credentials != null) {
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
                    final response = await prompts.password(host);
                    if (!current()) return null;
                    answer = response?.$1;
                    if (response?.$2 == true) {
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
    connection.socketErrorCode = null;
    _notify();
  }

  void closeSession(TerminalSession session) {
    _sessions.remove(session);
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
