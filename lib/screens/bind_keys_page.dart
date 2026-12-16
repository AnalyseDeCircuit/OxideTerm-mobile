import 'package:material_ui/material_ui.dart';

import '../design/app_palette.dart';
import '../design/components.dart';
import '../design/page_parts.dart';
import '../l10n/generated/app_localizations.dart';
import '../settings/app_settings.dart';
import '../ssh/credentials.dart';
import '../workspace/workspace.dart';

class BindKeysPage extends StatefulWidget {
  const BindKeysPage({
    super.key,
    required this.settings,
    required this.workspace,
    required this.vault,
    required this.onImport,
  });

  final AppSettings settings;
  final Workspace workspace;
  final Credentials vault;
  final Future<void> Function() onImport;

  @override
  State<BindKeysPage> createState() => _BindKeysPageState();
}

class _BindKeysPageState extends State<BindKeysPage> {
  late final _revision = widget.workspace.revision;
  final _selection = <KeyTarget>{};
  String? _key;
  bool _busy = false;
  bool _failed = false;

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await widget.workspace.bindLocalKey(
        revision: _revision,
        keyId: _key!,
        targets: Set.of(_selection),
        localKeys: widget.vault.keys.map((k) => k.id).toSet(),
      );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.settings.palette;
    final s = AppLocalizations.of(context);
    final keys = widget.vault.keys;
    final ids = keys.map((k) => k.id).toSet();
    final targets = widget.workspace.unboundTargets(ids).toList();
    final stale = widget.workspace.revision != _revision;
    final ready =
        !_busy && !stale && ids.contains(_key) && _selection.isNotEmpty;
    Widget choice(
      String name,
      String detail,
      bool selected,
      VoidCallback select, {
      bool radio = false,
    }) {
      return Semantics(
        checked: selected,
        inMutuallyExclusiveGroup: radio,
        child: InkWell(
          onTap: stale || _busy ? null : select,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        detail,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          fontFamily: monoFont(context),
                          color: p.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Icon(
                  radio
                      ? (selected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked)
                      : (selected
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked),
                  size: 20,
                  color: selected ? p.accent : p.muted,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            PageHeader(
              title: s.bindLocalKey,
              palette: p,
              onBack: () => Navigator.maybePop(context),
            ),
            Expanded(
              child: WideContentFrame(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  children: [
                    SurfaceGroup(
                      palette: p,
                      child: Column(
                        children: [
                          for (final k in keys) ...[
                            choice(
                              '${k.name} · ${k.algorithm}',
                              k.fingerprint,
                              k.id == _key,
                              () => setState(() => _key = k.id),
                              radio: true,
                            ),
                            Hairline(palette: p),
                          ],
                          SettingsRow(
                            title: s.newKey,
                            trailing: DesignIcon('plus', color: p.accent),
                            onTap: _busy
                                ? null
                                : () async {
                                    await widget.onImport();
                                    if (mounted) setState(() {});
                                  },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    SectionLabel(
                      s.unboundTargets,
                      palette: p,
                      trailing: '${_selection.length} / ${targets.length}',
                    ),
                    const SizedBox(height: 6),
                    SurfaceGroup(
                      palette: p,
                      child: Column(
                        children: [
                          for (final (i, t) in targets.indexed) ...[
                            if (i > 0) Hairline(palette: p),
                            choice(
                              "${t.name} · ${t.mosh
                                  ? 'Mosh'
                                  : t.hop == null
                                  ? 'SSH'
                                  : s.jumpHopNumber(t.hop! + 1)}",
                              t.endpoint,
                              _selection.contains(t),
                              () => setState(() {
                                if (!_selection.remove(t)) _selection.add(t);
                              }),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_failed || stale)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  stale ? s.syncRefresh : s.cloudSaveError,
                  style: TextStyle(color: p.colors['danger']),
                ),
              ),
            WideContentFrame(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: ActionButton(
                    label: _selection.isEmpty
                        ? s.bindLocalKey
                        : '${s.bindLocalKey} (${_selection.length})',
                    palette: p,
                    primary: true,
                    onPressed: ready ? _save : null,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
