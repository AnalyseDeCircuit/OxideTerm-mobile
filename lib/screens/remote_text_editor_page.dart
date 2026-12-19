import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../design/app_palette.dart';
import '../design/components.dart';
import '../design/page_parts.dart';
import '../files/remote_text_document.dart';
import '../l10n/generated/app_localizations.dart';
import '../settings/app_settings.dart';
import 'connection_sheets.dart';

/// Full-screen remote text preview and editor aligned with desktop OxideTerm.
///
/// Opens in read-only preview by default (or edit mode when [initialEdit] is
/// true) and transitions in place without recreating the text controller.
class RemoteTextEditorPage extends StatefulWidget {
  const RemoteTextEditorPage({
    super.key,
    required this.path,
    required this.service,
    required this.settings,
    this.initialEdit = false,
    this.onDownload,
  });

  final String path;
  final RemoteTextService service;
  final AppSettings settings;
  final bool initialEdit;
  final VoidCallback? onDownload;

  @override
  State<RemoteTextEditorPage> createState() => _RemoteTextEditorPageState();
}

class _RemoteTextEditorPageState extends State<RemoteTextEditorPage> {
  late final _CodeHighlightController _controller;
  final _undoController = UndoHistoryController();
  final _focusNode = FocusNode();
  final _findController = TextEditingController();
  final _replaceController = TextEditingController();

  RemoteTextDocument? _document;
  String _initialText = '';
  String _observedText = '';
  bool _loading = true;
  RemoteTextException? _loadError;

  late bool _editing = widget.initialEdit;
  bool _saving = false;
  bool _wordWrap = true;
  bool _showFind = false;
  bool _showReplace = false;
  bool _networkError = false;
  String? _saveError;
  String? _saveNotice;

  List<(int, int)> _matches = const [];
  int _matchIndex = -1;

  bool get _dirty => _document != null && _controller.text != _initialText;
  AppPalette get _palette => widget.settings.palette;

  @override
  void initState() {
    super.initState();
    _controller = _CodeHighlightController(palette: _palette);
    _controller.addListener(_onControllerChanged);
    _findController.addListener(_recomputeMatches);
    unawaited(_load());
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    _undoController.dispose();
    _focusNode.dispose();
    _findController.dispose();
    _replaceController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final doc = await widget.service.load(widget.path);
      if (!mounted) return;
      _document = doc;
      _initialText = doc.text;
      _observedText = doc.text;
      _controller.text = doc.text;
      setState(() {
        _loading = false;
        _saveError = null;
        _networkError = false;
        _saveNotice = null;
      });
      if (_editing) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _focusNode.requestFocus();
        });
      }
    } on RemoteTextException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = e;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = const RemoteTextException(RemoteTextErrorKind.io);
      });
    }
  }

  void _onControllerChanged() {
    final text = _controller.text;
    final contentChanged = text != _observedText;
    if (contentChanged) {
      _observedText = text;
      // Match desktop: only real text edits clear a previous save error.
      _saveError = null;
      _networkError = false;
      _saveNotice = null;
      if (_showFind) _recomputeMatches(notify: false);
    }
    if (mounted) setState(() {});
  }

  void _enterEdit() {
    if (_document == null || _editing) return;
    setState(() {
      _editing = true;
      _saveNotice = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  void _enterPreview() {
    if (!_editing) return;
    _focusNode.unfocus();
    setState(() {
      _editing = false;
      _showReplace = false;
    });
  }

  Future<bool> _save({bool forceOverwrite = false}) async {
    final doc = _document;
    if (doc == null || _saving || !_dirty) return false;
    setState(() {
      _saving = true;
      _saveError = null;
      _networkError = false;
      _saveNotice = null;
    });
    try {
      final result = await widget.service.save(
        doc,
        _controller.text,
        forceOverwrite: forceOverwrite,
      );
      if (!mounted) return false;
      final s = AppLocalizations.of(context);
      _document = doc.copyWith(text: _controller.text, version: result.version);
      _initialText = _controller.text;
      _observedText = _controller.text;
      setState(() {
        _saving = false;
        _saveNotice = result.atomicWrite ? s.editorSaved : s.editorSavedDirect;
      });
      return true;
    } on RemoteTextException catch (e) {
      if (!mounted) return false;
      if (e.kind == RemoteTextErrorKind.conflict) {
        setState(() => _saving = false);
        final overwrite = await _confirmConflict();
        if (overwrite && mounted) {
          return _save(forceOverwrite: true);
        }
        return false;
      }
      final s = AppLocalizations.of(context);
      setState(() {
        _saving = false;
        _networkError = e.kind == RemoteTextErrorKind.network;
        _saveError = _errorText(s, e);
      });
      return false;
    } catch (_) {
      if (!mounted) return false;
      final s = AppLocalizations.of(context);
      setState(() {
        _saving = false;
        _saveError = s.saveFailed;
      });
      return false;
    }
  }

  Future<bool> _confirmConflict() async {
    final s = AppLocalizations.of(context);
    final p = _palette;
    final choice = await showDesignSheet<bool>(
      context,
      palette: p,
      builder: (ctx) => SheetFrame(
        palette: p,
        transparency: widget.settings.transparency,
        children: [
          sheetTitle(s.fileConflict, p, badge: p.name),
          sheetNote(s.editorConflict, p),
          sheetActions([
            ActionButton(
              label: s.cancel,
              palette: p,
              onPressed: () => Navigator.pop(ctx, false),
            ),
            ActionButton(
              label: s.editorOverwrite,
              palette: p,
              danger: true,
              onPressed: () => Navigator.pop(ctx, true),
            ),
          ]),
        ],
      ),
    );
    return choice == true;
  }

  Future<void> _handleBack() async {
    if (_saving) return;
    if (!_dirty) {
      if (mounted) Navigator.pop(context);
      return;
    }
    final s = AppLocalizations.of(context);
    final pal = _palette;
    final action = await showDesignSheet<String>(
      context,
      palette: pal,
      builder: (ctx) => SheetFrame(
        palette: pal,
        transparency: widget.settings.transparency,
        children: [
          sheetTitle(p.posix.basename(widget.path), pal),
          sheetNote(s.editorUnsavedConfirm, pal),
          sheetActions([
            ActionButton(
              label: s.cancel,
              palette: pal,
              onPressed: () => Navigator.pop(ctx, 'cancel'),
            ),
            ActionButton(
              label: s.editorDiscard,
              palette: pal,
              danger: true,
              filledDanger: false,
              onPressed: () => Navigator.pop(ctx, 'discard'),
            ),
            ActionButton(
              label: s.save,
              palette: pal,
              primary: true,
              onPressed: () => Navigator.pop(ctx, 'save'),
            ),
          ]),
        ],
      ),
    );
    if (!mounted) return;
    if (action == 'discard') {
      Navigator.pop(context);
    } else if (action == 'save') {
      final saved = await _save();
      if (saved && mounted) Navigator.pop(context);
    }
  }

  void _recomputeMatches({bool notify = true}) {
    final query = _findController.text;
    if (query.isEmpty) {
      _matches = const [];
      _matchIndex = -1;
      if (notify && mounted) setState(() {});
      return;
    }
    final lowerText = _controller.text.toLowerCase();
    final lowerQuery = query.toLowerCase();
    final found = <(int, int)>[];
    var offset = 0;
    while (offset < lowerText.length) {
      final idx = lowerText.indexOf(lowerQuery, offset);
      if (idx < 0) break;
      found.add((idx, idx + query.length));
      offset = idx + query.length;
    }
    _matches = found;
    if (found.isEmpty) {
      _matchIndex = -1;
    } else if (_matchIndex < 0 || _matchIndex >= found.length) {
      _matchIndex = 0;
    }
    if (notify && mounted) setState(() {});
  }

  void _stepMatch(int delta) {
    if (_matches.isEmpty) return;
    final next = (_matchIndex + delta) % _matches.length;
    final idx = next < 0 ? next + _matches.length : next;
    final (start, end) = _matches[idx];
    setState(() => _matchIndex = idx);
    _controller.selection = TextSelection(baseOffset: start, extentOffset: end);
    if (_editing) _focusNode.requestFocus();
  }

  void _replaceCurrent() {
    if (!_editing || _matches.isEmpty || _matchIndex < 0) return;
    final (start, end) = _matches[_matchIndex];
    final replacement = _replaceController.text;
    final next = _controller.text.replaceRange(start, end, replacement);
    _controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + replacement.length),
    );
    _recomputeMatches();
  }

  void _replaceAll() {
    if (!_editing || _matches.isEmpty) return;
    final replacement = _replaceController.text;
    final buffer = StringBuffer();
    var cursor = 0;
    for (final (start, end) in _matches) {
      buffer.write(_controller.text.substring(cursor, start));
      buffer.write(replacement);
      cursor = end;
    }
    buffer.write(_controller.text.substring(cursor));
    final next = buffer.toString();
    _controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    _recomputeMatches();
  }

  void _insertSnippet(String text) {
    if (!_editing) return;
    final value = _controller.value;
    final sel = value.selection;
    final start = sel.isValid ? sel.start : value.text.length;
    final end = sel.isValid ? sel.end : value.text.length;
    final next = value.text.replaceRange(start, end, text);
    _controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + text.length),
    );
    _focusNode.requestFocus();
  }

  (int line, int col) _cursorPosition() {
    final text = _controller.text;
    final offset = _controller.selection.isValid
        ? _controller.selection.baseOffset.clamp(0, text.length)
        : 0;
    var line = 1;
    var lastNewline = -1;
    for (var i = 0; i < offset; i++) {
      if (text.codeUnitAt(i) == 0x0A) {
        line++;
        lastNewline = i;
      }
    }
    return (line, offset - lastNewline);
  }

  String _errorText(AppLocalizations s, RemoteTextException error) =>
      switch (error.kind) {
        RemoteTextErrorKind.tooLarge => s.editorTooLarge,
        RemoteTextErrorKind.binary => s.previewBinary,
        RemoteTextErrorKind.encoding => s.editorEncodingUnsupported,
        RemoteTextErrorKind.conflict => s.editorConflict,
        RemoteTextErrorKind.permission => s.filePermissionDenied,
        RemoteTextErrorKind.missing => s.fileMissing,
        RemoteTextErrorKind.network => s.editorNetworkError,
        RemoteTextErrorKind.io => s.fileOperationFailed,
      };

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    final pal = _palette;
    final fileName = p.posix.basename(widget.path);
    final (line, col) = _cursorPosition();

    return PopScope(
      canPop: !_dirty && !_saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_handleBack());
      },
      child: Scaffold(
        backgroundColor: pal.colors['term-bg'],
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _topBar(s, pal, fileName),
              if (_showFind && _document != null) _findBar(s, pal),
              if (_saveError != null) _errorBanner(s, pal),
              Expanded(child: _body(s, pal)),
              if (_document != null && _editing) _accessoryBar(s, pal),
              if (_document != null) _statusBar(s, pal, line, col),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar(AppLocalizations s, AppPalette pal, String fileName) =>
      Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: pal.background,
          border: Border(bottom: BorderSide(color: pal.hairline, width: .5)),
        ),
        child: Row(
          children: [
            SmallIconButton(
              icon: 'back',
              label: s.close,
              onPressed: _saving ? null : _handleBack,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: widget.settings.font,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: pal.ink,
                          ),
                        ),
                      ),
                      if (_dirty) ...[
                        const SizedBox(width: 5),
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: pal.accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    _saving
                        ? s.editorSaving
                        : _saveNotice ?? p.posix.dirname(widget.path),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: _saveNotice != null ? pal.accent : pal.muted,
                    ),
                  ),
                ],
              ),
            ),
            if (_document != null) ...[
              SmallIconButton(
                icon: 'search',
                label: s.editorFindHint,
                color: _showFind ? pal.accent : pal.muted,
                onPressed: () {
                  setState(() {
                    _showFind = !_showFind;
                    if (!_showFind) _showReplace = false;
                  });
                },
              ),
              if (!_editing)
                TextAction(
                  s.edit,
                  palette: pal,
                  compact: true,
                  onPressed: _enterEdit,
                )
              else ...[
                TextAction(
                  s.editorPreview,
                  palette: pal,
                  compact: true,
                  onPressed: _saving ? null : _enterPreview,
                ),
                TextAction(
                  s.save,
                  palette: pal,
                  compact: true,
                  onPressed: !_dirty || _saving ? null : () => _save(),
                ),
              ],
            ],
          ],
        ),
      );

  Widget _findBar(AppLocalizations s, AppPalette pal) => Container(
    padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
    decoration: BoxDecoration(
      color: pal.background,
      border: Border(bottom: BorderSide(color: pal.hairline, width: .5)),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _findController,
                style: TextStyle(fontSize: 13, color: pal.ink),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: s.editorFindHint,
                  hintStyle: TextStyle(fontSize: 13, color: pal.muted),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 6),
                ),
              ),
            ),
            if (_findController.text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  _matches.isEmpty
                      ? '0/0'
                      : '${_matchIndex + 1}/${_matches.length}',
                  style: TextStyle(
                    fontSize: 12,
                    fontFamily: monoFont(context),
                    color: pal.muted,
                  ),
                ),
              ),
            SmallIconButton(
              icon: 'up',
              width: 28,
              iconSize: 13,
              label: s.terminalFindPrevious,
              onPressed: _matches.isEmpty ? null : () => _stepMatch(-1),
            ),
            SmallIconButton(
              icon: 'down',
              width: 28,
              iconSize: 13,
              label: s.terminalFindNext,
              onPressed: _matches.isEmpty ? null : () => _stepMatch(1),
            ),
            if (_editing)
              TextAction(
                s.editorReplace,
                palette: pal,
                compact: true,
                onPressed: () => setState(() => _showReplace = !_showReplace),
              ),
            SmallIconButton(
              icon: 'close',
              width: 28,
              iconSize: 13,
              label: s.close,
              onPressed: () => setState(() {
                _showFind = false;
                _showReplace = false;
              }),
            ),
          ],
        ),
        if (_editing && _showReplace) ...[
          Hairline(palette: pal),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _replaceController,
                  style: TextStyle(fontSize: 13, color: pal.ink),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: s.editorReplaceHint,
                    hintStyle: TextStyle(fontSize: 13, color: pal.muted),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 6),
                  ),
                ),
              ),
              TextAction(
                s.editorReplace,
                palette: pal,
                compact: true,
                onPressed: _matches.isEmpty ? null : _replaceCurrent,
              ),
              TextAction(
                s.editorReplaceAll,
                palette: pal,
                compact: true,
                onPressed: _matches.isEmpty ? null : _replaceAll,
              ),
            ],
          ),
        ],
      ],
    ),
  );

  Widget _errorBanner(AppLocalizations s, AppPalette pal) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    color: pal.colors['danger-soft'],
    child: Row(
      children: [
        Expanded(
          child: Text(
            _saveError!,
            style: TextStyle(fontSize: 12.5, color: pal.colors['danger']),
          ),
        ),
        if (_networkError)
          TextAction(
            s.editorRetry,
            palette: pal,
            compact: true,
            onPressed: _saving ? null : () => _save(),
          ),
      ],
    ),
  );

  Widget _body(AppLocalizations s, AppPalette pal) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _errorText(s, _loadError!),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: pal.secondary),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  if (_loadError!.kind == RemoteTextErrorKind.network)
                    ActionButton(
                      label: s.editorRetry,
                      palette: pal,
                      primary: true,
                      onPressed: _load,
                    ),
                  if (widget.onDownload != null)
                    ActionButton(
                      label: s.downloadLocal,
                      palette: pal,
                      primary: _loadError!.kind != RemoteTextErrorKind.network,
                      icon: 'download',
                      onPressed: () {
                        Navigator.pop(context);
                        widget.onDownload!();
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final textStyle = TextStyle(
      fontFamily: widget.settings.font,
      fontSize: widget.settings.fontSize,
      height: 1.5,
      color: pal.colors['term-fg'],
    );
    final editor = TextField(
      controller: _controller,
      undoController: _undoController,
      focusNode: _focusNode,
      readOnly: !_editing,
      showCursor: _editing,
      maxLines: null,
      expands: _wordWrap,
      keyboardType: TextInputType.multiline,
      textInputAction: TextInputAction.newline,
      autocorrect: false,
      enableSuggestions: plainTextSuggestions,
      enableIMEPersonalizedLearning: false,
      smartDashesType: SmartDashesType.disabled,
      smartQuotesType: SmartQuotesType.disabled,
      style: textStyle,
      decoration: const InputDecoration(
        border: InputBorder.none,
        contentPadding: EdgeInsets.fromLTRB(14, 10, 14, 24),
        isCollapsed: true,
      ),
    );

    if (_wordWrap) return editor;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(width: 1400, child: SingleChildScrollView(child: editor)),
    );
  }

  Widget _accessoryBar(AppLocalizations s, AppPalette pal) {
    const snippets = [
      ('Tab', '  '),
      ('#', '#'),
      (':', ':'),
      ('=', '='),
      ('"', '"'),
      ("'", "'"),
      ('{', '{'),
      ('}', '}'),
      ('[', '['),
      (']', ']'),
      ('/', '/'),
      ('-', '-'),
      ('_', '_'),
    ];
    return ValueListenableBuilder<UndoHistoryValue>(
      valueListenable: _undoController,
      builder: (context, undoState, _) => Container(
        height: 40,
        decoration: BoxDecoration(
          color: pal.background,
          border: Border(top: BorderSide(color: pal.hairline, width: .5)),
        ),
        child: Row(
          children: [
            Expanded(
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                children: [
                  _keyPill(
                    label: s.editorUndo,
                    pal: pal,
                    onTap: undoState.canUndo ? _undoController.undo : null,
                  ),
                  const SizedBox(width: 6),
                  _keyPill(
                    label: s.editorRedo,
                    pal: pal,
                    onTap: undoState.canRedo ? _undoController.redo : null,
                  ),
                  const SizedBox(width: 8),
                  for (final (label, value) in snippets) ...[
                    _keyPill(
                      label: label,
                      pal: pal,
                      mono: true,
                      onTap: () => _insertSnippet(value),
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
            SmallIconButton(
              icon: 'kbHide',
              label: s.hideKeyboard,
              onPressed: _focusNode.unfocus,
            ),
          ],
        ),
      ),
    );
  }

  Widget _keyPill({
    required String label,
    required AppPalette pal,
    bool mono = false,
    VoidCallback? onTap,
  }) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: pal.hairline, width: .5),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontFamily: mono ? monoFont(context) : null,
          color: onTap == null ? pal.muted.withValues(alpha: .45) : pal.ink,
        ),
      ),
    ),
  );

  Widget _statusBar(AppLocalizations s, AppPalette pal, int line, int col) =>
      Container(
        padding: EdgeInsets.fromLTRB(
          14,
          6,
          10,
          6 + MediaQuery.paddingOf(context).bottom,
        ),
        decoration: BoxDecoration(
          color: pal.background,
          border: Border(top: BorderSide(color: pal.hairline, width: .5)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                [
                  'Ln $line, Col $col',
                  'UTF-8',
                  _document!.lineEnding.label,
                  if (_dirty) s.editorModified,
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontFamily: monoFont(context),
                  color: pal.muted,
                ),
              ),
            ),
            InkWell(
              onTap: () => setState(() => _wordWrap = !_wordWrap),
              borderRadius: BorderRadius.circular(100),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _wordWrap ? pal.colors['accent-soft'] : null,
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Text(
                  s.editorWrap,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: _wordWrap ? pal.accent : pal.muted,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}

/// Lightweight config/code syntax highlighter that preserves IME composition.
class _CodeHighlightController extends TextEditingController {
  _CodeHighlightController({required this.palette});
  final AppPalette palette;

  static const _maxHighlightChars = 256 * 1024;
  static final _tokenPattern = RegExp(
    r'(#[^\n]*|//[^\n]*|"(?:\\.|[^"\\])*"|'
    r"'(?:\\.|[^'\\])*'|"
    r'^[ \t]*[A-Za-z0-9_.-]+(?=\s*[:=]))',
    multiLine: true,
  );

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    if (text.length > _maxHighlightChars ||
        (withComposing &&
            value.composing.isValid &&
            !value.composing.isCollapsed)) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }
    final spans = <InlineSpan>[];
    var last = 0;
    for (final match in _tokenPattern.allMatches(text)) {
      if (match.start > last) {
        spans.add(TextSpan(text: text.substring(last, match.start)));
      }
      final token = match.group(0)!;
      final color = token.startsWith('#') || token.startsWith('//')
          ? palette.muted
          : token.startsWith('"') || token.startsWith("'")
          ? palette.colors['term-green']
          : palette.colors['term-cyan'];
      spans.add(
        TextSpan(
          text: token,
          style: TextStyle(color: color),
        ),
      );
      last = match.end;
    }
    if (last < text.length) {
      spans.add(TextSpan(text: text.substring(last)));
    }
    return TextSpan(style: style, children: spans);
  }
}
