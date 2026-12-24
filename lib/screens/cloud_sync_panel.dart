part of 'cloud_pull_page.dart';

extension _SyncPanel on _CloudPullBodyState {
  Widget _passwordRow(PasswordChange change, AppPalette p, AppLocalizations s) {
    String label(PasswordAction action) => switch (action) {
      PasswordAction.upload => '${s.syncPhone} → ${s.syncCloud}',
      PasswordAction.download => '${s.syncCloud} → ${s.syncPhone}',
      PasswordAction.clear => s.syncClearPassword,
      PasswordAction.skip => s.syncSkipPassword,
    };
    final t = change.target;
    final title = [
      if (t.mosh) 'Mosh',
      t.owner.name,
      if (t.hop != null) '${s.jumpHost} ${t.hop! + 1}',
    ].join(' · ');
    final enabled = change.options.isNotEmpty;
    return InkWell(
      onTap: !enabled || _busy
          ? null
          : () async {
              final choice = await _pick(
                p,
                title,
                change.action,
                change.options,
                label,
              );
              if (mounted && choice != null) _selectPassword(change, choice);
            },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: TextStyle(fontSize: 14, color: p.ink)),
            Text(
              t.host.endpoint,
              style: TextStyle(
                fontSize: 12,
                color: p.muted,
                fontFamily: monoFont(context),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    !enabled
                        ? s.cloudConflict
                        : change.action == null
                        ? s.syncConflicts
                        : label(change.action!),
                    style: TextStyle(
                      fontSize: 13,
                      color: enabled ? p.accent : p.secondary,
                    ),
                  ),
                ),
                if (enabled) DesignIcon('chevron', size: 14, color: p.muted),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _forwardConfigText(
    Map value,
    Map<String, dynamic> hosts,
    AppLocalizations s,
  ) {
    final type = value['forward_type'] as String? ?? 'local';
    final kind = switch (type) {
      'remote' => 'R',
      'dynamic' => 'D',
      _ => 'L',
    };
    final bind = '${value['bind_address']}:${value['bind_port']}';
    final ownerId = value['owner_connection_id'] as String? ?? '';
    final hostName = (hosts[ownerId]?['name'] ?? ownerId).toString();
    final route = type == 'dynamic'
        ? '$kind · $bind'
        : '$kind · $bind → ${value['target_host']}:${value['target_port']}';
    return hostName.isEmpty ? route : '$route · $hostName';
  }

  List<({String key, String label, String value})> _bleFieldRows(
    Map config,
    AppLocalizations s,
  ) {
    final terminal = config['terminal'];
    Object? read(String key, [List<String> aliases = const []]) {
      if (terminal is Map && terminal[key] != null) return terminal[key];
      if (config[key] != null) return config[key];
      for (final alias in aliases) {
        if (terminal is Map && terminal[alias] != null) return terminal[alias];
        if (config[alias] != null) return config[alias];
      }
      return null;
    }

    String identity(Object? value) {
      final text = value?.toString().trim() ?? '';
      return text.isEmpty ? s.none : text;
    }

    String ending(Object? value) {
      final raw = value?.toString() ?? 'none';
      return raw == 'none' ? s.none : raw.toUpperCase();
    }

    String toggle(Object? value, {required bool fallback}) {
      final on = value is bool ? value : fallback;
      return on ? s.bleOn : s.bleOff;
    }

    final encoding = read('encoding');
    final backspace = read('backspace_sequence', const ['backspaceSequence']);
    final delete = read('delete_sequence', const ['deleteSequence']);
    final mtu = config['mtu'];
    return [
      (
        key: 'device_name',
        label: s.bleDevice,
        value: identity(config['device_name']),
      ),
      (
        key: 'device_mac',
        label: s.bleDeviceMac,
        value: identity(config['device_mac']),
      ),
      (
        key: 'platform_identifier',
        label: s.blePlatformIdentifier,
        value: identity(config['platform_identifier']),
      ),
      (
        key: 'service_uuid',
        label: s.bleServiceLabel,
        value: identity(config['service_uuid']),
      ),
      (
        key: 'encoding',
        label: s.bleEncoding,
        value: encoding == null
            ? s.none
            : BleEncoding.fromWire(encoding.toString()).label,
      ),
      (
        key: 'mtu',
        label: s.bleMtu,
        value: mtu == null ? s.none : mtu.toString(),
      ),
      (
        key: 'write_without_response',
        label: s.bleWriteWithoutResponse,
        value: toggle(config['write_without_response'], fallback: true),
      ),
      (
        key: 'input_line_ending',
        label: s.telnetInputEnding,
        value: ending(config['input_line_ending']),
      ),
      (
        key: 'output_line_ending',
        label: s.telnetOutputEnding,
        value: ending(config['output_line_ending']),
      ),
      (
        key: 'local_echo',
        label: s.bleLocalEcho,
        value: toggle(config['local_echo'], fallback: false),
      ),
      (
        key: 'backspace_sequence',
        label: s.bleBackspaceKey,
        value: BleBackspaceSequence.fromWire(backspace?.toString()).label,
      ),
      (
        key: 'delete_sequence',
        label: s.bleDeleteKey,
        value: BleDeleteSequence.fromWire(delete?.toString()).label,
      ),
    ];
  }

  List<({String key, String label})> _bleChangedFields(
    List<Map> configs,
    AppLocalizations s,
  ) {
    if (configs.length < 2) return const [];
    final rows = [
      for (final config in configs)
        {for (final row in _bleFieldRows(config, s)) row.key: row},
    ];
    final first = rows.first;
    return [
      for (final row in first.values)
        if (rows.skip(1).any((other) => other[row.key]?.value != row.value))
          (key: row.key, label: row.label),
    ];
  }

  String _bleChangedText(
    Map config,
    List<({String key, String label})> fields,
    AppLocalizations s,
  ) {
    final rows = {for (final row in _bleFieldRows(config, s)) row.key: row};
    return [
      for (final field in fields)
        '${field.label}: ${rows[field.key]?.value ?? s.none}',
    ].join('\n');
  }

  String _valueText(
    Object? value,
    AppLocalizations s, {
    String kind = 'connection',
    Map<String, dynamic> hosts = const {},
  }) {
    if (value == null) return s.none;
    if (value is bool) return value ? s.syncKeep : s.delete;
    if (kind == 'forward' && value is Map) {
      return _forwardConfigText(value, hosts, s);
    }
    if (kind == 'quick_command' && value is Map) {
      return value['body']?.toString() ?? s.none;
    }
    if (kind == 'telnet' && value is Map) {
      final host = value['host']?.toString() ?? '';
      final port = value['port'];
      return [
        port == 23 || port == null ? host : '$host:$port',
        for (final (field, label) in [
          ('input_line_ending', s.telnetInputEnding),
          ('output_line_ending', s.telnetOutputEnding),
        ])
          if (value[field] != null && value[field] != 'none')
            '$label: ${value[field].toString().toUpperCase()}',
      ].join(' · ');
    }
    if (kind == 'mosh' && value is Map) {
      final authType = value['auth_type'] as String? ?? 'password';
      final authName = s.authName(
        authType == 'keyboard_interactive' ? 'keyboardInteractive' : authType,
      );
      final port = value['ssh_port'] ?? 22;
      final extra = value['empty_password'] == true
          ? ' · ${s.emptyPassword}'
          : '';
      final udp = value['udp_port'] as Map?;
      return [
        "${value['username']}@${value['host']}:$port · $authName$extra",
        if (value['server_executable'] != null &&
            value['server_executable'] != MoshProfile.defaultServerExecutable)
          "${s.moshServerPath}: ${value['server_executable']}",
        if (value['udp_host_override'] != null)
          "${s.moshUdpHost}: ${value['udp_host_override']}",
        if (udp?['mode'] == 'fixed') "${s.moshUdpPort}: ${udp!['port']}",
        if (udp?['mode'] == 'range')
          "${s.moshUdpPort}: ${udp!['start']}–${udp['end']}",
        if (value['ip_family'] == 'ipv4') 'IPv4',
        if (value['ip_family'] == 'ipv6') 'IPv6',
        if (value['prediction'] == 'always')
          '${s.moshPrediction}: ${s.moshPredictAlways}',
        if (value['prediction'] == 'never')
          '${s.moshPrediction}: ${s.moshPredictNever}',
        if (value['locale'] != null) "${s.moshLocale}: ${value['locale']}",
      ].join(' · ');
    }
    if (kind == 'ble' && value is Map) {
      final device =
          (value['device_name'] ??
                  value['device_mac'] ??
                  value['platform_identifier'] ??
                  '')
              .toString();
      final service = value['service_uuid']?.toString() ?? '';
      final terminal = value['terminal'];
      final encoding =
          (terminal is Map ? terminal['encoding'] : null)?.toString() ??
          value['encoding']?.toString();
      return [
        if (device.isNotEmpty) device,
        if (service.isNotEmpty) '${s.bleServiceLabel}: $service',
        if (encoding != null)
          '${s.bleEncoding}: ${BleEncoding.fromWire(encoding).label}',
        if (value['local_echo'] == true) s.bleLocalEcho,
      ].join(' · ');
    }
    if (value is Map && value.containsKey('target')) {
      String endpoint(Map e) =>
          "${e['username']}@${e['host']}:${e['port']} · ${s.authName(e['auth_type'] == 'keyboard_interactive' ? 'keyboardInteractive' : e['auth_type'] as String)}${e['empty_password'] == true ? ' · ${s.emptyPassword}' : ''}";
      return [
        ...(value['hops'] as List).cast<Map>(),
        value['target'] as Map,
      ].map(endpoint).join(' → ');
    }
    return value.toString();
  }

  String _fieldLabel(
    String key,
    AppLocalizations s, {
    String kind = 'connection',
  }) => switch (kind) {
    'forward' => switch (key) {
      'description' => s.name,
      'configuration' => s.portTunnels,
      _ => s.delete,
    },
    'quick_command' => switch (key) {
      'name' => s.name,
      'configuration' => s.commandText,
      _ => s.delete,
    },
    'ble' => switch (key) {
      'name' => s.name,
      'group' => s.hostGroups,
      'configuration' => s.bleDevice,
      _ => s.delete,
    },
    _ => switch (key) {
      'name' => s.name,
      'group' => s.hostGroups,
      'configuration' => s.address,
      _ => s.delete,
    },
  };

  String _itemTitle(
    String kind,
    String id,
    Map? row,
    Map? fallback,
    Map<String, dynamic> hosts,
  ) {
    final data = row ?? fallback;
    if (kind == 'forward') {
      final desc = data?['description']?.toString().trim() ?? '';
      if (desc.isNotEmpty) return desc;
      final cfg = data?['configuration'];
      if (cfg is Map) {
        final type = cfg['forward_type'] as String? ?? 'local';
        final bind = '${cfg['bind_address']}:${cfg['bind_port']}';
        return type == 'dynamic'
            ? bind
            : '$bind → ${cfg['target_host']}:${cfg['target_port']}';
      }
      return id;
    }
    return (data?['name'] ?? id).toString();
  }

  String _kindTag(String kind, AppLocalizations s) => switch (kind) {
    'forward' => s.portTunnels,
    'quick_command' => s.quickCommands,
    'telnet' => 'Telnet',
    'mosh' => 'Mosh',
    'ble' => 'BLE',
    _ => 'SSH',
  };

  String _skipReason(AppLocalizations s, String reason) => switch (reason) {
    'proxy' => s.cloudSkipProxy,
    'authentication' => s.cloudSkipAuth,
    'ssh_options' => s.cloudSkipSsh,
    'jump' => s.jumpUnavailable,
    'mosh_jump' => s.moshJumpUnsupported,
    'rebind' => s.cloudSkipRebind,
    'owner' => s.cloudSkipOwner,
    'socks' => s.cloudSkipSocks,
    'command' => s.cloudSkipCommand,
    'pre_connect' => s.cloudSkipPreConnect,
    'ble_device' => s.cloudSkipBleDevice,
    'unsupported_mode' => s.cloudSkipBleMode,
    _ => s.cloudSkipInvalid,
  };

  String _skippedTitle(Map item) {
    final id = item['id'];
    final remote = item['name'] as String?;
    if (remote != null && remote.trim().isNotEmpty) return remote;
    final workspace = widget.workspace;
    final local = switch (item['kind']) {
      'forward' =>
        workspace.tunnelRules.where((r) => r.id == id).firstOrNull?.label,
      'quick_command' =>
        workspace.quickCommands.where((r) => r.id == id).firstOrNull?.name,
      'telnet' =>
        workspace.telnetProfiles.where((r) => r.id == id).firstOrNull?.name,
      'mosh' =>
        workspace.moshProfiles.where((r) => r.id == id).firstOrNull?.name,
      'ble' => workspace.bleProfiles.where((r) => r.id == id).firstOrNull?.name,
      _ => workspace.hosts.where((r) => r.id == id).firstOrNull?.name,
    };
    return local ?? id as String;
  }

  bool _needsLocalKeyForInbound(String id, Map<String, dynamic> merged) {
    final host = syncUpdates(widget.workspace, merged, [id]).single.host;
    return (host.authentication == Authentication.key && host.keyId == null) ||
        host.proxyChain.any(
          (hop) =>
              hop.authentication == Authentication.key && hop.keyId == null,
        );
  }

  bool _needsLocalKeyForMosh(String id, Map<String, dynamic> mergedMoshes) {
    final profile = syncMoshUpdates(widget.workspace, mergedMoshes, [
      id,
    ]).single.profile;
    return profile.authentication == Authentication.key &&
        profile.keyId == null;
  }

  List<Widget> _buildSyncPanel(
    BuildContext context,
    AppPalette p,
    AppLocalizations s,
  ) {
    final w = _worker;
    if (w == null) {
      return [
        _banner(
          p: p,
          icon: 'check',
          text: s.syncComplete,
          foreground: p.accent,
          background: p.colors['accent-soft']!,
          border: p.accent.withValues(alpha: .35),
        ),
        const SizedBox(height: 16),
        if (widget.onBindKeys != null) ...[
          ActionButton(
            label: s.bindLocalKey,
            icon: 'key',
            palette: p,
            onPressed: widget.onBindKeys,
          ),
          const SizedBox(height: 8),
        ],
        if (widget.onOpenHosts != null) ...[
          ActionButton(
            label: s.cloudViewHosts,
            palette: p,
            primary: true,
            onPressed: widget.onOpenHosts,
          ),
          const SizedBox(height: 8),
        ],
        ActionButton(
          label: s.cloudChangeSource,
          palette: p,
          primary: widget.onOpenHosts == null,
          onPressed: _switchSource,
        ),
      ];
    }

    final preview = platformVisiblePreview(w.preview);
    final local = (preview?['local'] as Map?)?.cast<String, dynamic>() ?? {},
        cloud = (preview?['cloud'] as Map?)?.cast<String, dynamic>() ?? {},
        merged = (preview?['merged'] as Map?)?.cast<String, dynamic>() ?? {};
    final forwardsSection =
        (preview?['forwards'] as Map?)?.cast<String, dynamic>() ?? const {};
    final localForwards =
            (forwardsSection['local'] as Map?)?.cast<String, dynamic>() ?? {},
        cloudForwards =
            (forwardsSection['cloud'] as Map?)?.cast<String, dynamic>() ?? {},
        mergedForwards =
            (forwardsSection['merged'] as Map?)?.cast<String, dynamic>() ?? {};
    final commandsSection =
        (preview?['quick_commands'] as Map?)?.cast<String, dynamic>() ??
        const {};
    final localCommands =
            (commandsSection['local'] as Map?)?.cast<String, dynamic>() ?? {},
        cloudCommands =
            (commandsSection['cloud'] as Map?)?.cast<String, dynamic>() ?? {},
        mergedCommands =
            (commandsSection['merged'] as Map?)?.cast<String, dynamic>() ?? {};
    final telnetsSection =
        (preview?['telnets'] as Map?)?.cast<String, dynamic>() ?? const {};
    final localTelnets =
            (telnetsSection['local'] as Map?)?.cast<String, dynamic>() ?? {},
        cloudTelnets =
            (telnetsSection['cloud'] as Map?)?.cast<String, dynamic>() ?? {},
        mergedTelnets =
            (telnetsSection['merged'] as Map?)?.cast<String, dynamic>() ?? {};
    final moshesSection =
        (preview?['moshes'] as Map?)?.cast<String, dynamic>() ?? const {};
    final localMoshes =
            (moshesSection['local'] as Map?)?.cast<String, dynamic>() ?? {},
        cloudMoshes =
            (moshesSection['cloud'] as Map?)?.cast<String, dynamic>() ?? {},
        mergedMoshes =
            (moshesSection['merged'] as Map?)?.cast<String, dynamic>() ?? {};
    final blesSection =
        (preview?['bles'] as Map?)?.cast<String, dynamic>() ?? const {};
    final localBles =
            (blesSection['local'] as Map?)?.cast<String, dynamic>() ?? {},
        cloudBles =
            (blesSection['cloud'] as Map?)?.cast<String, dynamic>() ?? {},
        mergedBles =
            (blesSection['merged'] as Map?)?.cast<String, dynamic>() ?? {};
    final conflicts = (preview?['conflicts'] as List?) ?? [];
    final allConflictsStaged = conflicts.every(
      (c) => _stagedChoices.containsKey((c as Map)['token'] as String),
    );
    final hostContext = merged.isEmpty ? cloud : merged;
    final excludedItems = (preview?['skipped'] as List? ?? const [])
        .cast<Map>();
    final resolved = preview?['resolved'] as bool? ?? false;
    final plan = _passwordPlan;
    final stale =
        !w.pending &&
        (widget.workspace.revision != _revision ||
            (plan != null &&
                plan.revision != widget.credentials.passwordRevision));

    List<({String kind, String id, Map? before, Map? after, bool deletedItem})>
    collectSectionChanges(
      String kind,
      Map<String, dynamic> before,
      Map<String, dynamic> after,
      List deletedList,
      List outgoingList,
      bool outbound,
    ) {
      final deletedSet = deletedList.toSet();
      final outgoingSet = outgoingList.toSet();
      final ids = {...before.keys, ...after.keys}.where((id) {
        if (!after.containsKey(id) && !deletedSet.contains(id)) return false;
        if (outbound && !outgoingSet.contains(id) && !resolved) {
          return false;
        }
        return jsonEncode(before[id]) != jsonEncode(after[id]);
      });
      return [
        for (final id in ids)
          (
            kind: kind,
            id: id,
            before: before[id] as Map?,
            after: after[id] as Map?,
            deletedItem: !outbound && deletedSet.contains(id),
          ),
      ];
    }

    List<Widget> changes(String title, bool outbound) {
      final items = [
        ...collectSectionChanges(
          'connection',
          outbound ? cloud : local,
          merged,
          (preview?['deleted'] as List?) ?? const [],
          (preview?['outgoing'] as List?) ?? const [],
          outbound,
        ),
        ...collectSectionChanges(
          'forward',
          outbound ? cloudForwards : localForwards,
          mergedForwards,
          (forwardsSection['deleted'] as List?) ?? const [],
          (forwardsSection['outgoing'] as List?) ?? const [],
          outbound,
        ),
        ...collectSectionChanges(
          'quick_command',
          outbound ? cloudCommands : localCommands,
          mergedCommands,
          (commandsSection['deleted'] as List?) ?? const [],
          (commandsSection['outgoing'] as List?) ?? const [],
          outbound,
        ),
        ...collectSectionChanges(
          'telnet',
          outbound ? cloudTelnets : localTelnets,
          mergedTelnets,
          (telnetsSection['deleted'] as List?) ?? const [],
          (telnetsSection['outgoing'] as List?) ?? const [],
          outbound,
        ),
        ...collectSectionChanges(
          'mosh',
          outbound ? cloudMoshes : localMoshes,
          mergedMoshes,
          (moshesSection['deleted'] as List?) ?? const [],
          (moshesSection['outgoing'] as List?) ?? const [],
          outbound,
        ),
        ...collectSectionChanges(
          'ble',
          outbound ? cloudBles : localBles,
          mergedBles,
          (blesSection['deleted'] as List?) ?? const [],
          (blesSection['outgoing'] as List?) ?? const [],
          outbound,
        ),
      ];

      return [
        SectionLabel(
          title,
          palette: p,
          trailing: items.isEmpty ? null : '${items.length}',
        ),
        const SizedBox(height: 6),
        SurfaceGroup(
          palette: p,
          child: Column(
            children: [
              if (items.isEmpty)
                SettingsRow(
                  title: s.syncNoChanges,
                  trailing: const SizedBox.shrink(),
                ),
              for (final (index, item) in items.indexed) ...[
                if (index != 0) Hairline(palette: p),
                _changeRow(
                  context: context,
                  p: p,
                  s: s,
                  kind: item.kind,
                  id: item.id,
                  before: item.before,
                  after: item.after,
                  hosts: hostContext,
                  needsKey:
                      !outbound &&
                      item.after != null &&
                      ((item.kind == 'connection' &&
                              _needsLocalKeyForInbound(item.id, merged)) ||
                          (item.kind == 'mosh' &&
                              _needsLocalKeyForMosh(item.id, mergedMoshes))),
                  deletedTunnelCount:
                      item.kind == 'connection' && item.deletedItem
                      ? widget.workspace.tunnelRules
                            .where((r) => r.hostId == item.id)
                            .length
                      : 0,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
      ];
    }

    final errorMessage = stale ? s.syncRefresh : _errorMessage(s);

    return [
      if (!w.pending) ...[
        ...changes(s.syncToPhone, false),
        ...changes(s.syncToCloud, true),
        if (plan != null) ...[
          SectionLabel(
            s.syncLoginPasswords,
            palette: p,
            trailing: '${plan.changes.length}',
          ),
          const SizedBox(height: 6),
          SurfaceGroup(
            palette: p,
            child: Column(
              children: [
                if (plan.changes.isEmpty)
                  SettingsRow(
                    title: s.syncNoChanges,
                    trailing: const SizedBox.shrink(),
                  ),
                for (final (i, change) in plan.changes.indexed) ...[
                  if (i != 0) Hairline(palette: p),
                  _passwordRow(change, p, s),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (excludedItems.isNotEmpty) ...[
          SectionLabel(
            s.cloudUnsupported,
            palette: p,
            trailing: '${excludedItems.length}',
          ),
          const SizedBox(height: 6),
          SurfaceGroup(
            palette: p,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, entry) in excludedItems.indexed) ...[
                  if (index != 0) Hairline(palette: p),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_kindTag(entry['kind'] as String, s)} · ${_skippedTitle(entry)}',
                          style: TextStyle(fontSize: 14, color: p.ink),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _skipReason(s, entry['reason'] as String),
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.35,
                            color: p.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (conflicts.isNotEmpty) ...[
          SectionLabel(
            s.syncConflicts,
            palette: p,
            trailing: '${conflicts.length}',
          ),
          const SizedBox(height: 6),
          for (final c in conflicts) ...[
            () {
              final kind = (c as Map)['kind'] as String? ?? 'connection';
              final id = c['id'].toString();
              final (beforeMap, afterMap) = switch (kind) {
                'forward' => (localForwards, cloudForwards),
                'quick_command' => (localCommands, cloudCommands),
                'telnet' => (localTelnets, cloudTelnets),
                'mosh' => (localMoshes, cloudMoshes),
                'ble' => (localBles, cloudBles),
                _ => (local, cloud),
              };
              return _conflictCard(
                context: context,
                p: p,
                s: s,
                w: w,
                kind: kind,
                conflict: c,
                itemName: _itemTitle(
                  kind,
                  id,
                  beforeMap[id] as Map?,
                  afterMap[id] as Map?,
                  hostContext,
                ),
                hosts: hostContext,
                stale: stale,
              );
            }(),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 2),
        ],
      ],
      if (w.pendingPasswords) ...[
        SurfaceGroup(palette: p, child: _passwordSwitch(p, s)),
        _scopeNote(p, s.syncPendingPasswords),
        const SizedBox(height: 12),
      ],
      if (errorMessage != null) ...[
        _banner(
          p: p,
          icon: 'alert',
          text: errorMessage,
          foreground: p.colors['danger']!,
          background: p.colors['danger-soft']!,
          border: p.colors['danger']!.withValues(alpha: .35),
        ),
        const SizedBox(height: 12),
      ],
      ActionButton(
        label: w.pending
            ? s.syncResume
            : _includePasswords && plan == null
            ? s.syncPreviewPasswords
            : s.syncConfirm,
        palette: p,
        primary: true,
        onPressed:
            _busy ||
                stale ||
                (!w.pending && !allConflictsStaged) ||
                (w.pendingPasswords && !_includePasswords) ||
                plan?.ready == false
            ? null
            : () => _syncAction(_confirmSync),
      ),
      const SizedBox(height: 8),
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

  Widget _changeRow({
    required BuildContext context,
    required AppPalette p,
    required AppLocalizations s,
    required String kind,
    required String id,
    required Map? before,
    required Map? after,
    required Map<String, dynamic> hosts,
    required bool needsKey,
    required int deletedTunnelCount,
  }) {
    final isAdd = before == null;
    final isDelete = after == null;
    final badgeLabel = isAdd
        ? s.add
        : isDelete
        ? s.delete
        : s.edit;
    final badgeFg = isAdd
        ? p.accent
        : isDelete
        ? p.colors['danger']!
        : p.secondary;
    final badgeBg = isAdd
        ? p.colors['accent-soft']!
        : isDelete
        ? p.colors['danger-soft']!
        : p.colors['ui-inset-well']!;
    final title = _itemTitle(kind, id, after, before, hosts);
    final keys = switch (kind) {
      'forward' => const ['description', 'configuration'],
      'quick_command' => const ['name', 'configuration'],
      _ => const ['name', 'group', 'configuration'],
    };
    final diffs = [
      if (after != null)
        for (final k in keys)
          if (!(before == null && (k == 'name' || k == 'description')) &&
              jsonEncode(before?[k]) != jsonEncode(after[k]))
            (
              key: k,
              label: _fieldLabel(k, s, kind: kind),
              text: () {
                final beforeValue = before?[k], afterValue = after[k];
                if (kind == 'ble' &&
                    k == 'configuration' &&
                    beforeValue is Map &&
                    afterValue is Map) {
                  final fields = _bleChangedFields([
                    beforeValue,
                    afterValue,
                  ], s);
                  if (fields.isNotEmpty) {
                    final beforeRows = {
                      for (final row in _bleFieldRows(beforeValue, s))
                        row.key: row,
                    };
                    final afterRows = {
                      for (final row in _bleFieldRows(afterValue, s))
                        row.key: row,
                    };
                    return [
                      for (final field in fields)
                        '${field.label}: ${beforeRows[field.key]?.value ?? s.none} → ${afterRows[field.key]?.value ?? s.none}',
                    ].join('\n');
                  }
                }
                return [
                  if (before != null)
                    _valueText(beforeValue, s, kind: kind, hosts: hosts),
                  _valueText(afterValue, s, kind: kind, hosts: hosts),
                ].join(' → ');
              }(),
            ),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _pillTag(label: badgeLabel, fg: badgeFg, bg: badgeBg),
              if (kind != 'connection')
                _pillTag(
                  label: _kindTag(kind, s),
                  fg: p.secondary,
                  bg: p.colors['ui-inset-well']!,
                ),
              Text(
                title,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                  color: p.ink,
                ),
              ),
            ],
          ),
          for (final diff in diffs) ...[
            const SizedBox(height: 6),
            Text(
              diff.label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: p.muted,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              diff.text,
              style: TextStyle(
                fontSize: 12,
                height: 1.35,
                fontFamily: diff.key == 'configuration'
                    ? monoFont(context)
                    : null,
                color: p.secondary,
              ),
            ),
          ],
          if (needsKey || deletedTunnelCount > 0) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                if (needsKey)
                  _pillTag(
                    label: s.cloudBindKey,
                    fg: p.accent,
                    bg: p.colors['accent-soft']!,
                    icon: 'key',
                  ),
                if (deletedTunnelCount > 0)
                  _pillTag(
                    label:
                        '${s.delete} · ${s.portTunnels} ($deletedTunnelCount)',
                    fg: p.colors['danger']!,
                    bg: p.colors['danger-soft']!,
                    icon: 'alert',
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _conflictCard({
    required BuildContext context,
    required AppPalette p,
    required AppLocalizations s,
    required CloudSyncWorker w,
    required String kind,
    required Map conflict,
    required String itemName,
    required Map<String, dynamic> hosts,
    required bool stale,
  }) {
    final field = conflict['field'] as String;
    final candidates = (conflict['candidates'] as List).cast<Map>();
    final token = conflict['token'] as String;
    final bleChanged = kind == 'ble' && field == 'configuration'
        ? _bleChangedFields([
            for (final candidate in candidates)
              if (candidate['value'] is Map) candidate['value'] as Map,
          ], s)
        : const <({String key, String label})>[];
    return SurfaceGroup(
      palette: p,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: p.colors['danger-soft'],
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                DesignIcon('alert', size: 14, color: p.colors['danger']),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$itemName · ${_fieldLabel(field, s, kind: kind)}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: p.colors['danger'],
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (final (index, v) in candidates.indexed) ...[
            if (index != 0) Hairline(palette: p),
            () {
              final operation = v['operation'] as String;
              final selected = _stagedChoices[token] == operation;
              return Semantics(
                selected: selected,
                button: true,
                child: InkWell(
                  onTap: _busy || stale
                      ? null
                      : () => _stageChoice(token, operation),
                  child: ColoredBox(
                    color: selected
                        ? p.colors['accent-soft']!
                        : Colors.transparent,
                    child: Opacity(
                      opacity: _busy || stale ? .55 : 1,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    v['phone'] == true
                                        ? s.syncPhone
                                        : s.syncCloud,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: v['phone'] == true
                                          ? p.accent
                                          : p.secondary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    bleChanged.isNotEmpty && v['value'] is Map
                                        ? _bleChangedText(
                                            v['value'] as Map,
                                            bleChanged,
                                            s,
                                          )
                                        : _valueText(
                                            v['value'],
                                            s,
                                            kind: kind,
                                            hosts: hosts,
                                          ),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      height: 1.35,
                                      fontFamily: field == 'configuration'
                                          ? monoFont(context)
                                          : null,
                                      color: p.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Icon(
                              selected
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_unchecked,
                              color: selected ? p.accent : p.muted,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }(),
          ],
        ],
      ),
    );
  }
}
