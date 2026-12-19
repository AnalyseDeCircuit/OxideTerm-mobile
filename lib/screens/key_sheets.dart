import 'package:material_ui/material_ui.dart';

import '../design/app_palette.dart';
import '../design/components.dart';
import '../design/page_parts.dart';
import '../design/motion.dart';
import '../l10n/generated/app_localizations.dart';
import '../settings/settings_controls.dart';
import '../workspace/host_profile.dart';
import '../workspace/session_info.dart';
import 'connection_sheets.dart';

enum KeyReadStatus { waiting, ready, encrypted, unsupported }

class KeyImportRequest {
  const KeyImportRequest({
    required this.generate,
    required this.name,
    required this.material,
    required this.passphrase,
    required this.rememberPassphrase,
  });
  final bool generate, rememberPassphrase;
  final String name, material, passphrase;
}

class KeyEditorSheet extends StatefulWidget {
  const KeyEditorSheet({
    super.key,
    required this.palette,
    required this.transparency,
    this.status = KeyReadStatus.waiting,
    this.algorithm,
    this.error,
    this.onMaterialChanged,
    this.onSubmit,
    this.busy = false,
  });
  final AppPalette palette;
  final double transparency;
  final KeyReadStatus status;
  final String? algorithm, error;
  final ValueChanged<String>? onMaterialChanged;
  final ValueChanged<KeyImportRequest>? onSubmit;
  final bool busy;
  @override
  State<KeyEditorSheet> createState() => _KeyEditorSheetState();
}

class _KeyEditorSheetState extends State<KeyEditorSheet> {
  final _material = TextEditingController(),
      _name = TextEditingController(),
      _passphrase = TextEditingController();
  bool _generate = false, _show = false, _remember = false;
  @override
  void dispose() {
    for (final c in [_material, _name, _passphrase]) {
      c.clear();
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context), p = widget.palette;
    final encrypted = widget.status == KeyReadStatus.encrypted;
    final statusLabel = switch (widget.status) {
      KeyReadStatus.waiting => s.keyAwaitingInput,
      KeyReadStatus.ready => s.keyReady,
      KeyReadStatus.encrypted => s.keyNeedsPassphrase,
      KeyReadStatus.unsupported => s.keyUnsupported,
    };
    return SheetFrame(
      palette: p,
      transparency: widget.transparency,
      children: [
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: p.colors['ui-inset-well'],
            borderRadius: BorderRadius.circular(12),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 3,
              children: [
                for (final item in [
                  (false, s.importKey),
                  (true, s.generateKey),
                ])
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _generate = item.$1),
                      borderRadius: BorderRadius.circular(9),
                      child: AnimatedContainer(
                        duration: motionDuration(context),
                        curve: motionCurve,
                        constraints: const BoxConstraints(minHeight: 32),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _generate == item.$1
                              ? p.colors['ui-surface-2']
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Text(
                          item.$2,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _generate == item.$1 ? p.ink : p.muted,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (!_generate) ...[
          Container(
            constraints: const BoxConstraints(minHeight: 68, maxHeight: 96),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: p.colors['ui-inset-well'],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.hairline, width: .5),
            ),
            child: InlineField(
              controller: _material,
              label: s.privateKeyContent,
              sensitive: true,
              hint: s.privateKeyHint,
              palette: p,
              mono: true,
              fontSize: 12,
              align: TextAlign.start,
              maxLines: 3,
              contentPadding: EdgeInsets.zero,
              lineHeight: 1.45,
              onChanged: (value) {
                widget.onMaterialChanged?.call(value);
                setState(() {});
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: p.colors['ui-inset-well'],
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              widget.algorithm == null
                  ? statusLabel
                  : '$statusLabel · ${widget.algorithm}',
              style: TextStyle(
                fontSize: 12,
                color: widget.status == KeyReadStatus.unsupported
                    ? p.colors['danger']
                    : encrypted
                    ? p.colors['warn']
                    : widget.status == KeyReadStatus.ready
                    ? p.colors['ok']
                    : p.secondary,
              ),
            ),
          ),
        ] else
          sheetTitle(
            s.generateSoftwareKey,
            p,
            icon: 'key',
            badge: 'Ed25519 · ${s.systemSecureStorage}',
          ),
        InsetGroup(
          palette: p,
          child: Column(
            children: [
              FieldRow(
                sheet: true,
                label: s.displayName,
                child: InlineField(
                  controller: _name,
                  label: s.displayName,
                  palette: p,
                  mono: true,
                  fontSize: 12,
                ),
              ),
              if (_generate || encrypted) ...[
                Hairline(palette: p, start: 12),
                FieldRow(
                  sheet: true,
                  label: _generate
                      ? s.optionalPassphrase
                      : s.privateKeyPassphrase,
                  child: Row(
                    children: [
                      Expanded(
                        child: InlineField(
                          controller: _passphrase,
                          label: s.privateKeyPassphrase,
                          hint: _generate ? s.noPassphraseHint : null,
                          palette: p,
                          mono: true,
                          fontSize: 12,
                          sensitive: true,
                          obscure: !_show,
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      SmallIconButton(
                        icon: 'eye',
                        label: s.showSecret,
                        onPressed: () => setState(() => _show = !_show),
                      ),
                    ],
                  ),
                ),
                if (_passphrase.text.isNotEmpty || encrypted) ...[
                  Hairline(palette: p, start: 12),
                  FieldRow(
                    sheet: true,
                    label: s.savePassphrase,
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: CompactSwitch(
                        layoutHeight: 42,
                        value: _remember,
                        label: s.savePassphrase,
                        palette: p,
                        onChanged: (v) => setState(() => _remember = v),
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
        if (widget.error != null)
          Text(
            widget.error!,
            style: TextStyle(fontSize: 12, color: p.colors['danger']),
          ),
        sheetActions([
          ActionButton(
            label: s.cancel,
            palette: p,
            onPressed: widget.busy ? null : () => Navigator.pop(context),
          ),
          ActionButton(
            label: _generate ? s.generateAndStore : s.importAndStore,
            palette: p,
            primary: true,
            onPressed:
                widget.busy ||
                    widget.onSubmit == null ||
                    (!_generate &&
                        (widget.status == KeyReadStatus.waiting ||
                            widget.status == KeyReadStatus.unsupported))
                ? null
                : () {
                    widget.onSubmit!(
                      KeyImportRequest(
                        generate: _generate,
                        name: _name.text.trim(),
                        material: _material.text,
                        passphrase: _passphrase.text,
                        rememberPassphrase: _remember,
                      ),
                    );
                  },
          ),
        ]),
      ],
    );
  }
}

class KeyDetailsSheet extends StatefulWidget {
  const KeyDetailsSheet({
    super.key,
    required this.keyInfo,
    required this.affectedHosts,
    required this.palette,
    required this.transparency,
    this.onRename,
    this.onClearPassphrase,
    this.onCopyPublicKey,
    this.onDelete,
  });
  final PrivateKeyInfo keyInfo;
  final List<HostProfile> affectedHosts;
  final AppPalette palette;
  final double transparency;
  final ValueChanged<String>? onRename;
  final VoidCallback? onClearPassphrase, onDelete;
  final VoidCallback? onCopyPublicKey;
  @override
  State<KeyDetailsSheet> createState() => _KeyDetailsSheetState();
}

class _KeyDetailsSheetState extends State<KeyDetailsSheet> {
  late final _name = TextEditingController(text: widget.keyInfo.name);
  bool _confirm = false;
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context),
        p = widget.palette,
        k = widget.keyInfo;
    return SheetFrame(
      palette: p,
      transparency: widget.transparency,
      children: [
        sheetTitle(k.name, p, icon: 'key', badge: k.algorithm),
        FingerprintCard(
          title: s.publicFingerprint,
          fingerprint: k.fingerprint,
          palette: p,
        ),
        if (widget.onCopyPublicKey != null)
          TextAction(
            s.copyPublicKey,
            palette: p,
            onPressed: widget.onCopyPublicKey,
          ),
        InsetGroup(
          palette: p,
          child: Column(
            children: [
              FieldRow(
                sheet: true,
                label: s.rename,
                child: Row(
                  children: [
                    Expanded(
                      child: InlineField(
                        controller: _name,
                        label: s.rename,
                        palette: p,
                        mono: true,
                        fontSize: 12,
                      ),
                    ),
                    TextAction(
                      s.save,
                      palette: p,
                      onPressed: widget.onRename == null
                          ? null
                          : () => widget.onRename!(_name.text.trim()),
                    ),
                  ],
                ),
              ),
              if (k.passphraseSaved) ...[
                Hairline(palette: p, start: 12),
                FieldRow(
                  sheet: true,
                  label: s.passphraseSaved,
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextAction(
                      s.clearPassphrase,
                      palette: p,
                      danger: true,
                      onPressed: widget.onClearPassphrase,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (_confirm)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: p.colors['ui-inset-well'],
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  s.deleteKeyNote(k.name),
                  style: TextStyle(fontSize: 12, color: p.colors['danger']),
                ),
                const SizedBox(height: 6),
                sheetNote(
                  widget.affectedHosts.isEmpty
                      ? s.noKeyReferences
                      : s.keyReferenceNote(widget.affectedHosts.length),
                  p,
                ),
                for (final host in widget.affectedHosts)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            host.name,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Flexible(
                          child: Text(
                            host.endpoint,
                            style: TextStyle(
                              fontSize: 12,
                              fontFamily: monoFont(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        sheetActions([
          ActionButton(
            label: _confirm ? s.back : s.close,
            palette: p,
            onPressed: () {
              if (_confirm) {
                setState(() => _confirm = false);
              } else {
                Navigator.pop(context);
              }
            },
          ),
          ActionButton(
            label: _confirm ? s.confirmDelete : s.deletePrivateKey,
            palette: p,
            danger: true,
            onPressed: _confirm
                ? widget.onDelete
                : () => setState(() => _confirm = true),
          ),
        ]),
      ],
    );
  }
}
