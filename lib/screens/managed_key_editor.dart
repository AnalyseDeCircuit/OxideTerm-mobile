import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/app_localizations.dart';
import '../settings/app_settings.dart';
import '../ssh/credentials.dart';
import 'key_sheets.dart';

KeyReadStatus _inspect(String material) {
  if (material.trim().isEmpty) return KeyReadStatus.waiting;
  try {
    if (SSHKeyPair.isEncryptedPem(material)) return KeyReadStatus.encrypted;
    return SSHKeyPair.fromPem(material).length == 1
        ? KeyReadStatus.ready
        : KeyReadStatus.unsupported;
  } catch (_) {
    return KeyReadStatus.unsupported;
  }
}

class ManagedKeyEditor extends StatefulWidget {
  const ManagedKeyEditor({
    super.key,
    required this.credentials,
    required this.settings,
  });
  final Credentials credentials;
  final AppSettings settings;
  @override
  State<ManagedKeyEditor> createState() => _ManagedKeyEditorState();
}

class _ManagedKeyEditorState extends State<ManagedKeyEditor> {
  KeyReadStatus _status = KeyReadStatus.waiting;
  String? _error;
  bool _busy = false;
  int _request = 0;
  Future<void> _inspectMaterial(String material) async {
    final request = ++_request;
    final result = await compute(_inspect, material);
    if (mounted && request == _request) {
      setState(() {
        _status = result;
        _error = null;
      });
    }
  }

  Future<void> _submit(KeyImportRequest request) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.credentials.importKey(
        name: request.name,
        material: request.material,
        passphrase: request.passphrase,
        remember: request.rememberPassphrase,
        generate: request.generate,
      );
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is KeyMaterialFailure
              ? AppLocalizations.of(context).authenticationFailed
              : AppLocalizations.of(context).secureStorageFailed,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AbsorbPointer(
      absorbing: _busy,
      child: ExcludeFocus(
        excluding: _busy,
        child: KeyEditorSheet(
          palette: widget.settings.palette,
          transparency: widget.settings.transparency,
          status: _status,
          error: _error,
          busy: _busy,
          onMaterialChanged: _inspectMaterial,
          onSubmit: _submit,
        ),
      ),
    ),
  );
}
