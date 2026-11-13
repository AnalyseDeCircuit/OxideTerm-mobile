import 'package:material_ui/material_ui.dart';

import '../design/app_palette.dart';
import '../design/components.dart';
import '../design/page_parts.dart';
import '../design/navigation_dock.dart';
import '../l10n/generated/app_localizations.dart';
import '../workspace/workspace.dart';

class GroupsPage extends StatefulWidget {
  const GroupsPage({
    super.key,
    required this.workspace,
    required this.palette,
    required this.backLabel,
    this.dock,
  });
  final Workspace workspace;
  final AppPalette palette;
  final String backLabel;
  final Widget? dock;
  @override
  State<GroupsPage> createState() => _GroupsPageState();
}

class _GroupsPageState extends State<GroupsPage> {
  final _name = TextEditingController();
  final _rename = TextEditingController();
  String? _editing;
  String? _error;
  bool _saving = false;
  AppLocalizations get s => AppLocalizations.of(context);
  AppPalette get p => widget.palette;
  @override
  void dispose() {
    _name.dispose();
    _rename.dispose();
    super.dispose();
  }

  Future<void> _write(Future<void> Function() action) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await action();
      if (mounted) setState(() => _editing = null);
    } catch (_) {
      if (mounted) setState(() => _error = s.saveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _saveName({String? id}) {
    final name = (id == null ? _name.text : _rename.text).trim();
    if (name.isEmpty) {
      setState(() => _error = s.groupRequired);
      return;
    }
    if (widget.workspace.groups.any((g) => g.name == name && g.id != id)) {
      setState(() => _error = s.groupDuplicate);
      return;
    }
    _write(() async {
      if (id == null) {
        await widget.workspace.addGroup(name);
        _name.clear();
      } else {
        await widget.workspace.renameGroup(id, name);
      }
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.workspace,
    builder: (context, child) => Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                PageHeader(
                  title: s.hostGroups,
                  palette: p,
                  backLabel: widget.backLabel,
                  onBack: () => Navigator.pop(context),
                  trailing: Text(
                    s.groupCount(widget.workspace.groups.length),
                    style: TextStyle(fontSize: 12, color: p.muted),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                    children: [
                      Container(
                        height: 44,
                        padding: const EdgeInsets.fromLTRB(12, 0, 6, 0),
                        decoration: BoxDecoration(
                          color: p.surface,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: InlineField(
                                controller: _name,
                                label: s.newGroup,
                                hint: s.groupHint,
                                palette: p,
                                align: TextAlign.start,
                              ),
                            ),
                            const SizedBox(width: 8),
                            ActionButton(
                              label: s.add,
                              palette: p,
                              primary: true,
                              height: 32,
                              icon: 'plus',
                              onPressed: _saving ? null : () => _saveName(),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 20),
                        child: _error == null
                            ? const SizedBox.shrink()
                            : Text(
                                _error!,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: p.colors['danger'],
                                ),
                              ),
                      ),
                      const SizedBox(height: 16),
                      SectionLabel(
                        s.customGroups,
                        palette: p,
                        trailing: s.groupInstructions,
                      ),
                      const SizedBox(height: 8),
                      if (widget.workspace.groups.isEmpty)
                        EmptySurface(s.noGroups, palette: p)
                      else
                        SurfaceGroup(
                          palette: p,
                          child: Column(
                            children: [
                              for (
                                var i = 0;
                                i < widget.workspace.groups.length;
                                i++
                              ) ...[if (i > 0) Hairline(palette: p), _row(i)],
                            ],
                          ),
                        ),
                      const SizedBox(height: 16),
                      SurfaceGroup(
                        palette: p,
                        child: SettingsRow(
                          title: s.ungrouped,
                          trailing: Text(
                            s.hostCount(
                              widget.workspace.hosts
                                  .where((h) => h.groupId == null)
                                  .length,
                            ),
                            style: TextStyle(fontSize: 12, color: p.muted),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
                        child: Text(
                          s.groupDeleteNote,
                          style: TextStyle(fontSize: 12, color: p.muted),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (widget.dock != null) DockVignette(palette: p),
            if (widget.dock != null)
              PositionedDirectional(
                start: 12,
                end: 12,
                bottom: 16,
                child: widget.dock!,
              ),
          ],
        ),
      ),
    ),
  );

  Widget _row(int index) {
    final group = widget.workspace.groups[index];
    final count = widget.workspace.hosts
        .where((h) => h.groupId == group.id)
        .length;
    return Container(
      constraints: const BoxConstraints(minHeight: 50),
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: _editing == group.id
          ? Row(
              children: [
                Expanded(
                  child: Container(
                    height: 34,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: p.colors['ui-inset-well'],
                      border: Border.all(color: p.accent, width: .5),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: InlineField(
                      controller: _rename,
                      label: s.rename,
                      palette: p,
                      fontSize: 13,
                      align: TextAlign.start,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                ActionButton(
                  label: s.save,
                  height: 34,
                  palette: p,
                  onPressed: _saving ? null : () => _saveName(id: group.id),
                ),
                TextAction(
                  s.cancel,
                  palette: p,
                  onPressed: () => setState(() => _editing = null),
                ),
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() {
                      _editing = group.id;
                      _rename.text = group.name;
                    }),
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            group.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            s.hostCount(count),
                            style: TextStyle(fontSize: 12, color: p.muted),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SmallIconButton(
                  icon: 'up',
                  iconSize: 14,
                  label: s.moveUp,
                  onPressed: _saving || index == 0
                      ? null
                      : () => _write(
                          () => widget.workspace.moveGroup(group.id, -1),
                        ),
                ),
                SmallIconButton(
                  icon: 'down',
                  iconSize: 14,
                  label: s.moveDown,
                  onPressed:
                      _saving || index == widget.workspace.groups.length - 1
                      ? null
                      : () => _write(
                          () => widget.workspace.moveGroup(group.id, 1),
                        ),
                ),
                SmallIconButton(
                  icon: 'edit',
                  iconSize: 14,
                  label: s.rename,
                  onPressed: () => setState(() {
                    _editing = group.id;
                    _rename.text = group.name;
                  }),
                ),
                SmallIconButton(
                  icon: 'trash',
                  iconSize: 14,
                  label: s.delete,
                  onPressed: _saving
                      ? null
                      : () => _write(
                          () => widget.workspace.removeGroup(group.id),
                        ),
                ),
              ],
            ),
    );
  }
}
