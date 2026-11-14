import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oxideterm_mobile/ssh/connections.dart';
import 'package:oxideterm_mobile/ssh/known_hosts.dart';
import 'package:oxideterm_mobile/workspace/host_profile.dart';
import 'package:oxideterm_mobile/workspace/session_info.dart';
import 'package:oxideterm_mobile/workspace/tunnel_rule.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'ssh_connection_test.dart' show Prompts, until;

Future<int> availablePort() async {
  final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = server.port;
  await server.close();
  return port;
}

Future<List<int>> readBytes(StreamIterator<int> reader, int count) =>
    (() async {
      return [
        for (var i = 0; i < count; i++)
          if (await reader.moveNext()) reader.current,
      ];
    })().timeout(const Duration(seconds: 5));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixture = Platform.environment['SSH_TEST_FIXTURE'];
  test('local forwarding carries bytes, belongs to one connection and requires manual restart', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final config = jsonDecode(File(fixture!).readAsStringSync()) as Map;
    final host = HostProfile(
      id: 'tunnel-host',
      name: 'Tunnel host',
      address: '127.0.0.1',
      port: config['port'] as int,
      username: 'integration',
      authentication: Authentication.password,
    );
    final prompts = Prompts(config['password'] as String);
    final known = KnownHosts();
    await known.load();
    addTearDown(known.dispose);
    final manager = SshConnections(knownHosts: known, findHost: (_) => null);
    addTearDown(manager.dispose);
    final echo = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(echo.close);
    echo.listen((socket) {
      unawaited(socket.done.then<void>((_) {}, onError: (Object _) {}));
      socket.listen(
        (bytes) => socket.add(bytes.reversed.toList()),
        onDone: socket.close,
        onError: (Object _) => socket.destroy(),
      );
    });
    final first = manager.create(host);
    final a = first.connection;
    manager.retainTunnelView(a);
    final b = manager.openTunnelConnection(host);
    await manager.connect(a, prompts);
    await manager.connect(b, prompts);
    expect([a.status, b.status], everyElement(ConnectionStatus.connected));
    final rule = TunnelRule(
      id: 'local',
      hostId: host.id,
      type: TunnelType.local,
      name: 'Loopback',
      bindHost: '127.0.0.1',
      bindPort: await availablePort(),
      targetHost: '127.0.0.1',
      targetPort: echo.port,
    );
    Future<void> relay() async {
      final socket = await Socket.connect('127.0.0.1', rule.bindPort);
      unawaited(socket.done.then<void>((_) {}, onError: (Object _) {}));
      try {
        socket.add([1, 4, 8, 16]);
        final response = await socket
            .expand((chunk) => chunk)
            .take(4)
            .toList()
            .timeout(const Duration(seconds: 5));
        expect(response, [16, 8, 4, 1]);
      } finally {
        socket.destroy();
      }
    }

    await manager.startTunnel(a, rule);
    expect(a.tunnel(rule.id)?.status, TunnelStatus.running);
    expect(b.tunnel(rule.id), isNull);
    manager.closeSession(first);
    manager.releaseTunnelView(a);
    expect(a.status, ConnectionStatus.connected);
    await relay();
    await manager.startTunnel(b, rule);
    expect(b.tunnel(rule.id)?.failure, TunnelFailure.occupied);
    await manager.stopTunnel(b, rule.id);
    await relay();
    final client = a.client!;
    try {
      await client.run('fixture-drop-transport');
    } catch (_) {
      // The server deliberately aborts the connection without an exit status.
    }
    await until(() => a.status == ConnectionStatus.disconnected);
    expect(a.tunnel(rule.id)?.status, TunnelStatus.interrupted);
    await manager.connect(a, prompts);
    expect(a.status, ConnectionStatus.connected);
    expect(a.tunnel(rule.id)?.status, TunnelStatus.interrupted);
    await expectLater(
      Socket.connect('127.0.0.1', rule.bindPort),
      throwsA(isA<SocketException>()),
    );
    await manager.startTunnel(a, rule);
    await relay();
    final files = manager.createSftp(host, reuse: a);
    await until(() => !files.loading);
    await manager.stopTunnel(a, rule.id);
    expect(a.tunnel(rule.id), isNull);
    expect(
      (await files.client!.listdir('.')).map((entry) => entry.filename),
      contains('hello.txt'),
    );
    await expectLater(
      Socket.connect('127.0.0.1', rule.bindPort),
      throwsA(isA<SocketException>()),
    );
  }, skip: fixture == null ? 'Requires the loopback SSH fixture' : false);

  test('remote forwarding and SOCKS5 relay real TCP and release both listeners independently', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final config = jsonDecode(File(fixture!).readAsStringSync()) as Map;
    final host = HostProfile(
      id: 'forward-host',
      name: 'Forward host',
      address: '127.0.0.1',
      port: config['port'] as int,
      username: 'integration',
      authentication: Authentication.password,
    );
    final known = KnownHosts();
    await known.load();
    addTearDown(known.dispose);
    final manager = SshConnections(knownHosts: known, findHost: (_) => null);
    addTearDown(manager.dispose);
    final connection = manager.openTunnelConnection(host);
    await manager.connect(connection, Prompts(config['password'] as String));
    expect(connection.status, ConnectionStatus.connected);
    final target = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(target.close);
    target.listen((socket) {
      unawaited(socket.done.then<void>((_) {}, onError: (Object _) {}));
      socket.listen(
        (bytes) => socket.add(bytes.map((byte) => byte + 1).toList()),
        onDone: socket.close,
        onError: (Object _) => socket.destroy(),
      );
    });
    Future<TunnelRule> rule(
      TunnelType type, {
      String bind = '127.0.0.1',
    }) async => TunnelRule(
      id: '${type.name}-$bind',
      hostId: host.id,
      type: type,
      name: '',
      bindHost: bind,
      bindPort: await availablePort(),
      targetHost: type == TunnelType.dynamic ? '' : '127.0.0.1',
      targetPort: type == TunnelType.dynamic ? 0 : target.port,
      allowExternal: bind != '127.0.0.1',
    );
    final remote = await rule(TunnelType.remote);
    final socks = await rule(TunnelType.dynamic);
    final unsafe = await rule(TunnelType.dynamic, bind: '0.0.0.0');
    await manager.startTunnel(connection, unsafe);
    expect(connection.tunnel(unsafe.id), isNull);
    final denied = await rule(TunnelType.remote, bind: '::1');
    await manager.startTunnel(connection, denied);
    expect(connection.tunnel(denied.id)?.failure, TunnelFailure.denied);
    await manager.startTunnel(connection, remote);
    await manager.startTunnel(connection, socks);
    expect(connection.tunnel(remote.id)?.status, TunnelStatus.running);
    expect(connection.tunnel(socks.id)?.status, TunnelStatus.running);
    final remotePeer = await Socket.connect('127.0.0.1', remote.bindPort);
    final proxyPeer = await Socket.connect('127.0.0.1', socks.bindPort);
    for (final socket in [remotePeer, proxyPeer]) {
      unawaited(socket.done.then<void>((_) {}, onError: (Object _) {}));
      addTearDown(socket.destroy);
    }
    final remoteBytes = StreamIterator(remotePeer.expand((chunk) => chunk));
    final proxyBytes = StreamIterator(proxyPeer.expand((chunk) => chunk));
    addTearDown(remoteBytes.cancel);
    addTearDown(proxyBytes.cancel);
    remotePeer.add([2, 8, 13]);
    expect(await readBytes(remoteBytes, 3), [3, 9, 14]);
    proxyPeer.add([5, 1, 0]);
    expect(await readBytes(proxyBytes, 2), [5, 0]);
    proxyPeer.add([
      5,
      1,
      0,
      1,
      127,
      0,
      0,
      1,
      target.port >> 8,
      target.port & 255,
    ]);
    expect((await readBytes(proxyBytes, 10)).take(4), [5, 0, 0, 1]);
    proxyPeer.add([7, 8]);
    expect(await readBytes(proxyBytes, 2), [8, 9]);
    await manager.stopTunnel(connection, remote.id);
    expect(connection.tunnel(remote.id), isNull);
    await expectLater(
      Socket.connect('127.0.0.1', remote.bindPort),
      throwsA(isA<SocketException>()),
    );
    expect(await readBytes(remoteBytes, 1), isEmpty);
    proxyPeer.add([11, 22]);
    expect(await readBytes(proxyBytes, 2), [12, 23]);
    await manager.stopTunnel(connection, socks.id);
    expect(connection.tunnel(socks.id), isNull);
    await expectLater(
      Socket.connect('127.0.0.1', socks.bindPort),
      throwsA(isA<SocketException>()),
    );
    expect(await readBytes(proxyBytes, 1), isEmpty);
    expect(connection.status, ConnectionStatus.connected);
  }, skip: fixture == null ? 'Requires the loopback SSH fixture' : false);
}
