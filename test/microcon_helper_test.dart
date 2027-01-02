import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oxideterm_mobile/l10n/generated/app_localizations.dart';
import 'package:oxideterm_mobile/protocols/ble_client.dart';
import 'package:oxideterm_mobile/protocols/microcon_helper.dart';
import 'package:oxideterm_mobile/workspace/ble_profile.dart';
import 'package:universal_ble/universal_ble.dart';

const _deviceId = 'c0:aa:bb:cc:dd:ee';

BleProfile _profile() => const BleProfile(
  id: 'mc1',
  name: 'MicroCon',
  deviceId: _deviceId,
  deviceName: 'Bridge',
  serviceUuid: microConServiceUuid,
);

BleService _microConService() => BleService(microConServiceUuid, [
  BleCharacteristic(microConCommandUuid, [CharacteristicProperty.write], []),
  BleCharacteristic(microConStatusUuid, [
    CharacteristicProperty.notify,
    CharacteristicProperty.read,
  ], []),
]);

class _FakeMicroConPlatform extends UniversalBlePlatform {
  final _connected = <String>{};
  Uint8List statusValue = Uint8List(0);
  Object? readError;
  Object? writeError;
  Completer<void>? readGate;
  int mtuValue = 247;
  final mtuRequests = <int>[];
  List<BleService>? discoveredServices;
  Completer<void>? subscribeGate;
  Completer<void>? unsubscribeGate;
  Completer<void>? writeGate;
  StreamController<Uint8List>? statusStreamController;
  void Function(Map<String, dynamic> command)? onCommandLine;
  int readCalls = 0;
  final writes =
      <
        ({
          String service,
          String characteristic,
          Uint8List value,
          BleOutputProperty property,
        })
      >[];
  final notifiableCalls =
      <({String characteristic, BleInputProperty property})>[];

  @override
  Future<bool> hasPermissions({bool withAndroidFineLocation = false}) async =>
      true;

  @override
  Future<AvailabilityState> getBluetoothAvailabilityState() async =>
      AvailabilityState.poweredOn;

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
    _connected.add(deviceId.toLowerCase());
    scheduleMicrotask(() => updateConnection(deviceId, true));
  }

  @override
  Future<void> disconnect(String deviceId) async {
    _connected.remove(deviceId.toLowerCase());
    scheduleMicrotask(() => updateConnection(deviceId, false));
  }

  @override
  Future<List<BleService>> discoverServices(
    String deviceId,
    bool withDescriptors, {
    DiscoverServicesPlatformConfig? platformConfig,
  }) async => discoveredServices ?? [_microConService()];

  @override
  Future<void> setNotifiable(
    String deviceId,
    String service,
    String characteristic,
    BleInputProperty bleInputProperty,
  ) async {
    notifiableCalls.add((
      characteristic: characteristic,
      property: bleInputProperty,
    ));
    if (bleInputProperty == BleInputProperty.notification) {
      await subscribeGate?.future;
    } else {
      await unsubscribeGate?.future;
    }
  }

  @override
  Future<int> requestMtu(String deviceId, int expectedMtu) async {
    mtuRequests.add(expectedMtu);
    return mtuValue;
  }

  @override
  Stream<Uint8List> characteristicValueStream(
    String deviceId,
    String characteristicId, {
    String? serviceId,
  }) {
    if (characteristicId == microConStatusUuid) {
      final controller = statusStreamController;
      if (controller != null) return controller.stream;
    }
    return super.characteristicValueStream(
      deviceId,
      characteristicId,
      serviceId: serviceId,
    );
  }

  @override
  Future<Uint8List> readValue(
    String deviceId,
    String service,
    String characteristic, {
    Duration? timeout,
  }) async {
    readCalls++;
    final error = readError;
    if (error != null) throw error;
    final gate = readGate;
    if (gate != null) await gate.future;
    return statusValue;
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
    writes.add((
      service: service,
      characteristic: characteristic,
      value: Uint8List.fromList(value),
      property: bleOutputProperty,
    ));
    Map<String, dynamic>? command;
    if (characteristic == microConCommandUuid) {
      final text = utf8.decode(value);
      if (!text.endsWith('\n')) {
        throw StateError('fragmented command frame');
      }
      command = jsonDecode(text) as Map<String, dynamic>;
    }
    await writeGate?.future;
    if (command != null) onCommandLine?.call(command);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _FakeMicroConPlatform platform;
  late AppLocalizations strings;

  setUpAll(() async {
    strings = await AppLocalizations.delegate.load(const Locale('en'));
  });

  setUp(() {
    platform = _FakeMicroConPlatform();
    UniversalBle.setInstance(platform);
  });

  group('MicroConLineInterceptor', () {
    test('passes non-command input straight through', () {
      final interceptor = MicroConLineInterceptor();
      final result = interceptor.feed('ls -la\r');
      expect(result.echo, '');
      expect(result.text, 'ls -la\r');
      expect(result.commands, isEmpty);
    });

    test('holds /mc lines, executes them and swallows the paired LF', () {
      final interceptor = MicroConLineInterceptor();
      final first = interceptor.feed('/mc status\r');
      expect(first.echo, '/mc status\r\n');
      expect(first.text, isNull);
      expect(first.commands, ['/mc status']);

      final lf = interceptor.feed('\n');
      expect(lf.echo, '');
      expect(lf.text, isNull);
      expect(lf.commands, isEmpty);

      final next = interceptor.feed('pwd\r');
      expect(next.text, 'pwd\r');
    });

    test('keeps holding command text across input chunks', () {
      final interceptor = MicroConLineInterceptor();
      final first = interceptor.feed('/mc ');
      expect(first.echo, '/mc ');
      expect(first.text, isNull);

      final rest = interceptor.feed('help\r');
      expect(rest.echo, 'help\r\n');
      expect(rest.commands, ['/mc help']);
    });

    test('backspace edits the held command locally', () {
      final interceptor = MicroConLineInterceptor();
      interceptor.feed('/mc sx');
      final erase = interceptor.feed('\x7f');
      expect(erase.echo, '\x08 \x08');
      final result = interceptor.feed('tatus\r');
      expect(result.echo, 'tatus\r\n');
      expect(result.commands, ['/mc status']);
    });

    test('backspace and divergence erase by character display width', () {
      const erase = '\x08 \x08';
      final cases = <String, int>{'a': 1, '中': 2, 'e\u0301': 1, '😀': 2};
      for (final entry in cases.entries) {
        final interceptor = MicroConLineInterceptor();
        final held = interceptor.feed('/${entry.key}');
        expect(held.echo, '/${entry.key}');
        final erased = interceptor.feed('\x7f');
        expect(erased.echo, erase * entry.value);
        final replay = interceptor.feed('\r');
        expect(replay.echo, erase);
        expect(replay.text, '/\r');
        expect(replay.commands, isEmpty);
      }
      final wideLine = MicroConLineInterceptor().feed('/中\r');
      expect(wideLine.echo, '/中${erase * 3}');
      expect(wideLine.text, '/中\r');
    });

    test('erases local echo and replays lines that diverge', () {
      final interceptor = MicroConLineInterceptor();
      final result = interceptor.feed('/tmp\r');
      expect(result.echo, '/tmp${'\x08 \x08' * 4}');
      expect(result.text, '/tmp\r');
      expect(result.commands, isEmpty);
    });

    test('control bytes release held input immediately', () {
      final interceptor = MicroConLineInterceptor();
      final held = interceptor.feed('/mc par');
      expect(held.text, isNull);
      final abort = interceptor.feed('\x03');
      expect(abort.echo, '\x08 \x08' * 7);
      expect(abort.text, '/mc par\x03');
      expect(abort.commands, isEmpty);
    });

    test('only treats a slash at the start of an input line as a command', () {
      final interceptor = MicroConLineInterceptor();
      final pasted = interceptor.feed('echo /mc status\r');
      expect(pasted.parts, [
        isA<MicroConInputPart>()
            .having((part) => part.isEcho, 'isEcho', isFalse)
            .having((part) => part.text, 'text', 'echo /mc status\r'),
      ]);
      expect(pasted.commands, isEmpty);

      final command = interceptor.feed('/mc help\r');
      expect(command.commands, ['/mc help']);
      expect(command.echo, '/mc help\r\n');

      final cleared = MicroConLineInterceptor();
      expect(cleared.feed('/m').echo, '/m');
      expect(cleared.feed('\x7f\x7f').echo, '\x08 \x08' * 2);
      final retyped = cleared.feed('/mc h\r');
      expect(retyped.commands, ['/mc h']);

      final aborted = MicroConLineInterceptor();
      expect(aborted.feed('/mc').echo, '/mc');
      expect(aborted.feed('\x03').text, '/mc\x03');
      final afterAbort = aborted.feed('/mc h\r');
      expect(afterAbort.commands, ['/mc h']);
    });
  });

  group('MicroConHelper commands', () {
    late BleConnection link;
    late MicroConSession session;

    setUp(() async {
      link = await BleConnection.connect(
        _profile(),
        onData: (_) {},
        onClosed: () {},
      );
      session = MicroConSession(
        id: 'ble-1',
        deviceName: 'Bridge',
        deviceAddress: _deviceId,
        connected: true,
        link: link,
      );
    });

    tearDown(() async {
      await link.close();
    });

    MicroConHelper helper({
      List<MicroConSession> Function()? sessions,
      AppLocalizations Function()? localizations,
    }) => MicroConHelper(
      sessions: sessions ?? () => [session],
      strings: localizations ?? () => strings,
    );

    test(
      'connect negotiates effective MTU without a configured profile value',
      () {
        expect(platform.mtuRequests, [517]);
        expect(link.effectiveMtu, 247);
        expect(link.maxWritePayload, 244);
      },
    );

    test(
      'status read formats fields in baud, battery, temperature, MTU order',
      () async {
        platform.statusValue = Uint8List.fromList(
          utf8.encode(
            '{"baud":115200,"batteryPercent":88,"tempValid":true,"tempC":36.5}',
          ),
        );
        final result = await helper().runCommand(
          '/mc status',
          terminalId: session.id,
        );
        expect(
          result,
          [
            strings.mcDetailCurrent('115200'),
            strings.mcDetailBattery('88'),
            strings.mcDetailTemp('36.5'),
            strings.mcDetailMtu('247'),
          ].join(strings.mcDetailJoiner),
        );
        expect(platform.mtuRequests, [517]);
        expect(platform.readCalls, 1);
      },
    );

    test('status reports malformed frames and missing sessions', () async {
      platform.statusValue = Uint8List.fromList(utf8.encode('not-json'));
      expect(
        await helper().runCommand('/mc s', terminalId: session.id),
        strings.mcStatusBadFrame,
      );
      platform.statusValue = Uint8List.fromList([0xff]);
      expect(
        await helper().runCommand('/mc s', terminalId: session.id),
        strings.mcStatusBadFrame,
      );
      expect(
        await helper(sessions: () => []).runCommand('/mc status'),
        strings.mcNoSession,
      );
    });

    test(
      'a stale terminal id never retargets another connected device',
      () async {
        platform.statusValue = Uint8List.fromList(utf8.encode('{"baud":9600}'));
        const other = MicroConSession(
          id: 'ble-other',
          deviceName: 'Other',
          deviceAddress: 'c0:aa:bb:cc:dd:ff',
          connected: true,
          link: null,
        );
        final helperUnderTest = MicroConHelper(
          sessions: () => [session, other],
          strings: () => strings,
        );
        expect(
          await helperUnderTest.runCommand(
            '/mc status',
            terminalId: 'ble-gone',
          ),
          strings.mcNoSession,
        );
        expect(
          await helperUnderTest.runCommand(
            '/mc b 115200',
            terminalId: 'ble-gone',
          ),
          strings.mcNoSession,
        );
        expect(
          await helperUnderTest.runCommand(
            '/mc reboot',
            terminalId: 'ble-gone',
          ),
          strings.mcNoSession,
        );
        expect(platform.readCalls, 0);
        expect(platform.writes, isEmpty);
      },
    );

    test('baud validates arguments before touching the device', () async {
      final cases = <String, String>{
        '/mc baud': strings.mcBaudUsage,
        '/mc baud abc': strings.mcBaudUsage,
        '/mc baud 1000': strings.mcOutOfRange('1200', '921600'),
        '/mc baud 1000000': strings.mcOutOfRange('1200', '921600'),
      };
      final helperUnderTest = helper();
      for (final entry in cases.entries) {
        expect(await helperUnderTest.runCommand(entry.key), entry.value);
      }
      expect(platform.writes, isEmpty);
    });

    test('baud writes set_baud and waits for the target status ack', () async {
      platform.statusValue = Uint8List.fromList(utf8.encode('{"baud":9600}'));
      late int commandId;
      platform.onCommandLine = (command) {
        commandId = command['id'] as int;
        expect(command['proto'], 1);
        expect(command['type'], 'set_baud');
        expect(command['baud'], 115200);
        expect(command['expectedBaud'], 9600);
        platform.updateCharacteristicValue(
          _deviceId,
          microConStatusUuid,
          Uint8List.fromList(
            utf8.encode(
              '${jsonEncode({'proto': 1, 'type': 'status', 'id': commandId, 'baud': 115200})}\n',
            ),
          ),
          null,
          serviceId: microConServiceUuid,
        );
      };
      final result = await helper().runCommand('/mc b 115200');
      expect(result, strings.mcBaudOk('115200', 'Bridge'));
      expect(commandId, greaterThan(0));
      expect(platform.writes, hasLength(1));
      final write = platform.writes.single;
      expect(write.service, microConServiceUuid);
      expect(write.characteristic, microConCommandUuid);
      expect(write.property, BleOutputProperty.withResponse);
      expect(utf8.decode(write.value).endsWith('\n'), isTrue);
      // The link already subscribed to the status characteristic.
      expect(
        platform.notifiableCalls.where(
          (call) => call.property == BleInputProperty.notification,
        ),
        hasLength(1),
      );
    });

    test('baud reports an explicit rejection as failure', () async {
      platform.statusValue = Uint8List.fromList(utf8.encode('{"baud":9600}'));
      platform.onCommandLine = (command) {
        platform.updateCharacteristicValue(
          _deviceId,
          microConStatusUuid,
          Uint8List.fromList(
            utf8.encode('{"id":${command['id']},"ok":false}\n'),
          ),
          null,
          serviceId: microConServiceUuid,
        );
      };
      expect(
        await helper().runCommand('/mc baud 115200', terminalId: session.id),
        '{"id":1,"ok":false}',
      );
    });

    test(
      'disabling cancels a command write still queued behind terminal input',
      () async {
        platform.statusValue = Uint8List.fromList(utf8.encode('{"baud":9600}'));
        final gate = Completer<void>();
        platform.writeGate = gate;
        addTearDown(() {
          if (!gate.isCompleted) gate.complete();
        });
        final helperUnderTest = helper()..toggle(session.id);
        const slowFrame = '{"slow":1}\n';
        final blocked = link.send(Uint8List.fromList(utf8.encode(slowFrame)));
        await pumpEventQueue();
        expect(platform.writes, hasLength(1));
        final pending = helperUnderTest.runCommand(
          '/mc reboot',
          terminalId: session.id,
        );
        await pumpEventQueue();
        helperUnderTest.toggle(session.id);
        expect(
          await pending.timeout(const Duration(seconds: 1)),
          strings.mcResponseTimeout,
        );
        gate.complete();
        await blocked;
        await pumpEventQueue();
        expect(
          platform.writes.map((write) => utf8.decode(write.value)).toList(),
          [slowFrame],
        );
      },
    );

    test(
      'reboot ignores periodic telemetry and waits for its ack id',
      () async {
        var calls = 0;
        platform.onCommandLine = (command) {
          final id = command['id'] as int;
          expect(command['type'], 'restart');
          expect(command['confirm'], 'restart');
          calls++;
          platform.updateCharacteristicValue(
            _deviceId,
            microConStatusUuid,
            Uint8List.fromList(
              utf8.encode('{"proto":1,"type":"status","baud":115200}\n'),
            ),
            null,
            serviceId: microConServiceUuid,
          );
          platform.updateCharacteristicValue(
            _deviceId,
            microConStatusUuid,
            Uint8List.fromList(utf8.encode('{"id":$id,"ok":true}\n')),
            null,
            serviceId: microConServiceUuid,
          );
        };
        expect(await helper().runCommand('/mc reboot'), strings.mcRestartDone);
        expect(calls, 1);
      },
    );

    test(
      'control frames exceeding effective MTU fail explicitly before writing',
      () async {
        platform.mtuValue = 23;
        final lowLink = await BleConnection.connect(
          _profile(),
          onData: (_) {},
          onClosed: () {},
        );
        addTearDown(lowLink.close);
        final lowSession = MicroConSession(
          id: session.id,
          deviceName: 'Bridge',
          deviceAddress: _deviceId,
          connected: true,
          link: lowLink,
        );
        expect(lowLink.effectiveMtu, 23);
        final cases = <String, Map<String, Object?>>{
          '/mc baud 115200': {
            'proto': 1,
            'type': 'set_baud',
            'id': 1,
            'baud': 115200,
            'expectedBaud': 9600,
          },
          '/mc reboot': {
            'proto': 1,
            'type': 'restart',
            'id': 1,
            'confirm': 'restart',
          },
        };
        for (final entry in cases.entries) {
          final helperUnderTest = MicroConHelper(
            sessions: () => [lowSession],
            strings: () => strings,
          );
          final frame = '${jsonEncode(entry.value)}\n';
          expect(
            await helperUnderTest.runCommand(
              entry.key,
              terminalId: lowSession.id,
            ),
            strings.mcFrameTooLarge('${utf8.encode(frame).length}', '20'),
          );
        }
        expect(platform.writes, isEmpty);
      },
    );

    test('status notifications reassemble frames split across packets', () async {
      platform.statusValue = Uint8List.fromList(utf8.encode('{"baud":9600}'));
      platform.onCommandLine = (command) {
        final payload =
            '${jsonEncode({'id': command['id'], 'ok': true, 'note': '设备'})}\n';
        final bytes = utf8.encode(payload);
        final noteStart = payload.indexOf('设备');
        final split = utf8.encode(payload.substring(0, noteStart)).length + 1;
        platform.updateCharacteristicValue(
          _deviceId,
          microConStatusUuid,
          Uint8List.fromList(bytes.sublist(0, split)),
          null,
          serviceId: microConServiceUuid,
        );
        platform.updateCharacteristicValue(
          _deviceId,
          microConStatusUuid,
          Uint8List.fromList(bytes.sublist(split)),
          null,
          serviceId: microConServiceUuid,
        );
      };
      expect(await helper().runCommand('/mc reboot'), strings.mcRestartDone);
      expect(platform.writes, hasLength(1));
    });

    test(
      'disabling helper cancels an in-flight command and frees busy',
      () async {
        platform.statusValue = Uint8List.fromList(utf8.encode('{"baud":9600}'));
        final gate = Completer<void>();
        platform.writeGate = gate;
        final helperUnderTest = helper()..toggle(session.id);
        final pending = helperUnderTest.runCommand(
          '/mc baud 115200',
          terminalId: session.id,
        );
        await pumpEventQueue();
        helperUnderTest.toggle(session.id);
        expect(
          await pending.timeout(const Duration(seconds: 1)),
          strings.mcResponseTimeout,
        );
        helperUnderTest.toggle(session.id);
        expect(
          await helperUnderTest.runCommand(
            '/mc baud bad',
            terminalId: session.id,
          ),
          strings.mcBaudUsage,
        );
        gate.complete();
        await pumpEventQueue();
      },
    );

    test(
      'disabling helper cancels an in-flight status read and frees busy',
      () async {
        platform.statusValue = Uint8List.fromList(utf8.encode('{"baud":9600}'));
        final gate = Completer<void>();
        platform.readGate = gate;
        final helperUnderTest = helper()..toggle(session.id);
        final pending = helperUnderTest.runCommand(
          '/mc status',
          terminalId: session.id,
        );
        for (var i = 0; i < 40 && platform.readCalls == 0; i++) {
          await pumpEventQueue();
        }
        expect(platform.readCalls, 1);
        helperUnderTest.toggle(session.id);
        expect(
          await pending.timeout(const Duration(seconds: 1)),
          strings.mcResponseTimeout,
        );
        expect(
          await helperUnderTest.runCommand('/mc baud bad'),
          strings.mcBaudUsage,
        );
        gate.complete();
        await pumpEventQueue();
      },
    );

    test(
      'closing the BLE link cancels an in-flight command and frees busy',
      () async {
        platform.statusValue = Uint8List.fromList(utf8.encode('{"baud":9600}'));
        final gate = Completer<void>();
        platform.writeGate = gate;
        final helperUnderTest = helper();
        final pending = helperUnderTest.runCommand(
          '/mc baud 115200',
          terminalId: session.id,
        );
        await pumpEventQueue();
        helperUnderTest.onLinkClosed(session.id);
        expect(
          await pending.timeout(const Duration(seconds: 1)),
          strings.mcResponseTimeout,
        );
        expect(
          await helperUnderTest.runCommand(
            '/mc baud bad',
            terminalId: session.id,
          ),
          strings.mcBaudUsage,
        );
        gate.complete();
        await pumpEventQueue();
      },
    );

    test(
      'closing the link while waiting for a status ack cancels the wait',
      () async {
        platform.statusValue = Uint8List.fromList(utf8.encode('{"baud":9600}'));
        final helperUnderTest = helper();
        final pending = helperUnderTest.runCommand(
          '/mc baud 115200',
          terminalId: session.id,
        );
        await pumpEventQueue();
        helperUnderTest.onLinkClosed(session.id);
        expect(
          await pending.timeout(const Duration(seconds: 1)),
          strings.mcResponseTimeout,
        );
        expect(
          await helperUnderTest.runCommand(
            '/mc baud bad',
            terminalId: session.id,
          ),
          strings.mcBaudUsage,
        );
      },
    );

    test('a status stream failure ends the pending wait immediately', () async {
      platform.discoveredServices = [
        BleService(nordicUartServiceUuid, [
          BleCharacteristic(nordicUartNotifyUuid, [
            CharacteristicProperty.notify,
          ], []),
          BleCharacteristic(nordicUartWriteUuid, [
            CharacteristicProperty.write,
          ], []),
        ]),
      ];
      await link.close();
      final nordicLink = await BleConnection.connect(
        const BleProfile(
          id: 'nordic',
          name: 'Nordic',
          deviceId: _deviceId,
          deviceName: 'Bridge',
          serviceUuid: nordicUartServiceUuid,
        ),
        onData: (_) {},
        onClosed: () {},
      );
      addTearDown(nordicLink.close);
      final statusController = StreamController<Uint8List>.broadcast();
      platform.statusStreamController = statusController;
      addTearDown(statusController.close);
      final nordicSession = MicroConSession(
        id: session.id,
        deviceName: 'Bridge',
        deviceAddress: _deviceId,
        connected: true,
        link: nordicLink,
      );
      platform.statusValue = Uint8List.fromList(utf8.encode('{"baud":9600}'));
      final helperUnderTest = MicroConHelper(
        sessions: () => [nordicSession],
        strings: () => strings,
      );
      final pending = helperUnderTest.runCommand(
        '/mc reboot',
        terminalId: nordicSession.id,
      );
      await pumpEventQueue();
      statusController.addError(StateError('link died'));
      expect(
        await pending.timeout(const Duration(seconds: 1)),
        strings.mcResponseTimeout,
      );
    });

    test(
      'a status stream failure during an in-flight write cancels immediately',
      () async {
        platform.statusValue = Uint8List.fromList(utf8.encode('{"baud":9600}'));
        final controller = StreamController<Uint8List>.broadcast();
        platform.statusStreamController = controller;
        addTearDown(controller.close);
        final gate = Completer<void>();
        platform.writeGate = gate;
        addTearDown(() {
          if (!gate.isCompleted) gate.complete();
        });
        final helperUnderTest = helper();
        final pending = helperUnderTest.runCommand(
          '/mc reboot',
          terminalId: session.id,
        );
        for (var i = 0; i < 40 && platform.writes.isEmpty; i++) {
          await pumpEventQueue();
        }
        expect(platform.writes, hasLength(1));
        controller.addError(StateError('link died'));
        expect(
          await pending.timeout(const Duration(seconds: 1)),
          strings.mcResponseTimeout,
        );
        expect(
          await helperUnderTest.runCommand('/mc baud bad'),
          strings.mcBaudUsage,
        );
        gate.complete();
        await pumpEventQueue();
      },
    );

    test(
      'a timed-out status unsubscribe taints the link for new subscriptions',
      () async {
        platform.discoveredServices = [
          BleService(microConServiceUuid, [
            BleCharacteristic(microConCommandUuid, [
              CharacteristicProperty.write,
            ], []),
            BleCharacteristic(microConStatusUuid, [
              CharacteristicProperty.notify,
              CharacteristicProperty.read,
            ], []),
            BleCharacteristic(nordicUartNotifyUuid, [
              CharacteristicProperty.notify,
            ], []),
          ]),
        ];
        await link.close();
        final taintedLink = await BleConnection.connect(
          _profile(),
          onData: (_) {},
          onClosed: () {},
        );
        addTearDown(taintedLink.close);
        final taintedSession = MicroConSession(
          id: session.id,
          deviceName: 'Bridge',
          deviceAddress: _deviceId,
          connected: true,
          link: taintedLink,
        );
        final gate = Completer<void>();
        platform.unsubscribeGate = gate;
        addTearDown(() {
          if (!gate.isCompleted) gate.complete();
        });
        final cleaned = await taintedLink.unsubscribeCharacteristic(
          microConServiceUuid,
          microConStatusUuid,
          timeout: const Duration(milliseconds: 50),
        );
        expect(cleaned, isFalse);
        expect(taintedLink.notificationStateTainted, isTrue);
        platform.notifiableCalls.clear();
        expect(
          await helper(sessions: () => [taintedSession])
              .runCommand('/mc reboot', terminalId: taintedSession.id),
          strings.mcFailed(strings.bleDisconnected),
        );
        expect(platform.writes, isEmpty);
        expect(platform.notifiableCalls, isEmpty);
      },
    );

    test(
      'a complete ack line survives an oversized trailing junk batch',
      () async {
        platform.statusValue = Uint8List.fromList(utf8.encode('{"baud":9600}'));
        platform.onCommandLine = (command) {
          final id = command['id'] as int;
          final ack = utf8.encode('{"id":$id,"ok":true}\n');
          // The junk tail keeps the buffer over the size cap, but the ack line
          // in front of it must still be consumed before the overflow drop.
          final junk = List<int>.filled(5000, 0x61);
          platform.updateCharacteristicValue(
            _deviceId,
            microConStatusUuid,
            Uint8List.fromList([...ack, ...junk]),
            null,
            serviceId: microConServiceUuid,
          );
        };
        expect(await helper().runCommand('/mc reboot'), strings.mcRestartDone);
      },
    );

    test('a busy operation rejects concurrent commands', () async {
      platform.statusValue = Uint8List.fromList(utf8.encode('{"baud":9600}'));
      final gate = Completer<void>();
      platform.writeGate = gate;
      platform.onCommandLine = (command) {
        platform.updateCharacteristicValue(
          _deviceId,
          microConStatusUuid,
          Uint8List.fromList(
            utf8.encode('{"id":${command['id']},"ok":true}\n'),
          ),
          null,
          serviceId: microConServiceUuid,
        );
      };
      final helperUnderTest = helper();
      final first = helperUnderTest.runCommand('/mc baud 115200');
      await pumpEventQueue();
      expect(await helperUnderTest.runCommand('/mc reboot'), strings.mcBusy);
      final readsBeforeStatus = platform.readCalls;
      expect(
        await helperUnderTest.runCommand('/mc status', terminalId: session.id),
        strings.mcBusy,
      );
      expect(platform.readCalls, readsBeforeStatus);
      gate.complete();
      expect(await first, strings.mcBaudOk('115200', 'Bridge'));
    });

    test('runCommand contains localization failures', () async {
      final broken = MicroConHelper(
        sessions: () => const [],
        strings: () => throw StateError('missing localizations'),
      );
      expect(await broken.runCommand('/mc help'), '');
    });

    test(
      'status subscription teardown completes before resubscribing',
      () async {
        platform.discoveredServices = [
          BleService(nordicUartServiceUuid, [
            BleCharacteristic(nordicUartNotifyUuid, [
              CharacteristicProperty.notify,
            ], []),
            BleCharacteristic(nordicUartWriteUuid, [
              CharacteristicProperty.write,
            ], []),
          ]),
        ];
        await link.close();
        final nordicLink = await BleConnection.connect(
          const BleProfile(
            id: 'nordic',
            name: 'Nordic',
            deviceId: _deviceId,
            deviceName: 'Bridge',
            serviceUuid: nordicUartServiceUuid,
          ),
          onData: (_) {},
          onClosed: () {},
        );
        addTearDown(nordicLink.close);
        final nordicSession = MicroConSession(
          id: session.id,
          deviceName: 'Bridge',
          deviceAddress: _deviceId,
          connected: true,
          link: nordicLink,
        );
        platform.statusValue = Uint8List.fromList(utf8.encode('{"baud":9600}'));
        final unsubscribeGate = Completer<void>();
        platform.unsubscribeGate = unsubscribeGate;
        final helperUnderTest = MicroConHelper(
          sessions: () => [nordicSession],
          strings: () => strings,
        );
        int notifications() => platform.notifiableCalls
            .where(
              (call) =>
                  call.characteristic == microConStatusUuid &&
                  call.property == BleInputProperty.notification,
            )
            .length;
        int unsubscriptions() => platform.notifiableCalls
            .where(
              (call) =>
                  call.characteristic == microConStatusUuid &&
                  call.property == BleInputProperty.disabled,
            )
            .length;
        final baseline = notifications();

        final first = helperUnderTest.runCommand(
          '/mc reboot',
          terminalId: nordicSession.id,
        );
        for (var i = 0; i < 40 && notifications() == baseline; i++) {
          await pumpEventQueue();
        }
        expect(notifications(), baseline + 1);
        helperUnderTest.onLinkClosed(nordicSession.id);
        expect(
          await first.timeout(const Duration(seconds: 1)),
          strings.mcResponseTimeout,
        );
        await pumpEventQueue();
        expect(unsubscriptions(), 1);

        final second = helperUnderTest.runCommand(
          '/mc reboot',
          terminalId: nordicSession.id,
        );
        for (var i = 0; i < 10; i++) {
          await pumpEventQueue();
        }
        expect(notifications(), baseline + 1);
        unsubscribeGate.complete();
        for (var i = 0; i < 40 && notifications() < baseline + 2; i++) {
          await pumpEventQueue();
        }
        expect(notifications(), baseline + 2);
        helperUnderTest.onLinkClosed(nordicSession.id);
        expect(
          await second.timeout(const Duration(seconds: 1)),
          strings.mcResponseTimeout,
        );
      },
    );

    test(
      'cancelling while waiting for status teardown does not subscribe again',
      () async {
        platform.discoveredServices = [
          BleService(microConServiceUuid, [
            BleCharacteristic(microConCommandUuid, [
              CharacteristicProperty.write,
            ], []),
            BleCharacteristic(microConStatusUuid, [
              CharacteristicProperty.notify,
              CharacteristicProperty.read,
            ], []),
            BleCharacteristic(nordicUartNotifyUuid, [
              CharacteristicProperty.notify,
            ], []),
          ]),
        ];
        await link.close();
        platform.notifiableCalls.clear();
        final statusLink = await BleConnection.connect(
          _profile(),
          onData: (_) {},
          onClosed: () {},
        );
        addTearDown(statusLink.close);
        final statusSession = MicroConSession(
          id: 'ble-status',
          deviceName: 'Bridge',
          deviceAddress: _deviceId,
          connected: true,
          link: statusLink,
        );
        platform.statusValue = Uint8List.fromList(utf8.encode('{"baud":9600}'));
        platform.onCommandLine = (command) {
          platform.updateCharacteristicValue(
            _deviceId,
            microConStatusUuid,
            Uint8List.fromList(
              utf8.encode('{"id":${command['id']},"ok":true}\n'),
            ),
            null,
            serviceId: microConServiceUuid,
          );
        };
        final unsubscribeGate = Completer<void>();
        platform.unsubscribeGate = unsubscribeGate;
        addTearDown(() {
          if (!unsubscribeGate.isCompleted) unsubscribeGate.complete();
        });
        int notifications() => platform.notifiableCalls
            .where(
              (call) =>
                  call.characteristic == microConStatusUuid &&
                  call.property == BleInputProperty.notification,
            )
            .length;
        int unsubscriptions() => platform.notifiableCalls
            .where(
              (call) =>
                  call.characteristic == microConStatusUuid &&
                  call.property == BleInputProperty.disabled,
            )
            .length;
        final helperUnderTest = MicroConHelper(
          sessions: () => [statusSession],
          strings: () => strings,
        );
        helperUnderTest.toggle(statusSession.id);
        expect(
          await helperUnderTest.runCommand(
            '/mc reboot',
            terminalId: statusSession.id,
          ),
          strings.mcRestartDone,
        );
        expect(notifications(), 1);
        helperUnderTest.toggle(statusSession.id);
        for (var i = 0; i < 40 && unsubscriptions() == 0; i++) {
          await pumpEventQueue();
        }
        expect(unsubscriptions(), 1);
        helperUnderTest.toggle(statusSession.id);
        final pending = helperUnderTest.runCommand(
          '/mc reboot',
          terminalId: statusSession.id,
        );
        await pumpEventQueue();
        helperUnderTest.toggle(statusSession.id);
        expect(
          await pending.timeout(const Duration(seconds: 1)),
          strings.mcResponseTimeout,
        );
        unsubscribeGate.complete();
        for (var i = 0; i < 40; i++) {
          await pumpEventQueue();
        }
        expect(notifications(), 1);
      },
    );

    test(
      'a status stream error does not cancel an in-flight status read',
      () async {
        final controller = StreamController<Uint8List>.broadcast();
        platform.statusStreamController = controller;
        addTearDown(controller.close);
        platform.statusValue = Uint8List.fromList(utf8.encode('{"baud":9600}'));
        platform.onCommandLine = (command) {
          controller.add(
            Uint8List.fromList(
              utf8.encode('{"id":${command['id']},"ok":true}\n'),
            ),
          );
        };
        final helperUnderTest = helper();
        expect(
          await helperUnderTest.runCommand(
            '/mc reboot',
            terminalId: session.id,
          ),
          strings.mcRestartDone,
        );
        final gate = Completer<void>();
        platform.readGate = gate;
        final pending = helperUnderTest.runCommand(
          '/mc status',
          terminalId: session.id,
        );
        for (var i = 0; i < 40 && platform.readCalls == 0; i++) {
          await pumpEventQueue();
        }
        expect(platform.readCalls, 1);
        controller.addError(StateError('stale stream'));
        await pumpEventQueue();
        gate.complete();
        expect(
          await pending.timeout(const Duration(seconds: 1)),
          [
            strings.mcDetailCurrent('9600'),
            strings.mcDetailMtu('247'),
          ].join(strings.mcDetailJoiner),
        );
      },
    );

    test(
      'disabling one enabled terminal drops only that status subscription',
      () async {
        platform.discoveredServices = [
          BleService(nordicUartServiceUuid, [
            BleCharacteristic(nordicUartNotifyUuid, [
              CharacteristicProperty.notify,
            ], []),
            BleCharacteristic(nordicUartWriteUuid, [
              CharacteristicProperty.write,
            ], []),
          ]),
        ];
        await link.close();
        final nordicLink = await BleConnection.connect(
          const BleProfile(
            id: 'nordic',
            name: 'Nordic',
            deviceId: _deviceId,
            deviceName: 'Bridge',
            serviceUuid: nordicUartServiceUuid,
          ),
          onData: (_) {},
          onClosed: () {},
        );
        addTearDown(nordicLink.close);
        final controller = StreamController<Uint8List>.broadcast();
        platform.statusStreamController = controller;
        addTearDown(controller.close);
        final first = MicroConSession(
          id: 'ble-first',
          deviceName: 'Bridge',
          deviceAddress: _deviceId,
          connected: true,
          link: nordicLink,
        );
        final second = MicroConSession(
          id: 'ble-second',
          deviceName: 'Bridge',
          deviceAddress: _deviceId,
          connected: true,
          link: nordicLink,
        );
        platform.statusValue = Uint8List.fromList(utf8.encode('{"baud":9600}'));
        platform.onCommandLine = (command) {
          controller.add(
            Uint8List.fromList(
              utf8.encode('{"id":${command['id']},"ok":true}\n'),
            ),
          );
        };
        final helperUnderTest = MicroConHelper(
          sessions: () => [first, second],
          strings: () => strings,
        );
        helperUnderTest.toggle(first.id);
        helperUnderTest.toggle(second.id);
        expect(
          await helperUnderTest.runCommand('/mc reboot', terminalId: first.id),
          strings.mcRestartDone,
        );
        int unsubscriptions() => platform.notifiableCalls
            .where(
              (call) =>
                  call.characteristic == microConStatusUuid &&
                  call.property == BleInputProperty.disabled,
            )
            .length;
        expect(unsubscriptions(), 0);
        helperUnderTest.toggle(first.id);
        for (var i = 0; i < 40 && unsubscriptions() == 0; i++) {
          await pumpEventQueue();
        }
        expect(unsubscriptions(), 1);
        expect(helperUnderTest.isEnabled(first.id), isFalse);
        expect(helperUnderTest.isEnabled(second.id), isTrue);
      },
    );

    test('status stream errors invalidate the subscription so commands resubscribe', () async {
      platform.discoveredServices = [
        BleService(nordicUartServiceUuid, [
          BleCharacteristic(nordicUartNotifyUuid, [
            CharacteristicProperty.notify,
          ], []),
          BleCharacteristic(nordicUartWriteUuid, [
            CharacteristicProperty.write,
          ], []),
        ]),
      ];
      await link.close();
      final nordicLink = await BleConnection.connect(
        const BleProfile(
          id: 'nordic',
          name: 'Nordic',
          deviceId: _deviceId,
          deviceName: 'Bridge',
          serviceUuid: nordicUartServiceUuid,
        ),
        onData: (_) {},
        onClosed: () {},
      );
      addTearDown(nordicLink.close);
      final statusController = StreamController<Uint8List>.broadcast();
      platform.statusStreamController = statusController;
      addTearDown(statusController.close);
      final nordicSession = MicroConSession(
        id: session.id,
        deviceName: 'Bridge',
        deviceAddress: _deviceId,
        connected: true,
        link: nordicLink,
      );
      platform.statusValue = Uint8List.fromList(utf8.encode('{"baud":9600}'));
      platform.onCommandLine = (command) {
        final id = command['id'] as int;
        if (id >= 2) {
          statusController.add(
            Uint8List.fromList(utf8.encode('{"id":$id,"ok":true}\n')),
          );
        }
      };
      final helperUnderTest = MicroConHelper(
        sessions: () => [nordicSession],
        strings: () => strings,
      );
      int notifications() => platform.notifiableCalls
          .where(
            (call) =>
                call.characteristic == microConStatusUuid &&
                call.property == BleInputProperty.notification,
          )
          .length;
      int unsubscriptions() => platform.notifiableCalls
          .where(
            (call) =>
                call.characteristic == microConStatusUuid &&
                call.property == BleInputProperty.disabled,
          )
          .length;
      final baseline = notifications();

      final first = helperUnderTest.runCommand(
        '/mc reboot',
        terminalId: nordicSession.id,
      );
      for (var i = 0; i < 40 && notifications() == baseline; i++) {
        await pumpEventQueue();
      }
      expect(notifications(), baseline + 1);
      statusController.addError(StateError('stream failed'));
      for (var i = 0; i < 40 && unsubscriptions() < 1; i++) {
        await pumpEventQueue();
      }
      expect(unsubscriptions(), 1);
      helperUnderTest.onLinkClosed(nordicSession.id);
      expect(
        await first.timeout(const Duration(seconds: 1)),
        strings.mcResponseTimeout,
      );
      final second = helperUnderTest.runCommand(
        '/mc reboot',
        terminalId: nordicSession.id,
      );
      expect(
        await second.timeout(const Duration(seconds: 2)),
        strings.mcRestartDone,
      );
      expect(notifications(), baseline + 2);
    });

    test('help and unknown command resolve from the active locale', () async {
      final helperUnderTest = helper();
      expect(
        await helperUnderTest.runCommand('/mc help'),
        strings.mcHelp(strings.microconHelper),
      );
      expect(
        await helperUnderTest.runCommand('/mc h'),
        strings.mcHelp(strings.microconHelper),
      );
      expect(
        await helperUnderTest.runCommand('/mc nope'),
        strings.mcUnknown('nope'),
      );
    });

    test('disabling the last terminal releases helper state without dropping link notifications', () async {
      platform.statusValue = Uint8List.fromList(utf8.encode('{"baud":9600}'));
      platform.onCommandLine = (command) {
        platform.updateCharacteristicValue(
          _deviceId,
          microConStatusUuid,
          Uint8List.fromList(
            utf8.encode('{"id":${command['id']},"ok":true}\n'),
          ),
          null,
          serviceId: microConServiceUuid,
        );
      };
      final helperUnderTest = helper();
      helperUnderTest.toggle(session.id);
      expect(
        await helperUnderTest.runCommand(
          '/mc baud 115200',
          terminalId: session.id,
        ),
        strings.mcBaudOk('115200', 'Bridge'),
      );
      helperUnderTest.toggle(session.id);
      await pumpEventQueue();
      expect(
        platform.notifiableCalls.where(
          (call) => call.property == BleInputProperty.disabled,
        ),
        isEmpty,
      );
    });
  });
}
