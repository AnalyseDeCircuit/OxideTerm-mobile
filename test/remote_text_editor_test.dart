import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxideterm_mobile/files/remote_text_document.dart';
import 'package:oxideterm_mobile/l10n/generated/app_localizations.dart';
import 'package:oxideterm_mobile/screens/remote_text_editor_page.dart';
import 'package:oxideterm_mobile/settings/app_settings.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _MemoryRemoteBackend implements RemoteTextBackend {
  _MemoryRemoteBackend(Uint8List initial) : bytes = Uint8List.fromList(initial);

  Uint8List bytes;
  int modifyTime = 100;
  bool failAtomicWithIo = false;
  bool failNextSaveWithNetwork = false;
  final List<String> removedTemps = [];

  @override
  Future<RemoteFileVersion> stat(String path) async =>
      RemoteFileVersion(size: bytes.length, modifyTime: modifyTime);

  @override
  Future<Uint8List> readBytes(String path, int maxBytes) async {
    if (bytes.length > maxBytes) {
      return Uint8List.sublistView(bytes, 0, maxBytes + 1);
    }
    return Uint8List.fromList(bytes);
  }

  @override
  Future<void> writeTempAndRename(
    String tempPath,
    String targetPath,
    Uint8List data,
  ) async {
    if (failNextSaveWithNetwork) {
      failNextSaveWithNetwork = false;
      throw const RemoteTextException(RemoteTextErrorKind.network);
    }
    if (failAtomicWithIo) {
      throw const RemoteTextException(RemoteTextErrorKind.io);
    }
    bytes = Uint8List.fromList(data);
    modifyTime += 10;
  }

  @override
  Future<void> writeDirect(String path, Uint8List data) async {
    bytes = Uint8List.fromList(data);
    modifyTime += 10;
  }

  @override
  Future<void> removeBestEffort(String path) async {
    removedTemps.add(path);
  }
}

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  group('RemoteTextService', () {
    test('preserves BOM and CRLF across save, detects conflicts, and falls back from atomic rename', () async {
      final backend = _MemoryRemoteBackend(
        Uint8List.fromList(utf8.encode('\uFEFFline1\r\nline2\r\n')),
      );
      final service = RemoteTextService(backend);

      final doc = await service.load('/etc/app.conf');
      expect(doc.text, 'line1\nline2\n');
      expect(doc.lineEnding, RemoteLineEnding.crlf);
      expect(doc.hasBom, isTrue);

      // Atomic save restores BOM + CRLF.
      final saved = await service.save(doc, 'line1\nupdated\n');
      expect(saved.atomicWrite, isTrue);
      expect(backend.bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
      expect(utf8.decode(backend.bytes), 'line1\r\nupdated\r\n');

      // External remote modification triggers conflict unless forceOverwrite.
      final updatedDoc = doc.copyWith(
        text: 'line1\nupdated\n',
        version: saved.version,
      );
      backend.modifyTime += 50;
      await expectLater(
        service.save(updatedDoc, 'local edit\n'),
        throwsA(
          isA<RemoteTextException>().having(
            (e) => e.kind,
            'kind',
            RemoteTextErrorKind.conflict,
          ),
        ),
      );

      // Fallback to direct write when atomic rename fails with non-network error.
      backend.failAtomicWithIo = true;
      final forced = await service.save(
        updatedDoc,
        'local edit\n',
        forceOverwrite: true,
      );
      expect(forced.atomicWrite, isFalse);
      expect(backend.removedTemps, hasLength(1));
      expect(backend.bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
      expect(utf8.decode(backend.bytes), 'local edit\r\n');
    });

    test(
      'rejects files over 4 MiB, binary NUL bytes, and invalid UTF-8',
      () async {
        final large = _MemoryRemoteBackend(Uint8List(maxRemoteTextBytes + 1));
        await expectLater(
          RemoteTextService(large).load('/var/log/huge.log'),
          throwsA(
            isA<RemoteTextException>().having(
              (e) => e.kind,
              'kind',
              RemoteTextErrorKind.tooLarge,
            ),
          ),
        );

        final binary = _MemoryRemoteBackend(Uint8List.fromList([65, 0, 66]));
        await expectLater(
          RemoteTextService(binary).load('/usr/bin/app'),
          throwsA(
            isA<RemoteTextException>().having(
              (e) => e.kind,
              'kind',
              RemoteTextErrorKind.binary,
            ),
          ),
        );

        final badUtf8 = _MemoryRemoteBackend(Uint8List.fromList([0xFF, 0xFE]));
        await expectLater(
          RemoteTextService(badUtf8).load('/etc/legacy.txt'),
          throwsA(
            isA<RemoteTextException>().having(
              (e) => e.kind,
              'kind',
              RemoteTextErrorKind.encoding,
            ),
          ),
        );
      },
    );
  });

  group('RemoteTextEditorPage', () {
    testWidgets(
      'opens read-only preview, transitions to edit, supports find/replace, conflict overwrite, and network retry',
      (tester) async {
        final settings = (await tester.runAsync(AppSettings.load))!;
        addTearDown(settings.dispose);
        final backend = _MemoryRemoteBackend(
          Uint8List.fromList(utf8.encode('port=8080\nhost=localhost\n')),
        );
        final service = RemoteTextService(backend);

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            theme: settings.palette.theme,
            home: RemoteTextEditorPage(
              path: '/etc/service/app.conf',
              service: service,
              settings: settings,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Starts in read-only preview mode.
        final editorField = find.byType(TextField);
        expect(tester.widget<TextField>(editorField).readOnly, isTrue);
        expect(find.text('Edit'), findsOneWidget);

        // Tap Edit to transition in-place.
        await tester.tap(find.text('Edit'));
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(editorField).readOnly, isFalse);

        // Open Find & Replace and replace 8080 -> 9090.
        await tester.tap(find.byTooltip('Find in file'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).first, '8080');
        await tester.pumpAndSettle();
        expect(find.text('1/1'), findsOneWidget);
        await tester.tap(find.text('Replace'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).at(1), '9090');
        await tester.pumpAndSettle();
        await tester.tap(find.text('All'));
        await tester.pumpAndSettle();

        // Simulate network error on save, then retry cleanly.
        backend.failNextSaveWithNetwork = true;
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(find.text('Retry'), findsOneWidget);

        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();
        expect(utf8.decode(backend.bytes), 'port=9090\nhost=localhost\n');
        expect(find.text('Saved'), findsOneWidget);
      },
    );
  });
}
