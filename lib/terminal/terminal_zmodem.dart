part of 'terminal_file_channel.dart';

const _zRequest = 0,
    _zReady = 1,
    _zSetup = 2,
    _zAck = 3,
    _zFile = 4,
    _zSkip = 5,
    _zAbort = 7,
    _zFinish = 8,
    _zPosition = 9,
    _zData = 10,
    _zEof = 11,
    _zCancel = 16;
const _zdle = 0x18;
const _zEnd = 0x68, _zMore = 0x69, _zMoreAck = 0x6a, _zEndAck = 0x6b;
const _zMaxPosition = 0xffffffff;

class _ZHeader {
  const _ZHeader(this.type, this.position, {this.crc32 = false});
  final int type, position;
  final bool crc32;

  static _ZHeader? hex(String line) {
    final match = _hexHeader.firstMatch(line);
    if (match == null) return null;
    final fields = match[1]!;
    final bytes = [
      for (var i = 0; i < fields.length; i += 2)
        int.parse(fields.substring(i, i + 2), radix: 16),
    ];
    try {
      return _fromBytes(bytes, crc32: false);
    } on FormatException {
      return null;
    }
  }

  static final _hexHeader = RegExp(
    r'^\*\*\x18B([0-9a-fA-F]{14})\r?[\x0a\x8a]$',
  );

  static _ZHeader _fromBytes(List<int> bytes, {required bool crc32}) {
    final check = _ZChecksum(crc32);
    for (var i = 0; i < 5; i++) {
      check.add(bytes[i]);
    }
    for (var i = 0; i < check.length; i++) {
      if (check.bytes[i] != bytes[5 + i]) {
        throw const FormatException('Invalid ZMODEM header checksum');
      }
    }
    return _ZHeader(
      bytes[0],
      bytes[1] | bytes[2] << 8 | bytes[3] << 16 | bytes[4] << 24,
      crc32: crc32,
    );
  }
}

// ZMODEM uses CRC-16/XMODEM or little-endian CRC-32/ISO-HDLC on the wire.
class _ZChecksum {
  _ZChecksum(this.crc32) : _value = crc32 ? 0xffffffff : 0;
  final bool crc32;
  int _value;
  int get length => crc32 ? 4 : 2;

  static final _crc32 = List.generate(256, (index) {
    var crc = index;
    for (var i = 0; i < 8; i++) {
      crc = (crc >> 1) ^ ((crc & 1) == 1 ? 0xedb88320 : 0);
    }
    return crc;
  });
  static final _crc16 = List.generate(256, (index) {
    var crc = index << 8;
    for (var i = 0; i < 8; i++) {
      crc = ((crc << 1) ^ ((crc & 0x8000) != 0 ? 0x1021 : 0)) & 0xffff;
    }
    return crc;
  });

  void add(int byte) {
    _value = crc32
        ? _crc32[(_value ^ byte) & 255] ^ (_value >> 8)
        : _crc16[((_value >> 8) ^ byte) & 255] ^ ((_value << 8) & 0xffff);
  }

  List<int> get bytes => crc32
      ? [for (var i = 0; i < 4; i++) ((_value ^ 0xffffffff) >> (i * 8)) & 255]
      : [_value >> 8, _value & 255];
}

class _Zmodem extends _FileExchange {
  _Zmodem(super.channel, super.job, super.files, this.first);
  final _ZHeader first;
  bool _crc32 = false;
  int _canRun = 0;

  @override
  Future<void> run() async {
    final selected = await choose();
    if (selected == null) {
      if (files == null) throw const FormatException('Local files unavailable');
      throw const _TransferCancelled();
    }
    if (job.upload) {
      await _upload(selected);
    } else {
      await _download();
    }
  }

  @override
  void abort() {
    wire.send(
      Uint8List.fromList([...List.filled(8, _zdle), ...List.filled(8, 8)]),
    );
  }

  void _ready() => _sendHeader(_zReady, 0x23000000);

  bool _flow(int byte) =>
      byte == 0x11 || byte == 0x13 || byte == 0x91 || byte == 0x93;

  void _checkCan(int value) {
    _canRun = value == _zdle ? _canRun + 1 : 0;
    if (_canRun >= 5) throw const _PeerStopped();
  }

  Future<_ZHeader> _header() async {
    var stars = 0;
    while (true) {
      final value = await wire.byte();
      _checkCan(value);
      if (_flow(value)) continue;
      if (value == 0x2a) {
        stars++;
        continue;
      }
      if (value != _zdle || stars == 0) {
        stars = 0;
        continue;
      }
      stars = 0;
      final kind = await wire.byte();
      _checkCan(kind);
      if (kind == 0x42) {
        final bytes = BytesBuilder()..add([0x2a, 0x2a, _zdle, kind]);
        while (bytes.length < 20) {
          final next = await wire.byte();
          if (next == 10 || next == 0x8a) {
            bytes.addByte(next);
            break;
          }
          bytes.addByte(next);
        }
        final header = _ZHeader.hex(latin1.decode(bytes.takeBytes()));
        if (header == null) {
          throw const FormatException('Invalid ZMODEM header');
        }
        return _checkHeader(header);
      }
      if (kind != 0x41 && kind != 0x43) continue;
      final binary32 = kind == 0x43;
      final bytes = [
        for (var i = 0; i < (binary32 ? 9 : 7); i++) await _readEscaped(),
      ];
      return _checkHeader(_ZHeader._fromBytes(bytes, crc32: binary32));
    }
  }

  _ZHeader _checkHeader(_ZHeader header) {
    if (header.type == _zAbort || header.type == _zCancel) {
      throw const _PeerStopped();
    }
    return header;
  }

  // Return frame terminators outside the byte range, after undoing ZDLE.
  int _unescape(int value) => switch (value) {
    >= _zEnd && <= _zEndAck => value | 0x100,
    0x6c => 0x7f,
    0x6d => 0xff,
    _ => value ^ 0x40,
  };

  Future<int> _readEscaped() async {
    bool escaped = false;
    while (true) {
      final value = await wire.byte();
      _checkCan(value);
      if (_flow(value)) continue;
      if (value == _zdle) {
        escaped = true;
        continue;
      }
      return escaped ? _unescape(value) : value;
    }
  }

  Future<(Uint8List, int)> _packet(bool crc32, int limit) async {
    final data = BytesBuilder();
    final check = _ZChecksum(crc32);
    var escaped = false;
    while (await wire.fill()) {
      for (
        var value = wire.takeByte();
        value != null;
        value = wire.takeByte()
      ) {
        _checkCan(value);
        if (_flow(value)) continue;
        if (value == _zdle) {
          escaped = true;
          continue;
        }
        final byte = escaped ? _unescape(value) : value;
        escaped = false;
        if (byte > 255) {
          final end = byte & 255;
          check.add(end);
          for (final expected in check.bytes) {
            if (await _readEscaped() != expected) {
              throw const FormatException('Invalid ZMODEM data checksum');
            }
          }
          return (data.takeBytes(), end);
        }
        if (data.length == limit) {
          throw const FormatException('ZMODEM data too large');
        }
        check.add(byte);
        data.addByte(byte);
      }
    }
    throw const _PeerStopped();
  }

  void _writeEscaped(BytesBuilder bytes, int value) {
    if ((value & 0x60) == 0) {
      bytes.add([_zdle, value ^ 0x40]);
    } else if (value == 0x7f || value == 0xff) {
      bytes.add([_zdle, value == 0x7f ? 0x6c : 0x6d]);
    } else {
      bytes.addByte(value);
    }
  }

  void _sendHeader(int type, [int position = 0, bool binary = false]) {
    final fields = [
      type,
      for (var i = 0; i < 4; i++) (position >> (i * 8)) & 255,
    ];
    final check = _ZChecksum(binary && _crc32);
    fields.forEach(check.add);
    if (binary) {
      final frame = BytesBuilder()..add([0x2a, _zdle, _crc32 ? 0x43 : 0x41]);
      for (final value in [...fields, ...check.bytes]) {
        _writeEscaped(frame, value);
      }
      wire.send(frame.takeBytes());
    } else {
      final body = [
        ...fields,
        ...check.bytes,
      ].map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
      wire.send(
        ascii.encode(
          '**\x18B$body\r\n${type == _zFinish || type == _zAck ? '' : '\x11'}',
        ),
      );
    }
  }

  void _sendPacket(List<int> data, int end) {
    final check = _ZChecksum(_crc32);
    final frame = BytesBuilder();
    for (final byte in data) {
      check.add(byte);
      _writeEscaped(frame, byte);
    }
    check.add(end);
    frame.add([_zdle, end]);
    for (final byte in check.bytes) {
      _writeEscaped(frame, byte);
    }
    if (end == _zEndAck) frame.addByte(0x11);
    wire.send(frame.takeBytes());
  }

  Future<void> _download() async {
    _ready();
    while (true) {
      final header = await _header();
      switch (header.type) {
        case _zRequest:
          _ready();
        case _zSetup:
          await _packet(header.crc32, 1024);
          _sendHeader(_zAck, 1);
        case _zFile:
          final (metadata, end) = await _packet(header.crc32, 8192);
          final separator = metadata.indexOf(0);
          final propertyEnd = metadata.indexOf(0, separator + 1);
          if (end != _zEndAck || separator <= 0 || propertyEnd == -1) {
            throw const FormatException('Invalid file offer');
          }
          final name = files!.safeName(
            utf8.decode(metadata.sublist(0, separator), allowMalformed: true),
          );
          final size = int.tryParse(
            ascii
                .decode(metadata.sublist(separator + 1, propertyEnd))
                .split(' ')
                .first,
          );
          if (size != null && (size < 0 || size > _zMaxPosition)) {
            throw const FormatException('Invalid file length');
          }
          file(name, size ?? 0);
          await receiveFile(name, (out) async {
            job._checkCancelled();
            _sendHeader(_zPosition, 0);
            while (true) {
              final frame = await _header();
              if (frame.position != job.bytes) {
                throw const FormatException('Invalid file position');
              }
              if (frame.type == _zEof) {
                if (size != null && size != job.bytes) {
                  throw const FormatException('Incomplete file');
                }
                break;
              }
              if (frame.type != _zData) {
                throw const FormatException('Missing file data');
              }
              var more = true;
              while (more) {
                final (data, marker) = await _packet(frame.crc32, 65536);
                if (job.bytes + data.length > (size ?? _zMaxPosition)) {
                  throw const FormatException('Invalid file length');
                }
                await out.writeFrom(data);
                progress(data.length);
                if (marker == _zMoreAck || marker == _zEndAck) {
                  _sendHeader(_zAck, job.bytes);
                }
                more = marker == _zMore || marker == _zMoreAck;
              }
            }
          });
          _ready();
        case _zFinish:
          _sendHeader(_zFinish);
          var seen = 0;
          while (seen < 2) {
            final byte = await wire.byte();
            _checkCan(byte);
            if (_flow(byte)) continue;
            if (byte != 0x4f) {
              throw const FormatException('Incomplete ZMODEM finish');
            }
            seen++;
          }
          return;
      }
    }
  }

  Future<void> _upload(List<XFile> selected) async {
    _crc32 = (first.position & 0x20000000) != 0;
    final window = first.position & 0xffff;
    final block = window == 0 ? 8192 : min(window, 8192);
    var skipped = false;
    for (final item in selected) {
      job._checkCancelled();
      final size = await item.length();
      if (size < 0 || size > _zMaxPosition) {
        throw const FormatException('Invalid file length');
      }
      final name = files!.safeName(item.name);
      file(name, size);
      _sendHeader(_zFile, 0x01000000, true);
      _sendPacket(utf8.encode('$name\x00$size 0 0 0\x00'), _zEndAck);
      var reply = await _header();
      while (reply.type == _zReady) {
        reply = await _header();
      }
      if (reply.type == _zSkip) {
        skipped = true;
        continue;
      }
      if (reply.type != _zPosition || reply.position != 0) {
        throw const FormatException('Invalid file request');
      }
      _sendHeader(_zData, 0, true);
      await for (final chunk in item.openRead(0, size)) {
        for (var offset = 0; offset < chunk.length; offset += block) {
          job._checkCancelled();
          final data = Uint8List.sublistView(
            chunk,
            offset,
            min(offset + block, chunk.length),
          );
          _sendPacket(data, _zMoreAck);
          final ack = await _header();
          if (ack.type != _zAck || ack.position != job.bytes + data.length) {
            throw const FormatException('Invalid file acknowledgement');
          }
          progress(data.length);
        }
      }
      if (job.bytes != size) throw const FormatException('File size changed');
      _sendPacket(const [], _zEnd);
      _sendHeader(_zEof, size);
      reply = await _header();
      if (reply.type != _zReady) {
        throw const FormatException('Missing final acknowledgement');
      }
    }
    _sendHeader(_zFinish);
    if ((await _header()).type != _zFinish) {
      throw const FormatException('Incomplete ZMODEM finish');
    }
    wire.send(ascii.encode('OO'));
    if (skipped) throw const _PeerStopped();
  }
}
