import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';

import '../workspace/host_profile.dart';

/// Exception thrown when an HTTP CONNECT or SOCKS5 proxy handshake fails.
/// Never includes proxy credentials.
class ProxyHandshakeException implements Exception {
  const ProxyHandshakeException(this.message);
  final String message;

  @override
  String toString() => 'ProxyHandshakeException: $message';
}

/// Connects to [targetHost]:[targetPort] through an HTTP CONNECT or SOCKS5 proxy
/// and returns an [SSHSocket] ready for `SSHClient`.
Future<SSHSocket> connectThroughProxy({
  required SshProxyConfig proxy,
  required String targetHost,
  required int targetPort,
  String? password,
  Duration timeout = const Duration(seconds: 20),
}) async {
  if (!proxy.valid) {
    throw const ProxyHandshakeException('Invalid proxy configuration');
  }
  final socket = await Socket.connect(
    proxy.host.trim(),
    proxy.port,
    timeout: timeout,
  );
  final reader = _SocketHandshakeReader(socket);
  try {
    switch (proxy.type) {
      case ProxyType.http:
        await _handshakeHttpConnect(
          socket,
          reader,
          targetHost: targetHost,
          targetPort: targetPort,
          username: proxy.username,
          password: password,
          timeout: timeout,
        );
      case ProxyType.socks5:
        await _handshakeSocks5(
          socket,
          reader,
          targetHost: targetHost,
          targetPort: targetPort,
          username: proxy.username,
          password: password,
          timeout: timeout,
        );
      case ProxyType.none:
        throw const ProxyHandshakeException('Proxy disabled');
    }
    return _ProxiedSshSocket(socket, reader.detachStream());
  } catch (_) {
    await reader.cancel();
    socket.destroy();
    rethrow;
  }
}

Future<void> _handshakeHttpConnect(
  Socket socket,
  _SocketHandshakeReader reader, {
  required String targetHost,
  required int targetPort,
  String? username,
  String? password,
  required Duration timeout,
}) async {
  final authority = targetHost.contains(':') && !targetHost.startsWith('[')
      ? '[$targetHost]:$targetPort'
      : '$targetHost:$targetPort';
  final request = StringBuffer()
    ..write('CONNECT $authority HTTP/1.1\r\n')
    ..write('Host: $authority\r\n');
  final user = username?.trim() ?? '';
  if (user.isNotEmpty) {
    final token = base64Encode(utf8.encode('$user:${password ?? ''}'));
    request.write('Proxy-Authorization: Basic $token\r\n');
  }
  request.write('\r\n');
  socket.add(ascii.encode(request.toString()));
  await socket.flush().timeout(timeout);

  final headerBytes = await reader.readUntil(
    const [0x0D, 0x0A, 0x0D, 0x0A],
    maxBytes: 16384,
    timeout: timeout,
  );
  final headerText = latin1.decode(headerBytes);
  final statusLine = headerText.split('\r\n').first;
  final parts = statusLine.split(' ');
  final statusCode = parts.length >= 2 ? int.tryParse(parts[1]) : null;
  if (statusCode != 200) {
    throw ProxyHandshakeException(
      'HTTP proxy rejected CONNECT (${statusCode ?? 'invalid response'})',
    );
  }
}

Future<void> _handshakeSocks5(
  Socket socket,
  _SocketHandshakeReader reader, {
  required String targetHost,
  required int targetPort,
  String? username,
  String? password,
  required Duration timeout,
}) async {
  final user = username?.trim() ?? '';
  final hasAuth = user.isNotEmpty;
  final methods = hasAuth ? [0x00, 0x02] : [0x00];
  socket.add(Uint8List.fromList([0x05, methods.length, ...methods]));
  await socket.flush().timeout(timeout);

  final greeting = await reader.readExact(2, timeout: timeout);
  if (greeting[0] != 0x05) {
    throw const ProxyHandshakeException('Invalid SOCKS5 version');
  }
  final chosen = greeting[1];
  if (chosen == 0xFF) {
    throw const ProxyHandshakeException('No acceptable SOCKS5 auth method');
  }
  if (chosen == 0x02) {
    if (!hasAuth) {
      throw const ProxyHandshakeException(
        'SOCKS5 proxy requires authentication',
      );
    }
    final userBytes = utf8.encode(user);
    final passBytes = utf8.encode(password ?? '');
    if (userBytes.length > 255 || passBytes.length > 255) {
      throw const ProxyHandshakeException(
        'SOCKS5 credentials exceed 255 bytes',
      );
    }
    socket.add(
      Uint8List.fromList([
        0x01,
        userBytes.length,
        ...userBytes,
        passBytes.length,
        ...passBytes,
      ]),
    );
    await socket.flush().timeout(timeout);
    final authReply = await reader.readExact(2, timeout: timeout);
    if (authReply[1] != 0x00) {
      throw const ProxyHandshakeException('SOCKS5 authentication failed');
    }
  } else if (chosen != 0x00) {
    throw ProxyHandshakeException('Unsupported SOCKS5 auth method: $chosen');
  }

  final req = BytesBuilder(copy: false)
    ..addByte(0x05)
    ..addByte(0x01) // CONNECT
    ..addByte(0x00);
  final cleanHost = targetHost.startsWith('[') && targetHost.endsWith(']')
      ? targetHost.substring(1, targetHost.length - 1)
      : targetHost;
  final ip = InternetAddress.tryParse(cleanHost);
  if (ip != null && ip.type == InternetAddressType.IPv4) {
    req
      ..addByte(0x01)
      ..add(ip.rawAddress);
  } else if (ip != null && ip.type == InternetAddressType.IPv6) {
    req
      ..addByte(0x04)
      ..add(ip.rawAddress);
  } else {
    final hostBytes = utf8.encode(cleanHost);
    if (hostBytes.isEmpty || hostBytes.length > 255) {
      throw const ProxyHandshakeException('Invalid SOCKS5 target hostname');
    }
    req
      ..addByte(0x03)
      ..addByte(hostBytes.length)
      ..add(hostBytes);
  }
  req
    ..addByte((targetPort >> 8) & 0xFF)
    ..addByte(targetPort & 0xFF);
  socket.add(req.takeBytes());
  await socket.flush().timeout(timeout);

  final head = await reader.readExact(4, timeout: timeout);
  if (head[0] != 0x05) {
    throw const ProxyHandshakeException('Invalid SOCKS5 reply version');
  }
  if (head[1] != 0x00) {
    throw ProxyHandshakeException('SOCKS5 CONNECT failed (code ${head[1]})');
  }
  final atyp = head[3];
  final addrLen = switch (atyp) {
    0x01 => 4,
    0x04 => 16,
    0x03 => (await reader.readExact(1, timeout: timeout))[0],
    _ => throw ProxyHandshakeException('Unsupported SOCKS5 address type $atyp'),
  };
  await reader.readExact(addrLen + 2, timeout: timeout);
}

class _SocketHandshakeReader {
  _SocketHandshakeReader(Socket socket) {
    _sub = socket.listen(
      (chunk) {
        if (_downstream != null) {
          _downstream!.add(chunk);
          return;
        }
        _buffer.addAll(chunk);
        _wake();
      },
      onError: (Object error, StackTrace stack) {
        if (_downstream != null) {
          _downstream!.addError(error, stack);
          return;
        }
        _error = error;
        _wake();
      },
      onDone: () {
        if (_downstream != null) {
          _downstream!.close();
          return;
        }
        _closed = true;
        _wake();
      },
      cancelOnError: false,
    );
  }

  late final StreamSubscription<Uint8List> _sub;
  final List<int> _buffer = [];
  Completer<void>? _waiter;
  Object? _error;
  bool _closed = false;
  StreamController<Uint8List>? _downstream;

  void _wake() {
    final w = _waiter;
    if (w != null && !w.isCompleted) {
      _waiter = null;
      w.complete();
    }
  }

  Future<void> _waitMore(Duration timeout) async {
    if (_error != null) throw _error!;
    if (_closed) {
      throw const ProxyHandshakeException('Proxy closed connection early');
    }
    _waiter ??= Completer<void>();
    await _waiter!.future.timeout(timeout);
    if (_error != null) throw _error!;
  }

  Future<Uint8List> readExact(int count, {required Duration timeout}) async {
    while (_buffer.length < count) {
      await _waitMore(timeout);
    }
    final out = Uint8List.fromList(_buffer.sublist(0, count));
    _buffer.removeRange(0, count);
    return out;
  }

  Future<Uint8List> readUntil(
    List<int> delimiter, {
    required int maxBytes,
    required Duration timeout,
  }) async {
    while (true) {
      final index = _indexOf(_buffer, delimiter);
      if (index >= 0) {
        final end = index + delimiter.length;
        final out = Uint8List.fromList(_buffer.sublist(0, end));
        _buffer.removeRange(0, end);
        return out;
      }
      if (_buffer.length > maxBytes) {
        throw const ProxyHandshakeException('Proxy response header too large');
      }
      await _waitMore(timeout);
    }
  }

  Stream<Uint8List> detachStream() {
    final controller = StreamController<Uint8List>();
    _downstream = controller;
    if (_buffer.isNotEmpty) {
      controller.add(Uint8List.fromList(_buffer));
      _buffer.clear();
    }
    if (_error != null) {
      controller.addError(_error!);
    }
    if (_closed) {
      controller.close();
    }
    controller.onCancel = () => _sub.cancel();
    return controller.stream;
  }

  Future<void> cancel() => _sub.cancel();

  static int _indexOf(List<int> haystack, List<int> needle) {
    final limit = haystack.length - needle.length;
    for (var i = 0; i <= limit; i++) {
      var match = true;
      for (var j = 0; j < needle.length; j++) {
        if (haystack[i + j] != needle[j]) {
          match = false;
          break;
        }
      }
      if (match) return i;
    }
    return -1;
  }
}

class _ProxiedSshSocket implements SSHSocket {
  _ProxiedSshSocket(this._socket, this._stream);

  final Socket _socket;
  final Stream<Uint8List> _stream;

  @override
  Stream<Uint8List> get stream => _stream;

  @override
  StreamSink<List<int>> get sink => _socket;

  @override
  Future<void> close() => _socket.close();

  @override
  Future<void> flush() => _socket.flush();

  @override
  void destroy() => _socket.destroy();

  @override
  Future<void> get done => _socket.done;
}
