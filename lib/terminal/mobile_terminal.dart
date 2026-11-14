import 'package:flutter/foundation.dart';
import 'package:xterm/xterm.dart';

/// A terminal's soft modifier keys share the real keyboard input path.
class MobileTerminal extends Terminal {
  MobileTerminal() : super(maxLines: 5000);

  final modifiers = ValueNotifier<(int, int)>((0, 0));
  bool inputEnabled = false;
  bool _pasting = false;

  void clearModifiers() => modifiers.value = (0, 0);
  void setCtrl(int value) => modifiers.value = (value, modifiers.value.$2);
  void setAlt(int value) => modifiers.value = (modifiers.value.$1, value);
  void _consume() {
    final (ctrl, alt) = modifiers.value;
    modifiers.value = (ctrl == 1 ? 0 : ctrl, alt == 1 ? 0 : alt);
  }

  @override
  bool keyInput(
    TerminalKey key, {
    bool shift = false,
    bool alt = false,
    bool ctrl = false,
  }) {
    if (!inputEnabled) return true;
    final handled = super.keyInput(
      key,
      shift: shift,
      alt: alt || modifiers.value.$2 > 0,
      ctrl: ctrl || modifiers.value.$1 > 0,
    );
    if (handled) _consume();
    return handled;
  }

  @override
  bool charInput(int charCode, {bool alt = false, bool ctrl = false}) {
    if (!inputEnabled) return true;
    final handled = super.charInput(
      charCode,
      alt: alt || modifiers.value.$2 > 0,
      ctrl: ctrl || modifiers.value.$1 > 0,
    );
    if (handled) _consume();
    return handled;
  }

  @override
  void textInput(String text) {
    if (!inputEnabled || text.isEmpty) return;
    if (_pasting) {
      super.textInput(text);
      return;
    }
    for (final rune in text.runes) {
      if (!charInput(rune)) {
        super.textInput(String.fromCharCode(rune));
        _consume();
      }
    }
  }

  @override
  void paste(String text) {
    if (!inputEnabled) return;
    // Pasted text is literal; armed modifiers apply only to typed keys.
    _pasting = true;
    try {
      super.paste(text);
    } finally {
      _pasting = false;
    }
    clearModifiers();
  }

  void press(String label) {
    final key = switch (label) {
      'Esc' => TerminalKey.escape,
      'Tab' => TerminalKey.tab,
      '↑' => TerminalKey.arrowUp,
      '↓' => TerminalKey.arrowDown,
      '←' => TerminalKey.arrowLeft,
      '→' => TerminalKey.arrowRight,
      'Home' => TerminalKey.home,
      'End' => TerminalKey.end,
      _ => null,
    };
    if (key != null) {
      keyInput(key);
    } else if (label == '^C' || label == '^B') {
      keyInput(label == '^C' ? TerminalKey.keyC : TerminalKey.keyB, ctrl: true);
    } else {
      textInput(label);
    }
  }

  void moveCursor(int x, int y) {
    for (var i = 0; i < x.abs(); i++) {
      keyInput(x < 0 ? TerminalKey.arrowLeft : TerminalKey.arrowRight);
    }
    for (var i = 0; i < y.abs(); i++) {
      keyInput(y < 0 ? TerminalKey.arrowUp : TerminalKey.arrowDown);
    }
  }

  void dispose() {
    endSynchronizedOutput();
    inputEnabled = false;
    onOutput = null;
    onResize = null;
    modifiers.dispose();
  }
}
