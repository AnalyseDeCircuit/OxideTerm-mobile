import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/services.dart' show MethodCall, SystemChannels;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxideterm_mobile/app.dart';
import 'package:oxideterm_mobile/cloud_sync/workspace_sync.dart';
import 'package:oxideterm_mobile/design/page_parts.dart';
import 'package:oxideterm_mobile/l10n/generated/app_localizations.dart';
import 'package:oxideterm_mobile/protocols/ble_client.dart';
import 'package:oxideterm_mobile/protocols/microcon_helper.dart';
import 'package:oxideterm_mobile/screens/app_shell.dart';
import 'package:oxideterm_mobile/screens/ble_editor.dart';
import 'package:oxideterm_mobile/screens/host_editor.dart';
import 'package:oxideterm_mobile/screens/protocol_editors.dart';
import 'package:oxideterm_mobile/settings/app_settings.dart';
import 'package:oxideterm_mobile/ssh/connections.dart';
import 'package:oxideterm_mobile/ssh/known_hosts.dart';
import 'package:oxideterm_mobile/workspace/ble_profile.dart';
import 'package:oxideterm_mobile/workspace/host_profile.dart';
import 'package:oxideterm_mobile/workspace/session_info.dart';
import 'package:oxideterm_mobile/workspace/workspace.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:universal_ble/universal_ble.dart';

const _deviceId = 'c0:aa:bb:cc:dd:ee';
const _serviceId = nordicUartServiceUuid;

BleProfile _profile() => const BleProfile(
  id: 'b1',
  name: 'Bridge',
  deviceId: _deviceId,
  deviceName: 'Bridge',
  serviceUuid: _serviceId,
);

BleService _uartService() => BleService(_serviceId, [
  BleCharacteristic(nordicUartNotifyUuid, [CharacteristicProperty.notify], []),
  BleCharacteristic(nordicUartWriteUuid, [
    CharacteristicProperty.write,
    CharacteristicProperty.writeWithoutResponse,
  ], []),
]);

class _FakeBlePlatform extends UniversalBlePlatform {
  final _connected = <String>{};
  final _scanController = StreamController<BleDevice>.broadcast();
  int connectCalls = 0;
  int disconnectCalls = 0;
  int startScanCalls = 0;
  int stopScanCalls = 0;
  bool failSubscribe = false;
  Completer<void>? subscribeGate;
  Completer<void>? unsubscribeGate;
  Object? discoverError;
  Object? availabilityError;
  List<BleService>? discoveredServices;
  Object? writeError;
  Completer<void>? writeGate;
  Completer<void>? scanGate;
  Completer<void>? readyGate;
  Uint8List? readValueData;
  int readCalls = 0;
  final mtuRequests = <int>[];
  int? mtuResult;
  Object? mtuError;
  Completer<void>? mtuGate;
  final notifiableCalls =
      <({String service, String characteristic, BleInputProperty property})>[];
  final writes = <Uint8List>[];

  @override
  Stream<BleDevice> get scanStream => _scanController.stream;

  @override
  Future<bool> hasPermissions({bool withAndroidFineLocation = false}) async =>
      true;

  @override
  Future<AvailabilityState> getBluetoothAvailabilityState() async {
    final gate = readyGate;
    if (gate != null) await gate.future;
    final error = availabilityError;
    if (error != null) throw error;
    return AvailabilityState.poweredOn;
  }

  @override
  Future<void> startScan({
    ScanFilter? scanFilter,
    PlatformConfig? platformConfig,
  }) async {
    startScanCalls++;
    final gate = scanGate;
    if (gate != null) await gate.future;
  }

  @override
  Future<void> stopScan() async {
    stopScanCalls++;
  }

  @override
  Future<bool> isScanning() async => false;

  void emitScanDevice(BleDevice device) => _scanController.add(device);

  void emitScanError(Object error) => _scanController.addError(error);

  void emitConnectionChange(String deviceId, bool connected) =>
      updateConnection(deviceId, connected);

  Future<void> dispose() => _scanController.close();

  @override
  Future<BleConnectionState> getConnectionState(String deviceId) async =>
      _connected.contains(deviceId.toLowerCase())
      ? BleConnectionState.connected
      : BleConnectionState.disconnected;

  @override
  Future<void> connect(
    String deviceId, {
    Duration? connectionTimeout,
    bool autoConnect = false,
    ConnectionPlatformConfig? platformConfig,
  }) async {
    connectCalls++;
    _connected.add(deviceId.toLowerCase());
    scheduleMicrotask(() => updateConnection(deviceId, true));
  }

  @override
  Future<void> disconnect(String deviceId) async {
    disconnectCalls++;
    _connected.remove(deviceId.toLowerCase());
    scheduleMicrotask(() => updateConnection(deviceId, false));
  }

  @override
  Future<List<BleService>> discoverServices(
    String deviceId,
    bool withDescriptors, {
    DiscoverServicesPlatformConfig? platformConfig,
  }) async {
    final error = discoverError;
    if (error != null) throw error;
    return discoveredServices ?? [_uartService()];
  }

  @override
  Future<void> setNotifiable(
    String deviceId,
    String service,
    String characteristic,
    BleInputProperty bleInputProperty,
  ) async {
    notifiableCalls.add((
      service: service,
      characteristic: characteristic,
      property: bleInputProperty,
    ));
    if (bleInputProperty == BleInputProperty.disabled) {
      final gate = unsubscribeGate;
      if (gate != null) await gate.future;
      return;
    }
    if (failSubscribe) throw StateError('subscribe failed');
    final gate = subscribeGate;
    if (gate != null) await gate.future;
  }

  @override
  Future<int> requestMtu(String deviceId, int expectedMtu) async {
    mtuRequests.add(expectedMtu);
    final error = mtuError;
    if (error != null) throw error;
    final gate = mtuGate;
    if (gate != null) await gate.future;
    return mtuResult ?? expectedMtu;
  }

  @override
  Future<Uint8List> readValue(
    String deviceId,
    String service,
    String characteristic, {
    Duration? timeout,
  }) async {
    readCalls++;
    return readValueData ?? Uint8List(0);
  }

  @override
  Future<void> writeValue(
    String deviceId,
    String service,
    String characteristic,
    Uint8List value,
    BleOutputProperty bleOutputProperty,
  ) async {
    final error = writeError;
    if (error != null) throw error;
    writes.add(Uint8List.fromList(value));
    final gate = writeGate;
    if (gate != null) await gate.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _FakeBlePlatform platform;

  setUp(() {
    platform = _FakeBlePlatform();
    UniversalBle.setInstance(platform);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
  });

  tearDown(() async {
    debugDefaultTargetPlatformOverride = null;
    await platform.dispose();
  });

  test(
    'failed connection setup cancels subscriptions and stays silent',
    () async {
      platform.failSubscribe = true;
      var closed = 0;
      await expectLater(
        BleConnection.connect(
          _profile(),
          onData: (_) {},
          onClosed: () => closed++,
        ),
        throwsA(
          isA<BleException>().having(
            (error) => error.failure,
            'failure',
            BleFailure.connectFailed,
          ),
        ),
      );
      await pumpEventQueue();
      expect(platform.disconnectCalls, 1);
      expect(closed, 0);

      platform.failSubscribe = false;
      final link = await BleConnection.connect(
        _profile(),
        onData: (_) {},
        onClosed: () => closed++,
      );
      expect(platform.connectCalls, 2);
      await link.close();
    },
  );

  test('a disconnect during notification or indication subscription aborts the attempt and allows retry', () async {
    var closed = 0;
    for (final indicate in [false, true]) {
      final gate = Completer<void>();
      platform
        ..subscribeGate = gate
        ..discoveredServices = [
          BleService(_serviceId, [
            BleCharacteristic(nordicUartNotifyUuid, [
              indicate
                  ? CharacteristicProperty.indicate
                  : CharacteristicProperty.notify,
            ], []),
            BleCharacteristic(nordicUartWriteUuid, [
              CharacteristicProperty.write,
            ], []),
          ]),
        ];
      final connects = platform.connectCalls;
      final disconnects = platform.disconnectCalls;
      final attempt = BleConnection.connect(
        _profile(),
        onData: (_) {},
        onClosed: () => closed++,
      );
      await pumpEventQueue();
      expect(platform.connectCalls, connects + 1);
      platform.emitConnectionChange(_deviceId, false);
      await pumpEventQueue();
      gate.complete();
      await expectLater(
        attempt,
        throwsA(
          isA<BleException>().having(
            (error) => error.failure,
            'failure',
            BleFailure.connectFailed,
          ),
        ),
      );
      await pumpEventQueue();
      expect(closed, 0);
      expect(platform.disconnectCalls, disconnects + 1);
      platform.emitConnectionChange(_deviceId, false);
      await pumpEventQueue();
      expect(platform.disconnectCalls, disconnects + 1);
    }

    platform
      ..subscribeGate = null
      ..discoveredServices = null;
    final disconnects = platform.disconnectCalls;
    final link = await BleConnection.connect(
      _profile(),
      onData: (_) {},
      onClosed: () => closed++,
    );
    expect(platform.disconnectCalls, disconnects);
    await link.send(Uint8List.fromList([0x61]));
    expect(platform.writes.single, [0x61]);
    await link.close();
    expect(closed, 0);
  });

  test(
    'connect always negotiates effective MTU and uses it for writes',
    () async {
      platform.mtuResult = 185;
      final link = await BleConnection.connect(
        _profile(),
        onData: (_) {},
        onClosed: () {},
      );
      expect(platform.mtuRequests, [517]);
      expect(link.effectiveMtu, 185);
      expect(link.maxWritePayload, 182);
      final payload = Uint8List.fromList(List.filled(60, 0x61));
      await link.send(payload);
      expect(platform.writes, hasLength(1));
      expect(platform.writes.single, payload);
      await link.close();
    },
  );

  test(
    'explicit MTU request failure falls back to 23 and chunks at 20 bytes',
    () async {
      platform.mtuError = StateError('mtu rejected');
      final link = await BleConnection.connect(
        const BleProfile(
          id: 'b1',
          name: 'Bridge',
          deviceId: _deviceId,
          deviceName: 'Bridge',
          serviceUuid: _serviceId,
          mtu: 247,
        ),
        onData: (_) {},
        onClosed: () {},
      );
      expect(platform.mtuRequests, [247]);
      expect(link.effectiveMtu, 23);
      expect(link.maxWritePayload, 20);
      await link.send(Uint8List.fromList(List.filled(45, 0x62)));
      expect(platform.writes.map((chunk) => chunk.length).toList(), [
        20,
        20,
        5,
      ]);
      await link.close();
    },
  );

  test(
    'writeCharacteristic bounds queue wait with the total timeout',
    () async {
      final link = await BleConnection.connect(
        _profile(),
        onData: (_) {},
        onClosed: () {},
      );
      final gate = Completer<void>();
      platform.writeGate = gate;
      addTearDown(link.close);
      addTearDown(() {
        if (!gate.isCompleted) gate.complete();
      });
      await expectLater(
        link.writeCharacteristic(
          _serviceId,
          nordicUartWriteUuid,
          Uint8List.fromList([0x01]),
          timeout: const Duration(milliseconds: 50),
        ),
        throwsA(isA<TimeoutException>()),
      );
      await expectLater(
        link.writeCharacteristic(
          _serviceId,
          nordicUartWriteUuid,
          Uint8List.fromList([0x02]),
          timeout: const Duration(milliseconds: 50),
        ),
        throwsA(isA<TimeoutException>()),
      );
      gate.complete();
      await pumpEventQueue();
      await link.close();
    },
  );

  test('a timed-out characteristic write keeps the send queue behind earlier chunks', () async {
    final link = await BleConnection.connect(
      _profile(),
      onData: (_) {},
      onClosed: () {},
    );
    final gate = Completer<void>();
    platform.writeGate = gate;
    addTearDown(link.close);
    addTearDown(() {
      if (!gate.isCompleted) gate.complete();
    });
    final first = link.send(Uint8List.fromList([0x61]));
    await pumpEventQueue();
    expect(platform.writes, hasLength(1));
    await expectLater(
      link.writeCharacteristic(
        _serviceId,
        nordicUartWriteUuid,
        Uint8List.fromList([0x02]),
        timeout: const Duration(milliseconds: 50),
      ),
      throwsA(isA<TimeoutException>()),
    );
    final later = link.send(Uint8List.fromList([0x62]));
    await pumpEventQueue();
    expect(platform.writes, hasLength(1));
    gate.complete();
    await first;
    await later;
    expect(platform.writes.map((chunk) => chunk.single).toList(), [0x61, 0x62]);
  });

  test(
    'link notify guard matches characteristic UUIDs case-insensitively',
    () async {
      final link = await BleConnection.connect(
        _profile(),
        onData: (_) {},
        onClosed: () {},
      );
      final before = platform.notifiableCalls.length;
      await link.subscribeCharacteristic(
        _serviceId.toUpperCase(),
        nordicUartNotifyUuid.toUpperCase(),
      );
      await link.unsubscribeCharacteristic(
        _serviceId.toUpperCase(),
        nordicUartNotifyUuid.toUpperCase(),
      );
      expect(platform.notifiableCalls.length, before);
      await link.close();
    },
  );

  test(
    'unsubscribeCharacteristic bounds a hung platform unsubscribe',
    () async {
      final link = await BleConnection.connect(
        _profile(),
        onData: (_) {},
        onClosed: () {},
      );
      final gate = Completer<void>();
      platform.unsubscribeGate = gate;
      addTearDown(() {
        if (!gate.isCompleted) gate.complete();
      });
      final cleaned = await link.unsubscribeCharacteristic(
        _serviceId,
        microConStatusUuid,
        timeout: const Duration(milliseconds: 50),
      );
      expect(cleaned, isFalse);
      expect(link.notificationStateTainted, isTrue);
      final before = platform.notifiableCalls.length;
      await expectLater(
        link.subscribeCharacteristic(_serviceId, microConStatusUuid),
        throwsA(
          isA<BleException>().having(
            (error) => error.failure,
            'failure',
            BleFailure.disconnected,
          ),
        ),
      );
      expect(platform.notifiableCalls.length, before);
      await link.close();
    },
  );

  test(
    'a hung MTU callback falls back within a slice of the connect timeout',
    () async {
      final gate = Completer<void>();
      platform.mtuGate = gate;
      addTearDown(() {
        if (!gate.isCompleted) gate.complete();
      });
      final link = await BleConnection.connect(
        _profile(),
        onData: (_) {},
        onClosed: () {},
        timeout: const Duration(milliseconds: 200),
      );
      expect(link.effectiveMtu, 23);
      await link.close();
    },
  );

  test('send fails a stalled write once its timeout elapses', () async {
    final link = await BleConnection.connect(
      _profile(),
      onData: (_) {},
      onClosed: () {},
    );
    final gate = Completer<void>();
    platform.writeGate = gate;
    addTearDown(() {
      if (!gate.isCompleted) gate.complete();
    });
    await expectLater(
      link.send(
        Uint8List.fromList([0x41]),
        timeout: const Duration(milliseconds: 50),
      ),
      throwsA(
        isA<BleException>().having(
          (error) => error.failure,
          'failure',
          BleFailure.writeFailed,
        ),
      ),
    );
    await link.close();
  });

  test('a lost link releases the stale platform connection', () async {
    var closed = 0;
    final link = await BleConnection.connect(
      _profile(),
      onData: (_) {},
      onClosed: () => closed++,
    );
    // The peripheral (or a plugin glitch) reports a disconnect without any
    // local close call; the stale GATT link must still be released.
    platform.emitConnectionChange(_deviceId, false);
    await pumpEventQueue();
    expect(closed, 1);
    expect(platform.disconnectCalls, 1);

    // The closed link stays inert: further events trigger nothing.
    platform.emitConnectionChange(_deviceId, false);
    await pumpEventQueue();
    expect(closed, 1);
    expect(platform.disconnectCalls, 1);
    await link.close();
    expect(platform.disconnectCalls, 1);
  });

  test(
    'closing a replaced link never disconnects the newer connection',
    () async {
      final first = await BleConnection.connect(
        _profile(),
        onData: (_) {},
        onClosed: () {},
      );
      final second = await BleConnection.connect(
        _profile(),
        onData: (_) {},
        onClosed: () {},
      );
      expect(platform.disconnectCalls, 1);

      await first.close();
      expect(platform.disconnectCalls, 1);

      await second.close();
      expect(platform.disconnectCalls, 2);
    },
  );

  test('close waits for an in-flight write before disconnecting', () async {
    final link = await BleConnection.connect(
      _profile(),
      onData: (_) {},
      onClosed: () {},
    );
    final gate = Completer<void>();
    platform.writeGate = gate;
    final sendFuture = link.send(Uint8List.fromList([0x61]));
    await pumpEventQueue();
    expect(platform.writes, hasLength(1));

    var closed = false;
    final closeFuture = link.close().then((_) => closed = true);
    await pumpEventQueue();
    expect(closed, isFalse);
    expect(platform.disconnectCalls, 0);

    gate.complete();
    await sendFuture;
    await closeFuture;
    expect(platform.disconnectCalls, 1);
  });

  test('link loss fails queued sends instead of reporting success', () async {
    final link = await BleConnection.connect(
      _profile(),
      onData: (_) {},
      onClosed: () {},
    );
    final gate = Completer<void>();
    platform.writeGate = gate;
    final first = link.send(Uint8List.fromList([0x61]));
    await pumpEventQueue();
    final queued = link.send(Uint8List.fromList([0x62]));
    platform.emitConnectionChange(_deviceId, false);
    await pumpEventQueue();
    gate.complete();
    await first;
    await expectLater(
      queued,
      throwsA(
        isA<BleException>().having(
          (error) => error.failure,
          'failure',
          BleFailure.disconnected,
        ),
      ),
    );
    await expectLater(
      link.send(Uint8List.fromList([0x63])),
      throwsA(
        isA<BleException>().having(
          (error) => error.failure,
          'failure',
          BleFailure.disconnected,
        ),
      ),
    );
    await link.close();
  });

  test(
    'inspect reuses an active connection without disconnecting it',
    () async {
      final link = await BleConnection.connect(
        _profile(),
        onData: (_) {},
        onClosed: () {},
      );
      final connects = platform.connectCalls;
      final disconnects = platform.disconnectCalls;

      final services = await BleDiscovery.inspect(_deviceId);
      expect(services.single.hasNotify, isTrue);
      expect(services.single.hasWrite, isTrue);
      expect(platform.connectCalls, connects);
      expect(platform.disconnectCalls, disconnects);

      await link.send(Uint8List.fromList([0x62]));
      expect(platform.writes, isNotEmpty);

      await link.close();
      expect(platform.disconnectCalls, disconnects + 1);
    },
  );

  test('inspect preserves specific discovery errors', () async {
    platform.discoverError = UniversalBleException(
      code: UniversalBleErrorCode.deviceNotFound,
      message: 'missing',
    );
    await expectLater(
      BleDiscovery.inspect(_deviceId),
      throwsA(
        isA<BleException>().having(
          (error) => error.failure,
          'failure',
          BleFailure.deviceNotFound,
        ),
      ),
    );
    expect(platform.disconnectCalls, 1);

    platform.discoverError = UniversalBleException(
      code: UniversalBleErrorCode.bluetoothNotEnabled,
      message: 'off',
    );
    await expectLater(
      BleDiscovery.inspect(_deviceId),
      throwsA(
        isA<BleException>().having(
          (error) => error.failure,
          'failure',
          BleFailure.bluetoothOff,
        ),
      ),
    );

    platform.discoverError = StateError('unknown discovery failure');
    await expectLater(
      BleDiscovery.inspect(_deviceId),
      throwsA(
        isA<BleException>().having(
          (error) => error.failure,
          'failure',
          BleFailure.inspectFailed,
        ),
      ),
    );
  });

  test(
    'scanner keeps names, blocks duplicate starts and surfaces errors',
    () async {
      final scanner = BleScanner();
      addTearDown(scanner.dispose);
      final devices = <BleDeviceInfo>[];
      final errors = <Object>[];
      final subscription = scanner.devices.listen(
        devices.add,
        onError: errors.add,
      );
      addTearDown(subscription.cancel);

      final gate = Completer<void>();
      platform.scanGate = gate;
      final first = scanner.start();
      final second = scanner.start();
      await pumpEventQueue();
      expect(platform.startScanCalls, 1);
      gate.complete();
      await Future.wait([first, second]);
      expect(scanner.scanning, isTrue);

      platform.emitScanDevice(
        BleDevice(deviceId: _deviceId, name: 'Bridge', rssi: -40),
      );
      platform.emitScanDevice(
        BleDevice(deviceId: _deviceId, name: null, rssi: -42),
      );
      await pumpEventQueue();
      expect(devices.map((device) => device.name).toList(), [
        'Bridge',
        'Bridge',
      ]);
      expect(devices.last.rssi, -42);

      platform.emitScanError(StateError('adapter failed'));
      await pumpEventQueue();
      expect(scanner.scanning, isFalse);
      expect(errors, hasLength(1));
      expect(platform.stopScanCalls, greaterThanOrEqualTo(1));
    },
  );

  test('stop during start tears down the platform scan', () async {
    final scanner = BleScanner();
    addTearDown(scanner.dispose);
    final gate = Completer<void>();
    platform.scanGate = gate;
    final startFuture = scanner.start();
    await pumpEventQueue();
    expect(platform.startScanCalls, 1);
    await scanner.stop();
    gate.complete();
    await startFuture;
    expect(scanner.scanning, isFalse);
    expect(platform.stopScanCalls, greaterThanOrEqualTo(1));
  });

  test('stop during readiness check leaves no scan or subscription', () async {
    final scanner = BleScanner();
    addTearDown(scanner.dispose);
    final devices = <BleDeviceInfo>[];
    final subscription = scanner.devices.listen(devices.add);
    addTearDown(subscription.cancel);
    final gate = Completer<void>();
    platform.readyGate = gate;
    final startFuture = scanner.start();
    await pumpEventQueue();
    await scanner.stop();
    gate.complete();
    await startFuture;
    expect(scanner.scanning, isFalse);
    expect(platform.startScanCalls, 0);

    platform.emitScanDevice(
      BleDevice(deviceId: _deviceId, name: 'Bridge', rssi: -40),
    );
    await pumpEventQueue();
    expect(devices, isEmpty);
  });

  test('reconnect rejects a device id from another platform', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final known = KnownHosts();
    await known.load();
    addTearDown(known.dispose);
    final manager = SshConnections(knownHosts: known, findHost: (_) => null);
    addTearDown(manager.dispose);

    // The default override is Android, so a CoreBluetooth UUID cannot connect.
    final session = manager.openBle(
      const BleProfile(
        id: 'b9',
        name: 'iOS import',
        deviceId: '11111111-2222-3333-4444-555555555555',
        deviceName: 'Bridge',
        serviceUuid: _serviceId,
      ),
    )!;
    await pumpEventQueue();
    expect(session.bleFailure, BleFailure.deviceIdMismatch);
    expect(session.exited, isTrue);
    expect(platform.connectCalls, 0);
  });

  test('send fails once the write backlog exceeds the cap', () async {
    final link = await BleConnection.connect(
      _profile(),
      onData: (_) {},
      onClosed: () {},
    );
    final gate = Completer<void>();
    platform.writeGate = gate;
    final blocked = link.send(Uint8List(64 * 1024));
    await pumpEventQueue();
    await expectLater(
      link.send(Uint8List.fromList([0x61])),
      throwsA(
        isA<BleException>().having(
          (error) => error.failure,
          'failure',
          BleFailure.writeFailed,
        ),
      ),
    );
    gate.complete();
    await blocked;
    await link.close();
  });

  test('unclassified write errors surface as writeFailed', () async {
    final link = await BleConnection.connect(
      _profile(),
      onData: (_) {},
      onClosed: () {},
    );
    platform.writeError = StateError('adapter stalled');
    await expectLater(
      link.send(Uint8List.fromList([0x61])),
      throwsA(
        isA<BleException>().having(
          (error) => error.failure,
          'failure',
          BleFailure.writeFailed,
        ),
      ),
    );
    platform.writeError = null;
    await link.close();
  });

  testWidgets('editor refuses to save a device id from another platform', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final settings = (await tester.runAsync(AppSettings.load))!;
    final workspace = await Workspace.load();
    addTearDown(settings.dispose);
    addTearDown(workspace.dispose);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        theme: settings.palette.theme,
        home: BleEditor(
          workspace: workspace,
          palette: settings.palette,
          profile: const BleProfile(
            id: 'ios-import',
            name: 'iOS import',
            deviceId: '11111111-2222-3333-4444-555555555555',
            deviceName: 'Bridge',
            serviceUuid: _serviceId,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final strings = AppLocalizations.of(tester.element(find.byType(BleEditor)));
    await tester.tap(find.text(strings.save));
    await tester.pumpAndSettle();
    expect(workspace.bleProfiles, isEmpty);
    expect(find.byType(BleEditor), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(SnackBar),
        matching: find.text(strings.bleDeviceMismatch),
      ),
      findsOneWidget,
    );
    // testWidgets verifies foundation debug variables are unset before its
    // own tearDown runs.
    debugDefaultTargetPlatformOverride = null;
  });

  Future<void> inspectDevice(WidgetTester tester, String scannedId) async {
    await tester.tap(find.text(scannedId));
    // The platform stream controller was created outside this fake-async zone;
    // let its cancellation complete on the real loop, then drain the widgets.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }

  testWidgets('editor matches scanned device ids case-insensitively', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final settings = (await tester.runAsync(AppSettings.load))!;
    final workspace = await Workspace.load();
    addTearDown(settings.dispose);
    addTearDown(workspace.dispose);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    const savedId = 'AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE';
    const scannedId = 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee';
    const savedService = '0000fff0-0000-1000-8000-00805f9b34fb';
    platform.discoveredServices = [
      BleService('0000fff1-0000-1000-8000-00805f9b34fb', [
        BleCharacteristic('0000fff2-0000-1000-8000-00805f9b34fb', [
          CharacteristicProperty.notify,
        ], []),
        BleCharacteristic('0000fff3-0000-1000-8000-00805f9b34fb', [
          CharacteristicProperty.write,
          CharacteristicProperty.writeWithoutResponse,
        ], []),
      ]),
    ];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        theme: settings.palette.theme,
        home: BleEditor(
          workspace: workspace,
          palette: settings.palette,
          profile: const BleProfile(
            id: 'ios-bridge',
            name: 'Bridge',
            deviceId: savedId,
            deviceName: 'Bridge',
            serviceUuid: savedService,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final strings = AppLocalizations.of(tester.element(find.byType(BleEditor)));

    await tester.tap(find.text(strings.bleScan));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));
    expect(platform.startScanCalls, 1);
    // Editing a saved device keeps the scanning hint visible alongside its row.
    expect(find.text(strings.bleScanning), findsOneWidget);
    platform.emitScanDevice(
      BleDevice(deviceId: scannedId, name: 'Bridge', rssi: -40),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    // The scanned row replaces the injected one instead of duplicating it.
    expect(find.text(savedId), findsNothing);
    expect(find.text(scannedId), findsOneWidget);

    await inspectDevice(tester, scannedId);
    // The saved service stays selected even though the device now offers a
    // different one: this is the same device, matched case-insensitively.
    expect(find.text('0xFFF1'), findsOneWidget);
    expect(find.text(strings.bleScanning), findsNothing);

    await tester.tap(find.text(strings.save).first);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pumpAndSettle();
    final saved = workspace.bleProfiles.single;
    expect(saved.deviceId, scannedId);
    expect(saved.serviceUuid, savedService);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets(
    'iOS binds a synced BLE device locally without exporting its UUID',
    (tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      FlutterSecureStorage.setMockInitialValues({});
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final settings = (await tester.runAsync(AppSettings.load))!;
      final workspace = await Workspace.load();
      addTearDown(settings.dispose);
      addTearDown(workspace.dispose);
      const sourceId = '11111111-2222-3333-4444-555555555555';
      const scannedId = 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee';
      const service = '0000fff0-0000-1000-8000-00805f9b34fb';
      final config = {
        'platform_identifier': sourceId,
        'device_name': 'Desktop adapter',
        'service_uuid': service,
      };
      final rows = {
        'b1': {'name': 'Desk bridge', 'configuration': config},
      };
      await workspace.applyCloudChanges(
        revision: workspace.revision,
        space: 'test',
        transaction: 'import',
        updates: const [],
        deleted: const {},
        bleUpdates: syncBleUpdates(workspace, rows, rows.keys),
      );
      expect(localSyncBles(workspace).single['device_id'], sourceId);
      platform.discoveredServices = [
        _uartService(),
        BleService(service, [
          BleCharacteristic('0000fff2-0000-1000-8000-00805f9b34fb', [
            CharacteristicProperty.notify,
            CharacteristicProperty.write,
          ], []),
        ]),
      ];
      await tester.pumpWidget(
        OxideTermApp(settings: settings, workspace: workspace),
      );
      await tester.pumpAndSettle();
      final strings = AppLocalizations.of(
        tester.element(find.byType(AppShell)),
      );
      expect(find.textContaining(strings.bleDeviceRequired), findsOneWidget);
      await tester.tap(find.text('Desk bridge'));
      await tester.pumpAndSettle();
      expect(find.byType(BleEditor), findsOneWidget);
      expect(find.text(sourceId), findsNothing);
      expect(platform.connectCalls, 0);
      await tester.tap(find.text(strings.bleScan));
      await tester.pump();
      platform.emitScanDevice(
        BleDevice(deviceId: scannedId, name: 'Local adapter', rssi: -40),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      await inspectDevice(tester, scannedId);
      await tester.tap(find.text(strings.save).first);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(BleEditor), findsNothing);
      expect(find.textContaining('Local adapter'), findsOneWidget);
      expect(find.textContaining(strings.bleDeviceRequired), findsNothing);
      final restored = await Workspace.load();
      addTearDown(restored.dispose);
      final saved = restored.bleProfiles.single;
      expect(saved.deviceId, scannedId);
      expect(saved.serviceUuid, service);
      final exported = localSyncBles(restored).single;
      expect(exported['device_id'], sourceId);
      expect(exported['device_name'], 'Desktop adapter');
      BleProfile refresh() =>
          syncBleUpdates(restored, rows, rows.keys).single.profile;
      rows['b1']!['name'] = 'Renamed';
      expect(refresh().deviceId, scannedId);
      expect(refresh().deviceName, 'Local adapter');
      config['service_uuid'] = _serviceId;
      expect(refresh().needsBinding, isTrue);
      config['service_uuid'] = service;
      config['platform_identifier'] = '22222222-3333-4444-5555-666666666666';
      expect(refresh().needsBinding, isTrue);
      debugDefaultTargetPlatformOverride = null;
    },
  );

  test('readiness plugin errors keep the caller context', () async {
    platform.availabilityError = StateError('adapter query failed');
    final scanner = BleScanner();
    addTearDown(scanner.dispose);
    await expectLater(
      scanner.start(),
      throwsA(
        isA<BleException>().having(
          (e) => e.failure,
          'failure',
          BleFailure.scanFailed,
        ),
      ),
    );
    await expectLater(
      BleDiscovery.inspect(_deviceId),
      throwsA(
        isA<BleException>().having(
          (e) => e.failure,
          'failure',
          BleFailure.inspectFailed,
        ),
      ),
    );
    await expectLater(
      BleConnection.connect(_profile(), onData: (_) {}, onClosed: () {}),
      throwsA(
        isA<BleException>().having(
          (e) => e.failure,
          'failure',
          BleFailure.connectFailed,
        ),
      ),
    );
  });

  testWidgets('editor reports when a saved device offers no usable service', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final settings = (await tester.runAsync(AppSettings.load))!;
    final workspace = await Workspace.load();
    addTearDown(settings.dispose);
    addTearDown(workspace.dispose);
    platform.discoveredServices = [];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        theme: settings.palette.theme,
        home: BleEditor(
          workspace: workspace,
          palette: settings.palette,
          profile: _profile(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final strings = AppLocalizations.of(tester.element(find.byType(BleEditor)));

    await tester.tap(find.text(_deviceId));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text(strings.bleServiceInvalid), findsOneWidget);

    await tester.tap(find.text(strings.save).first);
    await tester.pumpAndSettle();
    expect(workspace.bleProfiles.single.serviceUuid, _serviceId);
    debugDefaultTargetPlatformOverride = null;
  });

  test('openBle reconnects an exited session for the same device', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final known = KnownHosts();
    await known.load();
    addTearDown(known.dispose);
    final manager = SshConnections(knownHosts: known, findHost: (_) => null);
    addTearDown(manager.dispose);

    platform.failSubscribe = true;
    final first = manager.openBle(_profile())!;
    await pumpEventQueue();
    expect(first.exited, isTrue);

    platform.failSubscribe = false;
    const edited = BleProfile(
      id: 'b1',
      name: 'Renamed',
      deviceId: _deviceId,
      deviceName: 'Bridge',
      serviceUuid: _serviceId,
    );
    final second = manager.openBle(edited);
    await pumpEventQueue();
    expect(identical(second, first), isTrue);
    expect(first.bleProfile, same(edited));
    expect(first.connection.host.name, 'Renamed');
    expect(first.exited, isFalse);
    expect(first.connection.status, ConnectionStatus.connected);
    expect(first.terminal.inputEnabled, isTrue);
  });

  test('microcon helper intercepts /mc input only while toggled on', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final strings = await AppLocalizations.delegate.load(const Locale('en'));
    final known = KnownHosts();
    await known.load();
    addTearDown(known.dispose);
    final manager = SshConnections(
      knownHosts: known,
      findHost: (_) => null,
      localizations: () => strings,
    );
    addTearDown(manager.dispose);
    platform.discoveredServices = [
      BleService(microConServiceUuid, [
        BleCharacteristic(microConCommandUuid, [
          CharacteristicProperty.write,
        ], []),
        BleCharacteristic(microConStatusUuid, [
          CharacteristicProperty.notify,
          CharacteristicProperty.read,
        ], []),
      ]),
    ];
    platform.readValueData = Uint8List.fromList(
      utf8.encode('{"baud":115200,"batteryPercent":42,"tempValid":false}'),
    );
    final session = manager.openBle(
      const BleProfile(
        id: 'mc1',
        name: 'MicroCon',
        deviceId: _deviceId,
        deviceName: 'Bridge',
        serviceUuid: microConServiceUuid,
      ),
    )!;
    await pumpEventQueue();
    expect(session.connection.status, ConnectionStatus.connected);
    expect(manager.microconEnabled(session.id), isFalse);

    session.terminal.onOutput!('ping\r');
    await pumpEventQueue();
    expect(platform.writes.last.toList(), utf8.encode('ping\r'));

    final writesBefore = platform.writes.length;
    manager.toggleMicrocon(session);
    expect(manager.microconEnabled(session.id), isTrue);
    session.terminal.onOutput!('/mc status\r');
    final expectedStatus = [
      strings.mcDetailCurrent('115200'),
      strings.mcDetailBattery('42'),
      strings.mcDetailMtu('517'),
    ].join(strings.mcDetailJoiner);
    String output() {
      final lines = session.terminal.buffer.lines;
      return [for (var i = 0; i < lines.length; i++) lines[i].getText()]
          .join('\n');
    }

    for (var i = 0; i < 40 && !output().contains(expectedStatus); i++) {
      await pumpEventQueue();
    }
    expect(platform.readCalls, 1);
    expect(platform.writes.length, writesBefore);
    expect(output(), contains('/mc status'));
    expect(output(), contains(expectedStatus));

    manager.toggleMicrocon(session);
    expect(manager.microconEnabled(session.id), isFalse);
    session.terminal.onOutput!('/mc untouched\r');
    await pumpEventQueue();
    expect(platform.writes.length, writesBefore + 1);
    expect(utf8.decode(platform.writes.last), '/mc untouched\r');

    manager.closeSession(session);
    await pumpEventQueue();
  });

  test(
    'microcon helper only intercepts a line-start slash in one input chunk',
    () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final strings = await AppLocalizations.delegate.load(const Locale('en'));
      final known = KnownHosts();
      await known.load();
      addTearDown(known.dispose);
      final manager = SshConnections(
        knownHosts: known,
        findHost: (_) => null,
        localizations: () => strings,
      );
      addTearDown(manager.dispose);
      platform.discoveredServices = [
        BleService(microConServiceUuid, [
          BleCharacteristic(microConCommandUuid, [
            CharacteristicProperty.write,
          ], []),
          BleCharacteristic(microConStatusUuid, [
            CharacteristicProperty.notify,
            CharacteristicProperty.read,
          ], []),
        ]),
      ];
      final session = manager.openBle(
        const BleProfile(
          id: 'mc1',
          name: 'MicroCon',
          deviceId: _deviceId,
          deviceName: 'Bridge',
          serviceUuid: microConServiceUuid,
          localEcho: true,
        ),
      )!;
      await pumpEventQueue();
      manager.toggleMicrocon(session);
      session.terminal.onOutput!('cd /tmp');
      await pumpEventQueue();
      String output() {
        final lines = session.terminal.buffer.lines;
        return [for (var i = 0; i < lines.length; i++) lines[i].getText()]
            .join('\n');
      }

      expect(platform.writes.map(utf8.decode), ['cd /tmp']);
      expect(output(), contains('cd /tmp'));
      expect(output(), isNot(contains('/tmpcd')));
      manager.closeSession(session);
      await pumpEventQueue();
    },
  );

  test(
    'disabling microcon drains buffered input once and reconciles local echo',
    () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final strings = await AppLocalizations.delegate.load(const Locale('en'));
      final known = KnownHosts();
      await known.load();
      addTearDown(known.dispose);
      final manager = SshConnections(
        knownHosts: known,
        findHost: (_) => null,
        localizations: () => strings,
      );
      addTearDown(manager.dispose);
      platform.discoveredServices = [
        BleService(microConServiceUuid, [
          BleCharacteristic(microConCommandUuid, [
            CharacteristicProperty.write,
          ], []),
          BleCharacteristic(microConStatusUuid, [
            CharacteristicProperty.notify,
            CharacteristicProperty.read,
          ], []),
        ]),
      ];
      final session = manager.openBle(
        const BleProfile(
          id: 'mc1',
          name: 'MicroCon',
          deviceId: _deviceId,
          deviceName: 'Bridge',
          serviceUuid: microConServiceUuid,
          localEcho: true,
        ),
      )!;
      await pumpEventQueue();
      String output() {
        final lines = session.terminal.buffer.lines;
        return [for (var i = 0; i < lines.length; i++) lines[i].getText()]
            .join('\n');
      }

      manager.toggleMicrocon(session);
      session.terminal.onOutput!('/us');
      await pumpEventQueue();
      expect(platform.writes, isEmpty);
      expect(output(), contains('/us'));

      manager.toggleMicrocon(session);
      await pumpEventQueue();
      expect(manager.microconEnabled(session.id), isFalse);
      expect(platform.writes.map(utf8.decode).toList(), ['/us']);
      expect('/us'.allMatches(output()).length, 1);

      session.terminal.onOutput!('r/bin/x');
      await pumpEventQueue();
      expect(platform.writes.map(utf8.decode).toList(), ['/us', 'r/bin/x']);
      expect(output(), contains('/usr/bin/x'));
      expect('/us'.allMatches(output()).length, 1);
      manager.closeSession(session);
      await pumpEventQueue();
    },
  );

  test(
    'microcon tracks BLE line position while disabled across toggles',
    () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final strings = await AppLocalizations.delegate.load(const Locale('en'));
      final known = KnownHosts();
      await known.load();
      addTearDown(known.dispose);
      final manager = SshConnections(
        knownHosts: known,
        findHost: (_) => null,
        localizations: () => strings,
      );
      addTearDown(manager.dispose);
      platform.discoveredServices = [
        BleService(microConServiceUuid, [
          BleCharacteristic(microConCommandUuid, [
            CharacteristicProperty.write,
          ], []),
          BleCharacteristic(microConStatusUuid, [
            CharacteristicProperty.notify,
            CharacteristicProperty.read,
          ], []),
        ]),
      ];
      final session = manager.openBle(
        const BleProfile(
          id: 'mc1',
          name: 'MicroCon',
          deviceId: _deviceId,
          deviceName: 'Bridge',
          serviceUuid: microConServiceUuid,
        ),
      )!;
      await pumpEventQueue();
      String output() {
        final lines = session.terminal.buffer.lines;
        return [for (var i = 0; i < lines.length; i++) lines[i].getText()]
            .join('\n');
      }

      session.terminal.onOutput!('echo ');
      await pumpEventQueue();
      manager.toggleMicrocon(session);
      session.terminal.onOutput!('/mc reboot\r');
      await pumpEventQueue();
      expect(platform.writes.map(utf8.decode).toList(), [
        'echo ',
        '/mc reboot\r',
      ]);
      expect(platform.readCalls, 0);

      manager.toggleMicrocon(session);
      session.terminal.onOutput!('pwd\r');
      await pumpEventQueue();
      manager.toggleMicrocon(session);
      final writes = platform.writes.length;
      session.terminal.onOutput!('/mc help\r');
      await pumpEventQueue();
      expect(platform.writes.length, writes);
      expect(output(), contains('/mc help'));
      manager.closeSession(session);
      await pumpEventQueue();
    },
  );

  test(
    'microcon command output is suppressed after disable or disconnect',
    () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final strings = await AppLocalizations.delegate.load(const Locale('en'));
      final known = KnownHosts();
      await known.load();
      addTearDown(known.dispose);
      final manager = SshConnections(
        knownHosts: known,
        findHost: (_) => null,
        localizations: () => strings,
      );
      addTearDown(manager.dispose);
      platform.discoveredServices = [
        BleService(microConServiceUuid, [
          BleCharacteristic(microConCommandUuid, [
            CharacteristicProperty.write,
          ], []),
          BleCharacteristic(microConStatusUuid, [
            CharacteristicProperty.notify,
            CharacteristicProperty.read,
          ], []),
        ]),
      ];
      platform.readValueData = Uint8List.fromList(utf8.encode('{"baud":9600}'));
      final session = manager.openBle(
        const BleProfile(
          id: 'mc1',
          name: 'MicroCon',
          deviceId: _deviceId,
          deviceName: 'Bridge',
          serviceUuid: microConServiceUuid,
        ),
      )!;
      await pumpEventQueue();
      String output() {
        final lines = session.terminal.buffer.lines;
        return [for (var i = 0; i < lines.length; i++) lines[i].getText()]
            .join('\n');
      }

      manager.toggleMicrocon(session);
      final firstGate = Completer<void>();
      platform.writeGate = firstGate;
      session.terminal.onOutput!('/mc baud 115200\r');
      for (var i = 0; i < 40 && platform.writes.isEmpty; i++) {
        await pumpEventQueue();
      }
      expect(platform.writes, hasLength(1));
      manager.toggleMicrocon(session);
      await pumpEventQueue();
      expect(output(), isNot(contains(strings.mcResponseTimeout)));
      firstGate.complete();
      await pumpEventQueue();

      manager.toggleMicrocon(session);
      final secondGate = Completer<void>();
      platform.writeGate = secondGate;
      final writesBefore = platform.writes.length;
      session.terminal.onOutput!('/mc baud 115200\r');
      for (var i = 0; i < 40 && platform.writes.length == writesBefore; i++) {
        await pumpEventQueue();
      }
      expect(platform.writes.length, writesBefore + 1);
      manager.disconnect(session.connection);
      await pumpEventQueue();
      expect(output(), isNot(contains(strings.mcResponseTimeout)));
      secondGate.complete();
      await pumpEventQueue();
      manager.closeSession(session);
      await pumpEventQueue();
    },
  );

  test('microcon helper stays disabled on non-BLE terminal sessions', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final known = KnownHosts();
    await known.load();
    addTearDown(known.dispose);
    final manager = SshConnections(knownHosts: known, findHost: (_) => null);
    addTearDown(manager.dispose);
    final session = TerminalSession(
      SshConnection(
        const HostProfile(
          id: 'telnet-1',
          name: 'Telnet',
          address: '127.0.0.1',
          port: 23,
          username: 'user',
          authentication: Authentication.password,
        ),
        protocol: SessionProtocol.telnet,
      ),
    );
    addTearDown(session.terminal.dispose);
    manager.toggleMicrocon(session);
    expect(manager.microconEnabled(session.id), isFalse);
  });

  test('failed reconnect clears session state and allows a retry', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final known = KnownHosts();
    await known.load();
    addTearDown(known.dispose);
    final manager = SshConnections(knownHosts: known, findHost: (_) => null);
    addTearDown(manager.dispose);

    platform.failSubscribe = true;
    final session = manager.openBle(_profile())!;
    await pumpEventQueue();
    expect(session.opening, isFalse);
    expect(session.exited, isTrue);
    expect(session.bleFailure, BleFailure.connectFailed);
    expect(session.connection.status, ConnectionStatus.disconnected);
    expect(session.terminal.inputEnabled, isFalse);

    platform.failSubscribe = false;
    await manager.reconnectBle(session);
    expect(session.opening, isFalse);
    expect(session.exited, isFalse);
    expect(session.bleFailure, isNull);
    expect(session.connection.status, ConnectionStatus.connected);
    expect(session.terminal.inputEnabled, isTrue);

    manager.closeSession(session);
    await pumpEventQueue();
    expect(platform.disconnectCalls, greaterThanOrEqualTo(2));
  });

  testWidgets(
    'editor does not stay in scanning state after a pending start stops',
    (tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final settings = (await tester.runAsync(AppSettings.load))!;
      final workspace = await Workspace.load();
      addTearDown(settings.dispose);
      addTearDown(workspace.dispose);
      final gate = Completer<void>();
      platform.scanGate = gate;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          theme: settings.palette.theme,
          home: BleEditor(
            workspace: workspace,
            palette: settings.palette,
            profile: _profile(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final strings = AppLocalizations.of(
        tester.element(find.byType(BleEditor)),
      );
      await tester.ensureVisible(find.text(strings.bleScan));
      await tester.tap(find.text(strings.bleScan));
      await tester.pump();
      expect(platform.startScanCalls, 1);
      await tester.tap(find.text(_deviceId).first);
      await tester.pump();
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text(strings.bleScanning), findsNothing);
      expect(find.text(strings.bleStopScan), findsNothing);
      debugDefaultTargetPlatformOverride = null;
    },
  );

  testWidgets('editors focus the new-group field and open the input method', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final settings = (await tester.runAsync(AppSettings.load))!;
    addTearDown(settings.dispose);
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.textInput,
      (call) async {
        calls.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.textInput,
        null,
      ),
    );
    final bleWorkspace = await Workspace.load();
    final hostWorkspace = await Workspace.load();
    for (final (editor, workspace) in [
      (
        BleEditor(workspace: bleWorkspace, palette: settings.palette),
        bleWorkspace,
      ),
      (
        HostEditor(workspace: hostWorkspace, palette: settings.palette),
        hostWorkspace,
      ),
    ]) {
      addTearDown(workspace.dispose);
      calls.clear();
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          theme: settings.palette.theme,
          home: editor,
        ),
      );
      await tester.pumpAndSettle();
      final strings = AppLocalizations.of(
        tester.element(find.byWidget(editor)),
      );
      await tester.ensureVisible(find.text(strings.newGroup));
      await tester.pumpAndSettle();
      await tester.tap(find.text(strings.newGroup));
      await tester.pump();
      await tester.pump();
      final field = tester
          .widgetList<InlineField>(find.byType(InlineField))
          .firstWhere((item) => item.label == strings.newGroup);
      expect(field.focusNode?.hasFocus, isTrue);
      expect(
        calls.where((call) => call.method == 'TextInput.show'),
        isNotEmpty,
      );
    }
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('repeated taps on create persist one group', (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final settings = (await tester.runAsync(AppSettings.load))!;
    addTearDown(settings.dispose);
    final bleWorkspace = await Workspace.load();
    final hostWorkspace = await Workspace.load();
    for (final (editor, workspace) in [
      (
        BleEditor(workspace: bleWorkspace, palette: settings.palette),
        bleWorkspace,
      ),
      (
        HostEditor(workspace: hostWorkspace, palette: settings.palette),
        hostWorkspace,
      ),
    ]) {
      addTearDown(workspace.dispose);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          theme: settings.palette.theme,
          home: editor,
        ),
      );
      await tester.pumpAndSettle();
      final strings = AppLocalizations.of(
        tester.element(find.byWidget(editor)),
      );
      await tester.ensureVisible(find.text(strings.newGroup));
      await tester.pumpAndSettle();
      await tester.tap(find.text(strings.newGroup));
      await tester.pumpAndSettle();
      final groupField = find.descendant(
        of: find.byWidgetPredicate(
          (widget) => widget is InlineField && widget.label == strings.newGroup,
        ),
        matching: find.byType(TextField),
      );
      await tester.enterText(groupField, 'Work');
      await tester.ensureVisible(find.text(strings.create));
      await tester.pumpAndSettle();
      await tester.tap(find.text(strings.create));
      await tester.tap(find.text(strings.create));
      await tester.pumpAndSettle();
      expect(
        workspace.groups.where((group) => group.name == 'Work'),
        hasLength(1),
      );
    }
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('profile menu reports persistence failures and stays open', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final settings = (await tester.runAsync(AppSettings.load))!;
    addTearDown(settings.dispose);
    final workspace = await Workspace.load();
    addTearDown(workspace.dispose);
    await workspace.addGroup('Work');
    var attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        theme: settings.palette.theme,
        home: Scaffold(
          body: Builder(
            builder: (context) => ActionButton(
              label: 'Open',
              palette: settings.palette,
              onPressed: () => showDesignSheet<void>(
                context,
                palette: settings.palette,
                builder: (_) => ProtocolProfileMenuSheet(
                  title: 'BLE',
                  badge: 'BLE',
                  groupId: null,
                  workspace: workspace,
                  palette: settings.palette,
                  transparency: 0,
                  onAssignGroup: (_) async {
                    attempts++;
                    throw StateError('persist failed');
                  },
                  onTerminal: () {},
                  onEdit: () {},
                  onRemove: () async {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final strings = AppLocalizations.of(
      tester.element(find.byType(ProtocolProfileMenuSheet)),
    );
    await tester.tap(find.text('Work'));
    await tester.pumpAndSettle();
    expect(attempts, 1);
    expect(find.byType(ProtocolProfileMenuSheet), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ProtocolProfileMenuSheet),
        matching: find.text(strings.saveFailed),
      ),
      findsOneWidget,
    );
    expect(find.byType(SnackBar), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });
}
