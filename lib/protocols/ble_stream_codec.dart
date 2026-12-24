import 'dart:convert';
import 'dart:typed_data';

import '../terminal/native_codec.dart';
import '../workspace/ble_profile.dart';

class _CrTracker {
  bool previousWasCr = false;
}

// BLE terminal byte-stream handling mirrors desktop OxideTerm's serial/BLE
// runtime options: key sequences, encoding, and bidirectional line endings.
// Character encoding itself runs through encoding_rs on the native side so
// legacy-codec results are byte-identical with the desktop app.
class BleStreamCodec {
  BleStreamCodec(BleProfile profile)
    : _inputLineEnding = profile.inputLineEnding,
      _outputLineEnding = profile.outputLineEnding,
      _backspace = profile.backspaceSequence,
      _delete = profile.deleteSequence {
    final label = profile.encoding.wireName;
    final rx = NativeCodec(label);
    try {
      _echo = NativeCodec(label);
    } catch (_) {
      rx.dispose();
      rethrow;
    }
    _rx = rx;
  }

  final BleLineEnding _inputLineEnding;
  final BleLineEnding _outputLineEnding;
  final BleBackspaceSequence _backspace;
  final BleDeleteSequence _delete;
  late final NativeCodec _rx;
  late final NativeCodec _echo;
  final _outputCr = _CrTracker();
  final _echoCr = _CrTracker();

  Uint8List encodeInput(String text) {
    if (text.isEmpty) return Uint8List(0);
    final keyed = _applyKeySequences(text);
    final normalized = _encodeLineEndings(keyed, _inputLineEnding);
    return _rx.encode(normalized);
  }

  String decodeOutput(List<int> bytes) {
    if (bytes.isEmpty) return '';
    final decoded = utf8.decode(_rx.decode(bytes));
    return _applyOutputLineEnding(decoded, _outputLineEnding, _outputCr);
  }

  /// Renders just-sent input the way the terminal displays device output,
  /// through a separate decoder so a partial remote sequence is never joined
  /// with echoed input.
  String decodeLocalEcho(List<int> bytes) {
    if (bytes.isEmpty) return '';
    final decoded = utf8.decode(_echo.decode(bytes));
    return _applyOutputLineEnding(decoded, _outputLineEnding, _echoCr);
  }

  void dispose() {
    _rx.dispose();
    _echo.dispose();
  }

  String _applyKeySequences(String text) {
    final out = StringBuffer();
    for (var i = 0; i < text.length; i++) {
      final code = text.codeUnitAt(i);
      if (code == 0x7f) {
        for (final byte in _backspace.bytes) {
          out.writeCharCode(byte);
        }
        continue;
      }
      if (code == 0x1b &&
          i + 3 < text.length &&
          text.codeUnitAt(i + 1) == 0x5b &&
          text.codeUnitAt(i + 2) == 0x33 &&
          text.codeUnitAt(i + 3) == 0x7e) {
        for (final byte in _delete.bytes) {
          out.writeCharCode(byte);
        }
        i += 3;
        continue;
      }
      out.writeCharCode(code);
    }
    return out.toString();
  }

  String _encodeLineEndings(String text, BleLineEnding mode) {
    if (mode == BleLineEnding.none) return text;
    final replacement = switch (mode) {
      BleLineEnding.lf => '\n',
      BleLineEnding.crlf => '\r\n',
      BleLineEnding.cr => '\r',
      BleLineEnding.none => '',
    };
    final out = StringBuffer();
    for (var i = 0; i < text.length; i++) {
      final code = text.codeUnitAt(i);
      if (code == 0x0d) {
        if (i + 1 < text.length && text.codeUnitAt(i + 1) == 0x0a) i++;
        out.write(replacement);
      } else if (code == 0x0a) {
        out.write(replacement);
      } else {
        out.writeCharCode(code);
      }
    }
    return out.toString();
  }

  String _applyOutputLineEnding(
    String text,
    BleLineEnding mode,
    _CrTracker tracker,
  ) {
    if (mode == BleLineEnding.none) {
      tracker.previousWasCr = false;
      return text;
    }
    final replacement = switch (mode) {
      BleLineEnding.lf => '\n',
      BleLineEnding.crlf => '\r\n',
      BleLineEnding.cr => '\r',
      BleLineEnding.none => '',
    };
    final out = StringBuffer();
    for (final code in text.codeUnits) {
      if (code == 0x0d) {
        out.write(replacement);
        tracker.previousWasCr = true;
      } else if (code == 0x0a && tracker.previousWasCr) {
        tracker.previousWasCr = false;
      } else if (code == 0x0a) {
        out.write(replacement);
        tracker.previousWasCr = false;
      } else {
        tracker.previousWasCr = false;
        out.writeCharCode(code);
      }
    }
    return out.toString();
  }
}
