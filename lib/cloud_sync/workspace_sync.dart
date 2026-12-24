import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../workspace/ble_profile.dart';
import '../workspace/host_profile.dart';
import '../workspace/mosh_profile.dart';
import '../workspace/quick_command.dart';
import '../workspace/telnet_profile.dart';
import '../workspace/tunnel_rule.dart';
import '../workspace/workspace.dart';

Map<String, Object?> _endpoint(HostProfile h) => {
  'host': h.address,
  'port': h.port,
  'username': h.username,
  'auth_type': switch (h.authentication) {
    Authentication.keyboardInteractive => 'keyboard_interactive',
    final auth => auth.name,
  },
  'empty_password':
      h.useEmptyPassword && h.authentication == Authentication.password,
};
List<Map<String, Object?>> localSyncHosts(Workspace workspace) {
  final hosts = {for (final h in workspace.hosts) h.id: h};
  final groups = {for (final g in workspace.groups) g.id: g.name};
  return [
    for (final h in workspace.hosts)
      () {
        final resolved = resolveJumpPath(h, (id) => hosts[id]);
        return {
          'id': h.id,
          'name': h.name,
          'group': groups[h.groupId],
          'target': _endpoint(h),
          'hops': (resolved ?? const <HostProfile>[]).map(_endpoint).toList(),
          if (resolved == null) 'invalid': true,
        };
      }(),
  ];
}

String _identity(Map v) =>
    jsonEncode([v['host'], v['port'], v['username'], v['auth_type']]);
HostProfile _host(
  String id,
  String name,
  Map ep,
  String? key,
  List<JumpHop> hops,
) => HostProfile(
  id: id,
  name: name,
  address: ep['host'] as String,
  port: ep['port'] as int,
  username: ep['username'] as String,
  authentication: switch (ep['auth_type']) {
    'key' => Authentication.key,
    'password' => Authentication.password,
    'keyboard_interactive' => Authentication.keyboardInteractive,
    _ => throw const FormatException(),
  },
  keyId: key,
  useEmptyPassword: ep['empty_password'] == true,
  proxyChain: hops,
);

List<({HostProfile host, String? group})> syncUpdates(
  Workspace workspace,
  Map<String, dynamic> rows,
  Iterable<String> ids,
) {
  final old = {for (final h in workspace.hosts) h.id: h};
  return [
    for (final id in ids)
      () {
        final fields = rows[id] as Map;
        final target = fields['configuration']['target'] as Map;
        final hops = (fields['configuration']['hops'] as List).cast<Map>();
        final prior = old[id];
        final available = prior?.proxyChain ?? const <JumpHop>[];
        final path = <JumpHop>[];
        for (final ep in hops) {
          final identity = _identity(ep);
          final same = available
              .where((h) => _identity(_endpoint(h.profile)) == identity)
              .toList();
          final keep =
              same.length == 1 &&
                  hops.where((h) => _identity(h) == identity).length == 1
              ? same.single
              : null;
          final h = _host(
            keep?.id ?? const Uuid().v4(),
            keep?.name ?? ep['host'] as String,
            ep,
            keep?.keyId,
            [],
          );
          path.add(
            JumpHop(
              id: h.id,
              name: h.name,
              address: h.address,
              port: h.port,
              username: h.username,
              authentication: h.authentication,
              keyId: h.keyId,
              useEmptyPassword: h.useEmptyPassword,
              sourceHostId: keep?.sourceHostId,
            ),
          );
        }
        return (
          host: _host(
            id,
            fields['name'] as String? ?? id,
            target,
            prior != null && _identity(_endpoint(prior)) == _identity(target)
                ? prior.keyId
                : null,
            path,
          ),
          group: fields['group'] as String?,
        );
      }(),
  ];
}

List<Map<String, Object?>> localSyncForwards(Workspace workspace) {
  final hosts = {for (final h in workspace.hosts) h.id: h};
  final invalidHosts = {
    for (final h in workspace.hosts)
      if (resolveJumpPath(h, (id) => hosts[id]) == null) h.id,
  };
  return [
    for (final r in workspace.tunnelRules)
      if (hosts.containsKey(r.hostId) && !invalidHosts.contains(r.hostId))
        {
          'id': r.id,
          'host_id': r.hostId,
          'forward_type': r.type.name,
          'name': r.name,
          'bind_address': r.bindHost,
          'bind_port': r.bindPort,
          'target_host': r.targetHost,
          'target_port': r.targetPort,
        },
  ];
}

List<TunnelRule> syncForwardUpdates(
  Workspace workspace,
  Map<String, dynamic> rows,
  Iterable<String> ids,
) => [
  for (final id in ids)
    () {
      final fields = rows[id] as Map;
      final cfg = fields['configuration'] as Map;
      final type = TunnelType.values.byName(cfg['forward_type'] as String);
      final bindAddress = cfg['bind_address'] as String;
      final bindIp = TunnelRule.bindAddress(bindAddress);
      final allowExternal =
          type != TunnelType.dynamic && !(bindIp?.isLoopback ?? true);
      return TunnelRule(
        id: id,
        hostId: cfg['owner_connection_id'] as String,
        type: type,
        name: (fields['description'] as String?) ?? '',
        bindHost: bindAddress,
        bindPort: cfg['bind_port'] as int,
        targetHost: cfg['target_host'] as String,
        targetPort: cfg['target_port'] as int,
        allowExternal: allowExternal,
      );
    }(),
];

List<Map<String, Object?>> localSyncQuickCommands(Workspace workspace) => [
  for (final c in workspace.quickCommands)
    {'id': c.id, 'name': c.name, 'body': c.body},
];

List<QuickCommand> syncQuickCommandUpdates(
  Workspace workspace,
  Map<String, dynamic> rows,
  Iterable<String> ids, {
  Set<String>? validHostIds,
}) {
  final old = {for (final c in workspace.quickCommands) c.id: c};
  final hosts = validHostIds ?? {for (final h in workspace.hosts) h.id};
  return [
    for (final id in ids)
      () {
        final fields = rows[id] as Map;
        final cfg = fields['configuration'] as Map;
        final prior = old[id];
        final keepHost = prior?.hostId != null && hosts.contains(prior!.hostId)
            ? prior.hostId
            : null;
        return QuickCommand(
          id: id,
          name: fields['name'] as String? ?? id,
          body: cfg['body'] as String,
          hostId: keepHost,
          favorite: prior?.favorite ?? false,
        );
      }(),
  ];
}

List<Map<String, Object?>> localSyncTelnets(Workspace workspace) {
  final groups = {for (final g in workspace.groups) g.id: g.name};
  return [
    for (final t in workspace.telnetProfiles)
      {
        'id': t.id,
        'name': t.name,
        'group': groups[t.groupId],
        'host': t.address,
        'port': t.port,
        'input_line_ending': t.inputLineEnding.wireName,
        'output_line_ending': t.outputLineEnding.wireName,
      },
  ];
}

List<({TelnetProfile profile, String? group})> syncTelnetUpdates(
  Workspace workspace,
  Map<String, dynamic> rows,
  Iterable<String> ids,
) => [
  for (final id in ids)
    () {
      final fields = rows[id] as Map;
      final cfg = fields['configuration'] as Map;
      return (
        profile: TelnetProfile(
          id: id,
          name: fields['name'] as String? ?? id,
          address: cfg['host'] as String,
          port: cfg['port'] as int,
          inputLineEnding: TelnetLineEnding.fromWire(
            cfg['input_line_ending'] as String?,
          ),
          outputLineEnding: TelnetLineEnding.fromWire(
            cfg['output_line_ending'] as String?,
          ),
        ),
        group: fields['group'] as String?,
      );
    }(),
];

String _moshIdentity(String host, int port, String username, String authType) =>
    jsonEncode([host, port, username, authType]);

List<Map<String, Object?>> localSyncMoshes(Workspace workspace) {
  final groups = {for (final g in workspace.groups) g.id: g.name};
  return [
    for (final m in workspace.moshProfiles)
      {
        'id': m.id,
        'name': m.name,
        'group': groups[m.groupId],
        'host': m.address,
        'ssh_port': m.sshPort,
        'username': m.username,
        'auth_type': switch (m.authentication) {
          Authentication.keyboardInteractive => 'keyboard_interactive',
          final auth => auth.name,
        },
        'empty_password':
            m.useEmptyPassword && m.authentication == Authentication.password,
        'server_executable': m.serverExecutable,
        'udp_host_override': m.udpHostOverride,
        'udp_port': m.udpPort.toJson(),
        'ip_family': m.ipFamily.wireName,
        'prediction': m.prediction.wireName,
        'locale': m.locale,
      },
  ];
}

List<({MoshProfile profile, String? group})> syncMoshUpdates(
  Workspace workspace,
  Map<String, dynamic> rows,
  Iterable<String> ids,
) {
  final old = {for (final m in workspace.moshProfiles) m.id: m};
  return [
    for (final id in ids)
      () {
        final fields = rows[id] as Map;
        final cfg = fields['configuration'] as Map;
        final authType = cfg['auth_type'] as String;
        final prior = old[id];
        final priorAuth = prior == null
            ? null
            : switch (prior.authentication) {
                Authentication.keyboardInteractive => 'keyboard_interactive',
                final auth => auth.name,
              };
        final sameIdentity =
            prior != null &&
            _moshIdentity(
                  prior.address,
                  prior.sshPort,
                  prior.username,
                  priorAuth!,
                ) ==
                _moshIdentity(
                  cfg['host'] as String,
                  cfg['ssh_port'] as int,
                  cfg['username'] as String,
                  authType,
                );
        return (
          profile: MoshProfile(
            id: id,
            name: fields['name'] as String? ?? id,
            address: cfg['host'] as String,
            sshPort: cfg['ssh_port'] as int,
            username: cfg['username'] as String,
            authentication: switch (authType) {
              'key' => Authentication.key,
              'password' => Authentication.password,
              'keyboard_interactive' => Authentication.keyboardInteractive,
              _ => throw const FormatException(),
            },
            keyId: sameIdentity ? prior.keyId : null,
            useEmptyPassword: cfg['empty_password'] == true,
            serverExecutable:
                cfg['server_executable'] as String? ??
                MoshProfile.defaultServerExecutable,
            udpHostOverride: cfg['udp_host_override'] as String?,
            udpPort: MoshUdpPortSelection.fromJson(
              (cfg['udp_port'] as Map?)?.cast<String, dynamic>(),
            ),
            ipFamily: MoshIpFamily.fromWire(cfg['ip_family'] as String?),
            prediction: MoshPredictionMode.fromWire(
              cfg['prediction'] as String?,
            ),
            locale: cfg['locale'] as String?,
          ),
          group: fields['group'] as String?,
        );
      }(),
  ];
}

List<Map<String, Object?>> localSyncBles(Workspace workspace) {
  final groups = {for (final g in workspace.groups) g.id: g.name};
  return [
    for (final b in workspace.bleProfiles)
      {
        'id': b.id,
        'name': b.name,
        'group': groups[b.groupId],
        'device_id': b.syncDevice.id,
        'device_name': b.syncDevice.name,
        'service_uuid': b.normalizedServiceUuid,
        'encoding': b.encoding.wireName,
        'backspace_sequence': b.backspaceSequence.wireName,
        'delete_sequence': b.deleteSequence.wireName,
        'input_line_ending': b.inputLineEnding.wireName,
        'output_line_ending': b.outputLineEnding.wireName,
        'local_echo': b.localEcho,
        'mtu': b.mtu,
        'write_without_response': b.writeWithoutResponse,
      },
  ];
}

String _syncedBleDeviceId(Map cfg) {
  final mac = (cfg['device_mac'] as String?)?.trim() ?? '';
  final identifier = (cfg['platform_identifier'] as String?)?.trim() ?? '';
  final preferred = bleUsesPlatformIdentifier ? identifier : mac;
  final fallback = bleUsesPlatformIdentifier ? mac : identifier;
  final raw = preferred.isNotEmpty ? preferred : fallback;
  final id = raw.toLowerCase();
  return id.isEmpty || !isBleDeviceIdForCurrentPlatform(id) ? '' : id;
}

Map<String, String?> _unsupportedMergedBles(Map<String, dynamic> bles) {
  final rows = bles['merged'];
  final invalid = <String, String?>{};
  if (rows is! Map) return invalid;
  for (final entry in rows.entries) {
    final fields = entry.value;
    if (fields is! Map) continue;
    final cfg = fields['configuration'];
    if (cfg is Map && _syncedBleDeviceId(cfg).isEmpty) {
      invalid[entry.key.toString()] = fields['name'] as String?;
    }
  }
  return invalid;
}

/// IDs of merged BLE profiles whose applied identity cannot be used here.
Set<String> platformSkippedBleIds(Map<String, dynamic>? preview) {
  final rawBles = preview?['bles'];
  if (rawBles is! Map) return const {};
  return _unsupportedMergedBles(rawBles.cast<String, dynamic>()).keys.toSet();
}

/// Hides BLE rows whose applied identifiers cannot be used on this platform
/// and reports them in the skipped section without changing the native preview.
Map<String, dynamic>? platformVisiblePreview(Map<String, dynamic>? preview) {
  if (preview == null) return null;
  final rawBles = preview['bles'];
  if (rawBles is! Map) return preview;
  final bles = rawBles.cast<String, dynamic>();
  final invalid = _unsupportedMergedBles(bles);
  if (invalid.isEmpty) return preview;
  final updated = Map<String, dynamic>.from(bles);
  for (final section in const ['cloud', 'merged', 'local']) {
    final rows = bles[section];
    if (rows is! Map) continue;
    final copy = Map<String, dynamic>.from(rows);
    copy.removeWhere((id, _) => invalid.containsKey(id.toString()));
    updated[section] = copy;
  }
  final skipped = [
    for (final item in (preview['skipped'] as List? ?? const []))
      if (item is Map) Map<String, dynamic>.from(item),
  ];
  final seen = {
    for (final item in skipped)
      (item['kind']?.toString(), item['id']?.toString()),
  };
  for (final entry in invalid.entries) {
    if (seen.add(('ble', entry.key))) {
      skipped.add({
        'kind': 'ble',
        'id': entry.key,
        'name': entry.value,
        'reason': 'ble_device',
      });
    }
  }
  return {...preview, 'bles': updated, 'skipped': skipped};
}

/// IDs of merged BLE profiles that can actually be stored on the phone.
///
/// Entries whose only desktop identity is a device name produce an invalid
/// mobile profile and must never be acknowledged as applied.
List<String> appliedBleIds(Workspace workspace, Map<String, dynamic> rows) => [
  for (final entry in syncBleUpdates(workspace, rows, rows.keys))
    if (entry.profile.valid) entry.profile.id,
];

List<({BleProfile profile, String? group})> syncBleUpdates(
  Workspace workspace,
  Map<String, dynamic> rows,
  Iterable<String> ids,
) {
  final previous = {
    for (final profile in workspace.bleProfiles) profile.id: profile,
  };
  return ids.map((id) {
    final fields = rows[id] as Map;
    final cfg = fields['configuration'] as Map;
    final deviceName = cfg['device_name'] as String? ?? '';
    final deviceId = _syncedBleDeviceId(cfg);
    final service = cfg['service_uuid'] as String? ?? '';
    final source = (id: deviceId, name: deviceName);
    var local = source;
    var imported = false;
    // A cloud UUID identifies the source profile, not a local peripheral.
    // Only reuse a previous selection for the same profile, device and service.
    if (bleUsesPlatformIdentifier && deviceId.isNotEmpty) {
      final prior = previous[id];
      if (prior == null ||
          prior.syncDevice.id.toLowerCase() != deviceId ||
          prior.normalizedServiceUuid != canonicalBleUuid(service)) {
        imported = true;
        local = (id: '', name: '');
      } else if (prior.sourceDevice != null) {
        imported = true;
        local = (id: prior.deviceId, name: prior.deviceName);
      }
    }
    final terminal = cfg['terminal'] as Map?;
    return (
      profile: BleProfile(
        id: id,
        name: fields['name'] as String? ?? id,
        deviceId: local.id,
        sourceDevice: imported ? source : null,
        deviceName: local.name,
        serviceUuid: service,
        encoding: BleEncoding.fromWire(
          terminal?['encoding'] as String? ?? cfg['encoding'] as String?,
        ),
        backspaceSequence: BleBackspaceSequence.fromWire(
          terminal?['backspaceSequence'] as String? ??
              terminal?['backspace_sequence'] as String? ??
              cfg['backspaceSequence'] as String? ??
              cfg['backspace_sequence'] as String?,
        ),
        deleteSequence: BleDeleteSequence.fromWire(
          terminal?['deleteSequence'] as String? ??
              terminal?['delete_sequence'] as String? ??
              cfg['deleteSequence'] as String? ??
              cfg['delete_sequence'] as String?,
        ),
        inputLineEnding: BleLineEnding.fromWire(
          cfg['input_line_ending'] as String?,
        ),
        outputLineEnding: BleLineEnding.fromWire(
          cfg['output_line_ending'] as String?,
        ),
        localEcho: cfg['local_echo'] == true,
        mtu: switch (cfg['mtu']) {
          final int mtu when mtu >= 23 && mtu <= 517 => mtu,
          _ => null,
        },
        writeWithoutResponse: cfg['write_without_response'] as bool? ?? true,
      ),
      group: fields['group'] as String?,
    );
  }).toList();
}
