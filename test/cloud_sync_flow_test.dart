import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oxideterm_mobile/cloud_sync/native_reader.dart';
import 'package:oxideterm_mobile/cloud_sync/password_sync.dart';
import 'package:oxideterm_mobile/cloud_sync/pull.dart';
import 'package:oxideterm_mobile/cloud_sync/sync_profile.dart';
import 'package:oxideterm_mobile/cloud_sync/sync_worker.dart';
import 'package:oxideterm_mobile/cloud_sync/workspace_sync.dart';
import 'package:oxideterm_mobile/ssh/credentials.dart';
import 'package:oxideterm_mobile/workspace/workspace.dart';
import 'package:oxideterm_mobile/workspace/host_profile.dart';
import 'package:oxideterm_mobile/workspace/quick_command.dart';
import 'package:oxideterm_mobile/workspace/tunnel_rule.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('concurrent phone deletion and remote rename keep both choices, without deleting untracked hosts', () async {
    final root = await Directory.systemTemp.createTemp('oxide-conflict');
    addTearDown(() => root.delete(recursive: true));
    final key = Uint8List.fromList(List.generate(32, (i) => i + 1));
    const pass = 'synthetic sync fixture password',
        tx = '11111111-0000-4000-8000-000000000001',
        tx2 = '11111111-0000-4000-8000-000000000002';
    final left = File('test/fixtures/cloud_sync/left.oxide').readAsBytesSync(),
        lp = File('test/fixtures/cloud_sync/left.path').readAsStringSync();
    NativeReplica open(String side, [String receipt = '']) =>
        NativeReplica('${root.path}/$side', key, pass, receipt: receipt);
    final now = DateTime.utc(2026, 11, 29);
    Map<String, dynamic> seed(String side) {
      final r = open(side);
      try {
        r.merge(lp, left);
        r.capture([], now);
        final fields = r.preview()['merged']['ssh-test'] as Map;
        r.checkpoint(['ssh-test'], now, tx);
        return {
          'id': 'ssh-test',
          'name': fields['name'],
          'group': fields['group'],
          ...fields['configuration'] as Map<String, dynamic>,
        };
      } finally {
        r.close();
      }
    }

    seed('phone');
    final host = seed('other');
    final other = open('other', tx);
    String path;
    Uint8List bytes;
    try {
      other.merge(lp, left);
      other.capture([
        {...host, 'name': 'Remote rename'},
      ], now);
      other.checkpoint(['ssh-test'], now, tx2);
    } finally {
      other.close();
    }
    final sender = open('other', tx2);
    try {
      path = sender.pendingPath!;
      bytes = sender.pendingBytes();
    } finally {
      sender.close();
    }
    final phone = open('phone', tx);
    try {
      phone.merge(path, bytes);
      phone.capture([], now);
      final preview = phone.preview();
      final c = (preview['conflicts'] as List).single;
      expect(c['id'], 'ssh-test');
      expect(c['field'], r'$present');
      final choices = (c['candidates'] as List);
      expect(choices.singleWhere((v) => v['phone'] == true)['value'], false);
      final remote = choices.singleWhere((v) => v['phone'] == false);
      expect(remote['value'], true);
      expect(preview['outgoing'], ['ssh-test']);
      phone.resolve(c['token'], remote['operation']);
      expect(
        () => phone.resolve(c['token'], remote['operation']),
        throwsA(CloudPullFailure.invalid),
      );
      final merged = phone.preview()['merged'];
      expect(merged['ssh-test']['name'], 'Remote rename');
      expect(merged.containsKey('conflict-test'), true);
      phone.checkpoint(['ssh-test', 'conflict-test'], now, tx2);
    } finally {
      phone.close();
    }
    // Workspace write never happened: an unrelated receipt must not promote this upload.
    final cancelled = open('phone', tx);
    try {
      expect(cancelled.pendingPath, isNull);
    } finally {
      cancelled.close();
    }
  });

  test('confirming the preview records the baseline, resumes the exact write, and preserves desktop configuration', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final vault = Credentials();
    addTearDown(vault.dispose);
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final ws = await Workspace.load();
    addTearDown(ws.dispose);
    final dir = await Directory.systemTemp.createTemp('oxide-sync-flow');
    addTearDown(() => dir.delete(recursive: true));
    final key = Uint8List.fromList(List.generate(32, (i) => i));
    final objects = {
      for (final n in ['left', 'right'])
        File('test/fixtures/cloud_sync/$n.path')
            .readAsStringSync(): File('test/fixtures/cloud_sync/$n.oxide')
            .readAsBytesSync(),
    };
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    const root = '/v1/namespaces/team/objects';
    final pushed = <String>[];
    server.listen((req) async {
      if (req.uri.path == root) {
        req.response.write(
          jsonEncode({
            'objects': [
              for (final path in objects.keys) {'path': path},
            ],
          }),
        );
      } else {
        final path = req.uri.path.substring(root.length + 1);
        if (req.method == 'PUT') {
          final b = BytesBuilder();
          await for (final c in req) {
            b.add(c);
          }
          objects[path] = b.takeBytes();
          pushed.add(path);
          req.response.statusCode = 201;
        } else if (objects.containsKey(path)) {
          req.response.add(objects[path]!);
        } else {
          req.response.statusCode = 404;
        }
      }
      await req.response.close();
    });
    const password = 'synthetic sync fixture password';
    final source = CloudSource(
      provider: CloudProvider.httpJson,
      namespace: 'team',
      endpoint: 'http://127.0.0.1:${server.port}',
      auth: CloudAuth.none,
    );
    Future<CloudSyncWorker> open() => CloudSyncWorker.start(
      SyncProfile('test', dir.path, Uint8List.fromList(key)),
      source,
      password,
      ws.syncReceipt('test'),
      localSyncHosts(ws),
    );
    const tx1 = '00000000-0000-4000-8000-000000000001',
        tx2 = '00000000-0000-4000-8000-000000000002';
    Future<void> apply(CloudSyncWorker w, String receipt) async {
      final rows = w.preview!['merged'] as Map<String, dynamic>;
      await w.prepare(rows.keys, receipt);
      await ws.applyCloudChanges(
        revision: ws.revision,
        space: 'test',
        transaction: receipt,
        updates: syncUpdates(ws, rows, rows.keys),
        deleted: {},
      );
    }

    final w = await open();
    try {
      final conflict = (w.preview!['conflicts'] as List).single;
      expect(conflict['id'], 'conflict-test');
      final choices = (conflict['candidates'] as List);
      expect(
        choices.map((v) => v['value']),
        unorderedEquals(['Conflict A', 'Conflict B']),
      );
      await expectLater(w.prepare([], tx1), throwsA(CloudPullFailure.invalid));
      final picked = choices.firstWhere((v) => v['value'] == 'Conflict B');
      await w.choose(
        conflict['token'] as String,
        picked['operation'] as String,
      );
      await apply(w, tx1);
    } finally {
      await w.close();
    }
    expect(pushed, isEmpty);
    // A process exit between saving the workspace and promoting the checkpoint.
    final resume = await open();
    try {
      expect(resume.pending, true);
      final original = Map.of(objects);
      objects.clear();
      await expectLater(resume.upload(), throwsA(CloudPullFailure.invalid));
      expect(pushed, isEmpty);
      objects.addAll(original);
      await resume.upload();
    } finally {
      await resume.close();
    }
    expect(pushed.length, 1);
    final host = ws.hosts.singleWhere((h) => h.id == 'ssh-test');
    final group = ws.groups.singleWhere((g) => g.id == host.groupId);
    await ws.renameGroup(group.id, 'Ops phone');
    await ws.saveHost(
      HostProfile.fromJson({
        ...host.toJson(),
        'port': 2225,
        'keyId': 'phone-private-slot',
        'proxyChain': host.proxyChain.reversed
            .map((h) => {...h.toJson(), 'keyId': 'phone-hop-slot'})
            .toList(),
      }),
    );
    final edited = ws.hosts.singleWhere((h) => h.id == 'ssh-test');
    await vault.savePassword(edited, 'fixture-primary');
    await vault.savePassword(edited.proxyChain.last.profile, 'fixture-jump');
    final second = await open();
    try {
      expect(second.preview!['outgoing'], ['ssh-test']);
      await apply(second, tx2);
      await second.finish(tx2);
      await second.upload();
    } finally {
      await second.close();
    }
    final reader = SnapshotReader(password);
    try {
      reader.add(pushed.last, objects[pushed.last]!);
      final fields = reader
          .records(['connection'])
          .singleWhere((r) => r['id'] == 'ssh-test')['fields'];
      expect(fields['group'], 'Ops phone');
      expect(fields['configuration']['port'], 2225);
      expect(jsonEncode(fields), isNot(contains('phone-private-slot')));
      expect(jsonEncode(fields), isNot(contains('phone-hop-slot')));
      expect(
        fields['configuration']['proxy_chain'][0]['managed_key_id'],
        'desktop-only',
      );
      expect(reader.records(['mosh']).single['id'], 'mosh-test');
      expect(reader.records(['credential']), isEmpty);
    } finally {
      reader.close();
    }

    // Only passwords changed: the encrypted write must survive an interruption
    // without granting the next session permission to upload it automatically.
    const tx3 = '00000000-0000-4000-8000-000000000003';
    final third = await open();
    try {
      final plan = await PasswordPlan.preview(third, ws, vault);
      expect(plan.changes.map((c) => (c.target.hop, c.action)), [
        (null, PasswordAction.upload),
        (1, PasswordAction.upload),
      ]);
      final rows = third.preview!['merged'] as Map<String, dynamic>;
      await third.prepare(rows.keys, tx3, passwords: plan.uploads());
      await plan.apply(
        vault,
        PasswordTarget.forHost(edited),
        () => ws.applyCloudChanges(
          revision: ws.revision,
          space: 'test',
          transaction: tx3,
          updates: [],
          deleted: {},
        ),
      );
      plan.clear();
    } finally {
      await third.close();
    }
    final retry = await open();
    try {
      expect(retry.pendingPasswords, isTrue);
      await expectLater(
        retry.upload(),
        throwsA(CloudPullFailure.configuration),
      );
      expect(pushed, hasLength(2));
      await retry.upload(allowPasswords: true);
    } finally {
      await retry.close();
    }
    final wire = objects[pushed.last]!;
    expect(latin1.decode(wire), isNot(contains('fixture-primary')));
    final check = SnapshotReader(password);
    try {
      check.add(pushed.last, wire);
      // Desktop CredentialTarget serializes its owner, slot and endpoint digest in this order.
      String credentialId(String slot, String principal) {
        final identity = sha256.convert(utf8.encode(principal));
        return '{"owner":{"type":"connection","id":"ssh-test"},"slot":$slot,"identity":"$identity"}';
      }

      final records = check.records(['credential']);
      expect(
        {
          for (final r in records)
            r['id']: r['fields']['configuration']['secret'],
        },
        {
          credentialId(
            '"primary"',
            '["192.0.2.20",2225,"fixture",{"type":"password"}]',
          ): 'fixture-primary',
          credentialId(
            '{"hop":1}',
            '["192.0.2.10",2222,"jump1",{"type":"password"}]',
          ): 'fixture-jump',
        },
      );
      const wrong = '["connection","ssh-test",null,"192.0.2.20",22,"fixture"]';
      expect(check.passwords([wrong]), {wrong: null});
    } finally {
      check.close();
    }
    for (final enabled in [false, true]) {
      final imported = await PasswordImport.load(source, password, enabled);
      final host = imported.candidates
          .singleWhere((i) => i.id == 'ssh-test')
          .host!;
      expect(
        imported.selected([host]).map((h, value) => MapEntry(h.id, value)),
        enabled
            ? {
                host.id: 'fixture-primary',
                host.proxyChain.last.id: 'fixture-jump',
              }
            : isEmpty,
      );
      imported.clear();
      expect(imported.selected([host]), isEmpty);
    }
    await vault.savePassword(edited, 'changed-on-phone');
    await vault.savePassword(edited.proxyChain.last.profile, null);
    final next = await open();
    try {
      expect(jsonEncode(next.preview), isNot(contains('fixture-primary')));
      final plan = await PasswordPlan.preview(next, ws, vault);
      expect(plan.ready, isFalse);
      expect(plan.changes.first.options, [
        PasswordAction.upload,
        PasswordAction.download,
        PasswordAction.skip,
      ]);
      plan.changes.first.action = PasswordAction.skip;
      expect(plan.uploads(), isEmpty);
      await plan.apply(vault, PasswordTarget.forHost(edited), () async {});
      expect(await vault.password(edited), 'changed-on-phone');
      expect(
        await vault.password(edited.proxyChain.last.profile),
        'fixture-jump',
      );
      plan.clear();
    } finally {
      await next.close();
    }
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('broken local jump path excludes that host cleanly instead of aborting sync', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final ws = await Workspace.load();
    addTearDown(ws.dispose);
    await ws.saveHost(
      const HostProfile(
        id: 'broken-jump',
        name: 'Broken legacy jump',
        address: '192.0.2.88',
        port: 22,
        username: 'ops',
        authentication: Authentication.password,
        jumpHostId: 'missing-bastion',
      ),
    );
    final dir = await Directory.systemTemp.createTemp('oxide-broken-jump');
    addTearDown(() => dir.delete(recursive: true));
    final key = Uint8List.fromList(List.generate(32, (i) => i + 5));
    final r = NativeReplica(dir.path, key, 'synthetic sync fixture password');
    try {
      r.capture(localSyncHosts(ws), DateTime.utc(2026, 11, 29));
      final preview = r.preview();
      expect(preview['excluded'], ['broken-jump']);
      expect((preview['merged'] as Map).containsKey('broken-jump'), isFalse);
    } finally {
      r.close();
    }
  });

  test('port forwards and quick commands sync bidirectionally while preserving mobile favorites and host binding', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final ws = await Workspace.load();
    addTearDown(ws.dispose);
    final dir = await Directory.systemTemp.createTemp('oxide-fwd-cmd-flow');
    addTearDown(() => dir.delete(recursive: true));
    final objects = <String, Uint8List>{};
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    const root = '/v1/namespaces/team/objects';
    final pushed = <String>[];
    server.listen((req) async {
      if (req.uri.path == root) {
        req.response.write(
          jsonEncode({
            'objects': [
              for (final path in objects.keys) {'path': path},
            ],
          }),
        );
      } else {
        final path = req.uri.path.substring(root.length + 1);
        if (req.method == 'PUT') {
          final b = BytesBuilder();
          await for (final c in req) {
            b.add(c);
          }
          objects[path] = b.takeBytes();
          pushed.add(path);
          req.response.statusCode = 201;
        } else if (objects.containsKey(path)) {
          req.response.add(objects[path]!);
        } else {
          req.response.statusCode = 404;
        }
      }
      await req.response.close();
    });

    const password = 'synthetic sync fixture password';
    final peerKey = Uint8List.fromList(List.generate(32, (i) => i + 10));
    final phoneKey = Uint8List.fromList(List.generate(32, (i) => i + 40));

    Future<void> publishFrom(
      String name,
      List<Map<String, Object?>> hosts,
      List<Map<String, Object?>> forwards,
      List<Map<String, Object?>> commands,
      String txn, {
      String receipt = '',
    }) async {
      final w = await CloudSyncWorker.start(
        SyncProfile(name, '${dir.path}/$name', Uint8List.fromList(peerKey)),
        CloudSource(
          provider: CloudProvider.httpJson,
          namespace: 'team',
          endpoint: 'http://127.0.0.1:${server.port}',
          auth: CloudAuth.none,
        ),
        password,
        receipt,
        hosts,
        forwards: forwards,
        commands: commands,
      );
      try {
        final mergedHosts = w.preview!['merged'] as Map<String, dynamic>;
        final mergedFwds =
            (w.preview!['forwards'] as Map)['merged'] as Map<String, dynamic>;
        final mergedCmds =
            (w.preview!['quick_commands'] as Map)['merged']
                as Map<String, dynamic>;
        await w.prepare(
          mergedHosts.keys,
          txn,
          forwardIds: mergedFwds.keys,
          commandIds: mergedCmds.keys,
        );
        await w.finish(txn);
        if (w.pending) await w.upload();
      } finally {
        await w.close();
      }
    }

    // Remote peer publishes host h1, forward f1, and command c1.
    await publishFrom(
      'remote',
      [
        {
          'id': 'h1',
          'name': 'Remote Host',
          'group': null,
          'target': {
            'host': '192.0.2.50',
            'port': 22,
            'username': 'ops',
            'auth_type': 'password',
            'empty_password': false,
          },
          'hops': const [],
        },
      ],
      [
        {
          'id': 'f1',
          'host_id': 'h1',
          'forward_type': 'local',
          'name': 'Remote Web',
          'bind_address': '0.0.0.0',
          'bind_port': 8080,
          'target_host': '127.0.0.1',
          'target_port': 80,
        },
      ],
      [
        {'id': 'c1', 'name': 'Check Uptime', 'body': 'uptime'},
      ],
      '22222222-0000-4000-8000-000000000001',
    );

    // Phone also creates a local host, tunnel, and quick command with favorite + host binding.
    await ws.saveHost(
      const HostProfile(
        id: 'h-phone',
        name: 'Phone Host',
        address: '192.0.2.60',
        port: 22,
        username: 'dev',
        authentication: Authentication.password,
      ),
    );
    await ws.saveTunnel(
      const TunnelRule(
        id: 'f-phone',
        hostId: 'h-phone',
        type: TunnelType.dynamic,
        name: 'Phone SOCKS',
        bindHost: '127.0.0.1',
        bindPort: 1080,
        targetHost: '',
        targetPort: 0,
      ),
    );
    await ws.saveQuickCommand(
      const QuickCommand(
        id: 'c-phone',
        name: 'Tail logs',
        body: 'tail -n 50 /var/log/syslog',
        hostId: 'h-phone',
        favorite: true,
      ),
    );

    Future<void> syncPhone(String txn) async {
      final w = await CloudSyncWorker.start(
        SyncProfile('phone', '${dir.path}/phone', Uint8List.fromList(phoneKey)),
        CloudSource(
          provider: CloudProvider.httpJson,
          namespace: 'team',
          endpoint: 'http://127.0.0.1:${server.port}',
          auth: CloudAuth.none,
        ),
        password,
        ws.syncReceipt('phone'),
        localSyncHosts(ws),
        forwards: localSyncForwards(ws),
        commands: localSyncQuickCommands(ws),
      );
      try {
        final p = w.preview!;
        final mergedHosts = p['merged'] as Map<String, dynamic>;
        final localHosts = p['local'] as Map<String, dynamic>;
        final fwds = p['forwards'] as Map<String, dynamic>;
        final mergedFwds = fwds['merged'] as Map<String, dynamic>;
        final localFwds = fwds['local'] as Map<String, dynamic>;
        final cmds = p['quick_commands'] as Map<String, dynamic>;
        final mergedCmds = cmds['merged'] as Map<String, dynamic>;
        final localCmds = cmds['local'] as Map<String, dynamic>;
        final hostUpdates = syncUpdates(
          ws,
          mergedHosts,
          mergedHosts.keys.where(
            (id) => jsonEncode(mergedHosts[id]) != jsonEncode(localHosts[id]),
          ),
        );
        final deletedHosts = (p['deleted'] as List)
            .cast<String>()
            .where(localHosts.containsKey)
            .toSet();
        final nextHosts = {
          for (final h in ws.hosts)
            if (!deletedHosts.contains(h.id)) h.id,
          for (final u in hostUpdates) u.host.id,
        };
        await w.prepare(
          mergedHosts.keys,
          txn,
          forwardIds: mergedFwds.keys,
          commandIds: mergedCmds.keys,
        );
        await ws.applyCloudChanges(
          revision: ws.revision,
          space: 'phone',
          transaction: txn,
          updates: hostUpdates,
          deleted: deletedHosts,
          forwardUpdates: syncForwardUpdates(
            ws,
            mergedFwds,
            mergedFwds.keys.where(
              (id) => jsonEncode(mergedFwds[id]) != jsonEncode(localFwds[id]),
            ),
          ),
          deletedForwards: (fwds['deleted'] as List)
              .cast<String>()
              .where(localFwds.containsKey)
              .toSet(),
          commandUpdates: syncQuickCommandUpdates(
            ws,
            mergedCmds,
            mergedCmds.keys.where(
              (id) => jsonEncode(mergedCmds[id]) != jsonEncode(localCmds[id]),
            ),
            validHostIds: nextHosts,
          ),
          deletedCommands: (cmds['deleted'] as List)
              .cast<String>()
              .where(localCmds.containsKey)
              .toSet(),
        );
        await w.finish(txn);
        if (w.pending) await w.upload();
      } finally {
        await w.close();
      }
    }

    await syncPhone('22222222-0000-4000-8000-000000000002');
    final f1 = ws.tunnelRules.singleWhere((r) => r.id == 'f1');
    expect(f1.name, 'Remote Web');
    expect(f1.bindHost, '0.0.0.0');
    expect(f1.allowExternal, isTrue);
    expect(ws.quickCommands.singleWhere((c) => c.id == 'c1').body, 'uptime');

    // Phone marks incoming c1 as favorite, then remote peer syncs phone's changes,
    // updates c1 body, and publishes back; phone keeps favorite=true.
    await ws.saveQuickCommand(
      ws.quickCommands.singleWhere((c) => c.id == 'c1').withFavorite(true),
    );
    await publishFrom(
      'remote',
      [
        {
          'id': 'h1',
          'name': 'Remote Host',
          'group': null,
          'target': {
            'host': '192.0.2.50',
            'port': 22,
            'username': 'ops',
            'auth_type': 'password',
            'empty_password': false,
          },
          'hops': const [],
        },
      ],
      [
        {
          'id': 'f1',
          'host_id': 'h1',
          'forward_type': 'local',
          'name': 'Remote Web',
          'bind_address': '0.0.0.0',
          'bind_port': 8080,
          'target_host': '127.0.0.1',
          'target_port': 80,
        },
      ],
      [
        {'id': 'c1', 'name': 'Check Uptime', 'body': 'uptime -p'},
      ],
      '22222222-0000-4000-8000-000000000003',
      receipt: '22222222-0000-4000-8000-000000000001',
    );

    await syncPhone('22222222-0000-4000-8000-000000000004');
    final updatedC1 = ws.quickCommands.singleWhere((c) => c.id == 'c1');
    expect(updatedC1.body, 'uptime -p');
    expect(updatedC1.favorite, isTrue);
    final localCPhone = ws.quickCommands.singleWhere((c) => c.id == 'c-phone');
    expect(localCPhone.hostId, 'h-phone');
    expect(localCPhone.favorite, isTrue);

    final reader = SnapshotReader(password);
    try {
      reader.add(pushed.last, objects[pushed.last]!);
      final fwds = {
        for (final r in reader.records(['forward'])) r['id']: r['fields'],
      };
      final cmds = {
        for (final r in reader.records(['quick_command'])) r['id']: r['fields'],
      };
      expect(fwds['f-phone']!['configuration']['bindPort'], 1080);
      expect(cmds['c-phone']!['configuration']['collectionId'], 'custom');
      expect(cmds['c-phone']!['name'], 'Tail logs');
    } finally {
      reader.close();
    }
  }, timeout: const Timeout(Duration(minutes: 2)));
}
