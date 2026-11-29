import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

class StagedFile {
  const StagedFile({
    required this.id,
    required this.file,
    required this.name,
    required this.source,
    required this.created,
    required this.size,
  });
  final String id, name, source;
  final File file;
  final DateTime created;
  final int size;
}

class LocalUpload {
  const LocalUpload._(this.file);
  final File file;
}

class FilePreview {
  const FilePreview(
    this.content, {
    this.binary = false,
    this.truncated = false,
  });
  final String content;
  final bool binary, truncated;
  static const limit = 64 * 1024;

  static FilePreview decode(List<int> bytes) {
    final truncated = bytes.length > limit;
    final body = bytes.take(limit).toList();
    if (body.any((b) => b == 0 || (b < 9) || (b > 13 && b < 32))) {
      return const FilePreview('', binary: true);
    }
    // A bounded UTF-8 read may end inside the final character.
    for (var trim = 0; trim <= (truncated ? 3 : 0); trim++) {
      try {
        return FilePreview(
          utf8.decode(body.sublist(0, body.length - trim)),
          truncated: truncated,
        );
      } on FormatException {
        continue;
      }
    }
    return const FilePreview('', binary: true);
  }
}

/// Completed downloads live in application support, not a purgeable cache.
class LocalFiles extends ChangeNotifier {
  LocalFiles(this.root, {required this.scratch});
  final Directory root, scratch;
  final List<StagedFile> _files = [];
  List<StagedFile> get files => List.unmodifiable(_files);
  bool _disposed = false;

  String safeName(String name) {
    final value = p.posix
        .basename(name)
        .replaceAll(RegExp(r'[\\\x00-\x1f]'), '_');
    if (value.isEmpty || value == '.' || value == '..') {
      throw const FormatException('Invalid filename');
    }
    return value;
  }

  Directory downloadDirectory(String id) =>
      Directory(p.join(root.path, 'downloads', id));
  File partial(String id, {bool durable = false}) => File(
    p.join(
      (durable ? root : scratch).path,
      durable ? 'incomplete' : 'downloads',
      id,
      'partial',
    ),
  );

  Future<void> load() async {
    final directory = Directory(p.join(root.path, 'downloads'));
    await directory.create(recursive: true);
    final loaded = <StagedFile>[];
    await for (final entry in directory.list()) {
      if (entry is! Directory) continue;
      final metadata = File(p.join(entry.path, 'metadata.json'));
      if (!await metadata.exists()) continue; // Incomplete transfer.
      final json =
          jsonDecode(await metadata.readAsString()) as Map<String, dynamic>;
      final name = safeName(json['name'] as String);
      final file = File(p.join(entry.path, 'payload', name));
      if (!await file.exists()) continue;
      loaded.add(
        StagedFile(
          id: p.basename(entry.path),
          file: file,
          name: name,
          source: json['source'] as String,
          created: DateTime.parse(json['created'] as String),
          size: await file.length(),
        ),
      );
    }
    loaded.sort((a, b) => b.created.compareTo(a.created));
    if (_disposed) return;
    _files
      ..clear()
      ..addAll(loaded);
    notifyListeners();
  }

  Future<StagedFile> complete(
    String id,
    String name,
    String source, {
    bool durable = false,
  }) async {
    name = safeName(name);
    final directory = downloadDirectory(id);
    final payload = Directory(p.join(directory.path, 'payload'));
    await payload.create(recursive: true);
    final created = DateTime.now();
    final metadata = File(p.join(directory.path, 'metadata.new'));
    await metadata.writeAsString(
      jsonEncode({
        'name': name,
        'source': source,
        'created': created.toIso8601String(),
      }),
      flush: true,
    );
    await metadata.rename(p.join(directory.path, 'metadata.json'));
    // A staged download becomes visible only when both metadata and payload exist.
    final partialFile = partial(id, durable: durable);
    final file = await partialFile.rename(p.join(payload.path, name));
    if (durable) await partialFile.parent.delete();
    final result = StagedFile(
      id: id,
      file: file,
      name: name,
      source: source,
      created: created,
      size: await file.length(),
    );
    if (!_disposed) {
      _files.insert(0, result);
      notifyListeners();
    }
    return result;
  }

  Future<LocalUpload> importUpload(XFile source) async {
    final directory = Directory(
      p.join(root.path, 'uploads', const Uuid().v4()),
    );
    await directory.create(recursive: true);
    final file = File(p.join(directory.path, safeName(source.name)));
    final sink = file.openWrite();
    try {
      await sink.addStream(source.openRead());
      await sink.flush();
    } catch (_) {
      await directory.delete(recursive: true);
      rethrow;
    } finally {
      await sink.close();
    }
    return LocalUpload._(file);
  }

  LocalUpload restoreUpload(String id, String name) {
    if (!Uuid.isValidUUID(fromString: id) || safeName(name) != name) {
      throw const FormatException('Invalid upload reference');
    }
    return LocalUpload._(File(p.join(root.path, 'uploads', id, name)));
  }

  Future<void> removeUpload(LocalUpload upload) async {
    if (await upload.file.parent.exists()) {
      await upload.file.parent.delete(recursive: true);
    }
  }

  Future<FilePreview> preview(StagedFile file) async {
    final bytes = <int>[];
    await for (final chunk in file.file.openRead(0, FilePreview.limit + 1)) {
      bytes.addAll(chunk);
    }
    return FilePreview.decode(bytes);
  }

  Future<void> remove(StagedFile file) async {
    await downloadDirectory(file.id).delete(recursive: true);
    _files.removeWhere((f) => f.id == file.id);
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
