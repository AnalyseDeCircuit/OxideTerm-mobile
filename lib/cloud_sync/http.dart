import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'native_reader.dart';

const objectLimit = 10 * 1024 * 1024;

typedef CloudResponse = ({int status, Uint8List bytes, String? location});

abstract interface class CloudTransport {
  Future<CloudResponse> request(
    Uri url, {
    String method = 'GET',
    Map<String, String> headers = const {},
    Map<String, Object>? json,
    Uint8List? body,
    Set<int> accept = const {200},
    Set<int> unsupported = const {},
    int limit = objectLimit,
  });
}

class CloudHttp implements CloudTransport {
  final _client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  final _clock = Stopwatch()..start();

  void close() => _client.close(force: true);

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
    final remaining = const Duration(minutes: 2) - _clock.elapsed;
    if (remaining <= Duration.zero) throw CloudPullFailure.network;
    const perRequest = Duration(seconds: 25);
    final timeout = remaining < perRequest ? remaining : perRequest;
    try {
      return await _request(
        url,
        method,
        headers,
        json,
        body,
        accept,
        unsupported,
        limit,
      ).timeout(timeout);
    } on CloudPullFailure {
      rethrow;
    } on Exception {
      throw CloudPullFailure.network;
    }
  }

  Future<CloudResponse> _request(
    Uri url,
    String method,
    Map<String, String> headers,
    Map<String, Object>? json,
    Uint8List? body,
    Set<int> accept,
    Set<int> unsupported,
    int limit,
  ) async {
    final request = await _client.openUrl(method, url);
    request.followRedirects = false;
    headers.forEach(request.headers.set);
    if (body != null && json != null) {
      throw ArgumentError('Ambiguous request body');
    }
    if (body != null) {
      request.contentLength = body.length;
      request.add(body);
    } else if (json != null) {
      request.headers.contentType = ContentType.json;
      request.add(utf8.encode(jsonEncode(json)));
    }
    final response = await request.close();
    final status = response.statusCode;
    final failure = switch (status) {
      401 || 403 => CloudPullFailure.authorization,
      _ when accept.contains(status) => null,
      405 || 501 => CloudPullFailure.unsupportedOperation,
      _ when unsupported.contains(status) => CloudPullFailure.protocol,
      _ => CloudPullFailure.server,
    };
    if (failure != null) {
      await response.listen(null).cancel();
      throw failure;
    }
    // No need to consume or retain an untrusted redirect or not-found body.
    if ((status >= 300 && status < 400) || status == 404) {
      final subscription = response.listen(null);
      await subscription.cancel();
      return (
        status: status,
        bytes: Uint8List(0),
        location: response.headers.value(HttpHeaders.locationHeader),
      );
    }
    if (response.contentLength > limit) throw CloudPullFailure.invalid;
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response) {
      if (bytes.length + chunk.length > limit) throw CloudPullFailure.invalid;
      bytes.add(chunk);
    }
    return (status: status, bytes: bytes.takeBytes(), location: null);
  }
}
