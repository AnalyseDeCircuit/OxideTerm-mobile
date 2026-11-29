import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxideterm_mobile/l10n/generated/app_localizations.dart';
import 'package:oxideterm_mobile/screens/terminal_page.dart';
import 'package:oxideterm_mobile/settings/app_settings.dart';
import 'package:oxideterm_mobile/terminal/mobile_terminal.dart';
import 'package:oxideterm_mobile/terminal/terminal_find.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'page_render_test.dart' show terminal;

void main() {
  test(
    'find crosses soft wraps and wide cells, but never a real newline',
    () async {
      final live = MobileTerminal()..resize(6, 5);
      addTearDown(live.dispose);
      live.write('abcde中[Z]\r\ne\r\n中[Z]\r\n[Z] [z]');
      final revealed = <int>[];
      final search = TerminalFind(
        live,
        reveal: (row) => revealed.add(row.index),
      );
      addTearDown(search.dispose);
      final buffer = live.buffer;

      Future<void> query(
        String pattern, {
        bool caseSensitive = true,
        bool regex = false,
      }) async {
        final result = Completer<void>();
        void complete() {
          if (!search.waiting && !result.isCompleted) result.complete();
        }

        search.addListener(complete);
        try {
          search.setQuery(pattern, caseSensitive: caseSensitive, regex: regex);
          await result.future.timeout(
            const Duration(seconds: 3),
            onTimeout: () => fail('No result for the fixture query $pattern'),
          );
        } finally {
          search.removeListener(complete);
        }
      }

      await query(r'e\p{Han}\[', regex: true);
      expect(search.count, 1);
      expect(search.visibleMarks(buffer, 0, buffer.lines.length - 1), [
        (row: 0, start: 4, end: 5, active: true),
        (row: 1, start: 0, end: 3, active: true),
      ]);
      expect(revealed.last, 0);

      await query('[z]');
      expect(search.count, 1);
      await query('[z]', caseSensitive: false);
      expect((search.current, search.count, revealed.last), (4, 4, 4));
      search.move(-1);
      expect((search.current, revealed.last), (3, 4));
      search.move(1);
      search.move(1);
      expect((search.current, revealed.last), (1, 1));

      await query(r'(?<=e)中', regex: true);
      expect(search.problem, FindProblem.invalid);
      expect(search.visibleMarks(buffer, 0, buffer.lines.length - 1), isEmpty);

      live.write('\r\n${'u' * 150}');
      await query('u');
      expect((search.current, search.count, search.partial), (150, 150, false));
    },
  );

  testWidgets(
    'terminal menu opens local find and Escape returns to the terminal',
    (tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final settings = (await tester.runAsync(AppSettings.load))!;
      addTearDown(settings.dispose);
      final sent = <String>[];
      final live = MobileTerminal()
        ..inputEnabled = true
        ..onOutput = sent.add;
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
            sessions: [terminal],
            liveTerminal: live,
            palette: settings.palette,
            transparency: .36,
            onBack: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Terminal actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Find in terminal'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Esc'), findsOneWidget);
      await tester.enterText(
        find.byType(TextField),
        'query that must stay local',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      expect(sent, isEmpty);
      await tester.tap(find.text('Esc'));
      expect(sent, ['\x1b']);
      expect(tester.takeException(), isNull);
    },
  );
}
