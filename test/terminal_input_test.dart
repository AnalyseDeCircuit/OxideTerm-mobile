import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xterm/src/ui/custom_text_edit.dart';
import 'package:oxideterm_mobile/terminal/mobile_terminal.dart';
import 'package:xterm/xterm.dart';
import 'package:oxideterm_mobile/l10n/generated/app_localizations.dart';
import 'package:oxideterm_mobile/screens/terminal_page.dart';
import 'package:oxideterm_mobile/settings/app_settings.dart';
import 'package:oxideterm_mobile/workspace/session_info.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'page_render_test.dart' show terminal;

void main() {
  testWidgets(
    'dial switches from SSH movement to local output selection and copies across lines',
    (tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      tester.view.physicalSize = const Size(393, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final settings = (await tester.runAsync(AppSettings.load))!;
      addTearDown(settings.dispose);
      final sent = <String>[];
      final live = MobileTerminal()
        ..inputEnabled = true
        ..onOutput = sent.add;
      final clipboard = <String>[];
      var failCopy = true;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.hasStrings') return {'value': false};
        if (call.method == 'Clipboard.setData') {
          if (failCopy) {
            throw PlatformException(code: 'test-clipboard-unavailable');
          }
          clipboard.add((call.arguments as Map)['text'] as String);
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final other = MobileTerminal();
      addTearDown(other.dispose);
      addTearDown(live.dispose);
      final disconnected = TerminalSessionInfo(
        id: 'other',
        connectionId: 'other',
        host: terminal.host,
        command: '',
        status: ConnectionStatus.disconnected,
      );
      Widget page(TerminalSessionInfo info, MobileTerminal live) => MaterialApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        theme: settings.palette.theme,
        home: TerminalPage(
          session: info,
          sessions: [terminal, disconnected],
          liveTerminal: live,
          palette: settings.palette,
          transparency: .36,
          onBack: () {},
        ),
      );
      await tester.pumpWidget(page(terminal, live));
      await tester.pumpAndSettle();
      live.write('A中👩‍💻Z\r\nsecond');
      await tester.pumpAndSettle();
      final originalDial = find.bySemanticsLabel(
        'Drag horizontally or vertically to move the cursor',
      );
      final dial = tester.getCenter(originalDial);
      Future<void> doubleTapDial() async {
        await tester.tapAt(dial);
        await tester.pump(const Duration(milliseconds: 60));
        await tester.tapAt(dial);
        await tester.pumpAndSettle();
      }

      // A direct drag stays on the SSH path even with the double-tap shortcut.
      Future<void> moveDial(Offset start, Offset step, int count) async {
        final gesture = await tester.startGesture(start);
        for (var i = 0; i < count; i++) {
          await gesture.moveBy(step);
        }
        await gesture.up();
        await tester.pumpAndSettle();
      }

      await moveDial(dial, const Offset(-8, 0), 8);
      await tester.pumpAndSettle();
      expect(sent, isNotEmpty);
      expect(sent.every((key) => key == '\x1b[D'), isTrue);
      sent.clear();

      await doubleTapDial();
      final selectionMode = find.bySemanticsLabel('Select terminal text');
      expect(selectionMode, findsOneWidget);
      final view = tester.state<TerminalViewState>(find.byType(TerminalView));
      expect(view.renderTerminal.selectedText, '');
      final render = view.renderTerminal;
      Offset cell(int x, int y) => render.localToGlobal(
        render.getOffset(CellOffset(x, y)) +
            Offset(render.cellSize.width / 2, render.cellSize.height / 2),
      );
      await tester.tapAt(cell(2, 0));
      await tester.pumpAndSettle();
      final selectDial = tester.getCenter(
        find.bySemanticsLabel('Extend selection right'),
      );
      await tester.tapAt(selectDial);
      await tester.pumpAndSettle();
      expect(render.selectedText, '中');
      await tester.tapAt(selectDial);
      await tester.pumpAndSettle();
      expect(render.selectedText, '中👩‍💻');
      final selectingDial = tester.getCenter(
        find
            .ancestor(
              of: find.bySemanticsLabel('Extend selection left'),
              matching: find.byType(Row),
            )
            .first,
      );
      await moveDial(selectingDial, const Offset(0, 8), 5);
      expect(render.selectedText, '中👩‍💻Z\nsecon');
      expect(sent, isEmpty);

      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(find.text('Couldn’t copy to the clipboard.'), findsOneWidget);
      expect(render.selectedText, '中👩‍💻Z\nsecon');
      failCopy = false;
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(clipboard, ['中👩‍💻Z\nsecon']);
      expect(render.selectedText, isNull);
      expect(selectionMode, findsNothing);
      expect(sent, isEmpty);
      await doubleTapDial();
      expect(selectionMode, findsOneWidget);
      await moveDial(selectingDial, const Offset(-8, 0), 7);
      expect(render.selectedText, 'cond');
      expect(sent, isEmpty);
      await doubleTapDial();
      expect(render.selectedText, isNull);
      expect(selectionMode, findsNothing);
      await doubleTapDial();
      expect(selectionMode, findsOneWidget);
      await tester.pumpWidget(page(disconnected, other));
      await tester.pumpAndSettle();
      expect(selectionMode, findsNothing);

      // A disconnected view still selects retained output without input.
      other.write('retained');
      await tester.pumpAndSettle();
      await doubleTapDial();
      expect(selectionMode, findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Extend selection left'));
      await tester.pumpAndSettle();
      expect(render.selectedText, 'd');
      expect(find.text('Cancel'), findsNothing);
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(clipboard, ['中👩‍💻Z\nsecon', 'd']);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('the fixed paste key never cuts the adjacent key at rest', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    tester.view.physicalSize = const Size(393, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final settings = (await tester.runAsync(AppSettings.load))!;
    addTearDown(settings.dispose);
    await tester.runAsync(() async {
      await (FontLoader('JetBrains Mono')..addFont(
            rootBundle.load(
              'assets/fonts/JetBrainsMono/JetBrainsMonoNerdFontMono-Regular.ttf',
            ),
          ))
          .load();
    });
    final fixedPaste = find.bySemanticsLabel('粘贴');
    const labels = [
      '↑',
      '↓',
      '←',
      '→',
      '|',
      '/',
      '-',
      ':',
      '_',
      '^C',
      '^B',
      'Home',
      'End',
    ];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        theme: settings.palette.theme,
        home: TerminalPage(
          session: terminal,
          sessions: const [terminal],
          expandedKeys: true,
          palette: settings.palette,
          transparency: .36,
          onBack: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    final paste = tester.getRect(fixedPaste);
    final row = find.byType(PageView);
    void checkFullKeycaps() {
      for (final label in labels) {
        final key = find.bySemanticsLabel(label).hitTestable();
        if (key.evaluate().isNotEmpty) {
          expect(
            tester.getRect(key).left,
            greaterThanOrEqualTo(tester.getRect(row).left - .01),
          );
          expect(
            tester.getRect(key).right,
            lessThanOrEqualTo(paste.left - 4 + .01),
            reason: '$label must fit before Paste',
          );
        }
      }
    }

    checkFullKeycaps();
    expect(find.bySemanticsLabel('↑').hitTestable(), findsOneWidget);
    expect(find.bySemanticsLabel('End').hitTestable(), findsNothing);
    await tester.drag(row, const Offset(-240, 0));
    await tester.pumpAndSettle();
    checkFullKeycaps();
    expect(tester.getRect(fixedPaste), paste);
    expect(find.bySemanticsLabel('End').hitTestable(), findsOneWidget);
  });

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
    final ime = tester.testTextInput.setClientArgs!;
    expect(ime['inputType']['name'], 'TextInputType.text');
    expect(ime['obscureText'], isFalse);
    expect(ime['enableSuggestions'], isTrue);
    expect(ime['autocorrect'], isFalse);
    expect(ime['enableIMEPersonalizedLearning'], isFalse);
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
