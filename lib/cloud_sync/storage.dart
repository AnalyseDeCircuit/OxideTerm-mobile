import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:xml/xml.dart';

import 'http.dart';
import 'native_reader.dart';
import 's3.dart';
import 'source.dart';

part 'publish.dart';

const _root = 'sync-v3';
final _writer = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

typedef CloudObject = ({
  String path,
  String? identity,
  Future<Uint8List> Function() download,
});

class CloudStorage {
  CloudStorage(this.source, this.http);

  final CloudSource source;
  final CloudTransport http;

  late final String _space = source.namespace.trim();
  late final List<String> _prefix = _parts(_space);
  late final String _spaceHash = sha256.convert(utf8.encode(_space)).toString();

  Stream<CloudObject> publications() => switch (source.provider) {
    CloudProvider.httpJson => _httpJson(),
    CloudProvider.webDav => _webDav(),
    CloudProvider.s3 => _s3(),
    CloudProvider.git => _git(),
    CloudProvider.gist => _gist(),
    CloudProvider.dropbox => _dropbox(),
    CloudProvider.oneDrive => _oneDrive(),
    CloudProvider.googleDrive => _googleDrive(),
  };

  Stream<CloudObject> _httpJson() async* {
    if (_space.isEmpty || _prefix.length != 1 || _space != _prefix.single) {
      throw CloudPullFailure.configuration;
    }
    final headers = _auth();
    final base = _append(_endpoint(), ['v1', 'namespaces', _space, 'objects']);
    final seen = <String>{};
    String? cursor;
    do {
      final page = _json(
        await http.request(
          base.replace(
            queryParameters: {'prefix': '$_root/', 'cursor': ?cursor},
          ),
          headers: headers,
          unsupported: const {404, 405, 501},
        ),
      );
      for (final item in _objects(page['objects'])) {
        final path = item['path'] as String;
        yield _file(path, _append(base, path.split('/')), headers);
      }
      cursor = _next(page['nextCursor'] as String?, seen);
    } while (cursor != null);
  }

  Stream<CloudObject> _webDav() async* {
    final endpoint = _endpoint();
    final headers = _auth();
    final prefix = _space.isEmpty ? ['default'] : _prefix;
    final scoped = _davEndpointIncludesSpace(endpoint, prefix);
    final base = scoped ? endpoint : _append(endpoint, prefix);
    final root = _append(base, [_root, '']);
    final rootSegments = root.pathSegments
        .take(root.pathSegments.length - 1)
        .toList();
    final folders = <String?>{null};
    final visited = <String?>{};
    Future<CloudResponse> props(Uri url, String depth) => http.request(
      url,
      method: 'PROPFIND',
      headers: {...headers, 'depth': depth},
      accept: const {200, 207, 404, 409},
      unsupported: const {405, 501},
    );
    while (folders.isNotEmpty) {
      final writer = folders.first;
      folders.remove(writer);
      if (!visited.add(writer)) continue;
      final folder = writer == null ? root : _append(root, [writer, '']);
      final response = await props(folder, '1');
      if (response.status == 404) continue;
      if (response.status == 409) {
        if (writer == null && !scoped) {
          for (var length = prefix.length; length > 0; length--) {
            final parent = await props(
              _append(endpoint, [...prefix.take(length), '']),
              '0',
            );
            if (parent.status == 404) return;
            if (parent.status != 409) break;
          }
        }
        throw CloudPullFailure.network;
      }
      for (final href in _xml(response, 'multistatus', 'href')) {
        final uri = folder.resolve(href.trim());
        if (!_sameOrigin(root, uri)) throw CloudPullFailure.invalid;
        final parts = uri.pathSegments.where((p) => p.isNotEmpty).toList();
        if (parts.length <= rootSegments.length ||
            !Iterable<int>.generate(rootSegments.length)
                .every((index) => parts[index] == rootSegments[index])) {
          continue;
        }
        final relative = parts.skip(rootSegments.length).toList();
        if (writer == null &&
            relative.length == 1 &&
            _writer.hasMatch(relative.single)) {
          folders.add(relative.single);
        } else if (relative.length == 2 &&
            relative.first == writer &&
            relative.last.endsWith('.oxide')) {
          final path = '$_root/${relative.join('/')}';
          yield _file(path, _append(base, path.split('/')), headers);
        }
      }
    }
  }

  Stream<CloudObject> _s3() async* {
    if (!RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9._-]*$').hasMatch(source.bucket) ||
        (source.region.isNotEmpty &&
            !RegExp(r'^[a-zA-Z0-9-]+$').hasMatch(source.region)) ||
        !RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(source.accessKey) ||
        !_tokenIsValid(source.token) ||
        (source.sessionToken.isNotEmpty &&
            !_tokenIsValid(source.sessionToken))) {
      throw CloudPullFailure.configuration;
    }
    final bucket = s3BucketUrl(_endpoint(), source.bucket);
    final prefix = [..._prefix, _root, ''].join('/');
    final seen = <String>{};
    String? cursor;
    do {
      final url = s3Url(bucket, [], {
        'list-type': '2',
        'prefix': prefix,
        'continuation-token': ?cursor,
      });
      final page = await http.request(
        url,
        headers: s3ReadHeaders(source, url, DateTime.now()),
      );
      final doc = _xmlRoot(page, 'ListBucketResult');
      for (final key in _xmlValues(doc, 'Key')) {
        if (!key.startsWith(prefix)) continue;
        final path = '$_root/${key.substring(prefix.length)}';
        if (!path.endsWith('.oxide')) continue;
        yield (
          path: path,
          identity: null,
          download: () async {
            final object = s3Url(bucket, [..._prefix, ...path.split('/')]);
            return (await http.request(
              object,
              headers: s3ReadHeaders(source, object, DateTime.now()),
            )).bytes;
          },
        );
      }
      final truncated = _xmlValues(doc, 'IsTruncated').singleOrNull;
      if (truncated != 'true' && truncated != 'false') {
        throw CloudPullFailure.invalid;
      }
      cursor = truncated == 'true'
          ? _next(
              _xmlValues(doc, 'NextContinuationToken').singleOrNull,
              seen,
              required: true,
            )
          : null;
    } while (cursor != null);
  }

  Stream<CloudObject> _git() async* {
    final repo = _gitRepo(source.repository);
    final base = _append(_endpoint(fallback: _gitHub), ['repos', ...repo]);
    final headers = {..._bearer(optional: true), ..._githubHeaders};
    Future<List<Map<String, dynamic>>?> tree(
      String revision, {
      bool root = false,
    }) async {
      final response = await http.request(
        _append(base, ['git', 'trees', revision]),
        headers: headers,
        accept: root ? const {200, 404, 409} : const {200},
      );
      if (response.status == 404) throw CloudPullFailure.authorization;
      if (response.status == 409) return null;
      final page = _json(response);
      if (page['truncated'] == true) throw CloudPullFailure.invalid;
      return _objects(page['tree']).toList();
    }

    var entries = await tree(
      source.branch.isEmpty ? 'main' : source.branch,
      root: true,
    );
    for (final folder in [..._prefix, _root]) {
      final child = entries
          ?.where((e) => e['path'] == folder && e['type'] == 'tree')
          .firstOrNull;
      if (child == null) return;
      entries = await tree(_gitObjectId(child));
    }
    for (final dir in entries!) {
      final writer = dir['path'] as String;
      if (dir['type'] != 'tree' || !_writer.hasMatch(writer)) continue;
      for (final entry in (await tree(_gitObjectId(dir)))!) {
        final name = entry['path'] as String;
        if (entry['type'] != 'blob' || !name.endsWith('.oxide')) continue;
        final id = _gitObjectId(entry);
        yield _file(
          '$_root/$writer/$name',
          _append(base, ['git', 'blobs', id]),
          {...headers, 'accept': 'application/vnd.github.raw+json'},
          identity: id,
        );
      }
    }
  }

  Stream<CloudObject> _gist() async* {
    final id = _gistId(source.repository);
    final headers = {..._bearer(), ..._githubHeaders};
    final page = _json(
      await http.request(_append(_gitHub, ['gists', id]), headers: headers),
    );
    if (page['truncated'] == true) throw CloudPullFailure.invalid;
    final prefix = 'oxide-v3-$_spaceHash--';
    final files = page['files'] as Map<String, dynamic>;
    const marker = 'OXIDETERM-GIST-BLOB-V1\n';
    for (final entry in files.entries) {
      if (!entry.key.startsWith(prefix)) continue;
      final path =
          '$_root/${entry.key.substring(prefix.length).replaceFirst('--', '/')}';
      final file = entry.value as Map<String, dynamic>;
      final inline = file['truncated'] == true
          ? null
          : file['content'] as String?;
      final raw = inline == null ? Uri.parse(file['raw_url'] as String) : null;
      yield (
        path: path,
        identity: null,
        download: () async {
          final content =
              inline ?? utf8.decode(await _gistRaw(id, raw!, headers));
          if (!content.startsWith(marker)) throw CloudPullFailure.invalid;
          final encoded = content
              .substring(marker.length)
              .replaceAll(RegExp(r'\s'), '');
          if (encoded.length > ((objectLimit + 2) ~/ 3) * 4) {
            throw CloudPullFailure.invalid;
          }
          return base64.decode(encoded);
        },
      );
    }
  }

  Future<Uint8List> _gistRaw(
    String id,
    Uri url,
    Map<String, String> headers,
  ) async {
    // Only the official raw URL for this Gist may receive its GitHub token.
    final parts = url.pathSegments;
    if (!_secure(url) ||
        url.host != 'gist.githubusercontent.com' ||
        url.port != 443 ||
        url.hasQuery ||
        parts.length < 4 ||
        parts[1].toLowerCase() != id.toLowerCase() ||
        parts[2] != 'raw') {
      throw CloudPullFailure.invalid;
    }
    return (await http.request(
      url,
      headers: headers,
      limit: 14 * 1024 * 1024,
    )).bytes;
  }

  Stream<CloudObject> _dropbox() async* {
    final headers = _bearer();
    final prefix = _space.isEmpty ? ['default'] : _prefix;
    final root = '/${[...prefix, _root].join('/')}';
    final seen = <String>{};
    String? cursor;
    do {
      final response = await http.request(
        Uri.https(
          'api.dropboxapi.com',
          '/2/files/list_folder${cursor == null ? '' : '/continue'}',
        ),
        method: 'POST',
        headers: headers,
        json: cursor == null
            ? {'path': root, 'recursive': true}
            : {'cursor': cursor},
        accept: const {200, 409},
      );
      final page = _json(response);
      if (response.status == 409) {
        final error = page['error_summary'] as String?;
        if (cursor == null &&
            (error == 'path/not_found' ||
                error?.startsWith('path/not_found/') == true)) {
          return;
        }
        throw CloudPullFailure.network;
      }
      for (final entry in _objects(page['entries'])) {
        if (entry['.tag'] != 'file') continue;
        final remote = entry['path_display'] as String;
        if (!remote.toLowerCase().startsWith('${root.toLowerCase()}/') ||
            !remote.endsWith('.oxide')) {
          continue;
        }
        final path = '$_root/${remote.substring(root.length + 1)}';
        yield (
          path: path,
          identity: null,
          download: () async => (await http.request(
            Uri.https('content.dropboxapi.com', '/2/files/download'),
            method: 'POST',
            headers: {
              ...headers,
              'dropbox-api-arg': _asciiJson({'path': remote}),
            },
          )).bytes,
        );
      }
      cursor = page['has_more'] == true
          ? _next(page['cursor'] as String?, seen, required: true)
          : null;
    } while (cursor != null);
  }

  Stream<CloudObject> _oneDrive() async* {
    final headers = _bearer();
    final folders = <String?>{null};
    final visited = <String?>{};
    while (folders.isNotEmpty) {
      final writer = folders.first;
      folders.remove(writer);
      if (!visited.add(writer)) continue;
      final seen = <String>{};
      Uri? next = _oneDriveUrl([_root, ?writer], 'children');
      while (next != null) {
        if (!_sameOrigin(_graph, next)) throw CloudPullFailure.invalid;
        final response = await http.request(
          next,
          headers: headers,
          accept: const {200, 404},
        );
        if (response.status == 404) {
          if (seen.isEmpty) break;
          throw CloudPullFailure.network;
        }
        final page = _json(response);
        for (final entry in _objects(page['value'])) {
          final name = entry['name'] as String;
          if (name.contains('/')) throw CloudPullFailure.invalid;
          if (entry['folder'] != null &&
              writer == null &&
              _writer.hasMatch(name)) {
            folders.add(name);
          } else if (entry['file'] != null &&
              name.endsWith('.oxide') &&
              writer != null) {
            final path = '$_root/$writer/$name';
            yield (
              path: path,
              identity: null,
              download: () async {
                final response = await http.request(
                  _oneDriveUrl([_root, writer, name], 'content'),
                  headers: headers,
                  accept: const {200, 302},
                );
                if (response.status == 200) return response.bytes;
                final download = Uri.tryParse(response.location ?? '');
                if (download == null || !_secure(download)) {
                  throw CloudPullFailure.invalid;
                }
                return (await http.request(download)).bytes;
              },
            );
          }
        }
        final pageUrl = _next(page['@odata.nextLink'] as String?, seen);
        next = pageUrl == null ? null : Uri.parse(pageUrl);
      }
    }
  }

  Uri _oneDriveUrl(List<String> parts, String action) {
    final path = ['namespaces', 'sha256-$_spaceHash', ...parts];
    return Uri.parse(
      '$_graph/me/drive/special/approot:/${path.map(Uri.encodeComponent).join('/')}:/$action',
    );
  }

  Stream<CloudObject> _googleDrive() async* {
    final headers = _bearer();
    final prefix = 'sync-v3__sha256-${_spaceHash}__';
    final files = Uri.https('www.googleapis.com', '/drive/v3/files');
    final seen = <String>{};
    String? cursor;
    do {
      final page = _json(
        await http.request(
          files.replace(
            queryParameters: {
              'spaces': 'appDataFolder',
              'fields': 'nextPageToken,files(id,name)',
              'pageSize': '1000',
              'q': "name contains '$prefix' and trashed = false",
              'pageToken': ?cursor,
            },
          ),
          headers: headers,
        ),
      );
      for (final file in _objects(page['files'])) {
        final name = file['name'] as String;
        if (!name.startsWith(prefix)) continue;
        final id = file['id'] as String;
        if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(id)) {
          throw CloudPullFailure.invalid;
        }
        final path =
            '$_root/${name.substring(prefix.length).replaceFirst('__', '/')}';
        yield _file(
          path,
          _append(files, [id]).replace(queryParameters: {'alt': 'media'}),
          headers,
          identity: id,
        );
      }
      cursor = _next(page['nextPageToken'] as String?, seen);
    } while (cursor != null);
  }

  CloudObject _file(
    String path,
    Uri url,
    Map<String, String> headers, {
    String? identity,
  }) => (
    path: path,
    identity: identity,
    download: () async => (await http.request(url, headers: headers)).bytes,
  );

  Uri _endpoint({Uri? fallback}) {
    final input = source.endpoint.trim();
    if (input.isEmpty && fallback != null) return fallback;
    return cloudEndpoint(input);
  }

  Map<String, String> _auth() => switch (source.auth) {
    CloudAuth.token => _bearer(),
    CloudAuth.basic => {
      'authorization':
          'Basic ${base64.encode(utf8.encode('${_basicUser()}:${source.token}'))}',
    },
    CloudAuth.none => const {},
  };

  String _basicUser() {
    if (source.username.isEmpty ||
        source.username.contains(':') ||
        source.username.contains(RegExp(r'[\r\n]')) ||
        source.token.isEmpty) {
      throw CloudPullFailure.configuration;
    }
    return source.username;
  }

  Map<String, String> _bearer({bool optional = false}) {
    if (source.token.isEmpty && optional) return const {};
    if (!_tokenIsValid(source.token)) throw CloudPullFailure.configuration;
    return {'authorization': 'Bearer ${source.token}'};
  }
}

Uri cloudEndpoint(String input) {
  final url = Uri.tryParse(input);
  if (url == null ||
      url.host.isEmpty ||
      url.port < 1 ||
      url.port > 65535 ||
      url.userInfo.isNotEmpty ||
      url.hasQuery ||
      url.hasFragment ||
      (!_secure(url) &&
          !(url.scheme == 'http' &&
              (url.host == 'localhost' ||
                  InternetAddress.tryParse(url.host)?.isLoopback == true)))) {
    throw CloudPullFailure.endpoint;
  }
  try {
    _parts(url.pathSegments.join('/'));
  } on FormatException {
    throw CloudPullFailure.endpoint;
  } on CloudPullFailure {
    throw CloudPullFailure.endpoint;
  }
  return url;
}

final _gitHub = Uri.https('api.github.com');
final _graph = Uri.https('graph.microsoft.com', '/v1.0');
const _githubHeaders = {
  'accept': 'application/vnd.github+json',
  'x-github-api-version': '2022-11-28',
  'user-agent': 'OxideTerm',
};

bool _tokenIsValid(String token) => RegExp(r'^[!-~]+$').hasMatch(token);
bool _secure(Uri url) =>
    url.scheme == 'https' &&
    url.host.isNotEmpty &&
    url.userInfo.isEmpty &&
    !url.hasFragment;

bool _sameOrigin(Uri base, Uri other) =>
    other.scheme == base.scheme &&
    other.host == base.host &&
    other.port == base.port &&
    other.userInfo.isEmpty &&
    !other.hasFragment;

Uri _append(Uri base, List<String> parts) => base.replace(
  pathSegments: [...base.pathSegments.where((p) => p.isNotEmpty), ...parts],
);

List<String> _parts(String value) {
  final parts = value.split('/').where((p) => p.isNotEmpty).toList();
  if (parts.any(
    (p) => p == '.' || p == '..' || p.contains(RegExp(r'[\x00-\x1f\\]')),
  )) {
    throw CloudPullFailure.configuration;
  }
  return parts;
}

List<String> _gitRepo(String input) {
  var value = input.trim().replaceFirst(RegExp(r'^github:'), '');
  if (value.startsWith('http://') || value.startsWith('https://')) {
    value = Uri.parse(value).pathSegments
        .where((part) => part.isNotEmpty)
        .join('/');
  } else if (value.startsWith('git@') && value.contains(':')) {
    value = value.substring(value.indexOf(':') + 1);
  } else if (value.split('/').first.contains('.') &&
      value.split('/').length == 3) {
    value = value.substring(value.indexOf('/') + 1);
  }
  final parts = value.split('/').where((part) => part.isNotEmpty).toList();
  if (parts.length != 2) throw CloudPullFailure.configuration;
  parts[1] = parts[1].replaceFirst(RegExp(r'\.git$'), '');
  if (parts.any(
    (p) => p == '.' || p == '..' || !RegExp(r'^[a-zA-Z0-9_.-]+$').hasMatch(p),
  )) {
    throw CloudPullFailure.configuration;
  }
  return parts;
}

String _gistId(String input) {
  var value = input.trim().replaceFirst(RegExp(r'^gist:'), '').trim();
  if (value.startsWith('https://') || value.startsWith('http://')) {
    value =
        Uri.parse(value).pathSegments.where((p) => p.isNotEmpty).lastOrNull ??
        '';
  }
  value = value.replaceFirst(RegExp(r'\.git$'), '');
  if (!RegExp(r'^[a-fA-F0-9]+$').hasMatch(value)) {
    throw CloudPullFailure.configuration;
  }
  return value;
}

// A repository uses one object format: SHA-1 (40 hex) or SHA-256 (64 hex).
// Any other length is malformed and must not reach the GitHub API.
String _gitObjectId(Map<String, dynamic> item) {
  final value = item['sha'] as String;
  if (!RegExp(r'^(?:[a-f0-9]{40}|[a-f0-9]{64})$').hasMatch(value)) {
    throw CloudPullFailure.invalid;
  }
  return value;
}

String? _next(String? value, Set<String> seen, {bool required = false}) {
  if (value == null && !required) return null;
  if (value == null || value.isEmpty || !seen.add(value)) {
    throw CloudPullFailure.invalid;
  }
  return value;
}

Map<String, dynamic> _json(CloudResponse response) =>
    jsonDecode(utf8.decode(response.bytes)) as Map<String, dynamic>;
Iterable<Map<String, dynamic>> _objects(Object? list) =>
    (list as List).cast<Map<String, dynamic>>();

XmlElement _xmlRoot(CloudResponse response, String expected) {
  final root = XmlDocument.parse(utf8.decode(response.bytes)).rootElement;
  if (root.name.local != expected) throw CloudPullFailure.invalid;
  return root;
}

Iterable<String> _xmlValues(XmlElement root, String name) => root.descendants
    .whereType<XmlElement>()
    .where((element) => element.name.local == name)
    .map((element) => element.innerText);

Iterable<String> _xml(CloudResponse response, String root, String name) =>
    _xmlValues(_xmlRoot(response, root), name);

String _asciiJson(Map<String, Object> value) => jsonEncode(value)
    .replaceAllMapped(
      RegExp(r'[^\x20-\x7e]'),
      (m) => '\\u${m[0]!.codeUnitAt(0).toRadixString(16).padLeft(4, '0')}',
    );
