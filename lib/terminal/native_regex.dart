import 'dart:convert';
import 'dart:ffi';
import 'dart:math' as math;

import 'package:ffi/ffi.dart';

@Native<
  Int32 Function(
    Pointer<Uint8>,
    Size,
    Uint8,
    Uint8,
    Pointer<Uint8>,
    Size,
    Size,
    Pointer<Uint32>,
    Size,
  )
>(symbol: 'oxide_terminal_regex')
external int _match(
  Pointer<Uint8> pattern,
  int patternLength,
  int caseSensitive,
  int literal,
  Pointer<Uint8> text,
  int textLength,
  int capture,
  Pointer<Uint32> out,
  int capacity,
);

typedef TextMatch = ({int start, int end});

const terminalSearchMaxLineLength = 64 * 1024;
const terminalSearchMaxMatches = 10000;

class RegexLine {
  RegexLine(String text, {bool forSearch = false}) {
    final bytes = utf8.encode(text);
    _length = bytes.length;
    exceedsLimit = _length > (forSearch ? terminalSearchMaxLineLength : 16384);
    if (!exceedsLimit && _length != 0) {
      _text = calloc<Uint8>(_length);
      _text.asTypedList(_length).setAll(0, bytes);
      _capacity = math.min(
        text.length,
        forSearch ? terminalSearchMaxMatches + 1 : 128,
      );
      _out = calloc<Uint32>(2 * _capacity);
    }
  }

  late final bool exceedsLimit;
  late final int _length;
  int _capacity = 0;
  Pointer<Uint8> _text = nullptr;
  Pointer<Uint32> _out = nullptr;

  ({int status, List<TextMatch> matches}) find(
    String pattern, {
    bool caseSensitive = true,
    int capture = 0,
    bool literal = false,
  }) {
    final bytes = utf8.encode(pattern);
    if (bytes.isEmpty || bytes.length > 2048) {
      return (status: -1, matches: const []);
    }
    final source = calloc<Uint8>(bytes.length);
    try {
      source.asTypedList(bytes.length).setAll(0, bytes);
      final count = _match(
        source,
        bytes.length,
        caseSensitive ? 1 : 0,
        literal ? 1 : 0,
        _text,
        _text == nullptr ? 0 : _length,
        capture,
        _out,
        _capacity,
      );
      return (
        status: count < 0 ? count : 0,
        matches: [
          for (var i = 0; i < count; i++)
            (start: _out[2 * i], end: _out[2 * i + 1]),
        ],
      );
    } finally {
      calloc.free(source);
    }
  }

  void dispose() {
    if (_text != nullptr) {
      _text.asTypedList(_length).fillRange(0, _length, 0);
      calloc.free(_text);
      calloc.free(_out);
    }
  }
}
