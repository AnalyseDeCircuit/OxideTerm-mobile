import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:oxideterm_mobile/ssh/credentials.dart';
import 'package:oxideterm_mobile/ssh/connections.dart';
import 'package:oxideterm_mobile/ssh/known_hosts.dart';
import 'package:oxideterm_mobile/workspace/host_profile.dart';
import 'package:oxideterm_mobile/workspace/session_info.dart';
import 'package:oxideterm_mobile/workspace/workspace.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'ssh_connection_test.dart' show Prompts, until;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  const host = HostProfile(
    id: 'h',
    name: 'test',
    address: '127.0.0.1',
    port: 22,
    username: 'test',
    authentication: Authentication.password,
  );
  test(
    'failed metadata storage rolls back newly written private material',
    () async {
      final storage = _FailingIndexStorage();
      final vault = Credentials(storage: storage);
      addTearDown(vault.dispose);
      await vault.load();
      await expectLater(
        vault.importKey(name: 'generated', material: '', generate: true),
        throwsA(isA<PlatformException>()),
      );
      expect(vault.keys, isEmpty);
      expect(await storage.readAll(), isEmpty);
      storage.fail = false;
      await vault.importKey(name: 'retry', material: '', generate: true);
      expect(vault.keys.single.name, 'retry');
    },
  );
  test('generated key metadata reloads; rename preserves identity and removal erases the secret', () async {
    final vault = Credentials();
    await vault.load();
    addTearDown(vault.dispose);
    await vault.importKey(name: 'generated', material: '', generate: true);
    final original = vault.keys.single;
    expect(original.algorithm, 'Ed25519');
    expect(original.encrypted, isFalse);
    expect(vault.publicKey(original.id), startsWith('ssh-ed25519 '));
    final index = await vault.storage.read(key: 'key-index');
    expect(index!.contains('PRIVATE KEY'), isFalse);
    await vault.rename(original.id, 'renamed');
    final reload = Credentials();
    await reload.load();
    addTearDown(reload.dispose);
    expect(reload.keys.single.id, original.id);
    expect(reload.keys.single.name, 'renamed');
    expect(reload.keys.single.fingerprint, original.fingerprint);
    await reload.remove(original.id);
    expect(
      await reload.storage.containsKey(key: 'private:${original.id}'),
      isFalse,
    );
    expect(reload.keys, isEmpty);
    await expectLater(
      vault.importKey(name: 'invalid', material: 'not a private key'),
      throwsA(KeyMaterialFailure.invalid),
    );
  });

  test('saved passwords are scoped to endpoint and never enter workspace preferences', () async {
    final vault = Credentials();
    addTearDown(vault.dispose);
    final workspace = await Workspace.load();
    addTearDown(workspace.dispose);
    await workspace.saveHost(host);
    await vault.savePassword(host, 'test-only-password');
    expect(await vault.password(host), 'test-only-password');
    final changed = HostProfile.fromJson({
      ...host.toJson(),
      'username': 'other',
    });
    expect(await vault.password(changed), isNull);
    final preferences = await SharedPreferencesAsync().getString('workspace');
    expect(preferences!.contains('test-only-password'), isFalse);
    final revision = vault.passwordRevision;
    await expectLater(
      vault.applyPasswords(
        revision,
        {changed: 'foreign'},
        () async {},
        addOnly: true,
      ),
      throwsStateError,
    );
    await expectLater(
      vault.applyPasswords(revision, {
        host: 'incoming',
      }, () async => throw StateError('workspace write failed')),
      throwsStateError,
    );
    expect(await vault.password(host), 'test-only-password');
    await vault.savePassword(host, '');
    await expectLater(
      vault.applyPasswords(revision, {host: 'stale'}, () async {}),
      throwsStateError,
    );
    expect(await vault.password(host), '');
    await vault.savePassword(host, null);
    expect(await vault.password(host), isNull);
  });

  final fixture = Platform.environment['SSH_TEST_FIXTURE'];
  test(
    'real key authentication: Ed25519, RSA, ECDSA, encrypted-key retry, saved unlock, cancel and trust rejection',
    () async {
      final data = jsonDecode(File(fixture!).readAsStringSync()) as Map;
      final vault = Credentials();
      await vault.load();
      final known = KnownHosts();
      await known.load();
      var calls = 0;
      var cancel = false;
      Completer<(String, bool)?>? gate;
      final manager = SshConnections(
        knownHosts: known,
        findHost: (_) => null,
        credentials: vault,
        unlockKey: (key, failed, _, _) async {
          calls++;
          if (gate != null) return gate.future;
          if (cancel) return null;
          return (
            failed ? data['password'] as String : 'wrong-test-passphrase',
            failed,
          );
        },
      );
      addTearDown(() {
        manager.dispose();
        vault.dispose();
        known.dispose();
      });
      final prompts = Prompts(data['password'] as String);
      final fixtures = data['privateKeys'] as List;
      for (var i = 0; i < fixtures.length; i++) {
        final source = fixtures[i] as Map;
        await vault.importKey(
          name: 'key-$i',
          material: await File(source['path'] as String).readAsString(),
          passphrase: source['encrypted'] == true
              ? data['password'] as String
              : '',
        );
        final key = vault.keys.last;
        expect(key.fingerprint, source['fingerprint']);
        final profile = HostProfile(
          id: 'key-host-$i',
          name: 'key-host',
          address: '127.0.0.1',
          port: data['port'] as int,
          username: 'key',
          authentication: Authentication.key,
          keyId: key.id,
        );
        final directory = manager.createSftp(profile);
        await manager.connect(directory.connection, prompts);
        expect(
          directory.connection.status,
          ConnectionStatus.connected,
          reason: '$i: ${directory.connection.failure}',
        );
        expect(directory.entries.any((e) => e.filename == 'hello.txt'), isTrue);
        final terminal = await manager.newShell(directory.connection);
        expect(terminal.exited, isFalse);
        manager.closeSession(terminal);
        manager.closeSftp(directory);
        if (i == 3) {
          expect(
            calls,
            2,
            reason:
                'Incorrect unlock is retried without abandoning the connection',
          );
          expect(vault.keys.last.passphraseSaved, isTrue);
          final next = manager.createSftp(profile);
          await manager.connect(next.connection, prompts);
          expect(next.connection.status, ConnectionStatus.connected);
          expect(calls, 2, reason: 'Saved unlock does not prompt again');
          manager.closeSftp(next);
          await vault.clearPassphrase(key.id);
          expect(vault.keys.last.passphraseSaved, isFalse);
          cancel = true;
          final cancelled = manager.createSftp(profile);
          await manager.connect(cancelled.connection, prompts);
          expect(cancelled.connection.status, ConnectionStatus.disconnected);
          expect(cancelled.connection.failure, ConnectionFailure.cancelled);
          manager.closeSftp(cancelled);
          final before = calls;
          await known.remove(known.entries.single);
          prompts.decision = null;
          final rejected = manager.createSftp(profile);
          await manager.connect(rejected.connection, prompts);
          expect(rejected.connection.failure, ConnectionFailure.trust);
          expect(
            calls,
            before,
            reason: 'Trust rejection precedes private-key access',
          );
          manager.closeSftp(rejected);
        }
      }
      expect(prompts.passwords, 0);
      prompts.decision = TrustDecision.save;
      final savedHost = HostProfile(
        id: 'saved-password',
        name: 'saved-password',
        address: '127.0.0.1',
        port: data['port'] as int,
        username: data['username'] as String,
        authentication: Authentication.password,
      );
      await vault.savePassword(savedHost, data['password'] as String);
      final saved = manager.createSftp(savedHost);
      await manager.connect(saved.connection, prompts);
      expect(saved.connection.status, ConnectionStatus.connected);
      expect(prompts.passwords, 0);
      manager.closeSftp(saved);
      await vault.savePassword(savedHost, null);
      final temporary = manager.createSftp(savedHost);
      await manager.connect(temporary.connection, prompts);
      expect(temporary.connection.status, ConnectionStatus.connected);
      expect(prompts.passwords, 1);
      manager.closeSftp(temporary);

      prompts.passwordGate = Completer<String?>();
      prompts.rememberPassword = true;
      final latePassword = manager.createSftp(savedHost);
      final passwordCalls = prompts.passwords;
      final passwordAttempt = manager.connect(latePassword.connection, prompts);
      await until(() => prompts.passwords > passwordCalls, 'pending password');
      manager.closeSftp(latePassword);
      prompts.passwordGate!.complete(data['password'] as String);
      await passwordAttempt;
      expect(latePassword.connection.status, ConnectionStatus.disconnected);
      expect(await vault.password(savedHost), isNull);
      prompts.passwordGate = null;

      final rememberedPassword = manager.createSftp(savedHost);
      await manager.connect(rememberedPassword.connection, prompts);
      expect(rememberedPassword.connection.status, ConnectionStatus.connected);
      expect(await vault.password(savedHost), data['password']);
      manager.closeSftp(rememberedPassword);

      final encryptedKey = vault.keys.last;
      gate = Completer<(String, bool)?>();
      final delayedHost = HostProfile(
        id: 'delayed-unlock',
        name: 'delayed-unlock',
        address: '127.0.0.1',
        port: data['port'] as int,
        username: 'key',
        authentication: Authentication.key,
        keyId: encryptedKey.id,
      );
      final delayed = manager.createSftp(delayedHost);
      final before = calls;
      final connecting = manager.connect(delayed.connection, prompts);
      await until(() => calls > before, 'pending key unlock');
      manager.closeSftp(delayed);
      gate.complete((data['password'] as String, true));
      await connecting;
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(delayed.connection.status, ConnectionStatus.disconnected);
      expect(vault.keys.last.passphraseSaved, isFalse);
      gate = null;

      await vault.importKey(
        name: 'generated-for-server',
        material: '',
        generate: true,
      );
      final generated = vault.keys.last;
      await File(data['publicKeyFile'] as String)
          .writeAsString(vault.publicKey(generated.id));
      final generatedHost = HostProfile(
        id: 'generated',
        name: 'generated',
        address: '127.0.0.1',
        port: data['port'] as int,
        username: 'key',
        authentication: Authentication.key,
        keyId: generated.id,
      );
      final generatedSession = manager.createSftp(generatedHost);
      await manager.connect(generatedSession.connection, prompts);
      expect(generatedSession.connection.status, ConnectionStatus.connected);
      manager.closeSftp(generatedSession);
    },
    skip: fixture == null
        ? 'Set SSH_TEST_FIXTURE for real key authentication.'
        : false,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}

class _FailingIndexStorage extends FlutterSecureStorage {
  bool fail = true;
  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) {
    if (fail && key == 'key-index') {
      throw PlatformException(code: 'test-storage-unavailable');
    }
    return super.write(
      key: key,
      value: value,
      iOptions: iOptions,
      aOptions: aOptions,
      lOptions: lOptions,
      webOptions: webOptions,
      mOptions: mOptions,
      wOptions: wOptions,
    );
  }
}
