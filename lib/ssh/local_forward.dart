import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';

import '../workspace/tunnel_rule.dart';

/// Owns a listener, accepted sockets, and pending SSH channel opens.
class LocalForward {
  LocalForward(
    this._client,
    this._rule,
    this._server,
    this._targetStatus,
    this._listenerFailed,
  ) {
    _subscription = _server.listen(
      _accept,
      onError: (Object _) => _listenerFailed(),
      onDone: () {
        if (!_closed) _listenerFailed();
      },
    );
  }

  final SSHClient _client;
  final TunnelRule _rule;
  final ServerSocket _server;
  final void Function(bool reachable) _targetStatus;
  final void Function() _listenerFailed;
  late final StreamSubscription<Socket> _subscription;
  final _sockets = <Socket, SSHForwardChannel?>{};
  bool _closed = false;

  Future<void> _accept(Socket local) async {
    if (_closed || _sockets.length >= 128) {
      local.destroy();
      return;
    }
    _sockets[local] = null;
    unawaited(local.done.then<void>((_) {}, onError: (Object _) {}));
    try {
      final pending = _client.forwardLocal(
        TunnelRule.unbracket(_rule.targetHost),
        _rule.targetPort,
        localHost: local.remoteAddress.address,
        localPort: local.remotePort,
      );
      // The SSH request cannot be cancelled; close a late channel if its
      // listener stopped or the client timed out while waiting for it.
      unawaited(
        pending.then<void>((channel) {
          if (!_sockets.containsKey(local)) channel.destroy();
        }, onError: (Object _) {}),
      );
      final channel = await pending.timeout(const Duration(seconds: 15));
      if (!_sockets.containsKey(local)) return;
      _sockets[local] = channel;
      _targetStatus(true);
      await Future.wait<void>([
        local.cast<List<int>>().pipe(channel.sink).then<void>((_) {}),
        channel.stream.cast<List<int>>().pipe(local).then<void>((_) {}),
      ], eagerError: true);
    } catch (_) {
      if (_sockets.containsKey(local) && _sockets[local] == null) {
        _targetStatus(false);
      }
    } finally {
      _closeSocket(local);
    }
  }

  void _closeSocket(Socket socket) {
    _sockets.remove(socket)?.destroy();
    socket.destroy();
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    for (final socket in _sockets.keys.toList()) {
      _closeSocket(socket);
    }
    await _server.close();
    await _subscription.cancel();
  }
}
