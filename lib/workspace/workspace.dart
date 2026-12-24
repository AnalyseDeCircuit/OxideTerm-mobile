import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'ble_profile.dart';
import 'host_profile.dart';
import 'mosh_profile.dart';
import 'quick_command.dart';
import 'sftp_bookmark.dart';
import 'telnet_profile.dart';
import 'tunnel_rule.dart';

typedef KeyTarget = ({
  String id,
  int? hop,
  bool mosh,
  String name,
  String endpoint,
});

class Workspace extends ChangeNotifier {
  Workspace._(
    this._storage,
    this._hosts,
    this._groups,
    this._tunnelRules,
    this._quickCommands,
    this._telnetProfiles,
    this._moshProfiles,
    this._bleProfiles,
    this._sftpBookmarks,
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
  List<TelnetProfile> _telnetProfiles;
  List<MoshProfile> _moshProfiles;
  List<BleProfile> _bleProfiles;
  List<SftpBookmark> _sftpBookmarks;
  Future<void> _writes = Future.value();
  List<HostProfile> get hosts => List.unmodifiable(_hosts);
  List<HostGroup> get groups => List.unmodifiable(_groups);
  List<TunnelRule> get tunnelRules => List.unmodifiable(_tunnelRules);
  List<QuickCommand> get quickCommands => List.unmodifiable(_quickCommands);
  List<TelnetProfile> get telnetProfiles => List.unmodifiable(_telnetProfiles);
  List<MoshProfile> get moshProfiles => List.unmodifiable(_moshProfiles);
  List<BleProfile> get bleProfiles => List.unmodifiable(_bleProfiles);
  List<SftpBookmark> get sftpBookmarks => List.unmodifiable(_sftpBookmarks);

  List<SftpBookmark> sftpBookmarksForHost(String hostId) =>
      _sftpBookmarks.where((b) => b.hostId == hostId).toList();

  bool hasSftpBookmark(String hostId, String path) {
    final normalized = SftpBookmark.normalizePath(path);
    if (normalized.isEmpty) return false;
    return _sftpBookmarks.any(
      (b) => b.hostId == hostId && b.path == normalized,
    );
  }

  static Future<Workspace> load() async {
    final storage = SharedPreferencesAsync();
    final saved = await storage.getString('workspace');
    if (saved == null) {
      return Workspace._(storage, [], [], [], [], [], [], [], [], {});
    }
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
      (data['telnetProfiles'] as List? ?? const [])
          .map((entry) => TelnetProfile.fromJson(entry as Map<String, dynamic>))
          .toList(),
      (data['moshProfiles'] as List? ?? const [])
          .map((entry) => MoshProfile.fromJson(entry as Map<String, dynamic>))
          .toList(),
      (data['bleProfiles'] as List? ?? const [])
          .map((entry) => BleProfile.fromJson(entry as Map<String, dynamic>))
          .where((entry) => entry.valid)
          .toList(),
      (data['sftpBookmarks'] as List? ?? const [])
          .map((entry) => SftpBookmark.fromJson(entry as Map<String, dynamic>))
          .where((entry) => entry.valid)
          .toList(),
      (data['syncReceipts'] as Map? ?? {}).cast<String, String>(),
    );
  }

  Future<void> _persist(
    List<HostProfile> hosts,
    List<HostGroup> groups,
    List<TunnelRule> rules, {
    List<QuickCommand>? quickCommands,
    List<TelnetProfile>? telnetProfiles,
    List<MoshProfile>? moshProfiles,
    List<BleProfile>? bleProfiles,
    List<SftpBookmark>? sftpBookmarks,
    Map<String, String>? receipts,
  }) async {
    final commands = quickCommands ?? _quickCommands;
    final telnets = telnetProfiles ?? _telnetProfiles;
    final moshes = moshProfiles ?? _moshProfiles;
    final bles = bleProfiles ?? _bleProfiles;
    final bookmarks = sftpBookmarks ?? _sftpBookmarks;
    await _storage.setString(
      'workspace',
      jsonEncode({
        'hosts': hosts.map((h) => h.toJson()).toList(),
        'groups': groups.map((g) => {'id': g.id, 'name': g.name}).toList(),
        'tunnelRules': rules.map((r) => r.toJson()).toList(),
        'syncReceipts': receipts ?? _syncReceipts,
        'quickCommands': commands.map((command) => command.toJson()).toList(),
        'telnetProfiles': telnets.map((profile) => profile.toJson()).toList(),
        'moshProfiles': moshes.map((profile) => profile.toJson()).toList(),
        'bleProfiles': bles.map((profile) => profile.toJson()).toList(),
        'sftpBookmarks': bookmarks.map((b) => b.toJson()).toList(),
      }),
    );
    _syncReceipts = receipts ?? _syncReceipts;
    _revision++;
    _hosts = hosts;
    _groups = groups;
    _tunnelRules = rules;
    _quickCommands = commands;
    _telnetProfiles = telnets;
    _moshProfiles = moshes;
    _bleProfiles = bles;
    _sftpBookmarks = bookmarks;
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
    List<({TelnetProfile profile, String? group})> telnetUpdates = const [],
    Set<String> deletedTelnet = const {},
    List<({MoshProfile profile, String? group})> moshUpdates = const [],
    Set<String> deletedMosh = const {},
    List<({BleProfile profile, String? group})> bleUpdates = const [],
    Set<String> deletedBle = const {},
  }) => _write(() async {
    if (revision != _revision) {
      throw StateError('Workspace changed since preview');
    }
    final groups = [..._groups];
    String? ensureGroup(String? name) {
      if (name == null || name.isEmpty) return null;
      var group = groups.where((g) => g.name == name).firstOrNull;
      if (group == null) {
        group = HostGroup(const Uuid().v4(), name);
        groups.add(group);
      }
      return group.id;
    }

    final hosts = {for (final h in _hosts) h.id: h}
      ..removeWhere((id, _) => deleted.contains(id));
    for (final item in updates) {
      hosts[item.host.id] = item.host.withGroup(ensureGroup(item.group));
    }
    final telnets = {for (final t in _telnetProfiles) t.id: t}
      ..removeWhere((id, _) => deletedTelnet.contains(id));
    for (final item in telnetUpdates) {
      if (item.profile.valid) {
        telnets[item.profile.id] = item.profile.withGroup(
          ensureGroup(item.group),
        );
      }
    }
    final moshes = {for (final m in _moshProfiles) m.id: m}
      ..removeWhere((id, _) => deletedMosh.contains(id));
    for (final item in moshUpdates) {
      if (item.profile.valid) {
        moshes[item.profile.id] = item.profile.withGroup(
          ensureGroup(item.group),
        );
      }
    }
    final bles = {for (final b in _bleProfiles) b.id: b}
      ..removeWhere((id, _) => deletedBle.contains(id));
    for (final item in bleUpdates) {
      if (item.profile.valid) {
        bles[item.profile.id] = item.profile.withGroup(ensureGroup(item.group));
      }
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
      telnetProfiles: telnets.values.toList(),
      moshProfiles: moshes.values.toList(),
      bleProfiles: bles.values.toList(),
      sftpBookmarks: _sftpBookmarks
          .where((b) => !deleted.contains(b.hostId))
          .toList(),
      receipts: {..._syncReceipts, space: transaction},
    );
  });

  Iterable<KeyTarget> unboundTargets(Set<String> localKeys) sync* {
    for (final h in _hosts) {
      if (h.authentication == Authentication.key &&
          !localKeys.contains(h.keyId)) {
        yield (
          id: h.id,
          hop: null,
          mosh: false,
          name: h.name,
          endpoint: h.endpoint,
        );
      }
      for (final (index, hop) in h.proxyChain.indexed) {
        if (hop.authentication == Authentication.key &&
            !localKeys.contains(hop.keyId)) {
          yield (
            id: h.id,
            hop: index,
            mosh: false,
            name: h.name,
            endpoint: hop.profile.endpoint,
          );
        }
      }
    }
    for (final m in _moshProfiles) {
      if (m.authentication == Authentication.key &&
          !localKeys.contains(m.keyId)) {
        yield (
          id: m.id,
          hop: null,
          mosh: true,
          name: m.name,
          endpoint: m.endpoint,
        );
      }
    }
  }

  // A hop index is meaningful only for the exact revision the user reviewed.
  Future<void> bindLocalKey({
    required int revision,
    required String keyId,
    required Set<KeyTarget> targets,
    required Set<String> localKeys,
  }) => _write(() async {
    if (revision != _revision ||
        targets.isEmpty ||
        !localKeys.contains(keyId) ||
        !unboundTargets(localKeys).toSet().containsAll(targets)) {
      throw StateError('Key selection changed');
    }
    final selected = {for (final t in targets) (t.mosh, t.id, t.hop)};
    final hostIds = {
      for (final t in targets)
        if (!t.mosh) t.id,
    };
    await _persist(
      [
        for (final h in _hosts)
          if (!hostIds.contains(h.id))
            h
          else
            h.withLocalKeys(
              selected.contains((false, h.id, null)) ? keyId : h.keyId,
              [
                for (final (i, hop) in h.proxyChain.indexed)
                  selected.contains((false, h.id, i))
                      ? hop.withKey(keyId)
                      : hop,
              ],
            ),
      ],
      _groups,
      _tunnelRules,
      moshProfiles: [
        for (final m in _moshProfiles)
          selected.contains((true, m.id, null)) ? m.withKey(keyId) : m,
      ],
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
    List<({HostProfile host, String? group})> selection, {
    int? revision,
  }) async {
    var added = 0;
    await _write(() async {
      if (revision != null && revision != _revision) {
        throw StateError('Workspace changed since preview');
      }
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
      sftpBookmarks: _sftpBookmarks.where((b) => b.hostId != id).toList(),
    ),
  );

  Future<bool> toggleSftpBookmark(String hostId, String path) async {
    final normalized = SftpBookmark.normalizePath(path);
    if (hostId.isEmpty ||
        normalized.isEmpty ||
        !_hosts.any((h) => h.id == hostId)) {
      return false;
    }
    var added = false;
    await _write(() async {
      final existing = _sftpBookmarks
          .where((b) => b.hostId == hostId && b.path == normalized)
          .firstOrNull;
      if (existing != null) {
        added = false;
        await _persist(
          _hosts,
          _groups,
          _tunnelRules,
          sftpBookmarks: _sftpBookmarks
              .where((b) => b.id != existing.id)
              .toList(),
        );
      } else {
        added = true;
        await _persist(
          _hosts,
          _groups,
          _tunnelRules,
          sftpBookmarks: [
            SftpBookmark(
              id: const Uuid().v4(),
              hostId: hostId,
              path: normalized,
            ),
            ..._sftpBookmarks,
          ],
        );
      }
    });
    return added;
  }

  Future<void> removeSftpBookmark(String id) => _write(
    () => _persist(
      _hosts,
      _groups,
      _tunnelRules,
      sftpBookmarks: _sftpBookmarks.where((b) => b.id != id).toList(),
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

  Future<void> saveTelnetProfile(TelnetProfile profile) => _write(() {
    if (!profile.valid) {
      throw ArgumentError('Invalid Telnet profile');
    }
    return _persist(
      _hosts,
      _groups,
      _tunnelRules,
      telnetProfiles: [
        if (!_telnetProfiles.any((entry) => entry.id == profile.id)) profile,
        for (final entry in _telnetProfiles)
          if (entry.id == profile.id) profile else entry,
      ],
    );
  });

  Future<void> removeTelnetProfile(String id) => _write(
    () => _persist(
      _hosts,
      _groups,
      _tunnelRules,
      telnetProfiles: _telnetProfiles
          .where((profile) => profile.id != id)
          .toList(),
    ),
  );

  Future<void> saveMoshProfile(MoshProfile profile) => _write(() {
    if (!profile.valid) {
      throw ArgumentError('Invalid Mosh profile');
    }
    return _persist(
      _hosts,
      _groups,
      _tunnelRules,
      moshProfiles: [
        if (!_moshProfiles.any((entry) => entry.id == profile.id)) profile,
        for (final entry in _moshProfiles)
          if (entry.id == profile.id) profile else entry,
      ],
    );
  });

  Future<void> removeMoshProfile(String id) => _write(
    () => _persist(
      _hosts,
      _groups,
      _tunnelRules,
      moshProfiles: _moshProfiles.where((profile) => profile.id != id).toList(),
    ),
  );

  Future<void> saveBleProfile(BleProfile profile) => _write(() {
    if (!profile.valid) {
      throw ArgumentError('Invalid BLE profile');
    }
    final normalized = profile.normalizedServiceUuid;
    final saved = normalized == profile.serviceUuid
        ? profile
        : BleProfile(
            id: profile.id,
            name: profile.name,
            deviceId: profile.deviceId,
            sourceDevice: profile.sourceDevice,
            deviceName: profile.deviceName,
            serviceUuid: normalized,
            groupId: profile.groupId,
            inputLineEnding: profile.inputLineEnding,
            outputLineEnding: profile.outputLineEnding,
            encoding: profile.encoding,
            backspaceSequence: profile.backspaceSequence,
            deleteSequence: profile.deleteSequence,
            localEcho: profile.localEcho,
            mtu: profile.mtu,
            writeWithoutResponse: profile.writeWithoutResponse,
          );
    return _persist(
      _hosts,
      _groups,
      _tunnelRules,
      bleProfiles: [
        if (!_bleProfiles.any((entry) => entry.id == saved.id)) saved,
        for (final entry in _bleProfiles)
          if (entry.id == saved.id) saved else entry,
      ],
    );
  });

  Future<void> removeBleProfile(String id) => _write(
    () => _persist(
      _hosts,
      _groups,
      _tunnelRules,
      bleProfiles: _bleProfiles.where((profile) => profile.id != id).toList(),
    ),
  );

  Future<void> removeGroup(String id) => _write(
    () => _persist(
      [
        for (final host in _hosts)
          if (host.groupId == id) host.withGroup(null) else host,
      ],
      _groups.where((g) => g.id != id).toList(),
      _tunnelRules,
      telnetProfiles: [
        for (final profile in _telnetProfiles)
          if (profile.groupId == id) profile.withGroup(null) else profile,
      ],
      moshProfiles: [
        for (final profile in _moshProfiles)
          if (profile.groupId == id) profile.withGroup(null) else profile,
      ],
      bleProfiles: [
        for (final profile in _bleProfiles)
          if (profile.groupId == id) profile.withGroup(null) else profile,
      ],
    ),
  );
}
