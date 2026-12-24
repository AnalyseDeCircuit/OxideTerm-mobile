import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../design/app_palette.dart';
import '../design/components.dart';
import '../design/page_parts.dart';
import '../l10n/generated/app_localizations.dart';
import '../settings/settings_controls.dart';
import '../workspace/host_profile.dart';
import '../workspace/mosh_profile.dart';
import '../workspace/session_info.dart';
import '../workspace/telnet_profile.dart';
import '../workspace/workspace.dart';
import 'connection_sheets.dart';

class TelnetEditor extends StatefulWidget {
  const TelnetEditor({
    super.key,
    required this.workspace,
    required this.palette,
    this.profile,
    this.onConnect,
    this.protocolSwitcher,
    this.transparency = .67,
  });

  final Workspace workspace;
  final AppPalette palette;
  final TelnetProfile? profile;
  final void Function(TelnetProfile profile)? onConnect;
  final Widget? protocolSwitcher;
  final double transparency;

  @override
  State<TelnetEditor> createState() => _TelnetEditorState();
}

class _TelnetEditorState extends State<TelnetEditor> {
  late final _id = widget.profile?.id ?? const Uuid().v4();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _port = TextEditingController(text: '23');
  TelnetLineEnding _inputEnding = TelnetLineEnding.none;
  TelnetLineEnding _outputEnding = TelnetLineEnding.none;
  String? _group;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.profile;
    if (existing != null) {
      _name.text = existing.name;
      _address.text = existing.address;
      _port.text = '${existing.port}';
      _group = existing.groupId;
      _inputEnding = existing.inputLineEnding;
      _outputEnding = existing.outputLineEnding;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _port.dispose();
    super.dispose();
  }

  TelnetProfile? _buildProfile(AppLocalizations s) {
    final host = _address.text.trim();
    final port = int.tryParse(_port.text.trim());
    if (host.isEmpty) {
      setState(() => _error = s.addressRequired);
      return null;
    }
    if (port == null || port < 1 || port > 65535) {
      setState(() => _error = s.portInvalid);
      return null;
    }
    final name = _name.text.trim().isEmpty ? host : _name.text.trim();
    return TelnetProfile(
      id: _id,
      name: name,
      address: host,
      port: port,
      groupId: _group,
      inputLineEnding: _inputEnding,
      outputLineEnding: _outputEnding,
    );
  }

  Future<void> _save({bool connect = false}) async {
    if (_saving) return;
    final s = AppLocalizations.of(context);
    final profile = _buildProfile(s);
    if (profile == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.workspace.saveTelnetProfile(profile);
      if (!mounted) return;
      Navigator.pop(context);
      if (connect) widget.onConnect?.call(profile);
    } catch (_) {
      if (mounted) setState(() => _error = s.saveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _lineEndingChips(
    TelnetLineEnding current,
    ValueChanged<TelnetLineEnding> onChanged,
    AppPalette p,
    AppLocalizations s,
  ) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final mode in TelnetLineEnding.values)
        GroupChip(
          switch (mode) {
            TelnetLineEnding.none => s.none,
            TelnetLineEnding.lf => 'LF',
            TelnetLineEnding.crlf => 'CRLF',
            TelnetLineEnding.cr => 'CR',
          },
          palette: p,
          selected: current == mode,
          onPressed: () => onChanged(mode),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    final p = widget.palette;
    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            PageHeader(
              title: widget.profile == null ? s.newHost : s.editHost,
              backLabel: s.hosts,
              palette: p,
              onBack: () => Navigator.pop(context),
              trailing: TextAction(
                s.save,
                palette: p,
                onPressed: _saving ? null : () => _save(),
              ),
            ),
            Expanded(
              child: WideContentFrame(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  children: [
                    if (widget.protocolSwitcher != null) ...[
                      widget.protocolSwitcher!,
                      const SizedBox(height: 12),
                    ],
                    if (_error != null) ...[
                      Text(
                        _error!,
                        style: TextStyle(
                          fontSize: 13,
                          color: p.colors['danger']!,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    SurfaceGroup(
                      palette: p,
                      child: Column(
                        children: [
                          InlineField(
                            controller: _name,
                            label: s.name,
                            hint: 'Core Router',
                            palette: p,
                          ),
                          Hairline(palette: p),
                          InlineField(
                            controller: _address,
                            label: s.address,
                            hint: '192.168.1.1',
                            palette: p,
                            keyboardType: TextInputType.url,
                          ),
                          Hairline(palette: p),
                          InlineField(
                            controller: _port,
                            label: s.port,
                            hint: '23',
                            palette: p,
                            keyboardType: TextInputType.number,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (widget.workspace.groups.isNotEmpty) ...[
                      SectionLabel(s.hostGroups, palette: p),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          GroupChip(
                            s.ungrouped,
                            palette: p,
                            selected: _group == null,
                            onPressed: () => setState(() => _group = null),
                          ),
                          for (final g in widget.workspace.groups)
                            GroupChip(
                              g.name,
                              palette: p,
                              selected: _group == g.id,
                              onPressed: () => setState(() => _group = g.id),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                    SectionLabel(s.telnetInputEnding, palette: p),
                    const SizedBox(height: 6),
                    _lineEndingChips(
                      _inputEnding,
                      (v) => setState(() => _inputEnding = v),
                      p,
                      s,
                    ),
                    const SizedBox(height: 12),
                    SectionLabel(s.telnetOutputEnding, palette: p),
                    const SizedBox(height: 6),
                    _lineEndingChips(
                      _outputEnding,
                      (v) => setState(() => _outputEnding = v),
                      p,
                      s,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      s.telnetPlaintextNote,
                      style: TextStyle(fontSize: 12.5, color: p.muted),
                    ),
                    const SizedBox(height: 16),
                    ActionButton(
                      label: widget.onConnect != null ? s.connect : s.save,
                      palette: p,
                      primary: true,
                      onPressed: _saving
                          ? null
                          : () => _save(connect: widget.onConnect != null),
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

class MoshEditor extends StatefulWidget {
  const MoshEditor({
    super.key,
    required this.workspace,
    required this.palette,
    this.profile,
    this.keys = const [],
    this.onConnect,
    this.protocolSwitcher,
    this.transparency = .67,
  });

  final Workspace workspace;
  final AppPalette palette;
  final MoshProfile? profile;
  final List<PrivateKeyInfo> keys;
  final void Function(MoshProfile profile)? onConnect;
  final Widget? protocolSwitcher;
  final double transparency;

  @override
  State<MoshEditor> createState() => _MoshEditorState();
}

class _MoshEditorState extends State<MoshEditor> {
  late final _id = widget.profile?.id ?? const Uuid().v4();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _sshPort = TextEditingController(text: '22');
  final _username = TextEditingController();
  final _serverBin = TextEditingController(
    text: MoshProfile.defaultServerExecutable,
  );
  final _udpHost = TextEditingController();
  final _udpPortStart = TextEditingController();
  final _udpPortEnd = TextEditingController();
  final _locale = TextEditingController();

  Authentication _auth = Authentication.key;
  String? _keyId;
  bool _emptyPassword = false;
  String? _group;
  MoshUdpPortMode _udpMode = MoshUdpPortMode.automatic;
  MoshIpFamily _ipFamily = MoshIpFamily.auto;
  MoshPredictionMode _prediction = MoshPredictionMode.adaptive;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.profile;
    if (existing != null) {
      _name.text = existing.name;
      _address.text = existing.address;
      _sshPort.text = '${existing.sshPort}';
      _username.text = existing.username;
      _auth = existing.authentication;
      _keyId = existing.keyId;
      _emptyPassword = existing.useEmptyPassword;
      _group = existing.groupId;
      _serverBin.text = existing.serverExecutable;
      _udpHost.text = existing.udpHostOverride ?? '';
      _udpMode = existing.udpPort.mode;
      if (existing.udpPort.port != null) {
        _udpPortStart.text = '${existing.udpPort.port}';
      }
      if (existing.udpPort.endPort != null) {
        _udpPortEnd.text = '${existing.udpPort.endPort}';
      }
      _ipFamily = existing.ipFamily;
      _prediction = existing.prediction;
      _locale.text = existing.locale ?? '';
    } else if (widget.keys.isNotEmpty) {
      _keyId = widget.keys.first.id;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _sshPort.dispose();
    _username.dispose();
    _serverBin.dispose();
    _udpHost.dispose();
    _udpPortStart.dispose();
    _udpPortEnd.dispose();
    _locale.dispose();
    super.dispose();
  }

  MoshProfile? _buildProfile(AppLocalizations s) {
    final host = _address.text.trim();
    final port = int.tryParse(_sshPort.text.trim());
    final user = _username.text.trim().isEmpty ? 'root' : _username.text.trim();
    if (host.isEmpty) {
      setState(() => _error = s.addressRequired);
      return null;
    }
    if (port == null || port < 1 || port > 65535) {
      setState(() => _error = s.portInvalid);
      return null;
    }
    MoshUdpPortSelection udpPort;
    switch (_udpMode) {
      case MoshUdpPortMode.automatic:
        udpPort = const MoshUdpPortSelection.automatic();
      case MoshUdpPortMode.fixed:
        final p = int.tryParse(_udpPortStart.text.trim());
        if (p == null || p < 1 || p > 65535) {
          setState(() => _error = s.portInvalid);
          return null;
        }
        udpPort = MoshUdpPortSelection.fixed(p);
      case MoshUdpPortMode.range:
        final start = int.tryParse(_udpPortStart.text.trim());
        final end = int.tryParse(_udpPortEnd.text.trim());
        if (start == null ||
            end == null ||
            start < 1 ||
            end > 65535 ||
            start > end) {
          setState(() => _error = s.portInvalid);
          return null;
        }
        udpPort = MoshUdpPortSelection.range(start, end);
    }
    final name = _name.text.trim().isEmpty ? host : _name.text.trim();
    final bin = _serverBin.text.trim().isEmpty
        ? MoshProfile.defaultServerExecutable
        : _serverBin.text.trim();
    return MoshProfile(
      id: _id,
      name: name,
      address: host,
      sshPort: port,
      username: user,
      authentication: _auth,
      groupId: _group,
      keyId: _auth == Authentication.key ? _keyId : null,
      useEmptyPassword: _auth == Authentication.password && _emptyPassword,
      serverExecutable: bin,
      udpHostOverride: _udpHost.text.trim().isEmpty
          ? null
          : _udpHost.text.trim(),
      udpPort: udpPort,
      ipFamily: _ipFamily,
      prediction: _prediction,
      locale: _locale.text.trim().isEmpty ? null : _locale.text.trim(),
    );
  }

  Future<void> _save({bool connect = false}) async {
    if (_saving) return;
    final s = AppLocalizations.of(context);
    final profile = _buildProfile(s);
    if (profile == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.workspace.saveMoshProfile(profile);
      if (!mounted) return;
      Navigator.pop(context);
      if (connect) widget.onConnect?.call(profile);
    } catch (_) {
      if (mounted) setState(() => _error = s.saveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    final p = widget.palette;
    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            PageHeader(
              title: widget.profile == null ? s.newHost : s.editHost,
              backLabel: s.hosts,
              palette: p,
              onBack: () => Navigator.pop(context),
              trailing: TextAction(
                s.save,
                palette: p,
                onPressed: _saving ? null : () => _save(),
              ),
            ),
            Expanded(
              child: WideContentFrame(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  children: [
                    if (widget.protocolSwitcher != null) ...[
                      widget.protocolSwitcher!,
                      const SizedBox(height: 12),
                    ],
                    if (_error != null) ...[
                      Text(
                        _error!,
                        style: TextStyle(
                          fontSize: 13,
                          color: p.colors['danger']!,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    SurfaceGroup(
                      palette: p,
                      child: Column(
                        children: [
                          InlineField(
                            controller: _name,
                            label: s.name,
                            hint: 'Dev Box',
                            palette: p,
                          ),
                          Hairline(palette: p),
                          InlineField(
                            controller: _address,
                            label: s.address,
                            hint: '192.0.2.10',
                            palette: p,
                            keyboardType: TextInputType.url,
                          ),
                          Hairline(palette: p),
                          InlineField(
                            controller: _sshPort,
                            label: s.port,
                            hint: '22',
                            palette: p,
                            keyboardType: TextInputType.number,
                          ),
                          Hairline(palette: p),
                          InlineField(
                            controller: _username,
                            label: s.username,
                            hint: 'ops',
                            palette: p,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SectionLabel(s.authentication, palette: p),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final auth in Authentication.values)
                          GroupChip(
                            s.authName(auth.name),
                            palette: p,
                            selected: _auth == auth,
                            onPressed: () => setState(() => _auth = auth),
                          ),
                      ],
                    ),
                    if (_auth == Authentication.key &&
                        widget.keys.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final key in widget.keys)
                            GroupChip(
                              key.name,
                              palette: p,
                              selected: _keyId == key.id,
                              onPressed: () => setState(() => _keyId = key.id),
                            ),
                        ],
                      ),
                    ],
                    if (_auth == Authentication.password) ...[
                      const SizedBox(height: 8),
                      SurfaceGroup(
                        palette: p,
                        child: SettingsRow(
                          title: s.emptyPassword,
                          trailing: CompactSwitch(
                            value: _emptyPassword,
                            label: s.emptyPassword,
                            palette: p,
                            onChanged: (v) =>
                                setState(() => _emptyPassword = v),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    if (widget.workspace.groups.isNotEmpty) ...[
                      SectionLabel(s.hostGroups, palette: p),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          GroupChip(
                            s.ungrouped,
                            palette: p,
                            selected: _group == null,
                            onPressed: () => setState(() => _group = null),
                          ),
                          for (final g in widget.workspace.groups)
                            GroupChip(
                              g.name,
                              palette: p,
                              selected: _group == g.id,
                              onPressed: () => setState(() => _group = g.id),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                    SectionLabel('Mosh', palette: p),
                    const SizedBox(height: 6),
                    SurfaceGroup(
                      palette: p,
                      child: Column(
                        children: [
                          InlineField(
                            controller: _serverBin,
                            label: s.moshServerPath,
                            hint: MoshProfile.defaultServerExecutable,
                            palette: p,
                          ),
                          Hairline(palette: p),
                          InlineField(
                            controller: _udpHost,
                            label: s.moshUdpHost,
                            hint: s.moshAuto,
                            palette: p,
                            keyboardType: TextInputType.url,
                          ),
                          Hairline(palette: p),
                          InlineField(
                            controller: _locale,
                            label: s.moshLocale,
                            hint: 'en_US.UTF-8',
                            palette: p,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    SectionLabel(s.moshUdpPort, palette: p),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        GroupChip(
                          s.moshAuto,
                          palette: p,
                          selected: _udpMode == MoshUdpPortMode.automatic,
                          onPressed: () => setState(
                            () => _udpMode = MoshUdpPortMode.automatic,
                          ),
                        ),
                        GroupChip(
                          s.moshFixed,
                          palette: p,
                          selected: _udpMode == MoshUdpPortMode.fixed,
                          onPressed: () =>
                              setState(() => _udpMode = MoshUdpPortMode.fixed),
                        ),
                        GroupChip(
                          s.moshRange,
                          palette: p,
                          selected: _udpMode == MoshUdpPortMode.range,
                          onPressed: () =>
                              setState(() => _udpMode = MoshUdpPortMode.range),
                        ),
                      ],
                    ),
                    if (_udpMode != MoshUdpPortMode.automatic) ...[
                      const SizedBox(height: 8),
                      SurfaceGroup(
                        palette: p,
                        child: Column(
                          children: [
                            InlineField(
                              controller: _udpPortStart,
                              label: s.moshUdpPort,
                              hint: '60000',
                              palette: p,
                              keyboardType: TextInputType.number,
                            ),
                            if (_udpMode == MoshUdpPortMode.range) ...[
                              Hairline(palette: p),
                              InlineField(
                                controller: _udpPortEnd,
                                label: s.moshRange,
                                hint: '61000',
                                palette: p,
                                keyboardType: TextInputType.number,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    SectionLabel(s.moshIpFamily, palette: p),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final family in MoshIpFamily.values)
                          GroupChip(
                            switch (family) {
                              MoshIpFamily.auto => s.moshAuto,
                              MoshIpFamily.ipv4 => 'IPv4',
                              MoshIpFamily.ipv6 => 'IPv6',
                            },
                            palette: p,
                            selected: _ipFamily == family,
                            onPressed: () => setState(() => _ipFamily = family),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ActionButton(
                      label: widget.onConnect != null ? s.connect : s.save,
                      palette: p,
                      primary: true,
                      onPressed: _saving
                          ? null
                          : () => _save(connect: widget.onConnect != null),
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

class ProtocolProfileMenuSheet extends StatefulWidget {
  const ProtocolProfileMenuSheet({
    super.key,
    required this.title,
    required this.badge,
    required this.groupId,
    required this.workspace,
    required this.palette,
    required this.transparency,
    required this.onAssignGroup,
    required this.onTerminal,
    required this.onEdit,
    required this.onRemove,
  });

  final String title;
  final String badge;
  final String? groupId;
  final Workspace workspace;
  final AppPalette palette;
  final double transparency;
  final Future<void> Function(String? groupId) onAssignGroup;
  final VoidCallback onTerminal;
  final VoidCallback onEdit;
  final Future<void> Function() onRemove;

  @override
  State<ProtocolProfileMenuSheet> createState() =>
      _ProtocolProfileMenuSheetState();
}

class _ProtocolProfileMenuSheetState extends State<ProtocolProfileMenuSheet> {
  bool _saving = false;
  String? _error;
  late String? _groupId = widget.groupId;

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _saving = true;
      _error = null;
    });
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
    final s = AppLocalizations.of(context);
    final p = widget.palette;
    return SheetFrame(
      palette: p,
      transparency: widget.transparency,
      children: [
        sheetTitle(widget.title, p, badge: widget.badge),
        sheetNote(s.groupMoveHint, p),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            GroupChip(
              s.ungrouped,
              palette: p,
              selected: _groupId == null,
              onPressed: _saving
                  ? null
                  : () => _run(() async {
                      await widget.onAssignGroup(null);
                      if (mounted) setState(() => _groupId = null);
                    }),
            ),
            for (final group in widget.workspace.groups)
              GroupChip(
                group.name,
                palette: p,
                selected: _groupId == group.id,
                onPressed: _saving
                    ? null
                    : () => _run(() async {
                        await widget.onAssignGroup(group.id);
                        if (mounted) setState(() => _groupId = group.id);
                      }),
              ),
          ],
        ),
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(fontSize: 12, color: p.colors['danger']),
          ),
        sheetActions([
          ActionButton(
            label: s.terminal,
            palette: p,
            height: 40,
            icon: 'terminal',
            onPressed: _saving ? null : widget.onTerminal,
          ),
          ActionButton(
            label: s.edit,
            palette: p,
            height: 40,
            icon: 'edit',
            onPressed: _saving ? null : widget.onEdit,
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
                : () => _run(() async {
                    await widget.onRemove();
                    if (context.mounted) Navigator.pop(context);
                  }),
          ),
        ]),
      ],
    );
  }
}
