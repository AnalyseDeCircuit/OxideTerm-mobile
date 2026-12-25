import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxideterm_mobile/l10n/generated/app_localizations.dart';
import 'package:oxideterm_mobile/screens/files_page.dart';
import 'package:oxideterm_mobile/settings/app_settings.dart';
import 'package:oxideterm_mobile/ssh/proxy_socket.dart';
import 'package:oxideterm_mobile/terminal/mobile_terminal.dart';
import 'package:oxideterm_mobile/terminal/terminal_tools.dart';
import 'package:oxideterm_mobile/workspace/host_profile.dart';
import 'package:oxideterm_mobile/workspace/session_info.dart';
import 'package:oxideterm_mobile/workspace/ssh_config_import.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  group('connectThroughProxy', () {
    test('completes HTTP CONNECT handshake with Basic auth and forwards payload', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      String? receivedHeader;
      server.listen((client) {
        final buf = <int>[];
        late StreamSubscription<List<int>> sub;
        sub = client.listen((chunk) {
          buf.addAll(chunk);
          final text = latin1.decode(buf);
          if (text.contains('\r\n\r\n')) {
            receivedHeader = text;
            // Send HTTP 200 plus an immediate SSH banner in the same TCP write
            // to verify leftover bytes after \r\n\r\n are preserved.
            client.add(
              ascii.encode(
                'HTTP/1.1 200 Connection Established\r\n\r\nSSH-2.0-Test\r\n',
              ),
            );
            sub.cancel();
            client.close();
          }
        });
      });

      final sshSocket = await connectThroughProxy(
        proxy: SshProxyConfig(
          type: ProxyType.http,
          host: '127.0.0.1',
          port: server.port,
          username: 'alice',
        ),
        targetHost: 'example.internal',
        targetPort: 2222,
        password: 'secret-proxy-password',
      );
      addTearDown(() => sshSocket.destroy());

      final expectedToken = base64Encode(
        utf8.encode('alice:secret-proxy-password'),
      );
      expect(
        receivedHeader,
        contains('CONNECT example.internal:2222 HTTP/1.1'),
      );
      expect(
        receivedHeader,
        contains('Proxy-Authorization: Basic $expectedToken'),
      );

      final banner = await sshSocket.stream
          .map((chunk) => utf8.decode(chunk))
          .join();
      expect(banner, 'SSH-2.0-Test\r\n');
    });

    test(
      'completes SOCKS5 RFC 1929 username/password auth and CONNECT',
      () async {
        final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(server.close);

        final seenSteps = <String>[];
        server.listen((client) async {
          final it = StreamIterator(client);
          Future<List<int>> read() async {
            await it.moveNext();
            return it.current;
          }

          final greeting = await read();
          expect(greeting, [0x05, 0x02, 0x00, 0x02]);
          seenSteps.add('greeting');
          client.add([0x05, 0x02]); // require username/password

          final auth = await read();
          expect(auth[0], 0x01);
          final uLen = auth[1];
          final user = utf8.decode(auth.sublist(2, 2 + uLen));
          final pLen = auth[2 + uLen];
          final pass = utf8.decode(auth.sublist(3 + uLen, 3 + uLen + pLen));
          expect(user, 'bob');
          expect(pass, 's5-pass');
          seenSteps.add('auth');
          client.add([0x01, 0x00]); // auth ok

          final req = await read();
          expect(req.sublist(0, 4), [0x05, 0x01, 0x00, 0x03]); // domain
          final hostLen = req[4];
          final host = utf8.decode(req.sublist(5, 5 + hostLen));
          final port = (req[5 + hostLen] << 8) | req[6 + hostLen];
          expect(host, 'db.internal');
          expect(port, 22);
          seenSteps.add('connect');
          // Reply success + IPv4 0.0.0.0:0 + immediate payload
          client.add([
            0x05,
            0x00,
            0x00,
            0x01,
            0,
            0,
            0,
            0,
            0,
            0,
            ...ascii.encode('SSH-2.0-Socks5\r\n'),
          ]);
          await client.close();
        });

        final sshSocket = await connectThroughProxy(
          proxy: SshProxyConfig(
            type: ProxyType.socks5,
            host: '127.0.0.1',
            port: server.port,
            username: 'bob',
          ),
          targetHost: 'db.internal',
          targetPort: 22,
          password: 's5-pass',
        );
        addTearDown(() => sshSocket.destroy());

        final banner = await sshSocket.stream
            .map((chunk) => utf8.decode(chunk))
            .join();
        expect(seenSteps, ['greeting', 'auth', 'connect']);
        expect(banner, 'SSH-2.0-Socks5\r\n');
      },
    );
  });

  group('terminal_tools', () {
    test('extracts soft-wrapped lines and deduplicated URLs most-recent-first', () {
      final term = MobileTerminal();
      term.resize(30, 12);
      term.write(
        'Visit https://oxideterm.app/docs.\r\n'
        'Auth: (https://login.example.com/oauth?code=1234567890&state=xyz)\r\n'
        'Repeat https://oxideterm.app/docs\r\n'
        'Ignore ftp://files.example.com/a.tar\r\n',
      );
      final urls = extractTerminalUrls(term);
      expect(urls, [
        'https://oxideterm.app/docs',
        'https://login.example.com/oauth?code=1234567890&state=xyz',
      ]);
      final lines = extractTerminalLines(term);
      expect(
        lines.join('\n'),
        contains('https://login.example.com/oauth?code=1234567890&state=xyz'),
      );
    });
  });

  group('parseSshConfig', () {
    test('parses hosts, defaults, multi-hop ProxyJump, and reports skipped directives', () {
      const sample = '''
# Global defaults
Host *
  User default-ops
  Port 2200

Include ~/.ssh/config.d/*

Host bastion
  HostName 198.51.100.2
  User jump
  Port 2222
  IdentityFile ~/.ssh/id_ed25519

Host prod-db *.ignored
  HostName=10.0.0.14
  User postgres
  ProxyJump bastion,admin@198.51.100.9:2223
  ProxyCommand ssh -W %h:%p bastion

Match host legacy
  User old
''';
      final result = parseSshConfig(sample);
      expect(result.hosts.map((h) => h.name).toList(), ['bastion', 'prod-db']);

      final bastion = result.hosts[0];
      expect(bastion.address, '198.51.100.2');
      expect(bastion.port, 2222);
      expect(bastion.username, 'jump');
      expect(bastion.authentication, Authentication.key);

      final db = result.hosts[1];
      expect(db.address, '10.0.0.14');
      expect(db.port, 2200); // inherited from Host *
      expect(db.username, 'postgres');
      expect(db.proxyChain, hasLength(2));
      expect(db.proxyChain[0].name, 'bastion');
      expect(db.proxyChain[0].address, '198.51.100.2');
      expect(db.proxyChain[0].port, 2222);
      expect(db.proxyChain[0].username, 'jump');
      expect(db.proxyChain[1].address, '198.51.100.9');
      expect(db.proxyChain[1].port, 2223);
      expect(db.proxyChain[1].username, 'admin');

      expect(
        result.skippedDirectives,
        containsAll(['Include', 'Match', 'ProxyCommand']),
      );
    });
  });

  group('FilesPage batch multi-select', () {
    testWidgets(
      'selects multiple entries and triggers batch download and delete',
      (tester) async {
        final settings = (await tester.runAsync(AppSettings.load))!;
        addTearDown(settings.dispose);

        const host = HostProfile(
          id: 'h1',
          name: 'prod-01',
          address: '198.51.100.10',
          port: 22,
          username: 'ops',
          authentication: Authentication.key,
        );
        const session = SftpSessionInfo(
          id: 's1',
          connectionId: 'c1',
          host: host,
          path: '/var/log',
          status: ConnectionStatus.connected,
          entries: [
            RemoteEntry(
              name: 'app.log',
              permissions: '-rw-r--r--',
              detail: '12-25 10:00',
              directory: false,
              size: '12 KB',
            ),
            RemoteEntry(
              name: 'error.log',
              permissions: '-rw-r--r--',
              detail: '12-25 10:05',
              directory: false,
              size: '4 KB',
            ),
          ],
        );

        final downloaded = <List<String>>[];
        final deleted = <List<String>>[];

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            theme: settings.palette.theme,
            home: FilesPage(
              session: session,
              sessions: const [session],
              palette: settings.palette,
              transparency: settings.transparency,
              onBack: () {},
              onBatchDownload: (items) =>
                  downloaded.add(items.map((e) => e.name).toList()),
              onBatchDelete: (items) =>
                  deleted.add(items.map((e) => e.name).toList()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Open more menu and enter multi-select mode.
        await tester.tap(find.byTooltip('Connection actions'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Select items'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('app.log'));
        await tester.tap(find.text('error.log'));
        await tester.pumpAndSettle();
        expect(find.text('2 selected'), findsOneWidget);

        await tester.tap(find.text('Download'));
        await tester.pumpAndSettle();
        expect(downloaded, [
          ['app.log', 'error.log'],
        ]);

        // Re-enter multi-select mode and verify batch delete.
        await tester.tap(find.byTooltip('Connection actions'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Select items'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('error.log'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        expect(deleted, [
          ['error.log'],
        ]);
      },
    );
  });
}
