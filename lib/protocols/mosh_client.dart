import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dart_mosh/dart_mosh.dart';

import '../workspace/mosh_profile.dart';

enum MoshLaunchFailure {
  sshFailed,
  serverNotFound,
  invalidBootstrap,
  udpNoResponse,
  network,
  cancelled,
}

enum MoshLinkState { connecting, connected, waitingForNetwork, closed }

class MoshLaunchException implements Exception {
  const MoshLaunchException(this.failure);
  final MoshLaunchFailure failure;

  @override
  String toString() => 'MoshLaunchException($failure)';
}

/// Builds the shell-safe remote `mosh-server new` command from [profile].
String buildMoshBootstrapCommand(MoshProfile profile) {
  final (portStart, portEnd) = switch (profile.udpPort.mode) {
    MoshUdpPortMode.automatic => (moshDefaultServerPort, moshMaxServerPort),
    MoshUdpPortMode.fixed => (profile.udpPort.port!, profile.udpPort.port!),
    MoshUdpPortMode.range => (profile.udpPort.port!, profile.udpPort.endPort!),
  };
  final bootstrap = MoshSshBootstrap(
    serverBinary: profile.serverExecutable.trim().isEmpty
        ? MoshProfile.defaultServerExecutable
        : profile.serverExecutable.trim(),
    locale: profile.locale?.trim().isNotEmpty == true
        ? profile.locale!.trim()
        : 'en_US.UTF-8',
    serverPort: portStart,
    serverPortEnd: portEnd,
    udpBindIp: profile.udpHostOverride?.trim().isNotEmpty == true
        ? profile.udpHostOverride!.trim()
        : null,
  );
  return bootstrap.command();
}

/// Parses `mosh-server` stdout/stderr without leaking the session key in errors.
MoshServerConfig parseMoshBootstrapOutput({
  required String stdout,
  required String stderr,
  required int? exitCode,
  required String connectHost,
}) {
  final combined = '$stdout\n$stderr';
  try {
    final parsed = MoshServerConfig.parse(combined, host: connectHost);
    // Drop rawOutput so the ephemeral session key is not retained in diagnostics.
    return MoshServerConfig(
      host: parsed.host,
      port: parsed.port,
      key: parsed.key,
    );
  } on MoshException {
    final lower = combined.toLowerCase();
    if (exitCode == 127 ||
        lower.contains('command not found') ||
        lower.contains('not found') ||
        lower.contains('no such file or directory')) {
      throw const MoshLaunchException(MoshLaunchFailure.serverNotFound);
    }
    throw const MoshLaunchException(MoshLaunchFailure.invalidBootstrap);
  }
}

/// Resolves the UDP target address respecting [MoshIpFamily].
Future<InternetAddress> resolveMoshAddress(
  String host,
  MoshIpFamily family,
) async {
  final parsed = InternetAddress.tryParse(host);
  if (parsed != null) return parsed;
  final type = switch (family) {
    MoshIpFamily.auto => InternetAddressType.any,
    MoshIpFamily.ipv4 => InternetAddressType.IPv4,
    MoshIpFamily.ipv6 => InternetAddressType.IPv6,
  };
  try {
    final results = await InternetAddress.lookup(host, type: type);
    if (results.isEmpty) {
      throw const MoshLaunchException(MoshLaunchFailure.network);
    }
    return results.first;
  } on SocketException {
    throw const MoshLaunchException(MoshLaunchFailure.network);
  }
}

/// Manages an independent UDP Mosh session after SSH bootstrap completes.
class MoshClientSession {
  MoshClientSession._(this._session, {required this.staleThreshold}) {
    _stdoutSub = _session.stdout.listen((bytes) {
      _markAlive();
      if (!_stdout.isClosed) _stdout.add(Uint8List.fromList(bytes));
    });
    _ackSub = _session.echoAcks.listen((_) => _markAlive());
    _errSub = _session.errors.listen((_) {});
    _session.done.whenComplete(_onSessionDone);
  }

  final MoshSession _session;
  final Duration staleThreshold;
  final _stdout = StreamController<Uint8List>.broadcast();
  final _states = StreamController<MoshLinkState>.broadcast();
  late final StreamSubscription<List<int>> _stdoutSub;
  late final StreamSubscription<int> _ackSub;
  late final StreamSubscription<Object> _errSub;
  Timer? _staleTimer;

  MoshLinkState _state = MoshLinkState.connected;
  bool _closed = false;

  MoshLinkState get state => _state;
  Stream<Uint8List> get stdout => _stdout.stream;
  Stream<MoshLinkState> get states => _states.stream;
  Future<void> get done => _session.done;
  Duration? get smoothedRtt => _session.smoothedRtt;

  /// Connects over UDP and waits up to [handshakeTimeout] for the first packet.
  static Future<MoshClientSession> connect({
    required MoshServerConfig server,
    required MoshIpFamily ipFamily,
    int columns = 80,
    int rows = 24,
    Duration handshakeTimeout = const Duration(seconds: 10),
    Duration staleThreshold = const Duration(seconds: 6),
  }) async {
    final remote = await resolveMoshAddress(server.host, ipFamily);
    final cipher = MoshPacketCipher.aesOcb(server.key);
    final session = await MoshSession.connect(
      server: server,
      cipher: cipher,
      address: remote,
      columns: columns,
      rows: rows,
    );
    final ready = Completer<void>();
    late final StreamSubscription<List<int>> outSub;
    late final StreamSubscription<int> ackSub;
    void complete() {
      if (!ready.isCompleted) ready.complete();
    }

    outSub = session.stdout.listen((_) => complete());
    ackSub = session.echoAcks.listen((_) => complete());
    try {
      await ready.future.timeout(handshakeTimeout);
    } on TimeoutException {
      await outSub.cancel();
      await ackSub.cancel();
      await session.close();
      throw const MoshLaunchException(MoshLaunchFailure.udpNoResponse);
    }
    await outSub.cancel();
    await ackSub.cancel();
    return MoshClientSession._(session, staleThreshold: staleThreshold);
  }

  void send(List<int> data) {
    if (_closed || data.isEmpty) return;
    _session.send(data);
    _armStaleWatchdog();
  }

  void resize(int columns, int rows) {
    if (_closed || columns <= 0 || rows <= 0) return;
    _session.resize(columns, rows);
    _armStaleWatchdog();
  }

  Future<void> rehome() async {
    if (_closed) return;
    await _session.rehome();
    _armStaleWatchdog();
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _staleTimer?.cancel();
    _setState(MoshLinkState.closed);
    await _stdoutSub.cancel();
    await _ackSub.cancel();
    await _errSub.cancel();
    await _session.close();
    if (!_stdout.isClosed) await _stdout.close();
    if (!_states.isClosed) await _states.close();
  }

  void _armStaleWatchdog() {
    _staleTimer ??= Timer(staleThreshold, () {
      _staleTimer = null;
      if (!_closed && _state == MoshLinkState.connected) {
        _setState(MoshLinkState.waitingForNetwork);
      }
    });
  }

  void _markAlive() {
    _staleTimer?.cancel();
    _staleTimer = null;
    if (!_closed && _state != MoshLinkState.connected) {
      _setState(MoshLinkState.connected);
    }
  }

  void _setState(MoshLinkState next) {
    if (_state == next) return;
    _state = next;
    if (!_states.isClosed) _states.add(next);
  }

  void _onSessionDone() {
    if (_closed) return;
    _closed = true;
    _staleTimer?.cancel();
    _setState(MoshLinkState.closed);
    if (!_stdout.isClosed) _stdout.close();
    if (!_states.isClosed) _states.close();
  }
}
