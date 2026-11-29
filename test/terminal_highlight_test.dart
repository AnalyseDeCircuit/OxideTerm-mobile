import 'package:flutter_test/flutter_test.dart';
import 'package:oxideterm_mobile/terminal/highlight.dart';

void main() {
  test(
    'Rust regex validates desktop syntax and reports UTF-16 ranges',
    () async {
      const rule = HighlightRule(id: 'unicode', regex: true);
      expect(
        await validateHighlight(rule.copyWith(pattern: r'\p{Han}+')),
        isNull,
      );
      expect(
        await validateHighlight(rule.copyWith(pattern: r'(?<=a)b')),
        PatternProblem.invalid,
      );
      expect(
        await validateHighlight(rule.copyWith(pattern: r'a*')),
        PatternProblem.matchesEmpty,
      );
      const text = '👩‍💻中端 A a';
      final [hits] = await matchHighlightLines([
        text,
      ], HighlightSettings(rules: [rule.copyWith(pattern: r'\p{Han}+|a$')]));
      expect(
        [
          for (final hit in hits)
            (hit.start, hit.end, text.substring(hit.start, hit.end)),
        ],
        [(5, 7, '中端'), (10, 11, 'a')],
      );
    },
  );

  test('an overlap drops the whole lower-priority match, including whole-line rules', () async {
    const literal = HighlightRule(id: 'literal', pattern: 'or 42');
    const regex = HighlightRule(
      id: 'regex',
      pattern: r'\bERROR\b',
      regex: true,
    );
    const text = 'error 42 or 42   ';
    Future<List<(String?, String)>> match(List<HighlightRule> rules) async {
      final [hits] = await matchHighlightLines([
        text,
      ], HighlightSettings(rules: rules));
      return [
        for (final hit in hits)
          (hit.rule?.id, text.substring(hit.start, hit.end)),
      ];
    }

    expect(await match([regex, literal]), [
      ('regex', 'error'),
      ('literal', 'or 42'),
    ]);
    expect(await match([literal, regex]), [
      ('literal', 'or 42'),
      ('literal', 'or 42'),
    ]);
    final wholeLine = regex.copyWith(wholeLine: true);
    expect(await match([literal, wholeLine]), [
      ('literal', 'or 42'),
      ('literal', 'or 42'),
    ]);
    expect(await match([wholeLine, literal]), [('regex', 'error 42 or 42')]);
  });

  test('semantic precedence covers only unclaimed text; restrained mode omits numbers and info', () async {
    const text =
        '20:04 ERROR 10.0.4.99 INFO 42 --no-pager https://example.com/ERROR';
    const settings = HighlightSettings(
      semantic: true,
      rules: [HighlightRule(id: 'manual', pattern: '04')],
    );
    Future<List<(Object?, String)>> match(HighlightSettings config) async {
      final [hits] = await matchHighlightLines([text], config);
      return [
        for (final hit in hits)
          (hit.rule?.id ?? hit.semantic, text.substring(hit.start, hit.end)),
      ];
    }

    const first = [
      (SemanticColor.timestamp, '20'),
      (SemanticColor.operator, ':'),
      ('manual', '04'),
      (SemanticColor.error, 'ERROR'),
      (SemanticColor.address, '10.0.4.99'),
    ];
    const rest = [
      (SemanticColor.operator, '--'),
      (SemanticColor.option, 'no-pager'),
      (SemanticColor.link, 'https://example.com/'),
      ('manual', 'ERROR'),
    ];
    final config = settings.copyWith(
      rules: [
        ...settings.rules,
        const HighlightRule(id: 'manual', pattern: r'ERROR$', regex: true),
      ],
    );
    expect(await match(config), [
      ...first,
      (SemanticColor.info, 'INFO'),
      (SemanticColor.number, '42'),
      ...rest,
    ]);
    expect(await match(config.copyWith(mode: SemanticMode.conservative)), [
      ...first,
      ...rest,
    ]);
  });
}
