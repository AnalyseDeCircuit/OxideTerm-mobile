import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../ssh/connections.dart';
import '../workspace/session_info.dart';
import 'local_files.dart';

enum TransferState { queued, running, interrupted, failed, complete, cancelled }

class FileTransfer {
  FileTransfer({
    required this.sessionId,
    required this.connection,
    required this.remotePath,
    required this.name,
    this.local,
    this.expectedTarget,
    this.overwrite = false,
  }) : originalHostKey = connection.hostKey;
  final id = const Uuid().v4();
  final String sessionId, remotePath, name;
  final SshConnection connection;
  final LocalUpload? local;
  final SftpFileAttrs? expectedTarget;
  final bool overwrite;
  final String? originalHostKey;
  bool get upload => local != null;
  TransferState state = TransferState.queued;
  FileFailure? failure;
  int bytes = 0, total = 0;
  double bytesPerSecond = 0;
  SftpClient? _client;
  String? _remoteTemporary;
  Completer<void>? _settled;
  SftpFileAttrs? _source;
  DateTime? _localModified;
  bool _resume = false;
  int _startingBytes = 0;
  bool get canResume =>
      bytes > 0 &&
      _source != null &&
      (state == TransferState.interrupted || state == TransferState.failed);
  final _watch = Stopwatch();
  bool get active =>
      state == TransferState.queued || state == TransferState.running;
}

/// Owns file streams and transfer channels independently of directory pages.
class SftpTransfers extends ChangeNotifier {
  SftpTransfers({required this.connections, required this.localFiles}) {
    connections.addListener(_connectionChanged);
  }
  final SshConnections connections;
  final LocalFiles localFiles;
  final List<FileTransfer> _tasks = [];
  List<FileTransfer> get tasks => List.unmodifiable(_tasks);
  bool _running = false, _disposed = false;

  Future<SftpFileAttrs?> existing(SftpSession session, String path) async =>
      _stat(session.client!, path);

  Future<FileTransfer> upload(
    SftpSession session,
    LocalUpload source, {
    bool overwrite = false,
    bool keepBoth = false,
  }) async {
    var name = localFiles.safeName(p.basename(source.file.path));
    var path = p.posix.join(session.path, name);
    var target = await _stat(session.client!, path);
    if (keepBoth) {
      final base = p.posix.basenameWithoutExtension(name);
      final extension = p.posix.extension(name);
      for (var n = 1; target != null; n++) {
        name = '$base ($n)$extension';
        path = p.posix.join(session.path, name);
        target = await _stat(session.client!, path);
      }
    }
    if (target != null && (!overwrite || !target.isFile)) {
      throw FileFailure.conflict;
    }
    final task = FileTransfer(
      sessionId: session.id,
      connection: session.connection,
      remotePath: path,
      name: name,
      local: source,
      expectedTarget: target,
      overwrite: overwrite,
    );
    _add(task);
    return task;
  }

  FileTransfer download(SftpSession session, String path, String name) {
    final task = FileTransfer(
      sessionId: session.id,
      connection: session.connection,
      remotePath: path,
      name: localFiles.safeName(name),
    );
    _add(task);
    return task;
  }

  void _add(FileTransfer task) {
    _tasks.add(task);
    connections.retainTransfer(task.id, task.connection);
    _notify();
    unawaited(_pump());
  }

  void _connectionChanged() {
    for (final task in _tasks.where((t) => t.active)) {
      if (task.connection.status == ConnectionStatus.disconnected) {
        task.state = TransferState.interrupted;
        final client = task._client;
        if (client != null) unawaited(client.close().catchError((Object _) {}));
      }
    }
    _notify();
  }

  Future<void> _pump() async {
    if (_running || _disposed) return;
    _running = true;
    try {
      while (!_disposed) {
        final task = _tasks
            .where((t) => t.state == TransferState.queued)
            .firstOrNull;
        if (task == null) break;
        if (task.connection.status != ConnectionStatus.connected) {
          task.state = TransferState.interrupted;
          _notify();
          continue;
        }
        await _run(task);
      }
    } finally {
      _running = false;
    }
  }

  void _check(FileTransfer task) {
    if (_disposed || task.state != TransferState.running) {
      throw const _Stopped();
    }
  }

  void _progress(FileTransfer task, int bytes) {
    if (task.state != TransferState.running) return;
    task.bytes = bytes;
    task.bytesPerSecond =
        (bytes - task._startingBytes) *
        1000 /
        task._watch.elapsedMilliseconds.clamp(1, 1 << 50);
    // Progress callbacks can run once per packet; paint at most ten times a second.
    if (task._watch.elapsedMilliseconds - _lastPaint >= 100) {
      _lastPaint = task._watch.elapsedMilliseconds;
      _notify();
    }
  }

  int _lastPaint = 0;

  Future<void> _run(FileTransfer task) async {
    final settled = task._settled = Completer<void>();
    task.state = TransferState.running;
    task.failure = null;
    if (!task._resume) task.bytes = 0;
    task._startingBytes = task.bytes;
    task._watch
      ..reset()
      ..start();
    _lastPaint = 0;
    _notify();
    SftpClient? client;
    try {
      final pending = task.connection.client!.sftp();
      unawaited(
        pending.then((lateClient) {
          if (_disposed ||
              task.state != TransferState.running ||
              settled.isCompleted ||
              task._settled != settled) {
            unawaited(lateClient.close().catchError((Object _) {}));
          }
        }, onError: (Object _) {}),
      );
      client = await pending.timeout(const Duration(seconds: 20));
      task._client = client;
      _check(task);
      if (task.upload) {
        await _upload(task, client);
      } else {
        await _download(task, client);
      }
      _check(task);
      task.state = TransferState.complete;
      task.bytes = task.total;
      connections.releaseTransfer(task.id);
      if (task.local != null) await localFiles.removeUpload(task.local!);
      for (final session in connections.directories.where(
        (s) =>
            s.connection == task.connection &&
            s.path == p.posix.dirname(task.remotePath),
      )) {
        unawaited(connections.navigate(session, session.path));
      }
    } on _Stopped {
      // Cancel and disconnect already set the user-visible state.
    } catch (error) {
      if (task.state == TransferState.running) {
        task.state = task.connection.status == ConnectionStatus.connected
            ? TransferState.failed
            : TransferState.interrupted;
        task.failure = error is FileFailure ? error : fileFailure(error);
      }
    } finally {
      task._watch.stop();
      task._client = null;
      if (client != null) await client.close().catchError((Object _) {});
      settled.complete();
      _notify();
    }
  }

  Future<void> _download(FileTransfer task, SftpClient client) async {
    final remote = await client.open(task.remotePath);
    try {
      final attrs = await remote.stat();
      if (!attrs.isFile || attrs.size == null) throw FileFailure.unsupported;
      if (task._resume) {
        final previous = task._source!;
        if (attrs.size == null ||
            attrs.modifyTime == null ||
            attrs.size != previous.size ||
            attrs.modifyTime != previous.modifyTime ||
            await localFiles.partial(task.id).length() < task.bytes) {
          throw FileFailure.changed;
        }
        await _verifyBoundary(task, remote, localFiles.partial(task.id));
        final partial = await localFiles
            .partial(task.id)
            .open(mode: FileMode.append);
        try {
          await partial.truncate(task.bytes);
        } finally {
          await partial.close();
        }
      }
      task._source = attrs;
      task.total = attrs.size ?? 0;
      await localFiles.partial(task.id).parent.create(recursive: true);
      final sink = localFiles
          .partial(task.id)
          .openWrite(mode: task._resume ? FileMode.append : FileMode.write);
      try {
        await for (final bytes in remote.read(offset: task.bytes)) {
          _check(task);
          sink.add(bytes);
          // Backpressure keeps a large download bounded by disk throughput.
          await sink.flush();
          _progress(task, task.bytes + bytes.length);
        }
        await sink.flush();
      } finally {
        await sink.close();
      }
      _check(task);
      final after = await remote.stat();
      if (attrs.size != after.size ||
          attrs.modifyTime != after.modifyTime ||
          task.bytes != after.size) {
        throw FileFailure.changed;
      }
      await localFiles.complete(task.id, task.name, task.connection.host.name);
    } finally {
      await remote.close().catchError((Object _) {});
    }
  }

  Future<void> _upload(FileTransfer task, SftpClient client) async {
    final handshake = await client.handshake;
    if (task.overwrite &&
        handshake.extensions['posix-rename@openssh.com'] != '1') {
      throw FileFailure.unsupported;
    }
    final localStat = await task.local!.file.stat();
    if (task._resume &&
        (localStat.size != task.total ||
            localStat.modified != task._localModified)) {
      throw FileFailure.changed;
    }
    task.total = localStat.size;
    task._localModified = localStat.modified;
    final temporary = task._remoteTemporary ??= p.posix.join(
      p.posix.dirname(task.remotePath),
      '.oxideterm-${task.id}.part',
    );
    final remote = await client.open(
      temporary,
      mode: task._resume
          ? SftpFileOpenMode.write | SftpFileOpenMode.read
          : SftpFileOpenMode.write |
                SftpFileOpenMode.create |
                SftpFileOpenMode.truncate,
    );
    try {
      if (task._resume) {
        if (((await remote.stat()).size ?? 0) < task.bytes) {
          throw FileFailure.changed;
        }
        await _verifyBoundary(task, remote, task.local!.file);
        // A disconnect can leave unacknowledged writes beyond the last complete block.
        await remote.setStat(SftpFileAttrs(size: task.bytes));
      }
      task._source = SftpFileAttrs(size: task.total);
      final source = await task.local!.file.open();
      try {
        await source.setPosition(task.bytes);
        while (true) {
          _check(task);
          final block = await source.read(1024 * 1024);
          if (block.isEmpty) break;
          // Each block is fully acknowledged before advancing the resumable offset.
          await remote.writeBytes(block, offset: task.bytes);
          _progress(task, task.bytes + block.length);
        }
      } finally {
        await source.close();
      }
      _check(task);
      if ((await remote.stat()).size != task.total) throw FileFailure.changed;
    } finally {
      await remote.close().catchError((Object _) {});
    }
    _check(task);
    final target = await _stat(client, task.remotePath);
    final expected = task.expectedTarget;
    if (expected == null
        ? target != null
        : target == null ||
              target.size != expected.size ||
              target.modifyTime != expected.modifyTime ||
              !target.isFile) {
      throw FileFailure.conflict;
    }
    await client.rename(temporary, task.remotePath);
    task._remoteTemporary = null;
  }

  Future<FilePreview> preview(SftpSession session, String path) async {
    final remote = await session.client!.open(path);
    try {
      final attrs = await remote.stat();
      if (!attrs.isFile) throw FileFailure.unsupported;
      return FilePreview.decode(
        await remote.readBytes(
          length: (attrs.size ?? FilePreview.limit + 1).clamp(
            0,
            FilePreview.limit + 1,
          ),
        ),
      );
    } finally {
      await remote.close().catchError((Object _) {});
    }
  }

  Future<void> _verifyBoundary(
    FileTransfer task,
    SftpFile remote,
    File local,
  ) async {
    final source = await local.open();
    try {
      for (final offset in {0, (task.bytes - 64 * 1024).clamp(0, task.bytes)}) {
        _check(task);
        final length = (task.bytes - offset).clamp(0, 64 * 1024);
        await source.setPosition(offset);
        final expected = await source.read(length);
        final actual = await remote.readBytes(offset: offset, length: length);
        if (!listEquals(expected, actual)) throw FileFailure.changed;
      }
    } finally {
      await source.close();
    }
  }

  Future<void> resume(FileTransfer task) async {
    if (!task.canResume ||
        task.connection.status != ConnectionStatus.connected) {
      return;
    }
    await task._settled?.future;
    if (_disposed || !_tasks.contains(task) || task.active) return;
    if (task.originalHostKey == null ||
        task.connection.hostKey != task.originalHostKey) {
      task.failure = FileFailure.changed;
      _notify();
      return;
    }
    task._resume = true;
    task.state = TransferState.queued;
    _notify();
    unawaited(_pump());
  }

  Future<void> cancel(FileTransfer task) async {
    if (task.state == TransferState.cancelled) return;
    final running = task.state == TransferState.running;
    task.state = TransferState.cancelled;
    final client = task._client;
    if (client != null) await client.close().catchError((Object _) {});
    if (running) await task._settled?.future;
    // Only this task's unique temporary file may be removed, never the target.
    if (task._remoteTemporary != null &&
        task.connection.status == ConnectionStatus.connected) {
      SftpClient? cleanup;
      try {
        cleanup = await task.connection.client!.sftp();
        if (await _stat(cleanup, task._remoteTemporary!) != null) {
          await cleanup.remove(task._remoteTemporary!);
        }
        task._remoteTemporary = null;
      } catch (error) {
        task.state = TransferState.failed;
        task.failure = fileFailure(error);
        _notify();
        return;
      } finally {
        if (cleanup != null) await cleanup.close().catchError((Object _) {});
      }
    }
    try {
      await _removeLocal(task);
    } catch (error) {
      task.state = TransferState.failed;
      task.failure = fileFailure(error);
      _notify();
      return;
    }
    _tasks.remove(task);
    connections.releaseTransfer(task.id);
    _notify();
  }

  Future<void> _removeLocal(FileTransfer task) async {
    if (task.upload) {
      await localFiles.removeUpload(task.local!);
    } else if (task.state != TransferState.complete) {
      final directory = localFiles.partial(task.id).parent;
      // Completed staging is independently owned and is never a cancel side effect.
      if (await localFiles.partial(task.id).exists()) {
        await directory.delete(recursive: true);
      }
    }
  }

  void restart(FileTransfer task) {
    if (task.active ||
        task.state == TransferState.complete ||
        task.connection.status != ConnectionStatus.connected) {
      return;
    }
    task.state = TransferState.queued;
    task._resume = false;
    _notify();
    unawaited(_pump());
  }

  Future<SftpFileAttrs?> _stat(SftpClient client, String path) async {
    try {
      return await client.stat(path, followLink: false);
    } on SftpStatusError catch (error) {
      if (error.code == SftpStatusCode.noSuchFile) return null;
      rethrow;
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    connections.removeListener(_connectionChanged);
    for (final task in _tasks) {
      if (task.active) task.state = TransferState.interrupted;
      final client = task._client;
      if (client != null) unawaited(client.close().catchError((Object _) {}));
    }
    super.dispose();
  }
}

class _Stopped implements Exception {
  const _Stopped();
}
