import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oxideterm_mobile/cloud_sync/pull.dart';
import 'package:oxideterm_mobile/cloud_sync/ssh_import.dart';
import 'package:oxideterm_mobile/workspace/host_profile.dart';
import 'package:oxideterm_mobile/workspace/workspace.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  test(
    'preview and import desktop v3 publications without rewriting local hosts',
    () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      const fixture = 'test/fixtures/cloud_sync';
      const password = 'synthetic sync fixture password';
      final objects = {
        for (final name in ['left', 'right'])
          File('$fixture/$name.path')
              .readAsStringSync(): File('$fixture/$name.oxide')
              .readAsBytesSync(),
      };
      final [left, right] = objects.keys.toList();
      final obsolete = left.replaceFirst('/2-', '/1-');
      final paths = <String>[];
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        final path = request.uri.path;
        paths.add(path);
        final response = request.response;
        if (request.method != 'GET' ||
            request.headers.value(HttpHeaders.authorizationHeader) !=
                'Bearer fixture-token') {
          response.statusCode = 403;
        } else if (path == '/storage/v1/namespaces/preview space/objects' ||
            path == '/storage/v1/namespaces/preview%20space/objects') {
          final query = request.uri.queryParameters;
          final cursor = query['cursor'];
          if (query['prefix'] != 'sync-v3/' ||
              (cursor != null && cursor != 'opaque+cursor')) {
            response.statusCode = 400;
          } else {
            response.write(
              jsonEncode({
                'objects': [
                  for (final p in cursor == null ? [obsolete, right] : [left])
                    {'path': p},
                ],
                'nextCursor': cursor == null ? 'opaque+cursor' : null,
              }),
            );
          }
        } else {
          final object = objects.entries
              .where((entry) => path.endsWith('/${entry.key}'))
              .firstOrNull;
          if (object == null) {
            response.statusCode = 404;
          } else {
            response.add(object.value);
          }
        }
        await response.close();
      });
      final endpoint = 'http://127.0.0.1:${server.port}/storage';
      Future<List<SshImportCandidate>> preview(String password) =>
          pullCloudRecords(
            source: CloudSource(
              provider: CloudProvider.httpJson,
              endpoint: endpoint,
              namespace: 'preview space',
              token: 'fixture-token',
            ),
            password: password,
            resourceKinds: const [sshSyncResource],
            mapRecords: mapSshImportCandidates,
          );

      final rows = {for (final row in await preview(password)) row.id: row};
      expect(
        rows.keys,
        unorderedEquals(['ssh-test', 'conflict-test', 'proxy-test']),
      );
      expect(rows['conflict-test']!.block, SshImportBlock.conflict);
      expect(rows['proxy-test']!.block, SshImportBlock.proxy);
      expect(rows['proxy-test']!.host, isNull);
      final incoming = rows['ssh-test']!;
      final host = incoming.host!;
      expect(host.name, 'Desktop host');
      expect(host.port, 2201);
      expect(incoming.group, 'Operations');
      expect(host.proxyChain.map((hop) => hop.profile.endpoint), [
        'jump1@192.0.2.10:2222',
        'jump2@192.0.2.11:2200',
      ]);
      expect(host.proxyChain.last.authentication, Authentication.key);
      expect(host.proxyChain.last.keyId, isNull);
      expect(paths.where((path) => path.contains('/sync-v3/')), hasLength(2));
      expect(paths.any((path) => path.endsWith(obsolete)), isFalse);

      final workspace = await Workspace.load();
      addTearDown(workspace.dispose);
      await workspace.saveHost(
        const HostProfile(
          id: 'local-id',
          name: 'Desktop host',
          address: '192.0.2.90',
          port: 22,
          username: 'local',
          authentication: Authentication.password,
        ),
      );
      final selection = [(host: host, group: incoming.group)];
      expect(await workspace.addImportedHosts(selection), 1);
      final groupId = workspace.groups.single.id;
      expect(workspace.groups.single.name, 'Operations');
      expect(workspace.hosts.first.address, '192.0.2.90');
      expect(workspace.hosts.last.groupId, groupId);
      final reloaded = await Workspace.load();
      addTearDown(reloaded.dispose);
      expect(
        reloaded.hosts.last.proxyChain.map((hop) => hop.id),
        host.proxyChain.map((hop) => hop.id),
      );
      await reloaded.saveHost(
        HostProfile(
          id: host.id,
          name: 'Edited here',
          address: host.address,
          port: 2299,
          username: host.username,
          authentication: host.authentication,
        ),
      );
      expect(await reloaded.addImportedHosts(selection), 0);
      expect(reloaded.hosts.last.port, 2299);
      await expectLater(
        preview('wrong fixture password'),
        throwsA(CloudPullFailure.unlock),
      );
      objects[left]![90] ^= 1;
      await expectLater(preview(password), throwsA(CloudPullFailure.invalid));
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
