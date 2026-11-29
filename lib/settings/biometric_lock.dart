import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:local_auth/local_auth.dart';

enum BiometricResult { authenticated, unavailable, failed }

class BiometricGate {
  BiometricGate({LocalAuthentication? auth})
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;
  Future<BiometricResult>? _inFlight;

  bool get isAuthenticating => _inFlight != null;

  static BiometricGate? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BiometricGateScope>()?.gate;

  Future<BiometricResult> verify(String reason) {
    final active = _inFlight;
    if (active != null) return active;
    final run = _verifyOnce(reason);
    _inFlight = run;
    return run.whenComplete(() {
      if (identical(_inFlight, run)) _inFlight = null;
    });
  }

  Future<BiometricResult> _verifyOnce(String reason) async {
    try {
      if (!await _auth.isDeviceSupported()) return BiometricResult.unavailable;
      final ok = await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
      return ok ? BiometricResult.authenticated : BiometricResult.failed;
    } on LocalAuthException catch (error) {
      return switch (error.code) {
        LocalAuthExceptionCode.noCredentialsSet ||
        LocalAuthExceptionCode.noBiometricsEnrolled ||
        LocalAuthExceptionCode.noBiometricHardware =>
          BiometricResult.unavailable,
        _ => BiometricResult.failed,
      };
    } on PlatformException {
      return BiometricResult.unavailable;
    }
  }
}

class BiometricGateScope extends InheritedWidget {
  const BiometricGateScope({
    super.key,
    required this.gate,
    required super.child,
  });

  final BiometricGate gate;

  @override
  bool updateShouldNotify(BiometricGateScope oldWidget) =>
      !identical(oldWidget.gate, gate);
}
