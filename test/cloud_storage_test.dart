import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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
    'Git resolves a private repo and downloads the immutable raw blob',
    () async {
      final branchTree = List.filled(40, '1').join();
      final syncTree = List.filled(40, '2').join();
      final writerTree = List.filled(40, '3').join();
      final blob = List.filled(40, '4').join();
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
  Map<String, Object>? json,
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
    Set<int> accept = const {200},
    Set<int> unsupported = const {},
    int limit = objectLimit,
  }) async {
    expect(
      _index,
      lessThan(exchanges.length),
      reason: 'Unexpected request to $url',
    );
    final response = exchanges[_index++](method, url, headers, json);
    expect(accept, contains(response.status));
    return response;
  }
}
