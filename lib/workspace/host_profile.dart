enum Authentication { key, password, keyboardInteractive }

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
  final bool useEmptyPassword;

  String get endpoint => '$username@$address${port == 22 ? '' : ':$port'}';

  HostProfile withGroup(String? id) => HostProfile(
    id: this.id,
    name: name,
    address: address,
    port: port,
    username: username,
    authentication: authentication,
    groupId: id,
    keyId: keyId,
    jumpHostId: jumpHostId,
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
    useEmptyPassword: data['useEmptyPassword'] as bool,
  );
}

class HostGroup {
  const HostGroup(this.id, this.name);
  final String id;
  final String name;
}
