// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxideterm_mobile/screens/app_shell.dart';
import 'package:oxideterm_mobile/design/page_parts.dart';
import 'package:oxideterm_mobile/files/remote_text_document.dart';
import 'package:oxideterm_mobile/l10n/generated/app_localizations.dart';
import 'package:oxideterm_mobile/screens/files_page.dart';
import 'package:oxideterm_mobile/screens/remote_text_editor_page.dart';
import 'package:oxideterm_mobile/screens/terminal_page.dart';
import 'package:oxideterm_mobile/screens/theme_picker.dart';
import 'package:oxideterm_mobile/screens/tunnels_page.dart';
import 'package:oxideterm_mobile/settings/app_settings.dart';
import 'package:oxideterm_mobile/ssh/connections.dart';
import 'package:oxideterm_mobile/ssh/credentials.dart';
import 'package:oxideterm_mobile/ssh/known_hosts.dart';
import 'package:oxideterm_mobile/terminal/mobile_terminal.dart';
import 'package:oxideterm_mobile/workspace/host_profile.dart';
import 'package:oxideterm_mobile/workspace/mosh_profile.dart';
import 'package:oxideterm_mobile/workspace/session_info.dart';
import 'package:oxideterm_mobile/workspace/sftp_bookmark.dart';
import 'package:oxideterm_mobile/workspace/telnet_profile.dart';
import 'package:oxideterm_mobile/workspace/tunnel_rule.dart';
import 'package:oxideterm_mobile/workspace/workspace.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

// Generates high-DPI screenshots of real Flutter widgets using RFC 5737 demo
// fixtures (test-only; never shipped in the production app).
// Run with: ./.local/sdk/flutter/bin/flutter test tool/render_screenshots_test.dart

const _outDir = '.local/screenshots/raw';

const _prodApi = HostProfile(
  id: 'h-prod-api',
  name: 'prod-api-01',
  address: '198.51.100.10',
  port: 22,
  username: 'ops',
  authentication: Authentication.key,
  groupId: 'Production',
  keyId: 'k-ed25519',
);

const _bastion = HostProfile(
  id: 'h-bastion',
  name: 'eu-bastion',
  address: '198.51.100.2',
  port: 2222,
  username: 'jump',
  authentication: Authentication.key,
  groupId: 'Production',
  keyId: 'k-ed25519',
);

const _dbPrimary = HostProfile(
  id: 'h-db-primary',
  name: 'db-primary',
  address: '198.51.100.14',
  port: 22,
  username: 'postgres',
  authentication: Authentication.key,
  groupId: 'Production',
  keyId: 'k-ed25519',
  jumpHostId: 'h-bastion',
);

const _k8sNode = HostProfile(
  id: 'h-k8s',
  name: 'k8s-worker-02',
  address: '198.51.100.22',
  port: 22,
  username: 'admin',
  authentication: Authentication.keyboardInteractive,
  groupId: 'Edge & Labs',
);

const _moshEdge = MoshProfile(
  id: 'm-tokyo',
  name: 'tokyo-edge',
  address: '203.0.113.42',
  sshPort: 22,
  username: 'ops',
  authentication: Authentication.key,
  groupId: 'Edge & Labs',
  keyId: 'k-ed25519',
);

const _telnetSwitch = TelnetProfile(
  id: 't-switch',
  name: 'core-switch-01',
  address: '192.0.2.254',
  port: 23,
  groupId: 'Edge & Labs',
);

class _DemoRemoteBackend implements RemoteTextBackend {
  _DemoRemoteBackend(String text)
    : _bytes = Uint8List.fromList(utf8.encode(text));

  final Uint8List _bytes;

  @override
  Future<RemoteFileVersion> stat(String path) async =>
      RemoteFileVersion(size: _bytes.length, modifyTime: 1764500000);

  @override
  Future<Uint8List> readBytes(String path, int maxBytes) async =>
      Uint8List.fromList(_bytes);

  @override
  Future<void> writeTempAndRename(
    String tempPath,
    String targetPath,
    Uint8List data,
  ) async {}

  @override
  Future<void> writeDirect(String path, Uint8List data) async {}

  @override
  Future<void> removeBestEffort(String path) async {}
}

Future<void> _loadFonts() async {
  for (final entry in const {
    'VisualSF': '/System/Library/Fonts/SFNS.ttf',
    'VisualCN': '/System/Library/Fonts/PingFang.ttc',
  }.entries) {
    final file = File(entry.value);
    if (!file.existsSync()) continue;
    final loader = FontLoader(entry.key);
    loader.addFont(file.readAsBytes().then((v) => ByteData.sublistView(v)));
    await loader.load();
  }
  for (final entry in const {
    'JetBrains Mono':
        'assets/fonts/JetBrainsMono/JetBrainsMonoNerdFontMono-Regular.ttf',
    'Maple Mono': 'assets/fonts/MapleMono/MapleMono-NF-CN-Subset-Regular.ttf',
    'MesloLGM NF': 'assets/fonts/Meslo/MesloLGMNerdFontMono-Regular.ttf',
    'CaskaydiaCove NF':
        'assets/fonts/CaskaydiaCove/CaskaydiaCoveNerdFontMono-Regular.ttf',
  }.entries) {
    await (FontLoader(entry.key)..addFont(rootBundle.load(entry.value))).load();
  }
}

MobileTerminal _buildDemoTerminal({bool wide = false}) {
  final term = MobileTerminal();
  term.resize(wide ? 112 : 46, wide ? 34 : 30);
  if (wide) {
    term.write(
      '\x1b[38;5;208mops@prod-api-01\x1b[0m:\x1b[38;5;75m~/services/gateway\x1b[0m\$ '
      'docker ps --format "table {{.Names}}\\t{{.Status}}\\t{{.Ports}}"\r\n'
      '\x1b[1;37mNAMES                 STATUS                  PORTS\x1b[0m\r\n'
      '\x1b[32moxide-gateway\x1b[0m         Up 14 days (healthy)    0.0.0.0:443->8443/tcp\r\n'
      '\x1b[32moxide-worker-01\x1b[0m       Up 14 days (healthy)    127.0.0.1:9100->9100/tcp\r\n'
      '\x1b[32mpostgres-primary\x1b[0m      Up 32 days (healthy)    127.0.0.1:5432->5432/tcp\r\n'
      '\x1b[36mredis-session\x1b[0m         Up 32 days              127.0.0.1:6379->6379/tcp\r\n\r\n'
      '\x1b[38;5;208mops@prod-api-01\x1b[0m:\x1b[38;5;75m~/services/gateway\x1b[0m\$ '
      'git log --oneline --graph -n 4\r\n'
      '\x1b[33m* 8bffa6e\x1b[0m (\x1b[36mHEAD -> main\x1b[0m, \x1b[33mtag: v0.1.0\x1b[0m) release: ship adaptive tablet layout & remote editor\r\n'
      '\x1b[33m* 16e5fba\x1b[0m feat(sftp): add read-only preview and atomic in-place text editing\r\n'
      '\x1b[33m* 57c0c8c\x1b[0m feat(protocols): add Mosh UDP roaming and Telnet RFC 854 support\r\n'
      '\x1b[33m* 929de91\x1b[0m feat(cloud): integrate Rust encrypted v3 CRDT two-way sync\r\n\r\n'
      '\x1b[38;5;208mops@prod-api-01\x1b[0m:\x1b[38;5;75m~/services/gateway\x1b[0m\$ '
      'systemctl status oxide-gateway --no-pager -n 4\r\n'
      '\x1b[32m●\x1b[0m oxide-gateway.service - Oxide Edge Reverse Proxy\r\n'
      '     Loaded: loaded (/etc/systemd/system/oxide-gateway.service; enabled)\r\n'
      '     Active: \x1b[1;32mactive (running)\x1b[0m since Tue 2026-11-18 04:12:09 UTC; 2 weeks 4 days ago\r\n'
      '     Memory: 42.6M (peak: 58.1M)   CPU: 1h 14min 28.412s\r\n'
      'Dec 06 13:09:41 prod-api-01 gateway[1842]: \x1b[32mINFO\x1b[0m  TLS 1.3 handshake ok peer=198.51.100.91 rtt=14ms\r\n'
      'Dec 06 13:09:48 prod-api-01 gateway[1842]: \x1b[32mINFO\x1b[0m  upstream pool healthy (4/4 nodes active)\r\n\r\n'
      '\x1b[38;5;208mops@prod-api-01\x1b[0m:\x1b[38;5;75m~/services/gateway\x1b[0m\$ '
      'tail -f /var/log/oxide/access.log',
    );
  } else {
    term.write(
      '\x1b[38;5;208mops@prod-api-01\x1b[0m:\x1b[38;5;75m~/gateway\x1b[0m\$ '
      'uptime && uname -sr\r\n'
      ' 13:09:52 up 32 days,  8:41,  1 user\r\n'
      ' load average: 0.18, 0.24, 0.21\r\n'
      'Linux 6.12.9-lts\r\n\r\n'
      '\x1b[38;5;208mops@prod-api-01\x1b[0m:\x1b[38;5;75m~/gateway\x1b[0m\$ '
      'docker ps -a\r\n'
      '\x1b[32m●\x1b[0m oxide-gateway    Up 14d (healthy)\r\n'
      '\x1b[32m●\x1b[0m oxide-worker     Up 14d (healthy)\r\n'
      '\x1b[32m●\x1b[0m postgres-main    Up 32d (healthy)\r\n'
      '\x1b[36m●\x1b[0m redis-session    Up 32d\r\n\r\n'
      '\x1b[38;5;208mops@prod-api-01\x1b[0m:\x1b[38;5;75m~/gateway\x1b[0m\$ '
      'git status -sb\r\n'
      '\x1b[32m## main...origin/main\x1b[0m\r\n'
      ' \x1b[33mM\x1b[0m deploy/nginx/api.conf\r\n'
      ' \x1b[32mA\x1b[0m deploy/systemd/worker.service\r\n\r\n'
      '\x1b[38;5;208mops@prod-api-01\x1b[0m:\x1b[38;5;75m~/gateway\x1b[0m\$ '
      'tail -n 3 gateway.log\r\n'
      '\x1b[90m13:09:41\x1b[0m \x1b[32mINFO\x1b[0m TLS 1.3 ok (14ms)\r\n'
      '\x1b[90m13:09:48\x1b[0m \x1b[32mINFO\x1b[0m pool healthy (4/4)\r\n'
      '\x1b[90m13:09:50\x1b[0m \x1b[33mWARN\x1b[0m rate limit burst +12%\r\n\r\n'
      '\x1b[38;5;208mops@prod-api-01\x1b[0m:\x1b[38;5;75m~/gateway\x1b[0m\$ '
      'htop',
    );
  }
  return term;
}

Future<void> _capture(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String filename, {
  required Size logicalSize,
  required double pixelRatio,
}) async {
  await tester.pumpAndSettle(const Duration(milliseconds: 250));
  final boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await tester.runAsync(
    () => boundary.toImage(pixelRatio: pixelRatio),
  );
  final byteData = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.png),
  );
  image!.dispose();
  final out = File('$_outDir/$filename');
  out.parent.createSync(recursive: true);
  out.writeAsBytesSync(byteData!.buffer.asUint8List());
}

Widget _wrapScreen({
  required GlobalKey boundaryKey,
  required AppSettings settings,
  required Widget child,
  required EdgeInsets padding,
}) {
  final theme = settings.palette.theme.copyWith(
    textTheme: settings.palette.theme.textTheme.apply(fontFamily: 'VisualSF'),
  );
  return RepaintBoundary(
    key: boundaryKey,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      theme: theme,
      builder: (context, inner) => MediaQuery(
        data: MediaQuery.of(context).copyWith(padding: padding),
        child: inner!,
      ),
      home: child,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    PackageInfo.setMockInitialValues(
      appName: 'OxideTerm',
      packageName: 'com.oxideterm.oxidetermMobile',
      version: '0.1.0',
      buildNumber: '40',
      buildSignature: '',
    );
  });

  const phoneSize = Size(393, 852);
  const phonePadding = EdgeInsets.only(top: 54, bottom: 30);
  const ipadSize = Size(1180, 820);
  const ipadPadding = EdgeInsets.only(top: 24, bottom: 18);

  Future<Workspace> buildDemoWorkspace(WidgetTester tester) async {
    final workspace = (await tester.runAsync(Workspace.load))!;
    await tester.runAsync(() async {
      await workspace.addGroup('Production');
      await workspace.addGroup('Edge & Labs');
      final prodGroupId = workspace.groups
          .firstWhere((g) => g.name == 'Production')
          .id;
      final edgeGroupId = workspace.groups
          .firstWhere((g) => g.name == 'Edge & Labs')
          .id;
      await workspace.saveHost(
        HostProfile(
          id: _prodApi.id,
          name: _prodApi.name,
          address: _prodApi.address,
          port: _prodApi.port,
          username: _prodApi.username,
          authentication: _prodApi.authentication,
          groupId: prodGroupId,
          keyId: _prodApi.keyId,
        ),
      );
      await workspace.saveHost(
        HostProfile(
          id: _bastion.id,
          name: _bastion.name,
          address: _bastion.address,
          port: _bastion.port,
          username: _bastion.username,
          authentication: _bastion.authentication,
          groupId: prodGroupId,
          keyId: _bastion.keyId,
        ),
      );
      await workspace.saveHost(
        HostProfile(
          id: _dbPrimary.id,
          name: _dbPrimary.name,
          address: _dbPrimary.address,
          port: _dbPrimary.port,
          username: _dbPrimary.username,
          authentication: _dbPrimary.authentication,
          groupId: prodGroupId,
          keyId: _dbPrimary.keyId,
          jumpHostId: _dbPrimary.jumpHostId,
        ),
      );
      await workspace.saveHost(
        HostProfile(
          id: _k8sNode.id,
          name: _k8sNode.name,
          address: _k8sNode.address,
          port: _k8sNode.port,
          username: _k8sNode.username,
          authentication: _k8sNode.authentication,
          groupId: edgeGroupId,
        ),
      );
      await workspace.saveMoshProfile(_moshEdge.withGroup(edgeGroupId));
      await workspace.saveTelnetProfile(_telnetSwitch.withGroup(edgeGroupId));
      await workspace.saveTunnel(
        const TunnelRule(
          id: 'tun-1',
          hostId: 'h-prod-api',
          type: TunnelType.local,
          name: 'PostgreSQL Primary',
          bindHost: '127.0.0.1',
          bindPort: 5432,
          targetHost: '10.0.0.14',
          targetPort: 5432,
        ),
      );
      await workspace.saveTunnel(
        const TunnelRule(
          id: 'tun-2',
          hostId: 'h-prod-api',
          type: TunnelType.remote,
          name: 'Webhook Callback',
          bindHost: '127.0.0.1',
          bindPort: 8080,
          targetHost: '127.0.0.1',
          targetPort: 3000,
        ),
      );
      await workspace.saveTunnel(
        const TunnelRule(
          id: 'tun-3',
          hostId: 'h-prod-api',
          type: TunnelType.dynamic,
          name: 'SOCKS5 Proxy',
          bindHost: '127.0.0.1',
          bindPort: 1080,
          targetHost: '',
          targetPort: 0,
        ),
      );
    });
    return workspace;
  }

  testWidgets('render phone hosts', (tester) async {
    final settings = (await tester.runAsync(AppSettings.load))!;
    final workspace = await buildDemoWorkspace(tester);
    addTearDown(settings.dispose);
    addTearDown(workspace.dispose);

    tester.view.physicalSize = phoneSize * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final key = GlobalKey();
    await tester.pumpWidget(
      _wrapScreen(
        boundaryKey: key,
        settings: settings,
        padding: phonePadding,
        child: AppShell(settings: settings, workspace: workspace),
      ),
    );
    await _capture(
      tester,
      key,
      'phone_hosts.png',
      logicalSize: phoneSize,
      pixelRatio: 3,
    );
  });

  testWidgets('render phone terminal', (tester) async {
    final settings = (await tester.runAsync(AppSettings.load))!;
    addTearDown(settings.dispose);
    tester.view.physicalSize = phoneSize * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final term = _buildDemoTerminal(wide: false);
    const sessions = [
      TerminalSessionInfo(
        id: 't1',
        connectionId: 'c1',
        host: _prodApi,
        command: 'zsh',
        status: ConnectionStatus.connected,
        latency: '14 ms',
      ),
      TerminalSessionInfo(
        id: 't2',
        connectionId: 'c2',
        host: _dbPrimary,
        command: 'psql',
        status: ConnectionStatus.connected,
        latency: '22 ms',
      ),
      TerminalSessionInfo(
        id: 't3',
        connectionId: 'c3',
        host: _k8sNode,
        command: 'k9s',
        status: ConnectionStatus.connected,
        latency: '31 ms',
      ),
    ];

    final key = GlobalKey();
    await tester.pumpWidget(
      _wrapScreen(
        boundaryKey: key,
        settings: settings,
        padding: phonePadding,
        child: TerminalPage(
          session: sessions.first,
          sessions: sessions,
          liveTerminal: term,
          fontSize: 12.5,
          palette: settings.palette,
          transparency: settings.transparency,
          expandedKeys: true,
          tunnelCount: 2,
          onBack: () {},
          onSwitch: (_) {},
          onTunnels: () {},
          onQuickCommand: () async => null,
          onHighlights: () {},
          onDisconnect: () {},
        ),
      ),
    );
    await _capture(
      tester,
      key,
      'phone_terminal.png',
      logicalSize: phoneSize,
      pixelRatio: 3,
    );
  });

  testWidgets('render phone sftp', (tester) async {
    final settings = (await tester.runAsync(AppSettings.load))!;
    addTearDown(settings.dispose);
    tester.view.physicalSize = phoneSize * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const sftpSession = SftpSessionInfo(
      id: 's1',
      connectionId: 'c1',
      host: _prodApi,
      path: '/etc/nginx/sites-available',
      status: ConnectionStatus.connected,
      shared: true,
      entries: [
        RemoteEntry(
          name: 'conf.d',
          permissions: 'drwxr-xr-x',
          detail: '12-06 11:20',
          directory: true,
        ),
        RemoteEntry(
          name: 'snippets',
          permissions: 'drwxr-xr-x',
          detail: '11-28 09:42',
          directory: true,
        ),
        RemoteEntry(
          name: 'api.conf',
          permissions: '-rw-r--r--',
          detail: '12-06 13:04',
          directory: false,
          size: '3.8 KB',
        ),
        RemoteEntry(
          name: 'upstream.conf',
          permissions: '-rw-r--r--',
          detail: '12-05 22:18',
          directory: false,
          size: '1.9 KB',
        ),
        RemoteEntry(
          name: 'tls-params.conf',
          permissions: '-rw-r--r--',
          detail: '11-19 16:05',
          directory: false,
          size: '1.1 KB',
        ),
        RemoteEntry(
          name: 'release-0.1.0.tar.gz',
          permissions: '-rw-r--r--',
          detail: '12-06 13:08',
          directory: false,
          size: '18.4 MB',
        ),
      ],
      transfer: TransferInfo(
        name: 'release-0.1.0.tar.gz',
        progress: 0.68,
        speed: '4.2 MB/s',
        upload: true,
      ),
    );

    final key = GlobalKey();
    await tester.pumpWidget(
      _wrapScreen(
        boundaryKey: key,
        settings: settings,
        padding: phonePadding,
        child: FilesPage(
          session: sftpSession,
          sessions: const [sftpSession],
          palette: settings.palette,
          transparency: settings.transparency,
          bookmarked: true,
          bookmarks: const [
            SftpBookmark(
              id: 'b1',
              hostId: 'h-prod-api',
              path: '/etc/nginx/sites-available',
            ),
            SftpBookmark(
              id: 'b2',
              hostId: 'h-prod-api',
              path: '/var/log/oxide',
            ),
            SftpBookmark(id: 'b3', hostId: 'h-prod-api', path: '/srv/gateway'),
          ],
          onBack: () {},
          onNavigate: (_) {},
          onToggleBookmark: () {},
          onUpload: () {},
          onCancelTransfer: () {},
        ),
      ),
    );
    await _capture(
      tester,
      key,
      'phone_sftp.png',
      logicalSize: phoneSize,
      pixelRatio: 3,
    );
  });

  testWidgets('render phone remote editor', (tester) async {
    final settings = (await tester.runAsync(AppSettings.load))!;
    addTearDown(settings.dispose);
    tester.view.physicalSize = phoneSize * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const sampleNginx = '''# Oxide Edge Reverse Proxy
upstream oxide_gateway {
    server 10.0.0.10:8443 max_fails=3;
    server 10.0.0.11:8443 max_fails=3;
    keepalive 64;
}

server {
    listen 443 ssl http2;
    server_name api.example.com;

    ssl_protocols TLSv1.3;
    ssl_prefer_server_ciphers off;

    location /v1/ {
        proxy_pass https://oxide_gateway;
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
        proxy_set_header Connection "";
        proxy_read_timeout 30s;
    }

    location /healthz {
        return 200 "ok\\n";
    }
}
''';
    final service = RemoteTextService(_DemoRemoteBackend(sampleNginx));
    final key = GlobalKey();
    await tester.pumpWidget(
      _wrapScreen(
        boundaryKey: key,
        settings: settings,
        padding: phonePadding,
        child: RemoteTextEditorPage(
          path: '/etc/nginx/sites-available/api.conf',
          service: service,
          settings: settings,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await _capture(
      tester,
      key,
      'phone_editor.png',
      logicalSize: phoneSize,
      pixelRatio: 3,
    );
  });

  testWidgets('render phone themes', (tester) async {
    final settings = (await tester.runAsync(AppSettings.load))!;
    addTearDown(settings.dispose);
    tester.view.physicalSize = phoneSize * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final key = GlobalKey();
    await tester.pumpWidget(
      _wrapScreen(
        boundaryKey: key,
        settings: settings,
        padding: phonePadding,
        child: Scaffold(
          backgroundColor: settings.palette.background,
          body: SafeArea(
            child: Column(
              children: [
                PageHeader(
                  title: 'Appearance',
                  backLabel: 'Settings',
                  palette: settings.palette,
                  onBack: () {},
                ),
                Expanded(
                  child: ThemePicker(settings: settings, onSelected: (_) {}),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await _capture(
      tester,
      key,
      'phone_themes.png',
      logicalSize: phoneSize,
      pixelRatio: 3,
    );
  });

  testWidgets('render phone tunnels', (tester) async {
    final settings = (await tester.runAsync(AppSettings.load))!;
    final workspace = await buildDemoWorkspace(tester);
    final known = KnownHosts();
    final vault = Credentials();
    final connections = SshConnections(
      knownHosts: known,
      credentials: vault,
      unlockKey: (_, _, _, _) async => null,
      findHost: (id) => workspace.hosts.where((h) => h.id == id).firstOrNull,
    );
    addTearDown(settings.dispose);
    addTearDown(workspace.dispose);
    addTearDown(connections.dispose);
    addTearDown(known.dispose);
    addTearDown(vault.dispose);

    tester.view.physicalSize = phoneSize * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final key = GlobalKey();
    await tester.pumpWidget(
      _wrapScreen(
        boundaryKey: key,
        settings: settings,
        padding: phonePadding,
        child: TunnelsPage(
          host: _prodApi,
          workspace: workspace,
          connections: connections,
          settings: settings,
          connect: (_) async {},
          disconnect: (_, _) async {},
          backLabel: 'prod-api-01',
        ),
      ),
    );
    await _capture(
      tester,
      key,
      'phone_tunnels.png',
      logicalSize: phoneSize,
      pixelRatio: 3,
    );
  });

  testWidgets('render ipad terminal', (tester) async {
    final settings = (await tester.runAsync(AppSettings.load))!;
    addTearDown(settings.dispose);
    tester.view.physicalSize = ipadSize * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final term = _buildDemoTerminal(wide: true);
    const sessions = [
      TerminalSessionInfo(
        id: 't1',
        connectionId: 'c1',
        host: _prodApi,
        command: 'zsh',
        status: ConnectionStatus.connected,
        latency: '14 ms',
      ),
      TerminalSessionInfo(
        id: 't2',
        connectionId: 'c2',
        host: _dbPrimary,
        command: 'psql',
        status: ConnectionStatus.connected,
        latency: '22 ms',
      ),
      TerminalSessionInfo(
        id: 't3',
        connectionId: 'c3',
        host: _k8sNode,
        command: 'k9s',
        status: ConnectionStatus.connected,
        latency: '31 ms',
      ),
    ];

    final key = GlobalKey();
    await tester.pumpWidget(
      _wrapScreen(
        boundaryKey: key,
        settings: settings,
        padding: ipadPadding,
        child: TerminalPage(
          session: sessions.first,
          sessions: sessions,
          liveTerminal: term,
          fontSize: 13.5,
          palette: settings.palette,
          transparency: settings.transparency,
          hardwareKeyboard: true,
          tunnelCount: 3,
          onBack: () {},
          onSwitch: (_) {},
          onCloseSession: (_) {},
          onNewTerminal: () {},
          onTunnels: () {},
          onQuickCommand: () async => null,
          onHighlights: () {},
          onDisconnect: () {},
        ),
      ),
    );
    await _capture(
      tester,
      key,
      'ipad_terminal.png',
      logicalSize: ipadSize,
      pixelRatio: 2,
    );
  });

  testWidgets('render ipad hosts sidebar', (tester) async {
    final settings = (await tester.runAsync(AppSettings.load))!;
    final workspace = await buildDemoWorkspace(tester);
    addTearDown(settings.dispose);
    addTearDown(workspace.dispose);

    tester.view.physicalSize = ipadSize * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final key = GlobalKey();
    await tester.pumpWidget(
      _wrapScreen(
        boundaryKey: key,
        settings: settings,
        padding: ipadPadding,
        child: AppShell(settings: settings, workspace: workspace),
      ),
    );
    await _capture(
      tester,
      key,
      'ipad_hosts.png',
      logicalSize: ipadSize,
      pixelRatio: 2,
    );
  });
}
