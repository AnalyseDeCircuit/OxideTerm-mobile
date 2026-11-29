/// Line ending conversion modes matching desktop OxideTerm's SerialLineEnding.
enum TelnetLineEnding {
  none,
  lf,
  crlf,
  cr;

  String get wireName => name;

  static TelnetLineEnding fromWire(String? value) => switch (value) {
    'lf' => TelnetLineEnding.lf,
    'crlf' => TelnetLineEnding.crlf,
    'cr' => TelnetLineEnding.cr,
    _ => TelnetLineEnding.none,
  };
}

/// Saved Telnet connection configuration, stored separately from SSH HostProfile.
class TelnetProfile {
  const TelnetProfile({
    required this.id,
    required this.name,
    required this.address,
    this.port = 23,
    this.groupId,
    this.inputLineEnding = TelnetLineEnding.none,
    this.outputLineEnding = TelnetLineEnding.none,
  });

  final String id;
  final String name;
  final String address;
  final int port;
  final String? groupId;
  final TelnetLineEnding inputLineEnding;
  final TelnetLineEnding outputLineEnding;

  bool get valid =>
      id.isNotEmpty &&
      name.trim().isNotEmpty &&
      address.trim().isNotEmpty &&
      port >= 1 &&
      port <= 65535;

  String get endpoint {
    final host = address.contains(':') && !address.startsWith('[')
        ? '[$address]'
        : address;
    return port == 23 ? host : '$host:$port';
  }

  TelnetProfile withGroup(String? groupId) => TelnetProfile(
    id: id,
    name: name,
    address: address,
    port: port,
    groupId: groupId,
    inputLineEnding: inputLineEnding,
    outputLineEnding: outputLineEnding,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'address': address,
    'port': port,
    'groupId': groupId,
    'inputLineEnding': inputLineEnding.wireName,
    'outputLineEnding': outputLineEnding.wireName,
  };

  factory TelnetProfile.fromJson(Map<String, dynamic> data) => TelnetProfile(
    id: data['id'] as String,
    name: data['name'] as String,
    address: data['address'] as String,
    port: data['port'] as int? ?? 23,
    groupId: data['groupId'] as String?,
    inputLineEnding: TelnetLineEnding.fromWire(
      data['inputLineEnding'] as String?,
    ),
    outputLineEnding: TelnetLineEnding.fromWire(
      data['outputLineEnding'] as String?,
    ),
  );
}
