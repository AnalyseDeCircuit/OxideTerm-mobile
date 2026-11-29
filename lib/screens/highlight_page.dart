import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../design/app_palette.dart';
import '../design/components.dart';
import '../design/page_parts.dart';
import '../l10n/generated/app_localizations.dart';
import '../settings/app_settings.dart';
import '../settings/settings_controls.dart';
import '../terminal/highlight.dart';
import '../terminal/highlight_decorations.dart';

part 'highlight_rule_form.dart';
part 'highlight_components.dart';

Future<T?> _push<T>(BuildContext context, Widget page) => Navigator.push<T>(
  context,
  MediaQuery.disableAnimationsOf(context)
      ? PageRouteBuilder<T>(
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (_, _, _) => page,
        )
      : MaterialPageRoute<T>(builder: (_) => page),
);

Future<void> openHighlights(
  BuildContext context,
  AppSettings settings,
  String backLabel,
) => _push<void>(context, _HighlightPage(settings, backLabel));

String highlightStatus(AppLocalizations s, HighlightSettings settings) {
  final rules = settings.custom
      ? s.highlightRulesCount(settings.rules.where((r) => r.enabled).length)
      : s.highlightRulesOff;
  final semantic = !settings.semantic
      ? s.highlightSemanticOff
      : s.highlightSemanticMode(
          settings.mode == SemanticMode.balanced
              ? s.highlightBalanced
              : s.highlightConservative,
        );
  return '$rules · $semantic';
}

Future<void> _save(
  BuildContext context,
  AppSettings settings,
  HighlightSettings next,
) async {
  try {
    await settings.setHighlights(next);
  } on Exception {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).saveFailed)),
    );
  }
}

class _HighlightPage extends StatelessWidget {
  const _HighlightPage(this.settings, this.backLabel);
  final AppSettings settings;
  final String backLabel;

  Future<void> _edit(BuildContext context, [HighlightRule? rule]) async {
    if (rule == null && settings.highlights.rules.length >= maxHighlightRules) {
      return;
    }
    final result = await _push<HighlightRule>(
      context,
      _RuleForm(settings, rule),
    );
    if (result == null || !context.mounted) return;
    final current = settings.highlights;
    final rules = current.rules;
    if (rule == null && rules.length >= maxHighlightRules) return;
    await _save(
      context,
      settings,
      current.copyWith(
        rules: [
          if (rule == null) result,
          for (final existing in rules)
            existing.id == result.id ? result : existing,
        ],
      ),
    );
  }

  Future<void> _menu(BuildContext context, HighlightRule rule) async {
    final s = AppLocalizations.of(context);
    final p = settings.palette;
    final index = settings.highlights.rules.indexWhere(
      (item) => item.id == rule.id,
    );
    final action = await showDesignSheet<_RuleAction>(
      context,
      palette: p,
      builder: (sheet) {
        return SheetFrame(
          palette: p,
          transparency: settings.transparency,
          children: [
            _Caption(
              _ruleName(rule),
              '#${index + 1}',
              p,
              title: true,
              badge: true,
            ),
            SurfaceGroup(
              palette: p,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  rule.pattern,
                  style: TextStyle(fontFamily: settings.font),
                ),
              ),
            ),
            Row(
              spacing: 6,
              children: [
                for (final (action, title, icon, enabled) in [
                  (_RuleAction.edit, s.edit, 'edit', true),
                  (_RuleAction.up, s.moveUp, 'up', index > 0),
                  (
                    _RuleAction.down,
                    s.moveDown,
                    'down',
                    index + 1 < settings.highlights.rules.length,
                  ),
                  (_RuleAction.delete, s.delete, 'trash', true),
                ])
                  Expanded(
                    child: _MenuButton(
                      title: title,
                      icon: icon,
                      palette: p,
                      danger: action == _RuleAction.delete,
                      onTap: enabled
                          ? () => Navigator.pop(sheet, action)
                          : null,
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
    if (!context.mounted || action == null) return;
    if (action == _RuleAction.edit) return _edit(context, rule);
    final config = settings.highlights;
    final rules = config.rules.toList();
    final current = rules.indexWhere((item) => item.id == rule.id);
    if (current < 0) return;
    final target = current + (action == _RuleAction.up ? -1 : 1);
    if (action == _RuleAction.delete) {
      rules.removeAt(current);
    } else if (target >= 0 && target < rules.length) {
      rules.insert(target, rules.removeAt(current));
    }
    await _save(context, settings, config.copyWith(rules: rules));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: settings,
    builder: (context, _) {
      final p = settings.palette;
      final s = AppLocalizations.of(context);
      final config = settings.highlights;
      final rules = config.rules;
      final canAdd = rules.length < maxHighlightRules;
      return _Page(
        p: p,
        header: PageHeader(
          title: s.terminalHighlights,
          palette: p,
          backLabel: backLabel,
          compactSides: true,
          onBack: () => Navigator.pop(context),
          trailing: TextAction(
            '+ ${s.add}',
            palette: p,
            onPressed: canAdd ? () => _edit(context) : null,
          ),
        ),
        children: [
          _LivePreview(settings, config),
          SurfaceGroup(
            palette: p,
            child: _rows(p, [
              _switch(
                p,
                s.highlightCustom,
                config.custom,
                (v) => _save(
                  context,
                  settings,
                  settings.highlights.copyWith(custom: v),
                ),
              ),
              _switch(
                p,
                s.highlightSemantic,
                config.semantic,
                (v) => _save(
                  context,
                  settings,
                  settings.highlights.copyWith(semantic: v),
                ),
              ),
              if (config.semantic)
                _segments(
                  p,
                  s.highlightScheme,
                  config.mode,
                  [
                    (SemanticMode.balanced, s.highlightBalanced),
                    (SemanticMode.conservative, s.highlightConservative),
                  ],
                  (v) => _save(
                    context,
                    settings,
                    settings.highlights.copyWith(mode: v),
                  ),
                ),
            ]),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                child: _Caption(
                  s.highlightPriority,
                  '${s.highlightTopFirst} · ${rules.length}/$maxHighlightRules',
                  p,
                ),
              ),
              SurfaceGroup(
                palette: p,
                child: rules.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          spacing: 8,
                          children: [
                            Text(
                              s.highlightNoRules,
                              style: TextStyle(color: p.muted),
                              textAlign: TextAlign.center,
                            ),
                            ActionButton(
                              label: s.highlightNew,
                              icon: 'plus',
                              palette: p,
                              height: 36,
                              primary: true,
                              onPressed: () => _edit(context),
                            ),
                          ],
                        ),
                      )
                    : _rows(p, [
                        for (final (i, rule) in rules.indexed)
                          _RuleRow(
                            index: i,
                            rule: rule,
                            palette: p,
                            onEdit: () => _edit(context, rule),
                            onMenu: () => _menu(context, rule),
                            onEnabled: (v) =>
                                _toggleRule(context, settings, rule.id, v),
                          ),
                      ], inset: 52),
              ),
            ],
          ),
        ],
      );
    },
  );
}

enum _RuleAction { edit, up, down, delete }

Future<void> _toggleRule(
  BuildContext context,
  AppSettings settings,
  String id,
  bool value,
) {
  final config = settings.highlights;
  return _save(
    context,
    settings,
    config.copyWith(
      rules: [
        for (final rule in config.rules)
          rule.id == id ? rule.copyWith(enabled: value) : rule,
      ],
    ),
  );
}

class HighlightSessionSheet extends StatelessWidget {
  const HighlightSessionSheet({
    super.key,
    required this.settings,
    required this.getOverride,
    required this.setOverride,
  });
  final AppSettings settings;
  final ({bool custom, bool semantic, SemanticMode mode})? Function()
  getOverride;
  final ValueChanged<({bool custom, bool semantic, SemanticMode mode})?>
  setOverride;

  @override
  Widget build(BuildContext context) => StatefulBuilder(
    builder: (_, redraw) => ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final s = AppLocalizations.of(context);
        final p = settings.palette;
        final config = settings.highlights;
        final override = getOverride();
        final custom = override?.custom ?? config.custom;
        final semantic = override?.semantic ?? config.semantic;
        final mode = override?.mode ?? config.mode;
        return SheetFrame(
          palette: p,
          transparency: settings.transparency,
          children: [
            _Caption(
              s.terminalHighlights,
              override == null ? s.highlightGlobal : s.highlightSession,
              p,
              title: true,
              badge: override != null,
            ),
            SurfaceGroup(
              palette: p,
              child: _rows(p, [
                _switch(
                  p,
                  s.highlightCustom,
                  custom,
                  (v) => redraw(
                    () => setOverride((
                      custom: v,
                      semantic: semantic,
                      mode: mode,
                    )),
                  ),
                ),
                _switch(
                  p,
                  s.highlightSemantic,
                  semantic,
                  (v) => redraw(
                    () =>
                        setOverride((custom: custom, semantic: v, mode: mode)),
                  ),
                ),
              ]),
            ),
            if (config.rules.isNotEmpty)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 184),
                child: ListView.separated(
                  primary: false,
                  shrinkWrap: true,
                  itemCount: config.rules.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 4),
                  itemBuilder: (context, index) {
                    final rule = config.rules[index];
                    final name = _ruleName(rule);
                    return Material(
                      color: p.colors['ui-inset-well'],
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Row(
                          spacing: 6,
                          children: [
                            _Tag('#${index + 1}', p),
                            Expanded(
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (rule.name.isNotEmpty)
                              Flexible(
                                child: Text(
                                  rule.pattern,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontFamily: settings.font,
                                    color: p.muted,
                                  ),
                                ),
                              ),
                            CompactSwitch(
                              value: rule.enabled,
                              label: name,
                              palette: p,
                              onChanged: (v) =>
                                  _toggleRule(context, settings, rule.id, v),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            Row(
              spacing: 8,
              children: [
                Expanded(
                  child: ActionButton(
                    label: override == null ? s.close : s.highlightReset,
                    palette: p,
                    onPressed: override == null
                        ? () => Navigator.pop(context)
                        : () => redraw(() => setOverride(null)),
                  ),
                ),
                Expanded(
                  child: ActionButton(
                    label: s.highlightManage,
                    palette: p,
                    primary: true,
                    onPressed: () => Navigator.pop(context, true),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    ),
  );
}
