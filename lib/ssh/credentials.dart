import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:pinenacl/ed25519.dart' as ed;
import 'package:uuid/uuid.dart';

import '../workspace/host_profile.dart';
import '../workspace/session_info.dart';

enum KeyMaterialFailure { invalid, unlock, cancelled, missing, storage }

class StoredKey {
  StoredKey(this.info, this.publicKey, this.signatureType);
  final PrivateKeyInfo info;
  final String publicKey, signatureType;
  Map<String, Object> toJson() => {
    'id': info.id,
    'name': info.name,
    'algorithm': info.algorithm,
    'fingerprint': info.fingerprint,
    'encrypted': info.encrypted,
    'passphraseSaved': info.passphraseSaved,
    'publicKey': publicKey,
    'signatureType': signatureType,
  };
  factory StoredKey.fromJson(Map<String, dynamic> value) => StoredKey(
    PrivateKeyInfo(
      id: value['id'] as String,
      name: value['name'] as String,
      algorithm: value['algorithm'] as String,
      fingerprint: value['fingerprint'] as String,
      encrypted: value['encrypted'] as bool,
      passphraseSaved: value['passphraseSaved'] as bool,
    ),
    value['publicKey'] as String,
    value['signatureType'] as String,
  );
}

Map<String, String> _parseKey((String, String) input) {
  try {
    final pairs = SSHKeyPair.fromPem(
      input.$1,
      input.$2.isEmpty ? null : input.$2,
    );
    if (pairs.length != 1) throw KeyMaterialFailure.invalid;
    final pair = pairs.single;
    final public = pair.toPublicKey().encode();
    var algorithm = pair.name == 'ssh-ed25519' ? 'Ed25519' : pair.name;
    if (pair.name == 'ssh-rsa') {
      final data = ByteData.sublistView(public);
      var offset = 4 + data.getUint32(0);
      offset += 4 + data.getUint32(offset);
      var length = data.getUint32(offset);
      offset += 4;
      while (public[offset] == 0 && length > 1) {
        offset++;
        length--;
      }
      algorithm = 'RSA ${(length - 1) * 8 + public[offset].bitLength}';
    } else if (pair.name.startsWith('ecdsa-sha2-nistp')) {
      algorithm = 'ECDSA P-${pair.name.substring('ecdsa-sha2-nistp'.length)}';
    }
    return {
      'public': base64Encode(public),
      'type': pair.type,
      'algorithm': algorithm,
      'fingerprint':
          'SHA256:${base64Encode(sha256.convert(public).bytes).replaceAll('=', '')}',
    };
  } catch (_) {
    throw KeyMaterialFailure.invalid;
  }
}

String _generateKey(String passphrase) {
  final key = ed.SigningKey.generate();
  return OpenSSHEd25519KeyPair(
    key.verifyKey.asTypedList,
    key.asTypedList,
    '',
  ).toPem(passphrase: passphrase.isEmpty ? null : passphrase);
}

SSHSignature _signKey((String, String, Uint8List) input) {
  try {
    return SSHKeyPair.fromPem(
      input.$1,
      input.$2.isEmpty ? null : input.$2,
    ).single.sign(input.$3);
  } catch (_) {
    throw KeyMaterialFailure.unlock;
  }
}

class _PublicKey implements SSHHostKey {
  _PublicKey(this.bytes);
  final Uint8List bytes;
  @override
  Uint8List encode() => bytes;
}

/// Private material is fetched only when signing, never when listing keys.
class Credentials extends ChangeNotifier {
  Credentials({
    this.storage = const FlutterSecureStorage(
      iOptions: IOSOptions(
        accessibility: KeychainAccessibility.unlocked_this_device,
        accountName: 'com.oxideterm.mobile.credentials',
      ),
      aOptions: AndroidOptions(),
    ),
  });
  final FlutterSecureStorage storage;
  List<StoredKey> _keys = [];
  List<PrivateKeyInfo> get keys =>
      _keys.map((k) => k.info).toList(growable: false);
  Future<void> _pending = Future.value();
  bool _disposed = false;
  Future<void> load() async {
    final json = await storage.read(key: 'key-index');
    _keys = json == null
        ? []
        : (jsonDecode(json) as List)
              .map((v) => StoredKey.fromJson(v as Map<String, dynamic>))
              .toList();
    _notify();
  }

  Future<void> _serial(Future<void> Function() operation) {
    final result = _pending.then((_) => operation());
    _pending = result.catchError((Object _) {});
    return result;
  }

  Future<void> _index(List<StoredKey> keys) async {
    await storage.write(
      key: 'key-index',
      value: jsonEncode(keys.map((k) => k.toJson()).toList()),
    );
    _keys = keys;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> importKey({
    required String name,
    required String material,
    String passphrase = '',
    bool remember = false,
    bool generate = false,
  }) async {
    try {
      if (generate) material = await compute(_generateKey, passphrase);
      final parsed = await compute(_parseKey, (material, passphrase));
      final encrypted = SSHKeyPair.isEncryptedPem(material);
      final id = const Uuid().v4();
      final key = StoredKey(
        PrivateKeyInfo(
          id: id,
          name: name.trim().isEmpty ? parsed['algorithm']! : name.trim(),
          algorithm: parsed['algorithm']!,
          fingerprint: parsed['fingerprint']!,
          encrypted: encrypted,
          passphraseSaved: encrypted && remember && passphrase.isNotEmpty,
        ),
        parsed['public']!,
        parsed['type']!,
      );
      await _serial(() async {
        await storage.write(
          key: 'private:$id',
          value: jsonEncode({
            'pem': material,
            'passphrase': key.info.passphraseSaved ? passphrase : null,
          }),
        );
        try {
          await _index([..._keys, key]);
        } catch (_) {
          await storage.delete(key: 'private:$id');
          rethrow;
        }
      });
    } finally {
      material = '';
      passphrase = '';
    }
  }

  Future<void> rename(String id, String name) => _serial(() async {
    if (name.trim().isEmpty) return;
    await _index([
      for (final key in _keys)
        StoredKey(
          PrivateKeyInfo(
            id: key.info.id,
            name: key.info.id == id ? name.trim() : key.info.name,
            algorithm: key.info.algorithm,
            fingerprint: key.info.fingerprint,
            encrypted: key.info.encrypted,
            passphraseSaved: key.info.passphraseSaved,
          ),
          key.publicKey,
          key.signatureType,
        ),
    ]);
  });

  Future<void> remove(String id) => _serial(() async {
    await storage.delete(key: 'private:$id');
    await _index(_keys.where((k) => k.info.id != id).toList());
  });

  Future<void> clearPassphrase(String id) => _serial(() async {
    final raw = await storage.read(key: 'private:$id');
    if (raw == null) throw KeyMaterialFailure.missing;
    final data = jsonDecode(raw) as Map<String, dynamic>;
    data['passphrase'] = null;
    await storage.write(key: 'private:$id', value: jsonEncode(data));
    await _index([
      for (final key in _keys)
        StoredKey(
          PrivateKeyInfo(
            id: key.info.id,
            name: key.info.name,
            algorithm: key.info.algorithm,
            fingerprint: key.info.fingerprint,
            encrypted: key.info.encrypted,
            passphraseSaved: key.info.id == id
                ? false
                : key.info.passphraseSaved,
          ),
          key.publicKey,
          key.signatureType,
        ),
    ]);
  });

  int _passwordRevision = 0;
  int get passwordRevision => _passwordRevision;

  Future<void> savePassword(HostProfile host, String? password) =>
      _serial(() async {
        await _writePassword(host, password);
        _passwordRevision++;
      });

  Future<void> _writePassword(HostProfile host, String? password) async {
    if (password == null) {
      await storage.delete(key: 'password:${host.id}');
      return;
    }
    await storage.write(
      key: 'password:${host.id}',
      value: jsonEncode({
        'address': host.address,
        'port': host.port,
        'username': host.username,
        'password': password,
      }),
    );
  }

  Future<String?> password(HostProfile host) async {
    await _pending;
    final raw = await storage.read(key: 'password:${host.id}');
    if (raw == null) return null;
    final data = jsonDecode(raw) as Map<String, dynamic>;
    return data['address'] == host.address &&
            data['port'] == host.port &&
            data['username'] == host.username
        ? data['password'] as String
        : null;
  }

  Future<void> saveProxyPassword(String hostId, String? password) =>
      _serial(() async {
        final key = 'proxy_password:$hostId';
        if (password == null || password.isEmpty) {
          await storage.delete(key: key);
        } else {
          await storage.write(key: key, value: password);
        }
      });

  Future<String?> proxyPassword(String hostId) async {
    await _pending;
    return storage.read(key: 'proxy_password:$hostId');
  }

  /// Serialize with interactive saves. An upload must still describe the
  /// reviewed passwords, even if the workspace itself has not changed.
  Future<void> applyPasswords(
    int revision,
    Map<HostProfile, String?> changes,
    Future<void> Function() persist, {
    bool addOnly = false,
  }) => _serial(() async {
    if (revision != _passwordRevision) throw StateError('Refresh passwords');
    final previous = <String, String?>{};
    try {
      for (final entry in changes.entries) {
        final key = 'password:${entry.key.id}';
        if (previous.containsKey(key)) {
          throw StateError('Duplicate password slot');
        }
        final raw = await storage.read(key: key);
        if (addOnly && raw != null) {
          throw StateError('Password slot already in use');
        }
        previous[key] = raw;
        await _writePassword(entry.key, entry.value);
      }
      await persist();
      if (changes.isNotEmpty) _passwordRevision++;
    } catch (_) {
      await Future.wait(
        previous.entries.map((entry) async {
          if (entry.value == null) {
            await storage.delete(key: entry.key);
          } else {
            await storage.write(key: entry.key, value: entry.value);
          }
        }),
      );
      rethrow;
    } finally {
      previous.clear();
    }
  });

  SSHIdentity identity(
    String id,
    Future<(String, bool)?> Function(PrivateKeyInfo, bool) prompt,
    bool Function() current, {
    void Function(KeyMaterialFailure)? onFailure,
  }) {
    final key = _keys.where((k) => k.info.id == id).firstOrNull;
    if (key == null) throw KeyMaterialFailure.missing;
    return SSHIdentity.custom(
      type: key.signatureType,
      publicKey: _PublicKey(base64Decode(key.publicKey)),
      shouldProbe: true,
      signer: (bytes) async {
        var failed = false;
        final data = <String, dynamic>{};
        String? secret;
        try {
          var raw = await storage.read(key: 'private:$id');
          if (raw == null) throw KeyMaterialFailure.missing;
          data.addAll(jsonDecode(raw) as Map<String, dynamic>);
          raw = null;
          secret = data['passphrase'] as String?;
          while (current()) {
            var remember = false;
            if (key.info.encrypted && secret == null) {
              final answer = await prompt(key.info, failed);
              if (answer == null || !current()) {
                throw KeyMaterialFailure.cancelled;
              }
              secret = answer.$1;
              remember = answer.$2;
            }
            try {
              final signature = await compute(_signKey, (
                data['pem'] as String,
                secret ?? '',
                bytes,
              ));
              if (!current()) throw KeyMaterialFailure.cancelled;
              if (remember) {
                data['passphrase'] = secret;
                await _serial(() async {
                  if (!current()) throw KeyMaterialFailure.cancelled;
                  if (!_keys.any((k) => k.info.id == id)) {
                    throw KeyMaterialFailure.missing;
                  }
                  await storage.write(
                    key: 'private:$id',
                    value: jsonEncode(data),
                  );
                  await _index([
                    for (final k in _keys)
                      k.info.id != id
                          ? k
                          : StoredKey(
                              PrivateKeyInfo(
                                id: id,
                                name: k.info.name,
                                algorithm: k.info.algorithm,
                                fingerprint: k.info.fingerprint,
                                encrypted: true,
                                passphraseSaved: true,
                              ),
                              k.publicKey,
                              k.signatureType,
                            ),
                  ]);
                });
              }
              secret = null;
              data.clear();
              return signature;
            } on KeyMaterialFailure catch (error) {
              if (error != KeyMaterialFailure.unlock || !key.info.encrypted) {
                rethrow;
              }
              failed = true;
              secret = null;
            }
          }
          secret = null;
          data.clear();
          throw KeyMaterialFailure.cancelled;
        } catch (error) {
          final failure = error is KeyMaterialFailure
              ? error
              : KeyMaterialFailure.storage;
          onFailure?.call(failure);
          throw failure;
        } finally {
          secret = null;
          data.clear();
        }
      },
    );
  }

  String publicKey(String id) {
    final key = _keys.firstWhere((k) => k.info.id == id);
    return '${SSHHostKey.getType(base64Decode(key.publicKey))} ${key.publicKey}';
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
