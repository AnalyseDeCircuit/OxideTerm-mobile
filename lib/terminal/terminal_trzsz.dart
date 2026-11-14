part of 'terminal_file_channel.dart';

/// The interoperable, text-framed file mode. Newer peers negotiate down when
/// we don't advertise a newer protocol, a tunnel, or binary mode.
class _Trzsz extends _FileExchange {
  _Trzsz(super.channel, super.job, super.files, RegExpMatch marker)
    : _directory = marker[1] == 'D',
      _windows = (marker[2]?.length ?? 0) >= 13 && marker[2]!.endsWith('10');

  final bool _directory, _windows;
  static const _blockLimit = 1024 * 1024;
  var _blockSize = 64 * 1024;
  bool _negotiated = false;

  @override
  Future<void> run() async {
    final chosen = _directory || _windows ? null : await choose();
    _sendBytes(
      'ACT',
      utf8.encode(
        jsonEncode({
          'lang': 'dart',
          'version': '1.1.0',
          'confirm': chosen != null,
          'binary': false,
          'support_dir': false,
          'newline': _windows ? '!\n' : '\n',
        }),
      ),
      end: _windows ? '!\n' : '\n',
    );
    if (_directory || _windows) throw UnsupportedError('TRZSZ file mode');
    if (chosen == null) {
      if (files == null) throw const _PeerStopped();
      throw const _TransferCancelled();
    }
    _negotiated = true;
    final config = jsonDecode(await _string('CFG'));
    if (config is! Map ||
        config['binary'] == true ||
        config['directory'] == true ||
        config['fork'] == true ||
        ((config['protocol'] as int?) ?? 0) > 1) {
      throw const FormatException('Unsupported transfer mode');
    }
    final size = config['bufsize'];
    if (size is int && size > 0) _blockSize = min(size, _blockSize);
    if (job.upload) {
      await _upload(chosen);
    } else {
      await _download();
    }
    _sendBytes('EXIT', utf8.encode('Transfer complete'));
  }

  void _send(String type, Object data, {String end = '\n'}) =>
      wire.send(ascii.encode('#$type:$data$end'));

  void _sendBytes(String type, List<int> bytes, {String end = '\n'}) =>
      _send(type, base64.encode(zlib.encode(bytes)), end: end);

  Future<String> _read(String type, int limit) async {
    // A normal tmux pane can prefix the first frame with control sequences.
    final line = latin1.decode(await wire.line(limit)).trimRight();
    final prefix = '#$type:';
    final start = line.lastIndexOf(prefix);
    if (start >= 0) return line.substring(start + prefix.length);
    if (RegExp(r'#(?:FAIL|fail|EXIT):').hasMatch(line)) {
      throw const _PeerStopped();
    }
    throw const FormatException('Unexpected transfer frame');
  }

  Future<int> _number(String type) async {
    final number = int.tryParse(await _read(type, 512));
    if (number == null || number < 0) {
      throw const FormatException('Invalid size');
    }
    return number;
  }

  Future<Uint8List> _bytes(String type, int limit) async {
    final encoded = await _read(type, limit * 2 + 512);
    final output = _BoundedBytes(limit);
    final sink = zlib.decoder.startChunkedConversion(output);
    sink.add(base64.decode(encoded));
    sink.close();
    return output.bytes.takeBytes();
  }

  Future<String> _string(String type) async =>
      utf8.decode(await _bytes(type, 16384));

  Future<void> _ack(int value) async {
    if (await _number('SUCC') != value) {
      throw const FormatException('Invalid acknowledgement');
    }
  }

  Future<void> _upload(List<XFile> selected) async {
    _send('NUM', selected.length);
    await _ack(selected.length);
    for (final item in selected) {
      final name = files!.safeName(item.name);
      final size = await item.length();
      file(name, size);
      _sendBytes('NAME', utf8.encode(name));
      await _string('SUCC');
      _send('SIZE', size);
      await _ack(size);
      final digest = _Digest();
      await for (final chunk in item.openRead(0, size)) {
        for (var offset = 0; offset < chunk.length; offset += _blockSize) {
          job._checkCancelled();
          final data = Uint8List.sublistView(
            chunk,
            offset,
            min(offset + _blockSize, chunk.length),
          );
          _sendBytes('DATA', data);
          await _ack(data.length);
          digest.sink.add(data);
          progress(data.length);
        }
      }
      if (job.bytes != size) throw const FormatException('File size changed');
      final expected = digest.finish();
      _sendBytes('MD5', expected);
      if (!_same(expected, await _bytes('SUCC', 16))) {
        throw const FormatException('Invalid checksum acknowledgement');
      }
    }
  }

  Future<void> _download() async {
    final count = await _number('NUM');
    if (count == 0 || count > 10000) {
      throw const FormatException('Invalid file count');
    }
    _send('SUCC', count);
    for (var i = 0; i < count; i++) {
      final name = files!.safeName(await _string('NAME'));
      _sendBytes('SUCC', utf8.encode(name));
      final size = await _number('SIZE');
      file(name, size);
      List<int>? verified;
      await receiveFile(name, (out) async {
        job._checkCancelled();
        final digest = _Digest();
        _send('SUCC', size);
        while (job.bytes < size) {
          final data = await _bytes('DATA', min(size - job.bytes, _blockLimit));
          if (data.isEmpty) throw const FormatException('Empty file frame');
          await out.writeFrom(data);
          digest.sink.add(data);
          progress(data.length);
          _send('SUCC', data.length);
        }
        final expected = digest.finish();
        if (!_same(expected, await _bytes('MD5', 16))) {
          throw const FormatException('Invalid file checksum');
        }
        verified = expected;
      });
      _sendBytes('SUCC', verified!);
    }
  }

  @override
  void abort() {
    if (_negotiated) {
      _sendBytes('FAIL', utf8.encode('Transfer stopped'));
    }
  }
}

bool _same(List<int> left, List<int> right) {
  if (left.length != right.length) return false;
  for (var i = 0; i < left.length; i++) {
    if (left[i] != right[i]) return false;
  }
  return true;
}

class _Digest implements Sink<Digest> {
  late final sink = md5.startChunkedConversion(this);
  late Digest _value;
  @override
  void add(Digest digest) => _value = digest;
  @override
  void close() {}
  List<int> finish() {
    sink.close();
    return _value.bytes;
  }
}

class _BoundedBytes implements Sink<List<int>> {
  _BoundedBytes(this.limit);
  final int limit;
  final bytes = BytesBuilder(copy: false);
  @override
  void add(List<int> data) {
    if (bytes.length + data.length > limit) {
      throw const FormatException('Transfer frame too large');
    }
    bytes.add(data);
  }

  @override
  void close() {}
}
