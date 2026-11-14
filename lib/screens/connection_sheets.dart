import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../design/app_palette.dart';
import '../design/components.dart';
import '../design/page_parts.dart';
import '../design/motion.dart';
import '../l10n/generated/app_localizations.dart';
import '../settings/settings_controls.dart';
import '../workspace/host_profile.dart';
import '../workspace/session_info.dart';

Widget sheetTitle(
  String title,
  AppPalette p, {
  String? icon,
  String? badge,
  bool danger = false,
}) => Row(
  children: [
    if (icon != null) ...[
      DesignIcon(icon, color: danger ? p.colors['danger'] : p.ink),
      const SizedBox(width: 8),
    ],
    Expanded(
      child: Text(
        title,
        style: TextStyle(
          fontSize: 15.5,
          fontWeight: FontWeight.w600,
          letterSpacing: -.279,
          color: danger ? p.colors['danger'] : p.ink,
        ),
      ),
    ),
    if (badge != null) ...[
      const SizedBox(width: 8),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 150),
        child: Text(
          badge,
          textAlign: TextAlign.end,
          style: TextStyle(fontSize: 12, color: p.muted),
        ),
      ),
    ],
  ],
);

Widget sheetNote(String value, AppPalette p) =>
    Text(value, style: TextStyle(fontSize: 12, color: p.secondary));
Widget sheetActions(List<Widget> children) => Row(
  children: [
    for (var i = 0; i < children.length; i++) ...[
      if (i > 0) const SizedBox(width: 8),
      Expanded(child: children[i]),
    ],
  ],
);

class FingerprintCard extends StatefulWidget {
  const FingerprintCard({
    super.key,
    required this.title,
    required this.fingerprint,
    required this.palette,
    this.danger = false,
  });
  final String title, fingerprint;
  final AppPalette palette;
  final bool danger;
  @override
  State<FingerprintCard> createState() => _FingerprintCardState();
}

class _FingerprintCardState extends State<FingerprintCard> {
  bool _copied = false;
  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context), p = widget.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: p.colors['ui-inset-well'],
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: widget.danger
              ? p.colors['danger']!.withValues(alpha: .45)
              : p.hairline,
          width: .5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.title,
                  style: TextStyle(fontSize: 12, color: p.muted),
                ),
              ),
              TextAction(
                _copied ? s.copied : s.copy,
                palette: p,
                compact: true,
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: widget.fingerprint),
                  );
                  if (mounted) setState(() => _copied = true);
                },
              ),
            ],
          ),
          const SizedBox(height: 4),
          SelectableText(
            widget.fingerprint,
            style: TextStyle(
              fontFamily: monoFont(context),
              fontSize: 12,
              height: 1.48,
              color: widget.danger ? p.colors['danger'] : p.ink,
            ),
          ),
        ],
      ),
    );
  }
}

enum HostTrustChoice { once, save, replace }

class HostTrustSheet extends StatelessWidget {
  const HostTrustSheet({
    super.key,
    required this.current,
    required this.palette,
    required this.transparency,
    required this.onChoose,
    this.previous,
    this.pathStep,
  });
  final KnownHostInfo current;
  final KnownHostInfo? previous;
  final String? pathStep;
  final AppPalette palette;
  final double transparency;
  final ValueChanged<HostTrustChoice?> onChoose;
  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context), p = palette;
    final changed = previous != null;
    return SheetFrame(
      palette: p,
      transparency: transparency,
      children: [
        sheetTitle(
          changed ? s.hostKeyChanged : s.trustNewHost,
          p,
          icon: changed ? 'alert' : 'shield',
          badge: changed ? s.connectionBlocked : current.algorithm,
          danger: changed,
        ),
        if (pathStep case final label?) sheetNote(label, p),
        sheetNote(
          changed
              ? s.changedTrustNote(current.endpoint)
              : s.firstTrustNote(current.endpoint),
          p,
        ),
        if (previous != null)
          FingerprintCard(
            title: '${s.savedFingerprint} (${previous!.algorithm})',
            fingerprint: previous!.fingerprint,
            palette: p,
          ),
        FingerprintCard(
          title: '${s.serverFingerprint} (${current.algorithm})',
          fingerprint: current.fingerprint,
          palette: p,
          danger: changed,
        ),
        sheetActions([
          ActionButton(
            label: changed ? s.abortConnection : s.cancel,
            palette: p,
            onPressed: () => onChoose(null),
          ),
          if (!changed)
            ActionButton(
              label: s.trustOnce,
              palette: p,
              onPressed: () => onChoose(HostTrustChoice.once),
            ),
          ActionButton(
            label: changed ? s.replaceKeyConnect : s.trustAndSave,
            palette: p,
            primary: !changed,
            danger: changed,
            onPressed: () => onChoose(
              changed ? HostTrustChoice.replace : HostTrustChoice.save,
            ),
          ),
        ]),
      ],
    );
  }
}

class KnownHostSheet extends StatelessWidget {
  const KnownHostSheet({
    super.key,
    required this.host,
    required this.palette,
    required this.transparency,
    this.onRemove,
  });
  final KnownHostInfo host;
  final AppPalette palette;
  final double transparency;
  final VoidCallback? onRemove;
  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    return SheetFrame(
      palette: palette,
      transparency: transparency,
      children: [
        sheetTitle(host.endpoint, palette, badge: host.algorithm),
        FingerprintCard(
          title: s.fullFingerprint,
          fingerprint: host.fingerprint,
          palette: palette,
        ),
        sheetActions([
          ActionButton(
            label: s.close,
            palette: palette,
            onPressed: () => Navigator.pop(context),
          ),
          ActionButton(
            label: s.removeTrust,
            palette: palette,
            danger: true,
            onPressed: onRemove,
          ),
        ]),
      ],
    );
  }
}

class CredentialAnswer {
  const CredentialAnswer(this.secret, this.remember, this.useEmpty);
  final String secret;
  final bool remember, useEmpty;
}

class CredentialSheet extends StatefulWidget {
  const CredentialSheet({
    super.key,
    required this.target,
    required this.palette,
    required this.transparency,
    required this.onSubmit,
    this.keyPassphrase = false,
    this.canRemember = true,
    this.algorithm,
    this.error,
    this.pathStep,
  });
  final String target;
  final AppPalette palette;
  final double transparency;
  final bool keyPassphrase;
  final bool canRemember;
  final String? algorithm, error, pathStep;
  final ValueChanged<CredentialAnswer> onSubmit;
  @override
  State<CredentialSheet> createState() => _CredentialSheetState();
}

class _CredentialSheetState extends State<CredentialSheet> {
  final _secret = TextEditingController();
  bool _show = false, _remember = false, _empty = false;
  @override
  void dispose() {
    _secret.clear();
    _secret.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(CredentialSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.error != widget.error) _secret.clear();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context), p = widget.palette;
    return SheetFrame(
      palette: p,
      transparency: widget.transparency,
      children: [
        sheetTitle(
          widget.keyPassphrase ? s.unlockPrivateKey : s.loginPassword,
          p,
          icon: widget.keyPassphrase ? 'lock' : null,
          badge: widget.algorithm,
        ),
        sheetNote(
          [
            ?widget.pathStep,
            widget.keyPassphrase ? s.unlockNote(widget.target) : widget.target,
          ].join(' · '),
          p,
        ),
        InsetGroup(
          palette: p,
          child: Column(
            children: [
              FieldRow(
                sheet: true,
                label: widget.keyPassphrase
                    ? s.privateKeyPassphrase
                    : s.password,
                child: Row(
                  children: [
                    Expanded(
                      child: InlineField(
                        controller: _secret,
                        label: widget.keyPassphrase
                            ? s.privateKeyPassphrase
                            : s.password,
                        palette: p,
                        obscure: !_show,
                        mono: true,
                        fontSize: 12,
                        enabled: !_empty,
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
              Hairline(palette: p, start: 12),
              FieldRow(
                sheet: true,
                label: widget.keyPassphrase ? s.savePassphrase : s.savePassword,
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: CompactSwitch(
                    layoutHeight: 42,
                    value: _remember,
                    label: widget.keyPassphrase
                        ? s.savePassphrase
                        : s.savePassword,
                    palette: p,
                    onChanged: widget.canRemember
                        ? (v) => setState(() => _remember = v)
                        : null,
                  ),
                ),
              ),
              if (!widget.keyPassphrase) ...[
                Hairline(palette: p, start: 12),
                FieldRow(
                  sheet: true,
                  label: s.emptyPassword,
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: CompactSwitch(
                      layoutHeight: 42,
                      value: _empty,
                      label: s.emptyPassword,
                      palette: p,
                      onChanged: (v) => setState(() {
                        _empty = v;
                        if (v) _secret.clear();
                      }),
                    ),
                  ),
                ),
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
            onPressed: () => Navigator.pop(context),
          ),
          ActionButton(
            label: widget.keyPassphrase ? s.unlockConnect : s.connect,
            palette: p,
            primary: true,
            onPressed: _secret.text.isEmpty && !_empty
                ? null
                : () {
                    final answer = CredentialAnswer(
                      _secret.text,
                      _remember,
                      _empty,
                    );
                    _secret.clear();
                    widget.onSubmit(answer);
                  },
          ),
        ]),
      ],
    );
  }
}

class ChallengePrompt {
  const ChallengePrompt(this.label, {required this.echo});
  final String label;
  final bool echo;
}

class KeyboardChallengeSheet extends StatefulWidget {
  const KeyboardChallengeSheet({
    super.key,
    required this.title,
    required this.instructions,
    required this.prompts,
    required this.round,
    required this.palette,
    required this.transparency,
    required this.onSubmit,
    this.error,
    this.pathStep,
  });
  final String title, instructions;
  final List<ChallengePrompt> prompts;
  final int round;
  final AppPalette palette;
  final double transparency;
  final ValueChanged<List<String>> onSubmit;
  final String? error, pathStep;
  @override
  State<KeyboardChallengeSheet> createState() => _KeyboardChallengeSheetState();
}

class _KeyboardChallengeSheetState extends State<KeyboardChallengeSheet> {
  late List<TextEditingController> _answers;
  void _init() {
    _answers = [for (final _ in widget.prompts) TextEditingController()];
  }

  void _clear() {
    for (final c in _answers) {
      c.clear();
      c.dispose();
    }
  }

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void didUpdateWidget(KeyboardChallengeSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.round != widget.round ||
        oldWidget.prompts != widget.prompts) {
      _clear();
      _init();
    }
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context), p = widget.palette;
    return SheetFrame(
      palette: p,
      transparency: widget.transparency,
      children: [
        sheetTitle(widget.title, p, badge: s.roundLabel(widget.round)),
        if (widget.pathStep case final label?) sheetNote(label, p),
        sheetNote(widget.instructions, p),
        Column(
          children: [
            for (var i = 0; i < widget.prompts.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: p.colors['ui-inset-well'],
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.hairline, width: .5),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.prompts[i].label,
                            style: TextStyle(fontSize: 12, color: p.secondary),
                          ),
                        ),
                        Text(
                          widget.prompts[i].echo
                              ? s.visibleAnswer
                              : s.hiddenAnswer,
                          style: TextStyle(fontSize: 12, color: p.muted),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    InlineField(
                      controller: _answers[i],
                      label: widget.prompts[i].label,
                      palette: p,
                      mono: true,
                      fontSize: 12,
                      obscure: !widget.prompts[i].echo,
                      align: TextAlign.start,
                    ),
                  ],
                ),
              ),
            ],
          ],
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
            onPressed: () => Navigator.pop(context),
          ),
          ActionButton(
            label: s.continueChallenge,
            palette: p,
            primary: true,
            onPressed: () {
              final answer = _answers.map((c) => c.text).toList();
              for (final c in _answers) {
                c.clear();
              }
              widget.onSubmit(answer);
            },
          ),
        ]),
      ],
    );
  }
}

class MissingKeySheet extends StatelessWidget {
  const MissingKeySheet({
    super.key,
    required this.hostName,
    required this.keys,
    required this.palette,
    required this.transparency,
    required this.onSelect,
    required this.onEdit,
  });
  final String hostName;
  final List<PrivateKeyInfo> keys;
  final AppPalette palette;
  final double transparency;
  final ValueChanged<PrivateKeyInfo> onSelect;
  final VoidCallback onEdit;
  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    return SheetFrame(
      palette: palette,
      transparency: transparency,
      children: [
        sheetTitle(s.choosePrivateKey, palette, icon: 'key', badge: hostName),
        sheetNote(s.missingPrivateKey, palette),
        if (keys.isEmpty)
          sheetNote(s.noPrivateKeys, palette)
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final key in keys)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: InkWell(
                    onTap: () => onSelect(key),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 40),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: palette.colors['ui-inset-well'],
                        border: Border.all(color: palette.hairline, width: .5),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              key.name,
                              style: TextStyle(
                                fontSize: 12,
                                fontFamily: monoFont(context),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              key.algorithm,
                              style: TextStyle(
                                fontSize: 12,
                                color: palette.secondary,
                              ),
                            ),
                          ),
                          if (key.encrypted) ...[
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                s.passphraseProtected,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.accent,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(width: 8),
                          DesignIcon('chevron', color: palette.muted, size: 14),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        sheetActions([
          ActionButton(
            label: s.cancel,
            palette: palette,
            onPressed: () => Navigator.pop(context),
          ),
          ActionButton(
            label: s.editHost,
            palette: palette,
            primary: true,
            onPressed: onEdit,
          ),
        ]),
      ],
    );
  }
}

class JumpFailureSheet extends StatelessWidget {
  const JumpFailureSheet({
    super.key,
    required this.palette,
    required this.transparency,
    required this.onEdit,
  });
  final AppPalette palette;
  final double transparency;
  final VoidCallback onEdit;
  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    return SheetFrame(
      palette: palette,
      transparency: transparency,
      children: [
        sheetTitle(s.jumpUnavailable, palette, icon: 'alert', danger: true),
        sheetNote(s.jumpUnavailableNote, palette),
        sheetActions([
          ActionButton(
            label: s.cancel,
            palette: palette,
            onPressed: () => Navigator.pop(context),
          ),
          ActionButton(
            label: s.editHost,
            palette: palette,
            primary: true,
            onPressed: onEdit,
          ),
        ]),
      ],
    );
  }
}

class DisconnectSheet extends StatelessWidget {
  const DisconnectSheet({
    super.key,
    required this.name,
    required this.connectionId,
    required this.terminals,
    required this.directories,
    required this.transfers,
    this.tunnels = const [],
    required this.palette,
    required this.transparency,
    required this.onDisconnect,
  });
  final String name, connectionId;
  final List<String> terminals, directories, transfers, tunnels;
  final AppPalette palette;
  final double transparency;
  final VoidCallback onDisconnect;
  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context), p = palette;
    return SheetFrame(
      palette: p,
      transparency: transparency,
      children: [
        sheetTitle(
          s.disconnectConnection,
          p,
          icon: 'alert',
          badge: connectionId,
          danger: true,
        ),
        sheetNote(s.disconnectNote(name), p),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: p.colors['ui-inset-well'],
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.hairline, width: .5),
          ),
          child: Column(
            children: [
              for (final item in [
                (s.terminalSessions, terminals),
                (s.sftpDirectories, directories),
                if (transfers.isNotEmpty) (s.activeTransfers, transfers),
                if (tunnels.isNotEmpty) (s.portTunnels, tunnels),
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Text(
                        item.$1,
                        style: TextStyle(fontSize: 12, color: p.secondary),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          item.$2.isEmpty ? s.none : item.$2.join('、'),
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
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
            label: s.cancel,
            palette: p,
            onPressed: () => Navigator.pop(context),
          ),
          ActionButton(
            label: s.disconnectConnection,
            palette: p,
            danger: true,
            onPressed: onDisconnect,
          ),
        ]),
      ],
    );
  }
}

class QuickConnectRequest {
  const QuickConnectRequest(this.uri, this.authentication, this.keyId);
  final String uri;
  final Authentication authentication;
  final String? keyId;
}

class QuickConnectSheet extends StatefulWidget {
  const QuickConnectSheet({
    super.key,
    required this.palette,
    required this.transparency,
    this.sftp = false,
    this.keys = const [],
    this.onConnect,
    this.error,
  });
  final AppPalette palette;
  final double transparency;
  final bool sftp;
  final List<PrivateKeyInfo> keys;
  final ValueChanged<QuickConnectRequest>? onConnect;
  final String? error;
  @override
  State<QuickConnectSheet> createState() => _QuickConnectSheetState();
}

class _QuickConnectSheetState extends State<QuickConnectSheet> {
  final _uri = TextEditingController();
  Authentication _auth = Authentication.password;
  String? _key;
  @override
  void dispose() {
    _uri.clear();
    _uri.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context), p = widget.palette;
    return SheetFrame(
      palette: p,
      transparency: widget.transparency,
      children: [
        sheetTitle(widget.sftp ? s.quickSftpTitle : s.quickTerminalTitle, p),
        Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Text(
                widget.sftp ? 'sftp' : 'ssh',
                style: TextStyle(fontSize: 12, color: p.accent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: InlineField(
                  controller: _uri,
                  label: s.address,
                  hint: s.uriHint,
                  palette: p,
                  mono: true,
                  fontSize: 12,
                  align: TextAlign.start,
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
        ),
        InsetGroup(
          palette: p,
          child: Column(
            children: [
              FieldRow(
                sheet: true,
                label: s.newTargetAuth,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  reverse: true,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: p.colors['ui-inset-well'],
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Row(
                      children: [
                        for (final mode in [
                          Authentication.password,
                          Authentication.key,
                          Authentication.keyboardInteractive,
                        ])
                          InkWell(
                            onTap: () => setState(() => _auth = mode),
                            child: AnimatedContainer(
                              duration: motionDuration(context),
                              curve: motionCurve,
                              constraints: const BoxConstraints(minHeight: 28),
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              decoration: BoxDecoration(
                                color: _auth == mode
                                    ? p.colors['ui-surface-2']
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(100),
                              ),
                              child: Text(
                                s.authName(mode.name),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: _auth == mode ? p.ink : p.muted,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_auth == Authentication.key)
                FieldRow(
                  sheet: true,
                  label: s.managedKey,
                  child: TextAction(
                    widget.keys.where((k) => k.id == _key).firstOrNull?.name ??
                        s.notBound,
                    palette: p,
                    onPressed: widget.keys.isEmpty
                        ? null
                        : () => setState(
                            () => _key = widget
                                .keys[(widget.keys.indexWhere(
                                          (k) => k.id == _key,
                                        ) +
                                        1) %
                                    widget.keys.length]
                                .id,
                          ),
                  ),
                ),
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
            onPressed: () => Navigator.pop(context),
          ),
          ActionButton(
            label: widget.sftp ? s.openDirectory : s.connect,
            palette: p,
            primary: true,
            onPressed:
                widget.onConnect == null ||
                    _uri.text.trim().isEmpty ||
                    (_auth == Authentication.key && _key == null)
                ? null
                : () {
                    widget.onConnect!(
                      QuickConnectRequest(_uri.text.trim(), _auth, _key),
                    );
                    _uri.clear();
                  },
          ),
        ]),
      ],
    );
  }
}
