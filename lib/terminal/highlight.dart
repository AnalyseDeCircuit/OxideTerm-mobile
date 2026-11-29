import 'dart:isolate';

import 'native_regex.dart';

const maxHighlightRules = 32;
const maxHighlightPattern = 512;
const highlightForegrounds = [
  0xfff8fafc,
  0xfffef2f2,
  0xfffbbf24,
  0xff34d399,
  0xff60a5fa,
  0xffe879f9,
];
const highlightAccents = [
  0xff991b1b,
  0xffdc2626,
  0xffd97706,
  0xff059669,
  0xff2563eb,
  0xff7c3aed,
];

enum HighlightStyle { background, underline, outline }

enum SemanticMode { balanced, conservative }

enum PatternProblem { invalid, matchesEmpty }

class HighlightRule {
  const HighlightRule({
    required this.id,
    this.name = '',
    this.pattern = '',
    this.enabled = true,
    this.regex = false,
    this.caseSensitive = false,
    this.wholeLine = false,
    this.preserveBackground = true,
    this.style = HighlightStyle.background,
    this.foreground = 0xfff8fafc,
    this.accent = 0xff991b1b,
  });

  final String id, name, pattern;
  final bool enabled, regex, caseSensitive, wholeLine, preserveBackground;
  final HighlightStyle style;
  final int foreground, accent;
  String get normalizedPattern => pattern.trim();

  HighlightRule copyWith({
    String? name,
    String? pattern,
    bool? enabled,
    bool? regex,
    bool? caseSensitive,
    bool? wholeLine,
    bool? preserveBackground,
    HighlightStyle? style,
    int? foreground,
    int? accent,
  }) => HighlightRule(
    id: id,
    name: name ?? this.name,
    pattern: pattern ?? this.pattern,
    enabled: enabled ?? this.enabled,
    regex: regex ?? this.regex,
    caseSensitive: caseSensitive ?? this.caseSensitive,
    wholeLine: wholeLine ?? this.wholeLine,
    preserveBackground: preserveBackground ?? this.preserveBackground,
    style: style ?? this.style,
    foreground: foreground ?? this.foreground,
    accent: accent ?? this.accent,
  );

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'pattern': pattern,
    'enabled': enabled,
    'regex': regex,
    'caseSensitive': caseSensitive,
    'wholeLine': wholeLine,
    'preserveBackground': preserveBackground,
    'style': style.name,
    'foreground': foreground,
    'accent': accent,
  };

  static HighlightRule? fromJson(Map value) {
    final id = value['id'], pattern = value['pattern'];
    if (id is! String ||
        pattern is! String ||
        pattern.trim().isEmpty ||
        pattern.runes.length > maxHighlightPattern) {
      return null;
    }
    return HighlightRule(
      id: id,
      pattern: pattern,
      name: value['name'] is String ? value['name'] : '',
      enabled: value['enabled'] != false,
      regex: value['regex'] == true,
      caseSensitive: value['caseSensitive'] == true,
      wholeLine: value['wholeLine'] == true,
      preserveBackground: value['preserveBackground'] != false,
      style:
          HighlightStyle.values
              .where((s) => s.name == value['style'])
              .firstOrNull ??
          HighlightStyle.background,
      foreground: value['foreground'] is int
          ? value['foreground']
          : highlightForegrounds.first,
      accent: value['accent'] is int ? value['accent'] : highlightAccents.first,
    );
  }
}

class HighlightSettings {
  const HighlightSettings({
    this.custom = true,
    this.semantic = false,
    this.mode = SemanticMode.balanced,
    this.rules = const [],
  });

  final bool custom, semantic;
  final SemanticMode mode;
  final List<HighlightRule> rules;
  bool get active => semantic || (custom && rules.any((r) => r.enabled));

  HighlightSettings copyWith({
    bool? custom,
    bool? semantic,
    SemanticMode? mode,
    List<HighlightRule>? rules,
  }) => HighlightSettings(
    custom: custom ?? this.custom,
    semantic: semantic ?? this.semantic,
    mode: mode ?? this.mode,
    rules: rules == null ? this.rules : List.unmodifiable(rules),
  );

  Map<String, Object> toJson() => {
    'custom': custom,
    'semantic': semantic,
    'mode': mode.name,
    'rules': rules.map((r) => r.toJson()).toList(),
  };

  static HighlightSettings fromJson(Object? value) {
    if (value is! Map) return const HighlightSettings();
    final rules = value['rules'];
    return HighlightSettings(
      custom: value['custom'] != false,
      semantic: value['semantic'] == true,
      mode: value['mode'] == 'conservative'
          ? SemanticMode.conservative
          : SemanticMode.balanced,
      rules: rules is! List
          ? const []
          : List.unmodifiable(
              rules
                  .whereType<Map>()
                  .map(HighlightRule.fromJson)
                  .nonNulls
                  .take(maxHighlightRules),
            ),
    );
  }
}

enum SemanticColor {
  string,
  link,
  path,
  variable,
  address,
  timestamp,
  weekday,
  month,
  option,
  operator,
  error,
  success,
  warning,
  info,
  number,
}

typedef HighlightSpan = ({
  int start,
  int end,
  HighlightRule? rule,
  SemanticColor? semantic,
});

Future<List<List<HighlightSpan>>> matchHighlightLines(
  List<String> lines,
  HighlightSettings settings,
) => Isolate.run(() => [for (final line in lines) _matchLine(line, settings)]);

Future<PatternProblem?> validateHighlight(HighlightRule rule) =>
    Isolate.run(() {
      final pattern = rule.normalizedPattern;
      if (pattern.isEmpty || pattern.runes.length > maxHighlightPattern) {
        return PatternProblem.invalid;
      }
      if (!rule.regex) return null;
      final line = RegexLine('');
      try {
        return switch (line
            .find(pattern, caseSensitive: rule.caseSensitive)
            .status) {
          -2 => PatternProblem.matchesEmpty,
          -1 => PatternProblem.invalid,
          _ => null,
        };
      } finally {
        line.dispose();
      }
    });

List<HighlightSpan> _matchLine(String text, HighlightSettings settings) {
  var contentEnd = text.length;
  while (contentEnd > 0 && text.codeUnitAt(contentEnd - 1) == 32) {
    contentEnd--;
  }
  if (contentEnd == 0) return const [];
  final native =
      settings.semantic ||
          (settings.custom && settings.rules.any((r) => r.enabled && r.regex))
      ? RegexLine(text)
      : null;
  final spans = <HighlightSpan>[];
  final occupied = List<bool>.filled(text.length, false);
  void accept(
    List<TextMatch> matches, {
    HighlightRule? rule,
    SemanticColor? semantic,
  }) {
    for (final match in matches) {
      if (match.start >= match.end) continue;
      var overlaps = false;
      for (var i = match.start; i < match.end; i++) {
        if (occupied[i]) {
          overlaps = true;
          break;
        }
      }
      if (overlaps) continue;
      occupied.fillRange(match.start, match.end, true);
      spans.add((
        start: match.start,
        end: match.end,
        rule: rule,
        semantic: semantic,
      ));
    }
  }

  try {
    if (settings.custom) {
      final folded = _FoldedLine(text);
      for (final rule in settings.rules) {
        if (!rule.enabled) continue;
        final pattern = rule.normalizedPattern;
        if (pattern.isEmpty) continue;
        final matches = rule.regex
            ? native!.find(pattern, caseSensitive: rule.caseSensitive).matches
            : folded.find(pattern, rule.caseSensitive);
        if (matches.isEmpty) continue;
        accept(
          rule: rule,
          rule.wholeLine ? [(start: 0, end: contentEnd)] : matches,
        );
      }
    }
    if (settings.semantic) {
      final customCells = List<bool>.of(occupied);
      occupied.fillRange(0, occupied.length, false);
      final candidates =
          <({TextMatch range, SemanticColor color, int priority, int order})>[];
      for (final (pattern, capture, color, priority) in _semanticPatterns) {
        if (settings.mode == SemanticMode.conservative &&
            (color == SemanticColor.number || color == SemanticColor.info)) {
          continue;
        }
        for (final range in native!.find(pattern, capture: capture).matches) {
          candidates.add((
            range: range,
            color: color,
            priority: priority,
            order: candidates.length,
          ));
        }
      }
      candidates.sort((a, b) {
        final priority = b.priority.compareTo(a.priority);
        if (priority != 0) return priority;
        final start = a.range.start.compareTo(b.range.start);
        if (start != 0) return start;
        final width = (b.range.end - b.range.start).compareTo(
          a.range.end - a.range.start,
        );
        return width != 0 ? width : a.order.compareTo(b.order);
      });
      for (final hit in candidates) {
        accept([hit.range], semantic: hit.color);
      }
      final classified = spans.where((span) => span.semantic != null).toList();
      spans.removeWhere((span) => span.semantic != null);
      for (final span in classified) {
        var optionPrefix = span.semantic == SemanticColor.option;
        SemanticColor? last;
        var start = span.start;
        for (var i = start; i <= span.end; i++) {
          SemanticColor? color;
          if (i < span.end) {
            final ch = text.codeUnitAt(i);
            final isOperator =
                optionPrefix && ch == 45 ||
                span.semantic == SemanticColor.timestamp &&
                    (ch == 58 ||
                        ch == 45 ||
                        ch == 47 ||
                        ch == 46 ||
                        ch == 44 ||
                        ch == 43);
            optionPrefix = optionPrefix && ch == 45;
            if (!customCells[i]) {
              color = isOperator ? SemanticColor.operator : span.semantic;
            }
          }
          if (color != last) {
            if (last != null) {
              spans.add((start: start, end: i, rule: null, semantic: last));
            }
            start = i;
            last = color;
          }
        }
      }
    }
  } finally {
    native?.dispose();
  }
  spans.sort((a, b) => a.start.compareTo(b.start));
  return spans;
}

class _FoldedLine {
  _FoldedLine(this.text);
  final String text;
  late final String lower = text.toLowerCase();
  late final List<TextMatch>? offsets = _lowerOffsets();

  List<TextMatch>? _lowerOffsets() {
    if (lower.length == text.length) return null;
    var offset = 0;
    return [
      for (final rune in text.runes)
        ...() {
          final scalar = String.fromCharCode(rune);
          final start = offset;
          offset += scalar.length;
          return List.filled(scalar.toLowerCase().length, (
            start: start,
            end: offset,
          ));
        }(),
    ];
  }

  List<TextMatch> find(String pattern, bool caseSensitive) {
    final target = caseSensitive ? text : lower;
    final needle = caseSensitive ? pattern : pattern.toLowerCase();
    final map = caseSensitive ? null : offsets;
    final matches = <TextMatch>[];
    for (var offset = 0; offset < target.length && matches.length < 128;) {
      final start = target.indexOf(needle, offset);
      if (start < 0) break;
      offset = start + needle.length;
      matches.add((
        start: map?[start].start ?? start,
        end: map?[offset - 1].end ?? offset,
      ));
    }
    return matches;
  }
}

const _assignment = r'(?:^|[\s,])([A-Za-z_][\w-]*)(=)([^\s,]+)';
const _optionAssignment = r'(?:^|\s)(--?[A-Za-z][\w-]*)(=)(\S+)';

// Priorities follow the desktop's context-independent semantic scheme.
const _semanticPatterns = [
  (r""""(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'""", 0, SemanticColor.string, 100),
  (r'''https?://[^\s<>()\[\]{}"']+''', 0, SemanticColor.link, 95),
  (r'''(?:^|[\s(])((?:~?/|\.\.?/)[^\s"']+)''', 1, SemanticColor.path, 90),
  (
    r'''(?i)(?:^|[\s(])([a-z]:[\\/][^\s<>"|?*]+|\\\\[^\s<>"|?*]+)''',
    1,
    SemanticColor.path,
    90,
  ),
  (
    r'(?i)\b(?:[\da-f]{8}(?:-[\da-f]{4}){3}-[\da-f]{12}|[\da-f]{32}(?:[\da-f]{8}|[\da-f]{24}|[\da-f]{32}|[\da-f]{64}|[\da-f]{96})?)\b',
    0,
    SemanticColor.variable,
    89,
  ),
  (
    r'(?i)(?:^|[^0-9a-f:])((?:[0-9a-f]{1,4}:){7}[0-9a-f]{1,4}|(?:[0-9a-f]{1,4}:){1,7}:(?:[0-9a-f]{1,4}(?::[0-9a-f]{1,4}){0,5})?|::[0-9a-f]{1,4}(?::[0-9a-f]{1,4}){0,6})',
    1,
    SemanticColor.address,
    89,
  ),
  (r'(?i)\b(?:[\da-f]{2}:){5}[\da-f]{2}\b', 0, SemanticColor.address, 88),
  (
    r'\b(?:(?:25[0-5]|2[0-4]\d|[01]?\d?\d)\.){3}(?:25[0-5]|2[0-4]\d|[01]?\d?\d)\b',
    0,
    SemanticColor.address,
    87,
  ),
  (
    r'(?i)\b(?:[1-9]|1[0-2])(?::[0-5]\d){1,2}(?:\.\d+)?\s?(?:AM|PM)\b',
    0,
    SemanticColor.timestamp,
    86,
  ),
  (
    r'(?i)\b(?:mon(?:day)?|tue(?:sday)?|wed(?:nesday)?|thu(?:rsday)?|fri(?:day)?|sat(?:urday)?|sun(?:day)?)\b',
    0,
    SemanticColor.weekday,
    86,
  ),
  (
    r'(?i)\b(?:jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|jun(?:e)?|jul(?:y)?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)\b',
    0,
    SemanticColor.month,
    86,
  ),
  (
    r'\b\d{4}[-/]\d{1,2}[-/]\d{1,2}(?:[ T]\d{1,2}(?::\d{2}){1,2}(?:\.\d+)?)?\b',
    0,
    SemanticColor.timestamp,
    85,
  ),
  (
    r'\b\d{1,}:[0-5]\d(?::[0-5]\d)?(?:\.\d+)?\b',
    0,
    SemanticColor.timestamp,
    84,
  ),
  (r'(?:^|\s)(--?[A-Za-z][A-Za-z0-9_-]*)', 1, SemanticColor.option, 82),
  (_assignment, 1, SemanticColor.variable, 82),
  (_assignment, 2, SemanticColor.operator, 81),
  (_optionAssignment, 2, SemanticColor.operator, 81),
  (_assignment, 3, SemanticColor.string, 80),
  (_optionAssignment, 3, SemanticColor.string, 80),
  (
    r'(?i)(?:错误|錯誤|失败|失敗|拒绝|拒絕|无效|無效|不支持|不支援|未知|无法|無法|未找到|不存在|エラー|失敗|拒否|無効|未対応|不明|見つかりません|오류|실패|거부|잘못됨|지원되지 않음|알 수 없음|\b(?:error|fehler|échec|erreur|fallo|fracaso|errore|falha|erro|lỗi|thất bại|invalide?|ungültig|inválido|non supportato|não suportado|không được hỗ trợ)\b)',
    0,
    SemanticColor.error,
    79,
  ),
  (
    r"(?i)\b(?:bad|cannot(?:\s+\w+){0,2}|critical|denied|deprecated|disabled|errors?|failed?|failure|fatal|false|incorrect|invalid|no\s+(?:access|permission)|none|not\s+(?:available|configured|connected|enabled|found|installed|running|supported|valid)|panic|(?:ca|could)n't|refused|unknown|unsupported|wrong)\b",
    0,
    SemanticColor.error,
    78,
  ),
  (
    r'(?i)(?:成功|已完成|完成|有效|有効|成功しました|완료|성공|유효|\b(?:succès|réussi|erfolgreich|erfolg|éxito|correcto|riuscito|sucesso|concluído|thành công|hoàn tất|valide?|válido|gültig)\b)',
    0,
    SemanticColor.success,
    78,
  ),
  (
    r'(?i)\b(?:can\s+be\s+(?:applied|enabled|installed|updated|upgraded)|correct(?:ly)?|known|ok|passed?|success(?:ful(?:ly)?)?|supported|true|yes|valid)\b',
    0,
    SemanticColor.success,
    77,
  ),
  (
    r'(?i)(?:警告|注意|警告あり|경고|주의|\b(?:avertissement|warnung|advertencia|avviso|aviso|cảnh báo|atenção|achtung)\b)',
    0,
    SemanticColor.warning,
    77,
  ),
  (
    r'(?i)\b(?:closed|debug|disconnected|exited|skipped|stopped|sudo|terminated|warn|warnings?)\b',
    0,
    SemanticColor.warning,
    76,
  ),
  (
    r'(?i)(?:信息|資訊|提示|情報|案内|정보|안내|\b(?:information|informations|información|informazione|informação|hinweis|thông tin)\b)',
    0,
    SemanticColor.info,
    76,
  ),
  (
    r'(?i)\b(?:access|authentication|connection|disconnection|info|login|operation|password|permission)\b',
    0,
    SemanticColor.info,
    75,
  ),
  (
    r'(?i)\b(?:0x[0-9a-f]+|\d+(?:\.\d+)*(?:e[+-]?\d+)?)(?:%|\b)',
    0,
    SemanticColor.number,
    60,
  ),
];
