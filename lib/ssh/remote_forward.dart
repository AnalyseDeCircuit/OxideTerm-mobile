import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';

import '../workspace/tunnel_rule.dart';

class RemoteForward {
  RemoteForward(this._client, this._forward, this._rule, this._targetStatus) {
    _subscription = _forward.connections.listen(_accept);
  }

  final SSHClient _client;
  final SSHRemoteForward _forward;
  final TunnelRule _rule;
  final void Function(bool reachable) _targetStatus;
  late final StreamSubscription<SSHForwardChannel> _subscription;
  final _channels = <SSHForwardChannel, Socket?>{};
  bool _closed = false;

  Future<void> _accept(SSHForwardChannel channel) async {
    if (_closed || _channels.length >= 128) {
      channel.destroy();
      return;
    }
    _channels[channel] = null;
    // A closed peer can abandon a connect attempt, but after that let the
    // relay drain buffered data before destroying the destination socket.
    void abandonPending() {
      if (_channels[channel] == null) _remove(channel);
    }

    unawaited(
      channel.done.then<void>(
        (_) => abandonPending(),
        onError: (Object _) => abandonPending(),
      ),
    );
    try {
      final socket = await Socket.connect(
        TunnelRule.unbracket(_rule.targetHost),
        _rule.targetPort,
        timeout: const Duration(seconds: 15),
      );
      unawaited(socket.done.then<void>((_) {}, onError: (Object _) {}));
      if (!_channels.containsKey(channel)) {
        socket.destroy();
        return;
      }
      _channels[channel] = socket;
      _targetStatus(true);
      await Future.wait<void>([
        socket.cast<List<int>>().pipe(channel.sink).then<void>((_) {}),
        channel.stream.cast<List<int>>().pipe(socket).then<void>((_) {}),
      ], eagerError: true);
    } catch (_) {
      if (_channels.containsKey(channel) && _channels[channel] == null) {
        _targetStatus(false);
      }
    } finally {
      _remove(channel);
    }
  }

  void _remove(SSHForwardChannel channel) {
    if (_channels.containsKey(channel)) {
      _channels.remove(channel)?.destroy();
      channel.destroy();
    }
  }

  Future<void> close() async {
    _closed = true;
    for (final channel in _channels.keys.toList()) {
      _remove(channel);
    }
    // Keep rejecting incoming channels until the cancellation is acknowledged.
    try {
      if (!await _client
          .cancelForwardRemote(_forward)
          .timeout(const Duration(seconds: 10))) {
        throw StateError('Remote forwarding cancellation refused');
      }
    } finally {
      await _subscription.cancel();
    }
  }
}
