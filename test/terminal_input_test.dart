import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xterm/src/ui/custom_text_edit.dart';
import 'package:oxideterm_mobile/terminal/mobile_terminal.dart';
import 'package:xterm/xterm.dart';
import 'package:oxideterm_mobile/l10n/generated/app_localizations.dart';
import 'package:oxideterm_mobile/screens/terminal_page.dart';
import 'package:oxideterm_mobile/settings/app_settings.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'page_render_test.dart' show terminal;

void main() {
  testWidgets(
    'expanded keyboard replaces dollar and tilde with four cursor keys',
    (tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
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
          home: TerminalPage(
            session: terminal,
            sessions: const [terminal],
            liveTerminal: live,
            expandedKeys: true,
            palette: settings.palette,
            transparency: .36,
            onBack: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('~'), findsNothing);
      expect(find.text(r'$'), findsNothing);
      for (final mode in [false, true]) {
        if (mode) live.write('\x1b[?1h');
        for (final key in ['↑', '↓', '←', '→']) {
          await tester.tap(find.text(key));
        }
        final prefix = mode ? '\x1bO' : '\x1b[';
        expect(sent, ['${prefix}A', '${prefix}B', '${prefix}D', '${prefix}C']);
        sent.clear();
      }
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('chosen cursor shape and no-blink override remote requests', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final settings = (await tester.runAsync(AppSettings.load))!;
    addTearDown(settings.dispose);
    addTearDown(
      tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    final live = MobileTerminal()..inputEnabled = true;
    addTearDown(live.dispose);
    live.write('\x1b[5 q');
    Widget page(TerminalCursorType type, bool blink) => MaterialApp(
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: TerminalPage(
        session: terminal,
        sessions: const [terminal],
        liveTerminal: live,
        cursorType: type,
        cursorBlink: blink,
        palette: settings.palette,
        transparency: .36,
        onBack: () {},
      ),
    );
    for (final type in TerminalCursorType.values) {
      await tester.pumpWidget(page(type, false));
      await tester.tap(find.byType(TerminalView));
      await tester.pump();
      final render = tester
          .state<TerminalViewState>(find.byType(TerminalView))
          .renderTerminal;
      expect(live.cursorTypeOverride, TerminalCursorType.verticalBar);
      expect(live.cursorBlinkMode, isTrue);
      expect(render.cursorBlinkEnabled, isFalse);
      final origin = render.cursorOffset;
      final size = render.cellSize;
      switch (type) {
        case TerminalCursorType.block:
          expect(
            render,
            paints..rect(
              rect: origin & size,
              color: settings.palette.colors['term-fg'],
            ),
          );
        case TerminalCursorType.underline:
          expect(
            render,
            paints..line(
              p1: origin.translate(0, size.height - 1),
              p2: origin.translate(size.width, size.height - 1),
            ),
          );
        case TerminalCursorType.verticalBar:
          expect(
            render,
            paints..line(p1: origin, p2: origin.translate(0, size.height)),
          );
      }
    }
    await tester.pumpWidget(page(TerminalCursorType.verticalBar, true));
    await tester.pump();
    final render = tester
        .state<TerminalViewState>(find.byType(TerminalView))
        .renderTerminal;
    expect(render.cursorBlinkEnabled, isTrue);
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    await tester.pump();
    expect(render.cursorBlinkEnabled, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('keyboard button closes and reopens the live terminal keyboard', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    tester.view.physicalSize = const Size(391, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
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
        home: TerminalPage(
          session: terminal,
          sessions: const [terminal],
          liveTerminal: live,
          palette: settings.palette,
          transparency: .36,
          onBack: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TerminalView));
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    final hide = find.bySemanticsLabel('Hide keyboard');
    expect(hide, findsOneWidget);
    await tester.ensureVisible(hide);
    await tester.tap(hide);
    await tester.pump();
    expect(tester.testTextInput.isVisible, isFalse);
    tester.view.viewInsets = const FakeViewPadding();
    await tester.pumpAndSettle();
    final show = find.bySemanticsLabel('Show keyboard');
    await tester.ensureVisible(show);
    await tester.tap(show);
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets(
    'IME commits once and Enter dual events produce one carriage return',
    (tester) async {
      final terminal = MobileTerminal()..inputEnabled = true;
      addTearDown(terminal.dispose);
      final sent = <String>[];
      terminal.onOutput = sent.add;
      await tester.pumpWidget(
        MaterialApp(
          home: TerminalView(terminal, autofocus: true, deleteDetection: true),
        ),
      );
      await tester.pump();
      final input = tester.state<CustomTextEditState>(
        find.byType(CustomTextEdit),
      );
      input.updateEditingValue(
        const TextEditingValue(
          text: '  ni',
          selection: TextSelection.collapsed(offset: 4),
          composing: TextRange(start: 2, end: 4),
        ),
      );
      expect(sent, isEmpty);
      input.updateEditingValue(
        const TextEditingValue(
          text: '  你',
          selection: TextSelection.collapsed(offset: 3),
        ),
      );
      expect(sent.join(), '你');
      sent.clear();
      input.updateEditingValue(
        const TextEditingValue(
          text: '  \n',
          selection: TextSelection.collapsed(offset: 3),
        ),
      );
      input.performAction(TextInputAction.done);
      expect(sent, ['\r']);
      await tester.pump(const Duration(milliseconds: 101));
      sent.clear();
      input.performAction(TextInputAction.done);
      input.updateEditingValue(
        const TextEditingValue(
          text: '  \n',
          selection: TextSelection.collapsed(offset: 3),
        ),
      );
      expect(sent, ['\r']);
      await tester.pump(const Duration(milliseconds: 101));
      terminal.setCtrl(1);
      input.updateEditingValue(
        const TextEditingValue(
          text: '  c',
          selection: TextSelection.collapsed(offset: 3),
        ),
      );
      expect(sent.last, '\x03');
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  test(
    'real terminal encodes cursor modes, soft modifiers, paste and disconnect',
    () {
      final terminal = MobileTerminal()..inputEnabled = true;
      addTearDown(terminal.dispose);
      final sent = <String>[];
      terminal.onOutput = sent.add;
      terminal.press('↑');
      terminal.write('\x1b[?1h');
      terminal.press('↑');
      expect(sent, ['\x1b[A', '\x1bOA']);
      sent.clear();
      terminal.setCtrl(1);
      terminal.textInput('c');
      terminal.textInput('中');
      terminal.setAlt(2);
      terminal.textInput('x');
      terminal.textInput('y');
      expect(sent, ['\x03', '中', '\x1bx', '\x1by']);
      terminal.write('\x1b[?2004h');
      terminal.paste('one\ntwo');
      expect(sent.last, '\x1b[200~one\ntwo\x1b[201~');
      terminal.paste('a\x1b[201~b\x9b201~c');
      expect(sent.last, '\x1b[200~a[201~b201~c\x1b[201~');
      expect(terminal.modifiers.value, (0, 0));
      sent.clear();
      terminal.inputEnabled = false;
      terminal.press('Esc');
      terminal.textInput('x');
      terminal.paste('x');
      terminal.moveCursor(1, 1);
      terminal.keyInput(TerminalKey.enter);
      expect(sent, isEmpty);
    },
  );

  test(
    'emoji presentation and flags stay on the two-column grid at a wrap',
    () {
      final terminal = MobileTerminal();
      addTearDown(terminal.dispose);
      terminal.resize(4, 3);
      terminal.write('abc❤');
      terminal.write('\uFE0Fx');
      expect(terminal.buffer.lines[1].getCluster(0), '❤\uFE0F');
      expect(terminal.buffer.lines[1].getWidth(0), 2);
      expect(terminal.buffer.lines[1].getCodePoint(2), 'x'.codeUnitAt(0));
      terminal.resetTerminal();
      terminal.write('🇨');
      terminal.write('🇳!');
      expect(terminal.buffer.lines[0].getCluster(0), '🇨🇳');
      expect(terminal.buffer.lines[0].getCodePoint(2), '!'.codeUnitAt(0));
    },
  );

  testWidgets('synchronized output holds repaint until end or timeout', (
    tester,
  ) async {
    final terminal = MobileTerminal();
    addTearDown(terminal.dispose);
    var frames = 0;
    terminal.addListener(() => frames++);
    terminal.write('\x1b[?2026hfirst');
    terminal.write('second');
    expect(frames, 0);
    terminal.write('\x1b[?2026l');
    expect(frames, greaterThan(0));
    frames = 0;
    terminal.write('\x1b[?2026hthird');
    await tester.pump(const Duration(seconds: 1));
    expect(frames, 1);
  });
}
