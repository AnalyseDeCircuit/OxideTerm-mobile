import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:path/path.dart' as p;

import '../ssh/connections.dart' show FileFailure;

/// Maximum remote image size loaded into memory for read-only preview (8 MiB).
const int maxRemoteImageBytes = 8 * 1024 * 1024;

const _imageExtensions = {'.png', '.jpg', '.jpeg', '.webp', '.gif', '.bmp'};

bool isPreviewableImageName(String name) =>
    _imageExtensions.contains(p.posix.extension(name).toLowerCase());

/// Minimal directory entry descriptor returned by [RemoteFileOpsBackend.listDir].
class RemoteDirItem {
  const RemoteDirItem({
    required this.name,
    required this.isDirectory,
    required this.isSymbolicLink,
  });

  final String name;
  final bool isDirectory;
  final bool isSymbolicLink;
}

/// Abstract SFTP backend for remote file management and image preview.
abstract class RemoteFileOpsBackend {
  Future<void> mkdir(String path);
  Future<void> createEmptyFile(String path);
  Future<void> rename(String oldPath, String newPath);
  Future<void> removeFile(String path);
  Future<void> removeDir(String path);
  Future<List<RemoteDirItem>> listDir(String path);
  Future<void> chmod(String path, int mode);
  Future<Uint8List> readBytes(String path, int maxBytes);
}

class SftpRemoteFileOpsBackend implements RemoteFileOpsBackend {
  SftpRemoteFileOpsBackend(this._client);

  final SftpClient _client;

  @override
  Future<void> mkdir(String path) => _client.mkdir(path);

  @override
  Future<void> createEmptyFile(String path) async {
    final file = await _client.open(
      path,
      mode:
          SftpFileOpenMode.create |
          SftpFileOpenMode.exclusive |
          SftpFileOpenMode.write,
    );
    await file.close();
  }

  @override
  Future<void> rename(String oldPath, String newPath) =>
      _client.rename(oldPath, newPath);

  @override
  Future<void> removeFile(String path) => _client.remove(path);

  @override
  Future<void> removeDir(String path) => _client.rmdir(path);

  @override
  Future<List<RemoteDirItem>> listDir(String path) async {
    final items = await _client.listdir(path);
    return items
        .where((e) => e.filename != '.' && e.filename != '..')
        .map(
          (e) => RemoteDirItem(
            name: e.filename,
            isDirectory: e.attr.isDirectory,
            isSymbolicLink: e.attr.isSymbolicLink,
          ),
        )
        .toList();
  }

  @override
  Future<void> chmod(String path, int mode) =>
      _client.setStat(path, SftpFileAttrs(mode: SftpFileMode.value(mode)));

  @override
  Future<Uint8List> readBytes(String path, int maxBytes) async {
    final file = await _client.open(path);
    try {
      final builder = BytesBuilder(copy: false);
      await for (final chunk in file.read()) {
        if (builder.length + chunk.length > maxBytes) {
          throw FileFailure.unsupported;
        }
        builder.add(chunk);
      }
      return builder.takeBytes();
    } finally {
      await file.close();
    }
  }
}

/// Validates and executes SFTP file management actions.
class RemoteFileOpsService {
  const RemoteFileOpsService(this._backend);

  final RemoteFileOpsBackend _backend;

  static bool isValidEntryName(String raw) {
    final name = raw.trim();
    if (name.isEmpty || name == '.' || name == '..') return false;
    if (name.contains('/') || name.contains('\u0000')) return false;
    return true;
  }

  /// Parses a 3- or 4-digit POSIX octal mode (e.g. `644`, `0755`, `1777`).
  static int? parseOctalMode(String raw) {
    final trimmed = raw.trim();
    if (!RegExp(r'^[0-7]{3,4}$').hasMatch(trimmed)) return null;
    final value = int.parse(trimmed, radix: 8);
    if (value < 0 || value > 0xFFF) return null;
    return value;
  }

  static String formatOctalMode(int mode) =>
      (mode & 0xFFF).toRadixString(8).padLeft(4, '0');

  Future<String> createDirectory(String parentPath, String rawName) async {
    if (!isValidEntryName(rawName)) throw FileFailure.unsupported;
    final target = p.posix.join(parentPath, rawName.trim());
    await _backend.mkdir(target);
    return target;
  }

  Future<String> createEmptyFile(String parentPath, String rawName) async {
    if (!isValidEntryName(rawName)) throw FileFailure.unsupported;
    final target = p.posix.join(parentPath, rawName.trim());
    await _backend.createEmptyFile(target);
    return target;
  }

  Future<String> renameEntry(
    String parentPath,
    String oldName,
    String rawNewName,
  ) async {
    if (!isValidEntryName(rawNewName)) throw FileFailure.unsupported;
    final newName = rawNewName.trim();
    final oldPath = p.posix.join(parentPath, oldName);
    final newPath = p.posix.join(parentPath, newName);
    if (oldPath == newPath) return newPath;
    await _backend.rename(oldPath, newPath);
    return newPath;
  }

  /// Deletes a file, symlink, or directory (recursively without following symlinks).
  Future<void> deleteEntry(
    String path, {
    required bool isDirectory,
    bool isSymbolicLink = false,
  }) async {
    if (!isDirectory || isSymbolicLink) {
      await _backend.removeFile(path);
      return;
    }
    final children = await _backend.listDir(path);
    for (final child in children) {
      if (child.name == '.' || child.name == '..') continue;
      final childPath = p.posix.join(path, child.name);
      await deleteEntry(
        childPath,
        isDirectory: child.isDirectory,
        isSymbolicLink: child.isSymbolicLink,
      );
    }
    await _backend.removeDir(path);
  }

  Future<void> chmod(String path, int mode) async {
    if (mode < 0 || mode > 0xFFF) throw FileFailure.unsupported;
    await _backend.chmod(path, mode);
  }

  Future<Uint8List> readImageBytes(
    String path, {
    int maxBytes = maxRemoteImageBytes,
  }) async {
    final data = await _backend.readBytes(path, maxBytes);
    if (data.length > maxBytes) throw FileFailure.unsupported;
    return data;
  }
}
