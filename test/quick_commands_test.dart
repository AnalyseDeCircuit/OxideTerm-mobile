import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxideterm_mobile/l10n/generated/app_localizations.dart';
import 'package:oxideterm_mobile/screens/quick_commands.dart';
import 'package:oxideterm_mobile/screens/terminal_page.dart';
import 'package:oxideterm_mobile/settings/app_settings.dart';
import 'package:oxideterm_mobile/terminal/mobile_terminal.dart';
import 'package:oxideterm_mobile/workspace/quick_command.dart';
import 'package:oxideterm_mobile/workspace/workspace.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'page_render_test.dart' show host, passwordHost, terminal;

void main() {
  testWidgets(
    'host-filtered favorites fill a local draft and insert without Enter',
    (tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final settings = (await tester.runAsync(AppSettings.load))!;
      final workspace = await Workspace.load();
      final terminalBytes = <String>[];
      final live = MobileTerminal()
        ..inputEnabled = true
        ..onOutput = terminalBytes.add;
      addTearDown(settings.dispose);
      addTearDown(workspace.dispose);
      addTearDown(live.dispose);
      for (final saved in [host, passwordHost]) {
        await workspace.saveHost(saved);
      }
      await workspace.saveQuickCommand(
        const QuickCommand(id: 'global', name: 'List directory', body: 'ls'),
      );
      await workspace.saveQuickCommand(
        QuickCommand(
          id: 'current',
          name: 'Check location',
          body: 'pwd',
          hostId: host.id,
        ),
      );
      await workspace.saveQuickCommand(
        QuickCommand(
          id: 'other',
          name: 'Other host',
          body: 'whoami',
          hostId: passwordHost.id,
          favorite: true,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          theme: settings.palette.theme,
          home: Builder(
            builder: (context) => TerminalPage(
              session: terminal,
              sessions: [terminal],
              liveTerminal: live,
              palette: settings.palette,
              transparency: .36,
              onBack: () {},
              onQuickCommand: () =>
                  showQuickCommands(context, workspace, settings, target: host),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Terminal actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Quick commands'));
      await tester.pumpAndSettle();
      expect(find.text('Other host'), findsNothing);
      expect(find.text('List directory'), findsOneWidget);
      final favorite = find.byTooltip('Add to favorites').last;
      await tester.tap(favorite);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Favorites'));
      await tester.pumpAndSettle();
      expect(find.text('List directory'), findsNothing);
      await tester.tap(find.text('Check location'));
      await tester.pumpAndSettle();
      final field = find.byType(TextField);
      expect(tester.widget<TextField>(field).controller!.text, 'pwd');
      expect(terminalBytes, isEmpty);
      await tester.enterText(field, 'pwd\nid');
      await tester.pumpAndSettle();
      expect(
        find.text('Enter one line without control characters'),
        findsOneWidget,
      );
      await tester.tap(find.text('Insert'));
      expect(terminalBytes, isEmpty);
      await tester.enterText(field, 'pwd -P');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(terminalBytes, isEmpty);
      await tester.tap(find.text('Insert'));
      await tester.pumpAndSettle();
      expect(terminalBytes, ['pwd -P']);
      expect(find.byType(TextField), findsNothing);
      final restored = await Workspace.load();
      addTearDown(restored.dispose);
      expect(
        restored.quickCommands.map((c) => (c.id, c.hostId, c.favorite, c.body)),
        [
          ('global', null, false, 'ls'),
          ('current', host.id, true, 'pwd'),
          ('other', passwordHost.id, true, 'whoami'),
        ],
      );
      expect(tester.takeException(), isNull);
    },
  );
}
