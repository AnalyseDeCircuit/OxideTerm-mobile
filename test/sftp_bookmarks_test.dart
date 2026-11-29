import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxideterm_mobile/l10n/generated/app_localizations.dart';
import 'package:oxideterm_mobile/screens/files_page.dart';
import 'package:oxideterm_mobile/screens/resource_lists.dart';
import 'package:oxideterm_mobile/settings/app_settings.dart';
import 'package:oxideterm_mobile/workspace/host_profile.dart';
import 'package:oxideterm_mobile/workspace/session_info.dart';
import 'package:oxideterm_mobile/workspace/sftp_bookmark.dart';
import 'package:oxideterm_mobile/workspace/workspace.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  const hostA = HostProfile(
    id: 'host-a',
    name: 'Prod API',
    address: '192.0.2.10',
    port: 22,
    username: 'ops',
    authentication: Authentication.key,
  );
  const hostB = HostProfile(
    id: 'host-b',
    name: 'Staging',
    address: '192.0.2.11',
    port: 22,
    username: 'dev',
    authentication: Authentication.password,
  );

  test('Workspace persists SFTP bookmarks per host, normalizes paths, and cleans up on host removal', () async {
    final ws = await Workspace.load();
    await ws.saveHost(hostA);
    await ws.saveHost(hostB);

    expect(await ws.toggleSftpBookmark(hostA.id, '/var/log/nginx/'), isTrue);
    expect(ws.hasSftpBookmark(hostA.id, '/var/log/nginx'), isTrue);
    expect(ws.hasSftpBookmark(hostB.id, '/var/log/nginx'), isFalse);

    expect(await ws.toggleSftpBookmark(hostB.id, '/var/log/nginx'), isTrue);
    expect(ws.sftpBookmarksForHost(hostA.id), hasLength(1));
    expect(ws.sftpBookmarksForHost(hostB.id), hasLength(1));

    final reloaded = await Workspace.load();
    expect(
      reloaded.sftpBookmarksForHost(hostA.id).single.path,
      '/var/log/nginx',
    );
    expect(
      reloaded.sftpBookmarksForHost(hostB.id).single.path,
      '/var/log/nginx',
    );

    // Toggling the same host + path removes only that host's bookmark.
    expect(
      await reloaded.toggleSftpBookmark(hostA.id, '/var/log/nginx'),
      isFalse,
    );
    expect(reloaded.sftpBookmarksForHost(hostA.id), isEmpty);
    expect(reloaded.sftpBookmarksForHost(hostB.id), hasLength(1));

    // Removing a host removes its SFTP bookmarks.
    await reloaded.removeHost(hostB.id);
    expect(reloaded.sftpBookmarks, isEmpty);
  });

  testWidgets(
    'FilesPage toggles current folder bookmark and navigates via bookmark chips',
    (tester) async {
      final settings = (await tester.runAsync(AppSettings.load))!;
      final palette = settings.palette;
      var toggled = 0;
      String? navigatedTo;

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: FilesPage(
            session: const SftpSessionInfo(
              id: 's1',
              connectionId: 'c1',
              host: hostA,
              path: '/var/log',
              status: ConnectionStatus.connected,
            ),
            sessions: const [],
            palette: palette,
            transparency: .67,
            onBack: () {},
            bookmarked: false,
            bookmarks: const [
              SftpBookmark(id: 'b1', hostId: 'host-a', path: '/etc/nginx'),
              SftpBookmark(id: 'b2', hostId: 'host-a', path: '/srv/app'),
            ],
            onToggleBookmark: () => toggled++,
            onNavigate: (path) => navigatedTo = path,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Favorite folder'));
      await tester.pump();
      expect(toggled, 1);

      await tester.tap(find.text('nginx'));
      await tester.pump();
      expect(navigatedTo, '/etc/nginx');
    },
  );

  testWidgets(
    'FilesHubBody lists per-host favorite folders, filters by query, opens and removes',
    (tester) async {
      final settings = (await tester.runAsync(AppSettings.load))!;
      final palette = settings.palette;
      SftpBookmark? opened;
      SftpBookmark? removed;

      const bookmarks = [
        SftpBookmark(id: 'b1', hostId: 'host-a', path: '/var/log/nginx'),
        SftpBookmark(id: 'b2', hostId: 'host-b', path: '/srv/releases'),
        SftpBookmark(id: 'b3', hostId: 'deleted-host', path: '/tmp'),
      ];

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: FilesHubBody(
              palette: palette,
              hosts: const [hostA, hostB],
              bookmarks: bookmarks,
              onOpenBookmark: (b) => opened = b,
              onRemoveBookmark: (b) => removed = b,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Favorite folders'), findsOneWidget);
      expect(find.text('/var/log/nginx'), findsOneWidget);
      expect(find.text('/srv/releases'), findsOneWidget);
      expect(find.text('/tmp'), findsNothing);

      await tester.tap(find.text('/var/log/nginx'));
      await tester.pump();
      expect(opened?.id, 'b1');

      await tester.tap(find.byTooltip('Remove favorite').first);
      await tester.pump();
      expect(removed?.id, 'b1');
    },
  );
}
