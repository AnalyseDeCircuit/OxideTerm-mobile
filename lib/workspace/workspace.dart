import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'host_profile.dart';
import 'tunnel_rule.dart';

class Workspace extends ChangeNotifier {
  Workspace._(this._storage, this._hosts, this._groups, this._tunnelRules);
  final SharedPreferencesAsync _storage;
  List<HostProfile> _hosts;
  List<HostGroup> _groups;
  List<TunnelRule> _tunnelRules;
  Future<void> _writes = Future.value();
  List<HostProfile> get hosts => List.unmodifiable(_hosts);
  List<HostGroup> get groups => List.unmodifiable(_groups);
  List<TunnelRule> get tunnelRules => List.unmodifiable(_tunnelRules);

  static Future<Workspace> load() async {
    final storage = SharedPreferencesAsync();
    final saved = await storage.getString('workspace');
    if (saved == null) return Workspace._(storage, [], [], []);
    final data = jsonDecode(saved) as Map<String, dynamic>;
    return Workspace._(
      storage,
      (data['hosts'] as List)
          .map((h) => HostProfile.fromJson(h as Map<String, dynamic>))
          .toList(),
      (data['groups'] as List)
          .map((g) => HostGroup(g['id'] as String, g['name'] as String))
          .toList(),
      (data['tunnelRules'] as List? ?? const [])
          .map((rule) => TunnelRule.fromJson(rule as Map<String, dynamic>))
          .toList(),
    );
  }

  Future<void> _persist(
    List<HostProfile> hosts,
    List<HostGroup> groups,
    List<TunnelRule> rules,
  ) async {
    await _storage.setString(
      'workspace',
      jsonEncode({
        'hosts': hosts.map((h) => h.toJson()).toList(),
        'groups': groups.map((g) => {'id': g.id, 'name': g.name}).toList(),
        'tunnelRules': rules.map((r) => r.toJson()).toList(),
      }),
    );
    _hosts = hosts;
    _groups = groups;
    _tunnelRules = rules;
    notifyListeners();
  }

  Future<void> saveHost(HostProfile host) => _write(
    () => _persist(
      [
        if (!_hosts.any((h) => h.id == host.id)) host,
        for (final h in _hosts)
          if (h.id == host.id) host else h,
      ],
      _groups,
      _tunnelRules,
    ),
  );

  /// Adds selected cloud hosts without modifying existing hosts or groups.
  Future<int> addImportedHosts(
    List<({HostProfile host, String? group})> selection,
  ) async {
    var added = 0;
    await _write(() async {
      final hosts = [..._hosts];
      final groups = [..._groups];
      final knownIds = {for (final host in hosts) host.id};
      for (final entry in selection) {
        if (!knownIds.add(entry.host.id)) continue;
        final name = entry.group?.trim();
        String? groupId;
        if (name != null && name.isNotEmpty) {
          final group =
              groups.where((group) => group.name == name).firstOrNull ??
              HostGroup(const Uuid().v4(), name);
          if (!groups.contains(group)) groups.add(group);
          groupId = group.id;
        }
        hosts.add(entry.host.withGroup(groupId));
        added++;
      }
      if (added > 0) await _persist(hosts, groups, _tunnelRules);
    });
    return added;
  }

  Future<void> removeHost(String id) => _write(
    () => _persist(
      _hosts.where((h) => h.id != id).toList(),
      _groups,
      _tunnelRules.where((rule) => rule.hostId != id).toList(),
    ),
  );

  Future<void> saveTunnel(TunnelRule rule) => _write(() {
    if (!_hosts.any((host) => host.id == rule.hostId) || !rule.valid) {
      throw ArgumentError(
        'Tunnel rule requires a saved host and valid endpoints',
      );
    }
    return _persist(_hosts, _groups, [
      if (!_tunnelRules.any((saved) => saved.id == rule.id)) rule,
      for (final saved in _tunnelRules)
        if (saved.id == rule.id) rule else saved,
    ]);
  });

  Future<void> removeTunnel(String id) => _write(
    () => _persist(
      _hosts,
      _groups,
      _tunnelRules.where((rule) => rule.id != id).toList(),
    ),
  );

  Future<void> _write(Future<void> Function() update) {
    final write = _writes.then((_) => update());
    _writes = write.catchError((Object _) {});
    return write;
  }

  Future<void> assignGroup(HostProfile host, String? groupId) =>
      saveHost(host.withGroup(groupId));

  Future<void> addGroup(String name) => _write(
    () => _persist(_hosts, [
      ..._groups,
      HostGroup(const Uuid().v4(), name),
    ], _tunnelRules),
  );

  Future<void> renameGroup(String id, String name) => _write(
    () => _persist(_hosts, [
      for (final group in _groups)
        if (group.id == id) HostGroup(id, name) else group,
    ], _tunnelRules),
  );

  Future<void> moveGroup(String id, int delta) => _write(() async {
    final groups = [..._groups];
    final index = groups.indexWhere((g) => g.id == id);
    final destination = index + delta;
    if (index < 0 || destination < 0 || destination >= groups.length) {
      return;
    }
    groups.insert(destination, groups.removeAt(index));
    await _persist(_hosts, groups, _tunnelRules);
  });

  Future<void> removeGroup(String id) => _write(
    () => _persist(
      [
        for (final host in _hosts)
          if (host.groupId == id) host.withGroup(null) else host,
      ],
      _groups.where((g) => g.id != id).toList(),
      _tunnelRules,
    ),
  );
}
