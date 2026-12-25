import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Platform bridge for the Android foreground keep-alive notification service.
abstract class KeepAliveBridge {
  Future<void> update({required String title, required String body});
  Future<void> stop();
  Future<void> requestNotificationPermission();
}

class MethodChannelKeepAliveBridge implements KeepAliveBridge {
  const MethodChannelKeepAliveBridge();

  static const _channel = MethodChannel(
    'com.oxideterm.oxidetermMobile/keep_alive',
  );

  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<void> update({required String title, required String body}) async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('update', {
        'title': title,
        'body': body,
      });
    } on PlatformException {
      // Ignore when the platform rejects background start.
    } on MissingPluginException {
      // No-op in headless widget tests.
    }
  }

  @override
  Future<void> stop() async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('stop');
    } on PlatformException {
      // Ignore cleanup errors.
    } on MissingPluginException {
      // No-op in headless widget tests.
    }
  }

  @override
  Future<void> requestNotificationPermission() async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('requestNotificationPermission');
    } on PlatformException {
      // Ignore permission prompt errors.
    } on MissingPluginException {
      // No-op in headless widget tests.
    }
  }
}

/// Manages the lifecycle of the Android foreground service notification.
///
/// Only generic counts (never hostnames, IPs, credentials, or file paths) may
/// be passed to [sync].
class AndroidKeepAlive {
  AndroidKeepAlive({KeepAliveBridge? bridge})
    : _bridge = bridge ?? const MethodChannelKeepAliveBridge();

  final KeepAliveBridge _bridge;
  bool _running = false;
  String? _lastTitle;
  String? _lastBody;
  bool _disposed = false;

  bool get running => _running;

  Future<void> requestPermission() => _bridge.requestNotificationPermission();

  void sync({
    required bool enabled,
    required int activeCount,
    required String title,
    required String body,
  }) {
    if (_disposed) return;
    if (enabled && activeCount > 0) {
      if (_running && _lastTitle == title && _lastBody == body) return;
      _running = true;
      _lastTitle = title;
      _lastBody = body;
      unawaited(_bridge.update(title: title, body: body));
    } else if (_running) {
      _running = false;
      _lastTitle = null;
      _lastBody = null;
      unawaited(_bridge.stop());
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    if (_running) {
      _running = false;
      unawaited(_bridge.stop());
    }
  }
}
