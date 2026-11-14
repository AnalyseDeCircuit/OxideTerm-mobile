import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oxideterm_mobile/ssh/connections.dart';
import 'package:oxideterm_mobile/ssh/known_hosts.dart';
import 'package:oxideterm_mobile/workspace/host_profile.dart';
import 'package:oxideterm_mobile/workspace/session_info.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class Prompts implements ConnectionPrompts {
  Prompts(this.secret);
  final String secret;
  TrustDecision? decision = TrustDecision.save;
  int trusts = 0, passwords = 0;
  final List<String> authenticatedHosts = [];
  KnownHostInfo? previous;
  final List<bool> challengeEcho = [];
  Completer<String?>? passwordGate;
  bool rememberPassword = false;
  @override
  Future<TrustDecision?> trust(
    KnownHostInfo current,
    KnownHostInfo? previous, {
    JumpStep? step,
  }) async {
    trusts++;
    this.previous = previous;
    return decision;
  }

  @override
  Future<(String, bool)?> password(
    HostProfile host, {
    bool canRemember = true,
    JumpStep? step,
  }) async {
    passwords++;
    authenticatedHosts.add(host.name);
    final answer = passwordGate == null ? secret : await passwordGate!.future;
    return answer == null ? null : (answer, rememberPassword);
  }

  @override
  Future<List<String>?> challenge(
    HostProfile host,
    SSHUserInfoRequest request,
    int round, {
    JumpStep? step,
  }) async {
    if (round == 1) authenticatedHosts.add(host.name);
    challengeEcho.add(request.prompts.single.echo);
    return [round == 1 ? secret : 'yes'];
  }
}

Future<void> until(bool Function() condition, [String stage = 'state']) async {
  final deadline = DateTime.now().add(const Duration(seconds: 10));
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('SSH fixture did not reach: $stage');
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixture = Platform.environment['SSH_TEST_FIXTURE'];
  for (final refused in [true, false]) {
    test(
      'real transport distinguishes ${refused ? 'a refused port' : 'an invalid SSH handshake'} before asking for credentials',
      () async {
        SharedPreferencesAsyncPlatform.instance =
            InMemorySharedPreferencesAsync.empty();
        final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
        final port = server.port;
        if (refused) {
          await server.close();
        } else {
          addTearDown(server.close);
          server.listen((socket) {
            socket.listen((_) {}, onError: (Object _) {});
            socket.write('SSH-1.0-test-only\r\n');
            addTearDown(socket.destroy);
          });
        }
        final known = KnownHosts();
        await known.load();
        addTearDown(known.dispose);
        final manager = SshConnections(
          knownHosts: known,
          findHost: (_) => null,
        );
        addTearDown(manager.dispose);
        final prompts = Prompts('unused-test-secret');
        final session = manager.create(
          HostProfile(
            id: 'transport-failure',
            name: 'transport-failure',
            address: '127.0.0.1',
            port: port,
            username: 'test',
            authentication: Authentication.password,
          ),
        );
        await manager.connect(session.connection, prompts);
        expect(session.connection.status, ConnectionStatus.disconnected);
        expect(
          session.connection.failure,
          refused ? ConnectionFailure.refused : ConnectionFailure.handshake,
        );
        expect(
          session.connection.socketErrorCode,
          refused ? (Platform.isMacOS ? 61 : 111) : null,
        );
        expect(prompts.trusts, 0);
        expect(prompts.passwords, 0);
      },
    );
  }
  test(
    'real SSH traverses snapshots in order, opens the target SFTP on that transport, and blocks a failed hop',
    () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final data = jsonDecode(File(fixture!).readAsStringSync()) as Map;
      final port = data['port'] as int;
      final prompts = Prompts(data['password'] as String);
      final known = KnownHosts();
      await known.load();
      addTearDown(known.dispose);
      final manager = SshConnections(knownHosts: known, findHost: (_) => null);
      addTearDown(manager.dispose);
      final first = JumpHop(
        id: 'first-snapshot',
        sourceHostId: 'removed-source',
        name: 'first',
        address: '127.0.0.1',
        port: port,
        username: 'integration',
        authentication: Authentication.password,
      );
      JumpHop second(String address) => JumpHop(
        id: 'second-snapshot',
        name: 'second',
        address: address,
        port: port,
        username: 'keyboard',
        authentication: Authentication.keyboardInteractive,
      );
      HostProfile target(List<JumpHop> path) => HostProfile(
        id: 'target',
        name: 'target',
        address: '127.0.0.1',
        port: port,
        username: 'integration',
        authentication: Authentication.password,
        proxyChain: path,
      );
      final host = target([first, second('127.0.0.1')]);
      final saved = HostProfile.fromJson(jsonDecode(jsonEncode(host.toJson())));
      expect(saved.proxyChain.map((hop) => (hop.id, hop.sourceHostId)), [
        ('first-snapshot', 'removed-source'),
        ('second-snapshot', null),
      ]);
      expect(
        await manager.testPath(saved, prompts, active: () => true),
        isNull,
      );
      expect(manager.connections, isEmpty);
      expect(prompts.authenticatedHosts, ['first', 'second', 'target']);
      prompts.authenticatedHosts.clear();
      final shell = manager.create(saved);
      await manager.connect(shell.connection, prompts);
      expect(shell.connection.status, ConnectionStatus.connected);
      expect(prompts.authenticatedHosts, ['first', 'second', 'target']);
      final files = manager.createSftp(saved, reuse: shell.connection);
      await until(() => files.entries.any((e) => e.filename == 'hello.txt'));
      manager.closeSession(shell);
      expect(files.connection.status, ConnectionStatus.connected);
      manager.closeSftp(files);
      prompts.authenticatedHosts.clear();
      // The loopback fixture denies forwarding to any address but 127.0.0.1.
      final blocked = manager.create(target([first, second('192.0.2.10')]));
      await manager.connect(blocked.connection, prompts);
      expect(blocked.connection.failure, ConnectionFailure.forwardingDenied);
      expect(blocked.connection.failedPathIndex, 1);
      expect(prompts.authenticatedHosts, ['first']);
      prompts.authenticatedHosts.clear();
      final legacy = manager.create(
        const HostProfile(
          id: 'legacy',
          name: 'legacy',
          address: '127.0.0.1',
          port: 22,
          username: 'integration',
          authentication: Authentication.password,
          jumpHostId: 'removed-source',
        ),
      );
      await manager.connect(legacy.connection, prompts);
      expect(legacy.connection.failure, ConnectionFailure.jumpHost);
      expect(prompts.authenticatedHosts, isEmpty);
    },
    skip: fixture == null
        ? 'Set SSH_TEST_FIXTURE to the loopback server metadata path.'
        : false,
  );
  test(
    'real SSH: trust, authentication, PTY, independent shells, disconnect and reconnect',
    () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final data = jsonDecode(File(fixture!).readAsStringSync()) as Map;
      final host = HostProfile(
        id: 'integration',
        name: 'integration',
        address: '127.0.0.1',
        port: data['port'] as int,
        username: data['username'] as String,
        authentication: Authentication.password,
      );
      final known = KnownHosts();
      await known.load();
      final manager = SshConnections(knownHosts: known, findHost: (_) => null);
      addTearDown(manager.dispose);
      addTearDown(known.dispose);
      final prompts = Prompts(data['password'] as String);
      final first = manager.create(host);
      String text(TerminalSession s) => [
        for (var i = 0; i < s.terminal.buffer.lines.length; i++)
          s.terminal.buffer.lines[i].getText(),
      ].join('\n');
      await manager.connect(first.connection, prompts);
      expect(first.connection.status, ConnectionStatus.connected);
      expect(prompts.trusts, 1);
      expect(prompts.passwords, 1);
      expect(known.entries.single.fingerprint, startsWith('SHA256:'));
      first.terminal.textInput("printf '\\101\\114\\120\\110\\101\\n'\r");
      await until(() => text(first).contains('ALPHA'), 'first command');
      first.terminal.resize(91, 31);
      first.terminal.textInput('stty size\r');
      await until(() => text(first).contains('31 91'), 'PTY resize');
      final second = await manager.newShell(first.connection);
      expect(second.connection.id, first.connection.id);
      first.terminal.textInput('exit 7\r');
      await until(() => first.exited, 'Shell exit');
      expect(first.exitCode, 7);
      expect(first.connection.status, ConnectionStatus.connected);
      second.terminal.textInput("printf '\\102\\105\\124\\101\\n'\r");
      await until(() => text(second).contains('BETA'), 'second shell');
      manager.closeSession(first);
      expect(second.connection.status, ConnectionStatus.connected);
      manager.disconnect(second.connection);
      expect(second.terminal.inputEnabled, false);
      second.terminal.textInput('SHOULD_NOT_BE_REPLAYED\r');
      await manager.connect(second.connection, prompts);
      expect(prompts.trusts, 1);
      expect(prompts.passwords, 2);
      expect(text(second), contains('BETA'));
      expect(text(second), isNot(contains('SHOULD_NOT_BE_REPLAYED')));
      second.terminal.textInput("printf '\\107\\101\\115\\115\\101\\n'\r");
      await until(() => text(second).contains('GAMMA'), 'reconnected shell');
      second.terminal.textInput(
        'vim -Nu NONE -n -i NONE -c \'echo "VIM_READY"\'\r',
      );
      await until(
        () =>
            second.terminal.isUsingAltBuffer &&
            text(second).contains('VIM_READY'),
        'vim ready',
      );
      second.terminal.press('Esc');
      second.terminal.textInput(':q!\r');
      await until(() => !second.terminal.isUsingAltBuffer, 'vim exit');
      // Server-side transport loss, distinct from a local disconnect or Shell exit.
      unawaited(
        second.connection.client!
            .run('fixture-drop-transport')
            .then<void>((_) {}, onError: (Object _) {}),
      );
      await until(
        () => second.connection.status == ConnectionStatus.disconnected,
      );
      expect(second.terminal.inputEnabled, false);
      await manager.connect(second.connection, prompts);
      expect(second.connection.status, ConnectionStatus.connected);
      final keyboardHost = HostProfile(
        id: 'keyboard',
        name: 'keyboard',
        address: host.address,
        port: host.port,
        username: 'keyboard',
        authentication: Authentication.keyboardInteractive,
      );
      final keyboard = manager.create(keyboardHost);
      await manager.connect(keyboard.connection, prompts);
      expect(keyboard.connection.status, ConnectionStatus.connected);
      expect(prompts.challengeEcho, [false, true]);
      manager.closeSession(keyboard);
      // A changed key must be blocked before the password callback is reached.
      await known.save(
        KnownHostInfo(
          address: host.address,
          port: host.port,
          algorithm: 'ssh-ed25519',
          fingerprint: 'SHA256:wrong-key',
        ),
      );
      final blocked = manager.create(host);
      prompts.decision = null;
      final before = prompts.passwords;
      await manager.connect(blocked.connection, prompts);
      expect(blocked.connection.failure, ConnectionFailure.trust);
      expect(prompts.previous!.fingerprint, 'SHA256:wrong-key');
      expect(prompts.passwords, before);
      await known.remove(known.entries.single);
      prompts.decision = TrustDecision.once;
      final once = manager.create(host);
      await manager.connect(once.connection, prompts);
      expect(once.connection.status, ConnectionStatus.connected);
      expect(known.entries, isEmpty);
      manager.closeSession(once);
      final cancelled = manager.create(host);
      prompts.passwordGate = Completer<String?>();
      final requested = prompts.passwords;
      final pending = manager.connect(cancelled.connection, prompts);
      await until(() => prompts.passwords > requested, 'password prompt');
      manager.closeSession(cancelled);
      prompts.passwordGate!.complete(prompts.secret);
      await pending;
      expect(manager.sessions, isNot(contains(cancelled)));
      expect(cancelled.connection.status, ConnectionStatus.disconnected);
    },
    skip: fixture == null
        ? 'Set SSH_TEST_FIXTURE to the loopback server metadata path.'
        : false,
  );
}
