import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show ValueChanged, VoidCallback;
import 'package:uuid/uuid.dart';

import '../files/local_files.dart';

part 'terminal_trzsz.dart';
part 'terminal_zmodem.dart';

enum TerminalFileState {
  waiting,
  running,
  complete,
  cancelled,
  failed,
  unsupported,
  storageUnavailable,
}

class TerminalFileTransfer {
  TerminalFileTransfer._(this.upload);

  final bool upload;
  TerminalFileState state = TerminalFileState.waiting;
  String? name;
  int bytes = 0, total = 0;
  bool get active => switch (state) {
    TerminalFileState.waiting || TerminalFileState.running => true,
    _ => false,
  };
  final _selection = Completer<List<XFile>?>();
  bool _stopped = false;
  VoidCallback? _cancelRead;

  void accept([List<XFile> files = const []]) {
    if (!_selection.isCompleted && !_stopped) {
      _selection.complete(List.of(files));
    }
  }

  void cancel() {
    if (!active) return;
    if (!_selection.isCompleted) {
      _selection.complete(null);
    } else if (!_stopped) {
      _stopped = true;
      _cancelRead?.call();
    }
  }

  void _checkCancelled() {
    if (_stopped) throw const _TransferCancelled();
  }
}

/// Owns stdout for one PTY. The shell and the transfer never read it at the
/// same time; SFTP and other shells remain on their own channels.
class TerminalFileChannel {
  TerminalFileChannel({
    required Stream<Uint8List> stdout,
    required void Function(Uint8List) send,
    required void Function(String) terminal,
    required this.localFiles,
    required this.source,
    required this.changed,
  }) : _wire = _TransferWire(stdout, send),
       _text = const Utf8Decoder(allowMalformed: true)
           .startChunkedConversion(_TerminalText(terminal));

  static final _marker = RegExp(
    r'\*\*\x18B0[01]|(?:\x1b\[s)?::TRZSZ:TRANSFER:',
  );
  static final _trz = RegExp(
    r'^::TRZSZ:TRANSFER:([SRD]):\d+\.\d+\.\d+(?::(\d+))?(?::\d+)?\r*\n$',
  );
  static const _trzSaveCursor = '\x1b[s';
  static const _prefixes = [
    '\x1b[s::TRZSZ:TRANSFER:',
    '**\x18B00',
    '**\x18B01',
    '::TRZSZ:TRANSFER:',
  ];

  final _TransferWire _wire;
  final ByteConversionSink _text;
  final LocalFiles? Function() localFiles;
  final String source;
  final VoidCallback changed;
  TerminalFileTransfer? _transfer;
  TerminalFileTransfer? get transfer => _transfer;
  bool get busy => _wire.job != null;
  bool _closed = false;
  final _progressClock = Stopwatch()..start();

  void dismiss() {
    if (transfer?.active != false) return;
    _transfer = null;
    changed();
  }

  Future<void> run() async {
    var pending = '';
    var visible = 0;
    void writeUntil(int end) {
      if (end > visible) {
        _text.add(latin1.encode(pending.substring(visible, end)));
      }
      visible = max(visible, end);
    }

    void drop(int count) {
      pending = pending.substring(count);
      visible = max(0, visible - count);
    }

    try {
      while (!_closed) {
        // A prompt may end in ':' or '*'. Make that ordinary text visible
        // without forgetting the suffix if the next packet completes a marker.
        final wait = pending.length > visible
            ? const Duration(milliseconds: 25)
            : null;
        try {
          if (!await _wire.fill(timeout: wait)) break;
        } on TimeoutException {
          writeUntil(pending.length);
          continue;
        }
        final chunk = _wire.takeAvailable();
        pending += latin1.decode(chunk);
        while (pending.isNotEmpty && !_closed) {
          final marker = _marker.firstMatch(pending);
          if (marker == null) {
            var keep = min(pending.length, _prefixes.first.length);
            for (; keep > 0; keep--) {
              if (_prefixes.any(
                (p) => p.startsWith(pending.substring(pending.length - keep)),
              )) {
                break;
              }
            }
            final end = pending.length - keep;
            writeUntil(end);
            drop(end);
            break;
          }
          if (marker.start != 0) {
            writeUntil(marker.start);
            drop(marker.start);
          }
          final isTrz = !pending.startsWith('*');
          var newline = pending.indexOf('\n');
          if (!isTrz) {
            final alternate = pending.indexOf('\x8a');
            if (alternate >= 0 && (newline < 0 || alternate < newline)) {
              newline = alternate;
            }
          }
          if (newline < 0 && pending.length <= (isTrz ? 128 : 24)) break;
          final line = newline < 0 ? '' : pending.substring(0, newline + 1);
          final mode = isTrz
              ? _trz.firstMatch(
                  line.startsWith(_trzSaveCursor)
                      ? line.substring(_trzSaveCursor.length)
                      : line,
                )
              : null;
          final z = isTrz ? null : _ZHeader.hex(line);
          if (mode == null && (z == null || z.type > 1)) {
            writeUntil(1);
            drop(1);
            continue;
          }
          final files = localFiles();
          final job = TerminalFileTransfer._(
            mode != null ? mode[1] != 'S' : z!.type == _zReady,
          );
          // trz/tsz restore this cursor position before displaying their
          // result. Forward the control, not the transfer marker itself.
          if (mode != null && line.startsWith(_trzSaveCursor)) {
            writeUntil(_trzSaveCursor.length);
          }
          _transfer = job;
          var next = newline + 1;
          if (z != null &&
              pending.length > next &&
              pending.codeUnitAt(next) == 0x11) {
            next++;
          }
          _wire.prepend(latin1.encode(pending.substring(next)));
          drop(pending.length);
          await _runTransfer(job, files, z, mode);
        }
      }
    } finally {
      if (!_closed) writeUntil(pending.length);
      _text.close();
      if (!_closed) close();
    }
  }

  Future<void> _runTransfer(
    TerminalFileTransfer job,
    LocalFiles? files,
    _ZHeader? z,
    RegExpMatch? mode,
  ) async {
    final exchange = z == null
        ? _Trzsz(this, job, files, mode!)
        : _Zmodem(this, job, files, z);
    _wire.job = job;
    changed();
    try {
      await exchange.run();
      job._checkCancelled();
      if (!_closed) job.state = TerminalFileState.complete;
    } on _TransferCancelled {
      if (!_closed) {
        _abort(exchange);
      }
      if (!_closed) job.state = TerminalFileState.cancelled;
    } on UnsupportedError {
      job.state = TerminalFileState.unsupported;
    } on _PeerStopped {
      job.state = files == null
          ? TerminalFileState.storageUnavailable
          : TerminalFileState.failed;
    } catch (_) {
      if (!_closed) {
        _abort(exchange);
      }
      job.state = files == null
          ? TerminalFileState.storageUnavailable
          : TerminalFileState.failed;
    } finally {
      _wire.job = null;
      if (!_closed) changed();
    }
  }

  void _abort(_FileExchange exchange) {
    _wire.takeAvailable();
    exchange.abort();
  }

  void close() {
    if (_closed) return;
    _closed = true;
    final job = transfer;
    if (job != null && job.active) {
      job.cancel();
      job.state = TerminalFileState.failed;
    }
    _wire.close();
  }
}

class _TerminalText implements Sink<String> {
  _TerminalText(this.write);
  final ValueChanged<String> write;
  @override
  void add(String text) => write(text);
  @override
  void close() {}
}

class _TransferCancelled implements Exception {
  const _TransferCancelled();
}

class _PeerStopped implements Exception {
  const _PeerStopped();
}

class _TransferWire {
  _TransferWire(Stream<Uint8List> source, this.send)
    : _input = StreamIterator(source);

  final StreamIterator<Uint8List> _input;
  final void Function(Uint8List) send;
  Uint8List _chunk = Uint8List(0);
  int offset = 0;
  Future<bool>? _reading;
  TerminalFileTransfer? job;
  bool _closed = false;

  void prepend(Uint8List bytes) {
    assert(offset == _chunk.length);
    _chunk = bytes;
    offset = 0;
  }

  Uint8List takeAvailable() {
    final bytes = Uint8List.sublistView(_chunk, offset);
    offset = _chunk.length;
    return bytes;
  }

  Future<bool> fill({Duration? timeout}) async {
    final transfer = job;
    transfer?._checkCancelled();
    while (!_closed && offset == _chunk.length) {
      final pending = _reading ??= _input.moveNext();
      final limit =
          timeout ?? (transfer == null ? null : const Duration(seconds: 30));
      final cancelled = transfer == null ? null : Completer<bool>();
      if (cancelled != null) {
        transfer!._cancelRead = () =>
            cancelled.completeError(const _TransferCancelled());
      }
      final waiting = cancelled == null
          ? pending
          : Future.any([pending, cancelled.future]);
      final bool available;
      try {
        available = await (limit == null ? waiting : waiting.timeout(limit));
      } finally {
        transfer?._cancelRead = null;
      }
      _reading = null;
      if (!available || _closed) return false;
      prepend(_input.current);
    }
    return !_closed;
  }

  int? takeByte() => offset == _chunk.length ? null : _chunk[offset++];

  Future<int> byte() async {
    if (!await fill()) throw const _PeerStopped();
    return takeByte()!;
  }

  Future<Uint8List> line(int maxBytes) async {
    final bytes = BytesBuilder(copy: false);
    while (await fill()) {
      final newline = _chunk.indexOf(10, offset);
      final end = newline < 0 ? _chunk.length : newline + 1;
      if (bytes.length + end - offset > maxBytes) {
        throw const FormatException('Transfer line too long');
      }
      bytes.add(Uint8List.sublistView(_chunk, offset, end));
      offset = end;
      if (newline >= 0) return bytes.takeBytes();
    }
    throw const _PeerStopped();
  }

  void close() {
    if (_closed) return;
    _closed = true;
    unawaited(_input.cancel());
  }
}

abstract class _FileExchange {
  _FileExchange(this.channel, this.job, this.files);
  final TerminalFileChannel channel;
  final TerminalFileTransfer job;
  final LocalFiles? files;
  _TransferWire get wire => channel._wire;

  Future<void> run();
  void abort();

  Future<List<XFile>?> choose() async {
    if (files == null) return null;
    final selection = await job._selection.future.timeout(
      const Duration(seconds: 90),
      onTimeout: () => null,
    );
    if (selection == null || (job.upload && selection.isEmpty)) return null;
    job.state = TerminalFileState.running;
    if (!channel._closed) channel.changed();
    return selection;
  }

  void file(String name, int size) {
    job
      ..name = name
      ..bytes = 0
      ..total = size;
    if (!channel._closed) channel.changed();
  }

  void progress(int count) {
    job.bytes += count;
    if (!channel._closed && channel._progressClock.elapsedMilliseconds >= 100) {
      channel._progressClock.reset();
      channel.changed();
    }
  }

  Future<void> receiveFile(
    String name,
    Future<void> Function(RandomAccessFile) receive,
  ) async {
    final store = files!;
    final id = const Uuid().v4();
    final partial = store.partial(id);
    await partial.parent.create(recursive: true);
    try {
      final out = await partial.open(mode: FileMode.writeOnly);
      try {
        await receive(out);
        await out.flush();
      } finally {
        await out.close();
      }
      job._checkCancelled();
      if (channel._closed) throw const _PeerStopped();
      await store.complete(id, name, channel.source);
    } finally {
      await partial.parent.delete(recursive: true);
    }
  }
}
