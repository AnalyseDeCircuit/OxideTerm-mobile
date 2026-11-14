import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../design/app_palette.dart';
import '../design/components.dart';
import '../design/page_parts.dart';
import '../design/motion.dart';
import '../l10n/generated/app_localizations.dart';
import '../settings/settings_controls.dart';
import '../workspace/host_profile.dart';
import '../workspace/session_info.dart';
import '../workspace/workspace.dart';
import 'groups_page.dart';

class HostEditor extends StatefulWidget {
  const HostEditor({
    super.key,
    required this.workspace,
    required this.palette,
    this.host,
    this.keys = const [],
    this.onImportKey,
    this.onConnect,
    this.groupDock,
    this.onSaveCredentials,
    this.passwordSaved = false,
  });
  final Workspace workspace;
  final AppPalette palette;
  final HostProfile? host;
  final List<PrivateKeyInfo> keys;
  final VoidCallback? onImportKey;
  final Widget? groupDock;
  final bool passwordSaved;
  final Future<void> Function(HostProfile, String?, bool)? onSaveCredentials;
  final void Function(HostProfile host, String password, bool savePassword)?
  onConnect;
  @override
  State<HostEditor> createState() => _HostEditorState();
}

class _HostEditorState extends State<HostEditor> {
  late final _hostId = widget.host?.id ?? const Uuid().v4();
  final _name = TextEditingController(),
      _address = TextEditingController(),
      _port = TextEditingController(text: '22'),
      _user = TextEditingController(),
      _password = TextEditingController();
  final _newGroup = TextEditingController();
  Authentication _auth = Authentication.key;
  String? _group, _key, _jump, _error;
  final _hostErrorAnchor = GlobalKey(), _authErrorAnchor = GlobalKey();
  bool _errorIsAuth = false;
  bool _empty = false,
      _askPassword = false,
      _showPassword = false,
      _savePassword = false,
      _saving = false;
  bool _creatingGroup = false;
  String? _groupError;
  AppLocalizations get s => AppLocalizations.of(context);
  AppPalette get p => widget.palette;
  @override
  void initState() {
    super.initState();
    _savePassword = widget.passwordSaved;
    final h = widget.host;
    if (h != null) {
      _name.text = h.name;
      _address.text = h.address;
      _port.text = '${h.port}';
      _user.text = h.username;
      _auth = h.authentication;
      _group = h.groupId;
      _key = h.keyId;
      _jump = h.jumpHostId;
      _empty = h.useEmptyPassword;
      _askPassword = !widget.passwordSaved && !_empty;
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _address, _port, _user, _password, _newGroup]) {
      c.clear();
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save({bool connect = false}) async {
    final port = int.tryParse(_port.text);
    if (_address.text.trim().isEmpty) {
      _showError(s.addressRequired);
      return;
    }
    if (port == null || port < 1 || port > 65535) {
      _showError(s.portInvalid);
      return;
    }
    if (_auth == Authentication.key && !widget.keys.any((k) => k.id == _key)) {
      _showError(s.keyRequired, authentication: true);
      return;
    }
    final host = HostProfile(
      id: _hostId,
      name: _name.text.trim().isEmpty
          ? _address.text.trim()
          : _name.text.trim(),
      address: _address.text.trim(),
      port: port,
      username: _user.text.trim().isEmpty ? 'root' : _user.text.trim(),
      authentication: _auth,
      groupId: _group,
      keyId: _auth == Authentication.key ? _key : null,
      jumpHostId: _jump,
      useEmptyPassword:
          _auth == Authentication.password && !_askPassword && _empty,
    );
    final previous = widget.host;
    final canUseSavedPassword =
        widget.passwordSaved &&
        _savePassword &&
        previous?.address == host.address &&
        previous?.port == host.port &&
        previous?.username == host.username;
    if ((connect || _savePassword) &&
        _auth == Authentication.password &&
        !_askPassword &&
        !_empty &&
        _password.text.isEmpty &&
        !canUseSavedPassword) {
      _showError(s.passwordRequired, authentication: true);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.workspace.saveHost(host);
      await widget.onSaveCredentials?.call(
        host,
        _auth != Authentication.password || _askPassword
            ? null
            : _empty
            ? ''
            : _password.text.isEmpty
            ? null
            : _password.text,
        _auth == Authentication.password && !_askPassword && _savePassword,
      );
      if (!mounted) return;
      final password = _askPassword ? '' : _password.text;
      _password.clear();
      Navigator.pop(context);
      if (connect) widget.onConnect?.call(host, password, _savePassword);
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = s.saveFailed;
          _errorIsAuth = false;
          _saving = false;
        });
      }
    }
  }

  void _showError(String message, {bool authentication = false}) {
    setState(() {
      _error = message;
      _errorIsAuth = authentication;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final anchor = authentication ? _authErrorAnchor : _hostErrorAnchor;
      if (anchor.currentContext != null) {
        Scrollable.ensureVisible(anchor.currentContext!, alignment: .5);
      }
    });
  }

  Widget _passwordEntryChoice() {
    final control = Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: p.colors['ui-inset-well'],
        borderRadius: BorderRadius.circular(16),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final choice in [
              (false, s.passwordInForm),
              (true, s.passwordOnConnect),
            ])
              Expanded(
                child: Semantics(
                  selected: _askPassword == choice.$1,
                  button: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: _saving
                        ? null
                        : () => setState(() {
                            if (_askPassword == choice.$1) return;
                            _askPassword = choice.$1;
                            _password.clear();
                            _empty = false;
                            _savePassword = false;
                            _error = null;
                            FocusManager.instance.primaryFocus?.unfocus();
                          }),
                    child: AnimatedContainer(
                      duration: motionDuration(context),
                      curve: motionCurve,
                      constraints: const BoxConstraints(minHeight: 28),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _askPassword == choice.$1
                            ? p.colors['ui-surface-2']
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        choice.$2,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: _askPassword == choice.$1
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: _askPassword == choice.$1 ? p.ink : p.muted,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 330 ||
            MediaQuery.textScalerOf(context).scale(12) > 16) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s.passwordEntry, style: const TextStyle(fontSize: 14.5)),
                const SizedBox(height: 8),
                control,
              ],
            ),
          );
        }
        return FieldRow(label: s.passwordEntry, child: control);
      },
    );
  }

  Widget _errorSlot({bool authentication = false}) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
    child: ConstrainedBox(
      key: authentication ? _authErrorAnchor : _hostErrorAnchor,
      constraints: const BoxConstraints(minHeight: 20),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          _errorIsAuth == authentication ? _error ?? '' : '',
          style: TextStyle(fontSize: 12, color: p.colors['danger']),
        ),
      ),
    ),
  );

  Future<void> _groups() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => GroupsPage(
          workspace: widget.workspace,
          palette: p,
          backLabel: s.newHost,
          dock: widget.groupDock,
        ),
      ),
    );
    if (mounted) {
      setState(() {
        if (!widget.workspace.groups.any((g) => g.id == _group)) _group = null;
      });
    }
  }

  Future<void> _createGroup() async {
    final name = _newGroup.text.trim();
    if (name.isEmpty || widget.workspace.groups.any((g) => g.name == name)) {
      setState(
        () => _groupError = name.isEmpty ? s.groupRequired : s.groupDuplicate,
      );
      return;
    }
    try {
      await widget.workspace.addGroup(name);
      if (!mounted) return;
      setState(() {
        _group = widget.workspace.groups.last.id;
        _creatingGroup = false;
        _groupError = null;
        _newGroup.clear();
      });
    } catch (_) {
      if (mounted) setState(() => _groupError = s.saveFailed);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: p.background,
    body: SafeArea(
      child: Column(
        children: [
          PageHeader(
            title: widget.host == null ? s.newHost : s.editHost,
            palette: p,
            backLabel: s.cancel,
            showBackIcon: false,
            onBack: () => Navigator.pop(context),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              children: [
                SurfaceGroup(
                  palette: p,
                  child: Column(
                    children: [
                      FieldRow(
                        label: s.name,
                        child: InlineField(
                          controller: _name,
                          label: s.name,
                          hint: s.hostNameHint,
                          palette: p,
                        ),
                      ),
                      Hairline(palette: p),
                      FieldRow(
                        label: s.address,
                        child: InlineField(
                          controller: _address,
                          label: s.address,
                          hint: s.addressHint,
                          palette: p,
                          mono: true,
                        ),
                      ),
                      Hairline(palette: p),
                      FieldRow(
                        label: s.port,
                        child: InlineField(
                          controller: _port,
                          label: s.port,
                          palette: p,
                          mono: true,
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      Hairline(palette: p),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    s.group,
                                    style: const TextStyle(fontSize: 14.5),
                                  ),
                                ),
                                TextAction(
                                  s.hostGroups,
                                  palette: p,
                                  onPressed: _groups,
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                GroupChip(
                                  s.ungrouped,
                                  palette: p,
                                  selected: _group == null,
                                  onPressed: () =>
                                      setState(() => _group = null),
                                ),
                                for (final group in widget.workspace.groups)
                                  GroupChip(
                                    group.name,
                                    palette: p,
                                    selected: _group == group.id,
                                    onPressed: () =>
                                        setState(() => _group = group.id),
                                  ),
                                GroupChip(
                                  s.newGroup,
                                  palette: p,
                                  icon: 'plus',
                                  onPressed: () => setState(
                                    () => _creatingGroup = !_creatingGroup,
                                  ),
                                ),
                              ],
                            ),
                            if (_creatingGroup) ...[
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: InlineField(
                                      controller: _newGroup,
                                      label: s.newGroup,
                                      palette: p,
                                      align: TextAlign.start,
                                    ),
                                  ),
                                  ActionButton(
                                    label: s.create,
                                    palette: p,
                                    height: 34,
                                    onPressed: _createGroup,
                                  ),
                                ],
                              ),
                              if (_groupError != null)
                                Text(
                                  _groupError!,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: p.colors['danger'],
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                _errorSlot(),
                SurfaceGroup(
                  palette: p,
                  child: Column(
                    children: [
                      FieldRow(
                        label: s.username,
                        child: InlineField(
                          controller: _user,
                          label: s.username,
                          hint: s.usernameHint,
                          palette: p,
                          mono: true,
                        ),
                      ),
                      Hairline(palette: p),
                      FieldRow(
                        label: s.authentication,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          reverse: true,
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: p.colors['ui-inset-well'],
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final mode in Authentication.values)
                                  InkWell(
                                    onTap: () => setState(() {
                                      _auth = mode;
                                      _password.clear();
                                      _savePassword = false;
                                    }),
                                    child: AnimatedContainer(
                                      duration: motionDuration(context),
                                      curve: motionCurve,
                                      constraints: const BoxConstraints(
                                        minHeight: 28,
                                      ),
                                      alignment: Alignment.center,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _auth == mode
                                            ? p.colors['ui-surface-2']
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(
                                          100,
                                        ),
                                      ),
                                      child: Text(
                                        s.authName(mode.name),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: _auth == mode
                                              ? p.ink
                                              : p.muted,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Hairline(palette: p),
                      if (_auth == Authentication.key)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      s.managedKey,
                                      style: const TextStyle(fontSize: 14.5),
                                    ),
                                  ),
                                  TextAction(
                                    s.importGenerate,
                                    palette: p,
                                    onPressed: widget.onImportKey,
                                  ),
                                ],
                              ),
                              if (widget.keys.isEmpty)
                                Text(
                                  s.noPrivateKeys,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: p.muted,
                                  ),
                                )
                              else
                                for (final key in widget.keys)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: InkWell(
                                      onTap: () =>
                                          setState(() => _key = key.id),
                                      child: Container(
                                        constraints: const BoxConstraints(
                                          minHeight: 40,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _key == key.id
                                              ? p.colors['accent-soft']
                                              : p.colors['ui-inset-well'],
                                          border: Border.all(
                                            color: _key == key.id
                                                ? p.accent
                                                : p.hairline,
                                            width: .5,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                key.name,
                                                style: TextStyle(
                                                  fontFamily: monoFont(context),
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                            Text(
                                              key.algorithm,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: p.secondary,
                                              ),
                                            ),
                                            if (_key == key.id) ...[
                                              const SizedBox(width: 8),
                                              DesignIcon(
                                                'check',
                                                color: p.accent,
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
                      if (_auth == Authentication.password) ...[
                        _passwordEntryChoice(),
                        if (!_askPassword) ...[
                          Hairline(palette: p),
                          FieldRow(
                            label: s.password,
                            child: Row(
                              children: [
                                Expanded(
                                  child: InlineField(
                                    controller: _password,
                                    label: s.password,
                                    hint: widget.passwordSaved && _savePassword
                                        ? s.savedPasswordHint
                                        : s.loginPassword,
                                    palette: p,
                                    mono: true,
                                    obscure: !_showPassword,
                                    enabled: !_empty,
                                  ),
                                ),
                                SmallIconButton(
                                  icon: 'eye',
                                  label: s.showSecret,
                                  onPressed: () => setState(
                                    () => _showPassword = !_showPassword,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Hairline(palette: p),
                          SettingsRow(
                            title: s.savePassword,
                            trailing: CompactSwitch(
                              value: _savePassword,
                              label: s.savePassword,
                              palette: p,
                              onChanged:
                                  widget.onSaveCredentials == null || _saving
                                  ? null
                                  : (value) =>
                                        setState(() => _savePassword = value),
                            ),
                          ),
                          Hairline(palette: p),
                          SettingsRow(
                            title: s.emptyPassword,
                            trailing: CompactSwitch(
                              value: _empty,
                              label: s.emptyPassword,
                              palette: p,
                              onChanged: (v) => setState(() {
                                _empty = v;
                                if (v) _password.clear();
                              }),
                            ),
                          ),
                        ],
                      ],
                      if (_auth == Authentication.keyboardInteractive)
                        FieldRow(
                          label: s.serverChallenge,
                          child: Text(
                            s.challengeOnConnect,
                            textAlign: TextAlign.end,
                            style: TextStyle(fontSize: 12, color: p.muted),
                          ),
                        ),
                    ],
                  ),
                ),
                _errorSlot(authentication: true),
                SurfaceGroup(
                  palette: p,
                  child: SettingsRow(
                    title: s.jumpHost,
                    trailing: TextAction(
                      _jump == null
                          ? s.noJump
                          : widget.workspace.hosts
                                    .where((h) => h.id == _jump)
                                    .firstOrNull
                                    ?.name ??
                                s.noJump,
                      palette: p,
                      onPressed: () {
                        final choices = [
                          null,
                          ...widget.workspace.hosts
                              .where((h) => h.id != widget.host?.id)
                              .map((h) => h.id),
                        ];
                        setState(
                          () => _jump =
                              choices[(choices.indexOf(_jump) + 1) %
                                  choices.length],
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Row(
              children: [
                Expanded(
                  child: ActionButton(
                    label: s.saveOnly,
                    fontSize: 14.5,
                    palette: p,
                    onPressed: _saving ? null : () => _save(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ActionButton(
                    label: s.connect,
                    fontSize: 14.5,
                    palette: p,
                    primary: true,
                    icon: 'terminal',
                    onPressed: _saving || widget.onConnect == null
                        ? null
                        : () => _save(connect: true),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
