import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxideterm_mobile/app.dart';
import 'package:oxideterm_mobile/design/page_parts.dart';
import 'package:oxideterm_mobile/screens/connection_sheets.dart';
import 'package:oxideterm_mobile/screens/terminal_page.dart';
import 'package:oxideterm_mobile/settings/app_settings.dart';
import 'package:oxideterm_mobile/workspace/session_info.dart';
import 'package:oxideterm_mobile/workspace/workspace.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  final fixture = Platform.environment['SSH_TEST_FIXTURE'];
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });
  testWidgets(
    'a refused connection shows its safe cause before any password prompt',
    (tester) async {
      tester.view.physicalSize = const Size(391, 800);
      tester.view.devicePixelRatio = 1;
      tester.binding.platformDispatcher.localesTestValue = [const Locale('en')];
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
      final port = (await tester.runAsync(() async {
        final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
        final port = server.port;
        await server.close();
        return port;
      }))!;
      final settings = (await tester.runAsync(AppSettings.load))!;
      final workspace = await Workspace.load();
      addTearDown(settings.dispose);
      addTearDown(workspace.dispose);
      await tester.pumpWidget(
        OxideTermApp(settings: settings, workspace: workspace),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Quick SSH connection'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(InlineField),
          matching: find.byType(TextField),
        ),
        'test@127.0.0.1 -p $port',
      );
      await tester.pump();
      await tester.tap(find.text('Connect').last);
      await _until(
        tester,
        () =>
            find.byType(TerminalPage).evaluate().isNotEmpty &&
            tester
                    .widget<TerminalPage>(find.byType(TerminalPage))
                    .session
                    .status ==
                ConnectionStatus.disconnected,
      );
      final code = Platform.isMacOS ? 61 : 111;
      final expected =
          'Connection refused. Check the port and SSH service. (System error $code)';
      expect(
        tester.widget<TerminalPage>(find.byType(TerminalPage)).statusMessage,
        expected,
      );
      expect(find.text(expected), findsOneWidget);
      expect(find.byType(CredentialSheet), findsNothing);
      expect(find.byType(HostTrustSheet), findsNothing);
      expect(workspace.hosts, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
  for (final ask in [false, true]) {
    testWidgets(
      'real password UI: ${ask ? 'ask when connecting' : 'enter in form'}',
      (tester) async {
        tester.view.physicalSize = const Size(391, 900);
        tester.view.devicePixelRatio = 1;
        tester.binding.platformDispatcher.localesTestValue = [
          const Locale('en'),
        ];
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
        final data = jsonDecode(File(fixture!).readAsStringSync()) as Map;
        final settings = (await tester.runAsync(AppSettings.load))!;
        final workspace = await Workspace.load();
        addTearDown(settings.dispose);
        addTearDown(workspace.dispose);
        await tester.pumpWidget(
          OxideTermApp(settings: settings, workspace: workspace),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('New connection'));
        await tester.pumpAndSettle();
        Finder field(String name) => find.descendant(
          of: find.byWidgetPredicate(
            (w) => w is InlineField && w.label == name,
          ),
          matching: find.byType(TextField),
        );
        await tester.enterText(field('Address'), '127.0.0.1');
        await tester.enterText(field('Port'), '${data['port']}');
        await tester.enterText(field('User'), data['username'] as String);
        await tester.ensureVisible(find.text('Password'));
        await tester.tap(find.text('Password'));
        await tester.pumpAndSettle();
        if (ask) {
          await tester.tap(find.text('Ask when connecting'));
          await tester.pumpAndSettle();
        } else {
          await tester.enterText(field('Password'), data['password'] as String);
        }
        await tester.tap(find.text('Connect').last);
        await _until(
          tester,
          () => find.byType(HostTrustSheet).evaluate().isNotEmpty,
        );
        expect(
          find.byType(CredentialSheet),
          findsNothing,
          reason: 'Server trust precedes asking for a credential',
        );
        await tester.tap(find.text('Trust this time'));
        if (ask) {
          await _until(
            tester,
            () => find.byType(CredentialSheet).evaluate().isNotEmpty,
          );
          await tester.enterText(field('Password'), data['password'] as String);
          await tester.pump();
          await tester.tap(find.text('Connect').last);
        }
        await _until(
          tester,
          () =>
              find.byType(TerminalPage).evaluate().isNotEmpty &&
              tester
                      .widget<TerminalPage>(find.byType(TerminalPage))
                      .session
                      .status ==
                  ConnectionStatus.connected,
        );
        expect(find.byType(CredentialSheet), findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
      skip: fixture == null,
    );
  }
}

Future<void> _until(WidgetTester tester, bool Function() condition) async {
  final deadline = DateTime.now().add(const Duration(seconds: 15));
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('Expected connection UI did not appear');
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pumpAndSettle();
}
