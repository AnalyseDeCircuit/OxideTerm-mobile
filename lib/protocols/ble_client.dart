import 'dart:async';
import 'dart:typed_data';

import 'package:universal_ble/universal_ble.dart';

import '../workspace/ble_profile.dart';

enum BleFailure {
  permissionDenied,
  bluetoothOff,
  unsupported,
  scanFailed,
  deviceNotFound,
  connectFailed,
  serviceInvalid,
  inspectFailed,
  writeFailed,
  disconnected,
  deviceIdMismatch,
}

class BleException implements Exception {
  const BleException(this.failure);

  final BleFailure failure;

  @override
  String toString() => 'BleException($failure)';
}

class BleDeviceInfo {
  const BleDeviceInfo({
    required this.id,
    required this.name,
    this.rssi,
    this.services = const [],
  });

  final String id;
  final String name;
  final int? rssi;
  final List<String> services;

  String get displayName => name.trim().isEmpty ? id : name.trim();
}

class BleGattCharacteristicInfo {
  const BleGattCharacteristicInfo({
    required this.uuid,
    required this.canNotify,
    required this.canIndicate,
    required this.canWrite,
    required this.canWriteWithoutResponse,
  });

  final String uuid;
  final bool canNotify;
  final bool canIndicate;
  final bool canWrite;
  final bool canWriteWithoutResponse;
}

class BleGattServiceInfo {
  const BleGattServiceInfo({required this.uuid, required this.characteristics});

  final String uuid;
  final List<BleGattCharacteristicInfo> characteristics;

  bool get hasNotify =>
      characteristics.any((c) => c.canNotify || c.canIndicate);
  bool get hasWrite =>
      characteristics.any((c) => c.canWrite || c.canWriteWithoutResponse);
}

class BleChannelSelection {
  const BleChannelSelection({
    required this.serviceUuid,
    required this.notifyUuid,
    required this.writeUuid,
    required this.useIndicate,
    required this.withoutResponse,
  });

  final String serviceUuid;
  final String notifyUuid;
  final String writeUuid;
  final bool useIndicate;
  final bool withoutResponse;
}

final Map<String, Future<void>> _bleDeviceOperations = {};
final Map<String, BleConnection> _activeBleConnections = {};

String _bleDeviceKey(String deviceId) => deviceId.trim().toLowerCase();

// Serialize link lifecycle work per device because the plugin addresses
// connections by device id, so a late disconnect from an older link would
// otherwise tear down a newer connection.
Future<T> _runBleDeviceOperation<T>(
  String deviceId,
  Future<T> Function() action,
) {
  final key = _bleDeviceKey(deviceId);
  final previous = _bleDeviceOperations[key] ?? Future<void>.value();
  final gate = Completer<void>();
  final gateFuture = gate.future;
  _bleDeviceOperations[key] = gateFuture;
  return previous.then((_) => action()).whenComplete(() {
    if (!gate.isCompleted) gate.complete();
    if (identical(_bleDeviceOperations[key], gateFuture)) {
      _bleDeviceOperations.remove(key);
    }
  });
}

void _dropActiveBleConnection(BleConnection connection) {
  final key = _bleDeviceKey(connection._deviceId);
  if (identical(_activeBleConnections[key], connection)) {
    _activeBleConnections.remove(key);
  }
}

/// Picks the notify/write pair inside the configured GATT service.
///
/// Nordic UART Service characteristics win when present because most BLE
/// serial devices use that layout; other devices fall back to the first
/// characteristic with the required property.
BleChannelSelection? selectBleChannel(
  BleGattServiceInfo service, {
  bool preferWithoutResponse = true,
}) {
  final chars = service.characteristics;
  BleGattCharacteristicInfo? pickNotify() {
    final candidates = [
      ...chars.where((c) => c.canNotify),
      ...chars.where((c) => c.canIndicate && !c.canNotify),
    ];
    for (final c in candidates) {
      if (c.uuid == nordicUartNotifyUuid) return c;
    }
    return candidates.firstOrNull;
  }

  BleGattCharacteristicInfo? pickWrite() {
    final preferred = preferWithoutResponse
        ? chars.where((c) => c.canWriteWithoutResponse).toList()
        : chars.where((c) => c.canWrite).toList();
    final fallback = preferWithoutResponse
        ? chars.where((c) => c.canWrite && !c.canWriteWithoutResponse).toList()
        : chars.where((c) => c.canWriteWithoutResponse && !c.canWrite).toList();
    for (final group in [preferred, fallback]) {
      for (final c in group) {
        if (c.uuid == nordicUartWriteUuid) return c;
      }
      if (group.isNotEmpty) return group.first;
    }
    return null;
  }

  final notify = pickNotify();
  final write = pickWrite();
  if (notify == null || write == null) return null;
  return BleChannelSelection(
    serviceUuid: service.uuid,
    notifyUuid: notify.uuid,
    writeUuid: write.uuid,
    useIndicate: !notify.canNotify && notify.canIndicate,
    withoutResponse: write.canWriteWithoutResponse && preferWithoutResponse
        ? true
        : !write.canWrite,
  );
}

const _bleMinMtu = 23;
const _bleMaxMtu = 517;

int _bleWriteLimit(int mtu) => (mtu - 3).clamp(20, 512);

List<Uint8List> chunkBlePayload(Uint8List data, int mtu) {
  if (data.isEmpty) return const [];
  final size = _bleWriteLimit(mtu);
  final chunks = <Uint8List>[];
  for (var offset = 0; offset < data.length; offset += size) {
    final end = offset + size > data.length ? data.length : offset + size;
    chunks.add(Uint8List.sublistView(data, offset, end));
  }
  return chunks;
}

BleException _mapBleError(Object error, {bool scan = false}) {
  if (error is BleException) return error;
  if (error is UniversalBleException) {
    return switch (error.code) {
      UniversalBleErrorCode.bluetoothNotAllowed ||
      UniversalBleErrorCode.bluetoothUnauthorized ||
      UniversalBleErrorCode.accessDenied => const BleException(
        BleFailure.permissionDenied,
      ),
      UniversalBleErrorCode.bluetoothNotAvailable ||
      UniversalBleErrorCode.bluetoothNotEnabled => const BleException(
        BleFailure.bluetoothOff,
      ),
      UniversalBleErrorCode.notSupported ||
      UniversalBleErrorCode.notImplemented => const BleException(
        BleFailure.unsupported,
      ),
      UniversalBleErrorCode.scanFailed => const BleException(
        BleFailure.scanFailed,
      ),
      UniversalBleErrorCode.deviceNotFound => const BleException(
        BleFailure.deviceNotFound,
      ),
      UniversalBleErrorCode.serviceNotFound ||
      UniversalBleErrorCode.characteristicNotFound ||
      UniversalBleErrorCode.invalidServiceUuid ||
      UniversalBleErrorCode.invalidCharacteristicUuid => const BleException(
        BleFailure.serviceInvalid,
      ),
      UniversalBleErrorCode.writeFailed ||
      UniversalBleErrorCode.writeNotPermitted => const BleException(
        BleFailure.writeFailed,
      ),
      _ => BleException(
        scan ? BleFailure.scanFailed : BleFailure.connectFailed,
      ),
    };
  }
  return BleException(scan ? BleFailure.scanFailed : BleFailure.connectFailed);
}

class BleDiscovery {
  /// Requests Bluetooth permissions and verifies the radio is powered on.
  ///
  /// [fallback] names the failure reported for unclassified plugin errors so
  /// scan, inspect and connect attempts each keep their own context.
  static Future<void> ensureReady({
    BleFailure fallback = BleFailure.connectFailed,
  }) async {
    try {
      if (!await UniversalBle.hasPermissions(withAndroidFineLocation: false)) {
        await UniversalBle.requestPermissions(withAndroidFineLocation: false);
        if (!await UniversalBle.hasPermissions(
          withAndroidFineLocation: false,
        )) {
          throw const BleException(BleFailure.permissionDenied);
        }
      }
      final state = await UniversalBle.getBluetoothAvailabilityState();
      switch (state) {
        case AvailabilityState.poweredOn:
          return;
        case AvailabilityState.unauthorized:
          throw const BleException(BleFailure.permissionDenied);
        case AvailabilityState.unsupported:
          throw const BleException(BleFailure.unsupported);
        case AvailabilityState.poweredOff:
        case AvailabilityState.resetting:
        case AvailabilityState.unknown:
          throw const BleException(BleFailure.bluetoothOff);
      }
    } on BleException {
      rethrow;
    } catch (error) {
      final mapped = _mapBleError(error);
      throw mapped.failure == BleFailure.connectFailed
          ? BleException(fallback)
          : mapped;
    }
  }

  /// Lists the device's GATT services and leaves active links untouched.
  static Future<List<BleGattServiceInfo>> inspect(
    String deviceId, {
    Duration timeout = const Duration(seconds: 12),
  }) {
    final id = deviceId.trim();
    return _runBleDeviceOperation(id, () async {
      await ensureReady(fallback: BleFailure.inspectFailed);
      final mustConnect = _activeBleConnections[_bleDeviceKey(id)] == null;
      try {
        if (mustConnect) {
          try {
            await UniversalBle.connect(id, timeout: timeout);
          } catch (error) {
            throw _mapBleError(error);
          }
        }
        final services = await UniversalBle.discoverServices(
          id,
          timeout: timeout,
        );
        return [
          for (final service in services)
            BleGattServiceInfo(
              uuid: canonicalBleUuid(service.uuid) ?? service.uuid,
              characteristics: [
                for (final characteristic in service.characteristics)
                  BleGattCharacteristicInfo(
                    uuid:
                        canonicalBleUuid(characteristic.uuid) ??
                        characteristic.uuid,
                    canNotify: characteristic.properties.contains(
                      CharacteristicProperty.notify,
                    ),
                    canIndicate: characteristic.properties.contains(
                      CharacteristicProperty.indicate,
                    ),
                    canWrite: characteristic.properties.contains(
                      CharacteristicProperty.write,
                    ),
                    canWriteWithoutResponse: characteristic.properties.contains(
                      CharacteristicProperty.writeWithoutResponse,
                    ),
                  ),
              ],
            ),
        ];
      } catch (error) {
        if (error is BleException) rethrow;
        final mapped = _mapBleError(error);
        if (mapped.failure == BleFailure.connectFailed) {
          throw const BleException(BleFailure.inspectFailed);
        }
        throw mapped;
      } finally {
        if (mustConnect) {
          try {
            await UniversalBle.disconnect(
              id,
              timeout: const Duration(seconds: 5),
            );
          } catch (_) {
            // The inspection result remains valid even if disconnect times out.
          }
        }
      }
    });
  }
}

class BleScanner {
  final _devices = StreamController<BleDeviceInfo>.broadcast();
  final Map<String, String> _names = {};
  StreamSubscription<BleDevice>? _subscription;
  bool _scanning = false;
  bool _starting = false;
  bool _stopRequested = false;
  bool _disposed = false;

  Stream<BleDeviceInfo> get devices => _devices.stream;
  bool get scanning => _scanning;

  Future<void> start() async {
    if (_scanning || _starting || _disposed) return;
    _starting = true;
    _stopRequested = false;
    try {
      await BleDiscovery.ensureReady(fallback: BleFailure.scanFailed);
      if (_disposed || _stopRequested) return;
      _names.clear();
      _subscription ??= UniversalBle.scanStream.listen(
        (device) {
          if (_disposed) return;
          final name = (device.name ?? device.rawName ?? '').trim();
          if (name.isNotEmpty) _names[device.deviceId] = name;
          _devices.add(
            BleDeviceInfo(
              id: device.deviceId,
              name: name.isNotEmpty ? name : (_names[device.deviceId] ?? ''),
              rssi: device.rssi,
              services: device.services,
            ),
          );
        },
        onError: (Object error, StackTrace stack) {
          if (_disposed) return;
          _scanning = false;
          unawaited(_stopPlatformScan());
          final subscription = _subscription;
          _subscription = null;
          unawaited(subscription?.cancel());
          _devices.addError(_mapBleError(error, scan: true), stack);
        },
        onDone: () {
          if (_disposed) return;
          _scanning = false;
          _subscription = null;
          unawaited(_stopPlatformScan());
        },
      );
      try {
        await UniversalBle.startScan();
        if (_disposed || _stopRequested) {
          // A stop arrived while startScan was in flight; tear the platform
          // scan and its listener back down instead of leaving either alive.
          await _stopPlatformScan();
          await _subscription?.cancel();
          _subscription = null;
          return;
        }
        _scanning = true;
      } catch (error) {
        await _subscription?.cancel();
        _subscription = null;
        throw _mapBleError(error, scan: true);
      }
    } finally {
      _starting = false;
    }
  }

  Future<void> _stopPlatformScan() async {
    try {
      await UniversalBle.stopScan();
    } catch (_) {
      // Stopping an already stopped adapter must not surface as a scan error.
    }
  }

  Future<void> stop() async {
    final wasScanning = _scanning;
    _scanning = false;
    if (_starting) _stopRequested = true;
    if (wasScanning) await _stopPlatformScan();
    await _subscription?.cancel();
    _subscription = null;
  }

  Future<void> dispose() async {
    if (_disposed) return;
    await stop();
    _disposed = true;
    await _devices.close();
  }
}

/// Owns one live GATT link and serializes writes to a single characteristic.
class BleConnection {
  BleConnection._(
    this._deviceId,
    this._serviceUuid,
    this._selection,
    this._effectiveMtu,
  );

  // Terminal input is small; a backlog this large means the peripheral has
  // stalled, so further sends fail instead of queueing forever.
  static const _maxQueuedBytes = 64 * 1024;

  // Per-chunk GATT write budget. Without it a stalled peripheral holds the
  // write queue on the platform default (10s) per chunk.
  static const _writeTimeout = Duration(seconds: 5);

  final String _deviceId;
  final String _serviceUuid;
  final BleChannelSelection _selection;
  final int _effectiveMtu;

  int get effectiveMtu => _effectiveMtu;
  int get maxWritePayload => _bleWriteLimit(_effectiveMtu);

  /// True after an unsubscribe timed out with the native operation still in
  /// flight; subscribing again on this link could be disabled by that late
  /// unsubscribe, so callers need to reconnect instead.
  bool get notificationStateTainted => _notificationStateTainted;
  StreamSubscription<BleConnectionChange>? _connectionSub;
  StreamSubscription<Uint8List>? _valueSub;
  Future<void> _writes = Future.value();
  Future<void>? _teardownFuture;
  int _queuedBytes = 0;
  bool _established = false;
  bool _closed = false;
  bool _linkLost = false;
  bool _notificationStateTainted = false;

  static Future<BleConnection> connect(
    BleProfile profile, {
    required void Function(Uint8List data) onData,
    required void Function() onClosed,
    Duration timeout = const Duration(seconds: 15),
  }) {
    final deviceId = profile.deviceId.trim();
    final serviceUuid = profile.normalizedServiceUuid;
    return _runBleDeviceOperation(deviceId, () async {
      await BleDiscovery.ensureReady();
      final key = _bleDeviceKey(deviceId);
      final existing = _activeBleConnections[key];
      if (existing != null) {
        await existing._closeActiveUnderLock();
      }
      try {
        await UniversalBle.connect(deviceId, timeout: timeout);
      } catch (error) {
        throw _mapBleError(error);
      }
      BleConnection? connection;
      try {
        final services = await UniversalBle.discoverServices(
          deviceId,
          timeout: timeout,
        );
        final service = services
            .where((candidate) => candidate.uuid == serviceUuid)
            .firstOrNull;
        if (service == null) {
          throw const BleException(BleFailure.serviceInvalid);
        }
        final selection = selectBleChannel(
          BleGattServiceInfo(
            uuid: service.uuid,
            characteristics: [
              for (final characteristic in service.characteristics)
                BleGattCharacteristicInfo(
                  uuid: characteristic.uuid,
                  canNotify: characteristic.properties.contains(
                    CharacteristicProperty.notify,
                  ),
                  canIndicate: characteristic.properties.contains(
                    CharacteristicProperty.indicate,
                  ),
                  canWrite: characteristic.properties.contains(
                    CharacteristicProperty.write,
                  ),
                  canWriteWithoutResponse: characteristic.properties.contains(
                    CharacteristicProperty.writeWithoutResponse,
                  ),
                ),
            ],
          ),
          preferWithoutResponse: profile.writeWithoutResponse,
        );
        if (selection == null) {
          throw const BleException(BleFailure.serviceInvalid);
        }
        var effectiveMtu = _bleMinMtu;
        final requestedMtu = (profile.mtu ?? _bleMaxMtu).clamp(
          _bleMinMtu,
          _bleMaxMtu,
        );
        try {
          // The MTU probe gets only a slice of the connect budget: a device
          // whose MTU callback never returns must not stall an otherwise
          // healthy connection.
          final result = await UniversalBle.requestMtu(
            deviceId,
            requestedMtu,
            timeout: Duration(microseconds: timeout.inMicroseconds ~/ 5),
          );
          if (result >= _bleMinMtu) {
            effectiveMtu = result.clamp(_bleMinMtu, _bleMaxMtu);
          }
        } catch (_) {
          // Some platforms/devices reject or cannot report MTU; keep 23 so
          // byte streams remain safely fragmented.
        }
        final link = BleConnection._(
          deviceId,
          serviceUuid,
          selection,
          effectiveMtu,
        );
        connection = link;
        void handleLinkLost() {
          if (link._closed || link._linkLost) return;
          link._linkLost = true;
          // A disconnect during service discovery or subscription must abort
          // the in-flight attempt instead of registering a dead link.
          if (!link._established) return;
          link._closed = true;
          _dropActiveBleConnection(link);
          unawaited(link._teardown());
          // A stream error does not guarantee the peripheral actually dropped
          // the link; a stale platform connection would keep occupying a GATT
          // slot. The identity check keeps a queued reconnect's newer link
          // from being torn down by this cleanup.
          unawaited(
            _runBleDeviceOperation(deviceId, () async {
              if (_activeBleConnections[key] != null) return;
              try {
                await UniversalBle.disconnect(
                  deviceId,
                  timeout: const Duration(seconds: 5),
                );
              } catch (_) {
                // The link is already considered lost; cleanup stays silent.
              }
            }),
          );
          onClosed();
        }

        link._connectionSub = UniversalBle.connectionChangeStream(deviceId)
            .listen((change) {
              if (!change.isConnected) handleLinkLost();
            }, onError: (Object _) => handleLinkLost());
        link._valueSub =
            UniversalBle.characteristicValueStream(
              deviceId,
              selection.notifyUuid,
              serviceId: serviceUuid,
            ).listen((bytes) {
              if (!link._closed) onData(bytes);
            }, onError: (Object _) => handleLinkLost());
        if (link._linkLost) {
          throw const BleException(BleFailure.connectFailed);
        }
        if (selection.useIndicate) {
          await UniversalBle.subscribeIndications(
            deviceId,
            serviceUuid,
            selection.notifyUuid,
            timeout: timeout,
          );
        } else {
          await UniversalBle.subscribeNotifications(
            deviceId,
            serviceUuid,
            selection.notifyUuid,
            timeout: timeout,
          );
        }
        if (link._linkLost) {
          throw const BleException(BleFailure.connectFailed);
        }
        link._established = true;
        _activeBleConnections[key] = link;
        return link;
      } catch (error) {
        final failed = connection;
        if (failed != null) {
          failed._closed = true;
          _dropActiveBleConnection(failed);
          await failed._teardown();
        }
        try {
          await UniversalBle.disconnect(deviceId, timeout: timeout);
        } catch (_) {
          // The original failure is more useful than cleanup noise.
        }
        throw _mapBleError(error);
      }
    });
  }

  Future<void> send(Uint8List bytes, {Duration timeout = _writeTimeout}) {
    if (bytes.isEmpty) return Future.value();
    if (_closed) {
      return _linkLost
          ? Future.error(const BleException(BleFailure.disconnected))
          : Future.value();
    }
    if (_queuedBytes + bytes.length > _maxQueuedBytes) {
      return Future.error(const BleException(BleFailure.writeFailed));
    }
    _queuedBytes += bytes.length;
    final chunks = chunkBlePayload(bytes, _effectiveMtu);
    final task = _writes.then((_) async {
      for (final chunk in chunks) {
        if (_closed) {
          if (_linkLost) {
            throw const BleException(BleFailure.disconnected);
          }
          return;
        }
        try {
          await UniversalBle.write(
            _deviceId,
            _serviceUuid,
            _selection.writeUuid,
            chunk,
            withoutResponse: _selection.withoutResponse,
            timeout: timeout,
          );
        } catch (error) {
          final mapped = _mapBleError(error);
          // Unknown plugin failures while writing mean the write failed, not
          // that the link could not be established.
          throw mapped.failure == BleFailure.connectFailed
              ? const BleException(BleFailure.writeFailed)
              : mapped;
        }
      }
    });
    _writes = task.catchError((Object _) {});
    return task.whenComplete(() => _queuedBytes -= bytes.length);
  }

  Future<Uint8List> readCharacteristic(
    String serviceUuid,
    String characteristicUuid, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    if (_closed || _linkLost) {
      throw const BleException(BleFailure.disconnected);
    }
    try {
      final value = await UniversalBle.read(
        _deviceId,
        serviceUuid,
        characteristicUuid,
        timeout: timeout,
      );
      if (_closed || _linkLost) {
        throw const BleException(BleFailure.disconnected);
      }
      return value;
    } on BleException {
      rethrow;
    } catch (error) {
      throw _mapBleError(error);
    }
  }

  Future<void> writeCharacteristic(
    String serviceUuid,
    String characteristicUuid,
    Uint8List data, {
    bool withoutResponse = true,
    Duration timeout = const Duration(seconds: 5),
    bool Function()? isCancelled,
  }) {
    if (_closed || _linkLost) {
      return Future.error(const BleException(BleFailure.disconnected));
    }
    final chunks = chunkBlePayload(data, _effectiveMtu);
    final operation = Completer<void>();
    var timedOut = false;
    final stopwatch = Stopwatch()..start();
    late final Timer timer;
    void completeError(Object error, [StackTrace? stack]) {
      if (!operation.isCompleted) operation.completeError(error, stack);
    }

    timer = Timer(timeout, () {
      timedOut = true;
      completeError(TimeoutException('BLE write timed out', timeout));
    });
    final queued = _writes.then((_) async {
      if (timedOut || (isCancelled?.call() ?? false)) return;
      for (final chunk in chunks) {
        if (timedOut || (isCancelled?.call() ?? false)) return;
        final remaining = timeout - stopwatch.elapsed;
        if (remaining <= Duration.zero) {
          timedOut = true;
          completeError(TimeoutException('BLE write timed out', timeout));
          return;
        }
        if (_closed || _linkLost) {
          throw const BleException(BleFailure.disconnected);
        }
        try {
          await UniversalBle.write(
            _deviceId,
            serviceUuid,
            characteristicUuid,
            chunk,
            withoutResponse: withoutResponse,
            timeout: remaining,
          );
        } catch (error) {
          if (error is TimeoutException ||
              (error is UniversalBleException &&
                  error.code == UniversalBleErrorCode.operationTimeout)) {
            throw TimeoutException('BLE write timed out', timeout);
          }
          final mapped = _mapBleError(error);
          throw mapped.failure == BleFailure.connectFailed
              ? const BleException(BleFailure.writeFailed)
              : mapped;
        }
      }
    });
    unawaited(
      queued.then<void>(
        (_) {
          timer.cancel();
          if (!operation.isCompleted) operation.complete();
        },
        onError: (Object error, StackTrace stack) {
          timer.cancel();
          completeError(error, stack);
        },
      ),
    );
    _writes = queued.catchError((Object _) {});
    return operation.future;
  }

  Future<void> subscribeCharacteristic(
    String serviceUuid,
    String characteristicUuid, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    if (_closed || _linkLost || _notificationStateTainted) {
      throw const BleException(BleFailure.disconnected);
    }
    if (_isLinkNotifyCharacteristic(serviceUuid, characteristicUuid)) return;
    try {
      await UniversalBle.subscribeNotifications(
        _deviceId,
        serviceUuid,
        characteristicUuid,
        timeout: timeout,
      );
    } on BleException {
      rethrow;
    } catch (error) {
      throw _mapBleError(error);
    }
  }

  Future<bool> unsubscribeCharacteristic(
    String serviceUuid,
    String characteristicUuid, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    if (_closed || _linkLost || _notificationStateTainted) return true;
    // The link itself owns this notification subscription; extra consumers
    // must not disable the terminal stream when they detach.
    if (_isLinkNotifyCharacteristic(serviceUuid, characteristicUuid)) {
      return true;
    }
    try {
      await UniversalBle.unsubscribe(
        _deviceId,
        serviceUuid,
        characteristicUuid,
        timeout: timeout,
      );
      return true;
    } catch (error) {
      final timedOut =
          error is TimeoutException ||
          (error is UniversalBleException &&
              error.code == UniversalBleErrorCode.operationTimeout);
      if (timedOut) {
        _notificationStateTainted = true;
        return false;
      }
      // The platform rejected cleanup outright, so no late unsubscribe is in
      // flight; teardown can be considered finished.
      return true;
    }
  }

  bool _isLinkNotifyCharacteristic(
    String serviceUuid,
    String characteristicUuid,
  ) {
    final service = canonicalBleUuid(serviceUuid) ?? serviceUuid;
    final characteristic =
        canonicalBleUuid(characteristicUuid) ?? characteristicUuid;
    final linkService = canonicalBleUuid(_serviceUuid) ?? _serviceUuid;
    final linkNotify =
        canonicalBleUuid(_selection.notifyUuid) ?? _selection.notifyUuid;
    return service == linkService && characteristic == linkNotify;
  }

  Stream<Uint8List> characteristicValues(
    String serviceUuid,
    String characteristicUuid,
  ) => UniversalBle.characteristicValueStream(
    _deviceId,
    characteristicUuid,
    serviceId: serviceUuid,
  );

  Future<void> _teardown() => _teardownFuture ??= _teardownSubscriptions();

  Future<void> _teardownSubscriptions() async {
    final values = _valueSub;
    _valueSub = null;
    await values?.cancel();
    final connection = _connectionSub;
    _connectionSub = null;
    await connection?.cancel();
  }

  Future<void> _closeActiveUnderLock() async {
    _closed = true;
    _dropActiveBleConnection(this);
    await _teardown();
    await _writes.catchError((Object _) {});
    try {
      await UniversalBle.disconnect(
        _deviceId,
        timeout: const Duration(seconds: 5),
      );
    } catch (_) {
      // Closing a link that the peripheral already dropped is a success.
    }
  }

  Future<void> close() {
    _closed = true;
    final teardown = _teardown();
    return _runBleDeviceOperation(_deviceId, () async {
      await teardown;
      await _writes.catchError((Object _) {});
      final key = _bleDeviceKey(_deviceId);
      if (!identical(_activeBleConnections[key], this)) return;
      _activeBleConnections.remove(key);
      try {
        await UniversalBle.disconnect(
          _deviceId,
          timeout: const Duration(seconds: 5),
        );
      } catch (_) {
        // Closing a link that the peripheral already dropped is a success.
      }
    });
  }
}
