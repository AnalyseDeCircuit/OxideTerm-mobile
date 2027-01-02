import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxideterm_mobile/design/components.dart';
import 'package:oxideterm_mobile/design/page_parts.dart';
import 'package:oxideterm_mobile/l10n/generated/app_localizations.dart';
import 'package:oxideterm_mobile/screens/files_page.dart';
import 'package:oxideterm_mobile/screens/session_popover.dart';
import 'package:oxideterm_mobile/screens/terminal_page.dart';
import 'package:oxideterm_mobile/settings/app_settings.dart';
import 'package:oxideterm_mobile/terminal/mobile_terminal.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'page_render_test.dart' show host, terminal, sftp;

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );
  for (final files in [false, true]) {
    for (final sessions in [false, true]) {
      testWidgets(
        '${files ? 'SFTP' : 'terminal'} ${sessions ? 'connections' : 'actions'} reverses its popover without changing the closing content',
        (tester) async {
          tester.view.physicalSize = const Size(391, 800);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(
            tester
                .binding
                .platformDispatcher
                .clearAccessibilityFeaturesTestValue,
          );
          final settings = (await tester.runAsync(AppSettings.load))!;
          addTearDown(settings.dispose);
          var actions = 0;
          await tester.pumpWidget(
            MaterialApp(
              locale: const Locale('en'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              theme: settings.palette.theme,
              home: files
                  ? FilesPage(
                      session: sftp,
                      sessions: const [sftp],
                      palette: settings.palette,
                      transparency: .36,
                      onBack: () {},
                      onNewConnection: () => actions++,
                      onDisconnect: () => actions++,
                    )
                  : TerminalPage(
                      session: terminal,
                      sessions: const [terminal],
                      terminal: const SizedBox.expand(),
                      palette: settings.palette,
                      transparency: .36,
                      onBack: () {},
                      onNewTerminal: () => actions++,
                      onDisconnect: () => actions++,
                    ),
            ),
          );
          await tester.pumpAndSettle();
          final launcher = sessions
              ? find.text(host.name).first
              : find.byTooltip(
                  files ? 'Connection actions' : 'Terminal actions',
                );
          await tester.tap(launcher);
          await tester.pumpAndSettle();
          final panel = find.descendant(
            of: find.byType(SessionPopover),
            matching: find.byType(GlassSurface),
          );
          final openRect = tester.getRect(panel);
          final action = find.text(
            sessions
                ? files
                      ? 'New independent connection'
                      : 'New terminal on this connection'
                : 'Disconnect entire connection',
          );
          final actionPoint = tester.getCenter(action);
          await tester.tapAt(const Offset(4, 600));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 40));
          expect(
            action,
            findsOneWidget,
            reason: 'Keep the same content until exit finishes',
          );
          final closingRect = tester.getRect(panel);
          expect(closingRect.top, lessThan(openRect.top));
          expect(closingRect.width, lessThan(openRect.width));
          final fade = find
              .descendant(
                of: find.byType(SessionPopover),
                matching: find.byType(Opacity),
              )
              .first;
          final opacity = tester.widget<Opacity>(fade).opacity;
          expect(opacity, greaterThan(0));
          expect(opacity, lessThan(1));
          await tester.tapAt(actionPoint);
          expect(actions, 0, reason: 'Closing controls must not respond');
          await tester.tap(launcher);
          await tester.pump();
          expect(
            tester.getRect(panel).top,
            closeTo(closingRect.top, .01),
            reason: 'Reopening reverses from the current position',
          );
          await tester.pumpAndSettle();
          expect(tester.getRect(panel).width, closeTo(openRect.width, .01));
          tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
              const FakeAccessibilityFeatures(disableAnimations: true);
          await tester.pumpAndSettle();
          await tester.tapAt(const Offset(4, 600));
          await tester.pumpAndSettle();
          expect(panel, findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'terminal actions menu opens as a compact trailing list in three groups',
    (tester) async {
      tester.view.physicalSize = const Size(391, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final settings = (await tester.runAsync(AppSettings.load))!;
      addTearDown(settings.dispose);
      final live = MobileTerminal()..inputEnabled = true;
      addTearDown(live.dispose);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          theme: settings.palette.theme,
          home: TerminalPage(
            session: terminal,
            sessions: const [terminal],
            liveTerminal: live,
            palette: settings.palette,
            transparency: .36,
            onBack: () {},
            onQuickCommand: () async => null,
            onTunnels: () {},
            tunnelCount: 2,
            onHighlights: () {},
            onCloseSession: (_) {},
            onDisconnect: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Terminal actions'));
      await tester.pumpAndSettle();

      final popover = find.byType(SessionPopover);
      final panel = find.descendant(
        of: popover,
        matching: find.byType(GlassSurface),
      );
      final rect = tester.getRect(panel);
      expect(rect.right, closeTo(379, .5));
      expect(rect.width, inInclusiveRange(220, 240));
      expect(rect.left, greaterThan(140));
      expect(rect.top, closeTo(44, .5));

      expect(
        find.descendant(of: popover, matching: find.byType(ActionButton)),
        findsNothing,
      );
      expect(
        find.descendant(of: popover, matching: find.byType(Hairline)),
        findsNWidgets(2),
      );

      final icons = tester
          .widgetList<DesignIcon>(
            find.descendant(of: popover, matching: find.byType(DesignIcon)),
          )
          .toList();
      expect(icons.map((i) => i.name).toList(), [
        'search',
        'bolt',
        'select',
        'code',
        'share',
        'paste',
        'tunnel',
        'highlight',
        'close',
        'power',
      ]);
      expect(icons.every((i) => i.size == 16), isTrue);

      final tunnelsRect = tester.getRect(find.text('Port tunnels'));
      final countRect = tester.getRect(find.text('2'));
      expect(countRect.left, greaterThan(tunnelsRect.right));
      expect(countRect.right, lessThan(rect.right));

      final disconnectStyle = tester
          .widget<Text>(find.text('Disconnect entire connection'))
          .style!;
      expect(disconnectStyle.color, settings.palette.colors['danger']);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'terminal actions toggle Microcon Helper and show its green or gray status dot',
    (tester) async {
      tester.view.physicalSize = const Size(391, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final settings = (await tester.runAsync(AppSettings.load))!;
      addTearDown(settings.dispose);
      final live = MobileTerminal()..inputEnabled = true;
      addTearDown(live.dispose);
      var toggles = 0;

      Widget page({required bool enabled}) => MaterialApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        theme: settings.palette.theme,
        home: TerminalPage(
          session: terminal,
          sessions: const [terminal],
          liveTerminal: live,
          palette: settings.palette,
          transparency: .36,
          onBack: () {},
          microconEnabled: enabled,
          onToggleMicrocon: () => toggles++,
        ),
      );

      await tester.pumpWidget(page(enabled: false));
      await tester.pumpAndSettle();
      final strings = AppLocalizations.of(
        tester.element(find.byType(TerminalPage)),
      );
      await tester.tap(find.byTooltip('Terminal actions'));
      await tester.pumpAndSettle();

      final label = find.text(strings.microconHelper);
      expect(label, findsOneWidget);
      final dotFinder = find.byKey(
        const ValueKey('microcon-helper-status-dot'),
      );
      final offDot = tester.widget<Container>(dotFinder);
      expect(
        (offDot.decoration! as BoxDecoration).color,
        settings.palette.colors['term-muted'],
      );
      final popoverRect = tester.getRect(find.byType(SessionPopover));
      final dotRect = tester.getRect(dotFinder);
      expect(dotRect.width, 8);
      expect(dotRect.right, greaterThan(tester.getRect(label).right));
      expect(dotRect.right, lessThan(popoverRect.right));

      await tester.tap(label);
      await tester.pumpAndSettle();
      expect(toggles, 1);
      expect(
        tester.widget<SessionPopover>(find.byType(SessionPopover)).visible,
        isFalse,
      );
      expect(
        find.descendant(
          of: find.byType(SessionPopover),
          matching: find.byType(GlassSurface),
        ),
        findsNothing,
      );

      await tester.pumpWidget(page(enabled: true));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Terminal actions'));
      await tester.pumpAndSettle();
      final onDot = tester.widget<Container>(
        find.byKey(const ValueKey('microcon-helper-status-dot')),
      );
      expect(
        (onDot.decoration! as BoxDecoration).color,
        settings.palette.colors['ok'],
      );
      expect(tester.takeException(), isNull);
    },
  );
}
