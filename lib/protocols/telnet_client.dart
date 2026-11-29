import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../workspace/telnet_profile.dart';

enum TelnetFailure { timeout, refused, unreachable, network }

class TelnetException implements Exception {
  const TelnetException(this.failure, [this.socketErrorCode]);
  final TelnetFailure failure;
  final int? socketErrorCode;

  @override
  String toString() => 'TelnetException($failure)';
}

/// RFC 854 Telnet client supporting NAWS, TTYPE, ECHO, and SGA negotiation.
class TelnetClient {
  TelnetClient._(
    this._socket,
    this._columns,
    this._rows, {
    required this.inputLineEnding,
    required this.outputLineEnding,
  }) {
    _sub = _socket.listen(
      _onData,
      onError: _onError,
      onDone: _onDone,
      cancelOnError: false,
    );
  }

  static const _iac = 255;
  static const _dont = 254;
  static const _do = 253;
  static const _wont = 252;
  static const _will = 251;
  static const _sb = 250;
  static const _se = 240;

  static const _optEcho = 1;
  static const _optSga = 3;
  static const _optTtype = 24;
  static const _optNaws = 31;

  static const _ttypeIs = 0;
  static const _ttypeSend = 1;

  final Socket _socket;
  final TelnetLineEnding inputLineEnding;
  final TelnetLineEnding outputLineEnding;
  final _stdout = StreamController<Uint8List>.broadcast();
  final _done = Completer<void>();
  late final StreamSubscription<Uint8List> _sub;

  int _columns;
  int _rows;
  bool _nawsEnabled = false;
  bool _closed = false;

  _ParseState _state = _ParseState.data;
  int _command = 0;
  final List<int> _subnegotiation = [];
  bool _pendingCr = false;

  Stream<Uint8List> get stdout => _stdout.stream;
  Future<void> get done => _done.future;
  bool get isClosed => _closed;

  static Future<TelnetClient> connect({
    required String host,
    required int port,
    TelnetLineEnding inputLineEnding = TelnetLineEnding.none,
    TelnetLineEnding outputLineEnding = TelnetLineEnding.none,
    int columns = 80,
    int rows = 24,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    try {
      final socket = await Socket.connect(host, port, timeout: timeout);
      try {
        socket.setOption(SocketOption.tcpNoDelay, true);
      } on SocketException {
        // Best effort on platforms that reject TCP_NODELAY.
      }
      return TelnetClient._(
        socket,
        columns,
        rows,
        inputLineEnding: inputLineEnding,
        outputLineEnding: outputLineEnding,
      );
    } on TimeoutException {
      throw const TelnetException(TelnetFailure.timeout);
    } on SocketException catch (e) {
      throw TelnetException(_classifySocket(e), e.osError?.errorCode);
    }
  }

  static TelnetFailure _classifySocket(SocketException e) {
    final code = e.osError?.errorCode;
    final msg = e.message.toLowerCase();
    if (code == 61 || code == 111 || msg.contains('refused')) {
      return TelnetFailure.refused;
    }
    if (code == 51 ||
        code == 64 ||
        code == 65 ||
        code == 101 ||
        code == 113 ||
        msg.contains('unreachable') ||
        msg.contains('failed host lookup')) {
      return TelnetFailure.unreachable;
    }
    return TelnetFailure.network;
  }

  void sendText(String text) {
    if (_closed || text.isEmpty) return;
    final normalized = _applyLineEnding(text, inputLineEnding);
    sendBytes(Uint8List.fromList(utf8.encode(normalized)));
  }

  void sendBytes(List<int> data) {
    if (_closed || data.isEmpty) return;
    final escaped = <int>[];
    for (final byte in data) {
      escaped.add(byte);
      if (byte == _iac) escaped.add(_iac);
    }
    try {
      _socket.add(escaped);
    } on StateError {
      // Socket already closed.
    }
  }

  void resize(int columns, int rows) {
    if (columns <= 0 || rows <= 0) return;
    _columns = columns;
    _rows = rows;
    if (_nawsEnabled && !_closed) {
      _sendNaws();
    }
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _sub.cancel();
    try {
      await _socket.close();
    } catch (_) {
      _socket.destroy();
    }
    if (!_stdout.isClosed) await _stdout.close();
    if (!_done.isCompleted) _done.complete();
  }

  void _onData(Uint8List chunk) {
    if (_closed) return;
    final out = <int>[];
    for (final b in chunk) {
      switch (_state) {
        case _ParseState.data:
          if (b == _iac) {
            _state = _ParseState.iac;
          } else {
            out.add(b);
          }
        case _ParseState.iac:
          switch (b) {
            case _iac:
              out.add(_iac);
              _state = _ParseState.data;
            case _do:
            case _dont:
            case _will:
            case _wont:
              _command = b;
              _state = _ParseState.option;
            case _sb:
              _subnegotiation.clear();
              _state = _ParseState.subnegotiation;
            default:
              // Ignore single-byte Telnet commands (NOP, GA, AYT, etc.).
              _state = _ParseState.data;
          }
        case _ParseState.option:
          _handleNegotiation(_command, b);
          _state = _ParseState.data;
        case _ParseState.subnegotiation:
          if (b == _iac) {
            _state = _ParseState.subnegotiationIac;
          } else {
            _subnegotiation.add(b);
          }
        case _ParseState.subnegotiationIac:
          if (b == _se) {
            _handleSubnegotiation(_subnegotiation);
            _subnegotiation.clear();
            _state = _ParseState.data;
          } else if (b == _iac) {
            _subnegotiation.add(_iac);
            _state = _ParseState.subnegotiation;
          } else {
            _subnegotiation.clear();
            _state = _ParseState.data;
          }
      }
    }
    if (out.isEmpty) return;
    final converted = _convertOutputBytes(out);
    if (converted.isNotEmpty && !_stdout.isClosed) {
      _stdout.add(Uint8List.fromList(converted));
    }
  }

  void _handleNegotiation(int cmd, int opt) {
    switch (cmd) {
      case _do:
        if (opt == _optNaws) {
          _writeRaw([_iac, _will, _optNaws]);
          _nawsEnabled = true;
          _sendNaws();
        } else if (opt == _optTtype || opt == _optSga) {
          _writeRaw([_iac, _will, opt]);
        } else {
          _writeRaw([_iac, _wont, opt]);
        }
      case _will:
        if (opt == _optEcho || opt == _optSga) {
          _writeRaw([_iac, _do, opt]);
        } else {
          _writeRaw([_iac, _dont, opt]);
        }
      case _dont:
        if (opt == _optNaws) _nawsEnabled = false;
        _writeRaw([_iac, _wont, opt]);
      case _wont:
        _writeRaw([_iac, _dont, opt]);
    }
  }

  void _handleSubnegotiation(List<int> payload) {
    if (payload.length >= 2 &&
        payload[0] == _optTtype &&
        payload[1] == _ttypeSend) {
      final term = ascii.encode('xterm-256color');
      _writeRaw([_iac, _sb, _optTtype, _ttypeIs, ...term, _iac, _se]);
    }
  }

  void _sendNaws() {
    final w = _columns.clamp(1, 0xFFFF);
    final h = _rows.clamp(1, 0xFFFF);
    final packet = <int>[_iac, _sb, _optNaws];
    for (final byte in [(w >> 8) & 0xFF, w & 0xFF, (h >> 8) & 0xFF, h & 0xFF]) {
      packet.add(byte);
      if (byte == _iac) packet.add(_iac);
    }
    packet
      ..add(_iac)
      ..add(_se);
    _writeRaw(packet);
  }

  void _writeRaw(List<int> bytes) {
    if (_closed) return;
    try {
      _socket.add(bytes);
    } on StateError {
      // Socket closed concurrently.
    }
  }

  List<int> _convertOutputBytes(List<int> bytes) {
    if (outputLineEnding == TelnetLineEnding.none) return bytes;
    final replacement = switch (outputLineEnding) {
      TelnetLineEnding.lf => const [0x0A],
      TelnetLineEnding.cr => const [0x0D],
      TelnetLineEnding.crlf => const [0x0D, 0x0A],
      TelnetLineEnding.none => const <int>[],
    };
    final result = <int>[];
    for (final b in bytes) {
      if (_pendingCr) {
        _pendingCr = false;
        if (b == 0x0A) {
          result.addAll(replacement);
          continue;
        }
        result.addAll(replacement);
      }
      if (b == 0x0D) {
        _pendingCr = true;
      } else if (b == 0x0A) {
        result.addAll(replacement);
      } else {
        result.add(b);
      }
    }
    return result;
  }

  static String _applyLineEnding(String text, TelnetLineEnding ending) {
    if (ending == TelnetLineEnding.none) return text;
    final target = switch (ending) {
      TelnetLineEnding.lf => '\n',
      TelnetLineEnding.cr => '\r',
      TelnetLineEnding.crlf => '\r\n',
      TelnetLineEnding.none => '\n',
    };
    return text
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll('\n', target);
  }

  void _onError(Object _) {
    _finish();
  }

  void _onDone() {
    _finish();
  }

  void _finish() {
    if (_closed) return;
    _closed = true;
    if (!_stdout.isClosed) _stdout.close();
    if (!_done.isCompleted) _done.complete();
  }
}

enum _ParseState { data, iac, option, subnegotiation, subnegotiationIac }
