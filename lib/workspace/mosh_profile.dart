import 'host_profile.dart';

enum MoshIpFamily {
  auto,
  ipv4,
  ipv6;

  String get wireName => name;

  static MoshIpFamily fromWire(String? value) => switch (value) {
    'ipv4' => MoshIpFamily.ipv4,
    'ipv6' => MoshIpFamily.ipv6,
    _ => MoshIpFamily.auto,
  };
}

enum MoshPredictionMode {
  adaptive,
  always,
  never;

  String get wireName => name;

  static MoshPredictionMode fromWire(String? value) => switch (value) {
    'always' => MoshPredictionMode.always,
    'never' => MoshPredictionMode.never,
    _ => MoshPredictionMode.adaptive,
  };
}

enum MoshUdpPortMode { automatic, fixed, range }

class MoshUdpPortSelection {
  const MoshUdpPortSelection.automatic()
    : mode = MoshUdpPortMode.automatic,
      port = null,
      endPort = null;

  const MoshUdpPortSelection.fixed(int this.port)
    : mode = MoshUdpPortMode.fixed,
      endPort = null;

  const MoshUdpPortSelection.range(int start, int end)
    : mode = MoshUdpPortMode.range,
      port = start,
      endPort = end;

  final MoshUdpPortMode mode;
  final int? port;
  final int? endPort;

  bool get valid => switch (mode) {
    MoshUdpPortMode.automatic => true,
    MoshUdpPortMode.fixed => port != null && port! >= 1 && port! <= 65535,
    MoshUdpPortMode.range =>
      port != null &&
          endPort != null &&
          port! >= 1 &&
          endPort! <= 65535 &&
          port! <= endPort!,
  };

  Map<String, Object?> toJson() => switch (mode) {
    MoshUdpPortMode.automatic => {'mode': 'automatic'},
    MoshUdpPortMode.fixed => {'mode': 'fixed', 'port': port},
    MoshUdpPortMode.range => {'mode': 'range', 'start': port, 'end': endPort},
  };

  factory MoshUdpPortSelection.fromJson(Map<String, dynamic>? data) {
    if (data == null) return const MoshUdpPortSelection.automatic();
    return switch (data['mode']) {
      'fixed' when data['port'] is int => MoshUdpPortSelection.fixed(
        data['port'] as int,
      ),
      'range' when data['start'] is int && data['end'] is int =>
        MoshUdpPortSelection.range(data['start'] as int, data['end'] as int),
      _ => const MoshUdpPortSelection.automatic(),
    };
  }

  @override
  bool operator ==(Object other) =>
      other is MoshUdpPortSelection &&
      other.mode == mode &&
      other.port == port &&
      other.endPort == endPort;

  @override
  int get hashCode => Object.hash(mode, port, endPort);
}

/// Saved Mosh connection configuration, stored separately from SSH HostProfile.
class MoshProfile {
  const MoshProfile({
    required this.id,
    required this.name,
    required this.address,
    this.sshPort = 22,
    required this.username,
    required this.authentication,
    this.groupId,
    this.keyId,
    this.useEmptyPassword = false,
    this.serverExecutable = defaultServerExecutable,
    this.udpHostOverride,
    this.udpPort = const MoshUdpPortSelection.automatic(),
    this.ipFamily = MoshIpFamily.auto,
    this.prediction = MoshPredictionMode.adaptive,
    this.locale,
  });

  static const defaultServerExecutable = 'mosh-server';

  final String id;
  final String name;
  final String address;
  final int sshPort;
  final String username;
  final Authentication authentication;
  final String? groupId;
  final String? keyId;
  final bool useEmptyPassword;
  final String serverExecutable;
  final String? udpHostOverride;
  final MoshUdpPortSelection udpPort;
  final MoshIpFamily ipFamily;
  final MoshPredictionMode prediction;
  final String? locale;

  bool get valid =>
      id.isNotEmpty &&
      name.trim().isNotEmpty &&
      address.trim().isNotEmpty &&
      username.trim().isNotEmpty &&
      sshPort >= 1 &&
      sshPort <= 65535 &&
      serverExecutable.trim().isNotEmpty &&
      udpPort.valid;

  String get endpoint {
    final host = address.contains(':') && !address.startsWith('[')
        ? '[$address]'
        : address;
    return '$username@$host${sshPort == 22 ? '' : ':$sshPort'}';
  }

  /// Projects the SSH bootstrap target for host trust, credentials, and login.
  HostProfile toBootstrapHost() => HostProfile(
    id: id,
    name: name,
    address: address,
    port: sshPort,
    username: username,
    authentication: authentication,
    groupId: groupId,
    keyId: keyId,
    useEmptyPassword: useEmptyPassword,
  );

  MoshProfile withGroup(String? groupId) => _copy(groupId, keyId);
  MoshProfile withKey(String key) => _copy(groupId, key);

  MoshProfile _copy(String? groupId, String? keyId) => MoshProfile(
    id: id,
    name: name,
    address: address,
    sshPort: sshPort,
    username: username,
    authentication: authentication,
    groupId: groupId,
    keyId: keyId,
    useEmptyPassword: useEmptyPassword,
    serverExecutable: serverExecutable,
    udpHostOverride: udpHostOverride,
    udpPort: udpPort,
    ipFamily: ipFamily,
    prediction: prediction,
    locale: locale,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'address': address,
    'sshPort': sshPort,
    'username': username,
    'authentication': authentication.name,
    'groupId': groupId,
    'keyId': keyId,
    'useEmptyPassword': useEmptyPassword,
    'serverExecutable': serverExecutable,
    if (udpHostOverride != null && udpHostOverride!.isNotEmpty)
      'udpHostOverride': udpHostOverride,
    'udpPort': udpPort.toJson(),
    'ipFamily': ipFamily.wireName,
    'prediction': prediction.wireName,
    if (locale != null && locale!.isNotEmpty) 'locale': locale,
  };

  factory MoshProfile.fromJson(Map<String, dynamic> data) => MoshProfile(
    id: data['id'] as String,
    name: data['name'] as String,
    address: data['address'] as String,
    sshPort: data['sshPort'] as int? ?? 22,
    username: data['username'] as String,
    authentication: Authentication.values.byName(
      data['authentication'] as String,
    ),
    groupId: data['groupId'] as String?,
    keyId: data['keyId'] as String?,
    useEmptyPassword: data['useEmptyPassword'] as bool? ?? false,
    serverExecutable:
        (data['serverExecutable'] as String?)?.trim().isNotEmpty == true
        ? (data['serverExecutable'] as String).trim()
        : defaultServerExecutable,
    udpHostOverride: data['udpHostOverride'] as String?,
    udpPort: MoshUdpPortSelection.fromJson(
      (data['udpPort'] as Map?)?.cast<String, dynamic>(),
    ),
    ipFamily: MoshIpFamily.fromWire(data['ipFamily'] as String?),
    prediction: MoshPredictionMode.fromWire(data['prediction'] as String?),
    locale: data['locale'] as String?,
  );
}
