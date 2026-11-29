import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart' show listEquals, debugPrint;
import 'package:oxideterm_mobile/files/local_files.dart';
import 'package:oxideterm_mobile/files/sftp_transfers.dart';
import 'package:oxideterm_mobile/ssh/connections.dart';
import 'package:oxideterm_mobile/ssh/known_hosts.dart';
import 'package:oxideterm_mobile/workspace/host_profile.dart';
import 'package:oxideterm_mobile/workspace/session_info.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'ssh_connection_test.dart' show Prompts, until;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'bounded text previews distinguish UTF-8, binary and truncated content',
    () {
      expect(FilePreview.decode(utf8.encode('中文\nhello')).content, '中文\nhello');
      expect(FilePreview.decode([0, 1, 2, 255]).binary, isTrue);
      expect(FilePreview.decode([255]).binary, isTrue);
      final preview = FilePreview.decode([
        ...List.filled(FilePreview.limit - 1, 65),
        ...utf8.encode('中'),
      ]);
      expect(preview.binary, isFalse);
      expect(preview.truncated, isTrue);
      expect(preview.content, 'A' * (FilePreview.limit - 1));
    },
  );

  final fixture = Platform.environment['SSH_TEST_FIXTURE'];
  for (final upload in [false, true]) {
    test(
      'real SFTP: ${upload ? 'upload' : 'download'} is recovered after reopening local state',
      () async {
        SharedPreferencesAsyncPlatform.instance =
            InMemorySharedPreferencesAsync.empty();
        final data = jsonDecode(File(fixture!).readAsStringSync()) as Map;
        final root = data['sftpRoot'] as String;
        final temporary = await Directory.systemTemp.createTemp(
          'sftp-recovery-',
        );
        addTearDown(() => temporary.delete(recursive: true));
        final support = Directory('${temporary.path}/support');
        final known = KnownHosts();
        await known.load();
        addTearDown(known.dispose);
        final firstLocal = LocalFiles(
          support,
          scratch: Directory('${temporary.path}/cache-before'),
        );
        final firstConnections = SshConnections(
          knownHosts: known,
          findHost: (_) => null,
        );
        final first = SftpTransfers(
          connections: firstConnections,
          localFiles: firstLocal,
        );
        addTearDown(firstLocal.dispose);
        addTearDown(firstConnections.dispose);
        addTearDown(first.dispose);
        await firstLocal.load();
        final host = HostProfile(
          id: 'quick-session-not-in-workspace',
          name: 'Saved transfer endpoint',
          address: '127.0.0.1',
          port: data['port'] as int,
          username: data['username'] as String,
          authentication: Authentication.password,
        );
        final prompts = Prompts(data['password'] as String);
        final directory = firstConnections.createSftp(host);
        await firstConnections.connect(directory.connection, prompts);
        const name = 'recovery.bin';
        final localSource = File('${temporary.path}/$name');
        final remoteSource = File('$root/$name');
        final output = File('$root/recovery (1).bin');
        final original = Uint8List.fromList(
          List.generate(8 * 1024 * 1024, (i) => (i ~/ 257 + i) % 251),
        );
        await (upload ? localSource : remoteSource).writeAsBytes(original);
        if (upload) await remoteSource.writeAsString('Keep this file');
        final task = upload
            ? await first.upload(
                directory,
                await firstLocal.importUpload(XFile(localSource.path)),
                keepBoth: true,
              )
            : await first.download(directory, '/$name', name);
        final queued = await first.download(
          directory,
          '/binary.bin',
          'next.bin',
        );
        final checkpoint = File('${support.path}/sftp/${task.id}.json');
        await until(
          () =>
              (jsonDecode(checkpoint.readAsStringSync()) as Map)['bytes']
                  as int >=
              1024 * 1024,
          'a nonzero offset was saved while the old worker still owned the job',
        );
        expect(task.active, isTrue);
        expect(
          checkpoint.readAsStringSync(),
          isNot(contains(data['password'])),
        );

        // Capture only persisted state, without giving the retiring worker a
        // chance to update the files read by the replacement.
        final records = {
          for (final item in [task, queued])
            item.id: File('${support.path}/sftp/${item.id}.json')
                .readAsStringSync(),
        };
        final savedOffset =
            (jsonDecode(records[task.id]!) as Map)['bytes'] as int;
        firstConnections.disconnect(directory.connection);
        final recoveredSupport = Directory(
          '${temporary.path}/recovered-support',
        );
        final recoveredLocal = LocalFiles(
          recoveredSupport,
          scratch: Directory('${temporary.path}/cache-after'),
        );
        final recoveredJournal = Directory('${recoveredSupport.path}/sftp');
        await recoveredJournal.create(recursive: true);
        for (final entry in records.entries) {
          await File('${recoveredJournal.path}/${entry.key}.json')
              .writeAsString(entry.value);
        }
        if (upload) {
          final staged = task.local!.file;
          final destination = File(
            p.join(
              recoveredSupport.path,
              'uploads',
              p.basename(staged.parent.path),
              p.basename(staged.path),
            ),
          );
          await destination.parent.create(recursive: true);
          await staged.rename(destination.path);
        } else {
          final partial = recoveredLocal.partial(task.id, durable: true);
          await partial.parent.create(recursive: true);
          await firstLocal
              .partial(task.id, durable: true)
              .openRead(0, savedOffset)
              .pipe(partial.openWrite());
        }
        final newConnections = SshConnections(
          knownHosts: known,
          findHost: (_) => null,
        );
        final recovered = SftpTransfers(
          connections: newConnections,
          localFiles: recoveredLocal,
        );
        addTearDown(recoveredLocal.dispose);
        addTearDown(newConnections.dispose);
        addTearDown(recovered.dispose);
        await recoveredLocal.load();
        await recovered.load();
        expect(recovered.tasks.map((t) => t.id), [task.id, queued.id]);
        final restored = recovered.tasks.first;
        final waiting = recovered.tasks.last;
        final offset = restored.bytes;
        expect(offset, savedOffset);
        expect(offset, inInclusiveRange(1024 * 1024, original.length - 1));
        expect(restored.canResume, isTrue);
        expect(restored.connection, same(waiting.connection));
        expect(restored.connection.status, ConnectionStatus.disconnected);
        expect(waiting.state, TransferState.interrupted);
        expect(waiting.canResume, isFalse);
        expect(waiting.bytes, 0);
        expect(restored.name, upload ? 'recovery (1).bin' : name);
        expect(newConnections.directories, isEmpty);
        await recovered.resume(restored);
        expect(restored.bytes, offset);
        await newConnections.connect(restored.connection, prompts);
        expect(restored.state, TransferState.interrupted);
        expect(restored.bytes, offset);
        await recovered.resume(restored);
        await until(() => !restored.active, 'restored transfer finishes');
        expect(
          restored.state,
          TransferState.complete,
          reason: '${restored.failure}',
        );
        final result = upload ? output : recoveredLocal.files.single.file;
        expect(listEquals(await result.readAsBytes(), original), isTrue);
        expect(
          await File('${recoveredJournal.path}/${task.id}.json').exists(),
          isFalse,
        );
        expect(waiting.state, TransferState.interrupted);
        if (upload) expect(await remoteSource.readAsString(), 'Keep this file');
        await recovered.cancel(waiting);
        expect(
          await File('${recoveredJournal.path}/${waiting.id}.json').exists(),
          isFalse,
        );
        if (await output.exists()) await output.delete();
      },
      skip: fixture == null
          ? 'Set SSH_TEST_FIXTURE for the real SFTP check.'
          : false,
    );
  }
  test(
    'real SFTP: 512 MiB download resumes after server transport loss',
    () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final data = jsonDecode(File(fixture!).readAsStringSync()) as Map;
      final temporary = await Directory.systemTemp.createTemp('sftp-large-');
      final name =
          '${temporary.uri.pathSegments.where((s) => s.isNotEmpty).last}.bin';
      final source = File('${data['sftpRoot']}/$name');
      final local = LocalFiles(
        Directory('${temporary.path}/files'),
        scratch: Directory('${temporary.path}/cache'),
      );
      final known = KnownHosts();
      final manager = SshConnections(knownHosts: known, findHost: (_) => null);
      final transfers = SftpTransfers(connections: manager, localFiles: local);
      addTearDown(() async {
        transfers.dispose();
        manager.dispose();
        known.dispose();
        local.dispose();
        if (await source.exists()) await source.delete();
        await temporary.delete(recursive: true);
      });
      const blockSize = 1024 * 1024, blockCount = 512;
      final writer = await source.open(mode: FileMode.write);
      try {
        final block = Uint8List(blockSize);
        for (var index = 0; index < blockCount; index++) {
          block.fillRange(0, block.length, index % 251);
          ByteData.sublistView(block).setUint32(0, index, Endian.little);
          await writer.writeFrom(block);
        }
      } finally {
        await writer.close();
      }
      await local.load();
      await known.load();
      final host = HostProfile(
        id: 'large-sftp',
        name: 'Large transfer check',
        address: '127.0.0.1',
        port: data['port'] as int,
        username: data['username'] as String,
        authentication: Authentication.password,
      );
      final prompts = Prompts(data['password'] as String);
      final directory = manager.createSftp(host);
      await manager.connect(directory.connection, prompts);
      final task = await transfers.download(directory, '/$name', name);
      await until(
        () => task.bytes >= 8 * blockSize || !task.active,
        'large transfer started',
      );
      expect(task.state, TransferState.running);
      final watch = Stopwatch()..start();
      try {
        await directory.connection.client!.run('fixture-drop-transport');
      } catch (_) {
        /* The fixture intentionally aborts this transport. */
      }
      await until(
        () => task.state == TransferState.interrupted,
        'server transport lost',
      );
      final offset = task.bytes;
      expect(offset, greaterThanOrEqualTo(8 * blockSize));
      expect(offset, lessThan(blockCount * blockSize));
      expect(local.files, isEmpty);
      await manager.connect(directory.connection, prompts);
      expect(task.state, TransferState.interrupted);
      expect(
        task.bytes,
        offset,
        reason: 'Reconnection does not restart transfer',
      );
      await transfers.resume(task);
      expect(
        task.bytes,
        greaterThanOrEqualTo(offset),
        reason: 'Resume keeps the confirmed offset',
      );
      manager.closeSftp(directory);
      var milestone = 128 * blockSize;
      while (task.active) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        if (task.bytes >= milestone) {
          debugPrint('Large transfer: ${task.bytes ~/ blockSize} MiB');
          milestone += 128 * blockSize;
        }
      }
      expect(task.state, TransferState.complete, reason: '${task.failure}');
      expect(task.bytes, blockCount * blockSize);
      final completed = local.files.single;
      expect(completed.size, blockCount * blockSize);
      final actual = await completed.file.open();
      final original = await source.open();
      try {
        for (var index = 0; index < blockCount; index++) {
          final expected = await original.read(blockSize);
          final bytes = await actual.read(blockSize);
          expect(
            listEquals(bytes, expected),
            isTrue,
            reason: 'Mismatch in block $index',
          );
        }
        expect(await actual.readByte(), -1);
      } finally {
        await actual.close();
        await original.close();
      }
      expect(directory.connection.status, ConnectionStatus.disconnected);
      debugPrint(
        'Verified 512 MiB, resumed at $offset bytes, ${watch.elapsed.inSeconds}s after interruption',
      );
    },
    skip: fixture == null || Platform.environment['SFTP_LARGE_TEST'] != '1'
        ? 'Set SSH_TEST_FIXTURE and SFTP_LARGE_TEST=1 for the large-file check.'
        : false,
    timeout: const Timeout(Duration(minutes: 10)),
  );
  test(
    'real SFTP: directory races, transfers, conflicts, cancellation and shared lifetime',
    () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final data = jsonDecode(File(fixture!).readAsStringSync()) as Map;
      final root = data['sftpRoot'] as String;
      await File('$root/hello.txt').writeAsString('Hello SFTP\n中文文件\n');
      final keptTarget = File('$root/hello (1).txt');
      if (await keptTarget.exists()) await keptTarget.delete();
      for (final name in ['resume-upload.bin', 'cancel-upload.bin']) {
        final previous = File('$root/$name');
        if (await previous.exists()) await previous.delete();
      }
      final temporary = await Directory.systemTemp.createTemp(
        'oxideterm-sftp-',
      );
      addTearDown(() => temporary.delete(recursive: true));
      final local = LocalFiles(
        Directory('${temporary.path}/app-files'),
        scratch: Directory('${temporary.path}/cache'),
      );
      await local.load();
      final known = KnownHosts();
      await known.load();
      final manager = SshConnections(knownHosts: known, findHost: (_) => null);
      final transfers = SftpTransfers(connections: manager, localFiles: local);
      addTearDown(() {
        transfers.dispose();
        manager.dispose();
        known.dispose();
        local.dispose();
      });
      final host = HostProfile(
        id: 'sftp',
        name: 'SFTP integration',
        address: '127.0.0.1',
        port: data['port'] as int,
        username: data['username'] as String,
        authentication: Authentication.password,
      );
      final prompts = Prompts(data['password'] as String);
      final directory = manager.createSftp(host);
      await manager.connect(directory.connection, prompts);
      expect(manager.sessions, isEmpty, reason: 'SFTP does not spawn a shell');
      expect(directory.path, '/');
      expect(
        directory.entries.map((e) => e.filename),
        containsAll(['folder', '.hidden', 'hello.txt', 'folder-link']),
      );
      expect(
        directory.entries
            .firstWhere((e) => e.filename == 'folder-link')
            .attr
            .isSymbolicLink,
        isTrue,
      );
      final slow = manager.navigate(directory, '/slow');
      await Future<void>.delayed(const Duration(milliseconds: 40));
      await manager.navigate(directory, '/folder');
      await slow;
      expect(directory.path, '/folder');
      expect(directory.entries.single.filename, 'nested.txt');
      await manager.navigate(directory, '/denied');
      expect(directory.failure, FileFailure.permission);
      expect(
        directory.path,
        '/folder',
        reason: 'Failed navigation preserves the snapshot',
      );
      await manager.navigate(directory, '/missing');
      expect(directory.failure, FileFailure.missing);
      await manager.navigate(directory, '/');

      final preview = await transfers.preview(directory, '/hello.txt');
      expect(preview.content, 'Hello SFTP\n中文文件\n');
      expect(
        (await transfers.preview(directory, '/binary.bin')).binary,
        isTrue,
      );
      final download = await transfers.download(
        directory,
        '/hello.txt',
        'hello.txt',
      );
      await until(() => download.state == TransferState.complete, 'download');
      expect(
        await local.files.single.file.readAsString(),
        'Hello SFTP\n中文文件\n',
      );
      final reload = LocalFiles(local.root, scratch: local.scratch);
      await reload.load();
      expect(reload.files.single.name, 'hello.txt');
      expect(reload.files.single.source, 'SFTP integration');
      reload.dispose();
      await transfers.cancel(download);
      expect(
        await local.files.single.file.exists(),
        isTrue,
        reason: 'Dismissing completion does not delete staging',
      );

      final source = File('${temporary.path}/hello.txt');
      await source.writeAsString('replacement\n');
      final imported = await local.importUpload(XFile(source.path));
      await expectLater(
        transfers.upload(directory, imported),
        throwsA(FileFailure.conflict),
      );
      expect(
        await File('$root/hello.txt').readAsString(),
        'Hello SFTP\n中文文件\n',
      );
      final kept = await transfers.upload(directory, imported, keepBoth: true);
      await until(() => !kept.active, 'keep both');
      expect(kept.state, TransferState.complete);
      expect(await File('$root/hello (1).txt').readAsString(), 'replacement\n');
      final remoteTarget = File('$root/hello.txt');
      final firstApproval = await transfers.inspectUploadTarget(
        directory,
        '/hello.txt',
      );
      await remoteTarget.writeAsString('Another client replaced the file.\n');
      final replacement = await local.importUpload(XFile(source.path));
      await expectLater(
        transfers.upload(directory, replacement, approvedTarget: firstApproval),
        throwsA(FileFailure.conflict),
      );
      expect(
        await remoteTarget.readAsString(),
        'Another client replaced the file.\n',
      );
      final secondApproval = await transfers.inspectUploadTarget(
        directory,
        '/hello.txt',
      );
      final overwritten = await transfers.upload(
        directory,
        replacement,
        approvedTarget: secondApproval,
      );
      await until(() => !overwritten.active, 'overwrite');
      expect(overwritten.state, TransferState.complete);
      expect(await File('$root/hello.txt').readAsString(), 'replacement\n');
      expect(
        await source.exists(),
        isTrue,
        reason: 'Uploads never delete the selected source',
      );

      final concurrent = File('$root/concurrent.bin');
      await concurrent.writeAsString('first');
      final baselineTime = await concurrent.lastModified();
      final approved = await transfers.inspectUploadTarget(
        directory,
        '/concurrent.bin',
      );
      final uploadInput = await File('$root/large.bin')
          .copy('${temporary.path}/concurrent.bin');
      final pending = await transfers.upload(
        directory,
        await local.importUpload(XFile(uploadInput.path)),
        approvedTarget: approved,
      );
      await until(
        () => pending.active && pending.bytes > 0,
        'overwrite in progress',
      );
      await concurrent.writeAsString('other');
      await concurrent.setLastModified(baselineTime);
      final fresh = await transfers.inspectUploadTarget(
        directory,
        '/concurrent.bin',
      );
      expect(
        (fresh.attributes!.size, fresh.attributes!.modifyTime),
        (approved.attributes!.size, approved.attributes!.modifyTime),
      );
      await until(() => !pending.active, 'overwrite hits the changed target');
      expect(pending.failure, FileFailure.conflict);
      expect(pending.needsConfirmation, isTrue);
      await transfers.restart(pending);
      await transfers.resume(pending);
      expect(pending.active, isFalse);
      expect(await concurrent.readAsString(), 'other');
      await transfers.confirmUpload(pending, fresh);
      await until(() => !pending.active, 'confirmed overwrite');
      expect(pending.state, TransferState.complete);
      expect(await concurrent.readAsBytes(), await uploadInput.readAsBytes());

      final shell = await manager.newShell(directory.connection);
      final large = await transfers.download(
        directory,
        '/large.bin',
        'large.bin',
      );
      await until(() => large.bytes > 0, 'large download started');
      manager.closeSession(shell);
      expect(directory.connection.status, ConnectionStatus.connected);
      final queued = await transfers.download(
        directory,
        '/binary.bin',
        'queued.bin',
      );
      await transfers.cancel(queued);
      expect(transfers.tasks, isNot(contains(queued)));
      await transfers.cancel(large);
      expect(await local.partial(large.id, durable: true).exists(), isFalse);
      expect(local.files.length, 1);

      final interrupted = await transfers.download(
        directory,
        '/large.bin',
        'interrupted.bin',
      );
      await until(() => interrupted.bytes > 0, 'disconnect download');
      manager.disconnect(directory.connection);
      await until(
        () => interrupted.state == TransferState.interrupted,
        'interrupted',
      );
      expect(local.files.map((f) => f.name), ['hello.txt']);
      await manager.connect(directory.connection, prompts);
      expect(
        interrupted.state,
        TransferState.interrupted,
        reason: 'Reconnect never resumes by itself',
      );
      final offset = interrupted.bytes;
      expect(offset, greaterThan(0));
      await transfers.resume(interrupted);
      while (interrupted.active) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(
        interrupted.state,
        TransferState.complete,
        reason: '${interrupted.failure}',
      );
      final staged = local.files.firstWhere((f) => f.name == 'interrupted.bin');
      final expected = await File('$root/large.bin').readAsBytes();
      expect(await staged.file.readAsBytes(), expected);
      await local.remove(staged);
      expect(await File('$root/large.bin').exists(), isTrue);

      final changedSource = await File('$root/large.bin')
          .copy('$root/changed.bin');
      final changed = await transfers.download(
        directory,
        '/changed.bin',
        'changed.bin',
      );
      await until(() => changed.bytes > 0, 'changed source started');
      manager.disconnect(directory.connection);
      final originalModified = (await changedSource.stat()).modified;
      final changedBytes = await changedSource.readAsBytes();
      changedBytes[0] ^= 255;
      await changedSource.writeAsBytes(changedBytes, flush: true);
      await changedSource.setLastModified(originalModified);
      await manager.connect(directory.connection, prompts);
      await transfers.resume(changed);
      while (changed.active) {
        await Future<void>.delayed(const Duration(milliseconds: 30));
      }
      expect(changed.state, TransferState.failed);
      expect(
        changed.failure,
        FileFailure.changed,
        reason: 'Same size and mtime do not bypass boundary validation',
      );
      await transfers.restart(changed);
      await until(() => !changed.active, 'restart changed file');
      expect(changed.state, TransferState.complete);
      expect(
        await local.files
            .firstWhere((f) => f.name == 'changed.bin')
            .file
            .readAsBytes(),
        changedBytes,
      );

      final uploadSource = await File('$root/large.bin')
          .copy('${temporary.path}/resume-upload.bin');
      final uploaded = await transfers.upload(
        directory,
        await local.importUpload(XFile(uploadSource.path)),
      );
      await until(
        () => uploaded.bytes > 0 && uploaded.active,
        'upload started',
      );
      manager.disconnect(directory.connection);
      expect(uploaded.state, TransferState.interrupted);
      expect(
        await File('$root/resume-upload.bin').exists(),
        isFalse,
        reason: 'Partial upload never appears as the final file',
      );
      await manager.connect(directory.connection, prompts);
      await transfers.resume(uploaded);
      await until(() => !uploaded.active, 'upload resumed');
      expect(
        uploaded.state,
        TransferState.complete,
        reason: '${uploaded.failure}',
      );
      expect(await File('$root/resume-upload.bin').readAsBytes(), expected);

      final cancelSource = await uploadSource.copy(
        '${temporary.path}/cancel-upload.bin',
      );
      final cancelledUpload = await transfers.upload(
        directory,
        await local.importUpload(XFile(cancelSource.path)),
      );
      await until(
        () => cancelledUpload.bytes > 0 && cancelledUpload.active,
        'upload to cancel',
      );
      await transfers.cancel(cancelledUpload);
      expect(await File('$root/cancel-upload.bin').exists(), isFalse);
      expect(
        await File('$root/.oxideterm-${cancelledUpload.id}.part').exists(),
        isFalse,
      );
      expect(await cancelSource.exists(), isTrue);

      final independent = await transfers.download(
        directory,
        '/large.bin',
        'independent.bin',
      );
      await until(() => independent.bytes > 0, 'independent transfer');
      manager.closeSftp(directory);
      expect(
        directory.connection.status,
        ConnectionStatus.connected,
        reason: 'Transfer retains its own consumer',
      );
      await until(
        () => independent.state == TransferState.complete,
        'transfer after closing browser',
      );
      expect(
        directory.connection.status,
        ConnectionStatus.disconnected,
        reason: 'Last consumer released',
      );
    },
    skip: fixture == null
        ? 'Set SSH_TEST_FIXTURE to run against the loopback SSH server.'
        : false,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
