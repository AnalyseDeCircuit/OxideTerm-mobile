import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'source.dart';

final _ossHost = RegExp(r'^(?:s3\.)?(oss-[^.]+)\.aliyuncs\.com$');

String? _ossService(String host, String bucket) {
  final prefix = '$bucket.';
  return _ossHost.firstMatch(host)?.group(1) ??
      (host.startsWith(prefix)
          ? _ossHost.firstMatch(host.substring(prefix.length))?.group(1)
          : null);
}

Uri s3BucketUrl(Uri endpoint, String bucket) {
  final service = _ossService(endpoint.host, bucket);
  final base = endpoint.pathSegments.where((part) => part.isNotEmpty);
  return service == null
      ? endpoint.replace(pathSegments: [...base, bucket])
      : endpoint.replace(
          host: '$bucket.s3.$service.aliyuncs.com',
          pathSegments: base.isEmpty ? [''] : base,
        );
}

Uri s3Url(
  Uri bucket,
  List<String> path, [
  Map<String, String> query = const {},
]) {
  final segments = [...bucket.pathSegments.where((p) => p.isNotEmpty), ...path];
  final encodedPath = '/${segments.map(_encode).join('/')}';
  final canonicalQuery = _query(query);
  return Uri.parse(
    '${bucket.origin}$encodedPath${canonicalQuery.isEmpty ? '' : '?$canonicalQuery'}',
  );
}

String _encode(String value) => Uri.encodeComponent(value).replaceAllMapped(
  RegExp(r"[!'()*]"),
  (match) => '%${match[0]!.codeUnitAt(0).toRadixString(16).toUpperCase()}',
);

String _query(Map<String, String> values) {
  final pairs = [
    for (final entry in values.entries)
      '${_encode(entry.key)}=${_encode(entry.value)}',
  ]..sort();
  return pairs.join('&');
}

Map<String, String> s3ReadHeaders(CloudSource source, Uri url, DateTime now) =>
    s3Headers(source, url, now, method: 'GET', payload: const []);

Map<String, String> s3Headers(
  CloudSource source,
  Uri url,
  DateTime now, {
  required String method,
  required List<int> payload,
  bool createOnly = false,
}) {
  final utc = now.toUtc().toIso8601String();
  final date = utc.substring(0, 10).replaceAll('-', '');
  final stamp = '${date}T${utc.substring(11, 19).replaceAll(':', '')}Z';
  final payloadHash = sha256.convert(payload).toString();
  final headers = {
    'host': url.authority,
    // OSS rejects conditional PutObject (0017-00000245). Decide before signing
    // so the wire headers and SignedHeaders agree, including on retries.
    if (createOnly && _ossService(url.host, source.bucket) == null)
      'if-none-match': '*',
    'x-amz-content-sha256': payloadHash,
    'x-amz-date': stamp,
    if (source.sessionToken.isNotEmpty)
      'x-amz-security-token': source.sessionToken,
  };
  final names = headers.keys.join(';');
  final canonicalHeaders = headers.entries
      .map((e) => '${e.key}:${e.value.trim()}\n')
      .join();
  final request =
      '$method\n${url.path}\n${url.query}\n$canonicalHeaders\n$names\n$payloadHash';
  final region = source.region.isEmpty ? 'auto' : source.region;
  final scope = '$date/$region/s3/aws4_request';
  final toSign =
      'AWS4-HMAC-SHA256\n$stamp\n$scope\n${sha256.convert(utf8.encode(request))}';
  List<int> key = utf8.encode('AWS4${source.token}');
  for (final part in [date, region, 's3', 'aws4_request']) {
    key = Hmac(sha256, key).convert(utf8.encode(part)).bytes;
  }
  final signature = Hmac(sha256, key).convert(utf8.encode(toSign));
  return {
    ...headers,
    'authorization':
        'AWS4-HMAC-SHA256 Credential=${source.accessKey}/$scope, SignedHeaders=$names, Signature=$signature',
  };
}
