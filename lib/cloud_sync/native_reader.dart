import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

part 'replica.dart';

@Native<Pointer<Void> Function(Pointer<Uint8>, Size)>(symbol: 'oxide_sync_open')
external Pointer<Void> _open(Pointer<Uint8> password, int length);

@Native<
  Int32 Function(Pointer<Void>, Pointer<Uint8>, Size, Pointer<Uint8>, Size)
>(symbol: 'oxide_sync_add')
external int _add(
  Pointer<Void> reader,
  Pointer<Uint8> path,
  int pathLength,
  Pointer<Uint8> bytes,
  int length,
);

@Native<
  Pointer<Uint8> Function(Pointer<Void>, Pointer<Uint8>, Size, Pointer<Size>)
>(symbol: 'oxide_sync_records')
external Pointer<Uint8> _records(
  Pointer<Void> reader,
  Pointer<Uint8> kinds,
  int kindsLength,
  Pointer<Size> length,
);

@Native<Void Function(Pointer<Uint8>, Size)>(symbol: 'oxide_sync_free_records')
external void _free(Pointer<Uint8> bytes, int length);

@Native<Void Function(Pointer<Void>)>(symbol: 'oxide_sync_close')
external void _close(Pointer<Void> reader);

enum CloudPullFailure implements Exception {
  configuration,
  endpoint,
  shortPassword,
  network,
  server,
  unsupportedOperation,
  authorization,
  protocol,
  unlock,
  memory,
  invalid,
}

/// Owns one set of remote publications on the worker isolate.
class SnapshotReader {
  SnapshotReader(String password)
    : _reader = _withBytes(utf8.encode(password), _open, clear: true);

  final Pointer<Void> _reader;

  void add(String path, Uint8List bytes) {
    final status = _withBytes(
      utf8.encode(path),
      (name, n) =>
          _withBytes(bytes, (body, size) => _add(_reader, name, n, body, size)),
    );
    switch (status) {
      case 0:
        return;
      case 2:
        throw CloudPullFailure.unlock;
      case 3:
        throw CloudPullFailure.memory;
      case 4:
        throw CloudPullFailure.protocol;
      default:
        throw CloudPullFailure.invalid;
    }
  }

  List<Map<String, dynamic>> records(List<String> kinds) =>
      (_read(kinds) as List).cast<Map<String, dynamic>>();

  Map<String, String?> passwords(Iterable<String> keys) =>
      (_read({'passwords': keys.toList()}) as Map).cast<String, String?>();

  Object? _read(Object request) {
    final length = calloc<Size>();
    try {
      final raw = _withBytes(
        utf8.encode(jsonEncode(request)),
        (bytes, size) => _records(_reader, bytes, size, length),
      );
      if (raw == nullptr) throw CloudPullFailure.invalid;
      try {
        return jsonDecode(utf8.decode(raw.asTypedList(length.value)));
      } finally {
        _free(raw, length.value);
      }
    } finally {
      calloc.free(length);
    }
  }

  void close() => _close(_reader);
}

T _withBytes<T>(
  Uint8List value,
  T Function(Pointer<Uint8>, int) use, {
  bool clear = false,
}) {
  final p = calloc<Uint8>(value.isEmpty ? 1 : value.length);
  final buffer = p.asTypedList(value.length);
  try {
    buffer.setAll(0, value);
    return use(p, value.length);
  } finally {
    if (clear) {
      buffer.fillRange(0, buffer.length, 0);
      value.fillRange(0, value.length, 0);
    }
    calloc.free(p);
  }
}
