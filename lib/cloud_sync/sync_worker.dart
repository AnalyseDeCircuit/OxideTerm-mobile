import 'dart:isolate';
import 'dart:typed_data';

import 'http.dart';
import 'native_reader.dart';
import 'pull.dart';
import 'storage.dart';
import 'sync_profile.dart';

class CloudSyncWorker {
  CloudSyncWorker._(this._port, this.preview, this.pending);
  final SendPort _port;
  Map<String, dynamic>? preview;
  bool pending;
  bool _closed = false;
  static Future<CloudSyncWorker> start(
    SyncProfile profile,
    CloudSource source,
    String password,
    String receipt,
    List<Map<String, Object?>> hosts, {
    List<Map<String, Object?>> forwards = const [],
    List<Map<String, Object?>> commands = const [],
    List<Map<String, Object?>> telnets = const [],
    List<Map<String, Object?>> moshes = const [],
  }) async {
    final reply = ReceivePort();
    try {
      await Isolate.spawn(_serve, (
        reply.sendPort,
        profile.directory,
        profile.key,
        source,
        password,
        receipt,
        hosts,
        forwards,
        commands,
        telnets,
        moshes,
      ));
      final result = await reply.first;
      if (result is CloudPullFailure) throw result;
      final (port, data, pending) =
          result as (SendPort, Map<String, dynamic>?, bool);
      return CloudSyncWorker._(port, data, pending);
    } finally {
      profile.key.fillRange(0, profile.key.length, 0);
      reply.close();
    }
  }

  Future<dynamic> _ask(String op, [Object? args]) async {
    if (_closed) throw StateError('Closed synchronization');
    final reply = ReceivePort();
    try {
      _port.send((op, args, reply.sendPort));
      final result = await reply.first;
      if (result is CloudPullFailure) throw result;
      return result;
    } finally {
      reply.close();
    }
  }

  Future<void> choose(String token, String operation) async {
    preview = await _ask('resolve', (token, operation)) as Map<String, dynamic>;
  }

  Future<void> prepare(
    Iterable<String> ids,
    String transaction, {
    Iterable<String> forwardIds = const [],
    Iterable<String> commandIds = const [],
    Iterable<String> telnetIds = const [],
    Iterable<String> moshIds = const [],
  }) async {
    await _ask('prepare', (
      ids.toList(),
      forwardIds.toList(),
      commandIds.toList(),
      telnetIds.toList(),
      moshIds.toList(),
      transaction,
    ));
  }

  Future<void> finish(String receipt) async {
    pending = await _ask('finish', receipt) as bool;
  }

  Future<void> upload() async {
    await _ask('upload');
    pending = false;
  }

  Future<void> close() async {
    if (_closed) return;
    final done = _ask('close');
    _closed = true;
    await done;
  }
}

typedef _Start = (
  SendPort,
  String,
  Uint8List,
  CloudSource,
  String,
  String,
  List<Map<String, Object?>>,
  List<Map<String, Object?>>,
  List<Map<String, Object?>>,
  List<Map<String, Object?>>,
  List<Map<String, Object?>>,
);
Future<void> _serve(_Start start) async {
  final (
    reply,
    directory,
    key,
    source,
    password,
    receipt,
    hosts,
    forwards,
    commands,
    telnets,
    moshes,
  ) = start;
  final inbox = ReceivePort();
  NativeReplica? handle;
  try {
    NativeReplica open(String receipt) =>
        NativeReplica(directory, key, password, receipt: receipt);
    var replica = open(receipt);
    handle = replica;
    final pending = replica.pendingPath != null;
    if (!pending) {
      final http = CloudHttp();
      try {
        await readLatestPublications(source, http, replica.merge);
      } finally {
        http.close();
      }
      replica.capture(
        hosts,
        DateTime.now(),
        forwards: forwards,
        commands: commands,
        telnets: telnets,
        moshes: moshes,
      );
    }
    reply.send((inbox.sendPort, pending ? null : replica.preview(), pending));
    await for (final message in inbox) {
      final (op, args, answer) = message as (String, Object?, SendPort?);
      if (op == 'close') {
        handle?.close();
        handle = null;
        answer!.send(null);
        break;
      }
      try {
        dynamic result;
        switch (op) {
          case 'resolve':
            final (token, operation) = args as (String, String);
            replica.resolve(token, operation);
            result = replica.preview();
          case 'prepare':
            final (ids, forwardIds, commandIds, telnetIds, moshIds, txn) =
                args
                    as (
                      List<String>,
                      List<String>,
                      List<String>,
                      List<String>,
                      List<String>,
                      String,
                    );
            replica.checkpoint(
              ids,
              DateTime.now(),
              txn,
              appliedForwards: forwardIds,
              appliedCommands: commandIds,
              appliedTelnets: telnetIds,
              appliedMoshes: moshIds,
            );
          case 'finish':
            replica.close();
            handle = null;
            replica = open(args as String);
            handle = replica;
            result = replica.pendingPath != null;
          case 'upload':
            final path = replica.pendingPath;
            if (path == null) throw CloudPullFailure.invalid;
            final body = replica.pendingBytes();
            final http = CloudHttp();
            try {
              if (pending) {
                final verifier = SnapshotReader(password);
                try {
                  verifier.add(path, body);
                  await readLatestPublications(source, http, replica.merge);
                  replica.verifySpace();
                } finally {
                  verifier.close();
                }
              }
              await CloudStorage(source, http).publish(path, body);
            } finally {
              http.close();
            }
            replica.acknowledge(path);
            final gc = CloudHttp();
            try {
              for (final old in replica.obsolete) {
                await CloudStorage(source, gc).deleteSuperseded(old);
                replica.forget(old);
              }
            } on CloudPullFailure {
              /* Keep unsuccessful deletions for the next acknowledgement. */
            } finally {
              gc.close();
            }
          default:
            throw CloudPullFailure.invalid;
        }
        answer!.send(result);
      } catch (e) {
        answer!.send(e is CloudPullFailure ? e : CloudPullFailure.invalid);
      }
    }
  } catch (e) {
    reply.send(e is CloudPullFailure ? e : CloudPullFailure.invalid);
  } finally {
    handle?.close();
    inbox.close();
    key.fillRange(0, key.length, 0);
  }
}
