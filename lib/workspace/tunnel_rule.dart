import 'dart:io';

enum TunnelType { local, remote, dynamic }

class TunnelRule {
  const TunnelRule({
    required this.id,
    required this.hostId,
    required this.type,
    required this.name,
    required this.bindHost,
    required this.bindPort,
    required this.targetHost,
    required this.targetPort,
    this.allowExternal = false,
  });

  final String id, hostId, name, bindHost, targetHost;
  final TunnelType type;
  final int bindPort, targetPort;
  final bool allowExternal;

  static InternetAddress? bindAddress(String host) => InternetAddress.tryParse(
    host == 'localhost' ? '127.0.0.1' : unbracket(host),
  );

  static String unbracket(String host) =>
      host.startsWith('[') && host.endsWith(']')
      ? host.substring(1, host.length - 1)
      : host;

  static bool validTarget(String host) =>
      host.isNotEmpty &&
      (InternetAddress.tryParse(unbracket(host)) != null ||
          RegExp(r'^[a-zA-Z0-9_.-]+$').hasMatch(host));

  static bool validPort(int port) => port >= 1 && port <= 65535;

  bool get valid {
    final address = bindAddress(bindHost);
    return address != null &&
        (address.isLoopback || (type != TunnelType.dynamic && allowExternal)) &&
        validPort(bindPort) &&
        (type == TunnelType.dynamic ||
            (validTarget(targetHost) && validPort(targetPort)));
  }

  static String endpoint(String host, int port) {
    host = unbracket(host);
    return host.contains(':') ? '[$host]:$port' : '$host:$port';
  }

  String get listener => endpoint(bindHost, bindPort);
  String get target => endpoint(targetHost, targetPort);
  String get label => name.isEmpty ? listener : name;

  Map<String, Object> toJson() => {
    'id': id,
    'hostId': hostId,
    'type': type.name,
    'name': name,
    'bindHost': bindHost,
    'bindPort': bindPort,
    'targetHost': targetHost,
    'targetPort': targetPort,
    'allowExternal': allowExternal,
  };

  factory TunnelRule.fromJson(Map<String, dynamic> json) => TunnelRule(
    id: json['id'] as String,
    hostId: json['hostId'] as String,
    type: TunnelType.values.byName(json['type'] as String),
    name: json['name'] as String,
    bindHost: json['bindHost'] as String,
    bindPort: json['bindPort'] as int,
    targetHost: json['targetHost'] as String,
    targetPort: json['targetPort'] as int,
    allowExternal: json['allowExternal'] as bool,
  );
}
