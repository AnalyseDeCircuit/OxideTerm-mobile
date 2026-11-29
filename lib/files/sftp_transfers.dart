import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../ssh/connections.dart';
import '../workspace/host_profile.dart';
import '../workspace/session_info.dart';
import 'local_files.dart';

enum TransferState { queued, running, interrupted, failed, complete, cancelled }

class UploadTarget {
  const UploadTarget._(
    this.path,
    this._transport,
    this.attributes,
    this._digest,
  );

  final String path;
  final SSHClient _transport;
  final SftpFileAttrs? attributes;
  final String? _digest;

  bool get canConfirm => attributes == null || _digest != null;
}

class FileTransfer {
  FileTransfer({
    required this.sessionId,
    required this.connection,
    required this.remotePath,
    required this.name,
    this.local,
    UploadTarget? approvedTarget,
  }) : id = const Uuid().v4(),
       _connectionId = connection.id,
       _host = connection.transferHost,
       _created = DateTime.now(),
       originalHostKey = connection.hostKey,
       _expectedTarget = approvedTarget?.attributes,
       _targetDigest = approvedTarget?._digest,
       _overwrite = approvedTarget?.attributes != null,
       restored = false,
       state = TransferState.queued;

  FileTransfer._restored(
    this._connectionId,
    this._host,
    this._created, {
    required this.id,
    required this.connection,
    required this.remotePath,
    required this.name,
    required this.originalHostKey,
    required this.local,
    required this._expectedTarget,
    required this._targetDigest,
    required this._overwrite,
  }) : sessionId = '',
       restored = true,
       state = TransferState.interrupted;

  final String id, _connectionId;
  final HostProfile _host;
  final DateTime _created;
  final bool restored;
  final String sessionId, remotePath, name;
  final SshConnection connection;
  final LocalUpload? local;
  SftpFileAttrs? _expectedTarget;
  String? _targetDigest;
  bool _overwrite;
  final String? originalHostKey;
  bool get upload => local != null;
  TransferState state;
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
  int _savedBytes = 0;
  bool get needsConfirmation =>
      upload &&
      (state == TransferState.interrupted || state == TransferState.failed) &&
      (failure == FileFailure.conflict ||
          (_overwrite && _targetDigest == null));
  bool get canResume => !needsConfirmation && _hasOffset;
  bool get _hasOffset =>
      bytes > 0 &&
      _source != null &&
      (state == TransferState.interrupted || state == TransferState.failed);
  final _watch = Stopwatch();
  bool get active =>
      state == TransferState.queued || state == TransferState.running;

  bool belongsTo(SftpSession session) =>
      session.id == sessionId ||
      (restored &&
          connection == session.connection &&
          p.posix.dirname(remotePath) == session.path);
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
  bool restoreFailed = false;
  Directory get _journal => Directory(p.join(localFiles.root.path, 'sftp'));
  File _record(String id) => File(p.join(_journal.path, '$id.json'));
  File _partial(FileTransfer task) =>
      localFiles.partial(task.id, durable: true);
  String _temporary(FileTransfer task) => p.posix.join(
    p.posix.dirname(task.remotePath),
    '.oxideterm-${task.id}.part',
  );

  Future<void> load() async {
    if (!await _journal.exists()) return;
    final restored = <FileTransfer>[];
    final connectionsById = <String, SshConnection>{};
    await for (final entry in _journal.list(followLinks: false)) {
      if (_disposed) return;
      if (entry is! File || p.extension(entry.path) != '.json') continue;
      final id = p.basenameWithoutExtension(entry.path);
      if (!Uuid.isValidUUID(fromString: id)) continue;
      if (localFiles.files.any((file) => file.id == id)) {
        await entry.delete();
        continue;
      }
      try {
        final task = await _loadTask(entry, id, connectionsById);
        if (_disposed) return;
        connections.retainTransfer(task.id, task.connection);
        restored.add(task);
      } on FormatException {
        restoreFailed = true;
      } on TypeError {
        restoreFailed = true;
      } on ArgumentError {
        restoreFailed = true;
      } on FileSystemException {
        restoreFailed = true;
      }
    }
    _tasks.addAll(restored..sort((a, b) => a._created.compareTo(b._created)));
    _notify();
  }

  Future<FileTransfer> _loadTask(
    File entry,
    String id,
    Map<String, SshConnection> connectionsById,
  ) async {
    final data = jsonDecode(await entry.readAsString()) as Map<String, dynamic>;
    final path = data['path'] as String;
    final name = data['name'] as String;
    final bytes = data['bytes'] as int;
    final total = data['total'] as int;
    if (!p.posix.isAbsolute(path) ||
        localFiles.safeName(name) != name ||
        bytes < 0 ||
        bytes > total) {
      throw const FormatException('Invalid SFTP checkpoint');
    }
    final host = HostProfile.fromJson(data['host'] as Map<String, dynamic>);
    final connectionId = data['connection'] as String;
    final uploadId = data['upload'] as String?;
    final local = uploadId == null
        ? null
        : localFiles.restoreUpload(uploadId, data['uploadName'] as String);
    final target = data['target'] as Map<String, dynamic>?;
    final source = data['source'] as Map<String, dynamic>?;
    final modified = data['localModified'] as String?;
    final created = DateTime.parse(data['created'] as String);
    final task =
        FileTransfer._restored(
            connectionId,
            host,
            created,
            id: id,
            connection: connectionsById.putIfAbsent(
              connectionId,
              () => connections.restoreTransferConnection(host),
            ),
            remotePath: path,
            name: name,
            originalHostKey: data['hostKey'] as String?,
            local: local,
            expectedTarget: target == null ? null : _attributes(target),
            targetDigest: data['targetDigest'] as String?,
            overwrite: data['overwrite'] as bool,
          )
          ..bytes = bytes
          ..total = total
          .._savedBytes = bytes
          .._source = source == null ? null : _attributes(source)
          .._localModified = modified == null ? null : DateTime.parse(modified);
    if (data['targetConflict'] == true) task.failure = FileFailure.conflict;
    if (data['temporary'] == true) task._remoteTemporary = _temporary(task);
    if (local != null && !await local.file.exists()) {
      task.failure = FileFailure.missing;
    } else if (local == null && bytes > 0 && !await _partial(task).exists()) {
      task.failure = FileFailure.missing;
      task.bytes = 0;
    }
    return task;
  }

  static SftpFileAttrs _attributes(Map<String, dynamic> data) => SftpFileAttrs(
    size: data['size'] as int?,
    modifyTime: data['modified'] as int?,
  );

  Future<void> _save(FileTransfer task) async {
    Map<String, Object?>? attrs(SftpFileAttrs? value) => value == null
        ? null
        : {'size': value.size, 'modified': value.modifyTime};
    final bytes = task.bytes;
    final data = jsonEncode({
      'connection': task._connectionId,
      'host': task._host.toJson(),
      'created': task._created.toUtc().toIso8601String(),
      'hostKey': task.originalHostKey,
      'path': task.remotePath,
      'name': task.name,
      'upload': task.local == null
          ? null
          : p.basename(task.local!.file.parent.path),
      'uploadName': task.local == null
          ? null
          : p.basename(task.local!.file.path),
      'target': attrs(task._expectedTarget),
      'targetDigest': task._targetDigest,
      'targetConflict': task.needsConfirmation,
      'overwrite': task._overwrite,
      'source': attrs(task._source),
      'localModified': task._localModified?.toUtc().toIso8601String(),
      'temporary': task._remoteTemporary != null,
      'bytes': bytes,
      'total': task.total,
    });
    await _journal.create(recursive: true);
    final entry = _record(task.id);
    final writing = File('${entry.path}.new');
    await writing.writeAsString(data, flush: true);
    await writing.rename(entry.path);
    task._savedBytes = bytes;
  }

  Future<void> _forget(FileTransfer task) async {
    final entry = _record(task.id);
    if (await entry.exists()) await entry.delete();
  }

  Future<UploadTarget> inspectUploadTarget(
    SftpSession session,
    String path,
  ) async {
    final client = session.client;
    final transport = session.connection.client;
    if (client == null || transport == null) throw FileFailure.io;
    final absolute = p.posix.isAbsolute(path)
        ? path
        : await client.absolute(path);
    return _inspectTarget(client, absolute, transport);
  }

  Future<FileTransfer> upload(
    SftpSession session,
    LocalUpload source, {
    UploadTarget? approvedTarget,
    bool keepBoth = false,
  }) async {
    final client = session.client;
    final transport = session.connection.client;
    if (client == null || transport == null) throw FileFailure.io;
    final directory = p.posix.isAbsolute(session.path)
        ? session.path
        : await client.absolute(session.path);
    var name = localFiles.safeName(p.basename(source.file.path));
    var path = p.posix.join(directory, name);
    var target = await _stat(client, path);
    if (keepBoth) {
      final base = p.posix.basenameWithoutExtension(name);
      final extension = p.posix.extension(name);
      for (var n = 1; target != null; n++) {
        name = '$base ($n)$extension';
        path = p.posix.join(directory, name);
        target = await _stat(client, path);
      }
    }
    final approval = keepBoth ? null : approvedTarget;
    if ((approval != null &&
            (!approval.canConfirm ||
                approval.path != path ||
                approval._transport != transport)) ||
        !_matchesTarget(approval?.attributes, target)) {
      throw FileFailure.conflict;
    }
    if (session.client != client || session.connection.client != transport) {
      throw FileFailure.io;
    }
    final task = FileTransfer(
      sessionId: session.id,
      connection: session.connection,
      remotePath: path,
      name: name,
      local: source,
      approvedTarget: approval,
    );
    await _add(task);
    return task;
  }

  Future<FileTransfer> download(
    SftpSession session,
    String path,
    String name,
  ) async {
    final task = FileTransfer(
      sessionId: session.id,
      connection: session.connection,
      remotePath: p.posix.isAbsolute(path)
          ? path
          : await session.client!.absolute(path),
      name: localFiles.safeName(name),
    );
    await _add(task);
    return task;
  }

  Future<void> _add(FileTransfer task) async {
    await _save(task);
    if (_disposed) return;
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

  Future<void> _checkpoint(FileTransfer task) async {
    // A killed process can lose at most the progress since the last checkpoint.
    if (task.bytes - task._savedBytes >= 1024 * 1024) await _save(task);
  }

  int _lastPaint = 0;

  Future<void> _run(FileTransfer task) async {
    final settled = task._settled = Completer<void>();
    task.state = TransferState.running;
    task.failure = null;
    if (!task._resume) {
      task.bytes = 0;
      task.total = 0;
      task._source = null;
      task._localModified = null;
    }
    task._startingBytes = task.bytes;
    task._watch
      ..reset()
      ..start();
    _lastPaint = 0;
    _notify();
    SftpClient? client;
    try {
      if ((task.restored || task._resume) &&
          (task.originalHostKey == null ||
              task.originalHostKey != task.connection.hostKey)) {
        throw FileFailure.changed;
      }
      await _save(task);
      _check(task);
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
      await _forget(task);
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
      if (task.state == TransferState.interrupted ||
          task.state == TransferState.failed) {
        try {
          await _save(task);
        } on FileSystemException {
          task.failure = FileFailure.io;
        }
      }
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
            !await _partial(task).exists() ||
            await _partial(task).length() < task.bytes) {
          throw FileFailure.changed;
        }
        await _verifyBoundary(task, remote, _partial(task));
        final partial = await _partial(task).open(mode: FileMode.append);
        try {
          await partial.truncate(task.bytes);
        } finally {
          await partial.close();
        }
      }
      task._source = attrs;
      task.total = attrs.size ?? 0;
      await _partial(task).parent.create(recursive: true);
      final sink = _partial(task)
          .openWrite(mode: task._resume ? FileMode.append : FileMode.write);
      try {
        await for (final bytes in remote.read(offset: task.bytes)) {
          _check(task);
          if (task.bytes + bytes.length > task.total) throw FileFailure.changed;
          sink.add(bytes);
          // Backpressure keeps a large download bounded by disk throughput.
          await sink.flush();
          _progress(task, task.bytes + bytes.length);
          await _checkpoint(task);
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
      await localFiles.complete(
        task.id,
        task.name,
        task.connection.host.name,
        durable: true,
      );
    } finally {
      await remote.close().catchError((Object _) {});
    }
  }

  Future<void> _upload(FileTransfer task, SftpClient client) async {
    if ((task._overwrite && task._targetDigest == null) ||
        !_matchesTarget(
          task._expectedTarget,
          await _stat(client, task.remotePath),
        )) {
      throw FileFailure.conflict;
    }
    final handshake = await client.handshake;
    if (task._overwrite &&
        handshake.extensions['posix-rename@openssh.com'] != '1') {
      throw FileFailure.unsupported;
    }
    final localStat = await task.local!.file.stat();
    if (localStat.type != FileSystemEntityType.file) throw FileFailure.missing;
    if (task._resume &&
        (localStat.size != task.total ||
            task._localModified == null ||
            !localStat.modified.isAtSameMomentAs(task._localModified!))) {
      throw FileFailure.changed;
    }
    task.total = localStat.size;
    task._localModified = localStat.modified;
    final temporary = task._remoteTemporary ??= _temporary(task);
    if (!task._resume) await _save(task);
    _check(task);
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
          if (task.bytes + block.length > task.total) throw FileFailure.changed;
          // Each block is fully acknowledged before advancing the resumable offset.
          await remote.writeBytes(block, offset: task.bytes);
          _progress(task, task.bytes + block.length);
          await _checkpoint(task);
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
    if (!_matchesTarget(task._expectedTarget, target) ||
        (target != null &&
            await _targetDigest(client, task.remotePath, target) !=
                task._targetDigest)) {
      throw FileFailure.conflict;
    }
    _check(task);
    // The server's rename has no version precondition; check as late as possible.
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
    task.state = TransferState.cancelled;
    final client = task._client;
    if (client != null) await client.close().catchError((Object _) {});
    await task._settled?.future;
    // Only this task's unique temporary file may be removed, never the target.
    if (task._remoteTemporary != null &&
        task.originalHostKey != null &&
        task.originalHostKey == task.connection.hostKey &&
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
      await _forget(task);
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
      final directory = _partial(task).parent;
      // Completed staging is independently owned and is never a cancel side effect.
      if (await _partial(task).exists()) {
        await directory.delete(recursive: true);
      }
    }
  }

  Future<void> restart(FileTransfer task) async {
    await task._settled?.future;
    if (task.active ||
        !_tasks.contains(task) ||
        task.state == TransferState.complete ||
        task.needsConfirmation ||
        task.connection.status != ConnectionStatus.connected) {
      return;
    }
    if (task.restored &&
        (task.originalHostKey == null ||
            task.originalHostKey != task.connection.hostKey)) {
      task.failure = FileFailure.changed;
      _notify();
      return;
    }
    task.state = TransferState.queued;
    task._resume = false;
    _notify();
    unawaited(_pump());
  }

  Future<UploadTarget> inspectConflict(FileTransfer task) async {
    final transport = task.connection.client;
    if (!_canReconfirm(task) || transport == null) throw FileFailure.io;
    final client = await transport.sftp();
    try {
      return await _inspectTarget(client, task.remotePath, transport);
    } finally {
      await client.close();
    }
  }

  Future<void> confirmUpload(FileTransfer task, UploadTarget approval) async {
    await task._settled?.future;
    if (!_canReconfirm(task) ||
        approval._transport != task.connection.client ||
        approval.path != task.remotePath ||
        !approval.canConfirm) {
      throw FileFailure.conflict;
    }
    task._resume = task._hasOffset;
    task._expectedTarget = approval.attributes;
    task._targetDigest = approval._digest;
    task._overwrite = approval.attributes != null;
    task.failure = null;
    task.state = TransferState.queued;
    _notify();
    unawaited(_pump());
  }

  bool _canReconfirm(FileTransfer task) =>
      !_disposed &&
      _tasks.contains(task) &&
      task.needsConfirmation &&
      task.originalHostKey != null &&
      task.connection.hostKey == task.originalHostKey &&
      task.connection.status == ConnectionStatus.connected;

  Future<UploadTarget> _inspectTarget(
    SftpClient client,
    String path,
    SSHClient transport,
  ) async {
    final attributes = await _stat(client, path);
    final digest = attributes != null && attributes.isFile
        ? await _targetDigest(client, path, attributes)
        : null;
    return UploadTarget._(path, transport, attributes, digest);
  }

  static bool _matchesTarget(SftpFileAttrs? expected, SftpFileAttrs? current) =>
      expected == null
      ? current == null
      : current != null &&
            current.isFile &&
            current.size == expected.size &&
            current.modifyTime == expected.modifyTime;

  Future<String?> _targetDigest(
    SftpClient client,
    String path,
    SftpFileAttrs attrs,
  ) async {
    final size = attrs.size;
    if (size == null) return null;
    try {
      final remote = await client.open(path);
      try {
        if (!_matchesTarget(attrs, await remote.stat())) {
          throw FileFailure.conflict;
        }
        var bytes = 0;
        final digest = await sha256
            .bind(
              remote.read(length: size).map((chunk) {
                bytes += chunk.length;
                return chunk;
              }),
            )
            .single;
        if (bytes != size ||
            !_matchesTarget(attrs, await _stat(client, path))) {
          throw FileFailure.conflict;
        }
        return digest.toString();
      } finally {
        await remote.close().catchError((Object _) {});
      }
    } on SftpStatusError catch (error) {
      if (error.code == SftpStatusCode.permissionDenied) return null;
      if (error.code == SftpStatusCode.noSuchFile) throw FileFailure.conflict;
      rethrow;
    }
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
