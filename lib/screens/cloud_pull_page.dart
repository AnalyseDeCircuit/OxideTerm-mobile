import 'package:material_ui/material_ui.dart';

import '../cloud_sync/pull.dart';
import '../cloud_sync/ssh_import.dart';
import '../design/app_palette.dart';
import '../design/components.dart';
import '../design/page_parts.dart';
import '../l10n/generated/app_localizations.dart';
import '../settings/app_settings.dart';
import '../workspace/workspace.dart';

class CloudPullBody extends StatefulWidget {
  const CloudPullBody({
    super.key,
    required this.settings,
    required this.workspace,
    this.onOpenHosts,
  });

  final AppSettings settings;
  final Workspace workspace;
  final VoidCallback? onOpenHosts;

  @override
  State<CloudPullBody> createState() => _CloudPullBodyState();
}

class _CloudPullBodyState extends State<CloudPullBody> {
  final _endpoint = TextEditingController();
  final _namespace = TextEditingController();
  final _token = TextEditingController();
  final _password = TextEditingController();
  final _selection = <String>{};
  List<SshImportCandidate>? _preview;
  CloudPullFailure? _failure;
  bool _busy = false;
  bool _saveFailed = false;
  bool _showToken = false;
  bool _showPassword = false;
  int _lastAddedCount = 0;

  @override
  void dispose() {
    _endpoint.dispose();
    _namespace.dispose();
    _token.dispose();
    _password.dispose();
    super.dispose();
  }

  void _clearFormError() {
    if (_failure != null) setState(() => _failure = null);
  }

  Future<void> _load() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _failure = null;
      _saveFailed = false;
      _lastAddedCount = 0;
    });
    try {
      final preview = await pullCloudRecords(
        endpoint: _endpoint.text,
        namespace: _namespace.text,
        token: _token.text.trim(),
        password: _password.text,
        resourceKinds: const [sshSyncResource],
        mapRecords: mapSshImportCandidates,
      );
      if (!mounted) return;
      // Drop transient secrets and reveal toggles once snapshot decryption finishes.
      setState(() {
        _preview = preview;
        _selection.clear();
        _token.clear();
        _password.clear();
        _showToken = false;
        _showPassword = false;
      });
    } on CloudPullFailure catch (error) {
      if (mounted) setState(() => _failure = error);
    } on Exception {
      if (mounted) setState(() => _failure = CloudPullFailure.invalid);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _apply() async {
    final preview = _preview;
    if (preview == null) return;
    final selection = [
      for (final item in preview)
        if (_selection.contains(item.id) && item.host != null)
          (host: item.host!, group: item.group),
    ];
    if (selection.isEmpty) return;
    setState(() {
      _busy = true;
      _saveFailed = false;
    });
    try {
      final added = await widget.workspace.addImportedHosts(selection);
      if (mounted) {
        setState(() {
          _selection.clear();
          _lastAddedCount = added;
        });
      }
    } on Exception {
      if (mounted) setState(() => _saveFailed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _switchSource() {
    setState(() {
      _preview = null;
      _selection.clear();
      _failure = null;
      _saveFailed = false;
      _lastAddedCount = 0;
      _showToken = false;
      _showPassword = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.settings.palette;
    final s = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: widget.workspace,
      builder: (context, _) {
        final preview = _preview;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (preview == null)
              ..._buildSourceForm(p, s)
            else
              ..._buildPreviewList(p, s, preview),
          ],
        );
      },
    );
  }

  List<Widget> _buildSourceForm(AppPalette p, AppLocalizations s) {
    final error = switch (_failure) {
      CloudPullFailure.configuration => s.cloudInputError,
      CloudPullFailure.network => s.cloudNetworkError,
      CloudPullFailure.authorization => s.cloudAuthError,
      CloudPullFailure.protocol => s.cloudProtocolError,
      CloudPullFailure.unlock => s.cloudUnlockError,
      CloudPullFailure.memory => s.cloudMemoryError,
      CloudPullFailure.invalid => s.cloudInvalidSnapshot,
      null => null,
    };

    return [
      SectionLabel(s.cloudSourceTitle, palette: p),
      const SizedBox(height: 6),
      SurfaceGroup(
        palette: p,
        child: Column(
          children: [
            FieldRow(
              label: s.cloudServerUrl,
              child: InlineField(
                controller: _endpoint,
                label: s.cloudServerUrl,
                hint: 'https://sync.example.com',
                palette: p,
                mono: true,
                enabled: !_busy,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.next,
                onChanged: (_) => _clearFormError(),
              ),
            ),
            Hairline(palette: p),
            FieldRow(
              label: s.cloudNamespace,
              child: InlineField(
                controller: _namespace,
                label: s.cloudNamespace,
                hint: s.cloudNamespaceHint,
                palette: p,
                mono: true,
                enabled: !_busy,
                textInputAction: TextInputAction.next,
                onChanged: (_) => _clearFormError(),
              ),
            ),
            Hairline(palette: p),
            _secretFieldRow(
              p: p,
              s: s,
              label: s.cloudToken,
              controller: _token,
              revealed: _showToken,
              textInputAction: TextInputAction.next,
              onToggle: () => setState(() => _showToken = !_showToken),
            ),
            Hairline(palette: p),
            _secretFieldRow(
              p: p,
              s: s,
              label: s.cloudPassword,
              controller: _password,
              revealed: _showPassword,
              textInputAction: TextInputAction.done,
              onToggle: () => setState(() => _showPassword = !_showPassword),
              onSubmitted: _busy ? null : (_) => _load(),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
        child: Text(
          s.cloudReadOnlyNote,
          style: TextStyle(fontSize: 12, height: 1.4, color: p.muted),
        ),
      ),
      if (error != null) ...[
        _banner(
          p: p,
          icon: 'alert',
          text: error,
          foreground: p.colors['danger']!,
          background: p.colors['danger-soft']!,
          border: p.colors['danger']!.withValues(alpha: .35),
        ),
        const SizedBox(height: 12),
      ],
      ActionButton(
        label: _busy ? s.cloudLoadingPreview : s.cloudPreview,
        palette: p,
        primary: true,
        onPressed: _busy ? null : _load,
      ),
      if (_busy) ...[
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            color: p.accent,
            backgroundColor: p.colors['ui-inset-well'],
            minHeight: 3,
          ),
        ),
      ],
    ];
  }

  Widget _secretFieldRow({
    required AppPalette p,
    required AppLocalizations s,
    required String label,
    required TextEditingController controller,
    required bool revealed,
    required TextInputAction textInputAction,
    required VoidCallback onToggle,
    ValueChanged<String>? onSubmitted,
  }) => FieldRow(
    label: label,
    child: Row(
      children: [
        Expanded(
          child: InlineField(
            controller: controller,
            label: label,
            hint: s.cloudSecretHint,
            palette: p,
            mono: true,
            obscure: !revealed,
            enabled: !_busy,
            textInputAction: textInputAction,
            onChanged: (_) => _clearFormError(),
            onSubmitted: onSubmitted,
          ),
        ),
        SmallIconButton(
          icon: 'eye',
          label: s.showSecret,
          color: revealed ? p.accent : p.muted,
          onPressed: _busy ? null : onToggle,
        ),
      ],
    ),
  );

  List<Widget> _buildPreviewList(
    AppPalette p,
    AppLocalizations s,
    List<SshImportCandidate> preview,
  ) {
    final existing = widget.workspace.hosts.map((host) => host.id).toSet();
    final selectableIds = [
      for (final item in preview)
        if (!existing.contains(item.id) && item.host != null) item.id,
    ];
    final validSelectionCount = selectableIds.where(_selection.contains).length;
    final allSelected =
        selectableIds.isNotEmpty && validSelectionCount == selectableIds.length;

    return [
      if (preview.isEmpty)
        EmptySurface(s.cloudNoHosts, palette: p)
      else ...[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  s.cloudPreviewSummary(selectableIds.length, preview.length),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: p.muted,
                  ),
                ),
              ),
              if (selectableIds.isNotEmpty)
                TextAction(
                  allSelected ? s.cloudDeselectAll : s.cloudSelectAll,
                  palette: p,
                  compact: true,
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          if (allSelected) {
                            _selection.removeAll(selectableIds);
                          } else {
                            _selection.addAll(selectableIds);
                          }
                        }),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        SurfaceGroup(
          palette: p,
          child: Column(
            children: [
              for (final (index, item) in preview.indexed) ...[
                if (index != 0) Hairline(palette: p),
                _candidate(item, existing.contains(item.id)),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
          child: Text(
            s.cloudLocalCredentials,
            style: TextStyle(fontSize: 12, height: 1.4, color: p.muted),
          ),
        ),
      ],
      const SizedBox(height: 12),
      if (_saveFailed) ...[
        _banner(
          p: p,
          icon: 'alert',
          text: s.cloudSaveError,
          foreground: p.colors['danger']!,
          background: p.colors['danger-soft']!,
          border: p.colors['danger']!.withValues(alpha: .35),
        ),
        const SizedBox(height: 12),
      ],
      if (_lastAddedCount > 0) ...[
        _banner(
          p: p,
          icon: 'check',
          text: s.cloudAddedCount(_lastAddedCount),
          foreground: p.accent,
          background: p.colors['accent-soft']!,
          border: p.accent.withValues(alpha: .35),
        ),
        const SizedBox(height: 12),
      ],
      if (selectableIds.isNotEmpty) ...[
        ActionButton(
          label: validSelectionCount > 0
              ? s.cloudApplyCount(validSelectionCount)
              : s.cloudApply,
          palette: p,
          primary: true,
          onPressed: _busy || validSelectionCount == 0 ? null : _apply,
        ),
        const SizedBox(height: 8),
      ] else if (_lastAddedCount > 0 && widget.onOpenHosts != null) ...[
        ActionButton(
          label: s.cloudViewHosts,
          palette: p,
          primary: true,
          onPressed: _busy ? null : widget.onOpenHosts,
        ),
        const SizedBox(height: 8),
      ],
      if (selectableIds.isNotEmpty &&
          _lastAddedCount > 0 &&
          widget.onOpenHosts != null) ...[
        ActionButton(
          label: s.cloudViewHosts,
          palette: p,
          onPressed: _busy ? null : widget.onOpenHosts,
        ),
        const SizedBox(height: 8),
      ],
      ActionButton(
        label: s.cloudChangeSource,
        palette: p,
        onPressed: _busy ? null : _switchSource,
      ),
      if (_busy) ...[
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            color: p.accent,
            backgroundColor: p.colors['ui-inset-well'],
            minHeight: 3,
          ),
        ),
      ],
    ];
  }

  Widget _banner({
    required AppPalette p,
    required String icon,
    required String text,
    required Color foreground,
    required Color background,
    required Color border,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: border, width: .5),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: DesignIcon(icon, size: 15, color: foreground),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 12.5, height: 1.4, color: foreground),
          ),
        ),
      ],
    ),
  );

  Widget _candidate(SshImportCandidate item, bool exists) {
    final p = widget.settings.palette;
    final s = AppLocalizations.of(context);
    final host = item.host;
    final checked = _selection.contains(item.id);
    final selectable = !_busy && !exists && host != null;
    final dimmed = !selectable && !exists;

    final badgeData = exists
        ? (
            label: s.cloudAlreadyOnDevice,
            fg: p.muted,
            bg: p.colors['ui-inset-well']!,
            icon: null as String?,
          )
        : switch (item.block) {
            SshImportBlock.conflict => (
              label: s.cloudConflict,
              fg: p.colors['danger']!,
              bg: p.colors['danger-soft']!,
              icon: 'alert',
            ),
            SshImportBlock.unsupported => (
              label: s.cloudUnsupported,
              fg: p.muted,
              bg: p.colors['ui-inset-well']!,
              icon: null as String?,
            ),
            null =>
              item.needsKey
                  ? (
                      label: s.cloudBindKey,
                      fg: p.accent,
                      bg: p.colors['accent-soft']!,
                      icon: 'key',
                    )
                  : null,
          };

    final Widget trailingIndicator;
    if (selectable) {
      trailingIndicator = Icon(
        checked ? Icons.check_circle : Icons.radio_button_unchecked,
        color: checked ? p.accent : p.muted,
        size: 20,
      );
    } else if (exists) {
      trailingIndicator = DesignIcon('check', size: 15, color: p.muted);
    } else if (item.block == SshImportBlock.conflict) {
      trailingIndicator = DesignIcon(
        'alert',
        size: 15,
        color: p.colors['danger'],
      );
    } else {
      trailingIndicator = DesignIcon('alert', size: 15, color: p.muted);
    }

    return Semantics(
      checked: selectable ? checked : null,
      enabled: selectable,
      child: InkWell(
        onTap: !selectable
            ? null
            : () => setState(() {
                if (!_selection.remove(item.id)) _selection.add(item.id);
              }),
        child: Opacity(
          opacity: dimmed ? .65 : 1,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w500,
                          color: exists ? p.secondary : p.ink,
                        ),
                      ),
                      if (host != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          [
                            for (final hop in host.proxyChain)
                              hop.profile.endpoint,
                            host.endpoint,
                          ].join(' → '),
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.35,
                            fontFamily: monoFont(context),
                            color: p.muted,
                          ),
                        ),
                      ],
                      if (item.group != null || badgeData != null) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (item.group case final group?)
                              _pillTag(
                                label: group,
                                fg: p.secondary,
                                bg: p.colors['ui-inset-well']!,
                              ),
                            if (badgeData != null)
                              _pillTag(
                                label: badgeData.label,
                                fg: badgeData.fg,
                                bg: badgeData.bg,
                                icon: badgeData.icon,
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(width: 24, child: Center(child: trailingIndicator)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pillTag({
    required String label,
    required Color fg,
    required Color bg,
    String? icon,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(100),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          DesignIcon(icon, size: 11, color: fg),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: fg,
            ),
          ),
        ),
      ],
    ),
  );
}
