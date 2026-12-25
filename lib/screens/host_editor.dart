import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../design/app_palette.dart';
import '../design/components.dart';
import '../design/page_parts.dart';
import '../design/motion.dart';
import '../l10n/generated/app_localizations.dart';
import '../settings/settings_controls.dart';
import '../ssh/credentials.dart';
import '../workspace/ble_profile.dart';
import '../workspace/host_profile.dart';
import '../workspace/mosh_profile.dart';
import '../workspace/session_info.dart';
import '../workspace/telnet_profile.dart';
import '../workspace/workspace.dart';
import 'authentication_row.dart';
import 'ble_editor.dart';
import 'groups_page.dart';
import 'jump_path_page.dart';
import 'protocol_editors.dart';

class HostEditor extends StatefulWidget {
  const HostEditor({
    super.key,
    required this.workspace,
    required this.palette,
    this.host,
    this.keys = const [],
    this.onImportKey,
    this.onConnect,
    this.onConnectTelnet,
    this.onConnectMosh,
    this.onConnectBle,
    this.groupDock,
    this.onSaveCredentials,
    this.passwordSaved = false,
    this.readPassword,
    this.onSaveHopPasswords,
    this.onTestPath,
    this.onConnectWithPath,
    this.hop,
    this.transparency = .67,
    this.credentials,
  });
  final Workspace workspace;
  final AppPalette palette;
  final HostProfile? host;
  final List<PrivateKeyInfo> keys;
  final VoidCallback? onImportKey;
  final Widget? groupDock;
  final bool passwordSaved;
  final Future<void> Function(HostProfile, String?, bool)? onSaveCredentials;
  final Future<bool> Function(HostProfile)? readPassword;
  final Future<void> Function(
    List<JumpHop>,
    List<JumpHop>,
    Map<String, HopPassword>,
  )?
  onSaveHopPasswords;
  final TestJumpPath? onTestPath;
  final void Function(HostProfile, String?, Map<String, String>)?
  onConnectWithPath;
  final EditJumpHop? hop;
  final double transparency;
  final Credentials? credentials;
  final void Function(HostProfile host, String password, bool savePassword)?
  onConnect;
  final void Function(TelnetProfile profile)? onConnectTelnet;
  final void Function(MoshProfile profile)? onConnectMosh;
  final void Function(BleProfile profile)? onConnectBle;
  @override
  State<HostEditor> createState() => _HostEditorState();
}

class _HostEditorState extends State<HostEditor> {
  late final _hostId = widget.host?.id ?? const Uuid().v4();
  final _name = TextEditingController(),
      _address = TextEditingController(),
      _port = TextEditingController(text: '22'),
      _user = TextEditingController(),
      _password = TextEditingController(),
      _proxyHost = TextEditingController(),
      _proxyPort = TextEditingController(text: '1080'),
      _proxyUser = TextEditingController(),
      _proxyPassword = TextEditingController();
  final _newGroup = TextEditingController();
  final _newGroupFocus = FocusNode();
  Authentication _auth = Authentication.key;
  ProxyType _proxyType = ProxyType.none;
  bool _proxyPasswordTouched = false;
  String? _group, _key, _jump, _error;
  List<JumpHop> _hops = const [];
  final Map<String, HopPassword> _hopPasswords = {};
  final _hostErrorAnchor = GlobalKey(), _authErrorAnchor = GlobalKey();
  bool _errorIsAuth = false;
  bool _empty = false,
      _askPassword = false,
      _showPassword = false,
      _savePassword = false,
      _saving = false;
  bool _creatingGroup = false;
  bool _creatingGroupPending = false;
  String? _groupError;
  SessionProtocol _protocol = SessionProtocol.ssh;
  AppLocalizations get s => AppLocalizations.of(context);
  AppPalette get p => widget.palette;
  List<PrivateKeyInfo> get _keys => widget.credentials?.keys ?? widget.keys;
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
      _hops = h.proxyChain;
      if (h.proxy case final proxy? when proxy.valid) {
        _proxyType = proxy.type;
        _proxyHost.text = proxy.host;
        _proxyPort.text = '${proxy.port}';
        _proxyUser.text = proxy.username ?? '';
      }
      _empty = h.useEmptyPassword;
      _askPassword = !widget.passwordSaved && !_empty;
    }
    if (widget.hop case final hop?) {
      if (hop.password case final password?) {
        _password.text = password.secret ?? '';
        _savePassword = password.remember;
        _askPassword = password.ask;
      }
    }
  }

  @override
  void dispose() {
    _hopPasswords.clear();
    for (final c in [
      _name,
      _address,
      _port,
      _user,
      _password,
      _proxyHost,
      _proxyPort,
      _proxyUser,
      _proxyPassword,
      _newGroup,
    ]) {
      c.clear();
      c.dispose();
    }
    _newGroupFocus.dispose();
    super.dispose();
  }

  HostProfile _draft() {
    final rawAddress = _address.text.trim();
    final address = rawAddress.startsWith('[') && rawAddress.endsWith(']')
        ? rawAddress.substring(1, rawAddress.length - 1)
        : rawAddress;
    SshProxyConfig? proxy;
    if (_proxyType != ProxyType.none) {
      final pHost = _proxyHost.text.trim();
      final pPort = int.tryParse(_proxyPort.text.trim()) ?? 0;
      final pUser = _proxyUser.text.trim();
      proxy = SshProxyConfig(
        type: _proxyType,
        host: pHost,
        port: pPort,
        username: pUser.isEmpty ? null : pUser,
      );
    }
    return HostProfile(
      id: _hostId,
      name: _name.text.trim().isEmpty ? address : _name.text.trim(),
      address: address,
      port: int.tryParse(_port.text) ?? 0,
      username: _user.text.trim().isEmpty ? 'root' : _user.text.trim(),
      authentication: _auth,
      groupId: _group,
      keyId: _auth == Authentication.key ? _key : null,
      jumpHostId: _jump,
      proxyChain: _hops,
      proxy: proxy,
      useEmptyPassword:
          _auth == Authentication.password && !_askPassword && _empty,
    );
  }

  Future<void> _save({bool connect = false}) async {
    final host = _draft();
    final port = int.tryParse(_port.text);
    if (host.address.isEmpty) {
      _showError(s.addressRequired);
      return;
    }
    if (port == null || port < 1 || port > 65535) {
      _showError(s.portInvalid);
      return;
    }
    if (_proxyType != ProxyType.none &&
        (host.proxy == null || !host.proxy!.valid)) {
      _showError(s.proxyInvalid);
      return;
    }
    if (_auth == Authentication.key && !_keys.any((k) => k.id == _key)) {
      _showError(s.keyRequired, authentication: true);
      return;
    }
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
    if (widget.hop case final edit?) {
      final password = _enteredPassword(host);
      Navigator.pop(context, (
        JumpHop(
          id: host.id,
          name: host.name,
          address: host.address,
          port: host.port,
          username: host.username,
          authentication: host.authentication,
          keyId: host.keyId,
          useEmptyPassword: host.useEmptyPassword,
          sourceHostId: edit.original?.sourceHostId,
        ),
        (
          secret: password,
          remember:
              _auth == Authentication.password &&
              !_askPassword &&
              _savePassword,
          ask: _askPassword,
        ),
      ));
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
      await widget.onSaveHopPasswords?.call(
        widget.host?.proxyChain ?? const [],
        _hops,
        _hopPasswords,
      );
      if (widget.credentials != null) {
        if (_proxyType == ProxyType.none) {
          await widget.credentials!.saveProxyPassword(host.id, null);
        } else if (_proxyPasswordTouched) {
          await widget.credentials!.saveProxyPassword(
            host.id,
            _proxyPassword.text.isEmpty ? null : _proxyPassword.text,
          );
        }
      }
      if (!mounted) return;
      final password = _enteredPassword(host);
      final hopPasswords = connect
          ? enteredHopPasswords(_hopPasswords)
          : const <String, String>{};
      _hopPasswords.clear();
      _password.clear();
      Navigator.pop(context);
      if (connect) {
        if (widget.onConnectWithPath case final connectPath?) {
          connectPath(host, password, hopPasswords);
        } else {
          widget.onConnect?.call(host, password ?? '', _savePassword);
        }
      }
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

  String? _enteredPassword(HostProfile host) =>
      _auth != Authentication.password || _askPassword
      ? null
      : host.useEmptyPassword
      ? ''
      : _password.text.isEmpty
      ? null
      : _password.text;

  Future<void> _openJumpPath() async {
    FocusScope.of(context).unfocus();
    final target = _draft();
    final result = await Navigator.push<JumpPathDraft>(
      context,
      MaterialPageRoute(
        builder: (_) => JumpPathPage(
          target: target,
          workspace: widget.workspace,
          path: (_hops, _jump, _hopPasswords),
          palette: p,
          transparency: widget.transparency,
          keys: () => _keys,
          readPassword: widget.readPassword,
          testPath: widget.onTestPath,
          targetPassword: () => (
            secret: _enteredPassword(target),
            remember: !_askPassword && _savePassword,
            ask: _askPassword,
          ),
          editHop: (context, original, password, saved, index) =>
              Navigator.push<(JumpHop, HopPassword)>(
                context,
                MaterialPageRoute(
                  builder: (_) {
                    Widget editor() => HostEditor(
                      workspace: widget.workspace,
                      palette: p,
                      host: original?.profile,
                      keys: widget.keys,
                      credentials: widget.credentials,
                      passwordSaved: saved,
                      onImportKey: widget.onImportKey,
                      hop: (
                        original: original,
                        password: password,
                        index: index,
                      ),
                    );
                    final vault = widget.credentials;
                    return vault == null
                        ? editor()
                        : ListenableBuilder(
                            listenable: vault,
                            builder: (_, _) => editor(),
                          );
                  },
                ),
              ),
        ),
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      _hops = result.$1;
      _jump = result.$2;
      _hopPasswords.clear();
      _hopPasswords.addAll(result.$3);
    });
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

  void _toggleNewGroup() {
    final next = !_creatingGroup;
    setState(() {
      _creatingGroup = next;
      if (!next) _groupError = null;
    });
    if (!next) {
      _newGroupFocus.unfocus();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_creatingGroup) return;
      focusInlineField(_newGroupFocus);
    });
  }

  Future<void> _createGroup() async {
    if (_creatingGroupPending) return;
    final name = _newGroup.text.trim();
    if (name.isEmpty || widget.workspace.groups.any((g) => g.name == name)) {
      setState(
        () => _groupError = name.isEmpty ? s.groupRequired : s.groupDuplicate,
      );
      return;
    }
    setState(() {
      _creatingGroupPending = true;
      _groupError = null;
    });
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
    } finally {
      if (mounted) setState(() => _creatingGroupPending = false);
    }
  }

  bool get _canSwitchProtocol =>
      widget.host == null &&
      widget.hop == null &&
      (widget.onConnectTelnet != null ||
          widget.onConnectMosh != null ||
          widget.onConnectBle != null);

  Widget _protocolSwitcher() => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      GroupChip(
        'SSH',
        palette: p,
        selected: _protocol == SessionProtocol.ssh,
        onPressed: () => setState(() => _protocol = SessionProtocol.ssh),
      ),
      if (widget.onConnectMosh != null)
        GroupChip(
          'Mosh',
          palette: p,
          selected: _protocol == SessionProtocol.mosh,
          onPressed: () => setState(() => _protocol = SessionProtocol.mosh),
        ),
      if (widget.onConnectTelnet != null)
        GroupChip(
          'Telnet',
          palette: p,
          selected: _protocol == SessionProtocol.telnet,
          onPressed: () => setState(() => _protocol = SessionProtocol.telnet),
        ),
      if (widget.onConnectBle != null)
        GroupChip(
          'BLE',
          palette: p,
          selected: _protocol == SessionProtocol.ble,
          onPressed: () => setState(() => _protocol = SessionProtocol.ble),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    if (_canSwitchProtocol && _protocol == SessionProtocol.telnet) {
      return TelnetEditor(
        workspace: widget.workspace,
        palette: p,
        onConnect: widget.onConnectTelnet,
        protocolSwitcher: _protocolSwitcher(),
        transparency: widget.transparency,
      );
    }
    if (_canSwitchProtocol && _protocol == SessionProtocol.mosh) {
      return MoshEditor(
        workspace: widget.workspace,
        palette: p,
        keys: _keys,
        onConnect: widget.onConnectMosh,
        protocolSwitcher: _protocolSwitcher(),
        transparency: widget.transparency,
      );
    }
    if (_canSwitchProtocol && _protocol == SessionProtocol.ble) {
      return BleEditor(
        workspace: widget.workspace,
        palette: p,
        onConnect: widget.onConnectBle,
        protocolSwitcher: _protocolSwitcher(),
      );
    }
    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: Column(
          children: [
            PageHeader(
              title: widget.hop != null
                  ? widget.hop!.original == null
                        ? s.addCustomHop
                        : s.editJumpHop(widget.hop!.index + 1)
                  : widget.host == null
                  ? s.newHost
                  : s.editHost,
              palette: p,
              backLabel: s.cancel,
              showBackIcon: false,
              onBack: () => Navigator.pop(context),
              trailing: widget.hop == null
                  ? null
                  : Text(
                      s.jumpHopNumber(widget.hop!.index + 1),
                      style: TextStyle(fontSize: 12, color: p.accent),
                    ),
            ),
            Expanded(
              child: WideContentFrame(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  children: [
                    if (_canSwitchProtocol) ...[
                      _protocolSwitcher(),
                      const SizedBox(height: 10),
                    ],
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
                          if (widget.hop == null) ...[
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
                                          style: const TextStyle(
                                            fontSize: 14.5,
                                          ),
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
                                      for (final group
                                          in widget.workspace.groups)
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
                                        onPressed: _toggleNewGroup,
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
                                            focusNode: _newGroupFocus,
                                            label: s.newGroup,
                                            palette: p,
                                            align: TextAlign.start,
                                          ),
                                        ),
                                        ActionButton(
                                          label: s.create,
                                          palette: p,
                                          height: 34,
                                          onPressed: _creatingGroupPending
                                              ? null
                                              : _createGroup,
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
                          AuthenticationRow(
                            palette: p,
                            value: _auth,
                            onChanged: (mode) => setState(() {
                              _auth = mode;
                              _password.clear();
                              _savePassword = false;
                            }),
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
                                          style: const TextStyle(
                                            fontSize: 14.5,
                                          ),
                                        ),
                                      ),
                                      TextAction(
                                        s.importGenerate,
                                        palette: p,
                                        onPressed: widget.onImportKey,
                                      ),
                                    ],
                                  ),
                                  if (_keys.isEmpty)
                                    Text(
                                      s.noPrivateKeys,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: p.muted,
                                      ),
                                    )
                                  else
                                    for (final key in _keys)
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
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    key.name,
                                                    style: TextStyle(
                                                      fontFamily: monoFont(
                                                        context,
                                                      ),
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w600,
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
                                        hint:
                                            widget.passwordSaved &&
                                                _savePassword
                                            ? s.savedPasswordHint
                                            : s.loginPassword,
                                        palette: p,
                                        mono: true,
                                        sensitive: true,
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
                                      (widget.hop == null &&
                                              widget.onSaveCredentials ==
                                                  null) ||
                                          _saving
                                      ? null
                                      : (value) => setState(
                                          () => _savePassword = value,
                                        ),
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
                    if (widget.hop == null) ...[
                      SurfaceGroup(
                        palette: p,
                        child: SettingsRow(
                          title: s.connectionPath,
                          onTap: _saving ? null : _openJumpPath,
                          trailing: FractionallySizedBox(
                            widthFactor: .75,
                            alignment: AlignmentDirectional.centerEnd,
                            child: Text(
                              jumpPathSummary(
                                s,
                                _draft(),
                                widget.workspace.hosts,
                              ),
                              textAlign: TextAlign.end,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13, color: p.accent),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SurfaceGroup(
                        palette: p,
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      s.proxy,
                                      style: const TextStyle(fontSize: 14.5),
                                    ),
                                  ),
                                  Wrap(
                                    spacing: 6,
                                    children: [
                                      GroupChip(
                                        s.proxyNone,
                                        palette: p,
                                        selected: _proxyType == ProxyType.none,
                                        onPressed: () => setState(
                                          () => _proxyType = ProxyType.none,
                                        ),
                                      ),
                                      GroupChip(
                                        'HTTP',
                                        palette: p,
                                        selected: _proxyType == ProxyType.http,
                                        onPressed: () => setState(() {
                                          if (_proxyType == ProxyType.none &&
                                              _proxyPort.text == '1080') {
                                            _proxyPort.text = '8080';
                                          }
                                          _proxyType = ProxyType.http;
                                        }),
                                      ),
                                      GroupChip(
                                        'SOCKS5',
                                        palette: p,
                                        selected:
                                            _proxyType == ProxyType.socks5,
                                        onPressed: () => setState(() {
                                          if (_proxyType == ProxyType.none &&
                                              _proxyPort.text == '8080') {
                                            _proxyPort.text = '1080';
                                          }
                                          _proxyType = ProxyType.socks5;
                                        }),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            if (_proxyType != ProxyType.none) ...[
                              Hairline(palette: p),
                              FieldRow(
                                label: s.proxyHost,
                                child: InlineField(
                                  controller: _proxyHost,
                                  label: s.proxyHost,
                                  hint: '127.0.0.1',
                                  palette: p,
                                  mono: true,
                                ),
                              ),
                              Hairline(palette: p),
                              FieldRow(
                                label: s.port,
                                child: InlineField(
                                  controller: _proxyPort,
                                  label: s.port,
                                  hint: _proxyType == ProxyType.http
                                      ? '8080'
                                      : '1080',
                                  palette: p,
                                  mono: true,
                                  keyboardType: TextInputType.number,
                                ),
                              ),
                              Hairline(palette: p),
                              FieldRow(
                                label: s.username,
                                child: InlineField(
                                  controller: _proxyUser,
                                  label: s.username,
                                  hint: s.optional,
                                  palette: p,
                                  mono: true,
                                ),
                              ),
                              Hairline(palette: p),
                              FieldRow(
                                label: s.password,
                                child: InlineField(
                                  controller: _proxyPassword,
                                  label: s.password,
                                  hint: s.optional,
                                  palette: p,
                                  obscure: true,
                                  sensitive: true,
                                  onChanged: (_) =>
                                      _proxyPasswordTouched = true,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            WideContentFrame(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Row(
                  children: [
                    Expanded(
                      child: ActionButton(
                        label: widget.hop == null ? s.saveOnly : s.cancel,
                        fontSize: 14.5,
                        palette: p,
                        onPressed: _saving
                            ? null
                            : widget.hop == null
                            ? () => _save()
                            : () => Navigator.pop(context),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ActionButton(
                        label: widget.hop != null
                            ? widget.hop!.original == null
                                  ? s.joinJumpPath
                                  : s.updateJumpHop
                            : s.connect,
                        fontSize: 14.5,
                        palette: p,
                        primary: true,
                        icon: widget.hop == null ? 'terminal' : 'check',
                        onPressed:
                            _saving ||
                                (widget.hop == null &&
                                    widget.onConnect == null &&
                                    widget.onConnectWithPath == null)
                            ? null
                            : () => _save(connect: widget.hop == null),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
