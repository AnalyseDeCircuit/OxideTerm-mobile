import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxideterm_mobile/app.dart';
import 'package:oxideterm_mobile/files/remote_file_ops.dart';
import 'package:oxideterm_mobile/l10n/generated/app_localizations.dart';
import 'package:oxideterm_mobile/screens/terminal_page.dart';
import 'package:oxideterm_mobile/settings/app_settings.dart';
import 'package:oxideterm_mobile/ssh/android_keep_alive.dart';
import 'package:oxideterm_mobile/ssh/connections.dart' show FileFailure;
import 'package:oxideterm_mobile/workspace/host_profile.dart';
import 'package:oxideterm_mobile/workspace/session_info.dart';
import 'package:oxideterm_mobile/workspace/workspace.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _FakeRemoteFileOpsBackend implements RemoteFileOpsBackend {
  final List<String> ops = [];
  final Map<String, List<RemoteDirItem>> tree = {};
  final Map<String, Uint8List> files = {};

  @override
  Future<void> mkdir(String path) async => ops.add('mkdir:$path');

  @override
  Future<void> createEmptyFile(String path) async => ops.add('create:$path');

  @override
  Future<void> rename(String oldPath, String newPath) async =>
      ops.add('rename:$oldPath->$newPath');

  @override
  Future<void> removeFile(String path) async => ops.add('rm:$path');

  @override
  Future<void> removeDir(String path) async => ops.add('rmdir:$path');

  @override
  Future<List<RemoteDirItem>> listDir(String path) async => tree[path] ?? [];

  @override
  Future<void> chmod(String path, int mode) async =>
      ops.add('chmod:$path:${mode.toRadixString(8)}');

  @override
  Future<Uint8List> readBytes(String path, int maxBytes) async {
    final data = files[path] ?? Uint8List(0);
    if (data.length > maxBytes) throw FileFailure.unsupported;
    return data;
  }
}

class _FakeKeepAliveBridge implements KeepAliveBridge {
  final List<String> calls = [];

  @override
  Future<void> update({required String title, required String body}) async =>
      calls.add('update:$title|$body');

  @override
  Future<void> stop() async => calls.add('stop');

  @override
  Future<void> requestNotificationPermission() async =>
      calls.add('requestPermission');
}

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  group('RemoteFileOpsService', () {
    test('validates names, creates dirs/files, renames, and chmods', () async {
      final backend = _FakeRemoteFileOpsBackend();
      final service = RemoteFileOpsService(backend);

      expect(RemoteFileOpsService.isValidEntryName('config.yaml'), isTrue);
      expect(RemoteFileOpsService.isValidEntryName(''), isFalse);
      expect(RemoteFileOpsService.isValidEntryName('.'), isFalse);
      expect(RemoteFileOpsService.isValidEntryName('..'), isFalse);
      expect(RemoteFileOpsService.isValidEntryName('a/b'), isFalse);

      expect(RemoteFileOpsService.parseOctalMode('644'), 0x1A4);
      expect(RemoteFileOpsService.parseOctalMode('0755'), 0x1ED);
      expect(RemoteFileOpsService.parseOctalMode('1777'), 0x3FF);
      expect(RemoteFileOpsService.parseOctalMode('888'), isNull);
      expect(RemoteFileOpsService.parseOctalMode('75'), isNull);
      expect(RemoteFileOpsService.formatOctalMode(0x1ED), '0755');

      await service.createDirectory('/srv', 'logs');
      await service.createEmptyFile('/srv', 'app.conf');
      await service.renameEntry('/srv', 'app.conf', 'app.toml');
      await service.chmod('/srv/app.toml', 0x1A4);

      expect(backend.ops, [
        'mkdir:/srv/logs',
        'create:/srv/app.conf',
        'rename:/srv/app.conf->/srv/app.toml',
        'chmod:/srv/app.toml:644',
      ]);

      await expectLater(
        service.createDirectory('/srv', '../escape'),
        throwsA(FileFailure.unsupported),
      );
    });

    test(
      'deletes directories recursively without following symlinks',
      () async {
        final backend = _FakeRemoteFileOpsBackend()
          ..tree['/srv/old'] = const [
            RemoteDirItem(
              name: 'sub',
              isDirectory: true,
              isSymbolicLink: false,
            ),
            RemoteDirItem(
              name: 'link-dir',
              isDirectory: true,
              isSymbolicLink: true,
            ),
          ]
          ..tree['/srv/old/sub'] = const [
            RemoteDirItem(
              name: 'data.txt',
              isDirectory: false,
              isSymbolicLink: false,
            ),
          ]
          ..tree['/srv/old/link-dir'] = const [
            RemoteDirItem(
              name: 'must-not-delete',
              isDirectory: false,
              isSymbolicLink: false,
            ),
          ];
        final service = RemoteFileOpsService(backend);

        await service.deleteEntry('/srv/old', isDirectory: true);

        expect(backend.ops, [
          'rm:/srv/old/sub/data.txt',
          'rmdir:/srv/old/sub',
          'rm:/srv/old/link-dir',
          'rmdir:/srv/old',
        ]);
      },
    );

    test('detects previewable images and enforces max byte limit', () async {
      expect(isPreviewableImageName('diagram.PNG'), isTrue);
      expect(isPreviewableImageName('photo.webp'), isTrue);
      expect(isPreviewableImageName('notes.txt'), isFalse);

      final backend = _FakeRemoteFileOpsBackend()
        ..files['/img/ok.png'] = Uint8List.fromList([1, 2, 3, 4])
        ..files['/img/huge.png'] = Uint8List(32);
      final service = RemoteFileOpsService(backend);

      expect(
        await service.readImageBytes('/img/ok.png', maxBytes: 16),
        Uint8List.fromList([1, 2, 3, 4]),
      );
      await expectLater(
        service.readImageBytes('/img/huge.png', maxBytes: 16),
        throwsA(FileFailure.unsupported),
      );
    });
  });

  group('AndroidKeepAlive', () {
    test(
      'starts on active count, deduplicates, and stops when idle or disabled',
      () {
        final bridge = _FakeKeepAliveBridge();
        final keepAlive = AndroidKeepAlive(bridge: bridge);

        keepAlive.sync(
          enabled: true,
          activeCount: 0,
          title: 'OxideTerm',
          body: '',
        );
        expect(bridge.calls, isEmpty);

        keepAlive.sync(
          enabled: true,
          activeCount: 1,
          title: 'OxideTerm',
          body: '1 active session',
        );
        keepAlive.sync(
          enabled: true,
          activeCount: 1,
          title: 'OxideTerm',
          body: '1 active session',
        );
        keepAlive.sync(
          enabled: true,
          activeCount: 2,
          title: 'OxideTerm',
          body: '2 active sessions',
        );
        keepAlive.sync(
          enabled: false,
          activeCount: 2,
          title: 'OxideTerm',
          body: '2 active sessions',
        );
        keepAlive.dispose();

        expect(bridge.calls, [
          'update:OxideTerm|1 active session',
          'update:OxideTerm|2 active sessions',
          'stop',
        ]);
      },
    );
  });

  group('iPad wide-screen settings and terminal shortcuts', () {
    testWidgets(
      'Settings uses Master-Detail split on wide screens and switches in-place',
      (tester) async {
        final settings = (await tester.runAsync(AppSettings.load))!;
        final workspace = (await tester.runAsync(Workspace.load))!;
        addTearDown(settings.dispose);
        addTearDown(workspace.dispose);

        tester.view.physicalSize = const Size(1100, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          OxideTermApp(settings: settings, workspace: workspace),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Settings'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('wide-settings-split')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('wide-settings-detail')),
          findsOneWidget,
        );

        await tester.scrollUntilVisible(
          find.text('Language'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Language'));
        await tester.pumpAndSettle();
        // Still inside the split detail pane rather than pushing a new full route.
        expect(
          find.byKey(const ValueKey('wide-settings-split')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('wide-settings-detail')),
            matching: find.text('English'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'TerminalPage supports wide side panel toggle and Cmd keyboard shortcuts',
      (tester) async {
        final settings = (await tester.runAsync(AppSettings.load))!;
        addTearDown(settings.dispose);

        tester.view.physicalSize = const Size(1100, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const hostA = HostProfile(
          id: 'h1',
          name: 'Prod API',
          address: '198.51.100.10',
          port: 22,
          username: 'ops',
          authentication: Authentication.key,
        );
        const hostB = HostProfile(
          id: 'h2',
          name: 'DB Primary',
          address: '198.51.100.14',
          port: 22,
          username: 'ops',
          authentication: Authentication.key,
        );
        const sessions = [
          TerminalSessionInfo(
            id: 't1',
            connectionId: 'c1',
            host: hostA,
            command: 'zsh',
            status: ConnectionStatus.connected,
          ),
          TerminalSessionInfo(
            id: 't2',
            connectionId: 'c2',
            host: hostB,
            command: 'psql',
            status: ConnectionStatus.connected,
          ),
        ];

        var panelOpen = false;
        var newTerminalCalls = 0;
        var fontDeltas = <double>[];
        TerminalSessionInfo? switched;
        TerminalSessionInfo? closed;

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) => MaterialApp(
              locale: const Locale('en'),
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              theme: settings.palette.theme,
              home: TerminalPage(
                session: sessions.first,
                sessions: sessions,
                palette: settings.palette,
                transparency: settings.transparency,
                sidePanelOpen: panelOpen,
                onToggleSidePanel: () => setState(() => panelOpen = !panelOpen),
                sidePanel: const Center(child: Text('Side Panel Content')),
                onBack: () {},
                onSwitch: (s) => switched = s,
                onCloseSession: (s) => closed = s,
                onNewTerminal: () => newTerminalCalls++,
                onFontSizeStep: fontDeltas.add,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('terminal-side-panel-toggle')),
          findsOneWidget,
        );
        expect(find.text('Side Panel Content'), findsNothing);

        await tester.tap(
          find.byKey(const ValueKey('terminal-side-panel-toggle')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Side Panel Content'), findsOneWidget);

        // Cmd+T -> new terminal
        await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.keyT);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyT);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.digit2);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.digit2);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.equal);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.equal);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.minus);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.minus);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.keyW);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyW);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
        await tester.pumpAndSettle();

        expect(newTerminalCalls, 1);
        expect(switched?.id, 't2');
        expect(fontDeltas, [1, -1]);
        expect(closed?.id, 't1');
      },
    );
  });
}
