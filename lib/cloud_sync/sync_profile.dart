import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'native_reader.dart' show NativeReplica;

import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'http.dart';
import 'pull.dart';

class SyncProfile {
  const SyncProfile(this.id, this.directory, this.key);
  final String id, directory;
  final Uint8List key;
  static const _secure = FlutterSecureStorage(
    iOptions: IOSOptions(
      accountName: 'com.oxideterm.mobile.sync',
      accessibility: KeychainAccessibility.unlocked_this_device,
    ),
  );
  static const _pref = 'cloud.sync.source';
  static Future<Map<String, dynamic>?> lastSource() async {
    final raw = await SharedPreferencesAsync().getString(_pref);
    return raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
  }

  static Map<String, String> settings(CloudSource s) {
    final endpoint = s.endpoint.trim();
    if (endpoint.isNotEmpty) {
      final uri = Uri.tryParse(endpoint);
      if (uri == null ||
          uri.userInfo.isNotEmpty ||
          uri.hasQuery ||
          uri.hasFragment ||
          uri.host.isEmpty) {
        throw CloudPullFailure.configuration;
      }
    }
    final repo = s.repository.trim();
    if (repo.contains('://')) {
      final uri = Uri.parse(repo);
      if (uri.userInfo.isNotEmpty || uri.hasQuery || uri.hasFragment) {
        throw CloudPullFailure.configuration;
      }
    }
    return {
      'provider': s.provider.name,
      'namespace': s.namespace.trim(),
      'auth': s.auth.name,
      'endpoint': endpoint,
      'repository': repo,
      'branch': s.branch,
      'region': s.region,
      'bucket': s.bucket,
    };
  }

  static Future<void> remember(CloudSource s, String id) =>
      SharedPreferencesAsync().setString(
        _pref,
        jsonEncode({...settings(s), 'spaceId': id}),
      );
  static Future<bool> hasPending(
    Map<String, dynamic> config,
    String Function(String) receiptFor,
  ) async {
    final id = config['spaceId'];
    if (id is! String || !RegExp(r'^[a-f0-9]{64}$').hasMatch(id)) return false;
    final receipt = receiptFor(id),
        root = await getApplicationSupportDirectory(),
        dir = '${root.path}/sync-v3/$id';
    if (!await File('$dir/checkpoint').exists()) return false;
    final encoded = await _secure.read(key: 'replica:$id');
    if (encoded == null) throw CloudPullFailure.unlock;
    final key = base64.decode(encoded);
    try {
      return await Isolate.run(() {
        final store = NativeReplica(dir, key, '', receipt: receipt);
        try {
          return store.pendingPath != null;
        } finally {
          store.close();
          key.fillRange(0, key.length, 0);
        }
      });
    } finally {
      key.fillRange(0, key.length, 0);
    }
  }

  static Future<void> _opening = Future.value();
  static Future<SyncProfile> open(CloudSource s) {
    final next = _opening.then((_) => _open(s));
    _opening = next.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return next;
  }

  static Future<SyncProfile> _open(CloudSource s) async {
    final config = settings(s);
    String account = s.auth == CloudAuth.basic ? s.username : '';
    if ({
      CloudProvider.oneDrive,
      CloudProvider.googleDrive,
      CloudProvider.dropbox,
    }.contains(s.provider)) {
      if (!RegExp(r'^[!-~]+$').hasMatch(s.token)) {
        throw CloudPullFailure.authorization;
      }
      final http = CloudHttp();
      try {
        final isDrop = s.provider == CloudProvider.dropbox;
        final url = switch (s.provider) {
          CloudProvider.dropbox => Uri.https(
            'api.dropboxapi.com',
            '/2/users/get_current_account',
          ),
          CloudProvider.oneDrive => Uri.https(
            'graph.microsoft.com',
            '/v1.0/me/drive/special/approot',
          ),
          _ => Uri.https('www.googleapis.com', '/drive/v3/about', {
            'fields': 'user(permissionId)',
          }),
        };
        final result = await http.request(
          url,
          method: isDrop ? 'POST' : 'GET',
          headers: {'authorization': 'Bearer ${s.token}'},
        );
        final owner = jsonDecode(utf8.decode(result.bytes));
        final id = switch (s.provider) {
          CloudProvider.dropbox => owner['account_id'],
          CloudProvider.oneDrive => owner['id'],
          _ => owner['user']?['permissionId'],
        };
        if (id is! String || id.isEmpty) throw CloudPullFailure.authorization;
        account = id;
      } finally {
        http.close();
      }
    }
    final id = sha256
        .convert(utf8.encode(jsonEncode([config, account])))
        .toString();
    final root = await getApplicationSupportDirectory();
    final dir = Directory('${root.path}/sync-v3/$id');
    final slot = 'replica:$id';
    var encoded = await _secure.read(key: slot);
    if (encoded == null) {
      if (await File('${dir.path}/checkpoint').exists()) {
        throw CloudPullFailure.unlock;
      }
      final random = Random.secure();
      final bytes = Uint8List.fromList(
        List.generate(32, (_) => random.nextInt(256)),
      );
      try {
        encoded = base64.encode(bytes);
        await _secure.write(key: slot, value: encoded);
      } finally {
        bytes.fillRange(0, bytes.length, 0);
      }
    }
    final key = base64.decode(encoded);
    if (key.length != 32) throw CloudPullFailure.unlock;
    return SyncProfile(id, dir.path, key);
  }
}
