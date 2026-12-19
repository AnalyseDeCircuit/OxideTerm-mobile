import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../design/app_palette.dart';
import '../design/components.dart';
import '../design/page_parts.dart' show plainTextSuggestions;
import '../l10n/generated/app_localizations.dart';
import '../terminal/highlight.dart' show maxHighlightPattern;
import '../terminal/terminal_find.dart';

class TerminalFindBar extends StatefulWidget {
  const TerminalFindBar({
    super.key,
    required this.find,
    required this.palette,
    required this.onClose,
  });
  final TerminalFind find;
  final AppPalette palette;
  final VoidCallback onClose;

  @override
  State<TerminalFindBar> createState() => _TerminalFindBarState();
}

class _TerminalFindBarState extends State<TerminalFindBar> {
  final _field = TextEditingController();
  final _focus = FocusNode();
  bool _caseSensitive = true, _regex = false;

  void _update() => widget.find.setQuery(
    _field.text,
    caseSensitive: _caseSensitive,
    regex: _regex,
  );

  @override
  void dispose() {
    _focus.dispose();
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context),
        p = widget.palette,
        find = widget.find;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
      },
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: p.surface,
          border: Border(bottom: BorderSide(color: p.hairline, width: .5)),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 8, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _field,
                      focusNode: _focus,
                      autofocus: true,
                      maxLines: 1,
                      autocorrect: false,
                      enableSuggestions: plainTextSuggestions,
                      enableIMEPersonalizedLearning: false,
                      inputFormatters: [
                        FilteringTextInputFormatter.singleLineFormatter,
                      ],
                      textInputAction: TextInputAction.search,
                      onChanged: (_) => _update(),
                      onSubmitted: (_) => _focus.unfocus(),
                      style: TextStyle(
                        fontFamily: monoFont(context),
                        fontSize: 14,
                        color: p.ink,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: s.findInTerminal,
                        hintStyle: TextStyle(color: p.secondary),
                        prefixIcon: Center(
                          widthFactor: 1,
                          child: DesignIcon('search', color: p.secondary),
                        ),
                        prefixIconConstraints: const BoxConstraints.tightFor(
                          width: 36,
                        ),
                        constraints: const BoxConstraints(minHeight: 44),
                        filled: true,
                        fillColor: p.colors['ui-inset-well'],
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(11),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(11),
                          borderSide: BorderSide(color: p.accent, width: .8),
                        ),
                      ),
                    ),
                  ),
                  SmallIconButton(
                    icon: 'close',
                    label: s.close,
                    width: 44,
                    onPressed: widget.onClose,
                  ),
                ],
              ),
              ListenableBuilder(
                listenable: find,
                builder: (context, _) {
                  final problem = switch (find.problem) {
                    FindProblem.invalid => s.highlightInvalid,
                    FindProblem.matchesEmpty => s.highlightEmptyMatch,
                    FindProblem.tooLong => s.highlightTooLong(
                      maxHighlightPattern,
                    ),
                    null => null,
                  };
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          _FindToggle(
                            text: 'Aa',
                            label: s.highlightCase,
                            selected: _caseSensitive,
                            palette: p,
                            onPressed: () {
                              setState(() => _caseSensitive = !_caseSensitive);
                              _update();
                            },
                          ),
                          _FindToggle(
                            text: '.*',
                            label: s.highlightRegex,
                            selected: _regex,
                            palette: p,
                            onPressed: () {
                              setState(() => _regex = !_regex);
                              _update();
                            },
                          ),
                          Expanded(
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                !find.hasQuery || problem != null
                                    ? ''
                                    : find.waiting
                                    ? s.terminalFindProgress
                                    : find.count == 0
                                    ? (find.partial
                                          ? s.terminalFindPartial
                                          : s.terminalFindNone)
                                    : '${s.sessionPosition(find.current, find.count)}${find.partial ? '+' : ''}',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: p.secondary,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                          SmallIconButton(
                            icon: 'up',
                            label: s.terminalFindPrevious,
                            width: 44,
                            onPressed: find.count > 0
                                ? () => find.move(-1)
                                : null,
                          ),
                          SmallIconButton(
                            icon: 'down',
                            label: s.terminalFindNext,
                            width: 44,
                            onPressed: find.count > 0
                                ? () => find.move(1)
                                : null,
                          ),
                        ],
                      ),
                      if (problem != null)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            start: 6,
                            end: 8,
                            bottom: 8,
                          ),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              problem,
                              style: TextStyle(
                                color: p.colors['danger'],
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FindToggle extends StatelessWidget {
  const _FindToggle({
    required this.text,
    required this.label,
    required this.selected,
    required this.palette,
    required this.onPressed,
  });
  final String text, label;
  final bool selected;
  final AppPalette palette;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: IconButton(
      tooltip: label,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        minimumSize: const Size.square(44),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: Container(
        alignment: Alignment.center,
        width: 34,
        height: 28,
        decoration: BoxDecoration(
          color: selected ? palette.selection : null,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontFamily: monoFont(context),
            fontSize: 14,
            color: selected ? palette.ink : palette.secondary,
          ),
        ),
      ),
    ),
  );
}
