import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:characters/characters.dart';

import '../l10n/generated/app_localizations.dart';
import 'ble_client.dart';

const microConServiceUuid = 'b7e70001-b5a3-f393-e0a9-e50e24dcca9e';
const microConCommandUuid = 'b7e70002-b5a3-f393-e0a9-e50e24dcca9e';
const microConStatusUuid = 'b7e70003-b5a3-f393-e0a9-e50e24dcca9e';

const _baudMin = 1200;
const _baudMax = 921600;
const _assumedBaud = 9600;
const _gattTimeout = Duration(seconds: 5);
const _responseTimeout = Duration(seconds: 5);
const _maxStatusBufferBytes = 4096;
const _mcCommand = '/mc';

class MicroConSession {
  const MicroConSession({
    required this.id,
    required this.deviceName,
    required this.deviceAddress,
    required this.connected,
    required this.link,
  });

  final String id;
  final String? deviceName;
  final String? deviceAddress;
  final bool connected;
  final BleConnection? link;

  String get label => deviceName ?? deviceAddress ?? id;
}

class MicroConInputPart {
  const MicroConInputPart({required this.text, required this.isEcho});

  final String text;
  final bool isEcho;
}

class MicroConInputResult {
  const MicroConInputResult({required this.commands, required this.parts});

  final List<String> commands;
  // Ordered local display and device-forward operations for one input chunk.
  final List<MicroConInputPart> parts;

  String get echo =>
      parts.where((part) => part.isEcho).map((part) => part.text).join();

  String? get text {
    final forward = parts
        .where((part) => !part.isEcho)
        .map((part) => part.text)
        .join();
    return forward.isEmpty ? null : forward;
  }
}

/// Terminal screen is a raw VT stream, so locally displayed output needs CRLF.
String microConCrlf(String text) {
  final out = StringBuffer();
  for (var i = 0; i < text.length; i++) {
    final char = text.codeUnitAt(i);
    if (char == 0x0d) {
      out.writeCharCode(0x0d);
      if (i + 1 < text.length && text.codeUnitAt(i + 1) == 0x0a) {
        i++;
        out.writeCharCode(0x0a);
      }
    } else if (char == 0x0a) {
      out.write('\r\n');
    } else {
      out.writeCharCode(char);
    }
  }
  return out.toString();
}

/// Holds back any terminal line that could still become a `/mc` command so the
/// device never sees it; unrelated lines erase their local echo and replay.
class MicroConLineInterceptor {
  final List<int> _held = [];
  bool _swallowLf = false;
  bool _atLineStart = true;

  MicroConInputResult feed(String data) {
    final executed = <String>[];
    final rawParts = <_FeedPart>[];

    void appendByte(bool isEcho, int byte) {
      if (rawParts.isNotEmpty && rawParts.last.isEcho == isEcho) {
        rawParts.last.bytes.add(byte);
      } else {
        rawParts.add(_FeedPart(isEcho: isEcho, bytes: [byte]));
      }
    }

    void appendBytes(bool isEcho, List<int> bytes) {
      if (bytes.isEmpty) return;
      if (rawParts.isNotEmpty && rawParts.last.isEcho == isEcho) {
        rawParts.last.bytes.addAll(bytes);
      } else {
        rawParts.add(_FeedPart(isEcho: isEcho, bytes: List.of(bytes)));
      }
    }

    void addErase(int count) {
      for (var i = 0; i < count; i++) {
        appendByte(true, 0x08);
        appendByte(true, 0x20);
        appendByte(true, 0x08);
      }
    }

    for (final byte in utf8.encode(data)) {
      if (_swallowLf) {
        _swallowLf = false;
        if (byte == 0x0a) continue;
      }
      if (_held.isEmpty) {
        if (byte == 0x2f && _atLineStart) {
          _held.add(byte);
          _atLineStart = false;
          appendByte(true, byte);
        } else {
          appendByte(false, byte);
          if (byte == 0x0d || byte == 0x0a || _resetsLine(byte)) {
            _atLineStart = true;
          } else if (byte != 0x7f && byte != 0x08) {
            _atLineStart = false;
          }
        }
        continue;
      }
      if (byte == 0x0d || byte == 0x0a) {
        final line = utf8.decode(_held, allowMalformed: true);
        if (line == _mcCommand || line.startsWith('$_mcCommand ')) {
          appendByte(true, 0x0d);
          appendByte(true, 0x0a);
          executed.add(line);
          _swallowLf = byte == 0x0d;
        } else {
          addErase(_heldWidth());
          appendBytes(false, _held);
          appendByte(false, byte);
        }
        _held.clear();
        _atLineStart = true;
        continue;
      }
      if (byte == 0x7f || byte == 0x08) {
        if (_held.isNotEmpty) {
          addErase(_removeLastHeld());
          if (_held.isEmpty) _atLineStart = true;
        }
        continue;
      }
      if (byte < 0x20) {
        addErase(_heldWidth());
        appendBytes(false, _held);
        appendByte(false, byte);
        _held.clear();
        _atLineStart = _resetsLine(byte);
        continue;
      }
      _held.add(byte);
      appendByte(true, byte);
    }
    return MicroConInputResult(
      commands: executed,
      parts: [
        for (final part in rawParts)
          MicroConInputPart(
            text: utf8.decode(part.bytes, allowMalformed: true),
            isEcho: part.isEcho,
          ),
      ],
    );
  }

  // Tracks line position for input forwarded while the helper is disabled so
  // enabling mid-line cannot mistake a later slash for a line-start command.
  void track(String data) {
    for (final byte in utf8.encode(data)) {
      if (byte == 0x0d || byte == 0x0a || _resetsLine(byte)) {
        _atLineStart = true;
      } else if (byte != 0x7f && byte != 0x08) {
        _atLineStart = false;
      }
    }
  }

  ({String echo, String text}) drain() {
    final echo = _held.isEmpty ? '' : '\x08 \x08' * _heldWidth();
    final text = _held.isEmpty ? '' : utf8.decode(_held, allowMalformed: true);
    _held.clear();
    _swallowLf = false;
    return (echo: echo, text: text);
  }

  // Ctrl-C and Ctrl-U discard the current shell line.
  static bool _resetsLine(int byte) => byte == 0x03 || byte == 0x15;

  int _heldWidth() => _textWidth(utf8.decode(_held, allowMalformed: true));

  int _removeLastHeld() {
    final text = utf8.decode(_held, allowMalformed: true);
    if (text.isEmpty) return 0;
    final last = text.characters.last;
    final width = _textWidth(last);
    final byteLength = utf8.encode(last).length;
    if (byteLength > 0 && byteLength <= _held.length) {
      _held.removeRange(_held.length - byteLength, _held.length);
    } else {
      _held.removeLast();
    }
    return width;
  }

  static int _textWidth(String text) {
    var width = 0;
    for (final cluster in text.characters) {
      width += _clusterWidth(cluster);
    }
    return width;
  }

  static int _clusterWidth(String cluster) {
    var width = 0;
    for (final rune in cluster.runes) {
      if (_isZeroWidth(rune)) continue;
      if (_isWide(rune)) return 2;
      width = 1;
    }
    return width;
  }

  static bool _isZeroWidth(int rune) =>
      (rune >= 0x0300 && rune <= 0x036f) ||
      (rune >= 0x1ab0 && rune <= 0x1aff) ||
      (rune >= 0x1dc0 && rune <= 0x1dff) ||
      (rune >= 0x200b && rune <= 0x200f) ||
      (rune >= 0x202a && rune <= 0x202e) ||
      (rune >= 0x2060 && rune <= 0x206f) ||
      (rune >= 0x20d0 && rune <= 0x20ff) ||
      (rune >= 0xfe00 && rune <= 0xfe0f) ||
      (rune >= 0xfe20 && rune <= 0xfe2f) ||
      (rune >= 0x1f3fb && rune <= 0x1f3ff) ||
      (rune >= 0xe0100 && rune <= 0xe01ef);

  static bool _isWide(int rune) =>
      (rune >= 0x1100 && rune <= 0x115f) ||
      rune == 0x2329 ||
      rune == 0x232a ||
      (rune >= 0x2e80 && rune <= 0xa4cf && rune != 0x303f) ||
      (rune >= 0xac00 && rune <= 0xd7a3) ||
      (rune >= 0xf900 && rune <= 0xfaff) ||
      (rune >= 0xfe10 && rune <= 0xfe19) ||
      (rune >= 0xfe30 && rune <= 0xfe6f) ||
      (rune >= 0xff00 && rune <= 0xff60) ||
      (rune >= 0xffe0 && rune <= 0xffe6) ||
      (rune >= 0x1f300 && rune <= 0x1faff) ||
      (rune >= 0x20000 && rune <= 0x3fffd);
}

class _FeedPart {
  _FeedPart({required this.isEcho, required this.bytes});

  final bool isEcho;
  final List<int> bytes;
}

class MicroConException implements Exception {
  const MicroConException(this.message);

  final String message;

  @override
  String toString() => message;
}

class _PendingWait {
  _PendingWait({
    required this.generation,
    required this.sessionId,
    required this.commandId,
    required this.ackIdOnly,
    required this.wantedBaud,
  });

  final int generation;
  final String sessionId;
  final int commandId;
  final bool ackIdOnly;
  final int? wantedBaud;
  final completer = Completer<Map<String, dynamic>>();
}

class _CommandCancelled implements Exception {
  const _CommandCancelled();
}

class _ActiveCommand {
  _ActiveCommand({
    required this.terminalId,
    required this.sessionId,
    this.usesStatusStream = false,
  });

  final String? terminalId;
  final String sessionId;
  // Baud/reboot need status notifications; a plain status read does not.
  final bool usesStatusStream;
  final Completer<void> _cancel = Completer<void>();

  bool get isCancelled => _cancel.isCompleted;
  Future<void> get cancelled => _cancel.future;

  void cancel() {
    if (!_cancel.isCompleted) _cancel.complete();
  }
}

class _StatusNode {
  const _StatusNode(this.link, this.subscription);

  final BleConnection link;
  final StreamSubscription<Uint8List> subscription;
}

/// Fused MicroCon Helper host and plugin runtime for the mobile app's inline
/// (terminal `/mc`) mode.
class MicroConHelper {
  MicroConHelper({required this.sessions, required this.strings});

  final List<MicroConSession> Function() sessions;
  final AppLocalizations Function() strings;

  // Runtime-only per-terminal toggle; connection profiles and sync never see it.
  final Set<String> _enabled = {};
  final Map<String, MicroConLineInterceptor> _interceptors = {};
  final Map<String, _StatusNode> _statusNodes = {};
  final Map<String, Future<void>> _statusTeardowns = {};
  final Map<String, List<int>> _statusBuffers = {};
  _PendingWait? _pendingWait;
  _ActiveCommand? _activeCommand;
  int _waitGeneration = 0;
  int _nextCommandId = 0;
  bool _busy = false;
  bool _disposed = false;

  bool isEnabled(String terminalId) => _enabled.contains(terminalId);

  void _cancelActiveCommand({
    String? terminalId,
    String? sessionId,
    bool all = false,
  }) {
    final active = _activeCommand;
    if (active == null) return;
    if (all ||
        (sessionId != null && active.sessionId == sessionId) ||
        (terminalId != null &&
            (active.terminalId == terminalId ||
                active.sessionId == terminalId))) {
      active.cancel();
    }
  }

  MicroConInputResult toggle(String terminalId) {
    if (_enabled.remove(terminalId)) {
      final ({String echo, String text}) pending =
          _interceptors[terminalId]?.drain() ?? (echo: '', text: '');
      _cancelActiveCommand(terminalId: terminalId);
      if (_enabled.isEmpty) {
        _cancelActiveCommand(all: true);
        _releaseAllStatusNodes();
      } else {
        unawaited(_dropStatusNode(terminalId));
      }
      return MicroConInputResult(
        commands: const [],
        parts: [
          if (pending.echo.isNotEmpty)
            MicroConInputPart(text: pending.echo, isEcho: true),
          if (pending.text.isNotEmpty)
            MicroConInputPart(text: pending.text, isEcho: false),
        ],
      );
    }
    _enabled.add(terminalId);
    return const MicroConInputResult(commands: [], parts: []);
  }

  void trackInput(String terminalId, String data) {
    (_interceptors[terminalId] ??= MicroConLineInterceptor()).track(data);
  }

  void clearInput(String terminalId) {
    _interceptors.remove(terminalId);
  }

  void removeTerminal(String terminalId) {
    _enabled.remove(terminalId);
    _interceptors.remove(terminalId);
    if (_enabled.isEmpty) {
      _cancelActiveCommand(all: true);
    } else {
      _cancelActiveCommand(terminalId: terminalId);
    }
    unawaited(_dropStatusNode(terminalId));
    if (_enabled.isEmpty) _releaseAllStatusNodes();
  }

  void onLinkClosed(String terminalId) {
    _cancelActiveCommand(sessionId: terminalId);
    unawaited(_dropStatusNode(terminalId));
  }

  void dispose() {
    _disposed = true;
    _enabled.clear();
    _interceptors.clear();
    _cancelActiveCommand(all: true);
    _releaseAllStatusNodes();
  }

  MicroConInputResult interceptInput(String terminalId, String data) =>
      (_interceptors[terminalId] ??= MicroConLineInterceptor()).feed(data);

  Future<String> runCommand(String line, {String? terminalId}) async {
    try {
      return await _runCommand(line, terminalId);
    } catch (error) {
      try {
        return _describeError(error);
      } catch (_) {
        // The localization provider can fail independently of the command.
        return '';
      }
    }
  }

  Future<String> _runCommand(String line, String? terminalId) async {
    final args = line
        .trim()
        .split(RegExp(r'\s+'))
        .where((arg) => arg.isNotEmpty)
        .toList();
    final command = args.length > 1 ? args[1] : null;
    final s = strings();
    switch (command) {
      case null:
      case 'help':
      case 'h':
        return s.mcHelp(s.microconHelper);
      case 'status':
      case 's':
        return _mcStatus(terminalId);
      case 'baud':
      case 'b':
        return _mcBaud(terminalId, args.length > 2 ? args[2] : null);
      case 'reboot':
      case 'r':
        return _mcReboot(terminalId);
      default:
        throw MicroConException(s.mcUnknown(command));
    }
  }

  MicroConSession? _pickSession(String? terminalId) {
    final available = sessions();
    if (available.isEmpty) return null;
    if (terminalId != null && terminalId.isNotEmpty) {
      for (final session in available) {
        if (session.id == terminalId) return session;
      }
      // A stale terminal id must not silently retarget another device:
      // baud changes and restarts are destructive on the wrong link.
      return null;
    }
    for (final session in available) {
      if (session.connected) return session;
    }
    return available.first;
  }

  Future<String> _readStatus(MicroConSession session) async {
    final link = session.link;
    if (link == null) throw const BleException(BleFailure.disconnected);
    final bytes = await link.readCharacteristic(
      microConServiceUuid,
      microConStatusUuid,
      timeout: _gattTimeout,
    );
    try {
      return utf8.decode(bytes);
    } on FormatException {
      throw MicroConException(strings().mcStatusBadFrame);
    }
  }

  Future<String> _mcStatus(String? terminalId) async {
    final s = strings();
    if (_busy) throw MicroConException(s.mcBusy);
    _busy = true;
    _ActiveCommand? active;
    try {
      final session = _pickSession(terminalId);
      if (session == null) {
        throw MicroConException(s.mcNoSession);
      }
      final link = session.link;
      if (link == null) throw const BleException(BleFailure.disconnected);
      active = _ActiveCommand(terminalId: terminalId, sessionId: session.id);
      _activeCommand = active;
      final raw = await _raceCancel(_readStatus(session), active);
      final Object? decoded;
      try {
        decoded = jsonDecode(raw.trim());
      } catch (_) {
        throw MicroConException(s.mcStatusBadFrame);
      }
      final parts = <String>[];
      if (decoded is Map<String, dynamic>) {
        final baud = decoded['baud'];
        if (baud is num) parts.add(s.mcDetailCurrent(_fmtNumber(baud)));
        final battery = decoded['batteryPercent'];
        if (battery is num) parts.add(s.mcDetailBattery(_fmtNumber(battery)));
        if (decoded['tempValid'] == true) {
          final temp = decoded['tempC'];
          if (temp is num) parts.add(s.mcDetailTemp(_fmtNumber(temp)));
        }
      }
      if (parts.isEmpty) parts.add(jsonEncode(decoded));
      parts.add(s.mcDetailMtu('${link.effectiveMtu}'));
      return parts.join(s.mcDetailJoiner);
    } finally {
      if (active != null && identical(_activeCommand, active)) {
        _activeCommand = null;
      }
      _busy = false;
    }
  }

  ({BleConnection link, Uint8List frame}) _commandFrame(
    MicroConSession session,
    Map<String, Object?> command,
  ) {
    final link = session.link;
    if (link == null) throw const BleException(BleFailure.disconnected);
    final frame = Uint8List.fromList(utf8.encode('${jsonEncode(command)}\n'));
    if (frame.length > link.maxWritePayload) {
      final s = strings();
      throw MicroConException(
        s.mcFrameTooLarge('${frame.length}', '${link.maxWritePayload}'),
      );
    }
    return (link: link, frame: frame);
  }

  Future<T> _raceCancel<T>(Future<T> future, _ActiveCommand command) {
    if (command.isCancelled) {
      unawaited(
        future.then<void>((_) {}, onError: (Object _, StackTrace _) {}),
      );
      return Future<T>.error(const _CommandCancelled());
    }
    final completer = Completer<T>();
    unawaited(
      future.then<void>(
        (value) {
          if (!completer.isCompleted) completer.complete(value);
        },
        onError: (Object error, StackTrace stack) {
          if (!completer.isCompleted) completer.completeError(error, stack);
        },
      ),
    );
    unawaited(
      command.cancelled.then((_) {
        if (!completer.isCompleted) {
          completer.completeError(const _CommandCancelled());
        }
      }),
    );
    return completer.future;
  }

  Future<String> _mcBaud(String? terminalId, String? rate) async {
    final s = strings();
    if (_busy) throw MicroConException(s.mcBusy);
    _busy = true;
    _ActiveCommand? active;
    try {
      final parsed = rate != null && RegExp(r'^[+-]?\d+$').hasMatch(rate)
          ? int.tryParse(rate)
          : null;
      if (parsed == null) throw MicroConException(s.mcBaudUsage);
      if (parsed < _baudMin || parsed > _baudMax) {
        throw MicroConException(s.mcOutOfRange('$_baudMin', '$_baudMax'));
      }
      final session = _pickSession(terminalId);
      if (session == null) {
        throw MicroConException(s.mcNoSession);
      }
      final command = _ActiveCommand(
        terminalId: terminalId,
        sessionId: session.id,
        usesStatusStream: true,
      );
      active = command;
      _activeCommand = command;
      await _raceCancel(_ensureStatusSubscription(session, command), command);
      var expected = _assumedBaud;
      try {
        final raw = await _raceCancel(_readStatus(session), command);
        final decoded = jsonDecode(raw.trim());
        if (decoded is Map<String, dynamic>) {
          final baud = decoded['baud'];
          if (baud is int) expected = baud;
        }
      } on _CommandCancelled {
        rethrow;
      } catch (_) {
        // Keep the documented default when the status read is unavailable.
      }
      if (command.isCancelled) throw const _CommandCancelled();
      final commandId = ++_nextCommandId;
      final payload = _commandFrame(session, {
        'proto': 1,
        'type': 'set_baud',
        'id': commandId,
        'baud': parsed,
        'expectedBaud': expected,
      });
      if (command.isCancelled) throw const _CommandCancelled();
      final wait = _armStatusWait(
        sessionId: session.id,
        commandId: commandId,
        ackIdOnly: false,
        wantedBaud: parsed,
      );
      try {
        await _raceCancel(
          payload.link.writeCharacteristic(
            microConServiceUuid,
            microConCommandUuid,
            payload.frame,
            withoutResponse: false,
            timeout: _gattTimeout,
            isCancelled: () => command.isCancelled,
          ),
          command,
        );
      } catch (_) {
        _clearStatusWait(wait, session.id);
        rethrow;
      }
      final response = await _concludeStatusWait(wait, session.id, command);
      if (response['ok'] == false) {
        throw MicroConException(jsonEncode(response));
      }
      return strings().mcBaudOk('$parsed', session.label);
    } finally {
      if (active != null && identical(_activeCommand, active)) {
        _activeCommand = null;
      }
      _busy = false;
    }
  }

  Future<String> _mcReboot(String? terminalId) async {
    final s = strings();
    if (_busy) throw MicroConException(s.mcBusy);
    _busy = true;
    _ActiveCommand? active;
    try {
      final session = _pickSession(terminalId);
      if (session == null) {
        throw MicroConException(s.mcNoSession);
      }
      final command = _ActiveCommand(
        terminalId: terminalId,
        sessionId: session.id,
        usesStatusStream: true,
      );
      active = command;
      _activeCommand = command;
      await _raceCancel(_ensureStatusSubscription(session, command), command);
      final commandId = ++_nextCommandId;
      final payload = _commandFrame(session, {
        'proto': 1,
        'type': 'restart',
        'id': commandId,
        'confirm': 'restart',
      });
      if (command.isCancelled) throw const _CommandCancelled();
      final wait = _armStatusWait(
        sessionId: session.id,
        commandId: commandId,
        ackIdOnly: true,
      );
      try {
        await _raceCancel(
          payload.link.writeCharacteristic(
            microConServiceUuid,
            microConCommandUuid,
            payload.frame,
            withoutResponse: false,
            timeout: _gattTimeout,
            isCancelled: () => command.isCancelled,
          ),
          command,
        );
      } catch (_) {
        _clearStatusWait(wait, session.id);
        rethrow;
      }
      final response = await _concludeStatusWait(wait, session.id, command);
      if (response['ok'] != true) {
        throw MicroConException(jsonEncode(response));
      }
      return strings().mcRestartDone;
    } finally {
      if (active != null && identical(_activeCommand, active)) {
        _activeCommand = null;
      }
      _busy = false;
    }
  }

  Future<void> _ensureStatusSubscription(
    MicroConSession session,
    _ActiveCommand command,
  ) async {
    final link = session.link;
    if (link == null) throw const BleException(BleFailure.disconnected);
    if (_disposed || link.notificationStateTainted) {
      throw const BleException(BleFailure.disconnected);
    }
    if (command.isCancelled) throw const _CommandCancelled();
    final existing = _statusNodes[session.id];
    if (existing != null) {
      if (identical(existing.link, link)) return;
      await _dropStatusNode(session.id);
    } else {
      final pending = _statusTeardowns[session.id];
      if (pending != null) {
        try {
          await pending;
        } catch (_) {}
      }
    }
    if (_disposed) throw const BleException(BleFailure.disconnected);
    if (command.isCancelled) throw const _CommandCancelled();
    _StatusNode? created;
    final subscription = link
        .characteristicValues(microConServiceUuid, microConStatusUuid)
        .listen(
          (bytes) => _handleStatusBytes(session.id, bytes),
          onError: (Object _, StackTrace _) {
            final node = created;
            if (node != null) {
              unawaited(_dropStatusNodeIfCurrent(session.id, node));
            }
          },
          onDone: () {
            final node = created;
            if (node != null) {
              unawaited(_dropStatusNodeIfCurrent(session.id, node));
            }
          },
        );
    final node = _StatusNode(link, subscription);
    created = node;
    _statusNodes[session.id] = node;
    try {
      await link.subscribeCharacteristic(
        microConServiceUuid,
        microConStatusUuid,
        timeout: _gattTimeout,
      );
    } catch (_) {
      await _dropStatusNodeIfCurrent(session.id, node);
      rethrow;
    }
    if (_disposed || !identical(_statusNodes[session.id], node)) {
      if (identical(_statusNodes[session.id], node)) {
        await _dropStatusNode(session.id);
      } else {
        await subscription.cancel();
        final pending = _statusTeardowns[session.id];
        if (pending != null) {
          try {
            await pending;
          } catch (_) {}
        }
      }
    }
  }

  Future<void> _dropStatusNodeIfCurrent(
    String sessionId,
    _StatusNode node,
  ) async {
    if (!identical(_statusNodes[sessionId], node)) return;
    // Only commands depending on status notifications must abort here; a
    // plain status read can still complete after the stale stream is dropped.
    final active = _activeCommand;
    if (active != null &&
        active.sessionId == sessionId &&
        active.usesStatusStream) {
      _cancelActiveCommand(sessionId: sessionId);
    }
    await _dropStatusNode(sessionId);
  }

  Future<void> _dropStatusNode(String sessionId) {
    _statusBuffers.remove(sessionId);
    final node = _statusNodes.remove(sessionId);
    final previous = _statusTeardowns[sessionId];
    if (node == null) return previous ?? Future<void>.value();
    late final Future<void> teardown;
    teardown = () async {
      try {
        if (previous != null) {
          try {
            await previous;
          } catch (_) {}
        }
        await node.subscription.cancel();
        await node.link.unsubscribeCharacteristic(
          microConServiceUuid,
          microConStatusUuid,
          timeout: _gattTimeout,
        );
      } finally {
        if (identical(_statusTeardowns[sessionId], teardown)) {
          _statusTeardowns.remove(sessionId);
        }
      }
    }();
    _statusTeardowns[sessionId] = teardown;
    return teardown;
  }

  void _releaseAllStatusNodes() {
    _pendingWait = null;
    _statusBuffers.clear();
    for (final sessionId in _statusNodes.keys.toList()) {
      unawaited(_dropStatusNode(sessionId));
    }
  }

  _PendingWait _armStatusWait({
    required String sessionId,
    required int commandId,
    required bool ackIdOnly,
    int? wantedBaud,
  }) {
    final generation = ++_waitGeneration;
    final wait = _PendingWait(
      generation: generation,
      sessionId: sessionId,
      commandId: commandId,
      ackIdOnly: ackIdOnly,
      wantedBaud: wantedBaud,
    );
    _statusBuffers.remove(sessionId);
    _pendingWait = wait;
    return wait;
  }

  void _clearStatusWait(_PendingWait wait, String sessionId) {
    if (_pendingWait?.generation == wait.generation) _pendingWait = null;
    _statusBuffers.remove(sessionId);
  }

  Future<Map<String, dynamic>> _concludeStatusWait(
    _PendingWait wait,
    String sessionId,
    _ActiveCommand command,
  ) async {
    try {
      final response = await _raceCancel(
        wait.completer.future,
        command,
      ).timeout(_responseTimeout);
      _clearStatusWait(wait, sessionId);
      return response;
    } on _CommandCancelled {
      _clearStatusWait(wait, sessionId);
      rethrow;
    } on TimeoutException {
      _clearStatusWait(wait, sessionId);
      // A route can be torn down while the bookkeeping still lists the
      // session, so drop it and let the next command re-subscribe.
      unawaited(_dropStatusNode(sessionId));
      throw MicroConException(strings().mcResponseTimeout);
    }
  }

  void _handleStatusBytes(String sessionId, Uint8List bytes) {
    final wait = _pendingWait;
    if (wait == null || wait.sessionId != sessionId) return;
    final buffer = _statusBuffers.putIfAbsent(sessionId, () => <int>[]);
    buffer.addAll(bytes);
    var consumed = 0;
    for (var i = 0; i < buffer.length; i++) {
      if (buffer[i] != 0x0a) continue;
      final lineBytes = buffer.sublist(consumed, i);
      consumed = i + 1;
      _handleStatusLine(sessionId, lineBytes);
    }
    if (consumed > 0) buffer.removeRange(0, consumed);
    if (buffer.length > _maxStatusBufferBytes) {
      // Complete lines were already consumed above; the leftover never
      // became a frame, so drop it instead of growing without bound.
      buffer.clear();
      return;
    }
    if (buffer.isEmpty) return;
    // Some devices omit the trailing LF on a complete frame; consume a
    // parseable tail immediately while keeping partial frames buffered.
    final String tail;
    try {
      tail = utf8.decode(buffer);
    } catch (_) {
      return;
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(tail.trim());
    } catch (_) {
      return;
    }
    buffer.clear();
    _handleStatusMessage(sessionId, decoded);
  }

  void _handleStatusLine(String sessionId, List<int> lineBytes) {
    final String line;
    try {
      line = utf8.decode(lineBytes);
    } catch (_) {
      return;
    }
    final trimmed = line.trim();
    if (trimmed.isEmpty) return;
    final Object? decoded;
    try {
      decoded = jsonDecode(trimmed);
    } catch (_) {
      return;
    }
    _handleStatusMessage(sessionId, decoded);
  }

  void _handleStatusMessage(String sessionId, Object? decoded) {
    if (decoded is! Map<String, dynamic>) return;
    final wait = _pendingWait;
    if (wait == null || wait.sessionId != sessionId) return;
    final id = decoded['id'];
    final idMatches = id is int && id == wait.commandId;
    var baudMatches = false;
    if (!wait.ackIdOnly && decoded['type'] == 'status') {
      final baud = decoded['baud'];
      final wanted = wait.wantedBaud;
      baudMatches = baud is int && wanted != null && baud == wanted;
    }
    if (!idMatches && !baudMatches) return;
    if (!wait.completer.isCompleted) wait.completer.complete(decoded);
  }

  String _describeError(Object error) {
    final s = strings();
    if (error is _CommandCancelled) return s.mcResponseTimeout;
    if (error is MicroConException) return error.message;
    if (error is TimeoutException) return s.mcResponseTimeout;
    if (error is BleException) {
      final message = switch (error.failure) {
        BleFailure.permissionDenied => s.blePermissionDenied,
        BleFailure.bluetoothOff => s.bleBluetoothOff,
        BleFailure.unsupported => s.bleBluetoothUnsupported,
        BleFailure.scanFailed => s.bleScanFailed,
        BleFailure.deviceNotFound => s.bleNotFound,
        BleFailure.connectFailed => s.bleConnectFailed,
        BleFailure.serviceInvalid => s.bleServiceInvalid,
        BleFailure.inspectFailed => s.bleServiceInspectFailed,
        BleFailure.writeFailed || BleFailure.disconnected => s.bleDisconnected,
        BleFailure.deviceIdMismatch => s.bleDeviceMismatch,
      };
      return s.mcFailed(message);
    }
    return s.mcFailed(s.bleConnectFailed);
  }

  static String _fmtNumber(num value) {
    if (value is int) return value.toString();
    if (value is double &&
        value.isFinite &&
        value == value.truncateToDouble() &&
        value.abs() < 1e15) {
      return value.toInt().toString();
    }
    return value.toString();
  }
}
