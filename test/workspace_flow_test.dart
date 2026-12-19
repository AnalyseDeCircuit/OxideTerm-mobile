import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxideterm_mobile/app.dart';
import 'package:oxideterm_mobile/design/page_parts.dart';
import 'package:oxideterm_mobile/design/components.dart';
import 'package:oxideterm_mobile/l10n/generated/app_localizations.dart';
import 'package:oxideterm_mobile/screens/host_editor.dart';
import 'package:oxideterm_mobile/settings/app_settings.dart';
import 'package:oxideterm_mobile/settings/settings_controls.dart';
import 'package:oxideterm_mobile/ssh/credentials.dart';
import 'package:oxideterm_mobile/workspace/host_profile.dart';
import 'package:oxideterm_mobile/workspace/workspace.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  testWidgets('connection path saves only the selected host snapshot', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(391, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.binding.platformDispatcher.localesTestValue = [const Locale('en')];
    addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
    final settings = (await tester.runAsync(AppSettings.load))!;
    final workspace = await Workspace.load();
    addTearDown(settings.dispose);
    addTearDown(workspace.dispose);
    const bastion = HostProfile(
      id: 'bastion',
      name: 'Saved bastion',
      address: '192.0.2.11',
      port: 2222,
      username: 'ops',
      authentication: Authentication.password,
      jumpHostId: 'do-not-inherit',
    );
    await workspace.saveHost(bastion);
    final vault = Credentials();
    addTearDown(vault.dispose);
    await vault.savePassword(bastion, 'fixture-credential');
    await tester.pumpWidget(
      OxideTermApp(settings: settings, workspace: workspace),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('New connection'));
    await tester.pumpAndSettle();
    await tester.enterText(editorField('Address'), '192.0.2.19');
    final editor = find.byType(HostEditor);
    final passwordChoice = find.descendant(
      of: editor,
      matching: find.text('Password'),
    );
    await tester.ensureVisible(passwordChoice);
    await tester.pumpAndSettle();
    await tester.tap(passwordChoice);
    await tester.pumpAndSettle();
    final row = find.text('Connection path');
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add from saved hosts'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(SheetFrame),
        matching: find.text('Saved bastion'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save only'));
    await tester.pumpAndSettle();
    await workspace.removeHost(bastion.id);
    final reopened = await Workspace.load();
    addTearDown(reopened.dispose);
    final target = reopened.hosts.single;
    expect(target.jumpHostId, isNull);
    final hop = target.proxyChain.single;
    expect(hop.id, isNot(bastion.id));
    expect(hop.profile.endpoint, 'ops@192.0.2.11:2222');
    expect(hop.sourceHostId, bastion.id);
    expect(resolveJumpPath(target, (_) => null)?.single.id, hop.id);
    expect(await vault.password(hop.profile), isNull);
  });

  for (final remember in [false, true]) {
    testWidgets(
      'saving a host keeps its password ${remember ? 'in secure storage' : 'temporary'}',
      (tester) async {
        tester.view.physicalSize = const Size(391, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        tester.binding.platformDispatcher.localesTestValue = [
          const Locale('en'),
        ];
        addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
        final settings = (await tester.runAsync(AppSettings.load))!;
        final workspace = await Workspace.load();
        addTearDown(settings.dispose);
        addTearDown(workspace.dispose);
        expect(workspace.hosts, isEmpty);
        expect(workspace.groups, isEmpty);
        await tester.pumpWidget(
          OxideTermApp(settings: settings, workspace: workspace),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          remember ? find.byTooltip('New connection') : find.text('Add host'),
        );
        await tester.pumpAndSettle();
        await tester.enterText(editorField('Address'), '192.0.2.9');
        final addressIme = tester.testTextInput.setClientArgs!;
        expect(addressIme['inputType']['name'], 'TextInputType.text');
        expect(addressIme['enableSuggestions'], isTrue);
        expect(addressIme['autocorrect'], isFalse);
        expect(addressIme['enableIMEPersonalizedLearning'], isFalse);
        await tester.enterText(editorField('Port'), '2222');
        await tester.enterText(editorField('User'), 'tester');
        await tester.ensureVisible(find.text('Password'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Password'));
        await tester.pumpAndSettle();
        await tester.enterText(editorField('Password'), 'temporary-secret');
        final passwordIme = tester.testTextInput.setClientArgs!;
        expect(passwordIme['obscureText'], isTrue);
        expect(passwordIme['enableSuggestions'], isFalse);
        expect(passwordIme['enableIMEPersonalizedLearning'], isFalse);
        if (remember) {
          final toggle = find.byWidgetPredicate(
            (w) => w is CompactSwitch && w.label == 'Save password',
          );
          await tester.ensureVisible(toggle);
          await tester.tap(toggle);
        }
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save only'));
        await tester.pumpAndSettle();
        final raw = (await SharedPreferencesAsync().getString('workspace'))!;
        final saved = (jsonDecode(raw) as Map)['hosts'] as List;
        expect(saved.single, {
          'id': workspace.hosts.single.id,
          'name': '192.0.2.9',
          'address': '192.0.2.9',
          'port': 2222,
          'username': 'tester',
          'authentication': 'password',
          'groupId': null,
          'keyId': null,
          'jumpHostId': null,
          'useEmptyPassword': false,
        });
        expect(raw, isNot(contains('temporary-secret')));
        final credentials = Credentials();
        addTearDown(credentials.dispose);
        expect(
          await credentials.password(workspace.hosts.single),
          remember ? 'temporary-secret' : null,
        );
        final restored = await Workspace.load();
        expect(restored.hosts.single.endpoint, 'tester@192.0.2.9:2222');
        restored.dispose();
        expect(find.text('192.0.2.9'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('authentication expands smoothly without losing entered fields', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(391, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.binding.platformDispatcher.localesTestValue = [const Locale('en')];
    addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
    addTearDown(
      tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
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
    await tester.enterText(editorField('Address'), '192.0.2.9');
    await tester.enterText(editorField('Port'), '2222');
    await tester.enterText(editorField('User'), 'tester');
    await tester.pumpAndSettle();
    final group = find.byType(SurfaceGroup).at(1);
    final keyHeight = tester.getSize(group).height;
    await tester.ensureVisible(find.text('Password'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Password'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final during = tester.getSize(group).height;
    await tester.pumpAndSettle();
    final passwordHeight = tester.getSize(group).height;
    expect(during, greaterThan(keyHeight));
    expect(during, lessThan(passwordHeight));
    final values = tester
        .widgetList<EditableText>(find.byType(EditableText))
        .map((field) => field.controller.text);
    expect(values, containsAll(['192.0.2.9', '2222', 'tester']));
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Key').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Key').first);
    await tester.pump();
    expect(tester.getSize(group).height, keyHeight);
    expect(workspace.hosts, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'password entry choice clears discarded secrets and controls the connection',
    (tester) async {
      tester.view.physicalSize = const Size(391, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final settings = (await tester.runAsync(AppSettings.load))!;
      final workspace = await Workspace.load();
      addTearDown(settings.dispose);
      addTearDown(workspace.dispose);
      final navigator = GlobalKey<NavigatorState>();
      final answers = <(String?, bool)>[];
      final connected = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          theme: settings.palette.theme,
          home: const Scaffold(),
        ),
      );
      for (final ask in [true, false]) {
        navigator.currentState!.push<void>(
          MaterialPageRoute(
            builder: (_) => HostEditor(
              workspace: workspace,
              palette: settings.palette,
              onSaveCredentials: (_, secret, remember) async =>
                  answers.add((secret, remember)),
              onConnect: (_, secret, _) => connected.add(secret),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(editorField('Address'), '192.0.2.9');
        await tester.ensureVisible(find.text('Password'));
        await tester.tap(find.text('Password'));
        await tester.pumpAndSettle();
        expect(find.text('In form'), findsOneWidget);
        if (!ask) {
          await tester.tap(find.text('Connect').last);
          await tester.pumpAndSettle();
          expect(connected, ['']);
          expect(
            find.text('Enter a password or choose Ask when connecting.'),
            findsOneWidget,
          );
        }
        await tester.enterText(
          editorField('Password'),
          'discarded-test-secret',
        );
        final toggle = find.byWidgetPredicate(
          (w) => w is CompactSwitch && w.label == 'Save password',
        );
        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.tap(find.text('Ask when connecting'));
        await tester.pumpAndSettle();
        expect(editorField('Password'), findsNothing);
        expect(toggle, findsNothing);
        if (!ask) {
          await tester.tap(find.text('In form'));
          await tester.pumpAndSettle();
          expect(
            tester.widget<TextField>(editorField('Password')).controller!.text,
            '',
          );
          expect(tester.widget<CompactSwitch>(toggle).value, isFalse);
          await tester.enterText(
            editorField('Password'),
            'current-test-secret',
          );
        }
        await tester.tap(find.text('Connect').last);
        await tester.pumpAndSettle();
      }
      expect(connected, ['', 'current-test-secret']);
      expect(answers, [(null, false), ('current-test-secret', false)]);
    },
  );

  testWidgets(
    'retrying a credential storage failure does not duplicate the host',
    (tester) async {
      tester.view.physicalSize = const Size(391, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final settings = (await tester.runAsync(AppSettings.load))!;
      final workspace = await Workspace.load();
      addTearDown(settings.dispose);
      addTearDown(workspace.dispose);
      final navigator = GlobalKey<NavigatorState>();
      var writes = 0;
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          theme: settings.palette.theme,
          home: const Scaffold(),
        ),
      );
      navigator.currentState!.push<void>(
        MaterialPageRoute(
          builder: (_) => HostEditor(
            workspace: workspace,
            palette: settings.palette,
            onSaveCredentials: (_, _, _) async {
              if (++writes == 1) throw StateError('storage unavailable');
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(editorField('Address'), '192.0.2.9');
      await tester.ensureVisible(find.text('Password'));
      await tester.tap(find.text('Password'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save only'));
      await tester.pumpAndSettle();
      final id = workspace.hosts.single.id;
      expect(find.byType(HostEditor), findsOneWidget);
      await tester.tap(find.text('Save only'));
      await tester.pumpAndSettle();
      expect(writes, 2);
      expect(workspace.hosts.map((h) => h.id), [id]);
      expect(find.byType(HostEditor), findsNothing);
    },
  );

  testWidgets('group rename preserves group identity and survives reload', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(391, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.binding.platformDispatcher.localesTestValue = [const Locale('zh')];
    addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
    final settings = (await tester.runAsync(AppSettings.load))!;
    final workspace = await Workspace.load();
    addTearDown(settings.dispose);
    addTearDown(workspace.dispose);
    await tester.pumpWidget(
      OxideTermApp(settings: settings, workspace: workspace),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('分组'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '测试分组');
    await tester.tap(find.text('添加'));
    await tester.pumpAndSettle();
    final id = workspace.groups.single.id;
    await tester.tap(find.text('测试分组'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '改名后的分组');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(workspace.groups.single.id, id);
    final restored = await Workspace.load();
    expect(restored.groups.single.name, '改名后的分组');
    expect(restored.groups.single.id, id);
    restored.dispose();
    await tester.tap(find.byTooltip('删除'));
    await tester.pumpAndSettle();
    expect(workspace.groups, isEmpty);
    expect(tester.takeException(), isNull);
  });
}

Finder editorField(String label) => find.descendant(
  of: find.byWidgetPredicate((w) => w is InlineField && w.label == label),
  matching: find.byType(TextField),
);
