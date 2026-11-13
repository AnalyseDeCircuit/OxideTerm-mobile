import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'host_profile.dart';

class Workspace extends ChangeNotifier {
  Workspace._(this._storage, this._hosts, this._groups);
  final SharedPreferencesAsync _storage;
  List<HostProfile> _hosts;
  List<HostGroup> _groups;
  List<HostProfile> get hosts => List.unmodifiable(_hosts);
  List<HostGroup> get groups => List.unmodifiable(_groups);

  static Future<Workspace> load() async {
    final storage = SharedPreferencesAsync();
    final saved = await storage.getString('workspace');
    if (saved == null) return Workspace._(storage, [], []);
    final data = jsonDecode(saved) as Map<String, dynamic>;
    return Workspace._(
      storage,
      (data['hosts'] as List)
          .map((h) => HostProfile.fromJson(h as Map<String, dynamic>))
          .toList(),
      (data['groups'] as List)
          .map((g) => HostGroup(g['id'] as String, g['name'] as String))
          .toList(),
    );
  }

  Future<void> _persist(List<HostProfile> hosts, List<HostGroup> groups) async {
    await _storage.setString(
      'workspace',
      jsonEncode({
        'hosts': hosts.map((h) => h.toJson()).toList(),
        'groups': groups.map((g) => {'id': g.id, 'name': g.name}).toList(),
      }),
    );
    _hosts = hosts;
    _groups = groups;
    notifyListeners();
  }

  Future<void> saveHost(HostProfile host) => _persist([
    if (!_hosts.any((h) => h.id == host.id)) host,
    for (final h in _hosts)
      if (h.id == host.id) host else h,
  ], _groups);

  Future<void> removeHost(String id) =>
      _persist(_hosts.where((h) => h.id != id).toList(), _groups);

  Future<void> assignGroup(HostProfile host, String? groupId) =>
      saveHost(host.withGroup(groupId));

  Future<void> addGroup(String name) =>
      _persist(_hosts, [..._groups, HostGroup(const Uuid().v4(), name)]);

  Future<void> renameGroup(String id, String name) => _persist(_hosts, [
    for (final group in _groups)
      if (group.id == id) HostGroup(id, name) else group,
  ]);

  Future<void> moveGroup(String id, int delta) {
    final groups = [..._groups];
    final index = groups.indexWhere((g) => g.id == id);
    final destination = index + delta;
    if (index < 0 || destination < 0 || destination >= groups.length) {
      return Future.value();
    }
    groups.insert(destination, groups.removeAt(index));
    return _persist(_hosts, groups);
  }

  Future<void> removeGroup(String id) => _persist([
    for (final host in _hosts)
      if (host.groupId == id) host.withGroup(null) else host,
  ], _groups.where((g) => g.id != id).toList());
}
