import 'dart:isolate';
import 'dart:typed_data';

import 'package:xml/xml.dart';

import 'http.dart';
import 'native_reader.dart';
import 'source.dart';
import 'storage.dart';

export 'native_reader.dart' show CloudPullFailure;
export 'source.dart';

typedef CloudRecord = Map<String, dynamic>;

/// Transport and v3 snapshot ownership do not depend on host or protocol models.
Future<T> pullCloudRecords<T>({
  required CloudSource source,
  required String password,
  required List<String> resourceKinds,
  required T Function(List<CloudRecord>) mapRecords,
}) => readCloudSnapshot(
  source,
  password,
  (reader) => mapRecords(reader.records(resourceKinds)),
);

Future<T> readCloudSnapshot<T>(
  CloudSource source,
  String password,
  T Function(SnapshotReader) read,
) => Isolate.run(() async {
  if (password.isEmpty) {
    throw CloudPullFailure.configuration;
  }
  final http = CloudHttp();
  try {
    final reader = SnapshotReader(password);
    try {
      await readLatestPublications(source, http, reader.add);
      return read(reader);
    } finally {
      reader.close();
    }
  } on CloudPullFailure {
    rethrow;
  } on TypeError {
    throw CloudPullFailure.invalid;
  } on FormatException {
    throw CloudPullFailure.invalid;
  } on XmlException {
    throw CloudPullFailure.invalid;
  } finally {
    http.close();
  }
});

Future<void> readLatestPublications(
  CloudSource source,
  CloudHttp http,
  void Function(String, Uint8List) accept,
) async {
  final latest = <String, (BigInt, CloudObject)>{};
  await for (final object in CloudStorage(source, http).publications()) {
    final id = publicationId(object.path);
    final sequence = id.sequence;
    final writer = id.writer;
    final previous = latest[writer];
    if (previous != null &&
        sequence == previous.$1 &&
        (object.path != previous.$2.path ||
            object.identity != previous.$2.identity)) {
      throw CloudPullFailure.invalid;
    }
    if (previous == null || sequence > previous.$1) {
      latest[writer] = (sequence, object);
    }
  }
  var downloaded = 0;
  for (final writer in latest.keys.toList()..sort()) {
    final object = latest[writer]!.$2;
    final bytes = await object.download();
    if (bytes.length > objectLimit) throw CloudPullFailure.invalid;
    downloaded += bytes.length;
    if (downloaded > 64 * 1024 * 1024) throw CloudPullFailure.memory;
    accept(object.path, bytes);
  }
}
