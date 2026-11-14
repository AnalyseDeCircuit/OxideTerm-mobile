import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxideterm_mobile/app.dart';
import 'package:oxideterm_mobile/design/page_parts.dart';
import 'package:oxideterm_mobile/settings/app_settings.dart';
import 'package:oxideterm_mobile/workspace/workspace.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  testWidgets('key sheet remains reachable above keyboard and safe areas', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    tester.view.physicalSize = const Size(391, 623);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 20);
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 20);
    tester.binding.platformDispatcher.localesTestValue = [const Locale('en')];
    addTearDown(() {
      tester.view.reset();
      tester.binding.platformDispatcher.clearLocalesTestValue();
    });
    final settings = (await tester.runAsync(AppSettings.load))!;
    final workspace = await Workspace.load();
    addTearDown(settings.dispose);
    addTearDown(workspace.dispose);
    await tester.pumpWidget(
      OxideTermApp(settings: settings, workspace: workspace),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keys'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Import or generate key'));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(SheetFrame)).right, 383);
    expect(tester.getRect(find.byType(SheetFrame)).bottom, 595);
    await tester.tap(find.byType(TextField).first);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    tester.view.padding = const FakeViewPadding(top: 24);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byType(SheetFrame)).bottom,
      lessThanOrEqualTo(315),
    );
    expect(tester.getRect(find.text('Cancel')).bottom, lessThan(323));
    expect(tester.takeException(), isNull);
    tester.view.physicalSize = const Size(740, 360);
    tester.view.viewInsets = const FakeViewPadding(bottom: 160);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byType(SheetFrame)).bottom,
      lessThanOrEqualTo(192),
    );
    expect(tester.getRect(find.text('Cancel')).bottom, lessThan(200));
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(SheetFrame), findsNothing);
    expect(workspace.hosts, isEmpty);
  });
}
