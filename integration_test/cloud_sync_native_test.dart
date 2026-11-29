import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:oxideterm_mobile/cloud_sync/pull.dart';
import 'package:oxideterm_mobile/cloud_sync/sync_profile.dart';
import 'package:oxideterm_mobile/cloud_sync/sync_worker.dart';
import 'package:uuid/uuid.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'native device key reopens a confirmed checkpoint and resumes against loopback',
    (tester) async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final namespace = const Uuid().v4(),
          prefix = '/v1/namespaces/$namespace/objects';
      final files = <String, Uint8List>{};
      var writes = 0;
      server.listen((request) async {
        if (request.uri.path == prefix) {
          request.response.write(
            jsonEncode({
              'objects': [
                for (final k in files.keys) {'path': k},
              ],
            }),
          );
        } else if (request.uri.path.startsWith('$prefix/')) {
          final path = request.uri.path.substring(prefix.length + 1);
          if (request.method == 'PUT') {
            final bytes = BytesBuilder();
            await for (final chunk in request) {
              bytes.add(chunk);
            }
            files[path] = bytes.takeBytes();
            writes++;
            request.response.statusCode = 201;
          } else if (files[path] != null) {
            request.response.add(files[path]!);
          } else {
            request.response.statusCode = 404;
          }
        } else {
          request.response.statusCode = 404;
        }
        await request.response.close();
      });
      final source = CloudSource(
        provider: CloudProvider.httpJson,
        endpoint: 'http://127.0.0.1:${server.port}',
        namespace: namespace,
        auth: CloudAuth.none,
      );
      final hosts = <Map<String, Object?>>[
        {
          'id': 'synthetic',
          'name': 'Device check',
          'group': null,
          'target': {
            'host': '192.0.2.1',
            'port': 22,
            'username': 'fixture',
            'auth_type': 'key',
            'empty_password': false,
          },
          'hops': [],
        },
      ];
      final txn = const Uuid().v4();
      Future<CloudSyncWorker> open(String receipt) async =>
          CloudSyncWorker.start(
            await SyncProfile.open(source),
            source,
            'fixture sync key',
            receipt,
            hosts,
          );
      final first = await open('');
      try {
        expect(first.preview!['outgoing'], ['synthetic']);
        await first.prepare(['synthetic'], txn);
      } finally {
        await first.close();
      }
      final second = await open(txn);
      try {
        expect(second.pending, true);
        expect(files, isEmpty);
        await second.upload();
      } finally {
        await second.close();
      }
      final reopened = await open(txn);
      try {
        expect(reopened.pending, false);
        expect(reopened.preview!['outgoing'], isEmpty);
        expect(reopened.preview!['cloud']['synthetic']['name'], 'Device check');
        expect(writes, 1);
      } finally {
        await reopened.close();
      }
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
