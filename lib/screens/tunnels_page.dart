import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../design/app_palette.dart';
import '../design/components.dart';
import '../design/page_parts.dart';
import '../l10n/generated/app_localizations.dart';
import '../settings/app_settings.dart';
import '../settings/settings_controls.dart';
import '../ssh/connections.dart';
import '../workspace/host_profile.dart';
import '../workspace/session_info.dart';
import '../workspace/tunnel_rule.dart';
import '../workspace/workspace.dart';
import 'connection_sheets.dart' show sheetActions, sheetNote, sheetTitle;
import 'jump_path_page.dart' show jumpConnectionFailure, jumpFailureText;

String tunnelDetail(TunnelRule rule) => switch (rule.type) {
  TunnelType.local => '${rule.listener} → ${rule.target}',
  TunnelType.remote => '${rule.target} ← ${rule.listener}',
  TunnelType.dynamic => '${rule.listener} · SOCKS5',
};

String _typeName(AppLocalizations s, TunnelType type) => switch (type) {
  TunnelType.local => s.tunnelLocal,
  TunnelType.remote => s.tunnelRemote,
  TunnelType.dynamic => s.tunnelDynamic,
};

String _typeCode(TunnelType type) => switch (type) {
  TunnelType.local => 'L',
  TunnelType.remote => 'R',
  TunnelType.dynamic => 'D',
};

class TunnelsPage extends StatefulWidget {
  const TunnelsPage({
    super.key,
    required this.host,
    required this.workspace,
    required this.connections,
    required this.settings,
    required this.connect,
    required this.disconnect,
    this.connection,
    this.backLabel,
  });

  final HostProfile host;
  final SshConnection? connection;
  final Workspace workspace;
  final SshConnections connections;
  final AppSettings settings;
  final Future<void> Function(SshConnection) connect;
  final Future<void> Function(BuildContext, SshConnection) disconnect;
  final String? backLabel;

  @override
  State<TunnelsPage> createState() => _TunnelsPageState();
}

class _TunnelsPageState extends State<TunnelsPage> {
  SshConnection? _connection;
  bool _busy = false;
  AppLocalizations get s => AppLocalizations.of(context);
  AppPalette get p => widget.settings.palette;
  SshConnections get manager => widget.connections;
  bool get _saved => widget.workspace.hosts.any((h) => h.id == widget.host.id);

  @override
  void initState() {
    super.initState();
    _connection = widget.connection;
    final connection = _connection;
    if (connection != null) manager.retainTunnelView(connection);
  }

  @override
  void dispose() {
    final connection = _connection;
    // Removing the route may notify the shell while Flutter is finalizing it.
    if (connection != null) {
      final owner = manager;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => owner.releaseTunnelView(connection),
      );
    }
    super.dispose();
  }

  Iterable<SshConnection> get _candidates =>
      manager.connections.where((c) => c.host.id == widget.host.id);

  String _connectionLabel(SshConnection conn) =>
      '${conn.host.name} · ${conn.id.substring(0, 8)}';

  Future<SshConnection?> _selectConnection() async {
    final candidates = _candidates.toList();
    final choice = candidates.length < 2 && _connection == null
        ? (candidates.firstOrNull, candidates.isEmpty)
        : await showDesignSheet<(SshConnection?, bool)>(
            context,
            palette: p,
            builder: (ctx) => SheetFrame(
              palette: p,
              transparency: widget.settings.transparency,
              children: [
                sheetTitle(s.selectTunnelConnection, p),
                for (final connection in candidates)
                  _ResourceConnection(
                    label: _connectionLabel(connection),
                    status: _connectionStatus(connection),
                    palette: p,
                    onTap: () => Navigator.pop(ctx, (connection, false)),
                  ),
                ActionButton(
                  label: s.newConnection,
                  palette: p,
                  onPressed: () => Navigator.pop(ctx, (null, true)),
                ),
              ],
            ),
          );
    if (!mounted || choice == null) return null;
    final previous = _connection;
    final selected = choice.$2
        ? manager.openTunnelConnection(widget.host)
        : choice.$1!;
    if (previous != selected) {
      if (!choice.$2) manager.retainTunnelView(selected);
      setState(() => _connection = selected);
      if (previous != null) manager.releaseTunnelView(previous);
    }
    return selected;
  }

  String _connectionStatus(SshConnection connection) =>
      switch (connection.status) {
        ConnectionStatus.connected => s.connected,
        ConnectionStatus.connecting => s.connecting,
        ConnectionStatus.disconnected => s.disconnected,
      };

  String? _status(TunnelInstance? instance) {
    if (instance == null) return null;
    return switch (instance.failure) {
      TunnelFailure.bind => s.tunnelBindFailed,
      TunnelFailure.occupied => s.tunnelPortOccupied,
      TunnelFailure.target => s.tunnelTargetUnreachable,
      TunnelFailure.denied => s.tunnelDenied,
      TunnelFailure.stopUnconfirmed => s.tunnelStopUnconfirmed,
      null => switch (instance.status) {
        TunnelStatus.starting => s.tunnelStarting,
        TunnelStatus.stopping => s.tunnelStopping,
        TunnelStatus.interrupted => s.tunnelInterrupted,
        _ => null,
      },
    };
  }

  void _message(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) _message(s.saveFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reconnect(SshConnection connection) async {
    await widget.connect(connection);
    if (mounted &&
        connection.status == ConnectionStatus.disconnected &&
        connection.failure != ConnectionFailure.cancelled) {
      final failure = connection.failure;
      _message(
        failure == null
            ? s.connectionFailed
            : jumpConnectionFailure(s, connection, jumpFailureText(s, failure)),
      );
    }
  }

  Future<void> _start(TunnelRule rule) async {
    final connection = _connection ?? await _selectConnection();
    if (!mounted || connection == null) return;
    if (connection.status == ConnectionStatus.disconnected &&
        !connection.everConnected &&
        connection.failure == null) {
      await _reconnect(connection);
    }
    if (!mounted) return;
    if (connection.status == ConnectionStatus.connected) {
      await manager.startTunnel(connection, rule);
    } else if (connection.everConnected) {
      _message(s.tunnelManualRestart);
    } else if (connection.status == ConnectionStatus.connecting) {
      _message(s.connecting);
    }
  }

  bool _activeElsewhere(TunnelRule rule) => _candidates.any(
    (c) => c != _connection && c.tunnel(rule.id)?.active == true,
  );

  Future<bool> _stopForChange(TunnelRule rule) async {
    if (_activeElsewhere(rule)) {
      _message(s.tunnelOtherConnection);
      return false;
    }
    final connection = _connection;
    if (connection != null) {
      await manager.stopTunnel(connection, rule.id);
      if (connection.tunnel(rule.id)?.active == true) {
        if (mounted) _message(s.tunnelStopUnconfirmed);
        return false;
      }
    }
    return mounted;
  }

  Future<void> _edit([TunnelRule? rule]) async {
    if (_busy) return;
    if (rule != null && _activeElsewhere(rule)) {
      _message(s.tunnelOtherConnection);
      return;
    }
    final active = rule != null && _connection?.tunnel(rule.id)?.active == true;
    final result = await Navigator.push<(TunnelRule, bool)>(
      context,
      MaterialPageRoute(
        builder: (_) => _TunnelEditor(
          hostId: widget.host.id,
          palette: p,
          rule: rule,
          active: active,
          canStart:
              _connection?.everConnected != true ||
              _connection?.status == ConnectionStatus.connected,
        ),
      ),
    );
    if (!mounted || result == null) return;
    await _run(() async {
      if (rule != null && !await _stopForChange(rule)) return;
      if (_saved) {
        await widget.workspace.saveTunnel(result.$1);
      } else {
        manager.saveTemporaryTunnel(_connection!, result.$1);
      }
      if (mounted && result.$2) await _start(result.$1);
    });
  }

  Future<void> _delete(TunnelRule rule) async {
    final agreed = await showDesignSheet<bool>(
      context,
      palette: p,
      builder: (ctx) => SheetFrame(
        palette: p,
        transparency: widget.settings.transparency,
        children: [
          sheetTitle(rule.label, p),
          sheetNote(s.deleteTunnelNotice, p),
          sheetActions([
            ActionButton(
              label: s.cancel,
              palette: p,
              onPressed: () => Navigator.pop(ctx),
            ),
            ActionButton(
              label: s.delete,
              palette: p,
              danger: true,
              onPressed: () => Navigator.pop(ctx, true),
            ),
          ]),
        ],
      ),
    );
    if (!mounted || agreed != true) return;
    await _run(() async {
      if (!await _stopForChange(rule)) return;
      if (_saved) {
        await widget.workspace.removeTunnel(rule.id);
        manager.forgetInactiveTunnel(rule.hostId, rule.id);
      } else {
        manager.removeTemporaryTunnel(_connection!, rule.id);
      }
    });
  }

  void _toggle(TunnelRule rule) {
    final connection = _connection;
    if (connection?.tunnel(rule.id)?.active == true) {
      _run(() => manager.stopTunnel(connection!, rule.id));
    } else {
      _run(() => _start(rule));
    }
  }

  void _actions(TunnelRule rule) => showDesignSheet<void>(
    context,
    palette: p,
    builder: (ctx) => ListenableBuilder(
      listenable: manager,
      builder: (_, _) {
        final instance = _connection?.tunnel(rule.id);
        final active = instance?.active ?? false;
        final uncertain = instance?.failure == TunnelFailure.stopUnconfirmed;
        final address = rule.type == TunnelType.dynamic
            ? 'socks5://${rule.listener}'
            : rule.listener;
        return SheetFrame(
          palette: p,
          transparency: widget.settings.transparency,
          children: [
            sheetTitle(
              rule.label,
              p,
              badge: '${_typeCode(rule.type)} ${_typeName(s, rule.type)}',
            ),
            _TunnelFlow(
              rule: rule,
              palette: p,
              animate: instance?.status == TunnelStatus.running,
            ),
            if (_status(instance) case final status?) sheetNote(status, p),
            LayoutBuilder(
              builder: (_, constraints) {
                final actions = [
                  ActionButton(
                    label: s.copy,
                    palette: p,
                    icon: 'copy',
                    height: 40,
                    onPressed: () async {
                      Navigator.pop(ctx);
                      await Clipboard.setData(ClipboardData(text: address));
                      if (mounted) _message(s.copied);
                    },
                  ),
                  ActionButton(
                    label: active ? s.stopTunnel : s.startTunnel,
                    palette: p,
                    icon: active ? 'stop' : 'play',
                    height: 40,
                    onPressed: uncertain
                        ? null
                        : () {
                            Navigator.pop(ctx);
                            _toggle(rule);
                          },
                  ),
                  ActionButton(
                    label: s.edit,
                    palette: p,
                    icon: 'edit',
                    height: 40,
                    onPressed: () {
                      Navigator.pop(ctx);
                      _edit(rule);
                    },
                  ),
                  ActionButton(
                    label: s.delete,
                    palette: p,
                    danger: true,
                    filledDanger: false,
                    icon: 'trash',
                    height: 40,
                    onPressed: () {
                      Navigator.pop(ctx);
                      _delete(rule);
                    },
                  ),
                ];
                // Keep labels readable in long translations and at larger type sizes.
                if (constraints.maxWidth < 300 ||
                    MediaQuery.textScalerOf(ctx).scale(12) > 14) {
                  return Column(
                    spacing: 8,
                    children: [
                      sheetActions(actions.sublist(0, 2)),
                      sheetActions(actions.sublist(2)),
                    ],
                  );
                }
                return sheetActions(actions);
              },
            ),
          ],
        );
      },
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([manager, widget.workspace]),
    builder: (_, _) {
      final connection = _connection;
      final rules = <String, TunnelRule>{
        if (connection != null)
          for (final rule in connection.temporaryRules) rule.id: rule,
        for (final rule in widget.workspace.tunnelRules)
          if (rule.hostId == widget.host.id) rule.id: rule,
        if (connection != null)
          for (final instance in connection.tunnels)
            if (instance.active || !_saved) instance.rule.id: instance.rule,
      }.values.toList();
      final connecting = connection?.status == ConnectionStatus.connecting;
      final disconnected = connection?.status == ConnectionStatus.disconnected;
      final showDisconnect = connection?.status == ConnectionStatus.connected;
      return Scaffold(
        backgroundColor: p.background,
        body: SafeArea(
          child: Column(
            children: [
              PageHeader(
                title: s.portTunnels,
                backLabel: widget.backLabel,
                palette: p,
                onBack: () => Navigator.pop(context),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (showDisconnect)
                      SmallIconButton(
                        icon: 'more',
                        label: s.disconnectConnection,
                        onPressed: _busy
                            ? null
                            : () => widget.disconnect(context, connection!),
                      ),
                    SmallIconButton(
                      icon: 'plus',
                      label: s.newTunnel,
                      width: 44,
                      onPressed: _busy ? null : _edit,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    if (connecting || disconnected) ...[
                      SurfaceGroup(
                        palette: p,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: Row(
                            spacing: 8,
                            children: [
                              Expanded(
                                child: Text(
                                  connecting
                                      ? s.connecting
                                      : connection!.everConnected
                                      ? s.tunnelManualRestart
                                      : s.disconnected,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: p.secondary,
                                  ),
                                ),
                              ),
                              if (disconnected)
                                TextAction(
                                  connection!.everConnected
                                      ? s.reconnect
                                      : s.connect,
                                  palette: p,
                                  onPressed: _busy
                                      ? null
                                      : () =>
                                            _run(() => _reconnect(connection)),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: SectionLabel(
                            connection == null
                                ? widget.host.name
                                : _connectionLabel(connection),
                            palette: p,
                            trailing: MaterialLocalizations.of(context)
                                .formatDecimal(rules.length),
                          ),
                        ),
                        if (widget.connection == null && _candidates.isNotEmpty)
                          SmallIconButton(
                            icon: 'chevron',
                            label: s.selectTunnelConnection,
                            onPressed: _busy ? null : _selectConnection,
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (rules.isEmpty)
                      SurfaceGroup(
                        palette: p,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            spacing: 8,
                            children: [
                              Text(
                                s.noTunnels,
                                style: TextStyle(fontSize: 13, color: p.muted),
                              ),
                              ActionButton(
                                label: s.newTunnel,
                                icon: 'plus',
                                primary: true,
                                height: 36,
                                palette: p,
                                onPressed: _edit,
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      SurfaceGroup(
                        palette: p,
                        child: Column(
                          children: [
                            for (var i = 0; i < rules.length; i++) ...[
                              if (i > 0) Hairline(palette: p, start: 54),
                              _row(rules[i], connection?.tunnel(rules[i].id)),
                            ],
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget _row(TunnelRule rule, TunnelInstance? instance) {
    final active = instance?.active ?? false;
    final status = _status(instance);
    final color = status != null
        ? p.colors['warn']!
        : active
        ? p.colors['ok']!
        : p.secondary;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 58),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          spacing: 12,
          children: [
            Expanded(
              child: InkWell(
                onTap: _busy ? null : () => _actions(rule),
                child: Row(
                  spacing: 12,
                  children: [
                    Container(
                      width: 26,
                      constraints: const BoxConstraints(minHeight: 26),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _typeCode(rule.type),
                        style: TextStyle(
                          fontFamily: monoFont(context),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          height: 1.2,
                          color: color,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            spacing: 4,
                            children: [
                              Flexible(
                                child: Text(
                                  rule.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontVariations: [
                                      FontVariation('wght', 590),
                                    ],
                                  ),
                                ),
                              ),
                              DesignIcon('chevron', size: 13, color: p.muted),
                            ],
                          ),
                          Text(
                            tunnelDetail(rule),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: monoFont(context),
                              fontSize: 12,
                              color: p.muted,
                            ),
                          ),
                          if (status != null)
                            Text(
                              status,
                              style: TextStyle(fontSize: 12, color: color),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            CompactSwitch(
              value: active,
              label: '${active ? s.stopTunnel : s.startTunnel} ${rule.label}',
              palette: p,
              layoutHeight: 42,
              activeColor: instance?.status == TunnelStatus.starting
                  ? p.colors['warn']
                  : null,
              onChanged:
                  _busy ||
                      instance?.failure == TunnelFailure.stopUnconfirmed ||
                      instance?.status == TunnelStatus.stopping
                  ? null
                  : (_) => _toggle(rule),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResourceConnection extends StatelessWidget {
  const _ResourceConnection({
    required this.label,
    required this.status,
    required this.palette,
    required this.onTap,
  });
  final String label, status;
  final AppPalette palette;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: FieldRow(
      label: label,
      sheet: true,
      child: Text(
        status,
        textAlign: TextAlign.end,
        style: TextStyle(fontSize: 12, color: palette.muted),
      ),
    ),
  );
}

class _TunnelEditor extends StatefulWidget {
  const _TunnelEditor({
    required this.hostId,
    required this.palette,
    required this.canStart,
    this.rule,
    this.active = false,
  });
  final String hostId;
  final AppPalette palette;
  final TunnelRule? rule;
  final bool canStart, active;
  @override
  State<_TunnelEditor> createState() => _TunnelEditorState();
}

class _TunnelEditorState extends State<_TunnelEditor> {
  late final _name = TextEditingController(text: widget.rule?.name);
  late final _bind = TextEditingController(
    text: widget.rule?.bindHost ?? '127.0.0.1',
  );
  late final _port = TextEditingController(
    text: widget.rule?.bindPort.toString(),
  );
  late final _target = TextEditingController(
    text: widget.rule?.targetHost ?? '127.0.0.1',
  );
  late final _targetPort = TextEditingController(
    text: widget.rule?.targetPort == 0
        ? null
        : widget.rule?.targetPort.toString(),
  );
  late var _type = widget.rule?.type ?? TunnelType.local;
  late var _external = widget.rule?.allowExternal ?? false;
  bool _submitted = false;
  AppPalette get p => widget.palette;
  AppLocalizations get s => AppLocalizations.of(context);
  bool get _dynamic => _type == TunnelType.dynamic;

  TunnelRule get _draft => TunnelRule(
    id: widget.rule?.id ?? '',
    hostId: widget.hostId,
    type: _type,
    name: _name.text.trim(),
    bindHost: _bind.text.trim(),
    bindPort: int.tryParse(_port.text.trim()) ?? 0,
    targetHost: _dynamic ? '' : _target.text.trim(),
    targetPort: _dynamic ? 0 : int.tryParse(_targetPort.text.trim()) ?? 0,
    allowExternal: !_dynamic && _external,
  );

  @override
  void dispose() {
    for (final controller in [_name, _bind, _port, _target, _targetPort]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _submit(bool start) {
    final draft = _draft;
    if (!draft.valid) {
      setState(() => _submitted = true);
      return;
    }
    Navigator.pop(context, (
      TunnelRule(
        id: widget.rule?.id ?? const Uuid().v4(),
        hostId: draft.hostId,
        type: draft.type,
        name: draft.name,
        bindHost: draft.bindHost,
        bindPort: draft.bindPort,
        targetHost: draft.targetHost,
        targetPort: draft.targetPort,
        allowExternal: draft.allowExternal,
      ),
      start,
    ));
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    bool numeric = false,
    bool mono = true,
    String? hint,
  }) => FieldRow(
    label: label,
    child: InlineField(
      label: label,
      controller: controller,
      palette: p,
      mono: mono,
      hint: hint,
      keyboardType: numeric ? TextInputType.number : TextInputType.text,
      onChanged: (_) => setState(() {}),
    ),
  );

  Widget _group(List<Widget> children) => SurfaceGroup(
    palette: p,
    child: Column(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) Hairline(palette: p, start: 16),
          children[i],
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    final listenAddress = TunnelRule.bindAddress(draft.bindHost);
    final listenValid =
        listenAddress != null &&
        (listenAddress.isLoopback || draft.allowExternal);
    final remote = _type == TunnelType.remote;
    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: Column(
          children: [
            PageHeader(
              title: widget.rule == null ? s.newTunnel : s.editTunnel,
              palette: p,
              backLabel: s.cancel,
              showBackIcon: false,
              onBack: () => Navigator.pop(context),
              trailing: Text(
                '${_typeCode(_type)} ${_dynamic ? 'SOCKS5' : _typeName(s, _type)}',
                textAlign: TextAlign.end,
                style: TextStyle(fontSize: 12, color: p.accent),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                children: [
                  if (widget.active) ...[
                    sheetNote(s.tunnelRunningEdit, p),
                    const SizedBox(height: 8),
                  ],
                  _group([
                    _field(s.name, _name, mono: false),
                    FieldRow(
                      label: s.tunnelType,
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: InsetGroup(
                          palette: p,
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            children: [
                              for (final type in TunnelType.values)
                                FilterChipButton(
                                  label:
                                      '${_typeName(s, type)} ${_typeCode(type)}',
                                  selected: _type == type,
                                  palette: p,
                                  horizontalPadding: 5,
                                  onPressed: () => setState(() {
                                    _type = type;
                                    if (_dynamic) {
                                      _external = false;
                                      if (TunnelRule.bindAddress(
                                            _bind.text.trim(),
                                          )?.isLoopback !=
                                          true) {
                                        _bind.text = '127.0.0.1';
                                      }
                                    }
                                  }),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  _TunnelFlow(rule: draft, palette: p, animate: true),
                  const SizedBox(height: 14),
                  SectionLabel(
                    remote ? s.serverListener : s.phoneListener,
                    palette: p,
                  ),
                  const SizedBox(height: 8),
                  _group([
                    _field(s.bindAddress, _bind, hint: '127.0.0.1'),
                    _field(s.bindPort, _port, numeric: true, hint: '1–65535'),
                    if (!_dynamic)
                      FieldRow(
                        label: s.allowExternalTunnel,
                        child: Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: CompactSwitch(
                            value: _external,
                            label: s.allowExternalTunnel,
                            palette: p,
                            onChanged: (value) =>
                                setState(() => _external = value),
                          ),
                        ),
                      ),
                  ]),
                  if (_external || remote || _dynamic)
                    _note(
                      _dynamic ? s.socksNotice : s.externalTunnelNotice,
                      warning: _external,
                    ),
                  if (_submitted && !listenValid)
                    _note(s.tunnelBindFailed, warning: true),
                  if (_submitted && !TunnelRule.validPort(draft.bindPort))
                    _note(s.portInvalid, warning: true),
                  if (!_dynamic) ...[
                    const SizedBox(height: 14),
                    SectionLabel(
                      remote ? s.remoteTarget : s.localTarget,
                      palette: p,
                    ),
                    const SizedBox(height: 8),
                    _group([
                      _field(s.targetAddress, _target, hint: s.addressHint),
                      _field(
                        s.targetPort,
                        _targetPort,
                        numeric: true,
                        hint: '1–65535',
                      ),
                    ]),
                    if (_submitted && !TunnelRule.validTarget(draft.targetHost))
                      _note(s.addressRequired, warning: true),
                    if (_submitted && !TunnelRule.validPort(draft.targetPort))
                      _note(s.portInvalid, warning: true),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
              child: sheetActions([
                ActionButton(
                  label: widget.active ? s.stopAndSave : s.saveOnly,
                  palette: p,
                  onPressed: () => _submit(false),
                ),
                ActionButton(
                  label: widget.active ? s.saveAndRestart : s.saveAndStart,
                  palette: p,
                  primary: true,
                  onPressed: widget.canStart ? () => _submit(true) : null,
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _note(String text, {required bool warning}) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12,
        color: warning ? p.colors['warn'] : p.secondary,
      ),
    ),
  );
}

class _TunnelFlow extends StatelessWidget {
  const _TunnelFlow({
    required this.rule,
    required this.palette,
    required this.animate,
  });
  final TunnelRule rule;
  final AppPalette palette;
  final bool animate;
  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    final remote = rule.type == TunnelType.remote;
    final dynamic = rule.type == TunnelType.dynamic;
    final listener = rule.bindPort == 0 ? '${rule.bindHost}:—' : rule.listener;
    final target = rule.targetPort == 0 ? '${rule.targetHost}:—' : rule.target;
    final moving = animate && !MediaQuery.disableAnimationsOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: palette.colors['ui-surface-2'],
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.hairline, width: .5),
      ),
      child: Row(
        spacing: 8,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _node(context, 'phone', s.phone, remote ? target : listener),
          ),
          SizedBox(
            width: MediaQuery.textScalerOf(context).scale(12) > 14 ? 64 : 84,
            height: 30,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(height: 2, color: palette.hairline),
                if (moving)
                  Positioned.fill(
                    child: _TunnelPulse(remote: remote, color: palette.accent),
                  ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(width: .5, color: palette.hairline),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 3,
                    children: [
                      DesignIcon('lock', size: 10, color: palette.accent),
                      Text(
                        remote ? 'SSH ◀' : 'SSH ▶',
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: palette.accent,
                          fontFamily: monoFont(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _node(
              context,
              'server',
              s.sshServer,
              remote
                  ? listener
                  : dynamic
                  ? 'SOCKS5'
                  : target,
            ),
          ),
        ],
      ),
    );
  }

  Widget _node(
    BuildContext context,
    String icon,
    String label,
    String endpoint,
  ) => Column(
    spacing: 2,
    children: [
      Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: palette.surface,
          border: Border.all(width: .5, color: palette.hairline),
          borderRadius: BorderRadius.circular(10),
        ),
        child: DesignIcon(icon, size: 16, color: palette.secondary),
      ),
      Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: palette.secondary),
      ),
      Text(
        endpoint,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 12,
          fontFamily: monoFont(context),
          color: palette.ink,
        ),
      ),
    ],
  );
}

class _TunnelPulse extends StatefulWidget {
  const _TunnelPulse({required this.remote, required this.color});
  final bool remote;
  final Color color;
  @override
  State<_TunnelPulse> createState() => _TunnelPulseState();
}

class _TunnelPulseState extends State<_TunnelPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _phase;
  @override
  void initState() {
    super.initState();
    _phase = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..repeat();
  }

  @override
  void dispose() {
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _PulsePainter(_phase, widget.remote, widget.color));
}

class _PulsePainter extends CustomPainter {
  _PulsePainter(this.phase, this.remote, this.color) : super(repaint: phase);
  final AnimationController phase;
  final bool remote;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    for (final offset in [0.0, .5]) {
      final progress = (phase.value + offset) % 1;
      final left = (size.width + 22) * (remote ? 1 - progress : progress) - 22;
      final alpha = (progress < .5 ? progress * 5 : (1 - progress) * 5).clamp(
        0.0,
        1.0,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, size.height / 2 - 1, 22, 2),
          const Radius.circular(1),
        ),
        Paint()..color = color.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PulsePainter oldDelegate) =>
      oldDelegate.remote != remote ||
      oldDelegate.color != color ||
      oldDelegate.phase != phase;
}
