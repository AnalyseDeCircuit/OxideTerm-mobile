import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../cloud_sync/sync_profile.dart';
import '../cloud_sync/password_sync.dart';
import '../cloud_sync/sync_worker.dart';
import '../cloud_sync/workspace_sync.dart';

import 'package:material_ui/material_ui.dart';

import '../cloud_sync/pull.dart';
import '../cloud_sync/ssh_import.dart';
import '../cloud_sync/storage.dart' show cloudEndpoint;
import '../design/app_palette.dart';
import '../design/components.dart';
import '../design/page_parts.dart';
import '../l10n/generated/app_localizations.dart';
import '../settings/app_settings.dart';
import '../settings/settings_controls.dart';
import '../ssh/credentials.dart';
import '../workspace/ble_profile.dart';
import '../workspace/host_profile.dart';
import '../workspace/mosh_profile.dart';
import '../workspace/workspace.dart';
import 'connection_sheets.dart' show sheetTitle;

part 'cloud_sync_panel.dart';

class CloudPullBody extends StatefulWidget {
  const CloudPullBody({
    super.key,
    required this.settings,
    required this.workspace,
    required this.credentials,
    this.onOpenHosts,
    this.onBindKeys,
  });

  final AppSettings settings;
  final Workspace workspace;
  final Credentials credentials;
  final VoidCallback? onOpenHosts;
  final VoidCallback? onBindKeys;

  @override
  State<CloudPullBody> createState() => _CloudPullBodyState();
}

class _CloudPullBodyState extends State<CloudPullBody> {
  final _fields = {
    for (final field in _SourceField.values) field: TextEditingController(),
  };
  final _revealed = <_SourceField>{};
  final _selection = <String>{};
  final _stagedChoices = <String, String>{};
  CloudProvider _provider = CloudProvider.httpJson;
  CloudAuth _auth = CloudAuth.token;
  List<SshImportCandidate>? _preview;
  CloudPullFailure? _failure;
  CloudSyncWorker? _worker;
  String _space = '';
  int _revision = 0;
  bool _syncDone = false;
  bool _syncMode = false;
  bool _includePasswords = false;
  PasswordPlan? _passwordPlan;
  PasswordImport? _passwordImport;

  void _clearPasswords() {
    _passwordPlan?.clear();
    _passwordPlan = null;
    _passwordImport?.clear();
    _passwordImport = null;
  }

  Future<void> _previewPasswords(CloudSyncWorker worker) async {
    if (!_includePasswords ||
        worker.pending ||
        (worker.preview!['conflicts'] as List).isNotEmpty) {
      return;
    }
    final plan = await PasswordPlan.preview(
      worker,
      widget.workspace,
      widget.credentials,
    );
    if (!mounted) {
      plan.clear();
      return;
    }
    _passwordPlan = plan;
  }

  @override
  void initState() {
    super.initState();
    _restoreSource();
  }

  Future<void> _restoreSource() async {
    try {
      final saved = await SyncProfile.lastSource();
      if (!mounted || saved == null || _touched || _busy) return;
      final provider = CloudProvider.values.byName(saved['provider'] as String);
      final auth = CloudAuth.values.byName(saved['auth'] as String);
      final hint = await SyncProfile.hasPending(
        saved,
        widget.workspace.syncReceipt,
      );
      if (!mounted || _busy || _touched) return;
      setState(() {
        _pendingHint = hint;
        _provider = provider;
        _auth = auth;
        for (final field in [
          _SourceField.endpoint,
          _SourceField.namespace,
          _SourceField.repository,
          _SourceField.branch,
          _SourceField.region,
          _SourceField.bucket,
        ]) {
          _fields[field]!.text = saved[field.name] as String? ?? '';
        }
      });
    } on Exception {
      /* A saved source is optional; manual entry remains available. */
    }
  }

  Future<void> _startSync() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _syncMode = true;
      _touched = true;
      _failure = null;
      _saveFailed = false;
    });
    try {
      final source = _source(), password = _fields[_SourceField.password]!.text;
      if (utf8.encode(password).length < 6) {
        throw CloudPullFailure.shortPassword;
      }
      final profile = await SyncProfile.open(source);
      if (!mounted) {
        profile.key.fillRange(0, profile.key.length, 0);
        return;
      }
      final workspace = widget.workspace;
      _revision = workspace.revision;
      final worker = await CloudSyncWorker.start(
        profile,
        source,
        password,
        workspace.syncReceipt(profile.id),
        localSyncHosts(workspace),
        forwards: localSyncForwards(workspace),
        commands: localSyncQuickCommands(workspace),
        telnets: localSyncTelnets(workspace),
        moshes: localSyncMoshes(workspace),
        bles: localSyncBles(workspace),
      );
      if (!mounted) {
        worker.close();
        return;
      }
      try {
        await _previewPasswords(worker);
        if (mounted) await SyncProfile.remember(source, profile.id);
        if (!mounted) {
          await worker.close();
          return;
        }
        _worker = worker;
        _space = profile.id;
        _stagedChoices.clear();
        _clearCredentials();
      } catch (_) {
        _clearPasswords();
        await worker.close();
        rethrow;
      }
    } catch (e) {
      if (mounted) {
        _failure = e is CloudPullFailure ? e : CloudPullFailure.invalid;
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _syncAction(Future<void> Function() run) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failure = null;
      _saveFailed = false;
    });
    try {
      await run();
    } catch (e) {
      if (mounted) {
        if (e is CloudPullFailure) {
          _failure = e;
        } else {
          _saveFailed = true;
        }
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _stageChoice(String token, String operation) {
    if (_busy) return;
    setState(() => _stagedChoices[token] = operation);
  }

  void _selectPassword(PasswordChange change, PasswordAction choice) {
    if (!_busy) setState(() => change.action = choice);
  }

  Future<void> _confirmSync() async {
    final worker = _worker!, workspace = widget.workspace;
    if (!worker.pending) {
      if (workspace.revision != _revision) throw StateError('Refresh preview');
      final pendingConflicts = ((worker.preview?['conflicts'] as List?) ?? [])
          .cast<Map>();
      for (final c in pendingConflicts) {
        final token = c['token'] as String;
        final operation = _stagedChoices[token];
        if (operation == null) {
          throw StateError('Unresolved conflict');
        }
        await worker.choose(token, operation);
        _stagedChoices.remove(token);
      }
      if (_includePasswords && _passwordPlan == null) {
        // Destination identities may have changed during conflict resolution.
        await _previewPasswords(worker);
        return;
      }
      final p = worker.preview!,
          merged = p['merged'] as Map<String, dynamic>,
          local = p['local'] as Map<String, dynamic>,
          forwards =
              (p['forwards'] as Map?)?.cast<String, dynamic>() ?? const {},
          mergedForwards =
              (forwards['merged'] as Map?)?.cast<String, dynamic>() ?? const {},
          localForwards =
              (forwards['local'] as Map?)?.cast<String, dynamic>() ?? const {},
          commands =
              (p['quick_commands'] as Map?)?.cast<String, dynamic>() ??
              const {},
          mergedCommands =
              (commands['merged'] as Map?)?.cast<String, dynamic>() ?? const {},
          localCommands =
              (commands['local'] as Map?)?.cast<String, dynamic>() ?? const {},
          telnets = (p['telnets'] as Map?)?.cast<String, dynamic>() ?? const {},
          mergedTelnets =
              (telnets['merged'] as Map?)?.cast<String, dynamic>() ?? const {},
          localTelnets =
              (telnets['local'] as Map?)?.cast<String, dynamic>() ?? const {},
          moshes = (p['moshes'] as Map?)?.cast<String, dynamic>() ?? const {},
          mergedMoshes =
              (moshes['merged'] as Map?)?.cast<String, dynamic>() ?? const {},
          localMoshes =
              (moshes['local'] as Map?)?.cast<String, dynamic>() ?? const {},
          bles = (p['bles'] as Map?)?.cast<String, dynamic>() ?? const {},
          mergedBles =
              (bles['merged'] as Map?)?.cast<String, dynamic>() ?? const {},
          localBles =
              (bles['local'] as Map?)?.cast<String, dynamic>() ?? const {};
      final updates = syncUpdates(
        workspace,
        merged,
        merged.keys.where(
          (id) => jsonEncode(merged[id]) != jsonEncode(local[id]),
        ),
      );
      final deleted = (p['deleted'] as List)
          .cast<String>()
          .where(local.containsKey)
          .toSet();
      final forwardUpdates = syncForwardUpdates(
        workspace,
        mergedForwards,
        mergedForwards.keys.where(
          (id) =>
              jsonEncode(mergedForwards[id]) != jsonEncode(localForwards[id]),
        ),
      );
      final deletedForwards = ((forwards['deleted'] as List?) ?? const [])
          .cast<String>()
          .where(localForwards.containsKey)
          .toSet();
      final nextHosts = {
        for (final h in workspace.hosts)
          if (!deleted.contains(h.id)) h.id,
        for (final u in updates) u.host.id,
      };
      final commandUpdates = syncQuickCommandUpdates(
        workspace,
        mergedCommands,
        mergedCommands.keys.where(
          (id) =>
              jsonEncode(mergedCommands[id]) != jsonEncode(localCommands[id]),
        ),
        validHostIds: nextHosts,
      );
      final deletedCommands = ((commands['deleted'] as List?) ?? const [])
          .cast<String>()
          .where(localCommands.containsKey)
          .toSet();
      final telnetUpdates = syncTelnetUpdates(
        workspace,
        mergedTelnets,
        mergedTelnets.keys.where(
          (id) => jsonEncode(mergedTelnets[id]) != jsonEncode(localTelnets[id]),
        ),
      );
      final deletedTelnet = ((telnets['deleted'] as List?) ?? const [])
          .cast<String>()
          .where(localTelnets.containsKey)
          .toSet();
      final moshUpdates = syncMoshUpdates(
        workspace,
        mergedMoshes,
        mergedMoshes.keys.where(
          (id) => jsonEncode(mergedMoshes[id]) != jsonEncode(localMoshes[id]),
        ),
      );
      final deletedMosh = ((moshes['deleted'] as List?) ?? const [])
          .cast<String>()
          .where(localMoshes.containsKey)
          .toSet();
      final bleUpdates = syncBleUpdates(
        workspace,
        mergedBles,
        mergedBles.keys.where(
          (id) => jsonEncode(mergedBles[id]) != jsonEncode(localBles[id]),
        ),
      ).where((update) => update.profile.valid).toList();
      final appliedBles = appliedBleIds(workspace, mergedBles);
      final excludedBles = platformSkippedBleIds(p);
      final deletedBle = ((bles['deleted'] as List?) ?? const [])
          .cast<String>()
          .where(localBles.containsKey)
          .toSet();
      final receipt = const Uuid().v4();
      final plan = _passwordPlan;
      if (plan != null &&
          (!plan.ready ||
              plan.revision != widget.credentials.passwordRevision)) {
        throw StateError('Refresh password choices');
      }
      Future<void> persist() => workspace.applyCloudChanges(
        revision: _revision,
        space: _space,
        transaction: receipt,
        updates: updates,
        deleted: deleted,
        forwardUpdates: forwardUpdates,
        deletedForwards: deletedForwards,
        commandUpdates: commandUpdates,
        deletedCommands: deletedCommands,
        telnetUpdates: telnetUpdates,
        deletedTelnet: deletedTelnet,
        moshUpdates: moshUpdates,
        deletedMosh: deletedMosh,
        bleUpdates: bleUpdates,
        deletedBle: deletedBle,
      );
      try {
        await worker.prepare(
          merged.keys,
          receipt,
          forwardIds: mergedForwards.keys,
          commandIds: mergedCommands.keys,
          telnetIds: mergedTelnets.keys,
          moshIds: mergedMoshes.keys,
          bleIds: appliedBles,
          excludedBleIds: excludedBles,
          passwords: plan?.uploads() ?? const {},
        );
        if (!mounted) return;
        if (plan == null) {
          await persist();
        } else {
          final hosts = {
            for (final h in workspace.hosts)
              if (!deleted.contains(h.id)) h.id: h,
            for (final u in updates) u.host.id: u.host,
          };
          final profiles = {
            for (final m in workspace.moshProfiles)
              if (!deletedMosh.contains(m.id)) m.id: m,
            for (final u in moshUpdates)
              if (u.profile.valid) u.profile.id: u.profile,
          };
          await plan.apply(widget.credentials, [
            for (final h in hosts.values) ...PasswordTarget.forHost(h),
            for (final m in profiles.values)
              ...PasswordTarget.forHost(m.toBootstrapHost(), mosh: true),
          ], persist);
        }
        _clearPasswords();
        await worker.finish(receipt);
      } catch (_) {
        _clearPasswords();
        _includePasswords = false;
        await worker.close();
        _worker = null;
        rethrow;
      }
    }
    if (worker.pending) await worker.upload(allowPasswords: _includePasswords);
    worker.close();
    _worker = null;
    _pendingHint = false;
    _syncDone = true;
  }

  bool _pendingHint = false;
  bool _touched = false;
  bool _busy = false;
  bool _saveFailed = false;
  int _lastAddedCount = 0;

  @override
  void dispose() {
    _clearPasswords();
    _worker?.close();
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String _writeAccessMessage(AppLocalizations s) {
    final scopes = switch (_provider) {
      CloudProvider.dropbox => 'account_info.read · files.metadata.read · files.content.read · files.content.write',
      CloudProvider.oneDrive => 'Files.ReadWrite.AppFolder',
      CloudProvider.googleDrive => 'drive.appdata',
      _ => '',
    };
    return [s.syncWriteAccess, if (scopes.isNotEmpty) scopes].join('\n');
  }

  void _clearFormError() {
    _touched = true;
    if (_failure != null) setState(() => _failure = null);
  }

  Future<void> _load() async {
    FocusScope.of(context).unfocus();
    _touched = true;
    _syncMode = false;
    setState(() {
      _busy = true;
      _failure = null;
      _saveFailed = false;
      _lastAddedCount = 0;
    });
    try {
      final result = await PasswordImport.load(
        _source(),
        _fields[_SourceField.password]!.text,
        _includePasswords,
      );
      if (!mounted) {
        result.clear();
        return;
      }
      // Drop transient secrets and reveal toggles once snapshot decryption finishes.
      setState(() {
        _preview = result.candidates;
        _passwordImport = result;
        _selection.clear();
        _clearCredentials();
      });
    } on CloudPullFailure catch (error) {
      if (mounted) setState(() => _failure = error);
    } on Exception {
      if (mounted) setState(() => _failure = CloudPullFailure.invalid);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  CloudSource _source() {
    String value(_SourceField field) => _fields[field]!.text.trim();
    final endpoint = value(_SourceField.endpoint);
    if (_usesHttpAuth ||
        _provider == CloudProvider.s3 ||
        (_provider == CloudProvider.git && endpoint.isNotEmpty)) {
      cloudEndpoint(endpoint);
    }
    return CloudSource(
      provider: _provider,
      namespace: value(_SourceField.namespace),
      endpoint: endpoint,
      token: _usesHttpAuth && _auth == CloudAuth.basic
          ? _fields[_SourceField.token]!.text
          : value(_SourceField.token),
      auth: _auth,
      username: value(_SourceField.username),
      repository: value(_SourceField.repository),
      branch: value(_SourceField.branch),
      bucket: value(_SourceField.bucket),
      region: value(_SourceField.region),
      accessKey: value(_SourceField.accessKey),
      sessionToken: value(_SourceField.sessionToken),
    );
  }

  Future<void> _apply() async {
    final preview = _preview;
    if (preview == null) return;
    final workspace = widget.workspace;
    final existing = workspace.hosts.map((h) => h.id).toSet();
    final selection = [
      for (final item in preview)
        if (_selection.contains(item.id) &&
            item.host != null &&
            !existing.contains(item.id))
          (host: item.host!, group: item.group),
    ];
    if (selection.isEmpty) return;
    setState(() {
      _busy = true;
      _saveFailed = false;
    });
    try {
      final selected = selection.map((e) => e.host);
      final changes = _passwordImport!.selected(selected);
      final revision = workspace.revision;
      var added = 0;
      Future<void> persist() async {
        added = await workspace.addImportedHosts(selection, revision: revision);
      }

      if (changes.isEmpty) {
        await persist();
      } else {
        await widget.credentials.applyPasswords(
          widget.credentials.passwordRevision,
          changes,
          persist,
          addOnly: true,
        );
      }
      _passwordImport?.forget(selected);
      if (mounted) {
        setState(() {
          _selection.clear();
          _lastAddedCount = added;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _saveFailed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _switchSource() {
    setState(() {
      _clearPasswords();
      _includePasswords = false;
      _pendingHint = _worker?.pending ?? _pendingHint;
      _worker?.close();
      _worker = null;
      _syncDone = false;
      _syncMode = false;
      _preview = null;
      _selection.clear();
      _stagedChoices.clear();
      _failure = null;
      _saveFailed = false;
      _lastAddedCount = 0;
      _revealed.clear();
    });
  }

  bool get _usesHttpAuth =>
      _provider == CloudProvider.httpJson || _provider == CloudProvider.webDav;

  void _clearCredentials() {
    for (final field in const [
      _SourceField.username,
      _SourceField.accessKey,
      _SourceField.token,
      _SourceField.sessionToken,
      _SourceField.password,
    ]) {
      _fields[field]!.clear();
    }
    _revealed.clear();
  }

  Future<T?> _pick<T>(
    AppPalette p,
    String title,
    T? current,
    List<T> options,
    String Function(T) label,
  ) {
    FocusScope.of(context).unfocus();
    return showDesignSheet<T>(
      context,
      palette: p,
      builder: (context) => SheetFrame(
        palette: p,
        transparency: widget.settings.transparency,
        children: [
          sheetTitle(title, p),
          SurfaceGroup(
            palette: p,
            child: Column(
              children: [
                for (final value in options) ...[
                  if (value != options.first) Hairline(palette: p),
                  SettingsRow(
                    title: label(value),
                    trailing: value == current
                        ? DesignIcon('check', color: p.accent)
                        : const SizedBox(width: 16),
                    onTap: () => Navigator.pop(context, value),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickProvider(AppPalette p, AppLocalizations s) async {
    _touched = true;
    final provider = await _pick(
      p,
      s.cloudProvider,
      _provider,
      CloudProvider.values,
      _providerName,
    );
    if (!mounted || provider == null || provider == _provider) return;
    setState(() {
      for (final controller in _fields.values) {
        controller.clear();
      }
      _revealed.clear();
      _failure = null;
      _pendingHint = false;
      _includePasswords = false;
      _provider = provider;
      _auth = provider == CloudProvider.webDav
          ? CloudAuth.basic
          : CloudAuth.token;
    });
  }

  Future<void> _pickAuth(AppPalette p, AppLocalizations s) async {
    _touched = true;
    final auth = await _pick(
      p,
      s.authentication,
      _auth,
      CloudAuth.values,
      (mode) => _authName(s, mode),
    );
    if (!mounted || auth == null || auth == _auth) return;
    setState(() {
      _fields[_SourceField.token]!.clear();
      _fields[_SourceField.username]!.clear();
      _revealed.remove(_SourceField.token);
      _failure = null;
      _pendingHint = false;
      _includePasswords = false;
      _auth = auth;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.settings.palette;
    final s = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: widget.workspace,
      builder: (context, _) {
        final preview = _preview;
        return ListView(
          key: ValueKey((
            _worker != null,
            _worker?.pending,
            _syncDone,
            preview != null,
          )),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (_worker != null || _syncDone)
              ..._buildSyncPanel(context, p, s)
            else if (preview == null)
              ..._buildSourceForm(p, s)
            else
              ..._buildPreviewList(p, s, preview),
          ],
        );
      },
    );
  }

  String? _errorMessage(AppLocalizations s) => switch (_failure) {
    CloudPullFailure.endpoint => s.cloudEndpointError,
    CloudPullFailure.shortPassword => s.cloudPasswordLength,
    CloudPullFailure.configuration => s.cloudInputError,
    CloudPullFailure.network => s.cloudNetworkError,
    CloudPullFailure.server => s.cloudServerError,
    CloudPullFailure.unsupportedOperation => s.cloudUnsupportedOperation,
    CloudPullFailure.authorization =>
      _worker?.pending == true ? _writeAccessMessage(s) : s.cloudAuthError,
    CloudPullFailure.protocol => s.cloudProtocolError,
    CloudPullFailure.unlock => s.cloudUnlockError,
    CloudPullFailure.memory => s.cloudMemoryError,
    CloudPullFailure.invalid => s.cloudInvalidSnapshot,
    null => _saveFailed ? s.cloudSaveError : null,
  };

  List<Widget> _buildSourceForm(AppPalette p, AppLocalizations s) {
    final error = _errorMessage(s);
    final rows = _sourceRows(p, s);
    return [
      SectionLabel(s.cloudSourceTitle, palette: p),
      const SizedBox(height: 6),
      SurfaceGroup(
        palette: p,
        child: Column(
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i != 0) Hairline(palette: p),
              rows[i],
            ],
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
        child: Text(
          [
            if (_provider == CloudProvider.oneDrive ||
                _provider == CloudProvider.googleDrive ||
                _provider == CloudProvider.dropbox)
              s.cloudSameAppNote,
            s.cloudReadOnlyNote,
            if (_includePasswords) s.syncPasswordNote,
          ].join('\n'),
          style: TextStyle(fontSize: 12, height: 1.4, color: p.muted),
        ),
      ),
      if (error != null) ...[
        _banner(
          p: p,
          icon: 'alert',
          text: error,
          foreground: p.colors['danger']!,
          background: p.colors['danger-soft']!,
          border: p.colors['danger']!.withValues(alpha: .35),
        ),
        const SizedBox(height: 12),
      ],
      if (_pendingHint) ...[
        ActionButton(
          label: s.syncResume,
          palette: p,
          primary: true,
          onPressed: _busy ? null : _startSync,
        ),
        const SizedBox(height: 12),
      ],
      ActionButton(
        label: _busy && !_syncMode ? s.cloudLoadingPreview : s.cloudPreview,
        palette: p,
        primary: !_pendingHint,
        onPressed: _busy ? null : _load,
      ),
      _scopeNote(p, s.cloudImportScope),
      if (!_pendingHint) ...[
        const SizedBox(height: 12),
        ActionButton(
          label: _busy && _syncMode ? s.cloudLoadingPreview : s.syncTwoWay,
          palette: p,
          onPressed: _busy ? null : _startSync,
        ),
        _scopeNote(p, s.cloudSyncScope),
      ],
      if (_busy) ...[
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            color: p.accent,
            backgroundColor: p.colors['ui-inset-well'],
            minHeight: 3,
          ),
        ),
      ],
    ];
  }

  Widget _scopeNote(AppPalette p, String text) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
    child: Text(
      text,
      style: TextStyle(fontSize: 12, height: 1.4, color: p.secondary),
    ),
  );

  Widget _passwordSwitch(AppPalette p, AppLocalizations s) => SettingsRow(
    title: s.syncLoginPasswords,
    trailing: CompactSwitch(
      label: s.syncLoginPasswords,
      value: _includePasswords,
      palette: p,
      onChanged: _busy
          ? null
          : (value) => setState(() {
              _touched = true;
              _includePasswords = value;
            }),
    ),
  );

  List<Widget> _sourceRows(AppPalette p, AppLocalizations s) {
    Widget field(
      _SourceField field,
      String label, {
      String? hint,
      TextInputType keyboardType = TextInputType.text,
    }) => FieldRow(
      label: label,
      child: InlineField(
        controller: _fields[field]!,
        label: label,
        hint: hint ?? s.cloudSecretHint,
        palette: p,
        mono: true,
        enabled: !_busy,
        keyboardType: keyboardType,
        textInputAction: TextInputAction.next,
        onChanged: (_) {
          if (_pendingHint &&
              field != _SourceField.username &&
              field != _SourceField.accessKey) {
            setState(() => _pendingHint = false);
          }
          _clearFormError();
        },
      ),
    );
    Widget secret(_SourceField field, String label, {bool optional = false}) {
      return _secretFieldRow(
        p: p,
        s: s,
        label: label,
        controller: _fields[field]!,
        hint: optional ? s.cloudOptional : s.cloudSecretHint,
        revealed: _revealed.contains(field),
        textInputAction: field == _SourceField.password
            ? TextInputAction.done
            : TextInputAction.next,
        onToggle: () => setState(() {
          if (!_revealed.remove(field)) _revealed.add(field);
        }),
        onSubmitted: !_busy && field == _SourceField.password
            ? (_) => _pendingHint ? _startSync() : _load()
            : null,
      );
    }

    Widget picker(String title, String value, VoidCallback onTap) =>
        SettingsRow(
          title: title,
          onTap: _busy ? null : onTap,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  style: TextStyle(color: p.muted),
                ),
              ),
              const SizedBox(width: 6),
              DesignIcon('chevron', size: 14, color: p.muted),
            ],
          ),
        );
    return [
      picker(
        s.cloudProvider,
        _providerName(_provider),
        () => _pickProvider(p, s),
      ),
      if (_usesHttpAuth ||
          _provider == CloudProvider.s3 ||
          _provider == CloudProvider.git)
        field(
          _SourceField.endpoint,
          _provider == CloudProvider.git ? s.cloudApiUrl : s.cloudServerUrl,
          hint: switch (_provider) {
            CloudProvider.git => 'https://api.github.com',
            CloudProvider.webDav => 'https://dav.example.com',
            CloudProvider.s3 => 'https://s3.example.com',
            _ => 'https://sync.example.com',
          },
          keyboardType: TextInputType.url,
        ),
      if (_provider == CloudProvider.git || _provider == CloudProvider.gist)
        field(
          _SourceField.repository,
          _provider == CloudProvider.git ? s.cloudRepository : s.cloudGistId,
          hint: _provider == CloudProvider.git ? 'owner/repo' : null,
        ),
      if (_provider == CloudProvider.git)
        field(_SourceField.branch, s.cloudBranch, hint: 'main'),
      if (_provider == CloudProvider.s3) ...[
        field(_SourceField.bucket, s.cloudBucket),
        field(_SourceField.region, s.cloudRegion, hint: 'auto'),
      ],
      field(
        _SourceField.namespace,
        s.cloudNamespace,
        hint: s.cloudNamespaceHint,
      ),
      if (_usesHttpAuth)
        picker(s.authentication, _authName(s, _auth), () => _pickAuth(p, s)),
      if (_usesHttpAuth && _auth == CloudAuth.basic)
        field(_SourceField.username, s.username),
      if (_provider == CloudProvider.s3) ...[
        field(_SourceField.accessKey, s.cloudAccessKey),
        secret(_SourceField.token, s.cloudSecretKey),
        secret(_SourceField.sessionToken, s.cloudSessionToken, optional: true),
      ] else if (!_usesHttpAuth || _auth != CloudAuth.none)
        secret(
          _SourceField.token,
          _usesHttpAuth && _auth == CloudAuth.basic ? s.password : s.cloudToken,
          optional: _provider == CloudProvider.git,
        ),
      secret(_SourceField.password, s.cloudPassword),
      _passwordSwitch(p, s),
    ];
  }

  Widget _secretFieldRow({
    required AppPalette p,
    required AppLocalizations s,
    required String label,
    required String hint,
    required TextEditingController controller,
    required bool revealed,
    required TextInputAction textInputAction,
    required VoidCallback onToggle,
    ValueChanged<String>? onSubmitted,
  }) => FieldRow(
    label: label,
    child: Row(
      children: [
        Expanded(
          child: InlineField(
            controller: controller,
            label: label,
            hint: hint,
            palette: p,
            mono: true,
            sensitive: true,
            obscure: !revealed,
            enabled: !_busy,
            textInputAction: textInputAction,
            onChanged: (_) => _clearFormError(),
            onSubmitted: onSubmitted,
          ),
        ),
        SmallIconButton(
          icon: 'eye',
          label: s.showSecret,
          color: revealed ? p.accent : p.muted,
          onPressed: _busy ? null : onToggle,
        ),
      ],
    ),
  );

  List<Widget> _buildPreviewList(
    AppPalette p,
    AppLocalizations s,
    List<SshImportCandidate> preview,
  ) {
    final existing = widget.workspace.hosts.map((host) => host.id).toSet();
    final selectableIds = [
      for (final item in preview)
        if (!existing.contains(item.id) && item.host != null) item.id,
    ];
    final validSelectionCount = selectableIds.where(_selection.contains).length;
    final allSelected =
        selectableIds.isNotEmpty && validSelectionCount == selectableIds.length;

    return [
      if (preview.isEmpty)
        EmptySurface(s.cloudNoHosts, palette: p)
      else ...[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  s.cloudPreviewSummary(selectableIds.length, preview.length),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: p.muted,
                  ),
                ),
              ),
              if (selectableIds.isNotEmpty)
                TextAction(
                  allSelected ? s.cloudDeselectAll : s.cloudSelectAll,
                  palette: p,
                  compact: true,
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          if (allSelected) {
                            _selection.removeAll(selectableIds);
                          } else {
                            _selection.addAll(selectableIds);
                          }
                        }),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        SurfaceGroup(
          palette: p,
          child: Column(
            children: [
              for (final (index, item) in preview.indexed) ...[
                if (index != 0) Hairline(palette: p),
                _candidate(item, existing.contains(item.id)),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
          child: Text(
            _includePasswords ? s.syncPasswordNote : s.cloudLocalCredentials,
            style: TextStyle(fontSize: 12, height: 1.4, color: p.muted),
          ),
        ),
      ],
      const SizedBox(height: 12),
      if (_saveFailed) ...[
        _banner(
          p: p,
          icon: 'alert',
          text: s.cloudSaveError,
          foreground: p.colors['danger']!,
          background: p.colors['danger-soft']!,
          border: p.colors['danger']!.withValues(alpha: .35),
        ),
        const SizedBox(height: 12),
      ],
      if (_lastAddedCount > 0) ...[
        _banner(
          p: p,
          icon: 'check',
          text: s.cloudAddedCount(_lastAddedCount),
          foreground: p.accent,
          background: p.colors['accent-soft']!,
          border: p.accent.withValues(alpha: .35),
        ),
        const SizedBox(height: 12),
      ],
      if (_lastAddedCount > 0 && widget.onBindKeys != null) ...[
        ActionButton(
          label: s.bindLocalKey,
          icon: 'key',
          palette: p,
          onPressed: _busy ? null : widget.onBindKeys,
        ),
        const SizedBox(height: 8),
      ],
      if (selectableIds.isNotEmpty) ...[
        ActionButton(
          label: validSelectionCount > 0
              ? s.cloudApplyCount(validSelectionCount)
              : s.cloudApply,
          palette: p,
          primary: true,
          onPressed: _busy || validSelectionCount == 0 ? null : _apply,
        ),
        const SizedBox(height: 8),
      ] else if (_lastAddedCount > 0 && widget.onOpenHosts != null) ...[
        ActionButton(
          label: s.cloudViewHosts,
          palette: p,
          primary: true,
          onPressed: _busy ? null : widget.onOpenHosts,
        ),
        const SizedBox(height: 8),
      ],
      if (selectableIds.isNotEmpty &&
          _lastAddedCount > 0 &&
          widget.onOpenHosts != null) ...[
        ActionButton(
          label: s.cloudViewHosts,
          palette: p,
          onPressed: _busy ? null : widget.onOpenHosts,
        ),
        const SizedBox(height: 8),
      ],
      ActionButton(
        label: s.cloudChangeSource,
        palette: p,
        onPressed: _busy ? null : _switchSource,
      ),
      if (_busy) ...[
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            color: p.accent,
            backgroundColor: p.colors['ui-inset-well'],
            minHeight: 3,
          ),
        ),
      ],
    ];
  }

  Widget _banner({
    required AppPalette p,
    required String icon,
    required String text,
    required Color foreground,
    required Color background,
    required Color border,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: border, width: .5),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: DesignIcon(icon, size: 15, color: foreground),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 12.5, height: 1.4, color: foreground),
          ),
        ),
      ],
    ),
  );

  Widget _candidate(SshImportCandidate item, bool exists) {
    final p = widget.settings.palette;
    final s = AppLocalizations.of(context);
    final host = item.host;
    final hasPassword =
        host != null && !exists && _passwordImport!.hasPassword(host);
    final checked = _selection.contains(item.id);
    final selectable = !_busy && !exists && host != null;
    final dimmed = _busy && !exists;

    final badgeData = exists
        ? (
            label: s.cloudAlreadyOnDevice,
            fg: p.muted,
            bg: p.colors['ui-inset-well']!,
            icon: null as String?,
          )
        : switch (item.block) {
            SshImportBlock.conflict => (
              label: s.cloudConflict,
              fg: p.colors['danger']!,
              bg: p.colors['danger-soft']!,
              icon: 'alert',
            ),
            final reason? => (
              label: switch (reason) {
                SshImportBlock.proxy => s.cloudSkipProxy,
                SshImportBlock.authentication => s.cloudSkipAuth,
                SshImportBlock.sshOptions => s.cloudSkipSsh,
                _ => s.cloudSkipInvalid,
              },
              fg: p.muted,
              bg: p.colors['ui-inset-well']!,
              icon: null as String?,
            ),
            null =>
              item.needsKey
                  ? (
                      label: s.cloudBindKey,
                      fg: p.accent,
                      bg: p.colors['accent-soft']!,
                      icon: 'key',
                    )
                  : null,
          };

    final Widget trailingIndicator;
    if (selectable) {
      trailingIndicator = Icon(
        checked ? Icons.check_circle : Icons.radio_button_unchecked,
        color: checked ? p.accent : p.muted,
        size: 20,
      );
    } else if (exists) {
      trailingIndicator = DesignIcon('check', size: 15, color: p.muted);
    } else if (item.block == SshImportBlock.conflict) {
      trailingIndicator = DesignIcon(
        'alert',
        size: 15,
        color: p.colors['danger'],
      );
    } else {
      trailingIndicator = DesignIcon('alert', size: 15, color: p.muted);
    }

    return Semantics(
      checked: selectable ? checked : null,
      enabled: selectable,
      child: InkWell(
        onTap: !selectable
            ? null
            : () => setState(() {
                if (!_selection.remove(item.id)) _selection.add(item.id);
              }),
        child: Opacity(
          opacity: dimmed ? .65 : 1,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w500,
                          color: exists ? p.secondary : p.ink,
                        ),
                      ),
                      if (host != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          [
                            for (final hop in host.proxyChain)
                              hop.profile.endpoint,
                            host.endpoint,
                          ].join(' → '),
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.35,
                            fontFamily: monoFont(context),
                            color: p.muted,
                          ),
                        ),
                      ],
                      if (item.group != null ||
                          badgeData != null ||
                          hasPassword) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (hasPassword)
                              _pillTag(
                                label: s.password,
                                fg: p.accent,
                                bg: p.colors['accent-soft']!,
                              ),
                            if (item.group case final group?)
                              _pillTag(
                                label: group,
                                fg: p.secondary,
                                bg: p.colors['ui-inset-well']!,
                              ),
                            if (badgeData != null)
                              _pillTag(
                                label: badgeData.label,
                                fg: badgeData.fg,
                                bg: badgeData.bg,
                                icon: badgeData.icon,
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(width: 24, child: Center(child: trailingIndicator)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pillTag({
    required String label,
    required Color fg,
    required Color bg,
    String? icon,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(100),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          DesignIcon(icon, size: 11, color: fg),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: fg,
            ),
          ),
        ),
      ],
    ),
  );
}

enum _SourceField {
  endpoint,
  namespace,
  token,
  password,
  username,
  repository,
  branch,
  bucket,
  region,
  accessKey,
  sessionToken,
}

String _providerName(CloudProvider provider) => switch (provider) {
  CloudProvider.httpJson => 'HTTP JSON',
  CloudProvider.webDav => 'WebDAV',
  CloudProvider.s3 => 'S3 / OSS',
  CloudProvider.git => 'Git',
  CloudProvider.gist => 'GitHub Gist',
  CloudProvider.dropbox => 'Dropbox',
  CloudProvider.oneDrive => 'OneDrive',
  CloudProvider.googleDrive => 'Google Drive',
};

String _authName(AppLocalizations s, CloudAuth auth) => switch (auth) {
  CloudAuth.token => s.cloudToken,
  CloudAuth.basic => s.cloudBasic,
  CloudAuth.none => s.none,
};
