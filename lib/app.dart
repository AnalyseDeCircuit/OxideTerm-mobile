import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'design/app_palette.dart';
import 'design/components.dart';
import 'design/page_parts.dart';
import 'l10n/generated/app_localizations.dart';
import 'screens/app_shell.dart';
import 'settings/app_settings.dart';
import 'settings/biometric_lock.dart';
import 'workspace/workspace.dart';

class OxideTermApp extends StatelessWidget {
  const OxideTermApp({
    super.key,
    required this.settings,
    required this.workspace,
  });
  final AppSettings settings;
  final Workspace workspace;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([settings, workspace]),
    builder: (context, child) => MaterialApp(
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      theme: settings.palette.theme.copyWith(
        extensions: [MonoTypography(settings.font)],
      ),
      locale: settings.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      // Use the delegates for the extracted Material/Cupertino packages.
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      builder: (context, child) => BiometricLockGuard(
        settings: settings,
        child: child ?? const SizedBox.shrink(),
      ),
      home: AppShell(settings: settings, workspace: workspace),
    ),
  );
}

class BiometricLockGuard extends StatefulWidget {
  const BiometricLockGuard({
    super.key,
    required this.settings,
    required this.child,
  });

  final AppSettings settings;
  final Widget child;

  @override
  State<BiometricLockGuard> createState() => _BiometricLockGuardState();
}

class _BiometricLockGuardState extends State<BiometricLockGuard>
    with WidgetsBindingObserver {
  final BiometricGate _gate = BiometricGate();
  bool _locked = false;
  bool _leftForeground = false;
  bool _unlocking = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _locked = widget.settings.biometricLock;
    widget.settings.addListener(_onSettingsChanged);
    WidgetsBinding.instance.addObserver(this);
    if (_locked) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
    }
  }

  @override
  void didUpdateWidget(BiometricLockGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.settings, widget.settings)) {
      oldWidget.settings.removeListener(_onSettingsChanged);
      widget.settings.addListener(_onSettingsChanged);
      _onSettingsChanged();
    }
  }

  void _onSettingsChanged() {
    if (!widget.settings.biometricLock && _locked && mounted) {
      setState(() {
        _locked = false;
        _leftForeground = false;
        _error = null;
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      if (widget.settings.biometricLock && !_gate.isAuthenticating) {
        if (mounted) {
          setState(() {
            _locked = true;
            _error = null;
          });
        }
        _leftForeground = true;
      }
    } else if (state == AppLifecycleState.resumed) {
      if (_leftForeground) {
        _leftForeground = false;
        if (_locked) unawaited(_unlock());
      }
    }
  }

  Future<void> _unlock() async {
    if (!_locked || _unlocking || !mounted) return;
    final strings = AppLocalizations.of(context);
    setState(() {
      _unlocking = true;
      _error = null;
    });
    final result = await _gate.verify(strings.biometricPromptReason);
    if (!mounted) return;
    setState(() {
      _unlocking = false;
      switch (result) {
        case BiometricResult.authenticated:
          _locked = false;
          _error = null;
        case BiometricResult.unavailable:
          _error = strings.biometricUnavailable;
        case BiometricResult.failed:
          _error = strings.biometricFailed;
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.settings.removeListener(_onSettingsChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.settings.palette;
    final strings = AppLocalizations.of(context);
    return BiometricGateScope(
      gate: _gate,
      child: PopScope(
        canPop: !_locked,
        child: Stack(
          children: [
            ExcludeSemantics(
              excluding: _locked,
              child: IgnorePointer(ignoring: _locked, child: widget.child),
            ),
            if (_locked)
              Positioned.fill(
                child: Material(
                  color: palette.background,
                  child: SafeArea(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 280),
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 64,
                                height: 64,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: palette.surface,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: palette.hairline,
                                    width: .5,
                                  ),
                                ),
                                child: DesignIcon(
                                  'lock',
                                  size: 28,
                                  color: palette.accent,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                strings.biometricLocked,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                  color: palette.ink,
                                ),
                              ),
                              if (_error != null) ...[
                                const SizedBox(height: 8),
                                Text(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: palette.colors['danger'],
                                  ),
                                ),
                              ],
                              const SizedBox(height: 20),
                              SizedBox(
                                width: double.infinity,
                                child: ActionButton(
                                  label: strings.biometricUnlock,
                                  palette: palette,
                                  primary: true,
                                  onPressed: _unlocking ? null : _unlock,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
