import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxideterm_mobile/design/components.dart';
import 'package:oxideterm_mobile/l10n/generated/app_localizations.dart';
import 'package:oxideterm_mobile/screens/files_page.dart';
import 'package:oxideterm_mobile/screens/session_popover.dart';
import 'package:oxideterm_mobile/screens/terminal_page.dart';
import 'package:oxideterm_mobile/settings/app_settings.dart';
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
}
