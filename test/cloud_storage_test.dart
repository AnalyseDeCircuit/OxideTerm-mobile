import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oxideterm_mobile/cloud_sync/http.dart';
import 'package:oxideterm_mobile/cloud_sync/pull.dart';
import 'package:oxideterm_mobile/cloud_sync/s3.dart';
import 'package:oxideterm_mobile/cloud_sync/storage.dart';

const _fixtures = 'test/fixtures/cloud_sync';
const _namespace = 'preview space';
const _namespaceHash =
    'cc19e28262c3a23844e1c5516eb377f4663b7a02761d2f49a420e9b93c7c7a8e';
const _token = 'fixture-token';
final _path = File('$_fixtures/left.path').readAsStringSync();
final _bytes = File('$_fixtures/left.oxide').readAsBytesSync();
final _writer = _path.split('/')[1];
final _name = _path.split('/').last;

void main() {
  test('HTTP JSON retries a stored publication without replacing it', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final http = CloudHttp();
    addTearDown(http.close);
    addTearDown(() => server.close(force: true));
    Uint8List? saved;
    var writes = 0;
    var deletes = 0;
    server.listen((req) async {
      const base = '/v1/namespaces/team/objects';
      final res = req.response;
      if (req.method == 'GET' && req.uri.path == base) {
        res.write(
          jsonEncode({
            'objects': [
              if (saved != null) {'path': _path},
            ],
          }),
        );
      } else if (req.uri.path == '$base/$_path' && req.method == 'PUT') {
        expect(req.headers.value('if-none-match'), '*');
        final buf = BytesBuilder();
        await for (final chunk in req) {
          buf.add(chunk);
        }
        saved = buf.takeBytes();
        writes++;
        // Storage succeeded but the client never received a success response.
        res.statusCode = 503;
      } else if (req.uri.path == '$base/$_path' && req.method == 'DELETE') {
        deletes++;
        res.statusCode = 204;
        saved = null;
      } else if (req.uri.path == '$base/$_path' && req.method == 'GET') {
        res.add(saved!);
      } else {
        res.statusCode = 404;
      }
      await res.close();
    });
    final store = CloudStorage(
      CloudSource(
        provider: CloudProvider.httpJson,
        endpoint: 'http://127.0.0.1:${server.port}',
        namespace: 'team',
        auth: CloudAuth.none,
      ),
      http,
    );
    await store.publish(_path, _bytes);
    expect(saved, _bytes);
    await store.publish(_path, _bytes);
    saved![0] ^= 1;
    await expectLater(
      store.publish(_path, _bytes),
      throwsA(CloudPullFailure.invalid),
    );
    expect(writes, 1);
    await expectLater(
      store.deleteSuperseded(_path),
      throwsA(CloudPullFailure.invalid),
    );
    expect(deletes, 0);
    saved = Uint8List.fromList(_bytes);
    await store.deleteSuperseded(_path);
    expect(deletes, 1);
    expect(saved, isNull);
  });

  for (final provider in CloudProvider.values.where(
    (p) => p != CloudProvider.httpJson,
  )) {
    test(
      '${provider.name} publishes a desktop-compatible object and reads its bytes back',
      () async {
        const folder = 'space';
        final hash = sha256.convert(utf8.encode(folder)).toString();
        final flat = 'sync-v3__sha256-${hash}__${_writer}__$_name';
        final gistFile = 'oxide-v3-$hash--$_writer--$_name';
        final remote = '/$folder/$_path';
        const sha = '1111111111111111111111111111111111111111';
        final steps = <_Exchange>[];
        final transport = _Transport(steps);
        var readbackStart = 0;
        _Exchange reply(Object body, [int status = 200]) =>
            (_, _, _, _) => _response(body, status: status);
        _Exchange checkWrite(
          String verb,
          String host,
          String path, {
          Object? json,
          bool multipart = false,
        }) => (method, url, headers, body) {
          expect((method, url.host, url.path), (verb, host, path));
          readbackStart = transport._index;
          if (multipart) {
            expect(url.queryParameters['uploadType'], 'multipart');
            final boundary = headers['content-type']!.split('boundary=').last;
            final metadata = jsonEncode({
              'name': flat,
              'parents': ['appDataFolder'],
            });
            expect(body, [
              ...utf8.encode(
                '--$boundary\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n$metadata\r\n--$boundary\r\nContent-Type: application/vnd.oxideterm.oxide\r\n\r\n',
              ),
              ..._bytes,
              ...ascii.encode('\r\n--$boundary--\r\n'),
            ]);
          } else {
            expect(body, json ?? _bytes);
          }
          if (provider == CloudProvider.s3) {
            expect(headers['if-none-match'], '*');
            expect(headers['authorization'], contains(';if-none-match;'));
            expect(
              headers['x-amz-content-sha256'],
              sha256.convert(_bytes).toString(),
            );
          } else if (provider == CloudProvider.dropbox) {
            expect(jsonDecode(headers['dropbox-api-arg']!), {
              'path': remote,
              'mode': 'add',
              'autorename': false,
              'strict_conflict': true,
            });
          }
          return _response(
            {},
            status: provider == CloudProvider.git ? 201 : 200,
          );
        };
        switch (provider) {
          case CloudProvider.httpJson:
            throw StateError('loopback test');
          case CloudProvider.webDav:
            steps.addAll([
              reply('', 404),
              for (final dir in [
                folder,
                '$folder/sync-v3',
                '$folder/sync-v3/$_writer',
              ])
                (m, u, h, b) {
                  expect((m, u.path), ('MKCOL', '/dav/$dir/'));
                  return _response('', status: 201);
                },
              checkWrite('PUT', 'test.example', '/dav$remote'),
              reply(_dav(['/dav/$folder/sync-v3/$_writer/'])),
              reply(_dav(['/dav$remote'])),
              reply(_bytes),
            ]);
          case CloudProvider.s3:
            String list(String contents) =>
                '<ListBucketResult>$contents<IsTruncated>false</IsTruncated></ListBucketResult>';
            steps.addAll([
              reply(list('')),
              checkWrite('PUT', 'test.example', '/dav/bucket$remote'),
              reply(list('<Contents><Key>$folder/$_path</Key></Contents>')),
              reply(_bytes),
            ]);
          case CloudProvider.git:
            steps.addAll([
              reply({'tree': []}),
              checkWrite(
                'PUT',
                'test.example',
                '/dav/repos/org/repo/contents$remote',
                json: {
                  'message': 'Publish OxideTerm snapshot',
                  'branch': 'main',
                  'content': base64.encode(_bytes),
                },
              ),
              for (final name in [folder, 'sync-v3', _writer])
                (_, _, _, _) => _tree(name, 'tree', sha),
              (_, _, _, _) => _tree(_name, 'blob', sha),
              reply(_bytes),
            ]);
          case CloudProvider.gist:
            final gistBody = {
              'files': {
                gistFile: {
                  'content': 'OXIDETERM-GIST-BLOB-V1\n${base64.encode(_bytes)}',
                },
              },
            };
            steps.addAll([
              reply({'files': {}}),
              checkWrite(
                'PATCH',
                'api.github.com',
                '/gists/abcd',
                json: gistBody,
              ),
              reply(gistBody),
            ]);
          case CloudProvider.dropbox:
            final missing = {'error_summary': 'path/not_found/'};
            steps.addAll([
              reply(missing, 409),
              for (final dir in [
                folder,
                '$folder/sync-v3',
                '$folder/sync-v3/$_writer',
              ])
                (m, u, h, b) {
                  expect(b, {'path': '/$dir', 'autorename': false});
                  return _response({});
                },
              checkWrite('POST', 'content.dropboxapi.com', '/2/files/upload'),
              reply({
                'has_more': false,
                'entries': [
                  {'.tag': 'file', 'path_display': remote},
                ],
              }),
              reply(_bytes),
            ]);
          case CloudProvider.oneDrive:
            steps.addAll([
              reply({}, 404),
              reply({'folder': {}, 'id': 'app-root'}),
              for (final name in [
                'namespaces',
                'sha256-$hash',
                'sync-v3',
                _writer,
              ]) ...[
                reply({}, 404),
                (m, u, h, b) {
                  expect(m, 'POST');
                  expect(b, {
                    'name': name,
                    'folder': <String, Object>{},
                    '@microsoft.graph.conflictBehavior': 'fail',
                  });
                  return _response({
                    'id': 'id-$name',
                    'folder': {},
                  }, status: 201);
                },
              ],
              checkWrite(
                'PUT',
                'graph.microsoft.com',
                '/v1.0/me/drive/special/approot:/namespaces/sha256-$hash/$_path:/content',
              ),
              reply({
                'value': [
                  {'folder': {}, 'name': _writer},
                ],
              }),
              reply({
                'value': [
                  {'file': {}, 'name': _name},
                ],
              }),
              reply(_bytes),
            ]);
          case CloudProvider.googleDrive:
            steps.addAll([
              reply({'files': []}),
              checkWrite(
                'POST',
                'www.googleapis.com',
                '/upload/drive/v3/files',
                multipart: true,
              ),
              reply({
                'files': [
                  {'id': 'item', 'name': flat},
                ],
              }),
              reply(_bytes),
            ]);
        }
        final storage = CloudStorage(
          CloudSource(
            provider: provider,
            endpoint: 'https://test.example/dav',
            namespace: folder,
            bucket: 'bucket',
            accessKey: 'key',
            token: _token,
            repository: provider == CloudProvider.gist ? 'abcd' : 'org/repo',
          ),
          transport,
        );
        await storage.publish(_path, _bytes);
        transport.verifyComplete();
        // Cleanup must locate and verify the same immutable bytes before deleting.
        steps.addAll(steps.sublist(readbackStart));
        steps.add((method, url, headers, body) {
          final target = switch (provider) {
            CloudProvider.webDav => (
              'DELETE',
              'test.example',
              '/dav$remote',
              null,
            ),
            CloudProvider.s3 => (
              'DELETE',
              'test.example',
              '/dav/bucket$remote',
              null,
            ),
            CloudProvider.git => (
              'DELETE',
              'test.example',
              '/dav/repos/org/repo/contents$remote',
              {
                'sha': sha,
                'message': 'Remove superseded OxideTerm snapshot',
                'branch': 'main',
              },
            ),
            CloudProvider.gist => (
              'PATCH',
              'api.github.com',
              '/gists/abcd',
              {
                'files': {gistFile: null},
              },
            ),
            CloudProvider.dropbox => (
              'POST',
              'api.dropboxapi.com',
              '/2/files/delete_v2',
              {'path': remote},
            ),
            CloudProvider.oneDrive => (
              'DELETE',
              'graph.microsoft.com',
              '/v1.0/me/drive/special/approot:/namespaces/sha256-$hash/$_path',
              null,
            ),
            CloudProvider.googleDrive => (
              'DELETE',
              'www.googleapis.com',
              '/drive/v3/files/item',
              null,
            ),
            CloudProvider.httpJson => throw StateError('loopback test'),
          };
          expect(
            [method, url.host, url.path, body],
            [target.$1, target.$2, target.$3, target.$4],
          );
          return _response({});
        });
        await storage.deleteSuperseded(_path);
        transport.verifyComplete();
      },
    );
  }

  test(
    'WebDAV lists and reads an encoded desktop namespace with Basic auth',
    () async {
      final requests = <(String, String, String?, String?)>[];
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final http = CloudHttp();
      addTearDown(http.close);
      addTearDown(() => server.close(force: true));
      const root = '/dav/team/preview%20space/sync-v3/';
      server.listen((request) async {
        final path = request.uri.path;
        requests.add((
          request.method,
          path,
          request.headers.value('depth'),
          request.headers.value('authorization'),
        ));
        final response = request.response;
        if (request.method == 'PROPFIND') {
          response.statusCode = 207;
          response.write(_dav([path, path == root ? '$root$_writer/' : _name]));
        } else {
          response.add(_bytes);
        }
        await response.close();
      });
      final storage = CloudStorage(
        CloudSource(
          provider: CloudProvider.webDav,
          endpoint: 'http://127.0.0.1:${server.port}/dav',
          namespace: 'team/$_namespace',
          auth: CloudAuth.basic,
          username: 'reader',
          token: 'fixture-pass',
        ),
        http,
      );
      await _checkSnapshot(storage);
      const auth = 'Basic cmVhZGVyOmZpeHR1cmUtcGFzcw==';
      expect(requests, [
        ('PROPFIND', root, '1', auth),
        ('PROPFIND', '$root$_writer/', '1', auth),
        ('GET', '$root$_writer/$_name', null, auth),
      ]);
    },
  );

  test('S3 paginates with signed requests; OSS uses the bucket-qualified S3 endpoint', () async {
    final url = s3Url(Uri.https('examplebucket.s3.amazonaws.com'), [], {
      'list-type': '2',
      'prefix': 'preview space/sync-v3/',
    });
    const example = CloudSource(
      provider: CloudProvider.s3,
      namespace: _namespace,
      endpoint: 'https://oss-cn-hangzhou.aliyuncs.com',
      bucket: 'examplebucket',
      region: 'us-east-1',
      accessKey: 'AKIAIOSFODNN7EXAMPLE',
      token: 'wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY',
    );
    // Independently signed with curl --aws-sigv4, including the create-only header.
    expect(
      s3Headers(
        const CloudSource(
          provider: CloudProvider.s3,
          namespace: 'space',
          region: 'us-east-1',
          accessKey: 'EXAMPLE',
          token: 'fixture-secret',
        ),
        Uri.https('examplebucket.s3.amazonaws.com', '/space/test.oxide'),
        DateTime.utc(2013, 5, 24),
        method: 'PUT',
        payload: utf8.encode('fixture'),
        createOnly: true,
      )['authorization'],
      'AWS4-HMAC-SHA256 Credential=EXAMPLE/20130524/us-east-1/s3/aws4_request, SignedHeaders=host;if-none-match;x-amz-content-sha256;x-amz-date, Signature=bd265fe1c0ea3d48d50f1e0e1c62af20698805f8200ee30f25dd7ca9acff2a2b',
    );
    // Reference produced by libcurl's independent SigV4 implementation.
    expect(
      s3ReadHeaders(example, url, DateTime.utc(2013, 5, 24))['authorization'],
      'AWS4-HMAC-SHA256 Credential=AKIAIOSFODNN7EXAMPLE/20130524/us-east-1/s3/aws4_request, '
      'SignedHeaders=host;x-amz-content-sha256;x-amz-date, '
      'Signature=0a8772b21b6f8d3e00c46d5462a02268f59ae54526667f93e6d59dceda7cb608',
    );
    final transport = _Transport([
      (method, url, headers, body) {
        expect(
          url.toString(),
          'https://examplebucket.s3.oss-cn-hangzhou.aliyuncs.com/?list-type=2&prefix=preview%20space%2Fsync-v3%2F',
        );
        expect(
          headers['authorization'],
          startsWith('AWS4-HMAC-SHA256 Credential=AKIAIOSFODNN7EXAMPLE/'),
        );
        return _response(
          '<ListBucketResult><IsTruncated>true</IsTruncated><NextContinuationToken>a+b/&amp;=</NextContinuationToken></ListBucketResult>',
        );
      },
      (method, url, headers, body) {
        expect(url.queryParameters['continuation-token'], 'a+b/&=');
        return _response(
          '<ListBucketResult><Contents><Key>$_namespace/$_path</Key></Contents><IsTruncated>false</IsTruncated></ListBucketResult>',
        );
      },
      (method, url, headers, body) {
        expect(url.path, '/preview%20space/$_path');
        return _response(_bytes);
      },
    ]);
    await _checkSnapshot(CloudStorage(example, transport));
    transport.verifyComplete();
  });

  test(
    'OSS signs an unconditional PUT and reads back the stored snapshot',
    () async {
      const bucket = 'examplebucket';
      const service = 'oss-cn-hangzhou.aliyuncs.com';
      const host = '$bucket.s3.$service';
      for (final endpoint in [
        service,
        's3.$service',
        '$bucket.$service',
        host,
      ]) {
        final transport = _Transport([
          (_, _, _, _) => _response(
            '<ListBucketResult><IsTruncated>false</IsTruncated></ListBucketResult>',
          ),
          (method, url, headers, body) {
            expect((method, url.host, url.path), ('PUT', host, '/team/$_path'));
            expect(body, _bytes);
            expect(headers.containsKey('if-none-match'), isFalse);
            expect(
              headers['authorization'],
              contains(
                'SignedHeaders=host;x-amz-content-sha256;x-amz-date;x-amz-security-token,',
              ),
            );
            return _response('');
          },
          (_, _, _, _) => _response(
            '<ListBucketResult><Contents><Key>team/$_path</Key></Contents>'
            '<IsTruncated>false</IsTruncated></ListBucketResult>',
          ),
          (method, url, _, _) {
            expect((method, url.host, url.path), ('GET', host, '/team/$_path'));
            return _response(_bytes);
          },
        ]);
        final source = CloudSource(
          provider: CloudProvider.s3,
          namespace: 'team',
          endpoint: 'https://$endpoint',
          bucket: bucket,
          region: 'cn-hangzhou',
          accessKey: 'EXAMPLE',
          token: _token,
          sessionToken: 'fixture-session',
        );
        await CloudStorage(source, transport).publish(_path, _bytes);
        transport.verifyComplete();
      }
    },
  );

  test('S3 distinguishes unsupported uploads from access and server errors without retrying PUT', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final http = CloudHttp();
    addTearDown(http.close);
    addTearDown(() => server.close(force: true));
    const cases = [
      (
        400,
        '<Error><Code>NotImplemented</Code><Header>If-None-Match</Header></Error>',
        CloudPullFailure.unsupportedOperation,
      ),
      (
        400,
        '<Error><Code>InvalidArgument</Code><Message>NotImplemented</Message></Error>',
        CloudPullFailure.server,
      ),
      (400, 'not XML', CloudPullFailure.server),
      (405, '', CloudPullFailure.unsupportedOperation),
      (501, '', CloudPullFailure.unsupportedOperation),
      (403, '', CloudPullFailure.authorization),
      (503, '', CloudPullFailure.server),
    ];
    var writes = 0;
    server.listen((request) async {
      final response = request.response;
      if (request.method == 'PUT') {
        expect(request.headers.value('if-none-match'), '*');
        await request.drain<void>();
        final (status, body, _) = cases[writes++];
        response.statusCode = status;
        response.write(body);
      } else {
        response.write(
          '<ListBucketResult><IsTruncated>false</IsTruncated></ListBucketResult>',
        );
      }
      await response.close();
    });
    final store = CloudStorage(
      CloudSource(
        provider: CloudProvider.s3,
        namespace: 'team',
        endpoint: 'http://127.0.0.1:${server.port}',
        bucket: 'bucket',
        accessKey: 'EXAMPLE',
        token: _token,
      ),
      http,
    );
    for (final (index, (_, _, failure)) in cases.indexed) {
      await expectLater(store.publish(_path, _bytes), throwsA(failure));
      expect(writes, index + 1);
    }
  });

  for (final width in [40, 64]) {
    test(
      'Git resolves a private repo, reads $width-character object IDs and downloads the immutable raw blob',
      () async {
        final branchTree = List.filled(width, '1').join();
        final syncTree = List.filled(width, '2').join();
        final writerTree = List.filled(width, '3').join();
        final blob = List.filled(width, '4').join();
        const base = '/api/v3/repos/owner/repo/git';
        final transport = _Transport([
          (method, url, headers, body) {
            expect(url.host, 'forge.example.test');
            expect(url.path, '$base/trees/release%2Fmobile');
            expect(headers['authorization'], 'Bearer $_token');
            return _tree(_namespace, 'tree', branchTree);
          },
          (method, url, headers, body) {
            expect(url.path, '$base/trees/$branchTree');
            return _tree('sync-v3', 'tree', syncTree);
          },
          (method, url, headers, body) {
            expect(url.path, '$base/trees/$syncTree');
            return _tree(_writer, 'tree', writerTree);
          },
          (method, url, headers, body) {
            expect(url.path, '$base/trees/$writerTree');
            return _tree(_name, 'blob', blob);
          },
          (method, url, headers, body) {
            expect(url.path, '$base/blobs/$blob');
            expect(headers['accept'], 'application/vnd.github.raw+json');
            return _response(_bytes);
          },
        ]);
        await _checkSnapshot(
          CloudStorage(
            const CloudSource(
              provider: CloudProvider.git,
              endpoint: 'https://forge.example.test/api/v3',
              repository: 'https://forge.example.test/owner/repo.git',
              namespace: _namespace,
              branch: 'release/mobile',
              token: _token,
            ),
            transport,
          ),
        );
        transport.verifyComplete();
      },
    );
  }

  test(
    'Git rejects object IDs that are neither 40 nor 64 hex characters',
    () async {
      for (final sha in [
        List.filled(39, 'a').join(),
        List.filled(41, 'a').join(),
        List.filled(63, 'a').join(),
        List.filled(64, 'g').join(),
        '${List.filled(40, 'a').join()}/..',
      ]) {
        final storage = CloudStorage(
          const CloudSource(
            provider: CloudProvider.git,
            namespace: _namespace,
            repository: 'owner/repo',
            token: _token,
          ),
          _Transport([(_, _, _, _) => _tree(_namespace, 'tree', sha)]),
        );
        await expectLater(
          storage.publications().toList(),
          throwsA(CloudPullFailure.invalid),
        );
      }
    },
  );

  for (final host in ['gist.githubusercontent.com', 'other.example.test']) {
    test(
      'Gist accepts raw content only from its own official URL ($host)',
      () async {
        const id = 'a012345';
        final filename = 'oxide-v3-$_namespaceHash--$_writer--$_name';
        final raw = Uri.https(host, '/owner/$id/raw/revision/$filename');
        final trusted = host == 'gist.githubusercontent.com';
        final transport = _Transport([
          (method, url, headers, body) {
            expect(url.toString(), 'https://api.github.com/gists/$id');
            expect(headers['authorization'], 'Bearer $_token');
            return _response({
              'files': {
                'oxide-v3-some-other-space': {'content': 'unrelated'},
                filename: {'truncated': true, 'raw_url': raw.toString()},
              },
            });
          },
          if (trusted)
            (method, url, headers, body) {
              expect(url, raw);
              return _response(
                'OXIDETERM-GIST-BLOB-V1\n${base64Encode(_bytes)}',
              );
            },
        ]);
        final storage = CloudStorage(
          const CloudSource(
            provider: CloudProvider.gist,
            namespace: _namespace,
            repository: 'https://gist.github.com/owner/$id',
            token: _token,
          ),
          transport,
        );
        if (trusted) {
          await _checkSnapshot(storage);
        } else {
          await expectLater(
            _checkSnapshot(storage),
            throwsA(CloudPullFailure.invalid),
          );
        }
        transport.verifyComplete();
      },
    );
  }

  test(
    'Dropbox lists using the cursor and sends an ASCII-safe download argument',
    () async {
      const namespace = '团队/🗂';
      final remote = '/$namespace/$_path';
      final transport = _Transport([
        (method, url, headers, body) {
          expect(
            url.toString(),
            'https://api.dropboxapi.com/2/files/list_folder',
          );
          expect(method, 'POST');
          expect(headers['authorization'], 'Bearer $_token');
          expect(body, {'path': '/$namespace/sync-v3', 'recursive': true});
          return _response({
            'entries': [],
            'has_more': true,
            'cursor': 'page+',
          });
        },
        (method, url, headers, body) {
          expect(url.path, '/2/files/list_folder/continue');
          expect(body, {'cursor': 'page+'});
          return _response({
            'entries': [
              {'.tag': 'file', 'path_display': remote},
            ],
            'has_more': false,
          });
        },
        (method, url, headers, body) {
          expect(
            url.toString(),
            'https://content.dropboxapi.com/2/files/download',
          );
          expect(method, 'POST');
          final arg = headers['dropbox-api-arg']!;
          expect(arg.codeUnits.every((unit) => unit < 128), isTrue);
          expect(jsonDecode(arg), {'path': remote});
          return _response(_bytes);
        },
      ]);
      await _checkSnapshot(
        CloudStorage(
          const CloudSource(
            provider: CloudProvider.dropbox,
            namespace: namespace,
            token: _token,
          ),
          transport,
        ),
      );
      transport.verifyComplete();
    },
  );

  test('OneDrive reads the scoped app folder and strips the token from the download redirect', () async {
    const root =
        '/v1.0/me/drive/special/approot:/namespaces/sha256-$_namespaceHash/sync-v3';
    const next =
        'https://graph.microsoft.com/v1.0/example?%24skiptoken=next%2B';
    const download = 'https://downloads.example.test/item?read=signed';
    final transport = _Transport([
      (method, url, headers, body) {
        expect(url.path, '$root:/children');
        return _response({'value': [], '@odata.nextLink': next});
      },
      (method, url, headers, body) {
        expect(url.toString(), next);
        return _response({
          'value': [
            {'name': _writer, 'folder': {}},
          ],
        });
      },
      (method, url, headers, body) {
        expect(url.path, '$root/$_writer:/children');
        return _response({
          'value': [
            {'name': _name, 'file': {}},
          ],
        });
      },
      (method, url, headers, body) {
        expect(url.path, '$root/$_writer/$_name:/content');
        expect(headers['authorization'], 'Bearer $_token');
        return _response('', status: 302, location: download);
      },
      (method, url, headers, body) {
        expect(url.toString(), download);
        expect(headers, isEmpty);
        return _response(_bytes);
      },
    ]);
    await _checkSnapshot(
      CloudStorage(
        const CloudSource(
          provider: CloudProvider.oneDrive,
          namespace: _namespace,
          token: _token,
        ),
        transport,
      ),
    );
    transport.verifyComplete();
  });

  test('Google Drive only requests the desktop app data namespace and fetches by ID', () async {
    const prefix = 'sync-v3__sha256-${_namespaceHash}__';
    final transport = _Transport([
      (method, url, headers, body) {
        expect(url.host, 'www.googleapis.com');
        expect(url.queryParameters['spaces'], 'appDataFolder');
        expect(
          url.queryParameters['q'],
          "name contains '$prefix' and trashed = false",
        );
        return _response({'files': [], 'nextPageToken': 'opaque/+'});
      },
      (method, url, headers, body) {
        expect(url.queryParameters['pageToken'], 'opaque/+');
        return _response({
          'files': [
            {'id': 'unrelated', 'name': 'other__${_writer}__$_name'},
            {'id': 'the-file', 'name': '$prefix${_writer}__$_name'},
          ],
        });
      },
      (method, url, headers, body) {
        expect(
          url.toString(),
          'https://www.googleapis.com/drive/v3/files/the-file?alt=media',
        );
        expect(headers['authorization'], 'Bearer $_token');
        return _response(_bytes);
      },
    ]);
    await _checkSnapshot(
      CloudStorage(
        const CloudSource(
          provider: CloudProvider.googleDrive,
          namespace: _namespace,
          token: _token,
        ),
        transport,
      ),
    );
    transport.verifyComplete();
  });
}

Future<void> _checkSnapshot(CloudStorage storage) async {
  final objects = await storage.publications().toList();
  expect(objects.map((object) => object.path), [_path]);
  expect(await objects.single.download(), _bytes);
}

String _dav(List<String> hrefs) =>
    '<d:multistatus xmlns:d="DAV:">'
    '${hrefs.map((href) => '<d:response><d:href>$href</d:href></d:response>').join()}'
    '</d:multistatus>';

CloudResponse _tree(String path, String type, String sha) => _response({
  'truncated': false,
  'tree': [
    {'path': path, 'type': type, 'sha': sha},
  ],
});

CloudResponse _response(Object value, {int status = 200, String? location}) => (
  status: status,
  location: location,
  bytes: value is Uint8List
      ? value
      : utf8.encode(value is String ? value : jsonEncode(value)),
);

typedef _Exchange = CloudResponse Function(
  String method,
  Uri url,
  Map<String, String> headers,
  Object? body,
);

class _Transport implements CloudTransport {
  _Transport(this.exchanges);

  final List<_Exchange> exchanges;
  int _index = 0;

  void verifyComplete() => expect(_index, exchanges.length);

  @override
  Future<CloudResponse> request(
    Uri url, {
    String method = 'GET',
    Map<String, String> headers = const {},
    Map<String, Object>? json,
    Uint8List? body,
    Set<int> accept = const {200},
    Set<int> unsupported = const {},
    int limit = objectLimit,
  }) async {
    expect(
      _index,
      lessThan(exchanges.length),
      reason: 'Unexpected request to $url',
    );
    final response = exchanges[_index++](method, url, headers, json ?? body);
    expect(accept, contains(response.status));
    return response;
  }
}
