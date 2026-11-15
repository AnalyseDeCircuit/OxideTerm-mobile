import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'native_reader.dart';

export 'native_reader.dart' show CloudPullFailure;

typedef CloudRecord = Map<String, dynamic>;

/// Transport and v3 snapshot ownership do not depend on host or protocol models.
Future<T> pullCloudRecords<T>({
  required String endpoint,
  required String namespace,
  required String token,
  required String password,
  required List<String> resourceKinds,
  required T Function(List<CloudRecord>) mapRecords,
}) => Isolate.run(
  () async => mapRecords(
    await _pull(endpoint, namespace, token, password, resourceKinds),
  ),
);

Future<List<CloudRecord>> _pull(
  String endpoint,
  String namespace,
  String token,
  String password,
  List<String> kinds,
) async {
  final url = Uri.tryParse(endpoint.trim());
  final local =
      url != null &&
      (url.host == 'localhost' ||
          InternetAddress.tryParse(url.host)?.isLoopback == true);
  final space = namespace.trim();
  if (url == null ||
      url.host.isEmpty ||
      (url.scheme != 'https' && !(local && url.scheme == 'http')) ||
      url.userInfo.isNotEmpty ||
      url.hasQuery ||
      url.hasFragment ||
      space.isEmpty ||
      space.contains('/') ||
      space == '.' ||
      space == '..' ||
      token.trim().isEmpty ||
      token.contains(RegExp(r'\s')) ||
      password.isEmpty) {
    throw CloudPullFailure.configuration;
  }
  final base = [
    ...url.pathSegments.where((segment) => segment.isNotEmpty),
    'v1',
    'namespaces',
    space,
    'objects',
  ];
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  final reader = SnapshotReader(password);
  try {
    final elapsed = Stopwatch()..start();
    final latest = <String, (BigInt, String)>{};
    final seen = <String>{};
    String? cursor;
    do {
      if (elapsed.elapsed > const Duration(minutes: 2)) {
        throw CloudPullFailure.network;
      }
      final data = await _get(
        client,
        url.replace(
          pathSegments: base,
          queryParameters: {'prefix': 'sync-v3/', 'cursor': ?cursor},
        ),
        token,
        listing: true,
      );
      final page = jsonDecode(utf8.decode(data)) as Map<String, dynamic>;
      final objects = page['objects'] as List;
      for (final item in objects) {
        final path = (item as Map)['path'] as String;
        final id = _publication.firstMatch(path);
        if (id == null ||
            id.group(1) == '00000000-0000-0000-0000-000000000000') {
          throw CloudPullFailure.invalid;
        }
        final sequence = BigInt.parse(id.group(2)!);
        if (sequence > _maxSequence) throw CloudPullFailure.invalid;
        final writer = id.group(1)!;
        final previous = latest[writer];
        if (previous != null &&
            sequence == previous.$1 &&
            path != previous.$2) {
          throw CloudPullFailure.invalid;
        }
        if (previous == null || sequence > previous.$1) {
          latest[writer] = (sequence, path);
        }
      }
      cursor = page['nextCursor'] as String?;
      if (cursor != null && (cursor.isEmpty || !seen.add(cursor))) {
        throw CloudPullFailure.invalid;
      }
    } while (cursor != null);
    final writers = latest.keys.toList()..sort();
    var downloaded = 0;
    for (final writer in writers) {
      if (elapsed.elapsed > const Duration(minutes: 2)) {
        throw CloudPullFailure.network;
      }
      final path = latest[writer]!.$2;
      final bytes = await _get(
        client,
        url.replace(pathSegments: [...base, ...path.split('/')]),
        token,
      );
      downloaded += bytes.length;
      if (downloaded > 64 * 1024 * 1024) throw CloudPullFailure.memory;
      reader.add(path, bytes);
    }
    return reader.records(kinds);
  } on CloudPullFailure {
    rethrow;
  } on TypeError {
    throw CloudPullFailure.invalid;
  } on FormatException {
    throw CloudPullFailure.invalid;
  } finally {
    client.close(force: true);
    reader.close();
  }
}

final _publication = RegExp(
  r'^sync-v3/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})/([1-9][0-9]{0,19})-[0-9a-f]{64}\.oxide$',
);
final _maxSequence = (BigInt.one << 64) - BigInt.one;

Future<Uint8List> _get(
  HttpClient client,
  Uri url,
  String token, {
  bool listing = false,
}) async {
  const timeout = Duration(seconds: 25);
  try {
    final request = await client.getUrl(url).timeout(timeout);
    request.followRedirects = false;
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    final response = await request.close().timeout(timeout);
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw CloudPullFailure.authorization;
    }
    if (listing && const {404, 405, 501}.contains(response.statusCode)) {
      throw CloudPullFailure.protocol;
    }
    if (response.statusCode != 200) throw CloudPullFailure.network;
    const limit = 10 * 1024 * 1024;
    if (response.contentLength > limit) throw CloudPullFailure.invalid;
    final bytes = BytesBuilder(copy: false);
    final timer = Stopwatch()..start();
    await for (final chunk in response.timeout(timeout)) {
      if (timer.elapsed > timeout) throw CloudPullFailure.network;
      if (bytes.length + chunk.length > limit) throw CloudPullFailure.invalid;
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  } on CloudPullFailure {
    rethrow;
  } on Exception {
    throw CloudPullFailure.network;
  }
}
