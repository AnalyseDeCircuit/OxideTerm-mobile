import 'package:material_ui/material_ui.dart';

import '../design/app_palette.dart';
import '../design/page_parts.dart';
import '../l10n/generated/app_localizations.dart';
import '../workspace/host_profile.dart';
import '../workspace/workspace.dart';
import 'connection_sheets.dart';

class HostMenuSheet extends StatefulWidget {
  const HostMenuSheet({
    super.key,
    required this.host,
    required this.workspace,
    required this.palette,
    required this.transparency,
    required this.onEdit,
    this.onTerminal,
    this.onMosh,
    this.onSftp,
    this.onTunnels,
    this.onRemove,
  });
  final HostProfile host;
  final Workspace workspace;
  final AppPalette palette;
  final double transparency;
  final VoidCallback onEdit;
  final VoidCallback? onTerminal, onMosh, onSftp, onTunnels;
  final Future<void> Function(HostProfile)? onRemove;
  @override
  State<HostMenuSheet> createState() => _HostMenuSheetState();
}

class _HostMenuSheetState extends State<HostMenuSheet> {
  final _group = TextEditingController();
  final _groupFocus = FocusNode();
  bool _creating = false, _saving = false;
  String? _error;
  @override
  void dispose() {
    _group.dispose();
    _groupFocus.dispose();
    super.dispose();
  }

  void _toggleCreating() {
    final next = !_creating;
    setState(() {
      _creating = next;
      if (!next) _error = null;
    });
    if (!next) {
      _groupFocus.unfocus();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_creating) return;
      focusInlineField(_groupFocus);
    });
  }

  Future<void> _write(Future<void> Function() action) async {
    setState(() => _saving = true);
    try {
      await action();
    } catch (_) {
      if (mounted) {
        setState(() => _error = AppLocalizations.of(context).saveFailed);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context), p = widget.palette;
    return ListenableBuilder(
      listenable: widget.workspace,
      builder: (context, child) {
        final host =
            widget.workspace.hosts
                .where((h) => h.id == widget.host.id)
                .firstOrNull ??
            widget.host;
        return SheetFrame(
          palette: p,
          transparency: widget.transparency,
          children: [
            sheetTitle(
              host.name,
              p,
              badge: s.authName(host.authentication.name),
            ),
            sheetNote(s.groupMoveHint, p),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                GroupChip(
                  s.ungrouped,
                  palette: p,
                  selected: host.groupId == null,
                  onPressed: _saving
                      ? null
                      : () => _write(
                          () => widget.workspace.assignGroup(host, null),
                        ),
                ),
                for (final group in widget.workspace.groups)
                  GroupChip(
                    group.name,
                    palette: p,
                    selected: host.groupId == group.id,
                    onPressed: _saving
                        ? null
                        : () => _write(
                            () => widget.workspace.assignGroup(host, group.id),
                          ),
                  ),
                GroupChip(
                  s.newGroup,
                  palette: p,
                  icon: 'plus',
                  onPressed: _toggleCreating,
                ),
              ],
            ),
            if (_creating)
              Row(
                children: [
                  Expanded(
                    child: InlineField(
                      controller: _group,
                      focusNode: _groupFocus,
                      label: s.newGroup,
                      hint: s.groupHint,
                      palette: p,
                      align: TextAlign.start,
                    ),
                  ),
                  ActionButton(
                    label: s.create,
                    palette: p,
                    primary: true,
                    height: 34,
                    onPressed: _saving
                        ? null
                        : () {
                            final name = _group.text.trim();
                            if (name.isEmpty) {
                              setState(() => _error = s.groupRequired);
                              return;
                            }
                            if (widget.workspace.groups.any(
                              (g) => g.name == name,
                            )) {
                              setState(() => _error = s.groupDuplicate);
                              return;
                            }
                            _write(() async {
                              await widget.workspace.addGroup(name);
                              await widget.workspace.assignGroup(
                                host,
                                widget.workspace.groups.last.id,
                              );
                              _group.clear();
                              if (mounted) setState(() => _creating = false);
                            });
                          },
                  ),
                ],
              ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(fontSize: 12, color: p.colors['danger']),
              ),
            if (widget.onMosh != null)
              ActionButton(
                label: s.openWithMosh,
                palette: p,
                height: 40,
                icon: 'terminal',
                onPressed: _saving ? null : widget.onMosh,
              ),
            if (widget.onTunnels != null)
              ActionButton(
                label: s.portTunnels,
                palette: p,
                height: 40,
                onPressed: _saving ? null : widget.onTunnels,
              ),
            sheetActions([
              ActionButton(
                label: s.terminal,
                palette: p,
                height: 40,
                icon: 'terminal',
                onPressed: widget.onTerminal,
              ),
              ActionButton(
                label: 'SFTP',
                palette: p,
                height: 40,
                icon: 'folder',
                onPressed: widget.onSftp,
              ),
              ActionButton(
                label: s.edit,
                palette: p,
                height: 40,
                icon: 'edit',
                onPressed: widget.onEdit,
              ),
              ActionButton(
                label: s.delete,
                palette: p,
                height: 40,
                danger: true,
                filledDanger: false,
                icon: 'trash',
                onPressed: _saving
                    ? null
                    : () => _write(() async {
                        if (widget.onRemove != null) {
                          await widget.onRemove!(host);
                        } else {
                          await widget.workspace.removeHost(host.id);
                        }
                        if (context.mounted) Navigator.pop(context);
                      }),
              ),
            ]),
          ],
        );
      },
    );
  }
}
