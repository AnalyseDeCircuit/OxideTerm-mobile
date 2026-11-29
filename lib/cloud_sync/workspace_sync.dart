import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../workspace/host_profile.dart';
import '../workspace/quick_command.dart';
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
