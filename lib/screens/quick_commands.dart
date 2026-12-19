import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../design/app_palette.dart';
import '../design/components.dart';
import '../design/page_parts.dart';
import '../l10n/generated/app_localizations.dart';
import '../settings/app_settings.dart';
import '../workspace/host_profile.dart';
import '../workspace/quick_command.dart';
import '../workspace/workspace.dart';

Future<QuickCommand?> showQuickCommands(
  BuildContext context,
  Workspace workspace,
  AppSettings settings, {
  HostProfile? target,
}) => showDesignSheet<QuickCommand>(
  context,
  palette: settings.palette,
  builder: (_) => _CommandList(workspace, settings, target),
);

class _CommandList extends StatefulWidget {
  const _CommandList(this.workspace, this.settings, this.target);
  final Workspace workspace;
  final AppSettings settings;
  final HostProfile? target;

  @override
  State<_CommandList> createState() => _CommandListState();
}

class _CommandListState extends State<_CommandList> {
  String? _hostFilter;
  bool _favorites = false, _saving = false;

  Future<void> _edit([QuickCommand? command]) => showDesignSheet<void>(
    context,
    palette: widget.settings.palette,
    builder: (_) => _CommandEditor(
      widget.workspace,
      widget.settings,
      command,
      widget.target?.id,
    ),
  );

  Future<void> _favorite(QuickCommand command) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.workspace.saveQuickCommand(
        command.withFavorite(!command.favorite),
      );
    } on Exception {
      if (mounted) _showSaveError(context);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context), p = widget.settings.palette;
    final target = widget.target;
    return ListenableBuilder(
      listenable: widget.workspace,
      builder: (context, _) {
        final hosts = widget.workspace.hosts;
        final hostId =
            target?.id ??
            (hosts.any((host) => host.id == _hostFilter) ? _hostFilter : null);
        final visible = widget.workspace.quickCommands
            .where(
              (command) =>
                  (!_favorites || command.favorite) &&
                  (hostId == null || command.appliesTo(hostId)),
            )
            .toList();
        final commands = [
          ...visible.where((command) => command.favorite),
          ...visible.where((command) => !command.favorite),
        ];
        return SheetFrame(
          palette: p,
          transparency: widget.settings.transparency,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.quickCommands,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                ),
                SmallIconButton(
                  icon: 'plus',
                  label: s.add,
                  width: 44,
                  onPressed: _saving ? null : () => _edit(),
                ),
              ],
            ),
            Row(
              spacing: 8,
              children: [
                Expanded(
                  child: target == null
                      ? _HostChoice(
                          value: hostId,
                          hosts: hosts,
                          palette: p,
                          onChanged: (value) =>
                              setState(() => _hostFilter = value),
                        )
                      : Text(
                          target.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: p.secondary),
                        ),
                ),
                FilterChipButton(
                  label: s.commandFavorites,
                  selected: _favorites,
                  palette: p,
                  verticalPadding: 8,
                  onPressed: () => setState(() => _favorites = !_favorites),
                ),
              ],
            ),
            if (commands.isEmpty)
              EmptySurface(s.commandListEmpty, palette: p)
            else
              SurfaceGroup(
                palette: p,
                child: Column(
                  children: [
                    for (final (i, command) in commands.indexed) ...[
                      if (i != 0) Hairline(palette: p),
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          14,
                          2,
                          4,
                          2,
                        ),
                        child: Row(
                          spacing: 2,
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: _saving
                                    ? null
                                    : target == null
                                    ? () => _edit(command)
                                    : QuickCommand.canInsert(command.body)
                                    ? () => Navigator.pop(context, command)
                                    : null,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 9,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    spacing: 3,
                                    children: [
                                      Text(
                                        command.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        command.body,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: p.secondary,
                                          fontFamily: monoFont(context),
                                          fontSize: 12,
                                        ),
                                      ),
                                      if (target == null &&
                                          command.hostId != null)
                                        Text(
                                          hosts
                                                  .where(
                                                    (host) =>
                                                        host.id ==
                                                        command.hostId,
                                                  )
                                                  .firstOrNull
                                                  ?.name ??
                                              s.commandHostUnavailable,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: p.secondary,
                                            fontSize: 12,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Semantics(
                              selected: command.favorite,
                              child: IconButton(
                                tooltip: command.favorite
                                    ? s.commandUnfavorite
                                    : s.commandFavorite,
                                onPressed: _saving
                                    ? null
                                    : () => _favorite(command),
                                icon: Icon(
                                  command.favorite
                                      ? Icons.star_rounded
                                      : Icons.star_border_rounded,
                                  size: 19,
                                  color: command.favorite
                                      ? p.accent
                                      : p.secondary,
                                ),
                              ),
                            ),
                            if (target != null)
                              SmallIconButton(
                                icon: 'more',
                                label: s.edit,
                                width: 44,
                                onPressed: _saving
                                    ? null
                                    : () => _edit(command),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CommandEditor extends StatefulWidget {
  const _CommandEditor(
    this.workspace,
    this.settings,
    this.command,
    this.targetId,
  );
  final Workspace workspace;
  final AppSettings settings;
  final QuickCommand? command;
  final String? targetId;

  @override
  State<_CommandEditor> createState() => _CommandEditorState();
}

class _CommandEditorState extends State<_CommandEditor> {
  late final _name = TextEditingController(text: widget.command?.name);
  late final _body = TextEditingController(text: widget.command?.body);
  late String? _hostId =
      widget.command?.hostId ??
      (widget.command == null &&
              widget.workspace.hosts.any((host) => host.id == widget.targetId)
          ? widget.targetId
          : null);
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _write(Future<void> Function() operation) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await operation();
      if (mounted) Navigator.pop(context);
    } on Exception {
      if (mounted) {
        setState(() => _saving = false);
        _showSaveError(context);
      }
    }
  }

  Future<void> _delete() async {
    final s = AppLocalizations.of(context);
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.delete),
        content: Text(widget.command!.name),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(s.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(s.delete),
          ),
        ],
      ),
    );
    if (accepted == true && mounted) {
      await _write(
        () => widget.workspace.removeQuickCommand(widget.command!.id),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context), p = widget.settings.palette;
    final command = widget.command;
    final hosts = widget.workspace.hosts;
    final validBody = QuickCommand.canInsert(_body.text);
    final validHost =
        _hostId == null || hosts.any((host) => host.id == _hostId);
    return PopScope(
      canPop: !_saving,
      child: SheetFrame(
        palette: p,
        transparency: widget.settings.transparency,
        children: [
          Text(
            command == null ? s.commandAdd : s.edit,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
          ),
          SurfaceGroup(
            palette: p,
            child: Column(
              children: [
                FieldRow(
                  label: s.name,
                  child: InlineField(
                    controller: _name,
                    label: s.name,
                    palette: p,
                    enabled: !_saving,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                Hairline(palette: p),
                FieldRow(
                  label: s.hosts,
                  child: _HostChoice(
                    value: _hostId,
                    hosts: hosts,
                    palette: p,
                    onChanged: _saving
                        ? null
                        : (value) => setState(() => _hostId = value),
                  ),
                ),
              ],
            ),
          ),
          _CommandField(
            controller: _body,
            palette: p,
            enabled: !_saving,
            onChanged: (_) => setState(() {}),
          ),
          Row(
            spacing: 8,
            children: [
              if (command != null)
                TextAction(
                  s.delete,
                  palette: p,
                  danger: true,
                  onPressed: _saving ? null : _delete,
                ),
              Expanded(
                child: ActionButton(
                  label: s.save,
                  primary: true,
                  palette: p,
                  onPressed:
                      _saving ||
                          !validHost ||
                          !validBody ||
                          _name.text.trim().isEmpty
                      ? null
                      : () => _write(
                          () => widget.workspace.saveQuickCommand(
                            QuickCommand(
                              id: command?.id ?? const Uuid().v4(),
                              name: _name.text.trim(),
                              body: _body.text,
                              hostId: _hostId,
                              favorite: command?.favorite ?? false,
                            ),
                          ),
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

void _showSaveError(BuildContext context) => ScaffoldMessenger.of(context)
    .showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).saveFailed)),
    );

class _HostChoice extends StatelessWidget {
  const _HostChoice({
    required this.value,
    required this.hosts,
    required this.palette,
    this.onChanged,
  });
  final String? value;
  final List<HostProfile> hosts;
  final AppPalette palette;
  final ValueChanged<String?>? onChanged;

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    return Semantics(
      label: s.hosts,
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true,
          value: value ?? '',
          onChanged: onChanged == null
              ? null
              : (value) => onChanged!(value == '' ? null : value),
          dropdownColor: palette.surface,
          items: [
            DropdownMenuItem(value: '', child: Text(s.commandAllHosts)),
            if (value != null && !hosts.any((host) => host.id == value))
              DropdownMenuItem(
                value: value,
                enabled: false,
                child: Text(s.commandHostUnavailable),
              ),
            for (final host in hosts)
              DropdownMenuItem(
                value: host.id,
                child: Text(
                  host.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CommandField extends StatelessWidget {
  const _CommandField({
    required this.controller,
    required this.palette,
    this.enabled = true,
    this.onChanged,
  });
  final TextEditingController controller;
  final AppPalette palette;
  final bool enabled;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context), p = palette;
    return TextField(
      controller: controller,
      minLines: 1,
      maxLines: 3,
      enabled: enabled,
      textInputAction: TextInputAction.done,
      autocorrect: false,
      enableSuggestions: plainTextSuggestions,
      enableIMEPersonalizedLearning: false,
      onChanged: onChanged,
      style: TextStyle(fontFamily: monoFont(context), fontSize: 13),
      decoration: InputDecoration(
        labelText: s.commandText,
        filled: true,
        fillColor: p.colors['ui-inset-well'],
        isDense: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(color: p.accent),
        ),
        errorText:
            controller.text.isNotEmpty &&
                !QuickCommand.canInsert(controller.text)
            ? s.commandSingleLine
            : null,
      ),
    );
  }
}

class QuickCommandDraft extends StatefulWidget {
  const QuickCommandDraft({
    super.key,
    required this.command,
    required this.palette,
    required this.onCancel,
    required this.onInsert,
  });
  final QuickCommand command;
  final AppPalette palette;
  final VoidCallback onCancel;
  final ValueChanged<String> onInsert;

  @override
  State<QuickCommandDraft> createState() => _QuickCommandDraftState();
}

class _QuickCommandDraftState extends State<QuickCommandDraft> {
  late final _body = TextEditingController(text: widget.command.body);

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context), p = widget.palette;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): widget.onCancel,
      },
      child: ColoredBox(
        color: p.surface,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _CommandField(
                controller: _body,
                palette: p,
                onChanged: (_) => setState(() {}),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextAction(s.cancel, palette: p, onPressed: widget.onCancel),
                  TextAction(
                    s.insert,
                    palette: p,
                    onPressed: QuickCommand.canInsert(_body.text)
                        ? () => widget.onInsert(_body.text)
                        : null,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
