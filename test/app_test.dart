import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxideterm_mobile/app.dart';
import 'package:oxideterm_mobile/workspace/workspace.dart';
import 'package:oxideterm_mobile/settings/app_settings.dart';
import 'package:oxideterm_mobile/screens/theme_picker.dart';
import 'package:oxideterm_mobile/screens/resource_lists.dart';
import 'package:oxideterm_mobile/screens/connection_sheets.dart';
import 'package:oxideterm_mobile/design/components.dart';
import 'package:oxideterm_mobile/design/page_parts.dart';
import 'package:oxideterm_mobile/settings/settings_controls.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xterm/xterm.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  testWidgets(
    'cursor shape and blinking can be chosen independently and persist',
    (tester) async {
      tester.view.physicalSize = const Size(391, 800);
      tester.view.devicePixelRatio = 1;
      tester.binding.platformDispatcher.localesTestValue = [const Locale('en')];
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
      final settings = (await tester.runAsync(AppSettings.load))!;
      final workspace = await Workspace.load();
      addTearDown(settings.dispose);
      addTearDown(workspace.dispose);
      await tester.pumpWidget(
        OxideTermApp(settings: settings, workspace: workspace),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      for (final choice in [
        (TerminalCursorType.underline, 'Underline'),
        (TerminalCursorType.verticalBar, 'Bar'),
        (TerminalCursorType.block, 'Block'),
      ]) {
        await tester.ensureVisible(find.text('Cursor style'));
        await tester.tap(find.text('Cursor style'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(choice.$2).last);
        await tester.pumpAndSettle();
        expect(settings.cursorType, choice.$1);
        expect(settings.cursorBlink, isFalse);
        final restored = (await tester.runAsync(AppSettings.load))!;
        expect(restored.cursorType, choice.$1);
        restored.dispose();
      }
      final blink = find.byWidgetPredicate(
        (w) => w is CompactSwitch && w.label == 'Blinking cursor',
      );
      await tester.ensureVisible(blink);
      await tester.tap(blink);
      await tester.pumpAndSettle();
      expect(settings.cursorBlink, isTrue);
      final restored = (await tester.runAsync(AppSettings.load))!;
      addTearDown(restored.dispose);
      expect(restored.cursorBlink, isTrue);
      expect(restored.cursorType, TerminalCursorType.block);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('tab transitions animate and respect reduced motion', (
    tester,
  ) async {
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
    await tester.tap(find.text('Files'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final entering = find.ancestor(
      of: find.text('Host list'),
      matching: find.byType(FadeTransition),
    );
    expect(entering, findsWidgets);
    final opacity = tester
        .widgetList<FadeTransition>(entering)
        .fold<double>(1, (value, fade) => value * fade.opacity.value);
    expect(opacity, 0, reason: 'The old page leaves before new text appears');
    List<double> opacities(Finder content) => content.evaluate().map((element) {
      var opacity = 1.0;
      element.visitAncestorElements((ancestor) {
        final widget = ancestor.widget;
        if (widget is FadeTransition) opacity *= widget.opacity.value;
        return true;
      });
      return opacity;
    }).toList();
    expect(opacities(find.byType(HostsBody)).where((v) => v > 0), hasLength(1));
    await tester.pump(const Duration(milliseconds: 80));
    expect(opacities(find.byType(HostsBody)), everyElement(0.0));
    expect(opacities(find.text('Host list')).where((v) => v > 0), hasLength(1));
    // Another tap during the transition must select the new destination.
    await tester.tap(find.text('Keys'));
    await tester.pumpAndSettle();
    expect(find.text('No private keys yet'), findsOneWidget);
    expect(find.text('Host list'), findsNothing);
    final pill = find.byType(AnimatedPositionedDirectional);
    final track = find.ancestor(of: pill, matching: find.byType(Stack)).first;
    Rect pillRect() => tester.getRect(pill).shift(-tester.getTopLeft(track));
    final before = pillRect();
    await tester.tap(find.text('Settings'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final moving = pillRect();
    await tester.pumpAndSettle();
    final after = pillRect();
    expect(moving.left, greaterThan(before.left));
    expect(moving.left, lessThan(after.left));
    expect(moving.width, greaterThan(before.width));
    expect(moving.width, lessThan(after.width));
    expect(
      tester.getRect(pill).center.dx,
      closeTo(tester.getRect(find.byTooltip('Settings')).center.dx, .01),
    );
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hosts'));
    await tester.pump();
    expect(find.text('No hosts yet'), findsOneWidget);
    expect(find.text('No private keys yet'), findsNothing);
    expect(
      tester.getRect(pill).center.dx,
      closeTo(tester.getRect(find.byTooltip('Hosts')).center.dx, .01),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'settings subpages slide on iOS, support swipe back and reduced motion',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.physicalSize = const Size(391, 800);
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
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      for (final item in [
        ('Terminal font', 'font'),
        ('Appearance', 'theme'),
        ('Language', 'language'),
      ]) {
        await tester.ensureVisible(find.text(item.$1));
        await tester.pump();
        await tester.tap(find.text(item.$1));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));
        final header = find.byType(PageHeader);
        expect(tester.getTopLeft(header).dx, greaterThan(0));
        expect(
          ModalRoute.of(tester.element(header))!.settings.name,
          '/settings/${item.$2}',
        );
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(header).dx, closeTo(0, .01));
        await tester.dragFrom(const Offset(1, 200), const Offset(330, 0));
        await tester.pumpAndSettle();
        expect(header, findsNothing);
      }
      tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Terminal font'));
      await tester.pump();
      await tester.tap(find.text('Terminal font'));
      await tester.pump();
      expect(tester.getTopLeft(find.byType(PageHeader)).dx, closeTo(0, .01));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('decimal settings stay fully visible beside their units', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(391, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.binding.platformDispatcher.localesTestValue = [const Locale('en')];
    addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
    await tester.runAsync(
      () =>
          (FontLoader('JetBrains Mono')..addFont(
                rootBundle.load(
                  'assets/fonts/JetBrainsMono/JetBrainsMonoNerdFontMono-Regular.ttf',
                ),
              ))
              .load(),
    );
    final settings = (await tester.runAsync(AppSettings.load))!;
    final workspace = await Workspace.load();
    addTearDown(settings.dispose);
    addTearDown(workspace.dispose);
    await settings.setTransparency(.6741);
    await settings.setFontSize(31.875);
    await tester.pumpWidget(
      OxideTermApp(settings: settings, workspace: workspace),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    for (final field in tester.widgetList<NumericSettingInput>(
      find.byType(NumericSettingInput),
    )) {
      final input = find.descendant(
        of: find.byWidget(field),
        matching: find.byType(EditableText),
      );
      final editable = tester.renderObject<RenderEditable>(
        find
            .descendant(
              of: input,
              matching: find.byElementPredicate(
                (element) => element.renderObject is RenderEditable,
              ),
            )
            .first,
      );
      expect(editable.maxScrollExtent, 0, reason: field.label);
      expect(tester.getSize(find.byWidget(field)).height, 32);
    }
    expect(
      tester.getRect(find.byType(NumericSettingInput).last).right,
      closeTo(359, .01),
    );
    expect(tester.takeException(), isNull);
    await tester.runAsync(
      () =>
          (FontLoader('MesloLGM NF')..addFont(
                rootBundle.load(
                  'assets/fonts/Meslo/MesloLGMNerdFontMono-Regular.ttf',
                ),
              ))
              .load(),
    );
    await settings.setFont('MesloLGM NF');
    await tester.pumpAndSettle();
    for (final editable in tester.widgetList<EditableText>(
      find.byType(EditableText),
    )) {
      expect(editable.style.fontFamily, 'MesloLGM NF');
    }
    tester.view.physicalSize = const Size(320, 720);
    tester.binding.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(
      tester.binding.platformDispatcher.clearTextScaleFactorTestValue,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('host and file quick connections share the header position', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(391, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.binding.platformDispatcher.localesTestValue = [const Locale('en')];
    addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
    final settings = (await tester.runAsync(AppSettings.load))!;
    final workspace = await Workspace.load();
    addTearDown(settings.dispose);
    addTearDown(workspace.dispose);
    await tester.pumpWidget(
      OxideTermApp(settings: settings, workspace: workspace),
    );
    await tester.pumpAndSettle();
    final hostButton = find.byTooltip('Quick SSH connection');
    final position = tester.getCenter(hostButton);
    expect(position.dy, lessThan(44));
    await tester.tap(hostButton);
    await tester.pumpAndSettle();
    expect(
      tester.widget<QuickConnectSheet>(find.byType(QuickConnectSheet)).sftp,
      isFalse,
    );
    for (final mode in ['Password', 'Key', 'Keyboard interactive']) {
      expect(find.text(mode).hitTestable(), findsOneWidget);
    }
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Files'));
    await tester.pumpAndSettle();
    final fileButton = find.byTooltip('Quick SFTP connection');
    expect(fileButton, findsOneWidget);
    expect(tester.getCenter(fileButton), position);
    await tester.tap(fileButton);
    await tester.pumpAndSettle();
    expect(
      tester.widget<QuickConnectSheet>(find.byType(QuickConnectSheet)).sftp,
      isTrue,
    );
    for (final mode in ['Password', 'Key', 'Keyboard interactive']) {
      expect(find.text(mode).hitTestable(), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings geometry matches the approved 391px viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(391, 623);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.binding.platformDispatcher.localesTestValue = [const Locale('zh')];
    addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
    final settings = (await tester.runAsync(AppSettings.load))!;
    final workspace = await Workspace.load();
    addTearDown(workspace.dispose);
    addTearDown(settings.dispose);
    await tester.pumpWidget(
      OxideTermApp(settings: settings, workspace: workspace),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    final groups = find.byType(SurfaceGroup);
    expect(tester.getRect(groups.at(0)), const Rect.fromLTWH(16, 52, 359, 312));
    expect(
      tester.getRect(groups.at(1)),
      const Rect.fromLTWH(16, 380, 359, 264),
    );
    expect(tester.widget<Text>(find.text('外观主题')).style!.fontSize, 14.5);
    for (final row in tester.widgetList<SettingsRow>(
      find.byType(SettingsRow),
    )) {
      expect(
        tester.getRect(find.byWidget(row.trailing)).right,
        closeTo(359, .01),
        reason: row.title,
      );
      expect(tester.getRect(find.text(row.title)).left, 32, reason: row.title);
    }
    expect(
      tester.getRect(find.byType(NumericSettingInput).last).right,
      closeTo(359, .01),
    );
    expect(tester.getSize(find.byType(NumericSettingInput).first).height, 32);
    expect(tester.getSize(find.byType(GlassSurface).first).height, 44);
    expect(
      tester.getSize(find.byType(GlassSurface).first).width,
      closeTo(265, .5),
    );
  });

  testWidgets(
    'language selection translates the UI and survives settings reload',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.binding.platformDispatcher.localesTestValue = [const Locale('en')];
      addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
      final settings = (await tester.runAsync(AppSettings.load))!;
      final workspace = await Workspace.load();
      addTearDown(workspace.dispose);
      addTearDown(settings.dispose);
      await tester.pumpWidget(
        OxideTermApp(settings: settings, workspace: workspace),
      );
      await tester.pumpAndSettle();
      expect(find.text('No hosts yet'), findsOneWidget);
      expect(find.text('prod-api-01'), findsNothing);
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Increase font size'));
      await tester.pumpAndSettle();
      expect(await SharedPreferencesAsync().getDouble('terminalFontSize'), 14);
      await tester.tap(find.text('Language'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('简体中文'));
      await tester.pumpAndSettle();
      expect(find.text('跟随系统'), findsOneWidget);
      expect(find.text('语言'), findsOneWidget);
      expect(await SharedPreferencesAsync().getString('language'), 'zh');
      final restored = (await tester.runAsync(AppSettings.load))!;
      expect(restored.locale, const Locale('zh'));
      restored.dispose();
      await tester.tap(find.text('日本語'));
      await tester.pumpAndSettle();
      expect(find.text('言語'), findsOneWidget);
      expect(await SharedPreferencesAsync().getString('language'), 'ja');
      final restoredJa = (await tester.runAsync(AppSettings.load))!;
      expect(restoredJa.locale, const Locale('ja'));
      restoredJa.dispose();
      await tester.tap(find.text('한국어'));
      await tester.pumpAndSettle();
      expect(find.text('언어'), findsOneWidget);
      expect(await SharedPreferencesAsync().getString('language'), 'ko');
      final restoredKo = (await tester.runAsync(AppSettings.load))!;
      expect(restoredKo.locale, const Locale('ko'));
      restoredKo.dispose();
      await tester.tap(find.text('繁體中文'));
      await tester.pumpAndSettle();
      expect(find.text('語言'), findsOneWidget);
      expect(await SharedPreferencesAsync().getString('language'), 'zh_Hant');
      final restoredHant = (await tester.runAsync(AppSettings.load))!;
      expect(
        restoredHant.locale,
        const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
      );
      restoredHant.dispose();
      await tester.tap(find.text('Français'));
      await tester.pumpAndSettle();
      expect(find.text('Langue'), findsOneWidget);
      expect(await SharedPreferencesAsync().getString('language'), 'fr');
      final restoredFr = (await tester.runAsync(AppSettings.load))!;
      expect(restoredFr.locale, const Locale('fr'));
      restoredFr.dispose();
      await tester.tap(find.text('Deutsch'));
      await tester.pumpAndSettle();
      expect(find.text('Sprache'), findsOneWidget);
      expect(await SharedPreferencesAsync().getString('language'), 'de');
      final restoredDe = (await tester.runAsync(AppSettings.load))!;
      expect(restoredDe.locale, const Locale('de'));
      restoredDe.dispose();
      await tester.tap(find.text('Italiano'));
      await tester.pumpAndSettle();
      expect(find.text('Lingua'), findsOneWidget);
      expect(await SharedPreferencesAsync().getString('language'), 'it');
      final restoredIt = (await tester.runAsync(AppSettings.load))!;
      expect(restoredIt.locale, const Locale('it'));
      restoredIt.dispose();
      await tester.tap(find.text('Español'));
      await tester.pumpAndSettle();
      expect(find.text('Idioma'), findsOneWidget);
      expect(await SharedPreferencesAsync().getString('language'), 'es');
      final restoredEs = (await tester.runAsync(AppSettings.load))!;
      expect(restoredEs.locale, const Locale('es'));
      restoredEs.dispose();
      await tester.tap(find.text('Português (Brasil)'));
      await tester.pumpAndSettle();
      expect(find.text('Idioma'), findsOneWidget);
      expect(await SharedPreferencesAsync().getString('language'), 'pt_BR');
      final restoredPtBr = (await tester.runAsync(AppSettings.load))!;
      expect(restoredPtBr.locale, const Locale('pt', 'BR'));
      restoredPtBr.dispose();
      await tester.tap(find.text('Tiếng Việt'));
      await tester.pumpAndSettle();
      expect(find.text('Ngôn ngữ'), findsOneWidget);
      expect(await SharedPreferencesAsync().getString('language'), 'vi');
      final restoredVi = (await tester.runAsync(AppSettings.load))!;
      expect(restoredVi.locale, const Locale('vi'));
      restoredVi.dispose();
      await tester.tap(find.text('Mặc định hệ thống'));
      await tester.pumpAndSettle();
      expect(find.text('System default'), findsOneWidget);
      expect(await SharedPreferencesAsync().getString('language'), isNull);
      tester.binding.platformDispatcher.localesTestValue = [
        const Locale('zh', 'CN'),
      ];
      await tester.pumpAndSettle();
      expect(find.text('跟随系统'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'theme selection persists and all four tabs work at narrow large-text size',
    (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.binding.platformDispatcher.textScaleFactorTestValue = 1.6;
      tester.binding.platformDispatcher.localesTestValue = [const Locale('en')];
      addTearDown(
        tester.binding.platformDispatcher.clearTextScaleFactorTestValue,
      );
      addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
      final settings = (await tester.runAsync(AppSettings.load))!;
      final workspace = await Workspace.load();
      addTearDown(workspace.dispose);
      addTearDown(settings.dispose);
      await tester.pumpWidget(
        OxideTermApp(settings: settings, workspace: workspace),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Files'));
      await tester.pumpAndSettle();
      expect(find.text('Host list'), findsOneWidget);
      await tester.tap(find.text('Keys'));
      await tester.pumpAndSettle();
      expect(find.text('No private keys yet'), findsOneWidget);
      await tester.ensureVisible(find.text('Known hosts (0)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Known hosts (0)'));
      await tester.pumpAndSettle();
      expect(find.text('No saved host keys'), findsOneWidget);
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Appearance'));
      await tester.pumpAndSettle();
      expect(settings.palettes.length, 33);
      final previewHosts = find.descendant(
        of: find.byType(ThemePicker),
        matching: find.text('Hosts'),
      );
      await Scrollable.ensureVisible(
        tester.element(previewHosts),
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
      await tester.pumpAndSettle();
      await tester.tap(previewHosts);
      await tester.pumpAndSettle();
      expect(find.text('backup.example'), findsOneWidget);
      final unchanged = await Workspace.load();
      expect(unchanged.hosts, isEmpty);
      expect(unchanged.groups, isEmpty);
      unchanged.dispose();
      final themeList = find
          .descendant(
            of: find.byType(ThemePicker),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Oxide'),
        120,
        scrollable: themeList,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Oxide').last);
      await tester.pumpAndSettle();
      expect(settings.palette.id, 'oxide');
      expect(await SharedPreferencesAsync().getString('theme'), 'oxide');
      expect(tester.takeException(), isNull);
    },
  );
}
