import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xterm/src/ui/custom_text_edit.dart';
import 'package:oxideterm_mobile/terminal/mobile_terminal.dart';
import 'package:xterm/xterm.dart';

void main() {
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
