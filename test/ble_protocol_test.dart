import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';
import 'package:oxideterm_mobile/cloud_sync/workspace_sync.dart';
import 'package:oxideterm_mobile/protocols/ble_client.dart';
import 'package:oxideterm_mobile/protocols/ble_stream_codec.dart';
import 'package:oxideterm_mobile/ssh/connections.dart';
import 'package:oxideterm_mobile/ssh/known_hosts.dart';
import 'package:oxideterm_mobile/workspace/ble_profile.dart';
import 'package:oxideterm_mobile/workspace/workspace.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

const _uartService = '6e400001-b5a3-f393-e0a9-e50e24dcca9e';

BleProfile _profile({
  BleLineEnding input = BleLineEnding.none,
  BleLineEnding output = BleLineEnding.none,
  BleEncoding encoding = BleEncoding.utf8,
  BleBackspaceSequence backspace = BleBackspaceSequence.delete,
  BleDeleteSequence delete = BleDeleteSequence.csi3Tilde,
  int? mtu,
  bool localEcho = false,
  bool writeWithoutResponse = true,
}) => BleProfile(
  id: 'b1',
  name: 'Bridge',
  deviceId: 'c0:aa:bb:cc:dd:ee',
  deviceName: 'Serial-Bridge',
  serviceUuid: _uartService,
  inputLineEnding: input,
  outputLineEnding: output,
  encoding: encoding,
  backspaceSequence: backspace,
  deleteSequence: delete,
  localEcho: localEcho,
  mtu: mtu,
  writeWithoutResponse: writeWithoutResponse,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('canonicalBleUuid expands short forms and rejects invalid input', () {
    expect(canonicalBleUuid('0x180D'), '0000180d-0000-1000-8000-00805f9b34fb');
    expect(
      canonicalBleUuid('6E400001-B5A3-F393-E0A9-E50E24DCCA9E'),
      _uartService,
    );
    expect(canonicalBleUuid('not-a-uuid'), isNull);
    expect(canonicalBleUuid('180D-0000'), isNull);
  });

  test('BleProfile round-trips json and rejects incomplete configs', () {
    final profile = _profile(
      input: BleLineEnding.crlf,
      output: BleLineEnding.lf,
      encoding: BleEncoding.gbk,
      backspace: BleBackspaceSequence.controlH,
      delete: BleDeleteSequence.delete,
    );
    final restored = BleProfile.fromJson(profile.toJson());
    expect(restored.id, profile.id);
    expect(restored.deviceId, profile.deviceId);
    expect(restored.serviceUuid, profile.serviceUuid);
    expect(restored.inputLineEnding, BleLineEnding.crlf);
    expect(restored.outputLineEnding, BleLineEnding.lf);
    expect(restored.encoding, BleEncoding.gbk);
    expect(restored.backspaceSequence, BleBackspaceSequence.controlH);
    expect(restored.deleteSequence, BleDeleteSequence.delete);
    expect(restored.valid, isTrue);

    expect(
      const BleProfile(
        id: 'x',
        name: 'Missing service',
        deviceId: 'c0:aa:bb:cc:dd:ee',
      ).valid,
      isFalse,
    );
    expect(
      const BleProfile(
        id: 'x',
        name: 'Missing device',
        deviceId: '',
        serviceUuid: _uartService,
      ).valid,
      isFalse,
    );
  });

  test('openBle rejects a second terminal for the same BLE device', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final known = KnownHosts();
    await known.load();
    addTearDown(known.dispose);
    final manager = SshConnections(knownHosts: known, findHost: (_) => null);
    addTearDown(manager.dispose);

    final first = manager.openBle(_profile());
    expect(first, isNotNull);
    expect(manager.sessions.length, 1);

    final duplicate = BleProfile(
      id: 'b2',
      name: 'Bridge 2',
      deviceId: 'C0:AA:BB:CC:DD:EE',
      serviceUuid: _uartService,
    );
    expect(manager.openBle(duplicate), isNull);
    expect(manager.sessions.length, 1);

    manager.closeSession(first!);
    expect(manager.openBle(duplicate), isNotNull);
  });

  test('BleStreamCodec rewrites backspace/delete and input line endings', () {
    final crlf = BleStreamCodec(
      _profile(
        input: BleLineEnding.crlf,
        backspace: BleBackspaceSequence.controlH,
        delete: BleDeleteSequence.delete,
      ),
    );
    final bytes = crlf.encodeInput('a\x7fb\x1b[3~c\r\nd\re\nf');
    expect(bytes, [
      0x61,
      0x08,
      0x62,
      0x7f,
      0x63,
      0x0d,
      0x0a,
      0x64,
      0x0d,
      0x0a,
      0x65,
      0x0d,
      0x0a,
      0x66,
    ]);

    final csi = BleStreamCodec(_profile());
    expect(csi.encodeInput('\x1b[3~'), [0x1b, 0x5b, 0x33, 0x7e]);
  });

  test(
    'BleStreamCodec holds split multi-byte sequences across notifications',
    () {
      final gbk = BleStreamCodec(_profile(encoding: BleEncoding.gbk));
      expect(gbk.decodeOutput([0xd6]), '');
      expect(gbk.decodeOutput([0xd0, 0xce, 0xc4]), '中文');
      expect(gbk.encodeInput('中文'), [0xd6, 0xd0, 0xce, 0xc4]);

      final big5 = BleStreamCodec(_profile(encoding: BleEncoding.big5));
      expect(big5.decodeOutput([0xa4]), '');
      expect(big5.decodeOutput([0xa4, 0xa4, 0xe5]), '中文');
      expect(big5.encodeInput('中文'), [0xa4, 0xa4, 0xa4, 0xe5]);

      final utf8Codec = BleStreamCodec(_profile());
      final utf8Bytes = utf8.encode('中文');
      expect(utf8Codec.decodeOutput(utf8Bytes.sublist(0, 1)), '');
      expect(utf8Codec.decodeOutput(utf8Bytes.sublist(1)), '中文');
    },
  );

  test('BleStreamCodec round-trips supported encodings', () {
    final cases = [
      (BleEncoding.gbk, '中', [0xd6, 0xd0]),
      (BleEncoding.big5, '中', [0xa4, 0xa4]),
      (BleEncoding.shiftJis, 'あ', [0x82, 0xa0]),
      (BleEncoding.eucJp, 'あ', [0xa4, 0xa2]),
      (BleEncoding.eucKr, '가', [0xb0, 0xa1]),
      (BleEncoding.windows1252, 'é', [0xe9]),
    ];
    for (final (encoding, text, bytes) in cases) {
      final codec = BleStreamCodec(_profile(encoding: encoding));
      expect(codec.decodeOutput(bytes), text, reason: '$encoding decode');
      expect(codec.encodeInput(text), bytes, reason: '$encoding encode');
    }
  });

  test(
    'BleStreamCodec converts output line endings across chunk boundaries',
    () {
      final codec = BleStreamCodec(_profile(output: BleLineEnding.lf));
      expect(codec.decodeOutput([0x61, 0x0d]), 'a\n');
      expect(codec.decodeOutput([0x0a, 0x62, 0x0d, 0x63]), 'b\nc');
    },
  );

  test('BleStreamCodec replaces malformed UTF-8 and keeps streaming state', () {
    final codec = BleStreamCodec(_profile());
    expect(codec.decodeOutput([0x61, 0xff, 0xe4, 0xb8]), 'a\uFFFD');
    expect(codec.decodeOutput([0xad]), '中');
  });

  test('BleStreamCodec local echo follows output line endings and keys', () {
    final codec = BleStreamCodec(
      _profile(
        input: BleLineEnding.cr,
        output: BleLineEnding.crlf,
        backspace: BleBackspaceSequence.controlH,
      ),
    );
    expect(codec.decodeOutput([0x0d]), '\r\n');
    final bytes = codec.encodeInput('\n\x7f');
    expect(bytes, [0x0d, 0x08]);
    expect(codec.decodeLocalEcho(bytes), '\r\n\x08');

    final raw = BleStreamCodec(
      _profile(
        input: BleLineEnding.cr,
        backspace: BleBackspaceSequence.controlH,
      ),
    );
    expect(raw.decodeLocalEcho(raw.encodeInput('\n\x7f')), '\r\x08');
  });

  test('BleStreamCodec holds Shift_JIS lead bytes through 0xFC', () {
    final single = BleStreamCodec(_profile(encoding: BleEncoding.shiftJis));
    final split = BleStreamCodec(_profile(encoding: BleEncoding.shiftJis));
    final expected = single.decodeOutput([0xf0, 0x40]);
    expect(split.decodeOutput([0xf0]), '');
    expect(split.decodeOutput([0x40]), expected);
  });

  test('BleStreamCodec encodes and splits four-byte GB18030 characters', () {
    final codec = BleStreamCodec(_profile(encoding: BleEncoding.gb18030));
    // encoding_rs (the desktop baseline) maps ḿ through the GBK two-byte plane.
    expect(codec.encodeInput('中😀ḿ'), [
      0xd6,
      0xd0,
      0x94,
      0x39,
      0xfc,
      0x36,
      0xa8,
      0xbc,
    ]);
    expect(codec.decodeOutput([0xd6, 0xd0, 0x94, 0x39, 0xfc]), '中');
    expect(codec.decodeOutput([0x36, 0x81, 0x35, 0xf4, 0x37]), '😀\u{E7C7}');
    // The euro sign decodes from the single byte 0x80 and encodes through
    // the GBK plane, matching the desktop runtime exactly.
    expect(codec.decodeOutput([0x80]), '€');
    expect(codec.encodeInput('€'), [0xa2, 0xe3]);
    expect(codec.decodeOutput([0xa2, 0xe3]), '€');
    // U+E7B3's canonical GB18030 form is the 2-byte pair 0xA7F6.
    final privateUse = String.fromCharCode(0xE7B3);
    expect(codec.encodeInput(privateUse), [0xA7, 0xF6]);
    expect(codec.decodeOutput([0xA7, 0xF6]), privateUse);
  });

  test('BleStreamCodec replaces non-BMP input for legacy encodings', () {
    for (final encoding in BleEncoding.values) {
      if (encoding == BleEncoding.utf8 || encoding == BleEncoding.gb18030) {
        continue;
      }
      final codec = BleStreamCodec(_profile(encoding: encoding));
      expect(codec.encodeInput('A😀B'), [
        0x41,
        0x3f,
        0x42,
      ], reason: encoding.name);
    }
  });

  test('BleStreamCodec substitutes ? for unmappable BMP characters', () {
    // Each legacy encoding must turn a character it cannot represent into '?'
    // instead of throwing or emitting garbage bytes.
    final gbk = BleStreamCodec(_profile(encoding: BleEncoding.gbk));
    expect(gbk.encodeInput('Þ'), [0x3f]);
    expect(
      BleStreamCodec(_profile(encoding: BleEncoding.shiftJis)).encodeInput('가'),
      [0x3f],
    );
    expect(
      BleStreamCodec(_profile(encoding: BleEncoding.eucJp)).encodeInput('가'),
      [0x3f],
    );
    expect(
      BleStreamCodec(_profile(encoding: BleEncoding.eucKr)).encodeInput('ḿ'),
      [0x3f],
    );
    expect(
      BleStreamCodec(_profile(encoding: BleEncoding.big5)).encodeInput('가'),
      [0x3f],
    );
    expect(
      BleStreamCodec(_profile(encoding: BleEncoding.windows1252))
          .encodeInput('中'),
      [0x3f],
    );

    // Mappable characters keep their real encodings.
    expect(gbk.encodeInput('中'), [0xd6, 0xd0]);
    expect(gbk.encodeInput('ḿ'), [0xa8, 0xbc]);
    expect(
      BleStreamCodec(_profile(encoding: BleEncoding.shiftJis)).encodeInput('あ'),
      [0x82, 0xa0],
    );
    expect(
      BleStreamCodec(_profile(encoding: BleEncoding.eucJp)).encodeInput('あ'),
      [0xa4, 0xa2],
    );
    expect(
      BleStreamCodec(_profile(encoding: BleEncoding.eucKr)).encodeInput('가'),
      [0xb0, 0xa1],
    );
    expect(
      BleStreamCodec(_profile(encoding: BleEncoding.windows1252))
          .encodeInput('é'),
      [0xe9],
    );
  });

  test('selectBleChannel prefers NUS and honored write preferences', () {
    const nus = BleGattServiceInfo(
      uuid: _uartService,
      characteristics: [
        BleGattCharacteristicInfo(
          uuid: nordicUartWriteUuid,
          canNotify: false,
          canIndicate: false,
          canWrite: true,
          canWriteWithoutResponse: true,
        ),
        BleGattCharacteristicInfo(
          uuid: nordicUartNotifyUuid,
          canNotify: true,
          canIndicate: false,
          canWrite: false,
          canWriteWithoutResponse: false,
        ),
      ],
    );
    final preferred = selectBleChannel(nus)!;
    expect(preferred.notifyUuid, nordicUartNotifyUuid);
    expect(preferred.writeUuid, nordicUartWriteUuid);
    expect(preferred.useIndicate, isFalse);
    expect(preferred.withoutResponse, isTrue);

    final acknowledged = selectBleChannel(nus, preferWithoutResponse: false)!;
    expect(acknowledged.withoutResponse, isFalse);

    const indicateOnly = BleGattServiceInfo(
      uuid: _uartService,
      characteristics: [
        BleGattCharacteristicInfo(
          uuid: '00002a37-0000-1000-8000-00805f9b34fb',
          canNotify: false,
          canIndicate: true,
          canWrite: false,
          canWriteWithoutResponse: false,
        ),
        BleGattCharacteristicInfo(
          uuid: '00002a38-0000-1000-8000-00805f9b34fb',
          canNotify: false,
          canIndicate: false,
          canWrite: false,
          canWriteWithoutResponse: true,
        ),
      ],
    );
    final indicate = selectBleChannel(indicateOnly)!;
    expect(indicate.useIndicate, isTrue);
    expect(indicate.withoutResponse, isTrue);

    const noNotify = BleGattServiceInfo(
      uuid: _uartService,
      characteristics: [
        BleGattCharacteristicInfo(
          uuid: nordicUartWriteUuid,
          canNotify: false,
          canIndicate: false,
          canWrite: true,
          canWriteWithoutResponse: true,
        ),
      ],
    );
    expect(selectBleChannel(noNotify), isNull);
  });

  test('chunkBlePayload respects negotiated MTU and caps platform writes', () {
    final data = Uint8List.fromList(List.generate(50, (i) => i));
    expect(chunkBlePayload(data, 23).map((c) => c.length).toList(), [
      20,
      20,
      10,
    ]);
    expect(chunkBlePayload(data, 185).map((c) => c.length).toList(), [50]);
    final large = Uint8List(600);
    expect(chunkBlePayload(large, 517).map((c) => c.length).toList(), [
      512,
      88,
    ]);
    expect(chunkBlePayload(Uint8List(0), 23), isEmpty);
  });

  test('bleServiceDisplayName mirrors desktop short-name fallbacks', () {
    expect(bleServiceDisplayName(_uartService), 'NUS');
    expect(
      bleServiceDisplayName('0000180f-0000-1000-8000-00805f9b34fb'),
      'Battery Service',
    );
    expect(
      bleServiceDisplayName('0000fb00-0000-1000-8000-00805f9b34fb'),
      '0xFB00',
    );
    expect(
      bleServiceDisplayName('0000fd5d-b5a3-f393-e0a9-e50e24dcca9e'),
      '0000fd5d-b5a3-f393-e0a9-e50e24dcca9e',
    );
    expect(bleServiceDisplayName('not-a-uuid'), 'not-a-uuid');
  });

  test(
    'localSyncBles maps to desktop fields and syncBleUpdates restores options',
    () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final workspace = await Workspace.load();
      addTearDown(workspace.dispose);
      final profile = _profile(
        input: BleLineEnding.lf,
        output: BleLineEnding.crlf,
        encoding: BleEncoding.gbk,
        backspace: BleBackspaceSequence.controlH,
        delete: BleDeleteSequence.controlH,
        mtu: 185,
        localEcho: true,
        writeWithoutResponse: false,
      );
      await workspace.saveBleProfile(profile);
      final rows = localSyncBles(workspace);
      expect(rows.single['device_id'], 'c0:aa:bb:cc:dd:ee');
      expect(rows.single['encoding'], 'gbk');
      expect(rows.single['backspace_sequence'], 'controlH');
      expect(rows.single['mtu'], 185);
      expect(rows.single['write_without_response'], false);

      final updates = syncBleUpdates(
        workspace,
        {
          'b2': {
            'name': 'Sensor',
            'group': 'Lab',
            'configuration': {
              'device_mac': 'd0:aa:bb:cc:dd:ee',
              'device_name': 'Sensor',
              'service_uuid': _uartService,
              'encoding': 'big5',
              'backspace_sequence': 'delete',
              'delete_sequence': 'delete',
              'input_line_ending': 'cr',
              'output_line_ending': 'lf',
              'local_echo': true,
              'mtu': 247,
              'write_without_response': false,
            },
          },
        },
        ['b2'],
      );
      final restored = updates.single;
      expect(restored.group, 'Lab');
      expect(restored.profile.deviceId, 'd0:aa:bb:cc:dd:ee');
      expect(restored.profile.encoding, BleEncoding.big5);
      expect(restored.profile.deleteSequence, BleDeleteSequence.delete);
      expect(restored.profile.inputLineEnding, BleLineEnding.cr);
      expect(restored.profile.localEcho, isTrue);
      expect(restored.profile.mtu, 247);
      expect(restored.profile.valid, isTrue);
    },
  );

  test('syncBleUpdates reads desktop terminal fields and appliedBleIds excludes name-only profiles', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final workspace = await Workspace.load();
    addTearDown(workspace.dispose);
    final rows = {
      'b2': {
        'name': 'Sensor',
        'configuration': {
          'device_mac': 'd0:aa:bb:cc:dd:ee',
          'service_uuid': _uartService,
          'terminal': {
            'encoding': 'shift_jis',
            'backspaceSequence': 'controlH',
            'deleteSequence': 'delete',
          },
        },
      },
      'b3': {
        'name': 'Name only',
        'configuration': {
          'device_name': 'Sensor',
          'service_uuid': _uartService,
        },
      },
    };
    final profile = syncBleUpdates(workspace, rows, ['b2']).single.profile;
    expect(profile.valid, isTrue);
    expect(profile.encoding, BleEncoding.shiftJis);
    expect(profile.backspaceSequence, BleBackspaceSequence.controlH);
    expect(profile.deleteSequence, BleDeleteSequence.delete);
    expect(appliedBleIds(workspace, rows), ['b2']);
  });

  test(
    'platformVisiblePreview hides BLE rows whose identity is unusable here',
    () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final macRow = {
        'name': 'Desk sensor',
        'configuration': {
          'device_mac': 'd0:aa:bb:cc:dd:ee',
          'service_uuid': _uartService,
        },
      };
      final iosRow = {
        'name': 'Phone sensor',
        'configuration': {
          'platform_identifier': '11111111-2222-3333-4444-555555555555',
          'service_uuid': _uartService,
        },
      };
      final preview = <String, dynamic>{
        'bles': {
          'cloud': {'b4': macRow},
          'merged': {'b4': macRow, 'b5': iosRow},
          'local': <String, dynamic>{},
        },
        'skipped': [
          {
            'kind': 'ble',
            'id': 'b_native',
            'name': 'Native skip',
            'reason': 'unsupported_mode',
          },
        ],
      };
      final visible = platformVisiblePreview(preview)!;
      final bles = visible['bles'] as Map;
      expect((bles['cloud'] as Map).containsKey('b4'), isFalse);
      expect((bles['merged'] as Map).keys, ['b5']);
      expect(
        ((preview['bles'] as Map)['cloud'] as Map).containsKey('b4'),
        isTrue,
      );
      final skipped = (visible['skipped'] as List).cast<Map>();
      expect(
        skipped.where((item) => item['id'] == 'b4').single['reason'],
        'ble_device',
      );
      expect(skipped.where((item) => item['id'] == 'b_native'), hasLength(1));
      expect(platformSkippedBleIds(preview), {'b4'});
    },
  );

  test('platformVisiblePreview keeps comparison rows when the applied config is usable', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final identifierOnly = {
      'name': 'Phone sensor',
      'configuration': {
        'platform_identifier': '11111111-2222-3333-4444-555555555555',
        'service_uuid': _uartService,
      },
    };
    final androidRow = {
      'name': 'Desk sensor',
      'configuration': {
        'device_mac': 'd0:aa:bb:cc:dd:ee',
        'service_uuid': _uartService,
        'terminal': {'encoding': 'gbk'},
      },
    };
    final preview = <String, dynamic>{
      'bles': {
        'cloud': {'b4': identifierOnly},
        'merged': {'b4': androidRow},
        'local': {'b4': androidRow},
      },
      'skipped': <dynamic>[],
    };
    final visible = platformVisiblePreview(preview)!;
    final bles = visible['bles'] as Map;
    expect((bles['cloud'] as Map).containsKey('b4'), isTrue);
    expect((bles['merged'] as Map).containsKey('b4'), isTrue);
    expect((bles['local'] as Map).containsKey('b4'), isTrue);
    expect(
      (visible['skipped'] as List).where((item) => (item as Map)['id'] == 'b4'),
      isEmpty,
    );
    expect(platformSkippedBleIds(preview), isEmpty);
  });

  test('syncBleUpdates drops out-of-range MTU like the native view', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final workspace = await Workspace.load();
    addTearDown(workspace.dispose);
    int? syncedMtu(int mtu) {
      final id = 'b$mtu';
      return syncBleUpdates(
        workspace,
        {
          id: {
            'name': 'Sensor',
            'configuration': {
              'device_mac': 'd0:aa:bb:cc:dd:ee',
              'service_uuid': _uartService,
              'mtu': mtu,
            },
          },
        },
        [id],
      ).single.profile.mtu;
    }

    expect(syncedMtu(22), isNull);
    expect(syncedMtu(23), 23);
    expect(syncedMtu(517), 517);
    expect(syncedMtu(518), isNull);
  });

  test(
    'syncBleUpdates chooses the device identity for the current platform',
    () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final workspace = await Workspace.load();
      addTearDown(workspace.dispose);
      final rows = {
        'b2': {
          'name': 'Sensor',
          'configuration': {
            'device_mac': 'D0:AA:BB:CC:DD:EE',
            'platform_identifier': '11111111-2222-3333-4444-555555555555',
            'device_name': 'Sensor',
            'service_uuid': _uartService,
          },
        },
      };
      final macOnly = {
        'b4': {
          'name': 'Mac only',
          'configuration': {
            'device_mac': 'd0:aa:bb:cc:dd:ee',
            'service_uuid': _uartService,
          },
        },
      };
      final identifierOnly = {
        'b5': {
          'name': 'Identifier only',
          'configuration': {
            'platform_identifier': '11111111-2222-3333-4444-555555555555',
            'service_uuid': _uartService,
          },
        },
      };
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final imported = syncBleUpdates(workspace, rows, ['b2']).single.profile;
      expect(imported.syncDevice.id, '11111111-2222-3333-4444-555555555555');
      expect(imported.deviceId, isEmpty);
      expect(imported.needsBinding, isTrue);
      expect(appliedBleIds(workspace, rows), ['b2']);
      expect(
        syncBleUpdates(workspace, macOnly, ['b4']).single.profile.valid,
        isFalse,
      );
      expect(appliedBleIds(workspace, macOnly), isEmpty);

      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(
        syncBleUpdates(workspace, rows, ['b2']).single.profile.deviceId,
        'd0:aa:bb:cc:dd:ee',
      );
      expect(
        syncBleUpdates(workspace, identifierOnly, ['b5']).single.profile.valid,
        isFalse,
      );
      expect(appliedBleIds(workspace, identifierOnly), isEmpty);

      final nameOnly = {
        'b3': {
          'name': 'Name only',
          'configuration': {
            'device_name': 'Sensor',
            'service_uuid': _uartService,
          },
        },
      };
      final profile = syncBleUpdates(workspace, nameOnly, [
        'b3',
      ]).single.profile;
      expect(profile.deviceId, isEmpty);
      expect(profile.valid, isFalse);
    },
  );

  test('BLE device ids must match the current platform addressing form', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    expect(isBleDeviceIdForCurrentPlatform('d0:aa:bb:cc:dd:ee'), isTrue);
    expect(
      isBleDeviceIdForCurrentPlatform('11111111-2222-3333-4444-555555555555'),
      isFalse,
    );

    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(isBleDeviceIdForCurrentPlatform('d0:aa:bb:cc:dd:ee'), isFalse);
    expect(isBleDeviceIdForCurrentPlatform('180d'), isFalse);
    expect(isBleDeviceIdForCurrentPlatform('0000180d'), isFalse);
    expect(
      isBleDeviceIdForCurrentPlatform('11111111-2222-3333-4444-555555555555'),
      isTrue,
    );
  });
}
