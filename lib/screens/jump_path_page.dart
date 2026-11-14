import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../design/app_palette.dart';
import '../design/components.dart';
import '../design/page_parts.dart';
import '../l10n/generated/app_localizations.dart';
import '../ssh/connections.dart';
import '../workspace/host_profile.dart';
import '../workspace/session_info.dart';
import '../workspace/workspace.dart';
import 'connection_sheets.dart';

typedef TestJumpPath = Future<(ConnectionFailure, int?)?> Function(
  HostProfile target,
  String? password,
  Map<String, String> hopPasswords,
  Set<String> ignoreSavedPasswords,
  bool Function() active,
);

typedef HopPassword = ({String? secret, bool remember, bool ask});
typedef EditJumpHop = ({JumpHop? original, HopPassword? password, int index});
typedef JumpPathDraft = (
  List<JumpHop> hops,
  String? legacyId,
  Map<String, HopPassword> passwords,
);

Map<String, String> enteredHopPasswords(Map<String, HopPassword> drafts) => {
  for (final entry in drafts.entries) entry.key: ?entry.value.secret,
};

HostProfile? _findHost(List<HostProfile> hosts, String id) =>
    hosts.where((host) => host.id == id).firstOrNull;

String jumpPathSummary(
  AppLocalizations s,
  HostProfile target,
  List<HostProfile> hosts,
) {
  final path = resolveJumpPath(target, (id) => _findHost(hosts, id));
  if (path == null) return s.jumpUnavailable;
  if (path.isEmpty) return s.directConnection;
  if (path.length == 1) return s.jumpPathOne(path.single.name);
  return s.jumpPathSummary(path.length, path.first.name, path.last.name);
}

String jumpFailureText(AppLocalizations s, ConnectionFailure failure) =>
    switch (failure) {
      ConnectionFailure.jumpHost => s.jumpUnavailable,
      ConnectionFailure.forwardingDenied => s.jumpForwardingDenied,
      ConnectionFailure.refused => s.connectionRefused,
      ConnectionFailure.unreachable => s.hostUnreachable,
      ConnectionFailure.networkPermission => s.networkPermissionDenied,
      ConnectionFailure.timeout => s.connectionTimedOut,
      ConnectionFailure.handshake => s.sshHandshakeFailed,
      ConnectionFailure.authentication => s.authenticationFailed,
      ConnectionFailure.trust => s.connectionBlocked,
      ConnectionFailure.cancelled => s.connectionCancelled,
      ConnectionFailure.unsupportedKey => s.keyRequired,
      ConnectionFailure.storage => s.secureStorageFailed,
      _ => s.connectionFailed,
    };

String jumpConnectionFailure(
  AppLocalizations s,
  SshConnection connection,
  String detail,
) {
  final index = connection.failedPathIndex;
  if (index == null) return detail;
  return s.jumpPathFailureDetail(
    index == connection.pathHopCount
        ? s.jumpTargetFailed
        : s.jumpHopFailed(index + 1),
    detail,
  );
}

class JumpPathPage extends StatefulWidget {
  const JumpPathPage({
    super.key,
    required this.target,
    required this.workspace,
    required this.path,
    required this.palette,
    required this.keys,
    required this.editHop,
    required this.targetPassword,
    this.transparency = .67,
    this.readPassword,
    this.testPath,
  });

  final HostProfile target;
  final Workspace workspace;
  final JumpPathDraft path;
  final AppPalette palette;
  final double transparency;
  final List<PrivateKeyInfo> Function() keys;
  final Future<bool> Function(HostProfile)? readPassword;
  final TestJumpPath? testPath;
  final HopPassword Function() targetPassword;
  final Future<(JumpHop, HopPassword)?> Function(
    BuildContext,
    JumpHop?,
    HopPassword?,
    bool,
    int,
  )
  editHop;

  @override
  State<JumpPathPage> createState() => _JumpPathPageState();
}

class _JumpPathPageState extends State<JumpPathPage> {
  late List<JumpHop> _hops;
  late String? _legacyId;
  late final Map<String, HopPassword> _passwords;
  late bool _broken;
  bool _testing = false;
  int? _failedIndex;
  bool _passed = false;
  String? _failure, _error;
  AppLocalizations get s => AppLocalizations.of(context);
  AppPalette get p => widget.palette;

  @override
  void initState() {
    super.initState();
    final (saved, legacy, passwords) = widget.path;
    _legacyId = legacy;
    _passwords = Map.of(passwords);
    if (legacy == null) {
      _broken = false;
      _hops = [...saved];
      return;
    }
    final path = resolveJumpPath(
      widget.target,
      (id) => _findHost(widget.workspace.hosts, id),
    );
    _broken = path == null;
    _hops = [
      for (final profile in path ?? const <HostProfile>[])
        JumpHop.snapshot(profile, const Uuid().v4()),
    ];
  }

  @override
  void dispose() {
    _passwords.clear();
    super.dispose();
  }

  void _change(VoidCallback change) => setState(() {
    change();
    _legacyId = null;
    _broken = false;
    _error = _failure = null;
    _failedIndex = null;
    _passed = false;
  });

  Future<void> _edit([int? index]) async {
    final original = index == null ? null : _hops[index];
    try {
      final saved =
          original != null &&
          original.authentication == Authentication.password &&
          (_passwords[original.id] == null ||
              _passwords[original.id]!.remember) &&
          (await widget.readPassword?.call(original.profile) ?? false);
      if (!mounted) return;
      final result = await widget.editHop(
        context,
        original,
        _passwords[original?.id],
        saved,
        index ?? _hops.length,
      );
      if (!mounted || result == null) return;
      _change(() {
        final (node, password) = result;
        if (index == null) {
          _hops.add(node);
        } else {
          _hops[index] = node;
        }
        _passwords[node.id] = password;
      });
    } catch (_) {
      if (mounted) setState(() => _error = s.secureStorageFailed);
    }
  }

  Future<void> _pick() async {
    final candidates = widget.workspace.hosts
        .where((h) => h.id != widget.target.id)
        .toList();
    final choice = await showDesignSheet<Object>(
      context,
      palette: p,
      builder: (ctx) => SheetFrame(
        palette: p,
        transparency: widget.transparency,
        children: [
          sheetTitle(s.addSavedHop, p),
          if (candidates.isEmpty) sheetNote(s.noSavedHosts, p),
          for (final host in candidates)
            SurfaceGroup(
              palette: p,
              child: InkWell(
                onTap: () => Navigator.pop(ctx, host),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: _label(host.name, host.endpoint),
                ),
              ),
            ),
          ActionButton(
            label: candidates.isEmpty ? s.addCustomHop : s.cancel,
            palette: p,
            onPressed: () =>
                Navigator.pop(ctx, candidates.isEmpty ? true : null),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (choice is HostProfile) {
      _change(() => _hops.add(JumpHop.snapshot(choice, const Uuid().v4())));
    } else if (choice == true) {
      await _edit();
    }
  }

  Future<void> _menu(int index) async {
    final hop = _hops[index];
    final action = await showDesignSheet<String>(
      context,
      palette: p,
      builder: (ctx) {
        Widget button(
          String action,
          String label,
          String icon, {
          bool enabled = true,
        }) => ActionButton(
          label: label,
          palette: p,
          height: 40,
          fontSize: 12,
          icon: icon,
          danger: action == 'remove',
          filledDanger: false,
          onPressed: enabled ? () => Navigator.pop(ctx, action) : null,
        );
        final actions = [
          button('edit', s.edit, 'edit'),
          button('up', s.moveUp, 'up', enabled: index > 0),
          button('down', s.moveDown, 'down', enabled: index + 1 < _hops.length),
          button('remove', s.remove, 'trash'),
        ];
        return SheetFrame(
          palette: p,
          transparency: widget.transparency,
          children: [
            sheetTitle(hop.name, p, badge: s.jumpHopNumber(index + 1)),
            _label(hop.profile.endpoint, _auth(hop.profile)),
            if (MediaQuery.textScalerOf(ctx).scale(12) > 15)
              Column(
                spacing: 8,
                children: [
                  sheetActions(actions.sublist(0, 2)),
                  sheetActions(actions.sublist(2)),
                ],
              )
            else
              sheetActions(actions),
          ],
        );
      },
    );
    if (!mounted || action == null) return;
    if (action == 'edit') {
      await _edit(index);
    } else {
      _change(() {
        _hops.removeAt(index);
        if (action == 'remove') {
          _passwords.remove(hop.id);
        } else {
          _hops.insert(index + (action == 'up' ? -1 : 1), hop);
        }
      });
    }
  }

  HostProfile get _target {
    final h = widget.target;
    return HostProfile(
      id: h.id,
      name: h.name,
      address: h.address,
      port: h.port,
      username: h.username,
      authentication: h.authentication,
      keyId: h.keyId,
      useEmptyPassword: h.useEmptyPassword,
      jumpHostId: _legacyId,
      proxyChain: _legacyId == null ? List.of(_hops) : const [],
    );
  }

  Future<void> _test() async {
    final run = widget.testPath;
    if (run == null || _testing) return;
    if (_target.address.isEmpty || _target.port < 1 || _target.port > 65535) {
      setState(
        () => _error = _target.address.isEmpty
            ? s.addressRequired
            : s.portInvalid,
      );
      return;
    }
    setState(() {
      _testing = true;
      _failedIndex = null;
      _failure = _error = null;
      _passed = false;
    });
    final targetPassword = widget.targetPassword();
    final result = await run(
      _target,
      targetPassword.secret,
      enteredHopPasswords(_passwords),
      {
        if (!targetPassword.remember) widget.target.id,
        for (final entry in _passwords.entries)
          if (!entry.value.remember) entry.key,
      },
      () => mounted,
    );
    if (!mounted) return;
    if (result != null && result.$2 == null) {
      setState(() {
        _testing = false;
        _error = jumpFailureText(s, result.$1);
      });
      return;
    }
    setState(() {
      _testing = false;
      _passed = result == null;
      _failedIndex = result?.$2;
      _failure = result == null ? null : jumpFailureText(s, result.$1);
    });
    final failed = _failedIndex;
    final choice = await showDesignSheet<String>(
      context,
      palette: p,
      builder: (ctx) => SheetFrame(
        palette: p,
        transparency: widget.transparency,
        children: [
          sheetTitle(
            failed == null
                ? s.jumpTestPassed
                : failed < _hops.length
                ? s.jumpHopFailed(failed + 1)
                : s.jumpTargetFailed,
            p,
            danger: failed != null,
            icon: failed == null ? 'shield' : 'alert',
          ),
          if (_failure case final failure?) sheetNote(failure, p),
          SurfaceGroup(
            palette: p,
            child: Column(
              children: [
                for (final (index, profile) in [
                  ..._hops.map((h) => h.profile),
                  _target,
                ].indexed)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    child: Row(
                      spacing: 8,
                      children: [
                        Expanded(
                          child: _label(
                            '${index == _hops.length ? s.destination : s.jumpHopNumber(index + 1)} · ${profile.name}',
                            profile.endpoint,
                          ),
                        ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 78),
                          child: Text(
                            failed == null || index < failed
                                ? s.jumpPassed
                                : index == failed
                                ? s.jumpFailed
                                : s.jumpNotRun,
                            style: TextStyle(
                              fontSize: 11,
                              color: index == failed
                                  ? p.colors['danger']
                                  : p.secondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (failed == null)
            ActionButton(
              label: s.done,
              palette: p,
              primary: true,
              onPressed: () => Navigator.pop(ctx),
            )
          else
            sheetActions([
              ActionButton(
                label: s.close,
                palette: p,
                onPressed: () => Navigator.pop(ctx),
              ),
              ActionButton(
                label: failed < _hops.length
                    ? s.editJumpHop(failed + 1)
                    : s.editJumpTarget,
                palette: p,
                fontSize: 12,
                onPressed: () => Navigator.pop(ctx, 'edit'),
              ),
              ActionButton(
                label: s.retry,
                palette: p,
                primary: true,
                fontSize: 12,
                onPressed: () => Navigator.pop(ctx, 'retry'),
              ),
            ]),
        ],
      ),
    );
    if (!mounted || failed == null) return;
    if (choice == 'retry') {
      await _test();
      return;
    }
    if (choice != 'edit') return;
    if (failed < _hops.length) {
      await _edit(failed);
    } else {
      _finish();
    }
  }

  void _finish() {
    if (_testing) return;
    Navigator.pop(context, (
      List<JumpHop>.unmodifiable(_legacyId == null ? _hops : const <JumpHop>[]),
      _legacyId,
      Map<String, HopPassword>.of(_passwords),
    ));
  }

  String _auth(HostProfile host) => switch (host.authentication) {
    Authentication.key =>
      widget.keys().where((key) => key.id == host.keyId).firstOrNull?.name ??
          s.keyRequired,
    Authentication.password =>
      host.useEmptyPassword ? s.emptyPassword : s.authName('password'),
    Authentication.keyboardInteractive => s.keyboardInteractive,
  };

  Widget _label(
    String title,
    String? detail, {
    String? badge,
    Color? badgeColor,
  }) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 2,
    children: [
      Wrap(
        spacing: 5,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: p.ink,
            ),
          ),
          if (badge != null)
            Text(
              badge,
              style: TextStyle(fontSize: 11, color: badgeColor ?? p.muted),
            ),
        ],
      ),
      if (detail != null)
        Text(detail, style: TextStyle(fontSize: 11, color: p.secondary)),
    ],
  );

  Widget _node({
    required Widget marker,
    required Widget label,
    bool first = false,
    bool last = false,
    bool failed = false,
    VoidCallback? edit,
    Widget? action,
  }) => CustomPaint(
    painter: _RouteRail(p.hairline, first, last),
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: first ? 44 : 54),
      child: Padding(
        padding: const EdgeInsets.only(left: 12, right: 8),
        child: Row(
          spacing: 8,
          children: [
            Container(
              width: 24,
              constraints: const BoxConstraints(minHeight: 22),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: p.colors['ui-surface-2'],
                shape: BoxShape.circle,
                border: Border.all(
                  width: .5,
                  color: failed
                      ? p.colors['danger']!
                      : last
                      ? p.accent
                      : p.hairline,
                ),
              ),
              child: marker,
            ),
            Expanded(
              child: InkWell(
                onTap: edit,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: label,
                ),
              ),
            ),
            ?action,
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: p.background,
    body: SafeArea(
      child: Column(
        children: [
          PageHeader(
            title: s.connectionPath,
            compactSides: true,
            palette: p,
            onBack: _finish,
            trailing: Text(
              _broken
                  ? s.jumpUnavailable
                  : _hops.isEmpty
                  ? s.directConnection
                  : s.jumpPathCount(_hops.length),
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 12,
                color: _hops.isEmpty ? p.muted : p.accent,
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              children: [
                SurfaceGroup(
                  palette: p,
                  child: Column(
                    children: [
                      _node(
                        first: true,
                        marker: DesignIcon(
                          'phone',
                          size: 12,
                          color: p.secondary,
                        ),
                        label: _label(s.thisDevice, null, badge: s.jumpOrigin),
                      ),
                      if (_broken)
                        _node(
                          failed: true,
                          marker: DesignIcon(
                            'alert',
                            size: 12,
                            color: p.colors['danger']!,
                          ),
                          label: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _label(s.jumpUnavailable, s.connectionBlocked),
                              TextAction(
                                s.useDirectConnection,
                                palette: p,
                                onPressed: () => _change(() {}),
                              ),
                            ],
                          ),
                        ),
                      for (final (index, hop) in _hops.indexed)
                        _node(
                          failed: _failedIndex == index,
                          marker: Text(
                            '${index + 1}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: p.accent,
                            ),
                          ),
                          label: _label(
                            hop.name,
                            '${hop.profile.endpoint} · ${_auth(hop.profile)}',
                            badge: _failedIndex == index
                                ? _failure
                                : (_passed ||
                                      (_failedIndex != null &&
                                          index < _failedIndex!))
                                ? s.jumpPassed
                                : _legacyId != null
                                ? s.legacyJumpHop
                                : hop.sourceHostId == null
                                ? s.customJumpHop
                                : s.savedJumpHop,
                            badgeColor: _failedIndex == index
                                ? p.colors['danger']
                                : null,
                          ),
                          edit: _testing ? null : () => _edit(index),
                          action: SmallIconButton(
                            icon: 'more',
                            label: s.manageJumpHop(index + 1),
                            width: 44,
                            iconSize: 15.5,
                            onPressed: _testing ? null : () => _menu(index),
                          ),
                        ),
                      _node(
                        last: true,
                        failed: _failedIndex == _hops.length,
                        marker: DesignIcon('server', size: 12, color: p.accent),
                        label: _label(
                          _target.name.isEmpty
                              ? s.jumpTargetPlaceholder
                              : _target.name,
                          '${_target.address.isEmpty ? s.addressRequired : _target.endpoint} · ${_auth(_target)}',
                          badge: _failedIndex == _hops.length
                              ? _failure
                              : _passed
                              ? s.jumpPassed
                              : s.jumpEnd,
                          badgeColor: _failedIndex == _hops.length
                              ? p.colors['danger']
                              : p.accent,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final actions = [
                      ActionButton(
                        label: s.addSavedHop,
                        icon: 'server',
                        height: 40,
                        palette: p,
                        onPressed: _testing ? null : _pick,
                      ),
                      ActionButton(
                        label: s.addCustomHop,
                        icon: 'plus',
                        height: 40,
                        palette: p,
                        onPressed: _testing ? null : () => _edit(),
                      ),
                    ];
                    return constraints.maxWidth <= 324 ||
                            MediaQuery.textScalerOf(context).scale(12) > 15
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 8,
                            children: actions,
                          )
                        : Row(
                            spacing: 8,
                            children: [
                              for (final child in actions)
                                Expanded(child: child),
                            ],
                          );
                  },
                ),
                if (_error case final error?)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                    child: Text(
                      error,
                      style: TextStyle(fontSize: 12, color: p.colors['danger']),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: sheetActions([
              ActionButton(
                label: _testing ? s.connecting : s.testJumpPath,
                palette: p,
                fontSize: 12,
                onPressed: _testing || _broken || widget.testPath == null
                    ? null
                    : _test,
              ),
              ActionButton(
                label: s.done,
                palette: p,
                primary: true,
                icon: 'check',
                onPressed: _testing ? null : _finish,
              ),
            ]),
          ),
        ],
      ),
    ),
  );
}

class _RouteRail extends CustomPainter {
  const _RouteRail(this.color, this.first, this.last);
  final Color color;
  final bool first, last;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final middle = size.height / 2;
    if (!first) {
      canvas.drawRect(Rect.fromLTWH(44, 0, size.width - 44, .5), paint);
    }
    canvas.drawRect(
      Rect.fromLTRB(
        23.25,
        first ? middle : 0,
        24.75,
        last ? middle : size.height,
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(_RouteRail oldDelegate) =>
      color != oldDelegate.color ||
      first != oldDelegate.first ||
      last != oldDelegate.last;
}
