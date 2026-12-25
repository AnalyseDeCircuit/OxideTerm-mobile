import 'package:uuid/uuid.dart';

import 'host_profile.dart';

/// Result of parsing an OpenSSH `config` file into mobile [HostProfile] drafts.
class SshConfigParseResult {
  const SshConfigParseResult({
    required this.hosts,
    required this.skippedDirectives,
  });

  final List<HostProfile> hosts;
  final List<String> skippedDirectives;
}

class _RawBlock {
  _RawBlock(this.patterns);

  final List<String> patterns;
  String? hostName;
  int? port;
  String? user;
  String? proxyJump;
  bool hasIdentityFile = false;
}

const _unsupportedDirectives = {
  'proxycommand',
  'match',
  'include',
  'localcommand',
  'remotecommand',
  'dynamicforward',
  'localforward',
  'remoteforward',
  'certificatefile',
};

/// Parses standard OpenSSH client config text (`Host`, `HostName`, `Port`,
/// `User`, `ProxyJump`, `IdentityFile`) into [HostProfile] drafts.
///
/// Wildcard host patterns (`*`, `?`, `!`) are used as defaults when `Host *`
/// is present and are never emitted as concrete hosts. Unsupported directives
/// are collected in [SshConfigParseResult.skippedDirectives] rather than
/// silently executed.
SshConfigParseResult parseSshConfig(
  String content, {
  Uuid uuid = const Uuid(),
}) {
  final blocks = <_RawBlock>[];
  final defaults = _RawBlock(const ['*']);
  _RawBlock? current;
  final skipped = <String>{};

  for (final rawLine in content.split(RegExp(r'\r?\n'))) {
    final line = _stripComment(rawLine).trim();
    if (line.isEmpty) continue;
    final (key, value) = _splitDirective(line);
    if (key.isEmpty || value.isEmpty) continue;
    final lower = key.toLowerCase();

    if (lower == 'match') {
      skipped.add('Match');
      current = null;
      continue;
    }
    if (lower == 'host') {
      final patterns = _splitTokens(value);
      if (patterns.length == 1 && patterns.single == '*') {
        current = defaults;
      } else {
        current = _RawBlock(patterns);
        blocks.add(current);
      }
      continue;
    }
    if (_unsupportedDirectives.contains(lower)) {
      skipped.add(key);
      continue;
    }

    final target = current ?? defaults;
    switch (lower) {
      case 'hostname':
        target.hostName ??= _unquote(value);
      case 'port':
        final parsed = int.tryParse(_unquote(value));
        if (parsed != null && parsed >= 1 && parsed <= 65535) {
          target.port ??= parsed;
        }
      case 'user':
        target.user ??= _unquote(value);
      case 'proxyjump':
        final jump = _unquote(value);
        if (jump.toLowerCase() != 'none') {
          target.proxyJump ??= jump;
        }
      case 'identityfile':
        target.hasIdentityFile = true;
    }
  }

  // First pass: index concrete aliases so ProxyJump can resolve alias specs.
  final aliasIndex =
      <String, ({String host, int port, String user, bool key})>{};
  final orderedNames = <String>[];
  final blockByAlias = <String, _RawBlock>{};

  for (final block in blocks) {
    for (final pattern in block.patterns) {
      if (_isWildcard(pattern)) continue;
      if (aliasIndex.containsKey(pattern)) continue;
      final address = (block.hostName ?? defaults.hostName ?? pattern).trim();
      if (address.isEmpty) continue;
      final port = block.port ?? defaults.port ?? 22;
      final user = (block.user ?? defaults.user ?? 'root').trim();
      final key = block.hasIdentityFile || defaults.hasIdentityFile;
      aliasIndex[pattern] = (host: address, port: port, user: user, key: key);
      orderedNames.add(pattern);
      blockByAlias[pattern] = block;
    }
  }

  final hosts = <HostProfile>[];
  for (final alias in orderedNames) {
    final entry = aliasIndex[alias]!;
    final block = blockByAlias[alias]!;
    final proxyJumpRaw = block.proxyJump ?? defaults.proxyJump;
    final hops = <JumpHop>[];
    if (proxyJumpRaw != null && proxyJumpRaw.trim().isNotEmpty) {
      for (final rawHop in proxyJumpRaw.split(',')) {
        final spec = rawHop.trim();
        if (spec.isEmpty) continue;
        final resolved = _parseJumpSpec(spec, aliasIndex, defaults);
        if (resolved == null) continue;
        hops.add(
          JumpHop(
            id: uuid.v4(),
            name: resolved.name,
            address: resolved.host,
            port: resolved.port,
            username: resolved.user,
            authentication: resolved.key
                ? Authentication.key
                : Authentication.password,
          ),
        );
      }
    }
    hosts.add(
      HostProfile(
        id: uuid.v4(),
        name: alias,
        address: entry.host,
        port: entry.port,
        username: entry.user,
        authentication: entry.key
            ? Authentication.key
            : Authentication.password,
        proxyChain: List.unmodifiable(hops),
      ),
    );
  }

  return SshConfigParseResult(
    hosts: List.unmodifiable(hosts),
    skippedDirectives: skipped.toList()..sort(),
  );
}

({String name, String host, int port, String user, bool key})? _parseJumpSpec(
  String spec,
  Map<String, ({String host, int port, String user, bool key})> aliases,
  _RawBlock defaults,
) {
  String? userOverride;
  var rest = spec;
  final at = rest.indexOf('@');
  if (at > 0) {
    userOverride = rest.substring(0, at);
    rest = rest.substring(at + 1);
  }

  String hostPart = rest;
  int? portOverride;
  if (rest.startsWith('[')) {
    final endBracket = rest.indexOf(']');
    if (endBracket > 1) {
      hostPart = rest.substring(1, endBracket);
      final tail = rest.substring(endBracket + 1);
      if (tail.startsWith(':')) {
        portOverride = int.tryParse(tail.substring(1));
      }
    }
  } else {
    final colon = rest.lastIndexOf(':');
    if (colon > 0 && rest.indexOf(':') == colon) {
      final parsed = int.tryParse(rest.substring(colon + 1));
      if (parsed != null && parsed >= 1 && parsed <= 65535) {
        hostPart = rest.substring(0, colon);
        portOverride = parsed;
      }
    }
  }

  if (hostPart.isEmpty) return null;
  final alias = aliases[hostPart];
  if (alias != null) {
    return (
      name: hostPart,
      host: alias.host,
      port: portOverride ?? alias.port,
      user: userOverride ?? alias.user,
      key: alias.key,
    );
  }
  return (
    name: hostPart,
    host: hostPart,
    port: portOverride ?? defaults.port ?? 22,
    user: userOverride ?? defaults.user ?? 'root',
    key: defaults.hasIdentityFile,
  );
}

bool _isWildcard(String pattern) =>
    pattern.contains('*') || pattern.contains('?') || pattern.startsWith('!');

String _stripComment(String line) {
  var inQuote = false;
  for (var i = 0; i < line.length; i++) {
    final ch = line[i];
    if (ch == '"') {
      inQuote = !inQuote;
    } else if (ch == '#' && !inQuote) {
      return line.substring(0, i);
    }
  }
  return line;
}

(String, String) _splitDirective(String line) {
  final match = RegExp(r'^([A-Za-z0-9_-]+)\s*(?:=\s*|\s+)(.+)$')
      .firstMatch(line);
  if (match == null) return ('', '');
  return (match.group(1)!, match.group(2)!.trim());
}

List<String> _splitTokens(String value) {
  final tokens = <String>[];
  final current = StringBuffer();
  var inQuote = false;
  for (var i = 0; i < value.length; i++) {
    final ch = value[i];
    if (ch == '"') {
      inQuote = !inQuote;
    } else if (!inQuote && (ch == ' ' || ch == '\t')) {
      if (current.isNotEmpty) {
        tokens.add(current.toString());
        current.clear();
      }
    } else {
      current.write(ch);
    }
  }
  if (current.isNotEmpty) tokens.add(current.toString());
  return tokens;
}

String _unquote(String value) {
  final trimmed = value.trim();
  if (trimmed.length >= 2 && trimmed.startsWith('"') && trimmed.endsWith('"')) {
    return trimmed.substring(1, trimmed.length - 1);
  }
  return trimmed;
}
