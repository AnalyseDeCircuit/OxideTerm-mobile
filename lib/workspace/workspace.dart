import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'host_profile.dart';
import 'quick_command.dart';
import 'tunnel_rule.dart';

class Workspace extends ChangeNotifier {
  Workspace._(
    this._storage,
    this._hosts,
    this._groups,
    this._tunnelRules,
    this._quickCommands,
    this._syncReceipts,
  );
  Map<String, String> _syncReceipts;
  int _revision = 0;
  int get revision => _revision;
  String syncReceipt(String space) => _syncReceipts[space] ?? '';
  final SharedPreferencesAsync _storage;
  List<HostProfile> _hosts;
  List<HostGroup> _groups;
  List<TunnelRule> _tunnelRules;
  List<QuickCommand> _quickCommands;
  Future<void> _writes = Future.value();
  List<HostProfile> get hosts => List.unmodifiable(_hosts);
  List<HostGroup> get groups => List.unmodifiable(_groups);
  List<TunnelRule> get tunnelRules => List.unmodifiable(_tunnelRules);
  List<QuickCommand> get quickCommands => List.unmodifiable(_quickCommands);

  static Future<Workspace> load() async {
    final storage = SharedPreferencesAsync();
    final saved = await storage.getString('workspace');
    if (saved == null) return Workspace._(storage, [], [], [], [], {});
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
      (data['quickCommands'] as List? ?? const [])
          .map((entry) => QuickCommand.fromJson(entry as Map<String, dynamic>))
          .toList(),
      (data['syncReceipts'] as Map? ?? {}).cast<String, String>(),
    );
  }

  Future<void> _persist(
    List<HostProfile> hosts,
    List<HostGroup> groups,
    List<TunnelRule> rules, {
    List<QuickCommand>? quickCommands,
    Map<String, String>? receipts,
  }) async {
    final commands = quickCommands ?? _quickCommands;
    await _storage.setString(
      'workspace',
      jsonEncode({
        'hosts': hosts.map((h) => h.toJson()).toList(),
        'groups': groups.map((g) => {'id': g.id, 'name': g.name}).toList(),
        'tunnelRules': rules.map((r) => r.toJson()).toList(),
        'syncReceipts': receipts ?? _syncReceipts,
        'quickCommands': commands.map((command) => command.toJson()).toList(),
      }),
    );
    _syncReceipts = receipts ?? _syncReceipts;
    _revision++;
    _hosts = hosts;
    _groups = groups;
    _tunnelRules = rules;
    _quickCommands = commands;
    notifyListeners();
  }

  Future<void> applyCloudChanges({
    required int revision,
    required String space,
    required String transaction,
    required List<({HostProfile host, String? group})> updates,
    required Set<String> deleted,
    List<TunnelRule> forwardUpdates = const [],
    Set<String> deletedForwards = const {},
    List<QuickCommand> commandUpdates = const [],
    Set<String> deletedCommands = const {},
  }) => _write(() async {
    if (revision != _revision) {
      throw StateError('Workspace changed since preview');
    }
    final groups = [..._groups];
    final hosts = {for (final h in _hosts) h.id: h}
      ..removeWhere((id, _) => deleted.contains(id));
    for (final item in updates) {
      final name = item.group;
      HostGroup? group;
      if (name != null && name.isNotEmpty) {
        group = groups.where((g) => g.name == name).firstOrNull;
        if (group == null) {
          group = HostGroup(const Uuid().v4(), name);
          groups.add(group);
        }
      }
      hosts[item.host.id] = item.host.withGroup(group?.id);
    }
    final rules = {
      for (final r in _tunnelRules)
        if (!deleted.contains(r.hostId) && !deletedForwards.contains(r.id))
          r.id: r,
    };
    for (final rule in forwardUpdates) {
      if (hosts.containsKey(rule.hostId) && rule.valid) {
        rules[rule.id] = rule;
      }
    }
    final commands = {
      for (final c in _quickCommands)
        if (!deletedCommands.contains(c.id))
          c.id: c.hostId != null && !hosts.containsKey(c.hostId)
              ? QuickCommand(
                  id: c.id,
                  name: c.name,
                  body: c.body,
                  favorite: c.favorite,
                )
              : c,
    };
    for (final cmd in commandUpdates) {
      if (cmd.name.trim().isNotEmpty && QuickCommand.canInsert(cmd.body)) {
        commands[cmd.id] = cmd;
      }
    }
    await _persist(
      hosts.values.toList(),
      groups,
      rules.values.toList(),
      quickCommands: commands.values.toList(),
      receipts: {..._syncReceipts, space: transaction},
    );
  });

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

  Future<void> saveQuickCommand(QuickCommand command) => _write(() {
    if (command.name.trim().isEmpty || !QuickCommand.canInsert(command.body)) {
      throw ArgumentError(
        'A quick command requires a name and one line of text',
      );
    }
    return _persist(
      _hosts,
      _groups,
      _tunnelRules,
      quickCommands: [
        for (final entry in _quickCommands)
          entry.id == command.id ? command : entry,
        if (!_quickCommands.any((entry) => entry.id == command.id)) command,
      ],
    );
  });

  Future<void> removeQuickCommand(String id) => _write(
    () => _persist(
      _hosts,
      _groups,
      _tunnelRules,
      quickCommands: _quickCommands
          .where((command) => command.id != id)
          .toList(),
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
