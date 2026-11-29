import 'dart:math' as math;

import 'package:xterm/xterm.dart';

typedef TerminalTextCell = ({
  BufferLine row,
  int column,
  int width,
  int start,
  int end,
});

/// Row identities and revisions keep ranges valid as scrollback moves.
class TerminalLogicalLine {
  TerminalLogicalLine(Buffer buffer, int start, int end)
    : width = buffer.viewWidth,
      rows = [
        for (var i = start; i < end; i++)
          (buffer.lines[i], buffer.lines[i].textRevision),
      ];

  final int width;
  final List<(BufferLine, int)> rows;

  bool isCurrent(Buffer buffer) {
    final key = rows.first.$1;
    if (!key.attached || width != buffer.viewWidth) return false;
    final lines = buffer.lines;
    final start = key.index;
    final end = start + rows.length;
    if (start < 0 ||
        end > lines.length ||
        (start > 0 && lines[start].isWrapped) ||
        (end < lines.length && lines[end].isWrapped)) {
      return false;
    }
    for (var i = 0; i < rows.length; i++) {
      final (row, revision) = rows[i];
      if (!identical(lines[start + i], row) ||
          row.textRevision != revision ||
          (i != 0 && !row.isWrapped)) {
        return false;
      }
    }
    return true;
  }

  ({String text, List<TerminalTextCell> cells})? read({
    required int maxLength,
    int? maxColumns,
    bool trimPadding = false,
    bool mapCells = true,
  }) {
    final text = StringBuffer();
    final cells = <TerminalTextCell>[];
    var columns = 0;
    for (final (row, _) in rows) {
      final rowWidth = math.min(width, row.length);
      // The last column can be unused before a wide glyph wraps. Keep literal
      // spaces, but exclude empty grid cells at the end of a row for searching.
      final end = trimPadding
          ? math.min(rowWidth, row.getTrimmedLength(rowWidth))
          : rowWidth;
      columns += end;
      if (maxColumns != null && columns > maxColumns) return null;
      for (var column = 0; column < end;) {
        final code = row.getCodePoint(column);
        final span = row.getWidth(column) == 2 ? math.min(2, end - column) : 1;
        final start = text.length;
        final cluster = row.getCluster(column);
        if (cluster != null) {
          text.write(cluster);
        } else {
          text.writeCharCode(code == 0 ? 32 : code);
        }
        if (text.length > maxLength) return null;
        if (mapCells) {
          cells.add((
            row: row,
            column: column,
            width: span,
            start: start,
            end: text.length,
          ));
        }
        column += span;
      }
    }
    return (text: text.toString(), cells: cells);
  }
}
