import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:oxideterm_mobile/ssh/connections.dart';
import 'package:oxideterm_mobile/ssh/credentials.dart';
import 'package:oxideterm_mobile/ssh/known_hosts.dart';
import 'package:oxideterm_mobile/workspace/host_profile.dart';
import 'package:oxideterm_mobile/workspace/session_info.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/ssh_connection_test.dart' show Prompts, until;

// Run only on a disposable emulator. Fixture material comes from a local,
// ignored --dart-define-from-file and never belongs in the shipping entrypoint.
// Keep the app installed with --no-uninstall between prepare and restore.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const fixture = String.fromEnvironment('NATIVE_SSH_FIXTURE');
  const address = String.fromEnvironment('NATIVE_SSH_ADDRESS');
  const phase = String.fromEnvironment('NATIVE_CREDENTIAL_PHASE');

  testWidgets(
    'native credentials: $phase',
    (tester) async {
      await tester.runAsync(() async {
        expect(['prepare', 'restore'], contains(phase));
        final data = jsonDecode(fixture) as Map<String, dynamic>;
        final sources = data['keys'] as List;
        final password = data['password'] as String;
        final vault = Credentials();
        final known = KnownHosts();
        final preferences = SharedPreferencesAsync();
        await vault.load();
        await known.load();
        var unlocks = 0;
        var cancelled = false;
        final manager = SshConnections(
          knownHosts: known,
          credentials: vault,
          findHost: (_) => null,
          unlockKey: (_, failed, _, _) async {
            unlocks++;
            if (cancelled) return null;
            return (failed ? password : 'incorrect-test-passphrase', failed);
          },
        );
        final prompts = Prompts(password);
        final passwordHost = HostProfile(
          id: 'native-credential-test',
          name: 'native-credential-test',
          address: address,
          port: data['port'] as int,
          username: data['username'] as String,
          authentication: Authentication.password,
        );
        try {
          if (phase == 'prepare') {
            expect(vault.keys, isEmpty, reason: 'Use a fresh test emulator');
            expect(known.entries, isEmpty);
            expect(
              await preferences.getString('nativeCredentialCheckpoint'),
              isNull,
            );
            for (var i = 0; i < sources.length; i++) {
              final source = sources[i] as Map;
              await vault.importKey(
                name: 'native-$i',
                material: source['pem'] as String,
                passphrase: source['encrypted'] == true ? password : '',
              );
              expect(vault.keys.last.fingerprint, source['fingerprint']);
            }
            await vault.importKey(
              name: 'native-generated',
              material: '',
              generate: true,
              passphrase: password,
            );
            await vault.rename(vault.keys.last.id, 'native-renamed');
            await vault.savePassword(passwordHost, password);
          } else {
            final savedCheckpoint = await preferences.getString(
              'nativeCredentialCheckpoint',
            );
            expect(
              savedCheckpoint,
              isNotNull,
              reason: 'Run prepare with --no-uninstall before rebooting',
            );
            final checkpoint = jsonDecode(savedCheckpoint!);
            expect(_metadata(vault), checkpoint);
            expect(vault.keys.last.name, 'native-renamed');
            expect(vault.keys.last.encrypted, isTrue);
            expect(vault.keys.last.passphraseSaved, isFalse);
          }

          expect(await vault.password(passwordHost) == password, isTrue);
          final changed = HostProfile.fromJson({
            ...passwordHost.toJson(),
            'username': 'different-account',
          });
          expect(await vault.password(changed), isNull);

          for (var i = 0; i < sources.length; i++) {
            final key = vault.keys.singleWhere((k) => k.name == 'native-$i');
            final profile = HostProfile(
              id: 'native-key-$i',
              name: 'native-key-$i',
              address: address,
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
            expect(
              directory.entries.any((e) => e.filename == 'hello.txt'),
              isTrue,
            );
            final terminal = await manager.newShell(directory.connection);
            terminal.terminal.textInput(
              "printf '\\116\\101\\124\\111\\126\\105\\137\\113\\105\\131\\137\\117\\113\\n'\r",
            );
            await until(
              () => _terminalText(terminal).contains('NATIVE_KEY_OK'),
              'native SSH command result',
            );
            manager.closeSession(terminal);
            expect(directory.connection.status, ConnectionStatus.connected);
            manager.closeSftp(directory);
          }
          expect(unlocks, phase == 'prepare' ? 2 : 0);
          expect(
            vault.keys.singleWhere((k) => k.name == 'native-3').passphraseSaved,
            isTrue,
          );
          final saved = manager.createSftp(passwordHost);
          await manager.connect(saved.connection, prompts);
          expect(saved.connection.status, ConnectionStatus.connected);
          expect(prompts.passwords, 0);
          manager.closeSftp(saved);

          if (Platform.isAndroid) {
            await _checkAndroidFiles(password);
          }
          if (phase == 'prepare') {
            await preferences.setString(
              'nativeCredentialCheckpoint',
              jsonEncode(_metadata(vault)),
            );
          } else {
            final encrypted = vault.keys.singleWhere(
              (k) => k.name == 'native-3',
            );
            await vault.clearPassphrase(encrypted.id);
            cancelled = true;
            final profile = HostProfile(
              id: 'native-cancel',
              name: 'native-cancel',
              address: address,
              port: data['port'] as int,
              username: 'key',
              authentication: Authentication.key,
              keyId: encrypted.id,
            );
            final rejected = manager.createSftp(profile);
            await manager.connect(rejected.connection, prompts);
            expect(rejected.connection.failure, ConnectionFailure.cancelled);
            manager.closeSftp(rejected);
            expect(
              vault.keys
                  .singleWhere((k) => k.id == encrypted.id)
                  .passphraseSaved,
              isFalse,
            );
            for (final key in vault.keys) {
              await vault.remove(key.id);
              expect(
                await vault.storage.containsKey(key: 'private:${key.id}'),
                isFalse,
              );
            }
            await vault.savePassword(passwordHost, null);
            expect(await vault.password(passwordHost), isNull);
            await vault.load();
            expect(vault.keys, isEmpty);
            for (final entry in known.entries) {
              await known.remove(entry);
            }
            await preferences.remove('nativeCredentialCheckpoint');
          }
        } finally {
          manager.dispose();
          known.dispose();
          vault.dispose();
        }
      });
    },
    skip: fixture.isEmpty || address.isEmpty || phase.isEmpty,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}

List<Map<String, Object>> _metadata(Credentials vault) => [
  for (final key in vault.keys)
    {'id': key.id, 'name': key.name, 'fingerprint': key.fingerprint},
];

String _terminalText(TerminalSession session) => [
  for (var i = 0; i < session.terminal.buffer.lines.length; i++)
    session.terminal.buffer.lines[i].getText(),
].join('\n');

Future<void> _checkAndroidFiles(String password) async {
  final root = (await getApplicationSupportDirectory()).parent;
  var checked = 0;
  for (final relative in ['shared_prefs', 'files/datastore']) {
    final directory = Directory('${root.path}/$relative');
    if (!await directory.exists()) continue;
    await for (final file in directory.list(recursive: true)) {
      if (file is! File) continue;
      final content = latin1.decode(await file.readAsBytes());
      expect(
        content.contains(password),
        isFalse,
        reason: 'Plaintext credential in persistent storage',
      );
      expect(content.contains('BEGIN OPENSSH PRIVATE KEY'), isFalse);
      checked++;
    }
  }
  expect(
    checked,
    greaterThan(0),
    reason: 'Native preference files must be inspected',
  );
}
