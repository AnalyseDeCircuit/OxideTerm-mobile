import 'dart:async';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:xterm/xterm.dart';

import 'highlight.dart' show maxHighlightPattern;
import 'logical_line.dart';
import 'native_regex.dart';

enum FindProblem { invalid, matchesEmpty, tooLong }

typedef _FindQuery = ({String text, bool caseSensitive, bool regex});
typedef _Segment = ({BufferLine row, int start, int end});
typedef _Hit = ({TerminalLogicalLine line, List<_Segment> segments});

/// Owns a live, in-memory find operation for one terminal view.
class TerminalFind extends ChangeNotifier {
  TerminalFind(this.terminal, {required this.reveal}) {
    terminal.addListener(_outputChanged);
  }

  final Terminal terminal;
  final ValueChanged<BufferLine> reveal;
  _FindQuery _query = (text: '', caseSensitive: true, regex: false);
  Timer? _timer;
  bool _running = false, _queued = false, _disposed = false;
  int _generation = 0;
  Buffer? _lastBuffer;
  int? _lastWidth;

  var _hits = <_Hit>[];
  var _byRow = <BufferLine, List<(int, _Segment)>>{};
  int _active = -1;
  FindProblem? problem;
  bool waiting = false, partial = false;
  int get current => _active + 1;
  int get count => _hits.length;
  bool get hasQuery => _query.text.isNotEmpty;

  void setQuery(
    String text, {
    required bool caseSensitive,
    required bool regex,
  }) {
    final next = (text: text, caseSensitive: caseSensitive, regex: regex);
    if (_query == next) return;
    _query = next;
    _generation++;
    _timer?.cancel();
    _timer = null;
    _hits = [];
    _byRow = {};
    _active = -1;
    partial = false;
    problem = text.runes.length > maxHighlightPattern
        ? FindProblem.tooLong
        : null;
    waiting = hasQuery && problem == null;
    if (waiting) _schedule();
    notifyListeners();
  }

  void _outputChanged() {
    if (hasQuery && problem == null) {
      _schedule(const Duration(milliseconds: 320));
    }
  }

  void _schedule([Duration delay = const Duration(milliseconds: 130)]) {
    _timer ??= Timer(delay, () {
      _timer = null;
      if (!hasQuery || problem != null) return;
      if (_running) {
        _queued = true;
      } else {
        unawaited(_refresh());
      }
    });
  }

  Future<void> _refresh() async {
    final generation = _generation, query = _query;
    final buffer = terminal.buffer, width = buffer.viewWidth;
    final previousBuffer = _lastBuffer;
    _lastBuffer = buffer;
    _lastWidth = width;
    bool usable() =>
        !_disposed &&
        generation == _generation &&
        identical(buffer, terminal.buffer) &&
        width == buffer.viewWidth;
    _running = true;
    try {
      final source = buffer.lines;
      final candidates = <TerminalLogicalLine>[];
      for (var start = 0; start < source.length;) {
        var end = start + 1;
        while (end < source.length && source[end].isWrapped) {
          end++;
        }
        candidates.add(TerminalLogicalLine(buffer, start, end));
        start = end;
      }
      final lines = <String>[];
      final references = <TerminalLogicalLine>[];
      var omittedLine = false;
      final slice = Stopwatch()..start();
      for (final line in candidates) {
        if (slice.elapsedMilliseconds >= 4) {
          await Future<void>.delayed(Duration.zero);
          if (!usable()) return;
          slice.reset();
        }
        if (!line.isCurrent(buffer)) continue;
        final text = line
            .read(
              maxLength: terminalSearchMaxLineLength,
              trimPadding: true,
              mapCells: false,
            )
            ?.text;
        if (text == null) {
          omittedLine = true;
        } else if (text.isNotEmpty) {
          lines.add(text);
          references.add(line);
        }
      }
      final outcome = await _findInWorker(query, lines);
      if (!usable()) return;
      final hits = <_Hit>[];
      slice.reset();
      for (final (index, ranges) in outcome.lines) {
        if (slice.elapsedMilliseconds >= 4) {
          await Future<void>.delayed(Duration.zero);
          if (!usable()) return;
          slice.reset();
        }
        final line = references[index];
        if (!line.isCurrent(buffer)) continue;
        final cells = line
            .read(maxLength: terminalSearchMaxLineLength, trimPadding: true)!
            .cells;
        for (final range in ranges) {
          final segments = _segments(cells, range);
          if (segments.isNotEmpty) hits.add((line: line, segments: segments));
        }
      }
      final old = _active < 0 ? null : _hits[_active].segments.first;
      final firstResult = _active < 0 || !identical(previousBuffer, buffer);
      final valid = <TerminalLogicalLine, bool>{};
      _hits = hits
          .where(
            (hit) =>
                valid.putIfAbsent(hit.line, () => hit.line.isCurrent(buffer)),
          )
          .toList();
      _active = !firstResult && old != null
          ? _hits.indexWhere((hit) => hit.segments.first == old)
          : -1;
      if (_active < 0 && _hits.isNotEmpty) _active = _hits.length - 1;
      _byRow = {};
      for (final (index, hit) in _hits.indexed) {
        for (final segment in hit.segments) {
          (_byRow[segment.row] ??= []).add((index, segment));
        }
      }
      problem = outcome.problem;
      partial = outcome.partial || omittedLine;
      waiting = false;
      notifyListeners();
      if (firstResult && _active >= 0) {
        reveal(_hits[_active].segments.first.row);
      }
    } finally {
      _running = false;
      if (!_disposed && _queued) {
        _queued = false;
        _outputChanged();
      }
    }
  }

  void move(int direction) {
    final buffer = terminal.buffer;
    if (_hits.isEmpty || !identical(buffer, _lastBuffer)) return;
    var index = _active;
    for (var i = 0; i < _hits.length; i++) {
      index = (index + direction) % _hits.length;
      final hit = _hits[index];
      if (hit.line.isCurrent(buffer)) {
        _active = index;
        notifyListeners();
        reveal(hit.segments.first.row);
        return;
      }
    }
    _outputChanged();
  }

  List<TerminalSearchMark> visibleMarks(Buffer buffer, int first, int last) {
    if (!identical(buffer, _lastBuffer) || _lastWidth != buffer.viewWidth) {
      _outputChanged();
      return const [];
    }
    final valid = <TerminalLogicalLine, bool>{};
    return [
      for (var row = first; row <= last; row++)
        for (final (index, segment)
            in _byRow[buffer.lines[row]] ?? const <(int, _Segment)>[])
          if (valid.putIfAbsent(
            _hits[index].line,
            () => _hits[index].line.isCurrent(buffer),
          ))
            (
              row: row,
              start: segment.start,
              end: segment.end,
              active: index == _active,
            ),
    ];
  }

  @override
  void dispose() {
    terminal.removeListener(_outputChanged);
    _timer?.cancel();
    _disposed = true;
    super.dispose();
  }
}

List<_Segment> _segments(List<TerminalTextCell> cells, TextMatch range) {
  var low = 0, high = cells.length;
  while (low < high) {
    final mid = (low + high) ~/ 2;
    if (cells[mid].end <= range.start) {
      low = mid + 1;
    } else {
      high = mid;
    }
  }
  final segments = <_Segment>[];
  for (var i = low; i < cells.length && cells[i].start < range.end; i++) {
    final cell = cells[i];
    if (segments.isNotEmpty && identical(segments.last.row, cell.row)) {
      segments.last = (
        row: cell.row,
        start: segments.last.start,
        end: cell.column + cell.width,
      );
    } else {
      segments.add((
        row: cell.row,
        start: cell.column,
        end: cell.column + cell.width,
      ));
    }
  }
  return segments;
}

typedef _Outcome = ({
  List<(int, List<TextMatch>)> lines,
  FindProblem? problem,
  bool partial,
});

Future<_Outcome> _findInWorker(_FindQuery query, List<String> lines) =>
    Isolate.run(() => _find(query, lines));

_Outcome _find(_FindQuery query, List<String> lines) {
  final validator = RegexLine('');
  final (status: status, matches: _) = validator.find(
    query.text,
    caseSensitive: query.caseSensitive,
    literal: !query.regex,
  );
  validator.dispose();
  if (status != 0) {
    return (
      lines: const [],
      partial: false,
      problem: status == -2 ? FindProblem.matchesEmpty : FindProblem.invalid,
    );
  }
  final hits = <(int, List<TextMatch>)>[];
  var remaining = terminalSearchMaxMatches;
  var partial = false;
  for (var i = 0; i < lines.length; i++) {
    final line = RegexLine(lines[i], forSearch: true);
    try {
      if (line.exceedsLimit) {
        partial = true;
        continue;
      }
      final ranges = line
          .find(
            query.text,
            caseSensitive: query.caseSensitive,
            literal: !query.regex,
          )
          .matches;
      if (ranges.length > remaining) {
        if (remaining > 0) hits.add((i, ranges.sublist(0, remaining)));
        partial = true;
        break;
      }
      if (ranges.isNotEmpty) hits.add((i, ranges));
      remaining -= ranges.length;
    } finally {
      line.dispose();
    }
  }
  return (lines: hits, problem: null, partial: partial);
}
