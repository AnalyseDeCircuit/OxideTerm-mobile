import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

@Native<Pointer<Void> Function(Pointer<Uint8>, Size)>(
  symbol: 'oxide_encoding_codec_new',
)
external Pointer<Void> _newCodec(Pointer<Uint8> label, int labelLength);

@Native<
  Int32 Function(
    Pointer<Void>,
    Pointer<Uint8>,
    Size,
    Pointer<Pointer<Uint8>>,
    Pointer<Size>,
  )
>(symbol: 'oxide_encoding_codec_decode')
external int _decode(
  Pointer<Void> codec,
  Pointer<Uint8> input,
  int length,
  Pointer<Pointer<Uint8>> out,
  Pointer<Size> outLength,
);

@Native<
  Int32 Function(
    Pointer<Void>,
    Pointer<Uint8>,
    Size,
    Pointer<Pointer<Uint8>>,
    Pointer<Size>,
  )
>(symbol: 'oxide_encoding_codec_encode')
external int _encode(
  Pointer<Void> codec,
  Pointer<Uint8> input,
  int length,
  Pointer<Pointer<Uint8>> out,
  Pointer<Size> outLength,
);

@Native<Void Function(Pointer<Uint8>, Size)>(
  symbol: 'oxide_encoding_buffer_free',
)
external void _freeBuffer(Pointer<Uint8> pointer, int length);

@Native<Void Function(Pointer<Void>)>(symbol: 'oxide_encoding_codec_free')
external void _freeCodec(Pointer<Void> codec);

/// Stateful streaming byte/text codec backed by encoding_rs, the same engine
/// the desktop app uses, so legacy-encoding results match byte for byte.
///
/// [decode] buffers partial multi-byte sequences across chunks and replaces
/// invalid bytes; [encode] sends `?` for unmappable characters.
class NativeCodec {
  NativeCodec(String label) : _codec = _allocate(label) {
    if (_codec == nullptr) {
      throw FormatException('Unsupported terminal encoding', label);
    }
  }

  static Pointer<Void> _allocate(String label) {
    final bytes = utf8.encode(label);
    final buffer = calloc<Uint8>(bytes.length);
    try {
      buffer.asTypedList(bytes.length).setAll(0, bytes);
      return _newCodec(buffer, bytes.length);
    } finally {
      calloc.free(buffer);
    }
  }

  final Pointer<Void> _codec;
  bool _disposed = false;

  Uint8List decode(List<int> bytes) {
    _ensureOpen();
    // Empty inputs never reach native: a zero-length allocation would hand
    // Rust a pointer that slice::from_raw_parts may reject as UB.
    if (bytes.isEmpty) return Uint8List(0);
    final input = calloc<Uint8>(bytes.length);
    final out = calloc<Pointer<Uint8>>();
    final outLength = calloc<Size>();
    try {
      input.asTypedList(bytes.length).setAll(0, bytes);
      final status = _decode(_codec, input, bytes.length, out, outLength);
      if (status != 0) {
        throw StateError('Terminal codec decode failed ($status)');
      }
      final length = outLength.value;
      return Uint8List.fromList(out.value.asTypedList(length));
    } finally {
      calloc.free(input);
      if (out.value != nullptr) {
        _freeBuffer(out.value, outLength.value);
      }
      calloc.free(out);
      calloc.free(outLength);
    }
  }

  Uint8List encode(String text) {
    _ensureOpen();
    if (text.isEmpty) return Uint8List(0);
    final bytes = utf8.encode(text);
    final input = calloc<Uint8>(bytes.length);
    final out = calloc<Pointer<Uint8>>();
    final outLength = calloc<Size>();
    try {
      input.asTypedList(bytes.length).setAll(0, bytes);
      final status = _encode(_codec, input, bytes.length, out, outLength);
      if (status != 0) {
        throw StateError('Terminal codec encode failed ($status)');
      }
      final length = outLength.value;
      return Uint8List.fromList(out.value.asTypedList(length));
    } finally {
      calloc.free(input);
      if (out.value != nullptr) {
        _freeBuffer(out.value, outLength.value);
      }
      calloc.free(out);
      calloc.free(outLength);
    }
  }

  void _ensureOpen() {
    if (_disposed) {
      throw StateError('Terminal codec has been disposed');
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _freeCodec(_codec);
  }
}
