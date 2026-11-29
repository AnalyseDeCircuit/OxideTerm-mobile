import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth_platform_interface/local_auth_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxideterm_mobile/app.dart';
import 'package:oxideterm_mobile/settings/app_settings.dart';
import 'package:oxideterm_mobile/settings/settings_controls.dart';
import 'package:oxideterm_mobile/workspace/workspace.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _FakeLocalAuth extends LocalAuthPlatform {
  bool supported = true;
  Future<bool> Function(AuthenticationOptions options)? onAuthenticate;
  final List<AuthenticationOptions> calls = [];

  @override
  Future<bool> isDeviceSupported() async => supported;

  @override
  Future<bool> deviceSupportsBiometrics() async => supported;

  @override
  Future<List<BiometricType>> getEnrolledBiometrics() async =>
      supported ? const [BiometricType.face] : const [];

  @override
  Future<bool> authenticate({
    required String localizedReason,
    required Iterable<AuthMessages> authMessages,
    AuthenticationOptions options = const AuthenticationOptions(),
  }) async {
    calls.add(options);
    if (onAuthenticate != null) return onAuthenticate!(options);
    return true;
  }

  @override
  Future<bool> stopAuthentication() async => true;
}

void main() {
  late LocalAuthPlatform originalAuth;
  late _FakeLocalAuth fakeAuth;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    originalAuth = LocalAuthPlatform.instance;
    fakeAuth = _FakeLocalAuth();
    LocalAuthPlatform.instance = fakeAuth;
  });

  tearDown(() {
    LocalAuthPlatform.instance = originalAuth;
  });

  testWidgets(
    'Settings biometric toggle checks device support, authenticates with passcode fallback, and avoids re-lock during prompt',
    (tester) async {
      tester.view.physicalSize = const Size(391, 844);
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

      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();

      final switchFinder = find.byWidgetPredicate(
        (w) => w is CompactSwitch && w.label == 'Biometric lock',
      );
      await tester.ensureVisible(switchFinder);
      await tester.pumpAndSettle();

      // Unavailable device keeps setting off and shows message.
      fakeAuth.supported = false;
      await tester.tap(switchFinder);
      await tester.pumpAndSettle();
      expect(settings.biometricLock, isFalse);
      expect(
        find.text(
          'Biometrics or device passcode is unavailable on this device',
        ),
        findsOneWidget,
      );

      // Cancelled/failed verification keeps setting off.
      fakeAuth.supported = true;
      fakeAuth.onAuthenticate = (_) async => throw const LocalAuthException(
        code: LocalAuthExceptionCode.userCanceled,
      );
      await tester.tap(switchFinder);
      await tester.pumpAndSettle();
      expect(settings.biometricLock, isFalse);

      // Successful verification while system prompt pauses app keeps unlocked and persists.
      final promptCompleter = Completer<bool>();
      fakeAuth.onAuthenticate = (_) => promptCompleter.future;
      await tester.tap(switchFinder);
      await tester.pump();
      for (final state in const [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
      promptCompleter.complete(true);
      await tester.pumpAndSettle();

      expect(settings.biometricLock, isTrue);
      expect(await SharedPreferencesAsync().getBool('biometricLock'), isTrue);
      expect(find.text('OxideTerm is locked'), findsNothing);
      expect(fakeAuth.calls.last.biometricOnly, isFalse);
      expect(fakeAuth.calls.last.stickyAuth, isTrue);

      // Disabling requires verification too.
      fakeAuth.onAuthenticate = (_) async => false;
      await tester.ensureVisible(switchFinder);
      await tester.pumpAndSettle();
      await tester.tap(switchFinder);
      await tester.pumpAndSettle();
      expect(settings.biometricLock, isTrue);

      fakeAuth.onAuthenticate = (_) async => true;
      await tester.tap(switchFinder);
      await tester.pumpAndSettle();
      expect(settings.biometricLock, isFalse);
      expect(await SharedPreferencesAsync().getBool('biometricLock'), isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'App locks on launch and foreground resume when biometric lock is enabled',
    (tester) async {
      tester.view.physicalSize = const Size(391, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.binding.platformDispatcher.localesTestValue = [const Locale('en')];
      addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);

      await tester.runAsync(
        () => SharedPreferencesAsync().setBool('biometricLock', true),
      );
      final settings = (await tester.runAsync(AppSettings.load))!;
      expect(settings.biometricLock, isTrue);
      final workspace = await Workspace.load();
      addTearDown(settings.dispose);
      addTearDown(workspace.dispose);

      fakeAuth.onAuthenticate = (_) async => false;
      await tester.pumpWidget(
        OxideTermApp(settings: settings, workspace: workspace),
      );
      await tester.pumpAndSettle();

      expect(find.text('OxideTerm is locked'), findsOneWidget);
      expect(find.text('Authentication failed'), findsOneWidget);
      expect(find.text('Unlock'), findsOneWidget);

      // Retry unlock succeeds and reveals hosts page.
      fakeAuth.onAuthenticate = (_) async => true;
      await tester.tap(find.text('Unlock'));
      await tester.pumpAndSettle();
      expect(find.text('OxideTerm is locked'), findsNothing);
      expect(find.text('No hosts yet'), findsOneWidget);

      // Backgrounding re-locks; resuming renders the lock screen until authenticated.
      final resumeCompleter = Completer<bool>();
      fakeAuth.onAuthenticate = (_) => resumeCompleter.future;
      for (final state in const [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
      expect(find.text('OxideTerm is locked'), findsOneWidget);

      resumeCompleter.complete(true);
      await tester.pumpAndSettle();
      expect(find.text('OxideTerm is locked'), findsNothing);
      expect(find.text('No hosts yet'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
