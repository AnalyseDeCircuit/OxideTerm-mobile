import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxideterm_mobile/design/page_parts.dart';
import 'package:oxideterm_mobile/l10n/generated/app_localizations.dart';
import 'package:oxideterm_mobile/screens/app_shell.dart';
import 'package:oxideterm_mobile/screens/cloud_pull_page.dart';
import 'package:oxideterm_mobile/settings/app_settings.dart';
import 'package:oxideterm_mobile/settings/settings_controls.dart';
import 'package:oxideterm_mobile/ssh/credentials.dart';
import 'package:oxideterm_mobile/cloud_sync/workspace_sync.dart';
import 'package:oxideterm_mobile/workspace/host_profile.dart';
import 'package:oxideterm_mobile/workspace/mosh_profile.dart';
import 'package:oxideterm_mobile/workspace/workspace.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

const _inputError =
    'Enter a valid HTTPS server URL without credentials, a query or a fragment.';
const _proxyReason = 'Custom proxies and proxy commands aren’t supported';

Future<(HttpServer, String)> _startFixtureServer() async {
  const fixture = 'test/fixtures/cloud_sync';
  final objects = {
    for (final name in ['left', 'right'])
      File('$fixture/$name.path')
          .readAsStringSync(): File('$fixture/$name.oxide')
          .readAsBytesSync(),
  };
  final [left, right] = objects.keys.toList();
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    final path = request.uri.path;
    final response = request.response;
    if (request.method != 'GET' ||
        request.headers.value(HttpHeaders.authorizationHeader) !=
            'Bearer fixture-token') {
      response.statusCode = 403;
    } else if (path == '/storage/v1/namespaces/preview space/objects' ||
        path == '/storage/v1/namespaces/preview%20space/objects') {
      final cursor = request.uri.queryParameters['cursor'];
      response.write(
        jsonEncode({
          'objects': [
            for (final p in cursor == null ? [right] : [left]) {'path': p},
          ],
          'nextCursor': cursor == null ? 'next-page' : null,
        }),
      );
    } else {
      final object = objects.entries
          .where((entry) => path.endsWith('/${entry.key}'))
          .firstOrNull;
      if (object == null) {
        response.statusCode = 404;
      } else {
        response.add(object.value);
      }
    }
    await response.close();
  });
  return (server, 'http://127.0.0.1:${server.port}/storage');
}

class _SupportDirectory extends PathProviderPlatform {
  _SupportDirectory(this.path);
  final String path;
  @override
  Future<String?> getApplicationSupportPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Credentials vault;
  setUp(() {
    vault = Credentials();
    addTearDown(vault.dispose);
  });
  if (Platform.environment.containsKey('SYNC_PREVIEW_PNG')) {
    setUpAll(() async {
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
      final mono = FontLoader('JetBrains Mono')
        ..addFont(
          rootBundle.load(
            'assets/fonts/JetBrainsMono/JetBrainsMonoNerdFontMono-Regular.ttf',
          ),
        );
      await mono.load();
    });
  }
  testWidgets(
    'two-way preview waits for a conflict choice and keeps a denied upload resumable',
    (tester) async {
      tester.view.physicalSize = const Size(391, 680);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final dir = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('oxide-sync-ui'),
      ))!;
      final old = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _SupportDirectory(dir.path);
      FlutterSecureStorage.setMockInitialValues({});
      addTearDown(() async {
        PathProviderPlatform.instance = old;
        await dir.delete(recursive: true);
      });
      final (server, endpoint) = (await tester.runAsync(_startFixtureServer))!;
      addTearDown(() => server.close(force: true));
      final settings = (await tester.runAsync(AppSettings.load))!,
          ws = (await tester.runAsync(Workspace.load))!;
      addTearDown(settings.dispose);
      addTearDown(ws.dispose);
      const mosh = MoshProfile(
        id: 'device-mosh',
        name: 'Lab Mosh',
        address: '192.0.2.80',
        username: 'ops',
        authentication: Authentication.password,
      );
      await tester.runAsync(() async {
        await ws.saveMoshProfile(mosh);
        await vault.savePassword(mosh.toBootstrapHost(), 'fixture-mosh-only');
      });
      final capture = GlobalKey();
      final font = Platform.environment['UI_LATIN_FONT'];
      if (font != null) {
        await tester.runAsync(() async {
          await (FontLoader('SyncVisual')
                ..addFont(File(font).readAsBytes().then(ByteData.sublistView)))
              .load();
        });
      }
      final app = RepaintBoundary(
        key: capture,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          theme: settings.palette.theme.copyWith(
            textTheme: settings.palette.theme.textTheme.apply(
              fontFamily: font == null ? null : 'SyncVisual',
            ),
          ),
          home: Scaffold(
            body: CloudPullBody(
              settings: settings,
              workspace: ws,
              credentials: vault,
            ),
          ),
        ),
      );
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      for (final (i, value) in [
        endpoint,
        'preview space',
        'fixture-token',
        'synthetic sync fixture password',
      ].indexed) {
        await tester.enterText(fields.at(i), value);
      }
      Future<void> tapUntil(String button, String target) async {
        if (find.text(button).evaluate().isEmpty) {
          await tester.scrollUntilVisible(find.text(button), 150);
        }
        await tester.ensureVisible(find.text(button));
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(find.text(button));
          await tester.pump();
          for (
            var n = 0;
            n < 160 && find.text(target).evaluate().isEmpty;
            n++
          ) {
            await Future<void>.delayed(const Duration(milliseconds: 40));
            await tester.pump();
          }
        });
        await tester.pumpAndSettle();
        expect(find.text(target), findsOneWidget);
      }

      await tester.tap(find.byType(CompactSwitch));
      await tester.pumpAndSettle();
      await tapUntil('Preview two-way sync', 'Choose a version');
      expect(find.text(_proxyReason), findsOneWidget);
      expect(find.text('Choose a local key before connecting'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.widgetWithText(ActionButton, 'Preview passwords'),
        150,
      );
      expect(
        tester
            .widget<ActionButton>(
              find.widgetWithText(ActionButton, 'Preview passwords'),
            )
            .onPressed,
        isNull,
      );
      final output = Platform.environment['SYNC_PREVIEW_PNG'];
      if (output != null) {
        await tester.runAsync(() async {
          final img =
              await (capture.currentContext!.findRenderObject()
                      as RenderRepaintBoundary)
                  .toImage();
          final b = await img.toByteData(format: ui.ImageByteFormat.png);
          await File(output).writeAsBytes(b!.buffer.asUint8List());
          img.dispose();
        });
      }
      await tester.scrollUntilVisible(find.text('Conflict A'), -150);
      await tester.tap(find.text('Conflict A'));
      await tester.pumpAndSettle();
      expect(find.text('Choose a version'), findsOneWidget);
      expect(find.byIcon(Icons.radio_button_checked), findsOneWidget);
      expect(
        tester
            .widget<ActionButton>(
              find.widgetWithText(ActionButton, 'Preview passwords'),
            )
            .onPressed,
        isNotNull,
      );
      await tester.scrollUntilVisible(find.text('Conflict B'), -150);
      await tester.tap(find.text('Conflict B'));
      await tester.pumpAndSettle();
      expect(find.text('Choose a version'), findsOneWidget);
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.text('Conflict B'),
            matching: find.byType(InkWell),
          ),
          matching: find.byIcon(Icons.radio_button_checked),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.text('Conflict A'),
            matching: find.byType(InkWell),
          ),
          matching: find.byIcon(Icons.radio_button_unchecked),
        ),
        findsOneWidget,
      );
      await tapUntil('Preview passwords', 'Phone → Cloud');
      expect(find.textContaining('fixture-mosh-only'), findsNothing);
      expect(ws.hosts, isEmpty);
      await tester.ensureVisible(find.text('Phone → Cloud'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Phone → Cloud'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      expect(find.text('Skip'), findsOneWidget);
      if (output != null) {
        await tester.runAsync(() async {
          final img =
              await (capture.currentContext!.findRenderObject()
                      as RenderRepaintBoundary)
                  .toImage();
          final b = await img.toByteData(format: ui.ImageByteFormat.png);
          await File('$output-plan.png').writeAsBytes(b!.buffer.asUint8List());
          img.dispose();
        });
      }
      await tapUntil(
        'Confirm sync',
        'Check that your cloud account or token can both read and write in this sync space.',
      );
      expect(find.text('Resume pending upload'), findsOneWidget);
      expect(ws.hosts.any((h) => h.name == 'Conflict B'), true);
      expect(find.textContaining('can both read and write'), findsOneWidget);
      await tester.ensureVisible(find.text('Switch sync source'));
      await tester.tap(find.text('Switch sync source'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        await tester.pumpWidget(app);
        for (
          var i = 0;
          i < 100 && find.text('Resume pending upload').evaluate().isEmpty;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 30));
          await tester.pump();
        }
      });
      expect(find.text('Resume pending upload'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField).at(2)).controller!.text,
        '',
      );
      expect(tester.takeException(), isNull);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  for (final size in [const Size(320, 568), const Size(391, 623)]) {
    testWidgets(
      'CloudPullBody source form validates, toggles secret visibility, and fits ${size.width.toInt()}px width',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final settings = (await tester.runAsync(AppSettings.load))!;
        final workspace = (await tester.runAsync(Workspace.load))!;
        addTearDown(settings.dispose);
        addTearDown(workspace.dispose);

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            theme: settings.palette.theme,
            home: Scaffold(
              body: CloudPullBody(
                settings: settings,
                workspace: workspace,
                credentials: vault,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Sync source'), findsOneWidget);
        expect(find.text('HTTP JSON'), findsOneWidget);
        expect(find.textContaining('never saved'), findsOneWidget);
        final passwords = find.byType(CompactSwitch);
        expect(tester.widget<CompactSwitch>(passwords).value, isFalse);
        await tester.tap(passwords);
        await tester.pumpAndSettle();
        expect(tester.widget<CompactSwitch>(passwords).value, isTrue);
        expect(find.textContaining('End-to-end encrypted'), findsOneWidget);

        // Both secret fields start obscured and toggle independently.
        final tokenField = find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.hintText == 'Required',
        );
        expect(tokenField, findsNWidgets(2));
        expect(tester.widget<TextField>(tokenField.at(0)).obscureText, isTrue);
        expect(tester.widget<TextField>(tokenField.at(1)).obscureText, isTrue);

        final eyeButtons = find.byTooltip('Show or hide secret');
        expect(eyeButtons, findsNWidgets(2));
        await tester.tap(eyeButtons.at(0));
        await tester.pump();
        expect(tester.widget<TextField>(tokenField.at(0)).obscureText, isFalse);
        expect(tester.widget<TextField>(tokenField.at(1)).obscureText, isTrue);

        await tester.ensureVisible(find.text('Preview SSH import'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Preview SSH import'));
        await tester.pumpAndSettle();
        expect(find.text(_inputError), findsOneWidget);

        await tester.enterText(
          find.byWidgetPredicate(
            (w) =>
                w is TextField &&
                w.decoration?.hintText == 'https://sync.example.com',
          ),
          'https://sync.example.test',
        );
        await tester.pump();
        expect(find.text(_inputError), findsNothing);

        await tester.enterText(tokenField.last, 'short');
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Preview two-way sync'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Preview two-way sync'));
        await tester.pumpAndSettle();
        expect(find.textContaining('at least 6 UTF-8 bytes'), findsOneWidget);
        await tester.ensureVisible(tokenField.first);
        await tester.enterText(tokenField.first, 'fixture-source-token');
        // Revealing a token must not switch it to a regular keyboard.
        final revealed = tester.testTextInput.setClientArgs!;
        expect(revealed['obscureText'], isFalse);
        expect(revealed['enableSuggestions'], isFalse);
        expect(revealed['enableIMEPersonalizedLearning'], isFalse);
        await tester.ensureVisible(find.text('Storage'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Storage'));
        await tester.pumpAndSettle();
        expect(find.text('WebDAV'), findsOneWidget);
        expect(find.text('Google Drive'), findsOneWidget);
        await tester.tap(find.text('S3 / OSS'));
        await tester.pumpAndSettle();
        expect(find.text('Bucket'), findsOneWidget);
        expect(find.text('Session token'), findsOneWidget);
        expect(find.text('Authentication'), findsNothing);
        await tester.ensureVisible(passwords);
        expect(tester.widget<CompactSwitch>(passwords).value, isFalse);
        final secretKey = find.descendant(
          of: find.widgetWithText(FieldRow, 'Secret access key'),
          matching: find.byType(TextField),
        );
        expect(tester.widget<TextField>(secretKey).controller!.text, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'CloudPullBody previews v3 fixtures, supports select-all, applies hosts, and preserves non-secret source inputs',
    (tester) async {
      tester.view.physicalSize = const Size(320, 623);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final (server, endpoint) = await tester
          .runAsync(_startFixtureServer)
          .then((v) => v!);
      addTearDown(() => server.close(force: true));

      final settings = (await tester.runAsync(AppSettings.load))!;
      final workspace = (await tester.runAsync(Workspace.load))!;
      addTearDown(settings.dispose);
      addTearDown(workspace.dispose);

      var openedHosts = 0;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          theme: settings.palette.theme,
          home: Scaffold(
            body: CloudPullBody(
              settings: settings,
              credentials: vault,
              workspace: workspace,
              onOpenHosts: () => openedHosts++,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final urlField = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            w.decoration?.hintText == 'https://sync.example.com',
      );
      final nsField = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.hintText == 'e.g. default',
      );
      final secretFields = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.hintText == 'Required',
      );

      await tester.enterText(urlField, endpoint);
      await tester.enterText(nsField, 'preview space');
      await tester.enterText(secretFields.at(0), 'fixture-token');
      await tester.enterText(
        secretFields.at(1),
        'synthetic sync fixture password',
      );
      await tester.pump();

      await tester.runAsync(() async {
        await tester.tap(find.text('Preview SSH import'));
        await tester.pump();
        for (var i = 0; i < 60; i++) {
          if (find.text('Desktop host').evaluate().isNotEmpty) break;
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();

      expect(find.text('1 available · 3 total'), findsOneWidget);
      expect(find.text('Desktop host'), findsOneWidget);
      expect(find.text('Operations'), findsOneWidget);
      expect(find.text('Choose a local key before connecting'), findsOneWidget);
      expect(find.text('Resolve the conflict on desktop'), findsOneWidget);
      expect(find.text(_proxyReason), findsOneWidget);

      // Select all / Deselect all toggle updates CTA count.
      await tester.tap(find.text('Select all'));
      await tester.pump();
      expect(find.text('Deselect all'), findsOneWidget);
      expect(find.text('Add 1 selected'), findsOneWidget);

      await tester.tap(find.text('Deselect all'));
      await tester.pump();
      expect(find.text('Select all'), findsOneWidget);
      expect(find.text('Add selected hosts'), findsOneWidget);

      await tester.tap(find.text('Select all'));
      await tester.pump();

      await tester.runAsync(() async {
        await tester.tap(find.text('Add 1 selected'));
        await tester.pump();
        for (var i = 0; i < 20; i++) {
          if (workspace.hosts.isNotEmpty) break;
          await Future<void>.delayed(const Duration(milliseconds: 25));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();

      expect(workspace.hosts.map((h) => h.id), ['ssh-test']);
      expect(find.text('Added 1 host to this device.'), findsOneWidget);
      expect(find.text('Already on this device'), findsOneWidget);
      expect(find.text('Open hosts'), findsOneWidget);

      await tester.ensureVisible(find.text('Open hosts'));
      await tester.tap(find.text('Open hosts'));
      await tester.pump();
      expect(openedHosts, 1);

      // Switching source returns to form with endpoint/namespace kept and secrets cleared.
      await tester.ensureVisible(find.text('Switch sync source'));
      await tester.tap(find.text('Switch sync source'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(urlField).controller?.text, endpoint);
      expect(
        tester.widget<TextField>(nsField).controller?.text,
        'preview space',
      );
      expect(tester.widget<TextField>(secretFields.at(0)).controller?.text, '');
      expect(tester.widget<TextField>(secretFields.at(1)).controller?.text, '');
      expect(tester.takeException(), isNull);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  testWidgets(
    'Empty hosts opens desktop sync and returns to hosts after import',
    (tester) async {
      tester.view.physicalSize = const Size(391, 623);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final (server, endpoint) = await tester
          .runAsync(_startFixtureServer)
          .then((v) => v!);
      addTearDown(() => server.close(force: true));

      final settings = (await tester.runAsync(AppSettings.load))!;
      final workspace = (await tester.runAsync(Workspace.load))!;
      addTearDown(settings.dispose);
      addTearDown(workspace.dispose);

      await settings.setLocale(const Locale('zh'));
      FlutterSecureStorage.setMockInitialValues({
        'key-index': jsonEncode([
          {
            'id': 'local-only-key',
            'name': 'Work',
            'algorithm': 'Ed25519',
            'fingerprint': 'SHA256:fixture',
            'encrypted': false,
            'passphraseSaved': false,
            'publicKey': '',
            'signatureType': 'ssh-ed25519',
          },
        ]),
      });
      final boundary = GlobalKey();
      final font = Platform.environment['UI_CJK_FONT'];
      if (font != null) {
        await tester.runAsync(() async {
          await (FontLoader('SyncCN')
                ..addFont(File(font).readAsBytes().then(ByteData.sublistView)))
              .load();
        });
      }
      Future<void> capture(String name) async {
        final output = Platform.environment['SYNC_PREVIEW_PNG'];
        if (output == null) return;
        await tester.runAsync(() async {
          final img =
              await (boundary.currentContext!.findRenderObject()
                      as RenderRepaintBoundary)
                  .toImage(pixelRatio: 2);
          final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
          await File('$output-$name.png')
              .writeAsBytes(bytes!.buffer.asUint8List());
          img.dispose();
        });
      }

      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: const Locale('zh'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            theme: settings.palette.theme.copyWith(
              textTheme: settings.palette.theme.textTheme.apply(
                fontFamily: font == null ? null : 'SyncCN',
                fontFamilyFallback: font == null ? null : ['SyncCN'],
              ),
            ),
            home: AppShell(settings: settings, workspace: workspace),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await capture('hosts');
      await tester.tap(find.text('从桌面同步'));
      await tester.pumpAndSettle();
      await capture('sync');
      await tester.tap(find.byType(CompactSwitch));
      await tester.pumpAndSettle();
      await capture('passwords');
      expect(find.text('同步源'), findsOneWidget);
      expect(find.text('服务器地址'), findsOneWidget);
      expect(find.text('命名空间'), findsOneWidget);
      expect(find.widgetWithText(FieldRow, '访问令牌'), findsOneWidget);
      expect(find.text('同步密码'), findsOneWidget);

      await tester.enterText(
        find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              w.decoration?.hintText == 'https://sync.example.com',
        ),
        endpoint,
      );
      await tester.enterText(
        find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.hintText == '如 default',
        ),
        'preview space',
      );
      final secrets = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.hintText == '必填',
      );
      await tester.enterText(secrets.at(0), 'fixture-token');
      await tester.enterText(secrets.at(1), 'synthetic sync fixture password');
      await tester.pump();

      await tester.ensureVisible(find.text('只读预览 SSH 主机'));
      await tester.runAsync(() async {
        await tester.tap(find.text('只读预览 SSH 主机'));
        await tester.pump();
        for (var i = 0; i < 60; i++) {
          if (find.text('Desktop host').evaluate().isNotEmpty) break;
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();

      expect(find.text('可添加 1 台 · 共 3 台'), findsOneWidget);
      expect(find.text('全选'), findsOneWidget);
      await capture('import');
      await tester.tap(find.text('全选'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('添加已选 (1)'));
      await tester.runAsync(() async {
        await tester.tap(find.text('添加已选 (1)'));
        for (var i = 0; i < 40 && workspace.hosts.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => workspace.saveMoshProfile(
          const MoshProfile(
            id: 'mosh',
            name: 'Lab',
            address: '192.0.2.33',
            username: 'admin',
            authentication: Authentication.key,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('绑定本机密钥'));
      await tester.tap(find.text('绑定本机密钥'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Work · Ed25519'));
      await tester.tap(find.text('jump2@192.0.2.11:2200'));
      await tester.tap(find.text('admin@192.0.2.33'));
      await tester.pumpAndSettle();
      await capture('bind');
      await tester.runAsync(() async {
        await tester.tap(find.text('绑定本机密钥 (2)'));
        for (
          var i = 0;
          i < 40 && workspace.moshProfiles.single.keyId == null;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();
      final restored = (await tester.runAsync(Workspace.load))!;
      addTearDown(restored.dispose);
      final host = restored.hosts.single;
      expect(host.keyId, isNull);
      expect(host.proxyChain.map((h) => h.keyId), [null, 'local-only-key']);
      expect(restored.moshProfiles.single.keyId, 'local-only-key');
      expect(
        jsonEncode([localSyncHosts(restored), localSyncMoshes(restored)]),
        isNot(contains('local-only-key')),
      );
      expect(find.text('绑定本机密钥'), findsNothing);
      await tester.ensureVisible(find.text('前往主机列表'));
      await tester.tap(find.text('前往主机列表'));
      await tester.pumpAndSettle();
      expect(find.text('Desktop host'), findsOneWidget);
      expect(find.text('从桌面同步'), findsNothing);
      expect(find.byType(CloudPullBody), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
