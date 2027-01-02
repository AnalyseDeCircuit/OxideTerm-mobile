import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xterm/xterm.dart';

import '../design/app_palette.dart';
import '../design/components.dart';
import '../design/page_parts.dart';
import '../design/motion.dart';
import '../design/terminal_background.dart';
import '../l10n/generated/app_localizations.dart';
import '../workspace/session_info.dart';
import '../workspace/quick_command.dart';
import '../terminal/highlight.dart';
import '../terminal/highlight_decorations.dart';
import '../terminal/mobile_terminal.dart';
import '../terminal/terminal_find.dart';
import '../terminal/terminal_tools.dart';
import 'connection_sheets.dart' show sheetActions, sheetNote, sheetTitle;
import 'session_popover.dart';
import 'terminal_find_bar.dart';
import 'quick_commands.dart';

class TerminalPage extends StatefulWidget {
  const TerminalPage({
    super.key,
    required this.session,
    required this.sessions,
    this.terminal,
    this.liveTerminal,
    this.background,
    this.backgroundStrength = 0,
    this.backgroundFit = TerminalBackgroundFit.cover,
    this.backgroundAlignment = Alignment.center,
    this.transferActive = false,
    this.transferBar,
    this.fontSize = 13,
    this.cursorType = TerminalCursorType.block,
    this.cursorBlink = false,
    this.statusMessage,
    required this.palette,
    required this.transparency,
    required this.onBack,
    this.onInput,
    this.onMoveCursor,
    this.expandedKeys = false,
    this.hardwareKeyboard = false,
    this.onSwitch,
    this.onCloseSession,
    this.onReconnect,
    this.onDisconnect,
    this.onTunnels,
    this.highlights = const HighlightSettings(),
    this.onHighlights,
    this.onQuickCommand,
    this.microconEnabled = false,
    this.onToggleMicrocon,
    this.tunnelCount = 0,
    this.onNewTerminal,
    this.onNewConnection,
    this.onToggleKeyboard,
    this.sidePanel,
    this.sidePanelOpen = false,
    this.onToggleSidePanel,
    this.onFontSizeStep,
  });
  final TerminalSessionInfo session;
  final List<TerminalSessionInfo> sessions;
  final Widget? terminal;
  final MobileTerminal? liveTerminal;
  final File? background;
  final double backgroundStrength;
  final TerminalBackgroundFit backgroundFit;
  final Alignment backgroundAlignment;
  final bool transferActive;
  final Widget? transferBar;
  final double fontSize;
  final TerminalCursorType cursorType;
  final bool cursorBlink;
  final String? statusMessage;
  final AppPalette palette;
  final double transparency;
  final VoidCallback onBack;
  final ValueChanged<String>? onInput;
  final void Function(int, int)? onMoveCursor;
  final bool expandedKeys, hardwareKeyboard;
  final int tunnelCount;
  final HighlightSettings highlights;
  final Future<QuickCommand?> Function()? onQuickCommand;
  final bool microconEnabled;
  final VoidCallback? onToggleMicrocon;
  final ValueChanged<TerminalSessionInfo>? onSwitch, onCloseSession;
  final VoidCallback? onReconnect,
      onDisconnect,
      onTunnels,
      onHighlights,
      onNewTerminal,
      onNewConnection,
      onToggleKeyboard,
      onToggleSidePanel;
  final Widget? sidePanel;
  final bool sidePanelOpen;
  final ValueChanged<double>? onFontSizeStep;
  @override
  State<TerminalPage> createState() => _TerminalPageState();
}

class _TerminalPageState extends State<TerminalPage> {
  late bool _expanded = widget.expandedKeys;
  int _ctrl = 0, _alt = 0;
  String? _popover, _paste;
  double _dx = 0, _dy = 0, _dialOffset = 0;
  bool _scrubbing = false;
  final _viewKey = GlobalKey<TerminalViewState>();
  final _focus = FocusNode();
  final _selection = TerminalController();
  late final _decorations = HighlightDecorations(_selection);
  final _scroll = ScrollController();
  TerminalFind? _find;
  QuickCommand? _commandDraft;
  Buffer? _selectionBuffer;
  CellAnchor? _pendingOrigin;
  bool get _selecting => _selectionBuffer != null;
  AppPalette get p => widget.palette;
  AppLocalizations get s => AppLocalizations.of(context);
  bool get _hasLocalInput => _find != null || _commandDraft != null;
  bool get _canInput => !_hasLocalInput && _terminalAvailable;
  bool get _terminalAvailable =>
      !widget.transferActive &&
      widget.session.status == ConnectionStatus.connected &&
      !widget.session.exited;

  @override
  void initState() {
    super.initState();
    _decorations.update(widget.highlights, p, widget.liveTerminal);
    widget.liveTerminal?.modifiers.addListener(_modifiersChanged);
    widget.liveTerminal?.addListener(_terminalChanged);
  }

  void _modifiersChanged() {
    if (!mounted) return;
    setState(() {
      _ctrl = widget.liveTerminal!.modifiers.value.$1;
      _alt = widget.liveTerminal!.modifiers.value.$2;
    });
  }

  void _setCtrl(int value) {
    if (!_canInput || _selecting) return;
    if (widget.liveTerminal != null) {
      widget.liveTerminal!.setCtrl(value);
    } else {
      setState(() => _ctrl = value);
    }
  }

  void _setAlt(int value) {
    if (!_canInput || _selecting) return;
    if (widget.liveTerminal != null) {
      widget.liveTerminal!.setAlt(value);
    } else {
      setState(() => _alt = value);
    }
  }

  @override
  void didUpdateWidget(TerminalPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _decorations.update(widget.highlights, p, widget.liveTerminal);
    if (oldWidget.liveTerminal != widget.liveTerminal) {
      oldWidget.liveTerminal?.modifiers.removeListener(_modifiersChanged);
      widget.liveTerminal?.modifiers.addListener(_modifiersChanged);
      oldWidget.liveTerminal?.removeListener(_terminalChanged);
      widget.liveTerminal?.addListener(_terminalChanged);
    }
    if (oldWidget.session.id != widget.session.id ||
        oldWidget.liveTerminal != widget.liveTerminal) {
      if (_find != null) {
        _disposeFind();
        _selection.setSuspendPointerInput(false);
      }
    }
    if (oldWidget.session.id != widget.session.id ||
        oldWidget.liveTerminal != widget.liveTerminal ||
        widget.hardwareKeyboard) {
      _leaveSelection(rebuild: false);
    }
    if (_commandDraft != null &&
        (oldWidget.session.id != widget.session.id ||
            oldWidget.liveTerminal != widget.liveTerminal ||
            !_terminalAvailable)) {
      _commandDraft = null;
      _selection.setSuspendPointerInput(false);
    }
    if (oldWidget.session.id != widget.session.id || !_canInput) {
      _ctrl = 0;
      _alt = 0;
      _paste = null;
      _popover = null;
      // Clear on leaving a session as well as on transport loss.
      oldWidget.liveTerminal?.clearModifiers();
      widget.liveTerminal?.clearModifiers();
      _focus.unfocus();
    }
    if (!oldWidget.transferActive && widget.transferActive) {
      _viewKey.currentState?.hideSelectionToolbar();
    }
  }

  @override
  void dispose() {
    widget.liveTerminal?.modifiers.removeListener(_modifiersChanged);
    widget.liveTerminal?.removeListener(_terminalChanged);
    _pendingOrigin?.dispose();
    _decorations.dispose();
    _disposeFind();
    _selection.dispose();
    _scroll.dispose();
    _focus.dispose();
    _paste = null;
    super.dispose();
  }

  void _openFind() {
    final terminal = widget.liveTerminal;
    if (terminal == null || _find != null) return;
    _leaveSelection();
    _viewKey.currentState?.unFocus();
    _viewKey.currentState?.hideSelectionToolbar();
    final find = TerminalFind(terminal, reveal: _revealSearchRow);
    find.addListener(_selection.refreshDecorations);
    _selection.searchMarks = find.visibleMarks;
    _selection.setSuspendPointerInput(true);
    setState(() {
      _find = find;
      _popover = null;
      _paste = null;
    });
  }

  void _disposeFind() {
    _find?.dispose();
    _find = null;
    _selection.searchMarks = null;
  }

  Future<void> _openQuickCommands() async {
    final picker = widget.onQuickCommand;
    if (picker == null || !_canInput) return;
    final session = widget.session.id, terminal = widget.liveTerminal;
    _leaveSelection();
    _viewKey.currentState?.unFocus();
    setState(() {
      _popover = null;
      _paste = null;
    });
    final command = await picker();
    if (!mounted ||
        !_canInput ||
        widget.session.id != session ||
        !identical(widget.liveTerminal, terminal) ||
        command == null ||
        !command.appliesTo(widget.session.host.id) ||
        !QuickCommand.canInsert(command.body)) {
      return;
    }
    _selection.setSuspendPointerInput(true);
    setState(() => _commandDraft = command);
  }

  void _closeCommandDraft() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _commandDraft = null;
      _popover = null;
    });
    _selection.setSuspendPointerInput(false);
  }

  void _insertCommand(String text) {
    if (_commandDraft == null ||
        !_terminalAvailable ||
        !QuickCommand.canInsert(text)) {
      return;
    }
    _closeCommandDraft();
    _pasteText(text);
  }

  void _back() {
    if (_commandDraft != null) {
      _closeCommandDraft();
    } else if (_find != null) {
      _closeFind();
    } else {
      widget.onBack();
    }
  }

  void _closeFind() {
    setState(() {
      _disposeFind();
      _popover = null;
    });
    _selection.setSuspendPointerInput(false);
  }

  void _revealSearchRow(BufferLine row) {
    final find = _find;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !identical(_find, find) ||
          !row.attached ||
          !_scroll.hasClients ||
          !_scroll.position.hasContentDimensions) {
        return;
      }
      final render = _viewKey.currentState?.laidOutRenderTerminal;
      final buffer = widget.liveTerminal?.buffer;
      if (render == null ||
          buffer == null ||
          row.index < 0 ||
          row.index >= buffer.lines.length ||
          !identical(buffer.lines[row.index], row)) {
        return;
      }
      _scroll.jumpTo(render.scrollOffsetForRow(row.index));
    });
  }

  void _send(String key) {
    if (!_canInput || _selecting) return;
    if (widget.liveTerminal != null) {
      widget.liveTerminal!.press(key);
      return;
    }
    final sequence = switch (key) {
      'Esc' => '\x1b',
      'Tab' => '\t',
      '↑' => '\x1b[A',
      '↓' => '\x1b[B',
      '←' => '\x1b[D',
      '→' => '\x1b[C',
      'Home' => '\x1b[H',
      'End' => '\x1b[F',
      '^C' => '\x03',
      '^B' => '\x02',
      _ => key,
    };
    var value = sequence;
    if (_ctrl > 0 && key.length == 1) {
      final code = key.toUpperCase().codeUnitAt(0);
      if (code >= 64 && code <= 95) value = String.fromCharCode(code - 64);
    }
    if (_alt > 0) value = '\x1b$value';
    widget.onInput?.call(value);
    setState(() {
      if (_ctrl == 1) _ctrl = 0;
      if (_alt == 1) _alt = 0;
    });
  }

  Future<void> _readClipboard() async {
    if (!_canInput || _selecting) return;
    final sessionId = widget.session.id;
    String? text;
    try {
      text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    } on PlatformException {
      return;
    }
    if (!mounted ||
        !_canInput ||
        _selecting ||
        sessionId != widget.session.id ||
        text == null) {
      return;
    }
    _offerPaste(text);
  }

  void _offerPaste(String text) {
    if (!_canInput || _selecting || text.isEmpty) return;
    if (text.contains('\n') || text.contains('\r')) {
      setState(() {
        _popover = null;
        _paste = text;
      });
    } else {
      _pasteText(text);
    }
  }

  void _pasteText(String text) {
    if (!_canInput || _selecting) return;
    if (widget.liveTerminal != null) {
      widget.liveTerminal!.paste(text);
    } else {
      widget.onInput?.call(text);
    }
  }

  void _move(int x, int y) {
    if (_selecting) {
      _extendSelection(x, y);
      return;
    }
    if (!_canInput) return;
    if (widget.liveTerminal != null) {
      widget.liveTerminal!.moveCursor(x, y);
    } else {
      widget.onMoveCursor?.call(x, y);
    }
  }

  void _terminalChanged() {
    if (_selecting &&
        !identical(_selectionBuffer, widget.liveTerminal?.buffer)) {
      _leaveSelection();
    }
  }

  void _toggleSelection() {
    if (_selecting) {
      _leaveSelection();
      return;
    }
    final buffer = widget.liveTerminal?.buffer;
    final view = _viewKey.currentState;
    final render = view?.laidOutRenderTerminal;
    if (buffer == null || buffer.height == 0 || render == null) return;
    view!.unFocus();
    view.hideSelectionToolbar();
    // Keep an existing touch selection. If the cursor is off-screen,
    // begin at the first visible row rather than jumping to the prompt.
    final cursor = render.cursorOffset;
    final origin = cursor.dy >= 0 && cursor.dy < render.size.height
        ? CellOffset(buffer.cursorX, buffer.absoluteCursorY)
        : render.getCellOffset(Offset.zero);
    setState(() {
      _selectionBuffer = buffer;
      _popover = null;
      _paste = null;
    });
    _selection.setSuspendPointerInput(true);
    if (_selection.selection == null) {
      _setSelectionOrigin(origin);
    } else {
      _showSelectionMenu();
    }
  }

  void _leaveSelection({bool rebuild = true}) {
    if (!_selecting) return;
    _selectionBuffer = null;
    _pendingOrigin?.dispose();
    _pendingOrigin = null;
    _scrubbing = false;
    _viewKey.currentState?.hideSelectionToolbar();
    _focus.unfocus();
    if (rebuild) {
      _selection.clearSelection();
      _selection.setSuspendPointerInput(false);
      setState(() {});
    } else {
      // Session updates run while the terminal view is being rebuilt.
      // Reset its selection after the old viewport has finished rebuilding.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _selecting) return;
        _selection.clearSelection();
        _selection.setSuspendPointerInput(false);
      });
    }
  }

  int _textBoundary(BufferLine line, int column, {bool forward = false}) {
    final x = column.clamp(0, line.getTrimmedLength());
    // A continuation cell has no independent character to select.
    if (x > 0 && line.getWidth(x - 1) == 2) return x + (forward ? 1 : -1);
    return x;
  }

  void _setSelectionOrigin(CellOffset cell) {
    _viewKey.currentState?.hideSelectionToolbar();
    final buffer = _selectionBuffer!;
    final line = buffer.lines[cell.y];
    final anchor = buffer.createAnchor(_textBoundary(line, cell.x), cell.y);
    _selection.setSelection(anchor, anchor, mode: SelectionMode.line);
  }

  void _onSelectionTapUp(TapUpDetails _, CellOffset cell) {
    if (!_selecting) return;
    // The terminal may clear its old selection as part of this tap. Set
    // the new origin after that gesture completes without moving the cursor.
    final buffer = _selectionBuffer;
    final anchor = buffer!.createAnchorFromOffset(cell);
    _pendingOrigin?.dispose();
    _pendingOrigin = anchor;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !identical(_pendingOrigin, anchor)) return;
      _pendingOrigin = null;
      if (identical(_selectionBuffer, buffer) && anchor.attached) {
        _setSelectionOrigin(anchor.offset);
      }
      anchor.dispose();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _extendSelection(int dx, int dy) {
    final buffer = _selectionBuffer;
    final render = _viewKey.currentState?.laidOutRenderTerminal;
    if (buffer == null ||
        !identical(buffer, widget.liveTerminal?.buffer) ||
        buffer.height == 0 ||
        render == null) {
      return;
    }
    if (_selection.selection == null) {
      _setSelectionOrigin(render.getCellOffset(Offset.zero));
    }
    final range = _selection.selection!;
    var end = range.end;
    if (dy != 0) {
      final y = (end.y + dy).clamp(0, buffer.height - 1);
      end = CellOffset(_textBoundary(buffer.lines[y], end.x), y);
    }
    for (var step = 0; step < dx.abs(); step++) {
      final line = buffer.lines[end.y];
      final x = _textBoundary(line, end.x);
      if (dx > 0) {
        if (x < line.getTrimmedLength()) {
          end = CellOffset(_textBoundary(line, x + 1, forward: true), end.y);
        } else if (end.y + 1 < buffer.height) {
          end = CellOffset(0, end.y + 1);
        }
      } else if (x > 0) {
        end = CellOffset(_textBoundary(line, x - 1), end.y);
      } else if (end.y > 0) {
        end = CellOffset(buffer.lines[end.y - 1].getTrimmedLength(), end.y - 1);
      }
    }
    if (end == range.end) return;
    _selection.setSelection(
      buffer.createAnchorFromOffset(range.begin),
      buffer.createAnchorFromOffset(end),
      mode: SelectionMode.line,
    );
    if (_scroll.hasClients && _scroll.position.hasContentDimensions) {
      final position = _scroll.position;
      final y = render.getOffset(end).dy;
      final delta = y < 0
          ? y
          : (y + render.cellSize.height - render.size.height).clamp(
              0.0,
              double.infinity,
            );
      if (delta != 0) {
        _scroll.jumpTo(
          (position.pixels + delta).clamp(
            position.minScrollExtent,
            position.maxScrollExtent,
          ),
        );
      }
    }
  }

  void _showSelectionMenu() {
    final buffer = _selectionBuffer;
    if (buffer == null || _selection.selection?.isCollapsed != false) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          !_scrubbing &&
          identical(_selectionBuffer, buffer) &&
          _selection.selection?.isCollapsed == false) {
        _viewKey.currentState?.showSelectionToolbar();
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _stepDial(int dx) {
    if (_selecting) _viewKey.currentState?.hideSelectionToolbar();
    _move(dx, 0);
    _showSelectionMenu();
  }

  Widget _liveView() {
    final c = p.colors;
    Color color(String name) => c[name]!;
    return TerminalView(
      widget.liveTerminal!,
      key: _viewKey,
      backgroundOpacity: widget.background == null ? 1 : 0,
      focusNode: _focus,
      controller: _selection,
      scrollController: _scroll,
      readOnly: !_canInput || _selecting,
      showToolbar: !_selecting,
      readOnlySystemMenu: _selecting || _hasLocalInput,
      onTapUp: _selecting ? _onSelectionTapUp : null,
      onKeyEvent: _selecting || _hasLocalInput
          ? (_, _) => KeyEventResult.handled
          : null,
      hardwareKeyboardOnly: widget.hardwareKeyboard,
      enableSuggestions: plainTextSuggestions,
      keyboardType: TextInputType.text,
      deleteDetection: true,
      keyboardAppearance: p.brightness,
      cursorType: widget.cursorType,
      cursorBlink:
          widget.cursorBlink && !MediaQuery.disableAnimationsOf(context),
      overrideTerminalCursor: true,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      textStyle: TerminalStyle(
        fontFamily: monoFont(context),
        fontSize: widget.fontSize,
        height: 1.52,
      ),
      onPaste: _selecting ? null : _readClipboard,
      onPasteText: _selecting ? null : _offerPaste,
      toolbarBuilder: _selecting
          ? (_, _, items) => items
                .where((item) => item.type == ContextMenuButtonType.copy)
                .toList()
          : null,
      onCopied: _selecting ? _leaveSelection : null,
      onCopyFailed: _selecting
          ? (_, _) {
              _showSelectionMenu();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(s.terminalCopyFailed),
                  behavior: SnackBarBehavior.floating,
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 110),
                  hitTestBehavior: HitTestBehavior.deferToChild,
                ),
              );
            }
          : null,
      theme: TerminalTheme(
        cursor: color('term-fg'),
        selectionCursor: p.accent,
        selection: _selecting ? p.accent.withValues(alpha: .3) : p.selection,
        foreground: color('term-fg'),
        background: color('term-bg'),
        black: color('term-bg'),
        white: color('term-fg'),
        red: color('term-red'),
        green: color('term-green'),
        yellow: color('term-yellow'),
        blue: color('term-blue'),
        magenta: color('term-magenta'),
        cyan: color('term-cyan'),
        brightBlack: color('term-muted'),
        brightWhite: color('term-fg'),
        brightRed: color('term-red'),
        brightGreen: color('term-green'),
        brightYellow: color('term-yellow'),
        brightBlue: color('term-blue'),
        brightMagenta: color('term-magenta'),
        brightCyan: color('term-cyan'),
        searchHitBackground: p.accent.withValues(alpha: .20),
        searchHitBackgroundCurrent: p.accent.withValues(alpha: .44),
        searchHitForeground: p.ink,
      ),
    );
  }

  Map<ShortcutActivator, VoidCallback> _shortcuts() {
    void switchIndex(int index) {
      if (index >= 0 && index < widget.sessions.length) {
        final target = widget.sessions[index];
        if (target.id != widget.session.id) {
          widget.onSwitch?.call(target);
        }
      }
    }

    return {
      // Meta (Cmd on iPadOS/macOS) never collides with terminal Ctrl sequences.
      // Ctrl+Shift provides an equivalent binding on Android/Windows keyboards.
      const SingleActivator(LogicalKeyboardKey.keyF, meta: true): _openFind,
      const SingleActivator(
        LogicalKeyboardKey.keyF,
        control: true,
        shift: true,
      ): _openFind,
      if (widget.onNewTerminal != null) ...{
        const SingleActivator(LogicalKeyboardKey.keyT, meta: true):
            widget.onNewTerminal!,
        const SingleActivator(
          LogicalKeyboardKey.keyT,
          control: true,
          shift: true,
        ): widget.onNewTerminal!,
      },
      if (widget.onCloseSession != null) ...{
        const SingleActivator(LogicalKeyboardKey.keyW, meta: true): () =>
            widget.onCloseSession!(widget.session),
        const SingleActivator(
          LogicalKeyboardKey.keyW,
          control: true,
          shift: true,
        ): () =>
            widget.onCloseSession!(widget.session),
      },
      if (widget.onFontSizeStep != null) ...{
        const SingleActivator(LogicalKeyboardKey.equal, meta: true): () =>
            widget.onFontSizeStep!(1),
        const SingleActivator(LogicalKeyboardKey.add, meta: true): () =>
            widget.onFontSizeStep!(1),
        const SingleActivator(LogicalKeyboardKey.minus, meta: true): () =>
            widget.onFontSizeStep!(-1),
        const SingleActivator(LogicalKeyboardKey.digit0, meta: true): () =>
            widget.onFontSizeStep!(0),
      },
      if (widget.onToggleSidePanel != null)
        const SingleActivator(LogicalKeyboardKey.backslash, meta: true):
            widget.onToggleSidePanel!,
      const SingleActivator(LogicalKeyboardKey.digit1, meta: true): () =>
          switchIndex(0),
      const SingleActivator(LogicalKeyboardKey.digit2, meta: true): () =>
          switchIndex(1),
      const SingleActivator(LogicalKeyboardKey.digit3, meta: true): () =>
          switchIndex(2),
      const SingleActivator(LogicalKeyboardKey.digit4, meta: true): () =>
          switchIndex(3),
      const SingleActivator(LogicalKeyboardKey.digit5, meta: true): () =>
          switchIndex(4),
      const SingleActivator(LogicalKeyboardKey.digit6, meta: true): () =>
          switchIndex(5),
      const SingleActivator(LogicalKeyboardKey.digit7, meta: true): () =>
          switchIndex(6),
      const SingleActivator(LogicalKeyboardKey.digit8, meta: true): () =>
          switchIndex(7),
      const SingleActivator(LogicalKeyboardKey.digit9, meta: true): () =>
          switchIndex(8),
    };
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_hasLocalInput,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && _hasLocalInput) _back();
    },
    child: CallbackShortcuts(
      bindings: _shortcuts(),
      child: Focus(autofocus: true, child: _buildPage(context)),
    ),
  );

  Widget _buildPage(BuildContext context) {
    final connected = widget.session.status == ConnectionStatus.connected;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      backgroundColor: p.colors['term-bg'],
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: p.hairline, width: .5),
                    ),
                  ),
                  child: Row(
                    children: [
                      SmallIconButton(
                        icon: 'back',
                        label: _hasLocalInput ? s.close : s.hosts,
                        onPressed: _back,
                      ),
                      Expanded(
                        child: isWideLayout(context)
                            ? _wideSessionTabs(s, p)
                            : Center(
                                child: InkWell(
                                  onTap: () => setState(
                                    () => _popover = _popover == 'sessions'
                                        ? null
                                        : 'sessions',
                                  ),
                                  borderRadius: BorderRadius.circular(100),
                                  child: Container(
                                    height: 28,
                                    constraints: const BoxConstraints(
                                      maxWidth: 216,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: p.selection,
                                      borderRadius: BorderRadius.circular(100),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        _dot(connected),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Text(
                                            widget.session.host.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontFamily: monoFont(context),
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          s.sessionPosition(
                                            widget.sessions.indexWhere(
                                                  (x) =>
                                                      x.id == widget.session.id,
                                                ) +
                                                1,
                                            widget.sessions.length,
                                          ),
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontFamily: monoFont(context),
                                            color: p.colors['term-muted'],
                                          ),
                                        ),
                                        DesignIcon(
                                          'down',
                                          size: 11,
                                          color: p.colors['term-muted'],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                      ),
                      if (isWideLayout(context) &&
                          widget.onToggleSidePanel != null)
                        IconButton(
                          key: const ValueKey('terminal-side-panel-toggle'),
                          tooltip: s.files,
                          style: IconButton.styleFrom(
                            minimumSize: const Size(32, 32),
                            fixedSize: const Size(32, 32),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            padding: EdgeInsets.zero,
                          ),
                          onPressed: widget.onToggleSidePanel,
                          icon: Icon(
                            widget.sidePanelOpen
                                ? Icons.view_sidebar_rounded
                                : Icons.view_sidebar_outlined,
                            size: 18,
                            color: widget.sidePanelOpen
                                ? p.accent
                                : p.colors['term-muted'],
                          ),
                        ),
                      SmallIconButton(
                        icon: 'more',
                        label: s.terminalActions,
                        onPressed: () => setState(
                          () => _popover = _popover == 'more' ? null : 'more',
                        ),
                      ),
                    ],
                  ),
                ),
                if (_find case final find?)
                  TerminalFindBar(find: find, palette: p, onClose: _closeFind),
                if (_commandDraft case final command?)
                  QuickCommandDraft(
                    command: command,
                    palette: p,
                    onCancel: _closeCommandDraft,
                    onInsert: _insertCommand,
                  ),
                if (!connected ||
                    widget.session.exited ||
                    widget.statusMessage != null)
                  Container(
                    constraints: const BoxConstraints(minHeight: 36),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    color: p.colors['warn']!.withValues(alpha: .1),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.statusMessage ??
                                (widget.session.status ==
                                        ConnectionStatus.connecting
                                    ? s.connecting
                                    : widget.session.exited
                                    ? s.shellExited
                                    : s.sessionInterrupted),
                            style: TextStyle(
                              fontSize: 12,
                              color: p.colors['warn'],
                            ),
                          ),
                        ),
                        TextAction(
                          widget.session.exited && connected
                              ? s.newTerminal
                              : s.reconnect,
                          palette: p,
                          onPressed:
                              widget.session.status ==
                                  ConnectionStatus.connecting
                              ? null
                              : widget.onReconnect,
                        ),
                        TextAction(
                          s.close,
                          palette: p,
                          onPressed: widget.onCloseSession == null
                              ? null
                              : () => widget.onCloseSession!(widget.session),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: Row(
                    children: [
                      Expanded(
                        child: TerminalBackground(
                          palette: p,
                          file: widget.background,
                          strength: widget.backgroundStrength,
                          fit: widget.backgroundFit,
                          alignment: widget.backgroundAlignment,
                          child: widget.liveTerminal == null
                              ? widget.terminal ?? const SizedBox.expand()
                              : _liveView(),
                        ),
                      ),
                      if (isWideLayout(context) &&
                          widget.sidePanelOpen &&
                          widget.sidePanel != null) ...[
                        VerticalDivider(
                          width: .5,
                          thickness: .5,
                          color: p.hairline,
                        ),
                        SizedBox(
                          key: const ValueKey('terminal-wide-side-panel'),
                          width: 360,
                          child: widget.sidePanel!,
                        ),
                      ],
                    ],
                  ),
                ),
                ?widget.transferBar,
                if (_paste != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                    child: GlassSurface(
                      palette: p,
                      transparency: widget.transparency,
                      elevated: true,
                      radius: 18,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    s.pasteConfirm,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: p.secondary,
                                    ),
                                  ),
                                ),
                                TextAction(
                                  s.cancel,
                                  palette: p,
                                  onPressed: () =>
                                      setState(() => _paste = null),
                                ),
                                TextAction(
                                  s.insert,
                                  palette: p,
                                  onPressed: () {
                                    final value = _paste!;
                                    setState(() => _paste = null);
                                    _pasteText(value);
                                  },
                                ),
                              ],
                            ),
                            Container(
                              constraints: const BoxConstraints(maxHeight: 168),
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: p.colors['ui-inset-well'],
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: SingleChildScrollView(
                                child: Text(
                                  _paste!,
                                  style: TextStyle(
                                    fontFamily: monoFont(context),
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (!(isWideLayout(context) && widget.hardwareKeyboard))
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      8,
                      keyboard ? 4 : 0,
                      8,
                      keyboard ? 8 : 20,
                    ),
                    child: Align(
                      child: SizedBox(
                        width: widget.hardwareKeyboard
                            ? ([
                                    'Esc',
                                    'Tab',
                                    'Ctrl',
                                    'Alt',
                                    s.paste,
                                  ].fold<double>(
                                    25,
                                    (sum, key) => sum + _keyWidth(key),
                                  ))
                                  .clamp(
                                    0,
                                    MediaQuery.sizeOf(context).width - 20,
                                  )
                            : null,
                        child: IgnorePointer(
                          ignoring: _hasLocalInput,
                          child: Opacity(
                            opacity: _hasLocalInput ? .55 : 1,
                            child: _keybar(),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Positioned.fill(
              child: SessionPopover(
                visible: _popover != null,
                compactEnd: _popover == 'more',
                palette: p,
                transparency: widget.transparency,
                onDismiss: () => setState(() => _popover = null),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_popover == 'sessions') ...[
                      for (final session in widget.sessions)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: session.id == widget.session.id
                                ? p.selection
                                : null,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              _dot(
                                session.status == ConnectionStatus.connected,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: InkWell(
                                  onTap: widget.onSwitch == null
                                      ? null
                                      : () {
                                          setState(() => _popover = null);
                                          widget.onSwitch!(session);
                                        },
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        session.host.name,
                                        style: const TextStyle(fontSize: 13),
                                      ),
                                      Text(
                                        '${session.connectionId} · ${session.status == ConnectionStatus.connected ? session.command : s.disconnected}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontFamily: monoFont(context),
                                          color: p.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              SmallIconButton(
                                icon: 'close',
                                label: s.closeTerminal,
                                onPressed: widget.onCloseSession == null
                                    ? null
                                    : () => widget.onCloseSession!(session),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(
                            child: ActionButton(
                              label: s.newTerminal,
                              palette: p,
                              height: 36,
                              onPressed: widget.onNewTerminal,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ActionButton(
                              label: s.newConnection,
                              palette: p,
                              height: 36,
                              onPressed: widget.onNewConnection,
                            ),
                          ),
                        ],
                      ),
                    ] else
                      ..._moreMenu(s),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openLinksSheet() async {
    setState(() => _popover = null);
    final terminal = widget.liveTerminal;
    if (terminal == null) return;
    final urls = extractTerminalUrls(terminal);
    await showDesignSheet<void>(
      context,
      palette: p,
      builder: (ctx) {
        final s = AppLocalizations.of(ctx);
        return SheetFrame(
          palette: p,
          transparency: widget.transparency,
          children: [
            sheetTitle(s.openLinks, p),
            if (urls.isEmpty)
              sheetNote(s.noLinksFound, p)
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: urls.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final url = urls[index];
                    return SurfaceGroup(
                      palette: p,
                      child: InkWell(
                        onTap: () async {
                          Navigator.pop(ctx);
                          await openExternalUrl(url);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  url,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontFamily: monoFont(context),
                                    color: p.accent,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              SmallIconButton(
                                icon: 'copy',
                                label: s.copy,
                                onPressed: () {
                                  Clipboard.setData(ClipboardData(text: url));
                                  Navigator.pop(ctx);
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> _confirmExportLog() async {
    setState(() => _popover = null);
    final terminal = widget.liveTerminal;
    if (terminal == null) return;
    final confirmed = await showDesignSheet<bool>(
      context,
      palette: p,
      builder: (ctx) {
        final s = AppLocalizations.of(ctx);
        return SheetFrame(
          palette: p,
          transparency: widget.transparency,
          children: [
            sheetTitle(s.exportTerminalLog, p),
            sheetNote(s.exportTerminalLogWarning, p),
            const SizedBox(height: 12),
            sheetActions([
              ActionButton(
                label: s.cancel,
                palette: p,
                onPressed: () => Navigator.pop(ctx, false),
              ),
              ActionButton(
                label: s.exportTerminalLog,
                palette: p,
                primary: true,
                onPressed: () => Navigator.pop(ctx, true),
              ),
            ]),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    try {
      await exportTerminalLog(terminal, hostName: widget.session.host.name);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s.localStorageFailed)));
      }
    }
  }

  List<Widget> _moreMenu(AppLocalizations s) {
    final groups = <List<Widget>>[
      [
        if (widget.liveTerminal != null && !_hasLocalInput)
          _TerminalMenuRow(
            icon: 'search',
            label: s.findInTerminal,
            palette: p,
            onPressed: _openFind,
          ),
        if (widget.onQuickCommand != null && !_hasLocalInput)
          _TerminalMenuRow(
            icon: 'bolt',
            label: s.quickCommands,
            palette: p,
            onPressed: _canInput ? _openQuickCommands : null,
          ),
        if (widget.liveTerminal != null &&
            !widget.hardwareKeyboard &&
            !_hasLocalInput)
          _TerminalMenuRow(
            icon: 'select',
            label: s.selectTerminalText,
            palette: p,
            onPressed: _toggleSelection,
          ),
        if (widget.liveTerminal != null && !_hasLocalInput)
          _TerminalMenuRow(
            icon: 'code',
            label: s.openLinks,
            palette: p,
            onPressed: _openLinksSheet,
          ),
        if (widget.liveTerminal != null && !_hasLocalInput)
          _TerminalMenuRow(
            icon: 'share',
            label: s.exportTerminalLog,
            palette: p,
            onPressed: _confirmExportLog,
          ),
        _TerminalMenuRow(
          icon: 'paste',
          label: s.paste,
          palette: p,
          onPressed: _canInput && !_selecting
              ? () {
                  setState(() => _popover = null);
                  _readClipboard();
                }
              : null,
        ),
      ],
      [
        if (widget.onTunnels != null)
          _TerminalMenuRow(
            icon: 'tunnel',
            label: s.portTunnels,
            trailing: widget.tunnelCount > 0 ? '${widget.tunnelCount}' : null,
            palette: p,
            onPressed: () {
              setState(() => _popover = null);
              widget.onTunnels!();
            },
          ),
        if (widget.onHighlights != null)
          _TerminalMenuRow(
            icon: 'highlight',
            label: s.terminalHighlights,
            palette: p,
            onPressed: () {
              setState(() => _popover = null);
              widget.onHighlights!();
            },
          ),
        if (widget.onToggleMicrocon != null)
          _TerminalMenuRow(
            icon: 'sliders',
            label: s.microconHelper,
            palette: p,
            trailingWidget: Container(
              key: const ValueKey('microcon-helper-status-dot'),
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: widget.microconEnabled
                    ? p.colors['ok']
                    : p.colors['term-muted'],
                shape: BoxShape.circle,
              ),
            ),
            toggled: widget.microconEnabled,
            onPressed: () {
              setState(() => _popover = null);
              widget.onToggleMicrocon!();
            },
          ),
      ],
      [
        _TerminalMenuRow(
          icon: 'close',
          label: s.closeTerminal,
          palette: p,
          onPressed: widget.onCloseSession == null
              ? null
              : () => widget.onCloseSession!(widget.session),
        ),
        _TerminalMenuRow(
          icon: 'power',
          label: s.disconnectConnection,
          palette: p,
          danger: true,
          onPressed: widget.onDisconnect,
        ),
      ],
    ].where((group) => group.isNotEmpty).toList();
    return [
      for (var i = 0; i < groups.length; i++) ...[
        if (i > 0) ...[
          const SizedBox(height: 3),
          Hairline(palette: p, start: 0),
          const SizedBox(height: 3),
        ],
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: groups[i],
          ),
        ),
      ],
    ];
  }

  Widget _wideSessionTabs(AppLocalizations s, AppPalette p) =>
      SingleChildScrollView(
        key: const ValueKey('terminal-wide-tabs'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          children: [
            for (final item in widget.sessions) ...[
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 6),
                child: InkWell(
                  onTap: () => widget.onSwitch?.call(item),
                  borderRadius: BorderRadius.circular(100),
                  child: Container(
                    height: 28,
                    constraints: const BoxConstraints(maxWidth: 180),
                    padding: const EdgeInsetsDirectional.only(
                      start: 10,
                      end: 6,
                    ),
                    decoration: BoxDecoration(
                      color: item.id == widget.session.id
                          ? p.selection
                          : p.surface.withValues(alpha: .5),
                      borderRadius: BorderRadius.circular(100),
                      border: Border.all(
                        color: item.id == widget.session.id
                            ? p.accent.withValues(alpha: .45)
                            : p.hairline,
                        width: .5,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _dot(item.status == ConnectionStatus.connected),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            item.host.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontFamily: monoFont(context),
                              fontWeight: item.id == widget.session.id
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                        if (widget.onCloseSession != null) ...[
                          const SizedBox(width: 4),
                          InkWell(
                            onTap: () => widget.onCloseSession!(item),
                            borderRadius: BorderRadius.circular(100),
                            child: Padding(
                              padding: const EdgeInsets.all(2),
                              child: DesignIcon(
                                'close',
                                size: 11,
                                color: p.colors['term-muted'],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
            if (widget.onNewTerminal != null)
              SmallIconButton(
                icon: 'plus',
                width: 28,
                iconSize: 13,
                label: s.newTerminal,
                onPressed: widget.onNewTerminal,
              ),
          ],
        ),
      );

  Widget _dot(bool connected) => Container(
    width: 6,
    height: 6,
    decoration: BoxDecoration(
      color: p.colors[connected ? 'ok' : 'warn'],
      shape: BoxShape.circle,
    ),
  );

  Widget _key(
    String label, {
    VoidCallback? onTap,
    VoidCallback? onDoubleTap,
    int state = 0,
    String? icon,
    String? semantic,
  }) => Semantics(
    button: true,
    selected: state > 0,
    label: semantic ?? label,
    excludeSemantics: true,
    onTap: onTap ?? () => _send(label),
    child: GestureDetector(
      onDoubleTap: onDoubleTap,
      child: PressFeedback(
        child: Material(
          animationDuration: motionDuration(context),
          color: state == 2
              ? p.colors['cta-bg']
              : state == 1
              ? p.colors['accent-soft']
              : p.colors['lg-key'],
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            onTap: onTap ?? () => _send(label),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              height: 32,
              constraints: const BoxConstraints(minWidth: 34),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              alignment: Alignment.center,
              child: icon != null
                  ? DesignIcon(
                      icon,
                      size: 14.5,
                      color: state > 0 ? p.accent : p.colors['term-fg'],
                    )
                  : Text(
                      label,
                      style: TextStyle(
                        fontFamily: monoFont(context),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: state == 2
                            ? p.colors['cta-ink']
                            : state == 1
                            ? p.accent
                            : p.colors['term-fg'],
                      ),
                    ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _keybar() {
    // Scaffold removes the keyboard inset from its body descendants.
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    return GlassSurface(
      palette: p,
      transparency: widget.transparency,
      radius: 18,
      child: ContentSizeTransition(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.all(4.5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final base = [
                    'Esc',
                    'Tab',
                    'Ctrl',
                    'Alt',
                  ].fold<double>(0, (sum, key) => sum + _keyWidth(key));
                  final minimum =
                      base +
                      (widget.hardwareKeyboard
                          ? _keyWidth(s.paste) + 16
                          : 88 + 68 + 24);
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: minimum <= constraints.maxWidth
                        ? const NeverScrollableScrollPhysics()
                        : null,
                    child: SizedBox(
                      width: widget.hardwareKeyboard
                          ? minimum
                          : constraints.maxWidth.clamp(
                              minimum,
                              double.infinity,
                            ),
                      child: Row(
                        spacing: 4,
                        mainAxisSize: widget.hardwareKeyboard
                            ? MainAxisSize.min
                            : MainAxisSize.max,
                        children: [
                          _key('Esc'),
                          _key('Tab'),
                          _key(
                            'Ctrl',
                            state: _ctrl,
                            onTap: () => _setCtrl(_ctrl == 0 ? 1 : 0),
                            onDoubleTap: () => _setCtrl(2),
                          ),
                          _key(
                            'Alt',
                            state: _alt,
                            onTap: () => _setAlt(_alt == 0 ? 1 : 0),
                            onDoubleTap: () => _setAlt(2),
                          ),
                          if (!widget.hardwareKeyboard) ...[
                            Expanded(child: _dial()),
                            _key(
                              '',
                              icon: 'rows',
                              semantic: _expanded
                                  ? s.collapseKeys
                                  : s.expandKeys,
                              state: _expanded ? 1 : 0,
                              onTap: () =>
                                  setState(() => _expanded = !_expanded),
                            ),
                            _key(
                              '',
                              icon: keyboardVisible ? 'kbHide' : 'keyboard',
                              semantic: keyboardVisible
                                  ? s.hideKeyboard
                                  : s.showKeyboard,
                              onTap: () {
                                if (_selecting || !_canInput) return;
                                if (widget.onToggleKeyboard
                                    case final toggle?) {
                                  toggle();
                                } else if (keyboardVisible) {
                                  _viewKey.currentState?.closeKeyboard();
                                } else {
                                  _viewKey.currentState?.requestKeyboard();
                                }
                              },
                            ),
                          ] else
                            _key(s.paste, onTap: _readClipboard),
                        ],
                      ),
                    ),
                  );
                },
              ),
              if (!widget.hardwareKeyboard && _expanded) ...[
                const SizedBox(height: 4),
                _expandedKeyRow(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _expandedKeyRow() => Row(
    spacing: 4,
    children: [
      Expanded(
        child: SizedBox(
          height: 32,
          child: LayoutBuilder(
            builder: (context, constraints) {
              const keys = [
                '↑',
                '↓',
                '←',
                '→',
                '|',
                '/',
                '-',
                ':',
                '_',
                '^C',
                '^B',
                'Home',
                'End',
              ];
              // The fixed Paste key leaves different space for each locale
              // and text size. End each swipe on a complete keycap.
              final pages = <List<Widget>>[[]];
              final available = constraints.maxWidth;
              var used = 0.0;
              for (final label in keys) {
                final width = _keyWidth(label).clamp(0.0, available);
                if (used + width > available && pages.last.isNotEmpty) {
                  pages.add([]);
                  used = 0;
                }
                pages.last.add(SizedBox(width: width, child: _key(label)));
                used += width + 4;
              }
              return PageView.builder(
                physics: pages.length == 1
                    ? const NeverScrollableScrollPhysics()
                    : null,
                itemCount: pages.length,
                itemBuilder: (_, index) =>
                    Row(spacing: 4, children: pages[index]),
              );
            },
          ),
        ),
      ),
      _key(s.paste, onTap: _readClipboard),
    ],
  );

  double _keyWidth(String value) {
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: Theme.of(context).textTheme.bodyMedium!.copyWith(
          fontFamily: monoFont(context),
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = (painter.width + 16).clamp(34.0, double.infinity);
    painter.dispose();
    return width;
  }

  Widget _dial() => Semantics(
    label: _selecting ? s.selectTerminalText : s.cursorDial,
    hint: !_selecting && widget.liveTerminal != null
        ? s.selectTerminalText
        : null,
    toggled: widget.liveTerminal == null ? null : _selecting,
    onTap: widget.liveTerminal == null ? null : _toggleSelection,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: _startDialDrag,
      onVerticalDragStart: _startDialDrag,
      onHorizontalDragEnd: _endDialDrag,
      onVerticalDragEnd: _endDialDrag,
      onHorizontalDragCancel: _cancelDialDrag,
      onVerticalDragCancel: _cancelDialDrag,
      onHorizontalDragUpdate: _updateDialDrag,
      onVerticalDragUpdate: _updateDialDrag,
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: p.colors[_selecting ? 'accent-soft' : 'lg-key'],
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 24,
              child: InkWell(
                onTap: () => _stepDial(-1),
                child: Center(
                  child: Text(
                    '‹',
                    semanticsLabel: _selecting ? s.selectionLeft : s.cursorLeft,
                    style: TextStyle(
                      fontSize: 12,
                      color: p.colors['term-muted'],
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onDoubleTap: widget.liveTerminal == null
                    ? null
                    : _toggleSelection,
                child: Center(
                  child: CustomPaint(
                    size: const Size(double.infinity, 14),
                    painter: _DialPainter(
                      _selecting ? p.accent : p.colors['term-muted']!,
                      p.accent,
                      _dialOffset,
                      _scrubbing || _selecting,
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 24,
              child: InkWell(
                onTap: () => _stepDial(1),
                child: Center(
                  child: Text(
                    '›',
                    semanticsLabel: _selecting
                        ? s.selectionRight
                        : s.cursorRight,
                    style: TextStyle(
                      fontSize: 12,
                      color: p.colors['term-muted'],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  void _startDialDrag(DragStartDetails _) {
    if (!_canInput && !_selecting) return;
    if (_selecting) _viewKey.currentState?.hideSelectionToolbar();
    _dx = 0;
    _dy = 0;
    setState(() => _scrubbing = true);
  }

  void _endDialDrag(DragEndDetails _) {
    _cancelDialDrag();
    _showSelectionMenu();
  }

  void _cancelDialDrag() {
    if (_scrubbing) setState(() => _scrubbing = false);
  }

  void _updateDialDrag(DragUpdateDetails event) {
    if (!_scrubbing || (!_canInput && !_selecting)) return;
    _dx += event.delta.dx;
    _dy += event.delta.dy;
    final x = (_dx / 8).truncate(), y = (_dy / 13).truncate();
    if (x != 0 || y != 0) {
      _move(x, y);
      _dx -= x * 8;
      _dy -= y * 13;
    }
    setState(() => _dialOffset += event.delta.dx);
  }
}

class _DialPainter extends CustomPainter {
  _DialPainter(this.tick, this.accent, this.offset, this.scrubbing);
  final Color tick, accent;
  final double offset;
  final bool scrubbing;
  @override
  void paint(Canvas canvas, Size size) {
    for (double x = offset % 6; x < size.width; x += 6) {
      final fade =
          (x / size.width).clamp(0, .22) /
          .22 *
          ((size.width - x) / size.width).clamp(0, .22) /
          .22;
      canvas.drawRect(
        Rect.fromLTWH(x, 0, 1, 14),
        Paint()..color = tick.withValues(alpha: (scrubbing ? .95 : .55) * fade),
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          size.width / 2 - .75,
          scrubbing ? -3 : -1,
          1.5,
          scrubbing ? 20 : 16,
        ),
        const Radius.circular(2),
      ),
      Paint()..color = accent.withValues(alpha: scrubbing ? 1 : .75),
    );
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.offset != offset ||
      old.tick != tick ||
      old.accent != accent ||
      old.scrubbing != scrubbing;
}

class _TerminalMenuRow extends StatelessWidget {
  const _TerminalMenuRow({
    required this.icon,
    required this.label,
    required this.palette,
    this.trailing,
    this.trailingWidget,
    this.toggled,
    this.danger = false,
    this.onPressed,
  });
  final String icon;
  final String label;
  final AppPalette palette;
  final String? trailing;
  final Widget? trailingWidget;
  final bool? toggled;
  final bool danger;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final foreground = danger ? palette.colors['danger']! : palette.ink;
    final iconColor = danger ? palette.colors['danger']! : palette.secondary;
    final highlight = palette.selection;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      toggled: toggled,
      child: Opacity(
        opacity: onPressed == null ? .55 : 1,
        child: PressFeedback(
          enabled: onPressed != null,
          child: InkWell(
            onTap: onPressed,
            highlightColor: highlight,
            splashColor: highlight,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    DesignIcon(icon, size: 16, color: iconColor),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        label,
                        textAlign: TextAlign.start,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          fontVariations: const [FontVariation('wght', 470)],
                          color: foreground,
                        ),
                      ),
                    ),
                    if (trailingWidget != null) ...[
                      const SizedBox(width: 8),
                      trailingWidget!,
                    ] else if (trailing != null) ...[
                      const SizedBox(width: 8),
                      Text(
                        trailing!,
                        style: TextStyle(
                          fontSize: 12,
                          fontFamily: monoFont(context),
                          color: palette.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
