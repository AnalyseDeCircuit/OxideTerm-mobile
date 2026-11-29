import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:oxideterm_mobile/cloud_sync/workspace_sync.dart';
import 'package:oxideterm_mobile/protocols/mosh_client.dart';
import 'package:oxideterm_mobile/protocols/telnet_client.dart';
import 'package:oxideterm_mobile/workspace/host_profile.dart';
import 'package:oxideterm_mobile/workspace/mosh_profile.dart';
import 'package:oxideterm_mobile/workspace/telnet_profile.dart';
import 'package:oxideterm_mobile/workspace/workspace.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  group('Workspace & cloud sync mapping for Telnet and Mosh', () {
    test(
      'persists Telnet and Mosh profiles and unassigns deleted groups',
      () async {
        final ws = await Workspace.load();
        await ws.addGroup('Network');
        final groupId = ws.groups.single.id;

        final telnet = TelnetProfile(
          id: 't1',
          name: 'Core Router',
          address: '192.0.2.20',
          port: 2323,
          groupId: groupId,
          inputLineEnding: TelnetLineEnding.crlf,
          outputLineEnding: TelnetLineEnding.lf,
        );
        final mosh = MoshProfile(
          id: 'm1',
          name: 'Mobile Dev',
          address: '192.0.2.30',
          sshPort: 2222,
          username: 'ops',
          authentication: Authentication.key,
          groupId: groupId,
          keyId: 'local-key-1',
          serverExecutable: '/usr/local/bin/mosh-server',
          udpHostOverride: '192.0.2.31',
          udpPort: const MoshUdpPortSelection.range(60000, 60010),
          ipFamily: MoshIpFamily.ipv4,
          prediction: MoshPredictionMode.always,
          locale: 'en_US.UTF-8',
        );
        await ws.saveTelnetProfile(telnet);
        await ws.saveMoshProfile(mosh);

        final reloaded = await Workspace.load();
        expect(reloaded.telnetProfiles, hasLength(1));
        expect(reloaded.telnetProfiles.single.endpoint, '192.0.2.20:2323');
        expect(
          reloaded.telnetProfiles.single.inputLineEnding,
          TelnetLineEnding.crlf,
        );
        expect(reloaded.moshProfiles, hasLength(1));
        expect(reloaded.moshProfiles.single.endpoint, 'ops@192.0.2.30:2222');
        expect(
          reloaded.moshProfiles.single.udpPort,
          const MoshUdpPortSelection.range(60000, 60010),
        );

        final syncTelnets = localSyncTelnets(reloaded);
        expect(syncTelnets.single['group'], 'Network');
        expect(syncTelnets.single['input_line_ending'], 'crlf');

        final syncMoshes = localSyncMoshes(reloaded);
        expect(syncMoshes.single['group'], 'Network');
        expect(syncMoshes.single['auth_type'], 'key');
        expect(syncMoshes.single['udp_port'], {
          'mode': 'range',
          'start': 60000,
          'end': 60010,
        });

        // Same identity preserves local keyId; changed host clears local keyId.
        final sameIdUpdate = syncMoshUpdates(
          reloaded,
          {
            'm1': {
              'name': 'Mobile Dev Renamed',
              'group': 'Network',
              'configuration': {
                'host': '192.0.2.30',
                'ssh_port': 2222,
                'username': 'ops',
                'auth_type': 'key',
                'empty_password': false,
                'server_executable': 'mosh-server',
                'udp_port': {'mode': 'automatic'},
                'ip_family': 'auto',
                'prediction': 'adaptive',
              },
            },
          },
          ['m1'],
        ).single;
        expect(sameIdUpdate.profile.keyId, 'local-key-1');

        final changedHostUpdate = syncMoshUpdates(
          reloaded,
          {
            'm1': {
              'name': 'Mobile Dev',
              'group': 'Network',
              'configuration': {
                'host': '192.0.2.99',
                'ssh_port': 2222,
                'username': 'ops',
                'auth_type': 'key',
                'empty_password': false,
                'server_executable': 'mosh-server',
                'udp_port': {'mode': 'automatic'},
                'ip_family': 'auto',
                'prediction': 'adaptive',
              },
            },
          },
          ['m1'],
        ).single;
        expect(changedHostUpdate.profile.keyId, isNull);

        await reloaded.removeGroup(groupId);
        expect(reloaded.telnetProfiles.single.groupId, isNull);
        expect(reloaded.moshProfiles.single.groupId, isNull);
      },
    );
  });

  group('TelnetClient (RFC 854)', () {
    test('negotiates NAWS, TTYPE, ECHO/SGA, escapes IAC, and converts line endings', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      final receivedByServer = <int>[];
      final serverGotNaws = Completer<void>();
      final serverGotTtype = Completer<void>();
      final serverGotInput = Completer<void>();

      late Socket serverSocket;
      final accepted = server.first.then((socket) {
        serverSocket = socket;
        socket.listen((data) {
          receivedByServer.addAll(data);
          // Expect WILL NAWS + SB NAWS (80x24)
          if (!serverGotNaws.isCompleted &&
              _containsSublist(receivedByServer, [
                255,
                250,
                31,
                0,
                80,
                0,
                24,
                255,
                240,
              ])) {
            serverGotNaws.complete();
          }
          // Expect SB TTYPE IS xterm-256color IAC SE
          if (!serverGotTtype.isCompleted &&
              _containsSublist(receivedByServer, [
                255,
                250,
                24,
                0,
                ...ascii.encode('xterm-256color'),
                255,
                240,
              ])) {
            serverGotTtype.complete();
          }
          // Expect "hi\r\n" + escaped 0xFF 0xFF
          if (!serverGotInput.isCompleted &&
              _containsSublist(receivedByServer, [
                ...ascii.encode('hi\r\n'),
                255,
                255,
              ])) {
            serverGotInput.complete();
          }
        });
        // Send negotiation requests + payload with IAC IAC + CRLF
        socket.add([
          255, 253, 31, // DO NAWS
          255, 253, 24, // DO TTYPE
          255, 250, 24, 1, 255, 240, // SB TTYPE SEND IAC SE
          255, 251, 1, // WILL ECHO
          255, 251, 99, // WILL unsupported 99
          ...ascii.encode('hello\r\n'),
          255, 255, // literal 0xFF
        ]);
      });

      final client = await TelnetClient.connect(
        host: '127.0.0.1',
        port: server.port,
        inputLineEnding: TelnetLineEnding.crlf,
        outputLineEnding: TelnetLineEnding.lf,
        columns: 80,
        rows: 24,
      );
      final clientBytes = <int>[];
      final gotPayload = Completer<void>();
      client.stdout.listen((chunk) {
        clientBytes.addAll(chunk);
        if (!gotPayload.isCompleted && clientBytes.length >= 7) {
          gotPayload.complete();
        }
      });

      await accepted;
      await serverGotNaws.future.timeout(const Duration(seconds: 2));
      await serverGotTtype.future.timeout(const Duration(seconds: 2));
      await gotPayload.future.timeout(const Duration(seconds: 2));

      // Verify output converted CRLF -> LF and unescaped IAC IAC -> single 0xFF
      expect(clientBytes, [...ascii.encode('hello\n'), 255]);
      // Verify WILL ECHO -> DO ECHO, WILL 99 -> DONT 99
      expect(_containsSublist(receivedByServer, [255, 253, 1]), isTrue);
      expect(_containsSublist(receivedByServer, [255, 254, 99]), isTrue);

      client.sendText('hi\n');
      client.sendBytes(Uint8List.fromList([255]));
      await serverGotInput.future.timeout(const Duration(seconds: 2));

      await client.close();
      await client.done;
      serverSocket.destroy();
    });
  });

  group('Mosh bootstrap & UDP timeout', () {
    test('builds shell-safe command and parses MOSH CONNECT without retaining raw output', () {
      const profile = MoshProfile(
        id: 'm1',
        name: 'Dev',
        address: '192.0.2.30',
        sshPort: 2222,
        username: 'ops',
        authentication: Authentication.key,
        serverExecutable: '/opt/bin/mosh-server',
        udpHostOverride: '192.0.2.31',
        udpPort: MoshUdpPortSelection.fixed(60005),
        locale: 'en_US.UTF-8',
      );
      final cmd = buildMoshBootstrapCommand(profile);
      expect(cmd, contains('/opt/bin/mosh-server new -s'));
      expect(cmd, contains('-p 60005'));
      expect(cmd, contains('-i 192.0.2.31'));
      expect(cmd, contains('LC_ALL=en_US.UTF-8'));

      const fakeKey = '4NeCCgvZFe2RnPgrcU1PQw';
      final config = parseMoshBootstrapOutput(
        stdout: 'MOSH CONNECT 60005 $fakeKey\n',
        stderr: '',
        exitCode: 0,
        connectHost: '192.0.2.31',
      );
      expect(config.host, '192.0.2.31');
      expect(config.port, 60005);
      expect(config.rawOutput, isEmpty);

      expect(
        () => parseMoshBootstrapOutput(
          stdout: '',
          stderr: 'sh: 1: mosh-server: not found\n',
          exitCode: 127,
          connectHost: '192.0.2.31',
        ),
        throwsA(
          isA<MoshLaunchException>().having(
            (e) => e.failure,
            'failure',
            MoshLaunchFailure.serverNotFound,
          ),
        ),
      );

      expect(
        () => parseMoshBootstrapOutput(
          stdout: 'unexpected banner output\n',
          stderr: '',
          exitCode: 0,
          connectHost: '192.0.2.31',
        ),
        throwsA(
          isA<MoshLaunchException>().having(
            (e) => e.failure,
            'failure',
            MoshLaunchFailure.invalidBootstrap,
          ),
        ),
      );
    });

    test('reports udpNoResponse when remote UDP port stays silent', () async {
      final silentUdp = await RawDatagramSocket.bind(
        InternetAddress.loopbackIPv4,
        0,
      );
      addTearDown(silentUdp.close);

      const fakeKey = '4NeCCgvZFe2RnPgrcU1PQw';
      final config = parseMoshBootstrapOutput(
        stdout: 'MOSH CONNECT ${silentUdp.port} $fakeKey\n',
        stderr: '',
        exitCode: 0,
        connectHost: '127.0.0.1',
      );

      await expectLater(
        MoshClientSession.connect(
          server: config,
          ipFamily: MoshIpFamily.ipv4,
          handshakeTimeout: const Duration(milliseconds: 250),
        ),
        throwsA(
          isA<MoshLaunchException>().having(
            (e) => e.failure,
            'failure',
            MoshLaunchFailure.udpNoResponse,
          ),
        ),
      );
    });
  });
}

bool _containsSublist(List<int> haystack, List<int> needle) {
  if (needle.isEmpty || haystack.length < needle.length) return false;
  for (var i = 0; i <= haystack.length - needle.length; i++) {
    var match = true;
    for (var j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) {
        match = false;
        break;
      }
    }
    if (match) return true;
  }
  return false;
}
