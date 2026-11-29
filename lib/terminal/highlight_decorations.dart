import 'package:flutter/scheduler.dart';
import 'package:flutter/painting.dart';
import 'package:xterm/xterm.dart';

import '../design/app_palette.dart';
import 'highlight.dart';
import 'logical_line.dart';

Color semanticForeground(SemanticColor color, AppPalette palette) =>
    palette.colors[switch (color) {
      SemanticColor.string ||
      SemanticColor.operator ||
      SemanticColor.month ||
      SemanticColor.warning => 'term-yellow',
      SemanticColor.link ||
      SemanticColor.option ||
      SemanticColor.weekday => 'term-cyan',
      SemanticColor.path ||
      SemanticColor.variable ||
      SemanticColor.info => 'term-blue',
      SemanticColor.address ||
      SemanticColor.timestamp ||
      SemanticColor.success => 'term-green',
      SemanticColor.error => 'term-red',
      SemanticColor.number => 'term-magenta',
    }]!;

class HighlightDecorations {
  HighlightDecorations(this._controller);

  final TerminalController _controller;
  final _cache = <BufferLine, _LogicalLine>{};
  static const _maxRows = 64;
  static const _batchSize = 12;
  HighlightSettings _settings = const HighlightSettings();
  AppPalette? _palette;
  Object? _terminal;
  Buffer? _buffer;
  int _generation = 0;
  bool _pending = false;
  bool _disposed = false;

  void update(
    HighlightSettings settings,
    AppPalette palette,
    Object? terminal,
  ) {
    if (identical(_settings.rules, settings.rules) &&
        settings.custom == _settings.custom &&
        settings.semantic == _settings.semantic &&
        settings.mode == _settings.mode &&
        identical(palette, _palette) &&
        identical(terminal, _terminal)) {
      return;
    }
    _settings = settings;
    _palette = palette;
    _terminal = terminal;
    _invalidate();
    _controller.decorations = terminal != null && settings.active
        ? _visible
        : null;
    _controller.refreshDecorations();
  }

  void _invalidate() {
    _generation++;
    _cache.clear();
  }

  void dispose() {
    _disposed = true;
    _invalidate();
    _controller.decorations = null;
  }

  Map<BufferLine, Map<int, TerminalDecoration>> _visible(
    Buffer buffer,
    int first,
    int last,
  ) {
    if (!identical(buffer, _buffer)) {
      _buffer = buffer;
      _invalidate();
    }
    final visible = <BufferLine, Map<int, TerminalDecoration>>{};
    final changed = <_LogicalLine>[];
    final lines = buffer.lines;
    var start = first;
    while (start > 0 && lines[start].isWrapped && first - start < _maxRows) {
      start--;
    }
    if (start > 0 && lines[start].isWrapped) {
      start = first + 1;
      while (start <= last && lines[start].isWrapped) {
        start++;
      }
    }
    while (start <= last) {
      var end = start + 1;
      while (end < lines.length &&
          lines[end].isWrapped &&
          end - start <= _maxRows) {
        end++;
      }
      if (end - start > _maxRows) {
        while (end <= last && lines[end].isWrapped) {
          end++;
        }
        start = end;
        continue;
      }
      final key = lines[start];
      final entry = _cache[key];
      if (entry != null && entry.line.isCurrent(buffer)) {
        visible.addAll(entry.decorations);
      } else if (!_pending && changed.length < _batchSize) {
        changed.add(_LogicalLine(TerminalLogicalLine(buffer, start, end)));
      }
      start = end;
    }
    if (changed.isNotEmpty) {
      _pending = true;
      final generation = _generation;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _match(changed, generation, buffer);
      });
    }
    return visible;
  }

  Future<void> _match(
    List<_LogicalLine> changed,
    int generation,
    Buffer buffer,
  ) async {
    try {
      if (_disposed || generation != _generation) return;
      final snapshots = [
        for (final line in changed)
          line.line.read(maxLength: 8192, maxColumns: 4096),
      ];
      final results = await matchHighlightLines([
        for (final snapshot in snapshots) snapshot?.text ?? '',
      ], _settings);
      if (_disposed || generation != _generation) return;
      for (var i = 0; i < changed.length; i++) {
        final line = changed[i];
        final key = line.line.rows.first.$1;
        // Retain results for the same row objects only, even if scrollback moved.
        if (!line.line.isCurrent(buffer)) {
          continue;
        }
        final snapshot = snapshots[i];
        if (snapshot != null) line.paint(snapshot.cells, results[i], _palette!);
        _cache.remove(key);
        _cache[key] = line;
        if (_cache.length > 160) _cache.remove(_cache.keys.first);
      }
    } finally {
      _pending = false;
      if (!_disposed) _controller.refreshDecorations();
    }
  }
}

class _LogicalLine {
  _LogicalLine(this.line);

  final TerminalLogicalLine line;
  final decorations = <BufferLine, Map<int, TerminalDecoration>>{};

  void paint(
    List<TerminalTextCell> cells,
    List<HighlightSpan> spans,
    AppPalette palette,
  ) {
    var from = 0;
    for (final span in spans) {
      while (from < cells.length && cells[from].end <= span.start) {
        from++;
      }
      final rule = span.rule;
      final decoration = rule == null
          ? TerminalDecoration(
              foreground: semanticForeground(span.semantic!, palette),
              onlyUnstyled: true,
            )
          : TerminalDecoration(
              foreground: Color(rule.foreground),
              background:
                  rule.style == HighlightStyle.background &&
                      !rule.preserveBackground
                  ? Color(rule.accent)
                  : null,
              underline: rule.style == HighlightStyle.underline
                  ? Color(rule.accent)
                  : null,
              outline: rule.style == HighlightStyle.outline
                  ? Color(rule.accent)
                  : null,
            );
      for (var i = from; i < cells.length && cells[i].start < span.end; i++) {
        final cell = cells[i];
        final row = decorations.putIfAbsent(cell.row, () => {});
        for (var j = cell.column; j < cell.column + cell.width; j++) {
          if (row[j]?.onlyUnstyled != false) row[j] = decoration;
        }
      }
    }
  }
}
