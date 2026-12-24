import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;

/// Line ending conversion modes matching desktop OxideTerm's SerialLineEnding.
enum BleLineEnding {
  none,
  lf,
  crlf,
  cr;

  String get wireName => name;

  static BleLineEnding fromWire(String? value) => switch (value) {
    'lf' => BleLineEnding.lf,
    'crlf' => BleLineEnding.crlf,
    'cr' => BleLineEnding.cr,
    _ => BleLineEnding.none,
  };
}

/// Character encodings supported by desktop BLE profiles.
enum BleEncoding {
  utf8('utf-8', 'UTF-8'),
  gbk('gbk', 'GBK'),
  gb18030('gb18030', 'GB18030'),
  big5('big5', 'Big5'),
  shiftJis('shift-jis', 'Shift_JIS'),
  eucJp('euc-jp', 'EUC-JP'),
  eucKr('euc-kr', 'EUC-KR'),
  windows1252('windows-1252', 'Windows-1252');

  const BleEncoding(this.wireName, this.label);

  final String wireName;
  final String label;

  static BleEncoding fromWire(String? value) => switch (value) {
    'gbk' => BleEncoding.gbk,
    'gb18030' => BleEncoding.gb18030,
    'big5' || 'big-5' => BleEncoding.big5,
    'shift-jis' || 'shift_jis' || 'shiftjis' || 'sjis' => BleEncoding.shiftJis,
    'euc-jp' => BleEncoding.eucJp,
    'euc-kr' => BleEncoding.eucKr,
    'windows-1252' || 'cp1252' => BleEncoding.windows1252,
    _ => BleEncoding.utf8,
  };
}

enum BleBackspaceSequence {
  delete('delete', 'DEL', [0x7f]),
  controlH('controlH', 'Ctrl-H', [0x08]);

  const BleBackspaceSequence(this.wireName, this.label, this.bytes);

  final String wireName;
  final String label;
  final List<int> bytes;

  static BleBackspaceSequence fromWire(String? value) => value == 'controlH'
      ? BleBackspaceSequence.controlH
      : BleBackspaceSequence.delete;
}

enum BleDeleteSequence {
  csi3Tilde('csi3Tilde', 'CSI 3~', [0x1b, 0x5b, 0x33, 0x7e]),
  delete('delete', 'DEL', [0x7f]),
  controlH('controlH', 'Ctrl-H', [0x08]);

  const BleDeleteSequence(this.wireName, this.label, this.bytes);

  final String wireName;
  final String label;
  final List<int> bytes;

  static BleDeleteSequence fromWire(String? value) => switch (value) {
    'delete' => BleDeleteSequence.delete,
    'controlH' => BleDeleteSequence.controlH,
    _ => BleDeleteSequence.csi3Tilde,
  };
}

const nordicUartServiceUuid = '6e400001-b5a3-f393-e0a9-e50e24dcca9e';
const nordicUartWriteUuid = '6e400002-b5a3-f393-e0a9-e50e24dcca9e';
const nordicUartNotifyUuid = '6e400003-b5a3-f393-e0a9-e50e24dcca9e';

final _canonicalUuidPattern = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);
final _shortUuidPattern = RegExp(r'^[0-9a-f]{4}$');
final _mediumUuidPattern = RegExp(r'^[0-9a-f]{8}$');

/// Expands a 16/32-bit Bluetooth UUID (or validates a 128-bit one).
String? canonicalBleUuid(String value) {
  var text = value.trim().toLowerCase();
  if (text.startsWith('0x')) text = text.substring(2);
  if (_canonicalUuidPattern.hasMatch(text)) return text;
  if (_shortUuidPattern.hasMatch(text)) {
    return '0000$text-0000-1000-8000-00805f9b34fb';
  }
  if (_mediumUuidPattern.hasMatch(text)) {
    return '$text-0000-1000-8000-00805f9b34fb';
  }
  return null;
}

final _sig16BitServiceUuid = RegExp(
  r'^0000([0-9a-f]{4})-0000-1000-8000-00805f9b34fb$',
);

const _sigServiceNames = <int, String>{
  0x1800: 'Generic Access',
  0x1801: 'Generic Attribute',
  0x1802: 'Immediate Alert',
  0x1803: 'Link Loss',
  0x1804: 'Tx Power',
  0x1805: 'Current Time',
  0x1806: 'Reference Time Update',
  0x1807: 'Next DST Change',
  0x1808: 'Glucose',
  0x1809: 'Health Thermometer',
  0x180A: 'Device Information',
  0x180D: 'Heart Rate',
  0x180E: 'Phone Alert Status',
  0x180F: 'Battery Service',
  0x1810: 'Blood Pressure',
  0x1811: 'Alert Notification',
  0x1812: 'HID',
  0x1813: 'Scan Parameters',
  0x1814: 'Running Speed and Cadence',
  0x1815: 'Automation IO',
  0x1816: 'Cycling Speed and Cadence',
  0x1818: 'Cycling Power',
  0x1819: 'Location and Navigation',
  0x181A: 'Environmental Sensing',
  0x181B: 'Body Composition',
  0x181C: 'User Data',
  0x181D: 'Weight Scale',
  0x181E: 'Bond Management',
  0x181F: 'Continuous Glucose Monitoring',
  0x1820: 'Internet Protocol Support',
  0x1821: 'Indoor Positioning',
  0x1822: 'Pulse Oximeter',
  0x1823: 'HTTP Proxy',
  0x1824: 'Transport Discovery',
  0x1825: 'Object Transfer',
  0x1826: 'Fitness Machine',
  0x1827: 'Mesh Provisioning',
  0x1828: 'Mesh Proxy',
  0x1829: 'Reconnection Configuration',
  0x182A: 'Insulin Delivery',
  0x182B: 'Binary Sensor',
  0x182C: 'Emergency Configuration',
  0x182D: 'Physical Activity Monitor',
  0x182E: 'Elapsed Time',
  0x182F: 'Generic Health Sensor',
  0x1830: 'Audio Input Control',
  0x1831: 'Volume Control',
  0x1832: 'Audio Stream Control',
  0x1833: 'Bearing Information',
  0x1834: 'Constant Tone Extension',
  0x1835: 'Telephone Bearer',
  0x1836: 'Generic Telephone Bearer',
  0x1837: 'Microphone Control',
  0x1838: 'Audio Stream Content Control',
  0x1843: 'Coordinated Set Identification',
  0x1844: 'Device Time',
  0x1845: 'Constant Tone Extension Sync',
  0x1848: 'Published Audio Capabilities',
  0x1849: 'Basic Audio Announcement',
  0x184A: 'Broadcast Audio Announcement',
  0x184B: 'Common Audio',
  0x184C: 'Hearing Access',
  0x184D: 'Telephony and Media Audio',
  0x184E: 'Public Broadcast Announcement',
  0x184F: 'Electronic Shelf Label',
  0x1850: 'Gaming Audio',
  0x1851: 'Mesh Proxy Solicitation',
};

/// Mirrors desktop OxideTerm's service naming: NUS and SIG 16-bit services use
/// assigned short names, unknown vendor UUIDs keep their canonical full form.
String bleServiceDisplayName(String raw) {
  final canonical = canonicalBleUuid(raw);
  if (canonical == null) return raw;
  if (canonical == nordicUartServiceUuid) return 'NUS';
  final match = _sig16BitServiceUuid.firstMatch(canonical);
  if (match == null) return canonical;
  final value = int.parse(match.group(1)!, radix: 16);
  return _sigServiceNames[value] ??
      '0x${value.toRadixString(16).padLeft(4, '0').toUpperCase()}';
}

final _macPattern = RegExp(r'^[0-9a-f]{2}(:[0-9a-f]{2}){5}$');

bool looksLikeBleMac(String id) =>
    _macPattern.hasMatch(id.trim().toLowerCase());

/// CoreBluetooth only addresses peripherals by platform UUID; Android and
/// other BLE backends connect by the public MAC address.
bool get bleUsesPlatformIdentifier =>
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.macOS;

bool isBleDeviceIdForCurrentPlatform(String id) => bleUsesPlatformIdentifier
    ? _canonicalUuidPattern.hasMatch(id.trim().toLowerCase())
    : looksLikeBleMac(id);

/// Saved Bluetooth Low Energy connection configuration.
class BleProfile {
  const BleProfile({
    required this.id,
    required this.name,
    required this.deviceId,
    this.sourceDevice,
    this.deviceName = '',
    this.serviceUuid = '',
    this.groupId,
    this.inputLineEnding = BleLineEnding.none,
    this.outputLineEnding = BleLineEnding.none,
    this.encoding = BleEncoding.utf8,
    this.backspaceSequence = BleBackspaceSequence.delete,
    this.deleteSequence = BleDeleteSequence.csi3Tilde,
    this.localEcho = false,
    this.mtu,
    this.writeWithoutResponse = true,
  });

  final String id;
  final String name;
  final String deviceId;
  // CoreBluetooth peripheral IDs are local to one Apple device. Preserve the
  // originating ID for sync, but only connect to a locally selected device.
  final ({String id, String name})? sourceDevice;
  ({String id, String name}) get syncDevice =>
      sourceDevice ?? (id: deviceId, name: deviceName);
  bool get needsBinding => sourceDevice != null && deviceId.isEmpty;
  final String deviceName;
  final String serviceUuid;
  final String? groupId;
  final BleLineEnding inputLineEnding;
  final BleLineEnding outputLineEnding;
  final BleEncoding encoding;
  final BleBackspaceSequence backspaceSequence;
  final BleDeleteSequence deleteSequence;
  final bool localEcho;
  final int? mtu;
  final bool writeWithoutResponse;

  bool get valid =>
      id.trim().isNotEmpty &&
      name.trim().isNotEmpty &&
      syncDevice.id.trim().isNotEmpty &&
      canonicalBleUuid(serviceUuid) != null;

  String get normalizedServiceUuid => canonicalBleUuid(serviceUuid) ?? '';

  String get deviceLabel =>
      deviceName.trim().isEmpty ? deviceId : '${deviceName.trim()} · $deviceId';

  String get endpoint {
    final short = normalizedServiceUuid;
    return short.isEmpty ? deviceId : '$deviceId · ${short.substring(0, 8)}';
  }

  BleProfile withGroup(String? groupId) => BleProfile(
    id: id,
    name: name,
    deviceId: deviceId,
    sourceDevice: sourceDevice,
    deviceName: deviceName,
    serviceUuid: serviceUuid,
    groupId: groupId,
    inputLineEnding: inputLineEnding,
    outputLineEnding: outputLineEnding,
    encoding: encoding,
    backspaceSequence: backspaceSequence,
    deleteSequence: deleteSequence,
    localEcho: localEcho,
    mtu: mtu,
    writeWithoutResponse: writeWithoutResponse,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'groupId': groupId,
    'deviceId': deviceId,
    if (sourceDevice case final source?) ...{
      'sourceDeviceId': source.id,
      'sourceDeviceName': source.name,
    },
    'deviceName': deviceName,
    'serviceUuid': serviceUuid,
    'inputLineEnding': inputLineEnding.wireName,
    'outputLineEnding': outputLineEnding.wireName,
    'encoding': encoding.wireName,
    'backspaceSequence': backspaceSequence.wireName,
    'deleteSequence': deleteSequence.wireName,
    'localEcho': localEcho,
    if (mtu != null) 'mtu': mtu,
    'writeWithoutResponse': writeWithoutResponse,
  };

  factory BleProfile.fromJson(Map<String, dynamic> data) => BleProfile(
    id: data['id'] as String,
    name: data['name'] as String? ?? '',
    groupId: data['groupId'] as String?,
    deviceId: data['deviceId'] as String? ?? '',
    sourceDevice: switch (data['sourceDeviceId']) {
      final String id => (
        id: id,
        name: data['sourceDeviceName'] as String? ?? '',
      ),
      _ => null,
    },
    deviceName: data['deviceName'] as String? ?? '',
    serviceUuid: data['serviceUuid'] as String? ?? '',
    inputLineEnding: BleLineEnding.fromWire(data['inputLineEnding'] as String?),
    outputLineEnding: BleLineEnding.fromWire(
      data['outputLineEnding'] as String?,
    ),
    encoding: BleEncoding.fromWire(data['encoding'] as String?),
    backspaceSequence: BleBackspaceSequence.fromWire(
      data['backspaceSequence'] as String?,
    ),
    deleteSequence: BleDeleteSequence.fromWire(
      data['deleteSequence'] as String?,
    ),
    localEcho: data['localEcho'] as bool? ?? false,
    mtu: data['mtu'] is int ? data['mtu'] as int : null,
    writeWithoutResponse: data['writeWithoutResponse'] as bool? ?? true,
  );
}
