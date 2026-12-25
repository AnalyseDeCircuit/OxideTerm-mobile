enum Authentication { key, password, keyboardInteractive }

enum ProxyType { none, http, socks5 }

/// Optional HTTP CONNECT or SOCKS5 proxy for establishing an SSH TCP socket.
/// Proxy passwords are stored separately in the system keystore, never in JSON.
class SshProxyConfig {
  const SshProxyConfig({
    required this.type,
    required this.host,
    required this.port,
    this.username,
  });

  final ProxyType type;
  final String host;
  final int port;
  final String? username;

  bool get valid =>
      type != ProxyType.none &&
      host.trim().isNotEmpty &&
      port >= 1 &&
      port <= 65535;

  String get summary {
    final proto = switch (type) {
      ProxyType.http => 'HTTP',
      ProxyType.socks5 => 'SOCKS5',
      ProxyType.none => '',
    };
    final endpoint = host.contains(':') && !host.startsWith('[')
        ? '[$host]:$port'
        : '$host:$port';
    return '$proto · $endpoint';
  }

  Map<String, Object?> toJson() => {
    'type': type.name,
    'host': host,
    'port': port,
    if (username != null && username!.isNotEmpty) 'username': username,
  };

  factory SshProxyConfig.fromJson(Map<String, dynamic> data) => SshProxyConfig(
    type: ProxyType.values.byName(data['type'] as String),
    host: data['host'] as String,
    port: data['port'] as int,
    username: data['username'] as String?,
  );
}

class HostProfile {
  const HostProfile({
    required this.id,
    required this.name,
    required this.address,
    required this.port,
    required this.username,
    required this.authentication,
    this.groupId,
    this.keyId,
    this.jumpHostId,
    this.proxyChain = const [],
    this.proxy,
    this.useEmptyPassword = false,
  });

  final String id;
  final String name;
  final String address;
  final int port;
  final String username;
  final Authentication authentication;
  final String? groupId;
  final String? keyId;
  final String? jumpHostId;
  final List<JumpHop> proxyChain;
  final SshProxyConfig? proxy;
  final bool useEmptyPassword;

  String get endpoint {
    final host = address.contains(':') && !address.startsWith('[')
        ? '[$address]'
        : address;
    return '$username@$host${port == 22 ? '' : ':$port'}';
  }

  HostProfile withGroup(String? id) => _copy(id, keyId, proxyChain);

  HostProfile withLocalKeys(String? key, List<JumpHop> hops) =>
      _copy(groupId, key, List.unmodifiable(hops));

  bool referencesKey(String key) =>
      keyId == key || proxyChain.any((hop) => hop.keyId == key);

  HostProfile _copy(String? id, String? key, List<JumpHop> hops) => HostProfile(
    id: this.id,
    name: name,
    address: address,
    port: port,
    username: username,
    authentication: authentication,
    groupId: id,
    keyId: key,
    jumpHostId: jumpHostId,
    proxyChain: hops,
    proxy: proxy,
    useEmptyPassword: useEmptyPassword,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'address': address,
    'port': port,
    'username': username,
    'authentication': authentication.name,
    'groupId': groupId,
    'keyId': keyId,
    'jumpHostId': jumpHostId,
    if (proxyChain.isNotEmpty)
      'proxyChain': proxyChain.map((hop) => hop.toJson()).toList(),
    if (proxy != null && proxy!.valid) 'proxy': proxy!.toJson(),
    'useEmptyPassword': useEmptyPassword,
  };

  factory HostProfile.fromJson(Map<String, dynamic> data) => HostProfile(
    id: data['id'] as String,
    name: data['name'] as String,
    address: data['address'] as String,
    port: data['port'] as int,
    username: data['username'] as String,
    authentication: Authentication.values.byName(
      data['authentication'] as String,
    ),
    groupId: data['groupId'] as String?,
    keyId: data['keyId'] as String?,
    jumpHostId: data['jumpHostId'] as String?,
    proxyChain: List.unmodifiable(
      (data['proxyChain'] as List? ?? const []).map(
        (hop) => JumpHop.fromJson(hop as Map<String, dynamic>),
      ),
    ),
    proxy: data['proxy'] is Map<String, dynamic>
        ? SshProxyConfig.fromJson(data['proxy'] as Map<String, dynamic>)
        : null,
    useEmptyPassword: data['useEmptyPassword'] as bool,
  );
}

/// An intermediate endpoint and its own credential identity, never a nested path.
class JumpHop {
  const JumpHop({
    required this.id,
    required this.name,
    required this.address,
    required this.port,
    required this.username,
    required this.authentication,
    this.keyId,
    this.useEmptyPassword = false,
    this.sourceHostId,
  });

  factory JumpHop.snapshot(HostProfile host, String id) => JumpHop(
    id: id,
    name: host.name,
    address: host.address,
    port: host.port,
    username: host.username,
    authentication: host.authentication,
    keyId: host.keyId,
    useEmptyPassword: host.useEmptyPassword,
    sourceHostId: host.id,
  );

  final String id, name, address, username;
  final int port;
  final Authentication authentication;
  final String? keyId, sourceHostId;
  final bool useEmptyPassword;

  JumpHop withKey(String key) => JumpHop(
    id: id,
    name: name,
    address: address,
    port: port,
    username: username,
    authentication: authentication,
    keyId: key,
    useEmptyPassword: useEmptyPassword,
    sourceHostId: sourceHostId,
  );

  HostProfile get profile => HostProfile(
    id: id,
    name: name,
    address: address,
    port: port,
    username: username,
    authentication: authentication,
    keyId: keyId,
    useEmptyPassword: useEmptyPassword,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'address': address,
    'port': port,
    'username': username,
    'authentication': authentication.name,
    'keyId': keyId,
    'useEmptyPassword': useEmptyPassword,
    if (sourceHostId != null) 'sourceHostId': sourceHostId,
  };

  factory JumpHop.fromJson(Map<String, dynamic> data) => JumpHop(
    id: data['id'] as String,
    name: data['name'] as String,
    address: data['address'] as String,
    port: data['port'] as int,
    username: data['username'] as String,
    authentication: Authentication.values.byName(
      data['authentication'] as String,
    ),
    keyId: data['keyId'] as String?,
    useEmptyPassword: data['useEmptyPassword'] as bool,
    sourceHostId: data['sourceHostId'] as String?,
  );
}

/// Resolve old live references before connecting. New snapshots never look up
/// their source hosts and remain usable when those hosts are edited or removed.
List<HostProfile>? resolveJumpPath(
  HostProfile host,
  HostProfile? Function(String) findHost,
) {
  final seen = {host.id};
  final legacy = <HostProfile>[];
  var current = host;
  while (current.proxyChain.isEmpty && current.jumpHostId != null) {
    final id = current.jumpHostId!;
    if (!seen.add(id)) return null;
    final next = findHost(id);
    if (next == null) return null;
    legacy.add(next);
    current = next;
  }
  return [
    for (final hop in current.proxyChain) hop.profile,
    ...legacy.reversed,
  ];
}

class HostGroup {
  const HostGroup(this.id, this.name);
  final String id;
  final String name;
}
