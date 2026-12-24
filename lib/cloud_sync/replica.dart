part of 'native_reader.dart';

@Native<
  Pointer<Void> Function(
    Pointer<Uint8>,
    Size,
    Pointer<Uint8>,
    Pointer<Uint8>,
    Size,
    Pointer<Uint8>,
    Size,
  )
>(symbol: 'oxide_replica_open')
external Pointer<Void> _replicaOpen(
  Pointer<Uint8> directory,
  int n,
  Pointer<Uint8> key,
  Pointer<Uint8> password,
  int p,
  Pointer<Uint8> receipt,
  int r,
);
@Native<Void Function(Pointer<Void>)>(symbol: 'oxide_replica_close')
external void _replicaClose(Pointer<Void> store);
@Native<
  Int32 Function(Pointer<Void>, Pointer<Uint8>, Size, Pointer<Uint8>, Size)
>(symbol: 'oxide_replica_merge')
external int _replicaMerge(
  Pointer<Void> store,
  Pointer<Uint8> path,
  int n,
  Pointer<Uint8> body,
  int len,
);
@Native<
  Pointer<Uint8> Function(Pointer<Void>, Pointer<Uint8>, Size, Pointer<Size>)
>(symbol: 'oxide_replica_command')
external Pointer<Uint8> _command(
  Pointer<Void> store,
  Pointer<Uint8> json,
  int n,
  Pointer<Size> length,
);
@Native<Pointer<Uint8> Function(Pointer<Void>, Pointer<Size>)>(
  symbol: 'oxide_replica_pending',
)
external Pointer<Uint8> _pending(Pointer<Void> store, Pointer<Size> length);

class NativeReplica {
  NativeReplica(
    String directory,
    Uint8List key,
    String password, {
    String receipt = '',
  }) {
    if (key.length != 32) throw CloudPullFailure.configuration;
    _handle = _withBytes(
      utf8.encode(directory),
      (d, n) => _withBytes(
        Uint8List.fromList(key),
        (k, _) => _withBytes(
          utf8.encode(password),
          (p, len) => _withBytes(
            utf8.encode(receipt),
            (r, rlen) => _replicaOpen(d, n, k, p, len, r, rlen),
          ),
          clear: true,
        ),
        clear: true,
      ),
    );
    if (_handle == nullptr) throw CloudPullFailure.invalid;
  }
  Pointer<Void> _handle = nullptr;
  Pointer<Void> get _store {
    if (_handle == nullptr) throw StateError('Closed replica');
    return _handle;
  }

  T _result<T>(
    Pointer<Uint8> Function(Pointer<Size>) invoke,
    T Function(Uint8List) read,
  ) {
    final length = calloc<Size>();
    try {
      final ptr = invoke(length);
      if (ptr == nullptr) throw CloudPullFailure.invalid;
      try {
        return read(ptr.asTypedList(length.value));
      } finally {
        _free(ptr, length.value);
      }
    } finally {
      calloc.free(length);
    }
  }

  dynamic _call(Map<String, Object?> args) => _withBytes(
    utf8.encode(jsonEncode(args)),
    (p, n) => _result(
      (len) => _command(_store, p, n, len),
      (bytes) => jsonDecode(utf8.decode(bytes)),
    ),
    clear: true,
  );
  List<String> get obsolete =>
      (_call({'op': 'obsolete'}) as List).cast<String>();
  void forget(String path) => _call({'op': 'forget', 'path': path});
  void verifySpace() => _call({'op': 'verify_space'});
  String? get pendingPath => _call({'op': 'pending'}) as String?;
  bool get pendingPasswords => _call({'op': 'pending_passwords'}) as bool;
  Map<String, String?> passwords(Iterable<String> keys) =>
      (_call({'op': 'passwords', 'keys': keys.toList()}) as Map)
          .cast<String, String?>();
  Uint8List pendingBytes() =>
      _result((len) => _pending(_store, len), Uint8List.fromList);
  void acknowledge(String path) => _call({'op': 'ack', 'path': path});
  void capture(
    List<Map<String, Object?>> hosts,
    DateTime now, {
    List<Map<String, Object?>> forwards = const [],
    List<Map<String, Object?>> commands = const [],
    List<Map<String, Object?>> telnets = const [],
    List<Map<String, Object?>> moshes = const [],
    List<Map<String, Object?>> bles = const [],
  }) {
    final utc = now.toUtc();
    _call({
      'op': 'capture',
      'hosts': hosts,
      'forwards': forwards,
      'commands': commands,
      'telnets': telnets,
      'moshes': moshes,
      'bles': bles,
      'created': utc.toIso8601String(),
      'created_ms': utc.millisecondsSinceEpoch,
    });
  }

  void merge(String path, Uint8List body) {
    final status = _withBytes(
      utf8.encode(path),
      (p, n) =>
          _withBytes(body, (b, len) => _replicaMerge(_store, p, n, b, len)),
    );
    if (status != 0) {
      throw switch (status) {
        2 => CloudPullFailure.unlock,
        3 => CloudPullFailure.memory,
        4 => CloudPullFailure.protocol,
        _ => CloudPullFailure.invalid,
      };
    }
  }

  Map<String, dynamic> preview() =>
      _call({'op': 'preview'}) as Map<String, dynamic>;
  void resolve(String token, String operation) =>
      _call({'op': 'resolve', 'token': token, 'operation': operation});
  void checkpoint(
    Iterable<String> applied,
    DateTime now,
    String transaction, {
    Iterable<String> appliedForwards = const [],
    Iterable<String> appliedCommands = const [],
    Iterable<String> appliedTelnets = const [],
    Iterable<String> appliedMoshes = const [],
    Iterable<String> appliedBles = const [],
    Iterable<String> excludedBles = const [],
    Map<String, String> passwords = const {},
  }) => _call({
    'op': 'commit',
    if (passwords.isNotEmpty) 'passwords': passwords,
    'applied': applied.toList(),
    'applied_forwards': appliedForwards.toList(),
    'applied_commands': appliedCommands.toList(),
    'applied_telnets': appliedTelnets.toList(),
    'applied_moshes': appliedMoshes.toList(),
    'applied_bles': appliedBles.toList(),
    'excluded_bles': excludedBles.toList(),
    'now': now.millisecondsSinceEpoch,
    'transaction': transaction,
  });
  void close() {
    if (_handle != nullptr) {
      _replicaClose(_handle);
      _handle = nullptr;
    }
  }
}
