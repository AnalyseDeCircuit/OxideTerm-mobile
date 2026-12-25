import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxideterm_mobile/app.dart';
import 'package:oxideterm_mobile/design/navigation_dock.dart';
import 'package:oxideterm_mobile/design/page_parts.dart';
import 'package:oxideterm_mobile/l10n/generated/app_localizations.dart';
import 'package:oxideterm_mobile/screens/connection_sheets.dart';
import 'package:oxideterm_mobile/screens/files_page.dart';
import 'package:oxideterm_mobile/screens/terminal_page.dart';
import 'package:oxideterm_mobile/settings/app_settings.dart';
import 'package:oxideterm_mobile/workspace/host_profile.dart';
import 'package:oxideterm_mobile/workspace/session_info.dart';
import 'package:oxideterm_mobile/workspace/workspace.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  const hostA = HostProfile(
    id: 'h1',
    name: 'Prod API',
    address: '192.0.2.10',
    port: 22,
    username: 'ops',
    authentication: Authentication.key,
  );
  const hostB = HostProfile(
    id: 'h2',
    name: 'DB Primary',
    address: '192.0.2.11',
    port: 22,
    username: 'ops',
    authentication: Authentication.key,
  );

  testWidgets(
    'AppShell switches between bottom dock (<840) and left sidebar (>=840)',
    (tester) async {
      final settings = (await tester.runAsync(AppSettings.load))!;
      final workspace = (await tester.runAsync(Workspace.load))!;
      addTearDown(settings.dispose);
      addTearDown(workspace.dispose);

      // Phone width: bottom NavigationDock, no wide sidebar.
      tester.view.physicalSize = const Size(391, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        OxideTermApp(settings: settings, workspace: workspace),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NavigationDock), findsOneWidget);
      expect(
        find.byKey(const ValueKey('wide-navigation-sidebar')),
        findsNothing,
      );

      // Wide iPad landscape width: left sidebar replaces bottom NavigationDock.
      tester.view.physicalSize = const Size(1024, 768);
      await tester.pumpAndSettle();

      expect(find.byType(NavigationDock), findsNothing);
      expect(
        find.byKey(const ValueKey('wide-navigation-sidebar')),
        findsOneWidget,
      );
      // Tapping Settings in sidebar switches tab cleanly to Master-Detail split.
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('wide-settings-split')), findsOneWidget);
      expect(find.text('Appearance'), findsWidgets);
    },
  );

  testWidgets(
    'showDesignSheet renders centered <=500dp dialog on wide screens',
    (tester) async {
      final settings = (await tester.runAsync(AppSettings.load))!;
      addTearDown(settings.dispose);
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          theme: settings.palette.theme,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ActionButton(
                  label: 'Open Sheet',
                  palette: settings.palette,
                  onPressed: () => showDesignSheet<void>(
                    context,
                    palette: settings.palette,
                    builder: (_) => SheetFrame(
                      key: const ValueKey('wide-dialog-content'),
                      palette: settings.palette,
                      transparency: settings.transparency,
                      children: [sheetTitle('Dialog Title', settings.palette)],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();

      final rect = tester.getRect(
        find.byKey(const ValueKey('wide-dialog-content')),
      );
      expect(rect.width, lessThanOrEqualTo(500.1));
      expect(rect.center.dx, closeTo(512, 2));
    },
  );

  testWidgets(
    'TerminalPage and FilesPage render inline session tabs on wide screens and hide virtual keybar with hardware keyboard',
    (tester) async {
      final settings = (await tester.runAsync(AppSettings.load))!;
      addTearDown(settings.dispose);
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const s1 = TerminalSessionInfo(
        id: 't1',
        connectionId: 'c1',
        host: hostA,
        command: '',
        status: ConnectionStatus.connected,
      );
      const s2 = TerminalSessionInfo(
        id: 't2',
        connectionId: 'c2',
        host: hostB,
        command: '',
        status: ConnectionStatus.connected,
      );
      TerminalSessionInfo? switched;

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          theme: settings.palette.theme,
          home: TerminalPage(
            session: s1,
            sessions: const [s1, s2],
            palette: settings.palette,
            transparency: settings.transparency,
            hardwareKeyboard: true,
            onBack: () {},
            onSwitch: (info) => switched = info,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('terminal-wide-tabs')), findsOneWidget);
      expect(find.text('Esc'), findsNothing);
      await tester.tap(find.text('DB Primary'));
      await tester.pump();
      expect(switched?.id, 't2');

      const f1 = SftpSessionInfo(
        id: 'f1',
        connectionId: 'c1',
        host: hostA,
        path: '/var/log',
        status: ConnectionStatus.connected,
      );
      const f2 = SftpSessionInfo(
        id: 'f2',
        connectionId: 'c2',
        host: hostB,
        path: '/etc',
        status: ConnectionStatus.connected,
      );
      SftpSessionInfo? switchedFiles;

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
            session: f1,
            sessions: const [f1, f2],
            palette: settings.palette,
            transparency: settings.transparency,
            onBack: () {},
            onSwitch: (info) => switchedFiles = info,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('files-wide-tabs')), findsOneWidget);
      await tester.tap(find.text('DB Primary'));
      await tester.pump();
      expect(switchedFiles?.id, 'f2');
    },
  );
}
