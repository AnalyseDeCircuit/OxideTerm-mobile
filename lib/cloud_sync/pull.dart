import 'dart:isolate';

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
}) => Isolate.run(
  () async => mapRecords(await _pull(source, password, resourceKinds)),
);

Future<List<CloudRecord>> _pull(
  CloudSource source,
  String password,
  List<String> kinds,
) async {
  if (password.isEmpty) {
    throw CloudPullFailure.configuration;
  }
  final http = CloudHttp();
  try {
    final latest = <String, (BigInt, CloudObject)>{};
    await for (final object in CloudStorage(source, http).publications()) {
      final id = _publication.firstMatch(object.path);
      if (id == null || id.group(1) == '00000000-0000-0000-0000-000000000000') {
        throw CloudPullFailure.invalid;
      }
      final sequence = BigInt.parse(id.group(2)!);
      if (sequence > _maxSequence) throw CloudPullFailure.invalid;
      final writer = id.group(1)!;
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
    if (latest.isEmpty) return [];
    final reader = SnapshotReader(password);
    try {
      var downloaded = 0;
      for (final writer in latest.keys.toList()..sort()) {
        final object = latest[writer]!.$2;
        final bytes = await object.download();
        if (bytes.length > objectLimit) throw CloudPullFailure.invalid;
        downloaded += bytes.length;
        if (downloaded > 64 * 1024 * 1024) throw CloudPullFailure.memory;
        reader.add(object.path, bytes);
      }
      return reader.records(kinds);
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
}

final _publication = RegExp(
  r'^sync-v3/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})/([1-9][0-9]{0,19})-[0-9a-f]{64}\.oxide$',
);
final _maxSequence = (BigInt.one << 64) - BigInt.one;
