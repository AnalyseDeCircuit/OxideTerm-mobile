import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxideterm_mobile/app.dart';
import 'package:oxideterm_mobile/design/page_parts.dart';
import 'package:oxideterm_mobile/design/components.dart';
import 'package:oxideterm_mobile/settings/app_settings.dart';
import 'package:oxideterm_mobile/workspace/workspace.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  testWidgets('saving a host excludes the temporary login password', (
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
    expect(workspace.hosts, isEmpty);
    expect(workspace.groups, isEmpty);
    await tester.pumpWidget(
      OxideTermApp(settings: settings, workspace: workspace),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('New connection'));
    await tester.pumpAndSettle();
    await tester.enterText(editorField('Address'), '192.0.2.9');
    await tester.enterText(editorField('Port'), '2222');
    await tester.enterText(editorField('User'), 'tester');
    await tester.ensureVisible(find.text('Password'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Password'));
    await tester.pumpAndSettle();
    await tester.enterText(editorField('Password'), 'temporary-secret');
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
    final restored = await Workspace.load();
    expect(restored.hosts.single.endpoint, 'tester@192.0.2.9:2222');
    restored.dispose();
    expect(find.text('192.0.2.9'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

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
