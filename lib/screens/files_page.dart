import 'package:material_ui/material_ui.dart';

import '../design/app_palette.dart';
import '../design/components.dart';
import '../design/page_parts.dart';
import '../design/navigation_dock.dart';
import '../l10n/generated/app_localizations.dart';
import '../workspace/session_info.dart';
import '../workspace/sftp_bookmark.dart';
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
    this.onResume,
    this.onOpen,
    this.onReconnect,
    this.detail,
  });
  final TransferInfo transfer;
  final bool connected;
  final AppPalette palette;
  final double transparency;
  final String? detail;
  final VoidCallback? onCancel, onRestart, onResume, onOpen, onReconnect;
  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context), p = palette;
    final stacked =
        MediaQuery.sizeOf(context).width < 350 ||
        MediaQuery.textScalerOf(context).scale(1) > 1.3 ||
        transfer.interrupted;
    final status = Text(
      '${s.percent(transfer.progress)} · ${transfer.message ?? (transfer.interrupted ? s.transferInterrupted : transfer.speed)}',
      style: TextStyle(fontSize: 12, color: p.secondary),
    );
    final actions = [
      if (transfer.interrupted && !connected && onReconnect != null)
        TextAction(
          s.reconnect,
          palette: p,
          compact: true,
          onPressed: onReconnect,
        ),
      if (transfer.interrupted && connected && onResume != null)
        TextAction(
          s.resumeTransfer,
          palette: p,
          compact: true,
          onPressed: onResume,
        ),
      if (transfer.interrupted && connected)
        TextAction(
          transfer.needsConfirmation ? s.reconfirmUpload : s.restartTransfer,
          palette: p,
          compact: true,
          onPressed: onRestart,
        ),
      TextAction(
        transfer.complete
            ? s.close
            : transfer.interrupted
            ? s.remove
            : s.cancel,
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
                  child: InkWell(
                    onTap: onOpen,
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
                ),
                const SizedBox(width: 8),
                if (!stacked) ...[status, ...actions],
              ],
            ),
            if (detail case final label?)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: p.secondary),
                ),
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
    this.onEntryActions,
    this.onCreateDirectory,
    this.onCreateFile,
    this.onBatchDownload,
    this.onBatchDelete,
    this.onDownload,
    this.onUpload,
    this.onClose,
    this.onReconnect,
    this.onDisconnect,
    this.onTunnels,
    this.tunnelCount = 0,
    this.onNewConnection,
    this.onCancelTransfer,
    this.onRestartTransfer,
    this.onResumeTransfer,
    this.onRefresh,
    this.onCloseOther,
    this.loading = false,
    this.statusMessage,
    this.bookmarked = false,
    this.bookmarks = const [],
    this.onToggleBookmark,
  });
  final SftpSessionInfo session;
  final List<SftpSessionInfo> sessions;
  final AppPalette palette;
  final double transparency;
  final Widget? dock;
  final VoidCallback onBack;
  final ValueChanged<SftpSessionInfo>? onSwitch;
  final ValueChanged<String>? onNavigate;
  final ValueChanged<RemoteEntry>? onEntry, onEntryActions, onDownload;
  final ValueChanged<List<RemoteEntry>>? onBatchDownload, onBatchDelete;
  final int tunnelCount;
  final VoidCallback? onUpload,
      onCreateDirectory,
      onCreateFile,
      onClose,
      onReconnect,
      onDisconnect,
      onTunnels,
      onNewConnection,
      onCancelTransfer,
      onRestartTransfer,
      onToggleBookmark;
  final VoidCallback? onResumeTransfer;
  final Future<void> Function()? onRefresh;
  final ValueChanged<SftpSessionInfo>? onCloseOther;
  final bool loading;
  final String? statusMessage;
  final bool bookmarked;
  final List<SftpBookmark> bookmarks;
  @override
  State<FilesPage> createState() => _FilesPageState();
}

class _FilesPageState extends State<FilesPage> {
  bool _hidden = false;
  bool _selecting = false;
  final Set<String> _selected = {};
  String? _popover;

  @override
  void didUpdateWidget(covariant FilesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session.id != widget.session.id ||
        oldWidget.session.path != widget.session.path) {
      _selecting = false;
      _selected.clear();
    }
  }

  void _toggleSelect(RemoteEntry entry) {
    setState(() {
      if (!_selected.remove(entry.name)) {
        _selected.add(entry.name);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context),
        p = widget.palette,
        sf = widget.session;
    final connected = sf.status == ConnectionStatus.connected;
    final disconnectNote = Text(
      widget.statusMessage ??
          (sf.status == ConnectionStatus.connecting
              ? s.connecting
              : s.directoryInterrupted),
      style: TextStyle(fontSize: 12, color: p.colors['warn']),
    );
    final disconnectActions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextAction(
          connected ? s.refresh : s.reconnect,
          palette: p,
          compact: true,
          onPressed: sf.status == ConnectionStatus.connecting
              ? null
              : widget.onReconnect,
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
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.sizeOf(context).width * .28,
                          ),
                          child: InkWell(
                            onTap: widget.onBack,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                DesignIcon('back', color: p.secondary),
                                Flexible(
                                  child: Text(
                                    s.locations,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: p.secondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child:
                              isWideLayout(context) &&
                                  widget.sessions.isNotEmpty
                              ? _wideSessionTabs(p)
                              : Center(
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
                                        borderRadius: BorderRadius.circular(
                                          100,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          _dot(connected),
                                          const SizedBox(width: 8),
                                          Flexible(
                                            child: Text(
                                              sf.host.name,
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
                if (!connected || widget.statusMessage != null)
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
                      if (widget.onToggleBookmark != null) ...[
                        const SizedBox(width: 4),
                        SmallIconButton(
                          icon: 'star',
                          width: 28,
                          iconSize: 15,
                          color: widget.bookmarked ? p.accent : p.muted,
                          label: widget.bookmarked
                              ? s.unfavoriteDirectory
                              : s.favoriteDirectory,
                          onPressed: connected ? widget.onToggleBookmark : null,
                        ),
                      ],
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * .45,
                        ),
                        child: Text(
                          connected
                              ? (sf.shared ? s.reuseConnection : s.connected)
                              : sf.status == ConnectionStatus.connecting
                              ? s.connecting
                              : s.disconnected,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: connected ? p.accent : p.colors['warn'],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.bookmarks.isNotEmpty)
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 2,
                      ),
                      itemCount: widget.bookmarks.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 6),
                      itemBuilder: (context, index) {
                        final bookmark = widget.bookmarks[index];
                        final currentPath = SftpBookmark.normalizePath(sf.path);
                        return GroupChip(
                          bookmark.shortLabel,
                          icon: 'star',
                          palette: p,
                          selected: currentPath == bookmark.path,
                          onPressed: connected
                              ? () => widget.onNavigate?.call(bookmark.path)
                              : null,
                        );
                      },
                    ),
                  ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: widget.onRefresh ?? () async {},
                    child: ListView.builder(
                      key: PageStorageKey('${sf.id}:${sf.path}'),
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        16,
                        8,
                        16,
                        sf.transfer == null
                            ? 88
                            : (sf.transfer!.interrupted ? 208 : 136) +
                                  (MediaQuery.textScalerOf(context).scale(1) -
                                              1)
                                          .clamp(0, 2) *
                                      100,
                      ),
                      itemCount: widget.loading || entries.isEmpty
                          ? 1
                          : entries.length,
                      itemBuilder: (context, i) {
                        if (widget.loading) {
                          return EmptySurface(s.directoryLoading, palette: p);
                        }
                        if (entries.isEmpty) {
                          return widget.statusMessage == null
                              ? EmptySurface(s.noDirectoryEntries, palette: p)
                              : const SizedBox.shrink();
                        }
                        return Material(
                          color: p.surface,
                          clipBehavior: Clip.antiAlias,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(i == 0 ? 20 : 0),
                            bottom: Radius.circular(
                              i == entries.length - 1 ? 20 : 0,
                            ),
                          ),
                          child: Column(
                            children: [
                              if (i > 0) Hairline(palette: p, start: 48),
                              ResourceRow(
                                name: entries[i].name,
                                detail:
                                    '${entries[i].permissions} · ${entries[i].detail}',
                                icon: entries[i].directory ? 'folder' : 'file',
                                palette: p,
                                height: 52,
                                active:
                                    _selecting &&
                                    _selected.contains(entries[i].name),
                                onTap: !connected
                                    ? null
                                    : _selecting
                                    ? () => _toggleSelect(entries[i])
                                    : widget.onEntry == null
                                    ? null
                                    : () => widget.onEntry!(entries[i]),
                                onMenu:
                                    !connected ||
                                        _selecting ||
                                        widget.onEntryActions == null
                                    ? null
                                    : () => widget.onEntryActions!(entries[i]),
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
                                    if (_selecting)
                                      Padding(
                                        padding:
                                            const EdgeInsetsDirectional.only(
                                              start: 8,
                                            ),
                                        child: Icon(
                                          _selected.contains(entries[i].name)
                                              ? Icons.check_circle_rounded
                                              : Icons.radio_button_unchecked,
                                          size: 20,
                                          color:
                                              _selected.contains(
                                                entries[i].name,
                                              )
                                              ? p.accent
                                              : p.muted,
                                        ),
                                      )
                                    else if (widget.onEntryActions != null)
                                      SmallIconButton(
                                        icon: 'more',
                                        label: entries[i].name,
                                        onPressed: !connected
                                            ? null
                                            : () => widget.onEntryActions!(
                                                entries[i],
                                              ),
                                      )
                                    else if (entries[i].directory ||
                                        entries[i].symbolicLink)
                                      DesignIcon(
                                        'chevron',
                                        size: 14,
                                        color: p.muted,
                                      )
                                    else
                                      SmallIconButton(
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
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
            if (_selecting)
              PositionedDirectional(
                start: 16,
                end: 16,
                bottom: 16,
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
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.selectedCount(_selected.length),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (widget.onBatchDownload != null)
                          TextAction(
                            s.download,
                            palette: p,
                            compact: true,
                            onPressed: _selected.isEmpty
                                ? null
                                : () {
                                    final picked = entries
                                        .where(
                                          (e) =>
                                              _selected.contains(e.name) &&
                                              !e.directory &&
                                              !e.symbolicLink,
                                        )
                                        .toList();
                                    setState(() {
                                      _selecting = false;
                                      _selected.clear();
                                    });
                                    if (picked.isNotEmpty) {
                                      widget.onBatchDownload!(picked);
                                    }
                                  },
                          ),
                        if (widget.onBatchDelete != null)
                          TextAction(
                            s.delete,
                            palette: p,
                            compact: true,
                            danger: true,
                            onPressed: _selected.isEmpty
                                ? null
                                : () {
                                    final picked = entries
                                        .where(
                                          (e) => _selected.contains(e.name),
                                        )
                                        .toList();
                                    setState(() {
                                      _selecting = false;
                                      _selected.clear();
                                    });
                                    if (picked.isNotEmpty) {
                                      widget.onBatchDelete!(picked);
                                    }
                                  },
                          ),
                        TextAction(
                          s.cancel,
                          palette: p,
                          compact: true,
                          onPressed: () => setState(() {
                            _selecting = false;
                            _selected.clear();
                          }),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (!_selecting && sf.transfer != null)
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
                  onResume: widget.onResumeTransfer,
                ),
              ),
            if (!_selecting && widget.dock != null) DockVignette(palette: p),
            if (!_selecting && widget.dock != null)
              PositionedDirectional(
                start: 12,
                end: 12,
                bottom: 16,
                child: widget.dock!,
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
                            color: session.id == sf.id ? p.selection : null,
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
                                  session.status == ConnectionStatus.connected,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        session.host.name,
                                        style: const TextStyle(fontSize: 13),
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
                                  onPressed: widget.onCloseOther == null
                                      ? (session.id == sf.id
                                            ? widget.onClose
                                            : null)
                                      : () => widget.onCloseOther!(session),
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
                      ActionButton(
                        label: s.refresh,
                        palette: p,
                        height: 36,
                        onPressed: !connected
                            ? null
                            : () {
                                setState(() => _popover = null);
                                widget.onRefresh?.call();
                              },
                      ),
                      if (widget.onCreateDirectory != null) ...[
                        const SizedBox(height: 4),
                        ActionButton(
                          label: s.newFolder,
                          palette: p,
                          height: 36,
                          onPressed: !connected
                              ? null
                              : () {
                                  setState(() => _popover = null);
                                  widget.onCreateDirectory?.call();
                                },
                        ),
                      ],
                      if (widget.onCreateFile != null) ...[
                        const SizedBox(height: 4),
                        ActionButton(
                          label: s.newFile,
                          palette: p,
                          height: 36,
                          onPressed: !connected
                              ? null
                              : () {
                                  setState(() => _popover = null);
                                  widget.onCreateFile?.call();
                                },
                        ),
                      ],
                      if (widget.onBatchDownload != null ||
                          widget.onBatchDelete != null) ...[
                        const SizedBox(height: 4),
                        ActionButton(
                          label: s.selectMultiple,
                          palette: p,
                          height: 36,
                          onPressed: !connected || entries.isEmpty
                              ? null
                              : () => setState(() {
                                  _popover = null;
                                  _selecting = !_selecting;
                                  _selected.clear();
                                }),
                        ),
                      ],
                      const SizedBox(height: 4),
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
          ],
        ),
      ),
    );
  }

  Widget _wideSessionTabs(AppPalette p) => SingleChildScrollView(
    key: const ValueKey('files-wide-tabs'),
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 6),
    child: Row(
      children: [
        for (final item in widget.sessions)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 6),
            child: InkWell(
              onTap: () => widget.onSwitch?.call(item),
              borderRadius: BorderRadius.circular(100),
              child: Container(
                height: 30,
                constraints: const BoxConstraints(maxWidth: 190),
                padding: const EdgeInsetsDirectional.only(start: 10, end: 8),
                decoration: BoxDecoration(
                  color: item.id == widget.session.id
                      ? p.colors['accent-soft']
                      : p.surface,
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
                          fontFamily: monoFont(context),
                          fontSize: 12,
                          fontWeight: item.id == widget.session.id
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ),
                    if (widget.onCloseOther != null) ...[
                      const SizedBox(width: 4),
                      InkWell(
                        onTap: () => widget.onCloseOther!(item),
                        borderRadius: BorderRadius.circular(100),
                        child: Padding(
                          padding: const EdgeInsets.all(2),
                          child: DesignIcon('close', size: 11, color: p.muted),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );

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
