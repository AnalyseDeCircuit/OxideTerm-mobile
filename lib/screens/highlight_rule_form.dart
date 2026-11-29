part of 'highlight_page.dart';

class _RuleForm extends StatefulWidget {
  const _RuleForm(this.settings, this.rule);
  final AppSettings settings;
  final HighlightRule? rule;

  @override
  State<_RuleForm> createState() => _RuleFormState();
}

class _RuleFormState extends State<_RuleForm> {
  late HighlightRule _draft =
      widget.rule ?? HighlightRule(id: const Uuid().v4());
  late final _name = TextEditingController(text: _draft.name);
  late final _pattern = TextEditingController(text: _draft.pattern);
  late Future<_DraftResult> _preview = _check(_draft);

  void _change(HighlightRule next) => setState(() {
    _draft = next;
    _preview = _check(next);
  });

  Future<_DraftResult> _check(HighlightRule rule) async {
    if (rule.pattern.trim().isEmpty) return const _DraftResult();
    await Future<void>.delayed(const Duration(milliseconds: 110));
    if (!mounted || !identical(_draft, rule)) return const _DraftResult();
    final problem = await validateHighlight(rule);
    if (problem != null) return _DraftResult(problem: problem);
    final previewRule = rule.copyWith(enabled: true, wholeLine: false);
    final hits = await matchHighlightLines(
      _samples,
      HighlightSettings(rules: [previewRule]),
    );
    final count = hits.fold(0, (n, row) => n + row.length);
    final first = rule.wholeLine && hits.first.isNotEmpty
        ? [(start: 0, end: _samples.first.length, rule: rule, semantic: null)]
        : hits.first;
    return _DraftResult(valid: true, count: count, spans: first);
  }

  @override
  void dispose() {
    _name.dispose();
    _pattern.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context),
        settings = widget.settings,
        p = settings.palette;
    final isNew = widget.rule == null;
    return FutureBuilder<_DraftResult>(
      future: _preview,
      builder: (context, snapshot) {
        final result = snapshot.connectionState == ConnectionState.done
            ? snapshot.data
            : null;
        final problem = switch (result?.problem) {
          PatternProblem.invalid =>
            _draft.normalizedPattern.runes.length > maxHighlightPattern
                ? s.highlightTooLong(maxHighlightPattern)
                : s.highlightInvalid,
          PatternProblem.matchesEmpty => s.highlightEmptyMatch,
          null => null,
        };
        return _Page(
          p: p,
          header: PageHeader(
            title: isNew ? s.highlightNew : s.highlightEdit,
            palette: p,
            backLabel: s.cancel,
            showBackIcon: false,
            onBack: () => Navigator.pop(context),
            trailing: _Tag(
              _draft.regex ? s.highlightRegex : s.highlightKeyword,
              p,
              accent: _draft.regex,
            ),
          ),
          footer: Row(
            spacing: 12,
            children: [
              Expanded(
                child: ActionButton(
                  label: s.cancel,
                  palette: p,
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              Expanded(
                child: ActionButton(
                  label: isNew ? s.add : s.save,
                  icon: 'check',
                  palette: p,
                  primary: true,
                  onPressed: result?.valid == true
                      ? () => Navigator.pop(
                          context,
                          _draft.copyWith(
                            name: _name.text.trim(),
                            pattern: _draft.normalizedPattern,
                          ),
                        )
                      : null,
                ),
              ),
            ],
          ),
          children: [
            _PreviewCard(
              settings: settings,
              title: s.highlightTry,
              isDraft: true,
              status:
                  problem ??
                  (result == null
                      ? ''
                      : !result.valid
                      ? s.highlightEnterPattern
                      : result.count == 0
                      ? s.highlightNoMatches
                      : s.highlightMatches(result.count)),
              statusColor: problem != null
                  ? p.colors['danger']
                  : (result?.count ?? 0) > 0
                  ? p.colors['ok']
                  : null,
              lines: [
                _sample(settings, 0, result?.spans ?? const [], isDraft: true),
              ],
            ),
            SurfaceGroup(
              palette: p,
              child: _rows(p, [
                FieldRow(
                  label: s.name,
                  child: InlineField(
                    controller: _name,
                    label: s.name,
                    palette: p,
                    hint: s.highlightOptional,
                  ),
                ),
                FieldRow(
                  label: s.highlightPattern,
                  child: InlineField(
                    controller: _pattern,
                    label: s.highlightPattern,
                    palette: p,
                    mono: true,
                    hint: _draft.regex ? r'\bERROR\b' : s.highlightKeyword,
                    onChanged: (v) => _change(_draft.copyWith(pattern: v)),
                  ),
                ),
                _segments(p, s.highlightMatchType, _draft.regex, [
                  (false, s.highlightKeyword),
                  (true, s.highlightRegex),
                ], (v) => _change(_draft.copyWith(regex: v))),
                _switch(
                  p,
                  s.highlightCase,
                  _draft.caseSensitive,
                  (v) => _change(_draft.copyWith(caseSensitive: v)),
                ),
                _segments(p, s.highlightScope, _draft.wholeLine, [
                  (false, s.highlightMatched),
                  (true, s.highlightLine),
                ], (v) => _change(_draft.copyWith(wholeLine: v))),
              ]),
            ),
            SurfaceGroup(
              palette: p,
              child: _rows(p, [
                _segments(p, s.highlightStyle, _draft.style, [
                  (HighlightStyle.background, s.highlightBackground),
                  (HighlightStyle.underline, s.highlightUnderline),
                  (HighlightStyle.outline, s.highlightOutline),
                ], (v) => _change(_draft.copyWith(style: v))),
                if (_draft.style == HighlightStyle.background)
                  _switch(
                    p,
                    s.highlightPreserve,
                    _draft.preserveBackground,
                    (v) => _change(_draft.copyWith(preserveBackground: v)),
                  ),
                _swatches(
                  p,
                  s.highlightTextColor,
                  highlightForegrounds,
                  _draft.foreground,
                  (v) => _change(_draft.copyWith(foreground: v)),
                ),
                _swatches(
                  p,
                  _draft.style == HighlightStyle.background
                      ? s.highlightBackground
                      : s.highlightLineColor,
                  highlightAccents,
                  _draft.accent,
                  (v) => _change(_draft.copyWith(accent: v)),
                ),
              ]),
            ),
          ],
        );
      },
    );
  }
}

class _DraftResult {
  const _DraftResult({
    this.valid = false,
    this.problem,
    this.count = 0,
    this.spans = const [],
  });
  final bool valid;
  final PatternProblem? problem;
  final int count;
  final List<HighlightSpan> spans;
}
