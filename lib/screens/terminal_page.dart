import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xterm/xterm.dart';

import '../design/app_palette.dart';
import '../design/components.dart';
import '../design/page_parts.dart';
import '../design/motion.dart';
import '../l10n/generated/app_localizations.dart';
import '../workspace/session_info.dart';
import '../terminal/mobile_terminal.dart';
import 'session_popover.dart';

class TerminalPage extends StatefulWidget {
  const TerminalPage({
    super.key,
    required this.session,
    required this.sessions,
    this.terminal,
    this.liveTerminal,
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
    this.tunnelCount = 0,
    this.onNewTerminal,
    this.onNewConnection,
    this.onToggleKeyboard,
  });
  final TerminalSessionInfo session;
  final List<TerminalSessionInfo> sessions;
  final Widget? terminal;
  final MobileTerminal? liveTerminal;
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
  final ValueChanged<TerminalSessionInfo>? onSwitch, onCloseSession;
  final VoidCallback? onReconnect,
      onDisconnect,
      onTunnels,
      onNewTerminal,
      onNewConnection,
      onToggleKeyboard;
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
  AppPalette get p => widget.palette;
  AppLocalizations get s => AppLocalizations.of(context);
  bool get _canInput =>
      widget.session.status == ConnectionStatus.connected &&
      !widget.session.exited;

  @override
  void initState() {
    super.initState();
    widget.liveTerminal?.modifiers.addListener(_modifiersChanged);
  }

  void _modifiersChanged() {
    if (!mounted) return;
    setState(() {
      _ctrl = widget.liveTerminal!.modifiers.value.$1;
      _alt = widget.liveTerminal!.modifiers.value.$2;
    });
  }

  void _setCtrl(int value) {
    if (!_canInput) return;
    if (widget.liveTerminal != null) {
      widget.liveTerminal!.setCtrl(value);
    } else {
      setState(() => _ctrl = value);
    }
  }

  void _setAlt(int value) {
    if (!_canInput) return;
    if (widget.liveTerminal != null) {
      widget.liveTerminal!.setAlt(value);
    } else {
      setState(() => _alt = value);
    }
  }

  @override
  void didUpdateWidget(TerminalPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.liveTerminal != widget.liveTerminal) {
      oldWidget.liveTerminal?.modifiers.removeListener(_modifiersChanged);
      widget.liveTerminal?.modifiers.addListener(_modifiersChanged);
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
  }

  @override
  void dispose() {
    widget.liveTerminal?.modifiers.removeListener(_modifiersChanged);
    _focus.dispose();
    _paste = null;
    super.dispose();
  }

  void _send(String key) {
    if (!_canInput) return;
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
    if (!_canInput) return;
    final sessionId = widget.session.id;
    String? text;
    try {
      text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    } on PlatformException {
      return;
    }
    if (!mounted ||
        !_canInput ||
        sessionId != widget.session.id ||
        text == null) {
      return;
    }
    _offerPaste(text);
  }

  void _offerPaste(String text) {
    if (!_canInput || text.isEmpty) return;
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
    if (!_canInput) return;
    if (widget.liveTerminal != null) {
      widget.liveTerminal!.paste(text);
    } else {
      widget.onInput?.call(text);
    }
  }

  void _move(int x, int y) {
    if (!_canInput) return;
    if (widget.liveTerminal != null) {
      widget.liveTerminal!.moveCursor(x, y);
    } else {
      widget.onMoveCursor?.call(x, y);
    }
  }

  Widget _liveView() {
    final c = p.colors;
    Color color(String name) => c[name]!;
    return TerminalView(
      widget.liveTerminal!,
      key: _viewKey,
      focusNode: _focus,
      readOnly: !_canInput,
      hardwareKeyboardOnly: widget.hardwareKeyboard,
      enableSuggestions: false,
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
      onPaste: _readClipboard,
      onPasteText: _offerPaste,
      theme: TerminalTheme(
        cursor: color('term-fg'),
        selectionCursor: p.accent,
        selection: p.selection,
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
        searchHitBackground: p.selection,
        searchHitBackgroundCurrent: p.accent,
        searchHitForeground: p.ink,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                        label: s.hosts,
                        onPressed: widget.onBack,
                      ),
                      Expanded(
                        child: Center(
                          child: InkWell(
                            onTap: () => setState(
                              () => _popover = _popover == 'sessions'
                                  ? null
                                  : 'sessions',
                            ),
                            borderRadius: BorderRadius.circular(100),
                            child: Container(
                              height: 28,
                              constraints: const BoxConstraints(maxWidth: 216),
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
                                            (x) => x.id == widget.session.id,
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
                  child: widget.liveTerminal == null
                      ? widget.terminal ?? const SizedBox.expand()
                      : _liveView(),
                ),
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
                                .clamp(0, MediaQuery.sizeOf(context).width - 20)
                          : null,
                      child: _keybar(),
                    ),
                  ),
                ),
              ],
            ),
            Positioned.fill(
              child: SessionPopover(
                visible: _popover != null,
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
                    ] else ...[
                      if (widget.onTunnels != null) ...[
                        ActionButton(
                          label: widget.tunnelCount == 0
                              ? s.portTunnels
                              : '${s.portTunnels} (${widget.tunnelCount})',
                          palette: p,
                          height: 36,
                          onPressed: () {
                            setState(() => _popover = null);
                            widget.onTunnels!();
                          },
                        ),
                        const SizedBox(height: 4),
                      ],
                      Row(
                        children: [
                          Expanded(
                            child: ActionButton(
                              label: s.paste,
                              palette: p,
                              height: 36,
                              onPressed: _readClipboard,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ActionButton(
                              label: s.closeTerminal,
                              palette: p,
                              height: 36,
                              onPressed: widget.onCloseSession == null
                                  ? null
                                  : () =>
                                        widget.onCloseSession!(widget.session),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ActionButton(
                        label: s.disconnectConnection,
                        palette: p,
                        height: 36,
                        danger: true,
                        filledDanger: false,
                        onPressed: widget.onDisconnect,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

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
                              onTap:
                                  widget.onToggleKeyboard ??
                                  () {
                                    if (!_canInput) return;
                                    if (keyboardVisible) {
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
    label: s.cursorDial,
    child: GestureDetector(
      onPanStart: (_) {
        if (!_canInput) return;
        _dx = 0;
        _dy = 0;
        setState(() => _scrubbing = true);
      },
      onPanEnd: (_) => setState(() => _scrubbing = false),
      onPanCancel: () => setState(() => _scrubbing = false),
      onPanUpdate: (event) {
        if (!_canInput) return;
        _dx += event.delta.dx;
        _dy += event.delta.dy;
        final x = (_dx / 8).truncate(), y = (_dy / 13).truncate();
        if (x != 0 || y != 0) {
          _move(x, y);
          _dx -= x * 8;
          _dy -= y * 13;
        }
        setState(() => _dialOffset += event.delta.dx);
      },
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: p.colors['lg-key'],
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 24,
              child: InkWell(
                onTap: () => _move(-1, 0),
                child: Center(
                  child: Text(
                    '‹',
                    semanticsLabel: s.cursorLeft,
                    style: TextStyle(
                      fontSize: 12,
                      color: p.colors['term-muted'],
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: CustomPaint(
                size: const Size(double.infinity, 14),
                painter: _DialPainter(
                  p.colors['term-muted']!,
                  p.accent,
                  _dialOffset,
                  _scrubbing,
                ),
              ),
            ),
            SizedBox(
              width: 24,
              child: InkWell(
                onTap: () => _move(1, 0),
                child: Center(
                  child: Text(
                    '›',
                    semanticsLabel: s.cursorRight,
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
