import 'package:material_ui/material_ui.dart';

import '../design/app_palette.dart';
import '../design/components.dart';
import '../design/page_parts.dart';
import '../design/motion.dart';
import '../design/navigation_dock.dart';
import '../l10n/generated/app_localizations.dart';
import '../workspace/session_info.dart';
import 'resource_lists.dart';
import 'session_popover.dart';

class TransferStrip extends StatelessWidget {
  const TransferStrip({
    super.key,
    required this.transfer,
    required this.connected,
    required this.palette,
    required this.transparency,
    this.onCancel,
    this.onRestart,
  });
  final TransferInfo transfer;
  final bool connected;
  final AppPalette palette;
  final double transparency;
  final VoidCallback? onCancel, onRestart;
  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context), p = palette;
    final stacked =
        MediaQuery.sizeOf(context).width < 350 ||
        MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final status = Text(
      '${s.percent(transfer.progress)} · ${transfer.interrupted ? s.transferInterrupted : transfer.speed}',
      style: TextStyle(fontSize: 12, color: p.secondary),
    );
    final actions = [
      if (transfer.interrupted && connected)
        TextAction(
          s.restartTransfer,
          palette: p,
          compact: true,
          onPressed: onRestart,
        ),
      TextAction(
        transfer.interrupted ? s.remove : s.cancel,
        palette: p,
        compact: true,
        onPressed: onCancel,
      ),
    ];
    return GlassSurface(
      palette: p,
      transparency: transparency,
      elevated: true,
      radius: 16,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${transfer.upload ? '↑' : '↓'} ${transfer.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: monoFont(context),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (!stacked) ...[status, ...actions],
              ],
            ),
            if (stacked)
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [status, ...actions],
              ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(100),
              child: LinearProgressIndicator(
                value: transfer.progress.clamp(0, 1),
                minHeight: 3,
                backgroundColor: p.hairline,
                color: p.accent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class FilesPage extends StatefulWidget {
  const FilesPage({
    super.key,
    required this.session,
    required this.sessions,
    required this.palette,
    required this.transparency,
    required this.onBack,
    this.dock,
    this.onSwitch,
    this.onNavigate,
    this.onEntry,
    this.onDownload,
    this.onUpload,
    this.onClose,
    this.onReconnect,
    this.onDisconnect,
    this.onNewConnection,
    this.onCancelTransfer,
    this.onRestartTransfer,
  });
  final SftpSessionInfo session;
  final List<SftpSessionInfo> sessions;
  final AppPalette palette;
  final double transparency;
  final Widget? dock;
  final VoidCallback onBack;
  final ValueChanged<SftpSessionInfo>? onSwitch;
  final ValueChanged<String>? onNavigate;
  final ValueChanged<RemoteEntry>? onEntry, onDownload;
  final VoidCallback? onUpload,
      onClose,
      onReconnect,
      onDisconnect,
      onNewConnection,
      onCancelTransfer,
      onRestartTransfer;
  @override
  State<FilesPage> createState() => _FilesPageState();
}

class _FilesPageState extends State<FilesPage> {
  bool _hidden = false;
  String? _popover;
  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context),
        p = widget.palette,
        sf = widget.session;
    final connected = sf.status == ConnectionStatus.connected;
    final disconnectNote = Text(
      s.directoryInterrupted,
      style: TextStyle(fontSize: 12, color: p.colors['warn']),
    );
    final disconnectActions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextAction(
          s.reconnect,
          palette: p,
          compact: true,
          onPressed: widget.onReconnect,
        ),
        TextAction(
          s.close,
          palette: p,
          compact: true,
          onPressed: widget.onClose,
        ),
      ],
    );
    final entries = sf.entries
        .where((e) => _hidden || !e.name.startsWith('.'))
        .toList();
    final segments = sf.path.split('/').where((x) => x.isNotEmpty).toList();
    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                SizedBox(
                  height: 44,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        InkWell(
                          onTap: widget.onBack,
                          child: Row(
                            children: [
                              DesignIcon('back', color: p.secondary),
                              Text(
                                s.locations,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: p.secondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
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
                                height: 32,
                                constraints: const BoxConstraints(
                                  maxWidth: 196,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: p.surface,
                                  borderRadius: BorderRadius.circular(100),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _dot(connected),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        sf.host.name,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: monoFont(context),
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    DesignIcon(
                                      'down',
                                      size: 12,
                                      color: p.muted,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: () => setState(() => _hidden = !_hidden),
                          borderRadius: BorderRadius.circular(100),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 24),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _hidden ? p.colors['accent-soft'] : null,
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Text(
                              '.*',
                              style: TextStyle(
                                fontSize: 12,
                                fontFamily: monoFont(context),
                                color: _hidden ? p.accent : p.muted,
                              ),
                            ),
                          ),
                        ),
                        SmallIconButton(
                          icon: 'more',
                          label: s.connectionActions,
                          onPressed: () => setState(
                            () => _popover = _popover == 'more' ? null : 'more',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (!connected)
                  Container(
                    margin: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: p.colors['warn']!.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: p.colors['warn']!.withValues(alpha: .32),
                        width: .5,
                      ),
                    ),
                    child: MediaQuery.textScalerOf(context).scale(1) > 1.3
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              disconnectNote,
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: disconnectActions,
                              ),
                            ],
                          )
                        : Row(
                            children: [
                              Expanded(child: disconnectNote),
                              disconnectActions,
                            ],
                          ),
                  ),
                Container(
                  height: 36,
                  margin: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _crumb(
                                '/',
                                connected
                                    ? () => widget.onNavigate?.call('/')
                                    : null,
                              ),
                              for (var i = 0; i < segments.length; i++) ...[
                                Text(
                                  '/',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: p.muted,
                                  ),
                                ),
                                _crumb(
                                  segments[i],
                                  connected
                                      ? () => widget.onNavigate?.call(
                                          '/${segments.take(i + 1).join('/')}',
                                        )
                                      : null,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        connected
                            ? (sf.shared ? s.reuseConnection : s.connected)
                            : s.disconnected,
                        style: TextStyle(
                          fontSize: 12,
                          color: connected ? p.accent : p.colors['warn'],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      8,
                      16,
                      sf.transfer == null ? 88 : 136,
                    ),
                    children: [
                      if (entries.isEmpty)
                        EmptySurface(s.noDirectoryEntries, palette: p)
                      else
                        SurfaceGroup(
                          palette: p,
                          child: Column(
                            children: [
                              for (var i = 0; i < entries.length; i++) ...[
                                if (i > 0) Hairline(palette: p, start: 48),
                                ResourceRow(
                                  name: entries[i].name,
                                  detail:
                                      '${entries[i].permissions} · ${entries[i].detail}',
                                  icon: entries[i].directory
                                      ? 'folder'
                                      : 'file',
                                  palette: p,
                                  height: 52,
                                  onTap: !connected || widget.onEntry == null
                                      ? null
                                      : () => widget.onEntry!(entries[i]),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (entries[i].size.isNotEmpty)
                                        Text(
                                          entries[i].size,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontFamily: monoFont(context),
                                            color: p.muted,
                                          ),
                                        ),
                                      entries[i].directory
                                          ? DesignIcon(
                                              'chevron',
                                              size: 14,
                                              color: p.muted,
                                            )
                                          : SmallIconButton(
                                              icon: 'download',
                                              label: s.download,
                                              onPressed:
                                                  !connected ||
                                                      widget.onDownload == null
                                                  ? null
                                                  : () => widget.onDownload!(
                                                      entries[i],
                                                    ),
                                            ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (sf.transfer != null)
              PositionedDirectional(
                start: 16,
                end: 16,
                bottom: 72,
                child: TransferStrip(
                  transfer: sf.transfer!,
                  connected: connected,
                  palette: p,
                  transparency: widget.transparency,
                  onCancel: widget.onCancelTransfer,
                  onRestart: widget.onRestartTransfer,
                ),
              ),
            if (widget.dock != null) DockVignette(palette: p),
            if (widget.dock != null)
              PositionedDirectional(
                start: 12,
                end: 12,
                bottom: 16,
                child: widget.dock!,
              ),
            Positioned.fill(
              child: ContentTransition(
                identity: _popover,
                duration: motionFast,
                child: _popover == null
                    ? const SizedBox.expand()
                    : SessionPopover(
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
                                    color: session.id == sf.id
                                        ? p.selection
                                        : null,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: InkWell(
                                    onTap: widget.onSwitch == null
                                        ? null
                                        : () {
                                            setState(() => _popover = null);
                                            widget.onSwitch!(session);
                                          },
                                    child: Row(
                                      children: [
                                        _dot(
                                          session.status ==
                                              ConnectionStatus.connected,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                session.host.name,
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                ),
                                              ),
                                              Text(
                                                '${session.path} · ${session.connectionId}',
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
                                        SmallIconButton(
                                          icon: 'close',
                                          label: s.closeSftp,
                                          onPressed: session.id == sf.id
                                              ? widget.onClose
                                              : null,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Expanded(
                                    child: ActionButton(
                                      label: s.newConnection,
                                      palette: p,
                                      height: 36,
                                      onPressed: widget.onNewConnection,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: ActionButton(
                                      label: s.allLocations,
                                      palette: p,
                                      height: 36,
                                      onPressed: widget.onBack,
                                    ),
                                  ),
                                ],
                              ),
                            ] else ...[
                              ActionButton(
                                label: s.closeSftp,
                                palette: p,
                                height: 36,
                                onPressed: widget.onClose,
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
            ),
          ],
        ),
      ),
    );
  }

  Widget _dot(bool active) => Container(
    width: 6,
    height: 6,
    decoration: BoxDecoration(
      color: widget.palette.colors[active ? 'ok' : 'warn'],
      shape: BoxShape.circle,
    ),
  );
  Widget _crumb(String value, VoidCallback? onTap) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Text(
        value,
        style: TextStyle(
          fontFamily: monoFont(context),
          fontSize: 12,
          color: widget.palette.secondary,
        ),
      ),
    ),
  );
}
