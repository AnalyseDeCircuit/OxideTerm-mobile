part of 'highlight_page.dart';

const _samples = [
  '20:04:12 ERROR timeout waiting for upstream 10.0.4.99:5432',
  '20:04:13 WARN  连接池超时 retrying gateway hk-edge-02 (142ms) 请检查路由',
  '+ modified: src/highlight.rs (18ms)',
  '20:04:15 INFO  commit 8a4f2c1 deployed on 192.168.1.24 --no-pager',
];

class _LivePreview extends StatefulWidget {
  const _LivePreview(this.settings, this.config);
  final AppSettings settings;
  final HighlightSettings config;
  @override
  State<_LivePreview> createState() => _LivePreviewState();
}

class _LivePreviewState extends State<_LivePreview> {
  late Future<List<List<HighlightSpan>>>? _matches = _load();
  Future<List<List<HighlightSpan>>>? _load() => widget.config.active
      ? matchHighlightLines(_samples, widget.config)
      : null;

  @override
  void didUpdateWidget(_LivePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.config, widget.config)) _matches = _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    return FutureBuilder<List<List<HighlightSpan>>>(
      future: _matches,
      builder: (_, snapshot) => _PreviewCard(
        settings: widget.settings,
        title: s.highlightPreview,
        status: highlightStatus(s, widget.config),
        lines: [
          for (var i = 0; i < _samples.length; i++)
            _sample(
              widget.settings,
              i,
              _matches == null ? const [] : snapshot.data?[i] ?? const [],
            ),
        ],
      ),
    );
  }
}

Widget _sample(
  AppSettings settings,
  int index,
  List<HighlightSpan> hits, {
  bool isDraft = false,
}) {
  final text = _samples[index], p = settings.palette;
  final cuts = {
    0,
    text.length,
    if (index == 2) ...[11, 12, 28],
    for (final hit in hits) ...[hit.start, hit.end],
  }.toList()..sort();
  return Text.rich(
    TextSpan(
      children: [
        for (var i = 0; i + 1 < cuts.length; i++)
          _sampleSpan(
            text,
            cuts[i],
            cuts[i + 1],
            index == 2,
            p,
            hits
                .where((hit) => hit.start <= cuts[i] && cuts[i] < hit.end)
                .firstOrNull,
          ),
      ],
    ),
    style: TextStyle(
      fontFamily: settings.font,
      fontSize: isDraft ? 12 : 13,
      height: isDraft ? 1.48 : 1.52,
      color: p.colors['term-fg'],
    ),
  );
}

TextSpan _sampleSpan(
  String text,
  int start,
  int end,
  bool ansiLine,
  AppPalette p,
  HighlightSpan? hit,
) {
  final ansi = !ansiLine
      ? null
      : start < 11
      ? p.colors['term-green']
      : start >= 12 && start < 28
      ? p.colors['term-cyan']
      : null;
  final rule = hit?.rule;
  final color = rule == null ? null : Color(rule.accent);
  final background = switch (rule?.style) {
    HighlightStyle.background when !rule!.preserveBackground =>
      Paint()..color = color!,
    HighlightStyle.outline =>
      Paint()
        ..color = color!
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    _ => null,
  };
  return TextSpan(
    text: text.substring(start, end),
    style: TextStyle(
      color: rule != null
          ? Color(rule.foreground)
          : ansi ??
                (hit?.semantic == null
                    ? null
                    : semanticForeground(hit!.semantic!, p)),
      background: background,
      decoration: rule?.style == HighlightStyle.underline
          ? TextDecoration.underline
          : null,
      decorationColor: color,
    ),
  );
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({
    required this.settings,
    required this.title,
    required this.status,
    required this.lines,
    this.statusColor,
    this.isDraft = false,
  });
  final AppSettings settings;
  final String title, status;
  final List<Widget> lines;
  final Color? statusColor;
  final bool isDraft;
  @override
  Widget build(BuildContext context) {
    final p = settings.palette;
    return Container(
      decoration: BoxDecoration(
        color: p.colors['term-bg'],
        borderRadius: BorderRadius.circular(isDraft ? 14 : 20),
        border: Border.all(color: p.hairline, width: .5),
      ),
      padding: EdgeInsets.symmetric(horizontal: isDraft ? 12 : 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 5,
        children: [
          _Caption(title, status, p, detailColor: statusColor),
          if (!isDraft) Divider(height: 6, thickness: .5, color: p.hairline),
          ...lines,
        ],
      ),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({
    required this.p,
    required this.header,
    required this.children,
    this.footer,
  });
  final AppPalette p;
  final Widget header;
  final List<Widget> children;
  final Widget? footer;
  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: p.brightness == Brightness.dark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark,
    child: Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: Column(
          children: [
            header,
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                children: [
                  for (final child in children)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: child,
                    ),
                ],
              ),
            ),
            if (footer != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: footer!,
              ),
          ],
        ),
      ),
    ),
  );
}

Widget _rows(AppPalette p, List<Widget> children, {double inset = 16}) =>
    Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, child) in children.indexed) ...[
          if (i != 0)
            Divider(
              height: .5,
              thickness: .5,
              indent: inset,
              color: p.hairline,
            ),
          child,
        ],
      ],
    );

Widget _switch(
  AppPalette p,
  String label,
  bool value,
  ValueChanged<bool> onChanged,
) => SettingsRow(
  title: label,
  trailing: CompactSwitch(
    value: value,
    label: label,
    palette: p,
    onChanged: onChanged,
  ),
);

Widget _segments<T>(
  AppPalette p,
  String label,
  T current,
  List<(T, String)> values,
  ValueChanged<T> onChanged,
) => FieldRow(
  label: label,
  child: Align(
    alignment: AlignmentDirectional.centerEnd,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: p.colors['ui-inset-well'],
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Wrap(
          alignment: WrapAlignment.end,
          children: [
            for (final (v, name) in values)
              FilterChipButton(
                label: name,
                selected: v == current,
                palette: p,
                horizontalPadding: 7,
                onPressed: () => onChanged(v),
              ),
          ],
        ),
      ),
    ),
  ),
);

Widget _swatches(
  AppPalette p,
  String label,
  List<int> colors,
  int active,
  ValueChanged<int> onChanged,
) => FieldRow(
  label: label,
  child: Wrap(
    alignment: WrapAlignment.end,
    children: [
      for (final color in colors)
        Semantics(
          label: '$label #${color.toRadixString(16).substring(2)}',
          selected: color == active,
          button: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => onChanged(color),
            child: SizedBox(
              width: 29,
              height: 40,
              child: Center(
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: Color(color),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: color == active ? p.accent : p.hairline,
                      width: color == active ? 2 : 1,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  ),
);

String _ruleName(HighlightRule rule) =>
    rule.name.isEmpty ? rule.pattern : rule.name;

class _RuleRow extends StatelessWidget {
  const _RuleRow({
    required this.index,
    required this.rule,
    required this.palette,
    required this.onEnabled,
    this.onEdit,
    this.onMenu,
  });
  final int index;
  final HighlightRule rule;
  final AppPalette palette;
  final ValueChanged<bool> onEnabled;
  final VoidCallback? onEdit, onMenu;
  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context), p = palette;
    final name = _ruleName(rule);
    final decoration =
        !rule.preserveBackground || rule.style != HighlightStyle.background;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 12, 6),
        child: Row(
          spacing: 6,
          children: [
            Expanded(
              child: InkWell(
                onTap: onEdit,
                child: Opacity(
                  opacity: rule.enabled ? 1 : .52,
                  child: Row(
                    spacing: 10,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: p.colors['ui-inset-well'],
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: p.hairline, width: .5),
                            ),
                            child: Text(
                              '${index + 1}',
                              style: TextStyle(
                                color: p.secondary,
                                fontSize: 11,
                                fontFamily: monoFont(context),
                              ),
                            ),
                          ),
                          PositionedDirectional(
                            end: -2,
                            bottom: -2,
                            child: Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(
                                  decoration ? rule.accent : rule.foreground,
                                ),
                                border: Border.all(color: p.surface),
                              ),
                            ),
                          ),
                        ],
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 4,
                              runSpacing: 2,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (onEdit != null) ...[
                                  _Tag(
                                    rule.regex
                                        ? s.highlightRegex
                                        : s.highlightKeyword,
                                    p,
                                  ),
                                  if (rule.wholeLine)
                                    _Tag(s.highlightLine, p, accent: true),
                                  if (rule.preserveBackground &&
                                      rule.style == HighlightStyle.background)
                                    _Tag(s.highlightPreserve, p),
                                ],
                              ],
                            ),
                            Text(
                              rule.pattern,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: p.muted,
                                fontFamily: monoFont(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (onMenu != null)
              IconButton(
                tooltip: name,
                onPressed: onMenu,
                icon: DesignIcon('more', size: 16, color: p.secondary),
                constraints: const BoxConstraints(minWidth: 36, minHeight: 44),
                padding: EdgeInsets.zero,
              ),
            CompactSwitch(
              value: rule.enabled,
              label: name,
              palette: p,
              onChanged: onEnabled,
            ),
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, this.p, {this.accent = false});
  final String text;
  final AppPalette p;
  final bool accent;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: p.colors['ui-inset-well'],
      borderRadius: BorderRadius.circular(10),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      child: Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 10, color: accent ? p.accent : p.secondary),
      ),
    ),
  );
}

class _Caption extends StatelessWidget {
  const _Caption(
    this.label,
    this.detail,
    this.p, {
    this.detailColor,
    this.title = false,
    this.badge = false,
  });
  final String label, detail;
  final AppPalette p;
  final Color? detailColor;
  final bool title, badge;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    spacing: 8,
    children: [
      Flexible(
        child: Text(
          label,
          style: TextStyle(
            fontSize: title ? 16 : 11,
            fontWeight: title ? FontWeight.w600 : FontWeight.w400,
            color: title ? p.ink : p.muted,
          ),
        ),
      ),
      Flexible(
        child: badge
            ? _Tag(detail, p, accent: true)
            : Text(
                detail,
                textAlign: TextAlign.end,
                style: TextStyle(fontSize: 11, color: detailColor ?? p.muted),
              ),
      ),
    ],
  );
}

class _MenuButton extends StatelessWidget {
  const _MenuButton({
    required this.title,
    required this.icon,
    required this.palette,
    required this.onTap,
    this.danger = false,
  });
  final String title, icon;
  final AppPalette palette;
  final VoidCallback? onTap;
  final bool danger;
  @override
  Widget build(BuildContext context) {
    final p = palette;
    final color = danger ? p.colors['danger']! : p.secondary;
    return Opacity(
      opacity: onTap == null ? .45 : 1,
      child: Material(
        color: p.colors['lg-key'],
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 8),
            child: Column(
              spacing: 4,
              children: [
                DesignIcon(icon, size: 16, color: color),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
