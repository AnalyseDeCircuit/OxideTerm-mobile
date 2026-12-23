part of 'storage.dart';

const _oxideType = 'application/vnd.oxideterm.oxide';
final _publicationName = RegExp(
  r'^sync-v3/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})/([1-9][0-9]{0,19})-([0-9a-f]{64})\.oxide$',
);
final _maxSequence = (BigInt.one << 64) - BigInt.one;

({String writer, BigInt sequence, String digest}) publicationId(String path) {
  final id = _publicationName.firstMatch(path);
  if (id == null ||
      id.end != path.length ||
      id[1] == '00000000-0000-0000-0000-000000000000') {
    throw CloudPullFailure.invalid;
  }
  final sequence = BigInt.parse(id[2]!);
  if (sequence > _maxSequence) throw CloudPullFailure.invalid;
  return (writer: id[1]!, sequence: sequence, digest: id[3]!);
}

bool _davEndpointIncludesSpace(Uri endpoint, List<String> prefix) {
  final path = endpoint.pathSegments
      .where((part) => part.isNotEmpty)
      .join('/')
      .toLowerCase();
  final space = prefix.join('/').toLowerCase();
  return endpoint.host == 'dav.jianguoyun.com' &&
      (path == space || path.endsWith('/$space'));
}

extension CloudPublicationWriter on CloudStorage {
  /// Retry with the *same* path and ciphertext, even if the last write timed out.
  Future<void> publish(String path, Uint8List ciphertext) async {
    final id = publicationId(path);
    if (ciphertext.isEmpty ||
        ciphertext.length > objectLimit ||
        sha256.convert(ciphertext).toString() != id.digest) {
      throw CloudPullFailure.invalid;
    }
    final bytes = Uint8List.fromList(ciphertext);
    Future<bool> verified() async {
      CloudObject? found;
      await for (final entry in publications()) {
        final other = publicationId(entry.path);
        if (other.writer != id.writer || other.sequence != id.sequence) {
          continue;
        }
        if (entry.path != path ||
            (found != null && found.identity != entry.identity)) {
          throw CloudPullFailure.invalid;
        }
        found = entry;
      }
      if (found == null) return false;
      if (sha256.convert(await found.download()).toString() != id.digest) {
        throw CloudPullFailure.invalid;
      }
      return true;
    }

    if (await verified()) return;
    try {
      await _createPublication(path, bytes);
    } on CloudPullFailure catch (failure) {
      // A server error can also arrive after a successful write.
      if (failure != CloudPullFailure.network &&
          failure != CloudPullFailure.server) {
        rethrow;
      }
      if (!await verified()) rethrow;
      return;
    }
    if (!await verified()) throw CloudPullFailure.server;
  }

  /// The replica supplies only acknowledged objects outside its retention window.
  Future<void> deleteSuperseded(String path) async {
    final id = publicationId(path), parts = path.split('/');
    CloudObject? object;
    await for (final entry in publications()) {
      if (entry.path == path) {
        if (object != null) throw CloudPullFailure.invalid;
        object = entry;
      }
    }
    if (object == null) return;
    if (sha256.convert(await object.download()).toString() != id.digest) {
      throw CloudPullFailure.invalid;
    }
    const ok = {200, 202, 204, 404};
    switch (source.provider) {
      case CloudProvider.httpJson:
        await http.request(
          _append(_endpoint(), [
            'v1',
            'namespaces',
            _space,
            'objects',
            ...parts,
          ]),
          method: 'DELETE',
          headers: _auth(),
          accept: ok,
        );
      case CloudProvider.webDav:
        final base = _endpoint(),
            prefix = _space.isEmpty ? ['default'] : _prefix;
        await http.request(
          _append(base, [
            if (!_davEndpointIncludesSpace(base, prefix)) ...prefix,
            ...parts,
          ]),
          method: 'DELETE',
          headers: _auth(),
          accept: ok,
        );
      case CloudProvider.s3:
        final url = s3Url(s3BucketUrl(_endpoint(), source.bucket), [
          ..._prefix,
          ...parts,
        ]);
        await http.request(
          url,
          method: 'DELETE',
          headers: s3Headers(
            source,
            url,
            DateTime.now(),
            method: 'DELETE',
            payload: [],
          ),
          accept: ok,
        );
      case CloudProvider.git:
        await http.request(
          _append(_endpoint(fallback: _gitHub), [
            'repos',
            ..._gitRepo(source.repository),
            'contents',
            ..._prefix,
            ...parts,
          ]),
          method: 'DELETE',
          headers: {..._githubHeaders, ..._bearer()},
          json: {
            'sha': object.identity!,
            'message': 'Remove superseded OxideTerm snapshot',
            'branch': source.branch.isEmpty ? 'main' : source.branch,
          },
          accept: ok,
        );
      case CloudProvider.gist:
        await http.request(
          _append(_gitHub, ['gists', _gistId(source.repository)]),
          method: 'PATCH',
          headers: {..._githubHeaders, ..._bearer()},
          json: {
            'files': {'oxide-v3-$_spaceHash--${parts[1]}--${parts[2]}': null},
          },
        );
      case CloudProvider.dropbox:
        await http.request(
          Uri.https('api.dropboxapi.com', '/2/files/delete_v2'),
          method: 'POST',
          headers: _bearer(),
          json: {
            'path':
                '/${[
                  ...(_space.isEmpty ? ['default'] : _prefix),
                  ...parts,
                ].join('/')}',
          },
        );
      case CloudProvider.oneDrive:
        await http.request(
          Uri.parse(
            '$_graph/me/drive/special/approot:/namespaces/sha256-$_spaceHash/$path',
          ),
          method: 'DELETE',
          headers: _bearer(),
          accept: ok,
        );
      case CloudProvider.googleDrive:
        await http.request(
          Uri.https(
            'www.googleapis.com',
            '/drive/v3/files/${object.identity!}',
          ),
          method: 'DELETE',
          headers: _bearer(),
          accept: ok,
        );
    }
  }

  Future<void> _createPublication(String path, Uint8List bytes) async {
    final parts = path.split('/');
    final writer = parts[1], filename = parts[2];
    const created = {200, 201, 204};
    switch (source.provider) {
      case CloudProvider.httpJson:
        await http.request(
          _append(_endpoint(), [
            'v1',
            'namespaces',
            _space,
            'objects',
            ...parts,
          ]),
          method: 'PUT',
          headers: {
            ..._auth(),
            'content-type': _oxideType,
            'if-none-match': '*',
          },
          body: bytes,
          accept: created,
        );
      case CloudProvider.webDav:
        final base = _endpoint(),
            prefix = _space.isEmpty ? ['default'] : _prefix;
        final segments = [
          if (!_davEndpointIncludesSpace(base, prefix)) ...prefix,
          ...parts,
        ];
        for (var n = 1; n < segments.length; n++) {
          await http.request(
            _append(base, [...segments.take(n), '']),
            method: 'MKCOL',
            headers: _auth(),
            accept: const {200, 201, 204, 405},
          );
        }
        await http.request(
          _append(base, segments),
          method: 'PUT',
          headers: {
            ..._auth(),
            'content-type': _oxideType,
            'if-none-match': '*',
          },
          body: bytes,
          accept: created,
        );
      case CloudProvider.s3:
        final url = s3Url(s3BucketUrl(_endpoint(), source.bucket), [
          ..._prefix,
          ...parts,
        ]);
        final response = await http.request(
          url,
          method: 'PUT',
          headers: {
            ...s3Headers(
              source,
              url,
              DateTime.now(),
              method: 'PUT',
              createOnly: true,
              payload: bytes,
            ),
            'content-type': _oxideType,
          },
          body: bytes,
          accept: const {...created, 400},
          limit: 64 * 1024,
        );
        if (response.status == 400) throw _s3PutFailure(response);
      case CloudProvider.git:
        final url = _append(_endpoint(fallback: _gitHub), [
          'repos',
          ..._gitRepo(source.repository),
          'contents',
          ..._prefix,
          ...parts,
        ]);
        await http.request(
          url,
          method: 'PUT',
          headers: {..._githubHeaders, ..._bearer()},
          json: {
            'message': 'Publish OxideTerm snapshot',
            'branch': source.branch.isEmpty ? 'main' : source.branch,
            'content': base64.encode(bytes),
          },
          accept: created,
        );
      case CloudProvider.gist:
        await http.request(
          _append(_gitHub, ['gists', _gistId(source.repository)]),
          method: 'PATCH',
          headers: {..._githubHeaders, ..._bearer()},
          json: {
            'files': {
              'oxide-v3-$_spaceHash--$writer--$filename': {
                'content': 'OXIDETERM-GIST-BLOB-V1\n${base64.encode(bytes)}',
              },
            },
          },
          limit: 16 * 1024 * 1024,
        );
      case CloudProvider.dropbox:
        final segments = [
          ...(_space.isEmpty ? ['default'] : _prefix),
          ...parts,
        ];
        final headers = _bearer();
        for (var n = 1; n < segments.length; n++) {
          final response = await http.request(
            Uri.https('api.dropboxapi.com', '/2/files/create_folder_v2'),
            method: 'POST',
            headers: headers,
            json: {
              'path': '/${segments.take(n).join('/')}',
              'autorename': false,
            },
            accept: const {200, 409},
          );
          if (response.status == 409 &&
              !((_json(response)['error_summary'] as String?) ?? '').startsWith(
                'path/conflict/folder',
              )) {
            throw CloudPullFailure.network;
          }
        }
        await http.request(
          Uri.https('content.dropboxapi.com', '/2/files/upload'),
          method: 'POST',
          headers: {
            ...headers,
            'content-type': 'application/octet-stream',
            'dropbox-api-arg': _asciiJson({
              'path': '/${segments.join('/')}',
              'mode': 'add',
              'autorename': false,
              'strict_conflict': true,
            }),
          },
          body: bytes,
          accept: created,
        );
      case CloudProvider.oneDrive:
        final headers = _bearer();
        final root = _append(_graph, ['me', 'drive', 'special', 'approot']);
        var parent = _folderId(
          _json(await http.request(root, headers: headers)),
        );
        final dirs = ['namespaces', 'sha256-$_spaceHash', _root, writer];
        for (var n = 1; n <= dirs.length; n++) {
          final url = Uri.parse(
            '$root:/${dirs.take(n).map(Uri.encodeComponent).join('/')}',
          );
          var response = await http.request(
            url,
            headers: headers,
            accept: const {200, 404},
          );
          if (response.status == 404) {
            response = await http.request(
              _append(_graph, ['me', 'drive', 'items', parent, 'children']),
              method: 'POST',
              headers: headers,
              json: {
                'name': dirs[n - 1],
                'folder': <String, Object>{},
                '@microsoft.graph.conflictBehavior': 'fail',
              },
              accept: const {201, 409},
            );
            if (response.status == 409) {
              response = await http.request(url, headers: headers);
            }
          }
          parent = _folderId(_json(response));
        }
        await http.request(
          _oneDriveUrl(parts, 'content'),
          method: 'PUT',
          headers: {...headers, 'content-type': _oxideType},
          body: bytes,
          accept: created,
        );
      case CloudProvider.googleDrive:
        final name = 'sync-v3__sha256-${_spaceHash}__${writer}__$filename';
        final boundary = 'oxide-${publicationId(path).digest.substring(0, 48)}';
        final meta = jsonEncode({
          'name': name,
          'parents': ['appDataFolder'],
        });
        final multipart = BytesBuilder(copy: false)
          ..add(
            utf8.encode(
              '--$boundary\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n$meta\r\n--$boundary\r\nContent-Type: $_oxideType\r\n\r\n',
            ),
          )
          ..add(bytes)
          ..add(ascii.encode('\r\n--$boundary--\r\n'));
        await http.request(
          Uri.https('www.googleapis.com', '/upload/drive/v3/files', {
            'uploadType': 'multipart',
            'fields': 'id',
          }),
          method: 'POST',
          headers: {
            ..._bearer(),
            'content-type': 'multipart/related; boundary=$boundary',
          },
          body: multipart.takeBytes(),
          accept: created,
        );
    }
  }
}

// OSS may use HTTP 400 rather than 501. Never surface a raw provider message:
// it can contain request identifiers, object paths or signing details.
CloudPullFailure _s3PutFailure(CloudResponse response) {
  try {
    final root = XmlDocument.parse(utf8.decode(response.bytes)).rootElement;
    if (root.name.local == 'Error' &&
        root.getElement('Code')?.innerText.trim() == 'NotImplemented') {
      return CloudPullFailure.unsupportedOperation;
    }
  } on XmlException {
    return CloudPullFailure.server;
  } on FormatException {
    return CloudPullFailure.server;
  }
  return CloudPullFailure.server;
}

String _folderId(Map<String, dynamic> entry) {
  final id = entry['id'];
  if (entry['folder'] is! Map ||
      id is! String ||
      id.isEmpty ||
      id == '.' ||
      id == '..' ||
      id.contains('/')) {
    throw CloudPullFailure.invalid;
  }
  return id;
}
