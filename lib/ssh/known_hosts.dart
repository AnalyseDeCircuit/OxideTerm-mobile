import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../workspace/session_info.dart';

class KnownHosts extends ChangeNotifier {
  final _storage = SharedPreferencesAsync();
  final List<KnownHostInfo> _entries = [];
  Future<void> _writes = Future.value();
  bool _disposed = false;
  List<KnownHostInfo> get entries => List.unmodifiable(_entries);

  Future<void> load() async {
    final raw = await _storage.getString('knownHosts');
    if (raw == null) return;
    final rows = jsonDecode(raw) as List;
    _entries.clear();
    for (final row in rows) {
      _entries.add(
        KnownHostInfo(
          address: row['address'] as String,
          port: row['port'] as int,
          algorithm: row['algorithm'] as String,
          fingerprint: row['fingerprint'] as String,
        ),
      );
    }
    if (!_disposed) notifyListeners();
  }

  KnownHostInfo? find(String address, int port) => _entries
      .where(
        (entry) =>
            entry.address.toLowerCase() == address.toLowerCase() &&
            entry.port == port,
      )
      .firstOrNull;

  Future<void> save(KnownHostInfo entry) => _enqueue(
    () => [
      ..._entries.where((e) => e != find(entry.address, entry.port)),
      entry,
    ],
  );

  Future<void> remove(KnownHostInfo entry) =>
      _enqueue(() => [..._entries]..remove(entry));

  Future<void> _enqueue(List<KnownHostInfo> Function() update) {
    final result = _writes.then((_) => _write(update()));
    // The caller receives the failure; subsequent writes can still proceed.
    _writes = result.catchError((Object _) {});
    return result;
  }

  Future<void> _write(List<KnownHostInfo> next) async {
    await _storage.setString(
      'knownHosts',
      jsonEncode([
        for (final entry in next)
          {
            'address': entry.address,
            'port': entry.port,
            'algorithm': entry.algorithm,
            'fingerprint': entry.fingerprint,
          },
      ]),
    );
    _entries
      ..clear()
      ..addAll(next);
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
