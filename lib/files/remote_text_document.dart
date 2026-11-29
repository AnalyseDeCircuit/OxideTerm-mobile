import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

/// Maximum remote file size supported for in-app text preview and editing (4 MiB).
const int maxRemoteTextBytes = 4 * 1024 * 1024;

enum RemoteLineEnding {
  lf,
  crlf;

  String get label => this == crlf ? 'CRLF' : 'LF';
}

enum RemoteTextErrorKind {
  tooLarge,
  binary,
  encoding,
  conflict,
  permission,
  missing,
  network,
  io,
}

class RemoteTextException implements Exception {
  const RemoteTextException(this.kind, {this.fileSize, this.maxSize});
  final RemoteTextErrorKind kind;
  final int? fileSize;
  final int? maxSize;

  @override
  String toString() => 'RemoteTextException($kind)';
}

class RemoteFileVersion {
  const RemoteFileVersion({this.size, this.modifyTime});
  final int? size;
  final int? modifyTime;

  bool matches(RemoteFileVersion other) =>
      size == other.size && modifyTime == other.modifyTime;

  @override
  bool operator ==(Object other) =>
      other is RemoteFileVersion && matches(other);

  @override
  int get hashCode => Object.hash(size, modifyTime);
}

class RemoteTextDocument {
  const RemoteTextDocument({
    required this.path,
    required this.text,
    required this.lineEnding,
    required this.version,
    this.hasBom = false,
  });

  final String path;
  final String text;
  final RemoteLineEnding lineEnding;
  final RemoteFileVersion version;
  final bool hasBom;

  RemoteTextDocument copyWith({String? text, RemoteFileVersion? version}) =>
      RemoteTextDocument(
        path: path,
        text: text ?? this.text,
        lineEnding: lineEnding,
        version: version ?? this.version,
        hasBom: hasBom,
      );
}

class RemoteTextSaveResult {
  const RemoteTextSaveResult({
    required this.version,
    required this.atomicWrite,
  });

  final RemoteFileVersion version;
  final bool atomicWrite;
}

abstract interface class RemoteTextBackend {
  Future<RemoteFileVersion> stat(String path);
  Future<Uint8List> readBytes(String path, int maxBytes);
  Future<void> writeTempAndRename(
    String tempPath,
    String targetPath,
    Uint8List bytes,
  );
  Future<void> writeDirect(String path, Uint8List bytes);
  Future<void> removeBestEffort(String path);
}

class SftpRemoteTextBackend implements RemoteTextBackend {
  const SftpRemoteTextBackend(this.client);
  final SftpClient client;

  static const _timeout = Duration(seconds: 25);

  @override
  Future<RemoteFileVersion> stat(String path) async {
    try {
      final attrs = await client.stat(path).timeout(_timeout);
      return RemoteFileVersion(size: attrs.size, modifyTime: attrs.modifyTime);
    } catch (error) {
      throw _classifyError(error);
    }
  }

  @override
  Future<Uint8List> readBytes(String path, int maxBytes) async {
    SftpFile? file;
    try {
      file = await client.open(path).timeout(_timeout);
      final builder = BytesBuilder(copy: false);
      await for (final chunk in file.read().timeout(_timeout)) {
        builder.add(chunk);
        if (builder.length > maxBytes) {
          break;
        }
      }
      return builder.takeBytes();
    } catch (error) {
      throw _classifyError(error);
    } finally {
      await file?.close().catchError((Object _) {});
    }
  }

  @override
  Future<void> writeTempAndRename(
    String tempPath,
    String targetPath,
    Uint8List bytes,
  ) async {
    SftpFile? file;
    try {
      file = await client
          .open(
            tempPath,
            mode:
                SftpFileOpenMode.create |
                SftpFileOpenMode.truncate |
                SftpFileOpenMode.write,
          )
          .timeout(_timeout);
      await file.writeBytes(bytes).timeout(_timeout);
      await file.close().timeout(_timeout);
      file = null;
      await client.rename(tempPath, targetPath).timeout(_timeout);
    } catch (error) {
      await file?.close().catchError((Object _) {});
      throw _classifyError(error);
    }
  }

  @override
  Future<void> writeDirect(String path, Uint8List bytes) async {
    SftpFile? file;
    try {
      file = await client
          .open(
            path,
            mode:
                SftpFileOpenMode.create |
                SftpFileOpenMode.truncate |
                SftpFileOpenMode.write,
          )
          .timeout(_timeout);
      await file.writeBytes(bytes).timeout(_timeout);
      await file.close().timeout(_timeout);
      file = null;
    } catch (error) {
      await file?.close().catchError((Object _) {});
      throw _classifyError(error);
    }
  }

  @override
  Future<void> removeBestEffort(String path) async {
    try {
      await client.remove(path).timeout(const Duration(seconds: 5));
    } catch (_) {
      // Ignore cleanup failure for best-effort temp files.
    }
  }

  static RemoteTextException _classifyError(Object error) {
    if (error is RemoteTextException) return error;
    if (error is TimeoutException || error is SSHSocketError) {
      return const RemoteTextException(RemoteTextErrorKind.network);
    }
    if (error is SftpStatusError) {
      return switch (error.code) {
        SftpStatusCode.permissionDenied => const RemoteTextException(
          RemoteTextErrorKind.permission,
        ),
        SftpStatusCode.noSuchFile => const RemoteTextException(
          RemoteTextErrorKind.missing,
        ),
        _ => const RemoteTextException(RemoteTextErrorKind.io),
      };
    }
    return const RemoteTextException(RemoteTextErrorKind.io);
  }
}

/// Loads and saves remote UTF-8 text documents with conflict & line-ending safety.
class RemoteTextService {
  const RemoteTextService(this.backend, {this.maxBytes = maxRemoteTextBytes});

  final RemoteTextBackend backend;
  final int maxBytes;

  Future<RemoteTextDocument> load(String path) async {
    final version = await backend.stat(path);
    if (version.size != null && version.size! > maxBytes) {
      throw RemoteTextException(
        RemoteTextErrorKind.tooLarge,
        fileSize: version.size,
        maxSize: maxBytes,
      );
    }
    final bytes = await backend.readBytes(path, maxBytes);
    if (bytes.length > maxBytes) {
      throw RemoteTextException(
        RemoteTextErrorKind.tooLarge,
        fileSize: bytes.length,
        maxSize: maxBytes,
      );
    }
    if (_looksBinary(bytes)) {
      throw const RemoteTextException(RemoteTextErrorKind.binary);
    }
    final hasBom =
        bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF;
    String decoded;
    try {
      decoded = utf8.decode(bytes, allowMalformed: false);
    } on FormatException {
      throw const RemoteTextException(RemoteTextErrorKind.encoding);
    }
    if (decoded.startsWith('\uFEFF')) {
      decoded = decoded.substring(1);
    }
    final lineEnding = decoded.contains('\r\n')
        ? RemoteLineEnding.crlf
        : RemoteLineEnding.lf;
    final normalized = decoded.replaceAll('\r\n', '\n');
    return RemoteTextDocument(
      path: path,
      text: normalized,
      lineEnding: lineEnding,
      version: version,
      hasBom: hasBom,
    );
  }

  Future<RemoteTextSaveResult> save(
    RemoteTextDocument document,
    String nextText, {
    bool forceOverwrite = false,
  }) async {
    if (!forceOverwrite) {
      final current = await backend.stat(document.path);
      if (!current.matches(document.version)) {
        throw const RemoteTextException(RemoteTextErrorKind.conflict);
      }
    }
    final restored = document.lineEnding == RemoteLineEnding.crlf
        ? nextText.replaceAll('\r\n', '\n').replaceAll('\n', '\r\n')
        : nextText.replaceAll('\r\n', '\n');
    final encoded = Uint8List.fromList(
      utf8.encode(document.hasBom ? '\uFEFF$restored' : restored),
    );
    final dir = p.posix.dirname(document.path);
    final tempPath = p.posix.join(dir, '.oxideterm-edit-${const Uuid().v4()}');
    var atomicWrite = true;
    try {
      await backend.writeTempAndRename(tempPath, document.path, encoded);
    } on RemoteTextException catch (e) {
      await backend.removeBestEffort(tempPath);
      if (e.kind == RemoteTextErrorKind.network) rethrow;
      atomicWrite = false;
      await backend.writeDirect(document.path, encoded);
    }
    final updatedVersion = await backend.stat(document.path);
    return RemoteTextSaveResult(
      version: updatedVersion,
      atomicWrite: atomicWrite,
    );
  }

  static bool _looksBinary(Uint8List bytes) {
    final sampleLen = bytes.length < 8192 ? bytes.length : 8192;
    for (var i = 0; i < sampleLen; i++) {
      if (bytes[i] == 0) return true;
    }
    return false;
  }
}
