import 'package:uuid/uuid.dart';

import '../workspace/host_profile.dart';
import '../workspace/tunnel_rule.dart';
import 'pull.dart';

const sshSyncResource = 'connection';

List<SshImportCandidate> mapSshImportCandidates(List<CloudRecord> records) =>
    records.map(SshImportCandidate.fromRecord).toList()
      ..sort((a, b) => a.name.compareTo(b.name));

enum SshImportBlock { conflict, proxy, authentication, sshOptions, invalid }

class SshImportCandidate {
  const SshImportCandidate._(
    this.id,
    this.name,
    this.group,
    this.host,
    this.block,
  );
  final String id;
  final String name;
  final String? group;
  final HostProfile? host;
  final SshImportBlock? block;

  bool get needsKey =>
      host?.authentication == Authentication.key ||
      (host?.proxyChain.any(
            (hop) => hop.authentication == Authentication.key,
          ) ??
          false);

  static SshImportCandidate fromRecord(CloudRecord record) {
    final id = record['id'] as String;
    final fields = record['fields'] as Map<String, dynamic>;
    final name = fields['name'] as String? ?? id;
    final group = fields['group'] as String?;
    SshImportCandidate blocked(SshImportBlock why) =>
        SshImportCandidate._(id, name, group, null, why);
    if (record['kind'] != sshSyncResource) {
      return blocked(SshImportBlock.invalid);
    }
    if (record['conflict'] == true) return blocked(SshImportBlock.conflict);
    try {
      final config = fields['configuration'] as Map<String, dynamic>;
      final policy = (config['upstream_proxy'] as Map?)?['mode'];
      final options = config['options'] as Map?;
      if ((policy != null && policy != 'direct' && policy != 'use_global') ||
          config['proxy_command'] != null ||
          options?['proxy_command'] != null) {
        return blocked(SshImportBlock.proxy);
      }
      final target = _endpoint(config);
      final chain = config['proxy_chain'] as List? ?? const [];
      final hops = [
        for (final (index, raw) in chain.indexed)
          _hop(id, index, raw as Map<String, dynamic>),
      ];
      final host = HostProfile(
        id: id,
        name: name,
        address: target.address,
        port: target.port,
        username: target.user,
        authentication: target.auth,
        useEmptyPassword: target.empty,
        proxyChain: List.unmodifiable(hops),
      );
      return SshImportCandidate._(id, name, group, host, null);
    } on SshImportBlock catch (why) {
      return blocked(why);
    } on TypeError {
      return blocked(SshImportBlock.invalid);
    } on FormatException {
      return blocked(SshImportBlock.invalid);
    }
  }
}

typedef _Endpoint = ({
  String address,
  int port,
  String user,
  Authentication auth,
  bool empty,
});

_Endpoint _endpoint(Map<String, dynamic> config) {
  if (config['gssapi_authentication'] == true) {
    throw SshImportBlock.authentication;
  }
  if (config['agent_forwarding'] == true ||
      config['legacy_ssh_compatibility'] == true ||
      (config['ssh_algorithms'] as Map?)?.values.any(
            (value) => value is! List || value.isNotEmpty,
          ) ==
          true) {
    throw SshImportBlock.sshOptions;
  }
  final auth = switch (config['auth_type']) {
    'password' => Authentication.password,
    'key' || 'managed_key' => Authentication.key,
    'keyboard_interactive' => Authentication.keyboardInteractive,
    _ => throw SshImportBlock.authentication,
  };
  final address = TunnelRule.unbracket(config['host'] as String);
  final user = config['username'] as String;
  final port = config['port'] as int;
  if (!TunnelRule.validPort(port) ||
      !TunnelRule.validTarget(address) ||
      user.trim().isEmpty) {
    throw const FormatException();
  }
  return (
    address: address,
    port: port,
    user: user,
    auth: auth,
    empty: auth == Authentication.password && config['empty_password'] == true,
  );
}

JumpHop _hop(String hostId, int index, Map<String, dynamic> config) {
  final hop = _endpoint(config);
  return JumpHop(
    id: const Uuid().v5(
      Namespace.url.value,
      'oxideterm-cloud-jump/$hostId/$index',
    ),
    name: hop.address,
    address: hop.address,
    port: hop.port,
    username: hop.user,
    authentication: hop.auth,
    useEmptyPassword: hop.empty,
  );
}
