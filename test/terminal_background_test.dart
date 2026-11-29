import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxideterm_mobile/design/terminal_background.dart';
import 'package:oxideterm_mobile/l10n/generated/app_localizations.dart';
import 'package:oxideterm_mobile/screens/terminal_page.dart';
import 'package:oxideterm_mobile/screens/theme_picker.dart';
import 'package:oxideterm_mobile/settings/app_settings.dart';
import 'package:oxideterm_mobile/settings/terminal_background_file.dart';
import 'package:oxideterm_mobile/terminal/mobile_terminal.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:xterm/xterm.dart';

import 'page_render_test.dart' show terminal;

void main() {
  testWidgets(
    'the terminal background stays local, below the text and above the key bar',
    (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final directory = Directory.systemTemp.createTempSync(
        'terminal-background-test',
      );
      addTearDown(() => directory.deleteSync(recursive: true));
      const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(pathProvider, (call) async {
        expect(call.method, 'getApplicationSupportDirectory');
        return directory.path;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(pathProvider, null));

      final settings = (await tester.runAsync(AppSettings.load))!;
      addTearDown(settings.dispose);
      await tester.runAsync(() async {
        final original = File('${directory.path}/original.png');
        final picture = ui.PictureRecorder();
        Canvas(picture).drawColor(const Color(0xffefaf68), BlendMode.src);
        final drawing = picture.endRecording();
        final image = await drawing.toImage(2560, 800);
        final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
        image.dispose();
        drawing.dispose();
        await original.writeAsBytes(png.buffer.asUint8List());

        await settings.setTerminalBackground(XFile(original.path));
        final saved = settings.terminalBackground!;
        expect(saved.path, isNot(original.path));
        expect(saved.parent.path, '${directory.path}/terminal-background');
        final buffer = await ui.ImmutableBuffer.fromFilePath(saved.path);
        final descriptor = await ui.ImageDescriptor.encoded(buffer);
        expect((descriptor.width, descriptor.height), (2048, 640));
        descriptor.dispose();
        buffer.dispose();

        final corrupt = File('${directory.path}/corrupt.png');
        await corrupt.writeAsBytes([
          0x89,
          0x50,
          0x4e,
          0x47,
          0x0d,
          0x0a,
          0x1a,
          0x0a,
          1,
          2,
          3,
          4,
        ]);
        await expectLater(
          settings.setTerminalBackground(XFile(corrupt.path)),
          throwsA(TerminalBackgroundError.invalidImage),
        );
        expect(settings.terminalBackground!.path, saved.path);
        expect(await saved.exists(), isTrue);
      });

      Widget app(Widget child) => MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        theme: settings.palette.theme,
        home: child,
      );
      final previewImage = find.descendant(
        of: find.byType(TerminalBackground),
        matching: find.byType(Image),
      );
      final previewBoundary = GlobalKey();
      final placeholder = GlobalKey();
      await tester.pumpWidget(app(SizedBox(key: placeholder)));
      await tester.runAsync(
        () => precacheImage(
          FileImage(settings.terminalBackground!),
          tester.element(find.byKey(placeholder)),
        ),
      );
      await tester.pumpWidget(
        app(
          Scaffold(
            body: RepaintBoundary(
              key: previewBoundary,
              child: ThemePicker(settings: settings, onSelected: (_) {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(previewImage, findsOneWidget);
      Future<int> backgroundRed() async {
        final scope = find.byKey(previewBoundary);
        final point =
            tester.getRect(previewImage).bottomRight -
            tester.getTopLeft(scope) -
            const Offset(8, 12);
        final boundary = tester.renderObject<RenderRepaintBoundary>(scope);
        return (await tester.runAsync(() async {
          final image = await boundary.toImage();
          try {
            final pixels = (await image.toByteData())!;
            return pixels.getUint8(
              4 * (image.width * point.dy.floor() + point.dx.floor()),
            );
          } finally {
            image.dispose();
          }
        }))!;
      }

      final initialRed = await backgroundRed();
      expect(initialRed, greaterThan(35));
      await tester.runAsync(() async {
        final track = tester.getRect(find.byType(Slider));
        await tester.tapAt(Offset(track.left + 40, track.center.dy));
        for (
          var i = 0;
          i < 30 && settings.terminalBackgroundStrength == .6;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();
      expect(await backgroundRed(), lessThan(initialRed - 10));
      await tester.tap(find.text('Hosts'));
      await tester.pumpAndSettle();
      expect(previewImage, findsNothing);
      final sftpPreview = find.text('SFTP');
      await tester.ensureVisible(sftpPreview);
      await tester.pumpAndSettle();
      await tester.tap(sftpPreview);
      await tester.pumpAndSettle();
      expect(find.text('config.yaml'), findsOneWidget);
      expect(previewImage, findsNothing);

      final reloaded = (await tester.runAsync(AppSettings.load))!;
      addTearDown(reloaded.dispose);
      expect(
        reloaded.terminalBackground!.path,
        settings.terminalBackground!.path,
      );
      expect(
        reloaded.terminalBackgroundStrength,
        settings.terminalBackgroundStrength,
      );
      final live = MobileTerminal()..write('Terminal wallpaper test');
      addTearDown(live.dispose);
      await tester.pumpWidget(
        app(
          TerminalPage(
            session: terminal,
            sessions: const [terminal],
            liveTerminal: live,
            background: reloaded.terminalBackground,
            backgroundStrength: reloaded.terminalBackgroundStrength,
            palette: settings.palette,
            transparency: .36,
            onBack: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final terminalView = find.byType(TerminalView);
      expect(tester.widget<TerminalView>(terminalView).backgroundOpacity, 0);
      expect(tester.getRect(previewImage), tester.getRect(terminalView));
      expect(
        tester.getRect(previewImage).bottom,
        lessThan(tester.getRect(find.text('Esc')).top),
      );

      await tester.pumpWidget(
        app(
          Scaffold(
            body: ThemePicker(settings: settings, onSelected: (_) {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final saved = settings.terminalBackground!;
      final restoreButton = find.text('Restore solid color');
      await tester.ensureVisible(restoreButton);
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(restoreButton);
        for (var i = 0; i < 30 && await saved.exists(); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();
      expect(previewImage, findsNothing);
      expect(saved.existsSync(), isFalse);
      expect(File('${directory.path}/original.png').existsSync(), isTrue);
      final cleared = (await tester.runAsync(AppSettings.load))!;
      addTearDown(cleared.dispose);
      expect(cleared.terminalBackground, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'background fit modes and focal point persist and update TerminalBackground rendering',
    (tester) async {
      tester.view.physicalSize = const Size(400, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final directory = Directory.systemTemp.createTempSync('oxide-bg-fit-');
      addTearDown(() => directory.deleteSync(recursive: true));
      const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        pathProvider,
        (call) async => directory.path,
      );
      addTearDown(() => messenger.setMockMethodCallHandler(pathProvider, null));
      final settings = (await tester.runAsync(AppSettings.load))!;
      addTearDown(settings.dispose);

      await tester.runAsync(() async {
        final source = File('${directory.path}/photo.png');
        final picture = ui.PictureRecorder();
        Canvas(picture).drawColor(const Color(0xff5b8def), BlendMode.src);
        final drawing = picture.endRecording();
        final image = await drawing.toImage(640, 360);
        final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
        image.dispose();
        drawing.dispose();
        await source.writeAsBytes(png.buffer.asUint8List());
        await settings.setTerminalBackground(XFile(source.path));
      });

      Widget app(Widget child) => MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        theme: settings.palette.theme,
        home: child,
      );

      await tester.pumpWidget(
        app(
          Scaffold(
            body: ThemePicker(settings: settings, onSelected: (_) {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final bgImage = find.descendant(
        of: find.byType(TerminalBackground),
        matching: find.byType(Image),
      );
      expect(tester.widget<Image>(bgImage).fit, BoxFit.cover);
      expect(tester.widget<Image>(bgImage).repeat, ImageRepeat.noRepeat);
      expect(tester.widget<Image>(bgImage).alignment, Alignment.center);

      // Tap focal point picker near top-left corner.
      final picker = find.byKey(const ValueKey('background-focal-picker'));
      final rect = tester.getRect(picker);
      await tester.runAsync(() async {
        await tester.tapAt(
          Offset(rect.left + rect.width * 0.2, rect.top + rect.height * 0.25),
        );
        for (
          var i = 0;
          i < 30 && (settings.terminalBackgroundAlignX - 0.5).abs() < 0.01;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();
      expect(settings.terminalBackgroundAlignX, closeTo(0.2, 0.05));
      expect(settings.terminalBackgroundAlignY, closeTo(0.25, 0.05));
      expect(
        tester.widget<Image>(bgImage).alignment,
        settings.terminalBackgroundAlignment,
      );

      // Switch fit to Tile and verify BoxFit.none + ImageRepeat.repeat.
      await tester.runAsync(() async {
        await tester.tap(find.text('Tile'));
        for (
          var i = 0;
          i < 30 &&
              settings.terminalBackgroundFit != TerminalBackgroundFit.tile;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();
      expect(settings.terminalBackgroundFit, TerminalBackgroundFit.tile);
      expect(tester.widget<Image>(bgImage).fit, BoxFit.none);
      expect(tester.widget<Image>(bgImage).repeat, ImageRepeat.repeat);

      // Reload settings and confirm fit + alignment persisted.
      final reloaded = (await tester.runAsync(AppSettings.load))!;
      addTearDown(reloaded.dispose);
      expect(reloaded.terminalBackgroundFit, TerminalBackgroundFit.tile);
      expect(reloaded.terminalBackgroundAlignX, closeTo(0.2, 0.05));
      expect(reloaded.terminalBackgroundAlignY, closeTo(0.25, 0.05));

      // Reset focal point to center.
      await tester.runAsync(() async {
        await tester.tap(find.text('Center'));
        for (
          var i = 0;
          i < 30 && (settings.terminalBackgroundAlignX - 0.5).abs() > 0.01;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();
      expect(settings.terminalBackgroundAlignment, Alignment.center);

      // Switch to Stretch (fill) and confirm focal picker hides.
      await tester.runAsync(() async {
        await tester.tap(find.text('Stretch'));
        for (
          var i = 0;
          i < 30 &&
              settings.terminalBackgroundFit != TerminalBackgroundFit.fill;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();
      expect(tester.widget<Image>(bgImage).fit, BoxFit.fill);
      expect(picker, findsNothing);
    },
  );
}
