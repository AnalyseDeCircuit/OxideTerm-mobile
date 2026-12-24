import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxideterm_mobile/bundled_licenses.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:oxideterm_mobile/design/page_parts.dart';
import 'package:oxideterm_mobile/design/components.dart';
import 'package:oxideterm_mobile/design/navigation_dock.dart';
import 'package:oxideterm_mobile/screens/app_shell.dart';
import 'package:oxideterm_mobile/screens/ble_editor.dart';
import 'package:oxideterm_mobile/l10n/generated/app_localizations.dart';
import 'package:oxideterm_mobile/screens/connection_sheets.dart';
import 'package:oxideterm_mobile/screens/file_sheets.dart';
import 'package:oxideterm_mobile/screens/files_page.dart';
import 'package:oxideterm_mobile/screens/groups_page.dart';
import 'package:oxideterm_mobile/screens/host_editor.dart';
import 'package:oxideterm_mobile/screens/jump_path_page.dart';
import 'package:oxideterm_mobile/screens/host_menu.dart';
import 'package:oxideterm_mobile/screens/key_sheets.dart';
import 'package:oxideterm_mobile/screens/resource_lists.dart';
import 'package:oxideterm_mobile/screens/terminal_page.dart';
import 'package:oxideterm_mobile/screens/session_popover.dart';
import 'package:oxideterm_mobile/screens/theme_picker.dart';
import 'package:oxideterm_mobile/screens/tunnels_page.dart';
import 'package:oxideterm_mobile/settings/app_settings.dart';
import 'package:oxideterm_mobile/terminal/mobile_terminal.dart';
import 'package:oxideterm_mobile/ssh/connections.dart';
import 'package:oxideterm_mobile/ssh/known_hosts.dart';
import 'package:oxideterm_mobile/workspace/host_profile.dart';
import 'package:oxideterm_mobile/workspace/session_info.dart';
import 'package:oxideterm_mobile/workspace/tunnel_rule.dart';
import 'package:oxideterm_mobile/workspace/workspace.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

// Fixtures belong only to the test target; the shipping workspace starts empty.
const host = HostProfile(
  id: 'h1',
  name: 'test-server-01',
  address: '192.0.2.10',
  port: 22,
  username: 'tester',
  authentication: Authentication.key,
  keyId: 'k1',
);
const passwordHost = HostProfile(
  id: 'h2',
  name: 'password-test',
  address: '192.0.2.11',
  port: 2222,
  username: 'tester',
  authentication: Authentication.password,
);
const kbiHost = HostProfile(
  id: 'h3',
  name: 'challenge-test',
  address: '192.0.2.12',
  port: 22,
  username: 'tester',
  authentication: Authentication.keyboardInteractive,
);
const privateKey = PrivateKeyInfo(
  id: 'k1',
  name: 'test-key',
  algorithm: 'Ed25519',
  fingerprint: 'SHA256:0123456789abcdefghijklmnopqrstuvwxyzABCDEFG',
  encrypted: true,
);
const knownHost = KnownHostInfo(
  address: '192.0.2.10',
  port: 22,
  algorithm: 'Ed25519',
  fingerprint: 'SHA256:0123456789abcdefghijklmnopqrstuvwxyzABCDEFG',
);
const previousHost = KnownHostInfo(
  address: '192.0.2.10',
  port: 22,
  algorithm: 'RSA SHA2-512',
  fingerprint: 'SHA256:ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789abcdefg',
);
const terminal = TerminalSessionInfo(
  id: 't1',
  connectionId: 'c1',
  host: host,
  command: 'bash',
  status: ConnectionStatus.connected,
  latency: '24 ms',
);
const disconnectedTerminal = TerminalSessionInfo(
  id: 't2',
  connectionId: 'c2',
  host: passwordHost,
  command: '',
  status: ConnectionStatus.disconnected,
);
const entries = [
  RemoteEntry(
    name: 'documents',
    permissions: 'drwxr-xr-x',
    detail: '11-14 10:00',
    directory: true,
  ),
  RemoteEntry(
    name: 'notes.txt',
    permissions: '-rw-r--r--',
    detail: '11-14 10:10',
    directory: false,
    size: '2.4 KB',
  ),
  RemoteEntry(
    name: '.config',
    permissions: 'drwx------',
    detail: '11-14 10:00',
    directory: true,
  ),
];
const transfer = TransferInfo(
  name: 'archive.tar.gz',
  progress: .42,
  speed: '1.8 MB/s',
  upload: true,
);
const interrupted = TransferInfo(
  name: 'archive.tar.gz',
  progress: .42,
  speed: '',
  upload: true,
  interrupted: true,
);
const sftp = SftpSessionInfo(
  id: 's1',
  connectionId: 'c1',
  host: host,
  path: '/home/tester',
  status: ConnectionStatus.connected,
  shared: true,
  entries: entries,
  transfer: transfer,
);
const disconnectedSftp = SftpSessionInfo(
  id: 's2',
  connectionId: 'c2',
  host: passwordHost,
  path: '/var/log',
  status: ConnectionStatus.disconnected,
  entries: entries,
  transfer: interrupted,
);

String? _resolveVisualFont(String envName, List<String> candidates) {
  final override = Platform.environment[envName];
  if (override != null && override.isNotEmpty) return override;
  for (final path in candidates) {
    if (File(path).existsSync()) return path;
  }
  return null;
}

Future<void> loadVisualFonts() async {
  for (final entry in {
    'VisualSF': _resolveVisualFont('UI_LATIN_FONT', const [
      '/System/Library/Fonts/SFNS.ttf',
      '/usr/share/fonts/truetype/roboto/unhinted/RobotoTTF/Roboto-Regular.ttf',
      '/usr/share/fonts/truetype/roboto/Roboto-Regular.ttf',
      '/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf',
    ]),
    'VisualCN': _resolveVisualFont('UI_CJK_FONT', const [
      '/System/Library/Fonts/PingFang.ttc',
    ]),
  }.entries) {
    if (entry.value == null) continue;
    final loader = FontLoader(entry.key);
    loader.addFont(
      File(entry.value!).readAsBytes().then((v) => ByteData.sublistView(v)),
    );
    await loader.load();
  }
  for (final entry in {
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

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadVisualFonts);
  setUp(() {
    rootBundle.clear();
    LicenseRegistry.reset();
    LicenseRegistry.addLicense(bundledLicenses);
    // The widget-test binding skips Flutter's built-in license collector.
    LicenseRegistry.addLicense(() async* {
      final bundle = await rootBundle.load('NOTICES.Z');
      final notices = utf8.decode(
        gzip.decode(
          bundle.buffer.asUint8List(bundle.offsetInBytes, bundle.lengthInBytes),
        ),
      );
      for (final notice in notices.split('\n${'-' * 80}\n')) {
        final split = notice.indexOf('\n\n');
        if (split < 0) continue;
        yield LicenseEntryWithLineBreaks(
          notice.substring(0, split).split('\n'),
          notice.substring(split + 2),
        );
      }
    });
    PackageInfo.setMockInitialValues(
      appName: 'OxideTerm',
      packageName: 'com.oxideterm.oxidetermMobile',
      version: '0.1.0',
      buildNumber: '7',
      buildSignature: '',
    );
  });
  setUpAll(() => WidgetController.hitTestWarningShouldBeFatal = true);
  testWidgets('a changed upload destination asks for a new answer', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final settings = (await tester.runAsync(AppSettings.load))!;
    addTearDown(settings.dispose);
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final boundary = GlobalKey();
    final choices = <FileConflictChoice?>[];
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: settings.palette.theme.copyWith(
            textTheme: settings.palette.theme.textTheme.apply(
              fontFamily: Platform.environment['UI_LATIN_FONT'] == null
                  ? null
                  : 'VisualSF',
            ),
          ),
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child!,
          ),
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: FileConflictSheet(
                name: 'notes.txt',
                size: '3.8 KB',
                targetChanged: true,
                allowKeepBoth: false,
                palette: settings.palette,
                transparency: .36,
                onChoose: choices.add,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final s = AppLocalizations.of(
      tester.element(find.byType(FileConflictSheet)),
    );
    expect(find.text(s.reconfirmUpload), findsOneWidget);
    expect(find.text(s.fileExistsNote('notes.txt', '3.8 KB')), findsOneWidget);
    expect(choices, isEmpty);
    if (Platform.environment['UI_CAPTURE'] == '1') {
      await tester.runAsync(() async {
        final image =
            await (boundary.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('.local/verification/sftp-reconfirm.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
    await tester.tap(find.text(s.cancel));
    await tester.tap(find.text(s.overwrite));
    expect(choices, [null, FileConflictChoice.overwrite]);
  });
  for (final variant in [
    (391.0, 623.0, 1.0, 'zh'),
    (320.0, 720.0, 1.6, 'en'),
  ]) {
    testWidgets('all page states render at ${variant.$1} ${variant.$4}', (
      tester,
    ) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      tester.view.physicalSize = Size(variant.$1, variant.$2);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final settings = (await tester.runAsync(AppSettings.load))!;
      final workspace = await Workspace.load();
      addTearDown(settings.dispose);
      addTearDown(workspace.dispose);
      await workspace.addGroup('测试组');
      await workspace.saveHost(host.withGroup(workspace.groups.first.id));
      await workspace.saveHost(passwordHost);
      final p = settings.palette;
      final messages = await AppLocalizations.delegate.load(Locale(variant.$4));
      final unreachable = messages.connectionSystemError(
        messages.hostUnreachable,
        65,
      );
      final boundary = GlobalKey();
      var renderName = '';
      final errors = <String>[];

      Future<void> capture(String name) async {
        renderName = name;
        await tester.pumpAndSettle();
        final error = tester.takeException();
        if (error != null) errors.add('$name: $error');
        if (find.byType(HostEditor).evaluate().isNotEmpty) {
          final strings = AppLocalizations.of(
            tester.element(find.byType(HostEditor)),
          );
          final nameField = find.byWidgetPredicate(
            (w) => w is InlineField && w.label == strings.name,
          );
          final address = find.byWidgetPredicate(
            (w) => w is InlineField && w.label == strings.address,
          );
          final port = find.byWidgetPredicate(
            (w) => w is InlineField && w.label == strings.port,
          );
          if (nameField.evaluate().isNotEmpty &&
              address.evaluate().isNotEmpty &&
              port.evaluate().isNotEmpty) {
            expect(
              tester
                  .widgetList<InlineField>(find.byType(InlineField))
                  .first
                  .label,
              strings.name,
            );
            expect(
              tester.getRect(port).top,
              greaterThanOrEqualTo(tester.getRect(address).bottom),
            );
            expect(
              tester.getRect(port).right,
              closeTo(tester.getRect(address).right, .01),
            );
            expect(tester.widget<InlineField>(port).align, TextAlign.end);
          }
        }
        if (find.byType(ThemePicker).evaluate().isNotEmpty) {
          final keycaps = tester
              .widgetList<Container>(
                find.descendant(
                  of: find.byType(ThemePicker),
                  matching: find.byType(Container),
                ),
              )
              .where((box) => box.constraints?.minHeight == 20)
              .toList();
          expect(keycaps.length, 3);
          for (final keycap in keycaps) {
            final label = find.descendant(
              of: find.byWidget(keycap),
              matching: find.byType(RichText),
            );
            final paragraph = tester.renderObject<RenderParagraph>(label);
            if ((paragraph.size.height -
                            paragraph.getMaxIntrinsicHeight(
                              paragraph.size.width,
                            ))
                        .abs() >
                    .75 ||
                (tester.getCenter(label).dy -
                            tester.getCenter(find.byWidget(keycap)).dy)
                        .abs() >
                    .75) {
              errors.add('$name: preview keycap text not centered');
            }
          }
        }
        for (final header in tester.widgetList<PageHeader>(
          find.byType(PageHeader),
        )) {
          if (header.onBack == null) continue;
          final title = find.descendant(
            of: find.byWidget(header),
            matching: find.text(header.title),
          );
          if ((tester.getCenter(title).dx -
                      tester.getCenter(find.byWidget(header)).dx)
                  .abs() >
              .01) {
            errors.add('$name: page title not centered in viewport');
          }
        }
        for (final chip in tester.widgetList<FilterChipButton>(
          find.byType(FilterChipButton),
        )) {
          final scope = find.byWidget(chip);
          final capsule = find.descendant(
            of: scope,
            matching: find.byType(Container),
          );
          final label = find.descendant(
            of: scope,
            matching: find.byType(RichText),
          );
          final paragraph = tester.renderObject<RenderParagraph>(label);
          final naturalHeight = paragraph.getMaxIntrinsicHeight(
            paragraph.size.width,
          );
          if ((paragraph.size.height - naturalHeight).abs() > .75 ||
              (tester.getCenter(label).dy - tester.getCenter(capsule).dy)
                      .abs() >
                  .75 ||
              (tester.getCenter(label).dx - tester.getCenter(capsule).dx)
                      .abs() >
                  .75) {
            errors.add('$name: filter label not centered: ${chip.label}');
          }
        }
        for (final textWidget in tester.widgetList<RichText>(
          find.byType(RichText),
        )) {
          final render = tester.renderObject<RenderParagraph>(
            find.byWidget(textWidget),
          );
          if (textWidget.text.toPlainText().isNotEmpty &&
              render.hasSize &&
              render.size.width > 0 &&
              render.getMaxIntrinsicHeight(render.size.width) >
                  render.size.height + .75) {
            errors.add(
              '$name: vertically clipped text ${textWidget.text.toPlainText()}',
            );
          }
        }
        if (variant.$3 == 1) {
          void heightOf(Widget widget, double height) {
            final actual = tester.getSize(find.byWidget(widget)).height;
            if ((actual - height).abs() > .75) {
              errors.add(
                '$name: ${widget.runtimeType} height $actual, design $height',
              );
            }
          }

          for (final row in tester.widgetList<FieldRow>(
            find.byType(FieldRow),
          )) {
            heightOf(row, row.sheet ? 42 : 44);
          }
          for (final header in tester.widgetList<PageHeader>(
            find.byType(PageHeader),
          )) {
            heightOf(header, 44);
          }
          for (final icon in tester.widgetList<SmallIconButton>(
            find.byType(SmallIconButton),
          )) {
            heightOf(icon, icon.width);
          }
          for (final field in find.byType(InlineField).evaluate()) {
            if (field.findAncestorWidgetOfExactType<SheetFrame>() == null) {
              continue;
            }
            final input = tester.widget<TextField>(
              find.descendant(
                of: find.byWidget(field.widget),
                matching: find.byType(TextField),
              ),
            );
            final expected = (field.widget as InlineField).mono ? 12 : 13;
            if (input.style!.fontSize != expected) {
              errors.add(
                '$name: sheet input ${input.style!.fontSize}, design $expected',
              );
            }
          }
        }
        if (Platform.environment['UI_CAPTURE'] != '1') return;
        await tester.runAsync(() async {
          final image =
              await (boundary.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final directory = Directory(
            '.local/verification/${variant.$1.toInt()}-${variant.$4}',
          );
          await directory.create(recursive: true);
          await File('${directory.path}/$name.png')
              .writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }

      Future<void> render(
        String name,
        Widget child, {
        bool sheet = false,
      }) async {
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              locale: Locale(variant.$4),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              theme: p.theme.copyWith(
                textTheme: p.theme.textTheme.apply(
                  fontFamily: 'VisualSF',
                  fontFamilyFallback: ['VisualCN'],
                ),
              ),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(variant.$3)),
                child: child!,
              ),
              home: KeyedSubtree(
                key: ValueKey(name),
                child: sheet
                    ? Scaffold(
                        body: Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: child,
                          ),
                        ),
                      )
                    : child,
              ),
            ),
          ),
        );
        await capture(name);
      }

      Widget body(String title, Widget child) => Scaffold(
        body: Column(
          children: [
            PageHeader(title: title, palette: p),
            Expanded(child: child),
          ],
        ),
      );
      final known = KnownHosts();
      final connections = SshConnections(
        knownHosts: known,
        findHost: (_) => host,
      );
      addTearDown(known.dispose);
      addTearDown(connections.dispose);
      await workspace.saveTunnel(
        const TunnelRule(
          id: 'render-local',
          hostId: 'h1',
          name: 'API',
          type: TunnelType.local,
          bindHost: '127.0.0.1',
          bindPort: 8080,
          targetHost: '127.0.0.1',
          targetPort: 80,
        ),
      );
      await render(
        'tunnels',
        TunnelsPage(
          host: host,
          workspace: workspace,
          connections: connections,
          settings: settings,
          connect: (_) async => fail('Saving a rule must not connect'),
          disconnect: (_, _) async => fail('No active connection'),
        ),
      );
      tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.tap(find.byTooltip(messages.newTunnel));
      await capture('tunnel-local');
      await tester.tap(find.text('${messages.tunnelRemote} R'));
      await capture('tunnel-remote');
      expect(find.text(messages.serverListener), findsOneWidget);
      await tester.tap(find.text('${messages.tunnelDynamic} D'));
      await capture('tunnel-socks');
      expect(find.text(messages.targetAddress), findsNothing);
      expect(find.text(messages.allowExternalTunnel), findsNothing);
      final bindPort = find.descendant(
        of: find.byWidgetPredicate(
          (widget) =>
              widget is InlineField && widget.label == messages.bindPort,
        ),
        matching: find.byType(TextField),
      );
      await tester.ensureVisible(bindPort);
      await tester.enterText(bindPort, '1081');
      await tester.pumpAndSettle();
      await tester.tap(find.text(messages.saveOnly));
      await tester.pumpAndSettle();
      expect(connections.connections, isEmpty);
      final saved = await Workspace.load();
      addTearDown(saved.dispose);
      expect(
        saved.tunnelRules.map(
          (rule) => (rule.id, rule.type, rule.listener, rule.targetHost),
        ),
        unorderedEquals([
          ('render-local', TunnelType.local, '127.0.0.1:8080', '127.0.0.1'),
          (
            workspace.tunnelRules
                .singleWhere((r) => r.type == TunnelType.dynamic)
                .id,
            TunnelType.dynamic,
            '127.0.0.1:1081',
            '',
          ),
        ]),
      );
      await tester.tap(find.text('127.0.0.1:1081'));
      await capture('tunnel-actions');
      Navigator.of(tester.element(find.byType(TunnelsPage))).pop();
      await tester.pumpAndSettle();
      tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue();
      await render(
        'hosts',
        body(
          '主机',
          HostsBody(
            hosts: workspace.hosts,
            groups: workspace.groups,
            sessions: [terminal, disconnectedTerminal],
            palette: p,
            onManage: (_) {},
            onCloseSession: (_) {},
          ),
        ),
      );
      if (variant.$1 == 391) {
        expect(
          tester.getSize(find.byType(ResourceRow).first).height,
          closeTo(56, .5),
        );
      }
      await render(
        'groups',
        GroupsPage(
          workspace: workspace,
          palette: p,
          backLabel: '主机',
          dock: NavigationDock(
            palette: p,
            transparency: .36,
            selectedIndex: 0,
            showAction: false,
            onSelected: (_) {},
          ),
        ),
      );
      await tester.tap(find.text('测试组'));
      await capture('group-rename');
      await render(
        'new-host',
        HostEditor(
          workspace: workspace,
          palette: p,
          keys: [privateKey],
          onImportKey: () {},
        ),
      );
      await render(
        'edit-host',
        HostEditor(
          workspace: workspace,
          palette: p,
          host: host,
          keys: [privateKey],
        ),
      );
      await render('ble-editor', BleEditor(workspace: workspace, palette: p));
      await tester.tap(
        find.descendant(
          of: find.byType(PageHeader),
          matching: find.text(messages.save),
        ),
      );
      await tester.pumpAndSettle();
      final snack = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(snack.behavior, isNull);
      expect(snack.backgroundColor, isNull);
      expect(snack.duration, const Duration(seconds: 4));
      expect(find.text(messages.bleDeviceRequired), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      await render(
        'jump-path',
        HostEditor(
          workspace: workspace,
          palette: p,
          host: const HostProfile(
            id: 'route-render',
            name: 'Target',
            address: '192.0.2.55',
            port: 22,
            username: 'ops',
            authentication: Authentication.password,
            proxyChain: [
              JumpHop(
                id: 'route-render-hop',
                name: 'international-edge-gateway-prod-northeast-datacenter-bastion-07',
                address: '2001:db8:85a3:0:0:8a2e:370:7334',
                port: 2299,
                username: 'ops',
                authentication: Authentication.keyboardInteractive,
              ),
            ],
          ),
        ),
      );
      final routeEditor = tester.element(find.byType(HostEditor));
      final routeStrings = AppLocalizations.of(routeEditor);
      await tester.scrollUntilVisible(
        find.text(routeStrings.connectionPath),
        120,
        scrollable: find
            .descendant(
              of: find.byType(HostEditor),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(find.text(routeStrings.connectionPath));
      await tester.pumpAndSettle();
      await tester.tap(find.text(routeStrings.connectionPath));
      await capture('jump-path-open');
      expect(find.byType(JumpPathPage), findsOneWidget);
      await tester.tap(find.byTooltip(routeStrings.manageJumpHop(1)));
      await capture('jump-path-menu');
      Navigator.of(tester.element(find.byType(SheetFrame))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text(routeStrings.done));
      await tester.pumpAndSettle();
      await render(
        'password-ask-form',
        HostEditor(workspace: workspace, palette: p, host: passwordHost),
      );
      final passwordLabel = AppLocalizations.of(
        tester.element(find.byType(HostEditor)),
      ).passwordInForm;
      await tester.scrollUntilVisible(
        find.text(passwordLabel),
        120,
        scrollable: find
            .descendant(
              of: find.byType(HostEditor),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(find.text(passwordLabel));
      await tester.pumpAndSettle();
      await tester.tap(find.text(passwordLabel));
      await capture('password-form');
      await render(
        'kbi-form',
        HostEditor(workspace: workspace, palette: p, host: kbiHost),
      );
      await render(
        'files-hub',
        body(
          '文件',
          FilesHubBody(
            palette: p,
            hosts: workspace.hosts,
            sessions: [sftp],
            reusable: [
              ConnectionInfo(
                id: 'c2',
                host: passwordHost,
                status: ConnectionStatus.connected,
              ),
            ],
            staged: [
              StagedFileInfo(
                name: 'notes.txt',
                source: 'test-server-01',
                time: '10:30',
                size: '2.4 KB',
              ),
            ],
          ),
        ),
      );
      await render(
        'private-keys',
        body(
          '密钥',
          KeysBody(
            palette: p,
            known: false,
            keys: [privateKey],
            hosts: [host],
            onKey: (_) {},
          ),
        ),
      );
      await render(
        'known-hosts',
        body(
          '密钥',
          KeysBody(
            palette: p,
            known: true,
            knownHosts: [knownHost],
            onKnownHost: (_) {},
          ),
        ),
      );
      await render(
        'themes',
        body('外观主题', ThemePicker(settings: settings, onSelected: (_) {})),
      );
      expect(
        find.text('~/project git status', findRichText: true),
        findsOneWidget,
      );
      await Scrollable.ensureVisible(
        tester.element(
          find.descendant(
            of: find.byType(ThemePicker),
            matching: find.text(variant.$4 == 'zh' ? '主机' : 'Hosts'),
          ),
        ),
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(ThemePicker),
          matching: find.text(variant.$4 == 'zh' ? '主机' : 'Hosts'),
        ),
      );
      await capture('themes-hosts');
      expect(find.text('backup.example'), findsOneWidget);
      await Scrollable.ensureVisible(
        tester.element(
          find.descendant(
            of: find.byType(ThemePicker),
            matching: find.text('SFTP'),
          ),
        ),
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(ThemePicker),
          matching: find.text('SFTP'),
        ),
      );
      await capture('themes-sftp');
      expect(find.text('/home/demo'), findsOneWidget);
      expect(find.text('config.yaml'), findsOneWidget);

      for (final session in [sftp, disconnectedSftp]) {
        final name = session == sftp ? 'sftp' : 'sftp-disconnected';
        await render(
          name,
          FilesPage(
            dock: NavigationDock(
              palette: p,
              transparency: .36,
              selectedIndex: 1,
              showAction: session.status == ConnectionStatus.connected,
              actionIcon: 'upload',
              actionLabel: variant.$4 == 'zh' ? '上传文件' : 'Upload',
              onSelected: (_) {},
            ),
            session: session,
            sessions: [sftp, disconnectedSftp],
            statusMessage: session == disconnectedSftp ? unreachable : null,
            palette: p,
            transparency: .36,
            onBack: () {},
            onReconnect: () {},
            onCancelTransfer: () {},
            onRestartTransfer: () {},
          ),
        );
        await tester.tap(
          find
              .descendant(
                of: find.byType(FilesPage),
                matching: find.text(session.host.name),
              )
              .first,
        );
        await capture('$name-sessions');
        await tester.tapAt(Offset(10, variant.$2 - 100));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byTooltip(variant.$4 == 'zh' ? '连接操作' : 'Connection actions'),
        );
        await capture('$name-more');
      }
      for (final state in ['loading', 'error', 'resume']) {
        var resumed = 0, restarted = 0;
        await render(
          'sftp-$state',
          FilesPage(
            session: SftpSessionInfo(
              id: 'sf-state',
              connectionId: 'c1',
              host: host,
              path: '/home',
              status: state == 'loading'
                  ? ConnectionStatus.connecting
                  : ConnectionStatus.connected,
              entries: entries,
              transfer: state == 'resume'
                  ? const TransferInfo(
                      name: 'interrupted-file.bin',
                      progress: .42,
                      speed: '',
                      upload: false,
                      interrupted: true,
                    )
                  : null,
            ),
            sessions: const [],
            palette: p,
            transparency: .36,
            loading: state == 'loading',
            statusMessage: state == 'error'
                ? (variant.$4 == 'zh' ? '没有访问权限' : 'Permission denied')
                : null,
            onBack: () {},
            onReconnect: () {},
            onCancelTransfer: () {},
            onResumeTransfer: () => resumed++,
            onRestartTransfer: () => restarted++,
          ),
        );
        if (state == 'resume') {
          final strings = AppLocalizations.of(
            tester.element(find.byType(FilesPage)),
          );
          await tester.tap(find.text(strings.resumeTransfer));
          await tester.tap(find.text(strings.restartTransfer));
          expect(resumed, 1);
          expect(restarted, 1);
        }
      }
      for (final session in [terminal, disconnectedTerminal]) {
        final name = session == terminal ? 'terminal' : 'terminal-disconnected';
        await render(
          name,
          TerminalPage(
            session: session,
            sessions: [terminal, disconnectedTerminal],
            statusMessage: session == disconnectedTerminal ? unreachable : null,
            terminal: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Align(
                alignment: Alignment.topLeft,
                child: Text(
                  'tester@test-server-01:~\$\n',
                  style: TextStyle(
                    fontFamily: 'JetBrains Mono',
                    fontSize: 13,
                    height: 1.52,
                    color: p.colors['term-fg'],
                  ),
                ),
              ),
            ),
            palette: p,
            transparency: .36,
            onBack: () {},
            onInput: (_) {},
            onMoveCursor: (_, _) {},
            expandedKeys: true,
          ),
        );
        await tester.tap(find.text(session.host.name).first);
        await capture('$name-sessions');
        await tester.tapAt(Offset(10, variant.$2 - 100));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byTooltip(variant.$4 == 'zh' ? '终端操作' : 'Terminal actions'),
        );
        await capture('$name-more');
      }
      if (variant.$1 == 391) {
        final light = settings.palettes.firstWhere(
          (p) => p.id == 'paper-oxide',
        );
        final live = MobileTerminal()..inputEnabled = true;
        addTearDown(live.dispose);
        live.write(
          '\x1b[32mPowerline\x1b[0m\r\n'
          '\x1b[38;2;11;92;167m\ue0b2\x1b[48;2;11;92;167m\x1b[97m home '
          '\x1b[38;2;11;92;167m\x1b[48;2;238;226;208m\ue0b0'
          '\x1b[38;2;60;49;43m main \x1b[49m\x1b[38;2;238;226;208m\ue0b0'
          '\x1b[0m\r\n\x1b[32m❯\x1b[0m ready',
        );
        await render(
          'terminal-powerline',
          TerminalPage(
            session: terminal,
            sessions: const [terminal],
            liveTerminal: live,
            palette: light,
            transparency: .36,
            onBack: () {},
            expandedKeys: true,
          ),
        );
        final pages = find.byType(PageView);
        await tester.drag(pages, const Offset(-250, 0));
        await capture('terminal-powerline-keys-page-2');
        expect(find.text('End').hitTestable(), findsOneWidget);
      }
      final input = <String>[];
      await render(
        'terminal-hardware',
        TerminalPage(
          session: terminal,
          sessions: [terminal],
          terminal: const SizedBox.expand(),
          palette: p,
          transparency: .36,
          onBack: () {},
          onInput: input.add,
          onMoveCursor: (_, _) {},
          hardwareKeyboard: true,
        ),
      );
      await tester.tap(find.text('Esc'));
      expect(input, ['\x1b']);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => call.method == 'Clipboard.getData'
            ? {'text': 'echo first\necho second'}
            : null,
      );
      await tester.tap(find.text(variant.$4 == 'zh' ? '粘贴' : 'Paste'));
      await capture('paste-confirm');
      expect(input, ['\x1b']);
      await tester.tap(find.text(variant.$4 == 'zh' ? '插入' : 'Insert'));
      expect(input, ['\x1b', 'echo first\necho second']);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
      final sheets = <String, Widget>{
        'tofu': HostTrustSheet(
          current: knownHost,
          palette: p,
          transparency: .36,
          onChoose: (_) {},
        ),
        'mismatch': HostTrustSheet(
          current: knownHost,
          previous: previousHost,
          palette: p,
          transparency: .36,
          onChoose: (_) {},
        ),
        'knownhost-detail': KnownHostSheet(
          host: knownHost,
          palette: p,
          transparency: .36,
          onRemove: () {},
        ),
        'key-unlock': CredentialSheet(
          target: privateKey.name,
          palette: p,
          transparency: .36,
          keyPassphrase: true,
          algorithm: 'Ed25519',
          onSubmit: (_) {},
        ),
        'password-prompt': CredentialSheet(
          target: host.endpoint,
          palette: p,
          transparency: .36,
          onSubmit: (_) {},
        ),
        'password-error': CredentialSheet(
          target: host.endpoint,
          palette: p,
          transparency: .36,
          error: '认证失败',
          onSubmit: (_) {},
        ),
        'kbi': KeyboardChallengeSheet(
          title: 'Verification',
          instructions: 'Enter your verification code',
          prompts: [ChallengePrompt('Code', echo: false)],
          round: 1,
          palette: p,
          transparency: .36,
          onSubmit: (_) {},
        ),
        'kbi-multi': KeyboardChallengeSheet(
          title: 'Verification',
          instructions: '',
          prompts: [
            ChallengePrompt('Username', echo: true),
            ChallengePrompt('One-time code', echo: false),
          ],
          round: 2,
          palette: p,
          transparency: .36,
          onSubmit: (_) {},
        ),
        'missing-key': MissingKeySheet(
          hostName: host.name,
          keys: [privateKey],
          palette: p,
          transparency: .36,
          onSelect: (_) {},
          onEdit: () {},
        ),
        'jump-error': JumpFailureSheet(
          palette: p,
          transparency: .36,
          onEdit: () {},
        ),
        'disconnect': DisconnectSheet(
          name: host.name,
          connectionId: 'c1',
          terminals: ['bash'],
          directories: ['/home/tester'],
          transfers: ['archive.tar.gz'],
          palette: p,
          transparency: .36,
          onDisconnect: () {},
        ),
        'quick-ssh': QuickConnectSheet(
          palette: p,
          transparency: .36,
          keys: [privateKey],
          onConnect: (_) {},
        ),
        'quick-sftp': QuickConnectSheet(
          palette: p,
          transparency: .36,
          sftp: true,
          keys: [privateKey],
          onConnect: (_) {},
        ),
        'key-menu': KeyDetailsSheet(
          keyInfo: privateKey,
          affectedHosts: [host],
          palette: p,
          transparency: .36,
          onDelete: () {},
        ),
        'host-menu': HostMenuSheet(
          host: host,
          workspace: workspace,
          palette: p,
          transparency: .36,
          onEdit: () {},
        ),
        'file-preview': FilePreviewSheet(
          name: 'notes.txt',
          size: '2.4 KB',
          content: 'Test file\nsecond line\nthird line',
          palette: p,
          transparency: .36,
          onExport: () {},
        ),
        'overwrite': FileConflictSheet(
          name: 'notes.txt',
          size: '2.4 KB',
          palette: p,
          transparency: .36,
          onChoose: (_) {},
        ),
        for (final status in KeyReadStatus.values)
          'key-import-${status.name}': KeyEditorSheet(
            palette: p,
            transparency: .36,
            status: status,
            algorithm: 'Ed25519',
            onSubmit: (_) {},
          ),
      };
      for (final sheet in sheets.entries) {
        await render(sheet.key, sheet.value, sheet: true);
        if (sheet.key == 'key-menu') {
          await tester.tap(
            find.text(variant.$4 == 'zh' ? '删除私钥' : 'Delete private key'),
          );
          await capture('key-delete-confirm');
        }
      }
      final generate = variant.$4 == 'zh' ? '生成密钥' : 'Generate key';
      await tester.tap(find.text(generate));
      await capture('key-generate');
      await render(
        'app-hosts',
        AppShell(settings: settings, workspace: workspace),
      );
      await tester.tap(find.text(variant.$4 == 'zh' ? '设置' : 'Settings'));
      await capture('settings');
      await tester.tap(
        find.text(variant.$4 == 'zh' ? '终端字体' : 'Terminal font'),
      );
      await capture('font-picker');
      expect(find.text('SF Mono'), findsNothing);
      expect(find.text('Menlo'), findsNothing);
      expect(find.text('Maple Mono NF CN'), findsOneWidget);
      final caskaydia = find.text('CaskaydiaCove NF');
      await tester.ensureVisible(caskaydia);
      await tester.pumpAndSettle();
      await tester.tap(caskaydia);
      await capture('font-picker-caskaydia');
      expect(settings.font, 'CaskaydiaCove NF');
      final reloaded = (await tester.runAsync(AppSettings.load))!;
      expect(reloaded.font, 'CaskaydiaCove NF');
      reloaded.dispose();
      await tester.tap(find.byTooltip(variant.$4 == 'zh' ? '返回' : 'Back'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text(variant.$4 == 'zh' ? '语言' : 'Language'),
        180,
        scrollable: find
            .descendant(
              of: find.byType(AppShell),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(variant.$4 == 'zh' ? '语言' : 'Language'));
      await capture('language');
      expect(
        find.text(variant.$4 == 'zh' ? '跟随系统' : 'System default'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip(variant.$4 == 'zh' ? '返回' : 'Back'));
      await tester.pumpAndSettle();
      final about = find.text(messages.about);
      await tester.scrollUntilVisible(
        about,
        180,
        scrollable: find
            .descendant(
              of: find.byType(AppShell),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(about);
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => precacheImage(
          const AssetImage('assets/branding/app_icon.png'),
          tester.element(find.byType(Image).last),
        ),
      );
      await capture('about');
      expect(find.text(messages.appVersion('0.1.0', '7')), findsOneWidget);
      expect(
        find.text('© 2026 AnalyseDeCircuit. ${messages.appRightsReserved}'),
        findsOneWidget,
      );
      final licenseEntry = find.text(messages.openSourceLicenses);
      await tester.ensureVisible(licenseEntry);
      await tester.pumpAndSettle();
      await tester.tap(licenseEntry);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final licenseIndex = find.text('CaskaydiaCove NF');
      final mesloLicense = find.text('MesloLGM NF');
      for (
        var attempt = 0;
        attempt < 150 && licenseIndex.evaluate().isEmpty;
        attempt++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(
        licenseIndex,
        findsOneWidget,
        reason:
            'License index must finish loading: ${tester.widgetList<Text>(find.byType(Text)).take(8).map((text) => text.data).join(', ')}',
      );
      await capture('licenses');
      final licenseSearch = find.byType(TextField);
      await tester.enterText(licenseSearch, '  MESLO ');
      await tester.pumpAndSettle();
      expect(licenseIndex, findsNothing);
      await tester.tap(mesloLicense);
      await capture('license-meslo');
      expect(
        find.textContaining('Copyright 2009, 2010, 2013 André Berg'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip(messages.back));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(licenseSearch).controller!.text,
        '  MESLO ',
      );
      final terminalLicense = find.text('xterm.dart (lollipopkit / ServerBox)');
      await tester.enterText(licenseSearch, 'serverbox');
      await capture('licenses-search');
      expect(terminalLicense, findsOneWidget);
      expect(mesloLicense, findsNothing);
      await tester.pumpAndSettle();
      await tester.tap(terminalLicense);
      await capture('license-xterm');
      expect(find.textContaining('Copyright (c) 2020 xuty'), findsOneWidget);
      expect(
        find.textContaining('Permission is hereby granted'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip(messages.back));
      await tester.pumpAndSettle();
      await tester.enterText(licenseSearch, 'aFileChooser');
      await tester.pumpAndSettle();
      await tester.tap(find.text('file_selector_android'));
      await tester.pumpAndSettle();
      expect(find.text('Copyright 2013 The Flutter Authors'), findsOneWidget);
      await tester.tap(find.byTooltip(messages.back));
      await tester.pumpAndSettle();
      await tester.enterText(licenseSearch, 'no-license-for-this-component');
      await tester.pumpAndSettle();
      expect(find.text(messages.noMatchingLicenses), findsOneWidget);
      await tester.tap(find.byTooltip(messages.clearLicenseSearch));
      await tester.pumpAndSettle();
      expect(licenseIndex, findsOneWidget);
      expect(find.text(messages.thirdPartyNotices), findsOneWidget);
      await tester.tap(find.byTooltip(messages.back));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(messages.back));
      await tester.pumpAndSettle();
      if (variant.$1 == 391) {
        await render(
          'app-hosts-en',
          Builder(
            builder: (context) => Localizations.override(
              context: context,
              locale: const Locale('en'),
              child: AppShell(settings: settings, workspace: workspace),
            ),
          ),
        );
        for (final label in ['Hosts', 'Files', 'Keys', 'Settings']) {
          final text = find.descendant(
            of: find.byType(NavigationDock),
            matching: find.text(label),
          );
          expect(
            tester.renderObject<RenderParagraph>(text).didExceedMaxLines,
            isFalse,
            reason: label,
          );
        }
      }
      expect(tester.takeException(), isNull, reason: renderName);
      await workspace.addGroup('测试分组：跨区域构建与备份服务 / infrastructure-and-recovery');
      await render(
        'long-group-form',
        HostEditor(workspace: workspace, palette: p, keys: [privateKey]),
      );
      await render(
        'long-key-detail',
        KeyDetailsSheet(
          keyInfo: const PrivateKeyInfo(
            id: 'long',
            name: 'infrastructure-backup-key-for-disaster-recovery',
            algorithm: 'RSA 4096',
            fingerprint: 'SHA256:0123456789abcdefghijklmnopqrstuvwxyzABCDEFG',
          ),
          affectedHosts: [host, passwordHost],
          palette: p,
          transparency: .36,
        ),
        sheet: true,
      );
      final manySessions = [
        terminal,
        for (var i = 2; i <= 16; i++)
          TerminalSessionInfo(
            id: 't$i',
            connectionId: 'c$i',
            host: HostProfile(
              id: 'h$i',
              name: 'session-$i',
              address: '192.0.2.$i',
              port: 22,
              username: 'tester',
              authentication: Authentication.password,
            ),
            command: 'bash',
            status: ConnectionStatus.connected,
          ),
      ];
      await render(
        'many-sessions',
        TerminalPage(
          session: terminal,
          sessions: manySessions,
          terminal: const SizedBox.expand(),
          palette: p,
          transparency: .36,
          onBack: () {},
          onInput: (_) {},
          onMoveCursor: (_, _) {},
        ),
      );
      await tester.tap(find.text(host.name).first);
      await capture('many-sessions-menu');
      final popover = find.descendant(
        of: find.byType(SessionPopover),
        matching: find.byType(GlassSurface),
      );
      if (tester.getRect(popover).bottom > variant.$2 - 8) {
        errors.add('session menu extends below viewport');
      }
      await tester.ensureVisible(find.text('session-16'));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.text('session-16')).bottom,
        lessThan(variant.$2 - 8),
      );
      expect(errors, isEmpty);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
