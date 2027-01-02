import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:dartssh2/dartssh2.dart';
import 'package:uuid/uuid.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:intl/intl.dart';
import 'package:xterm/xterm.dart';

import '../design/app_palette.dart';
import '../design/components.dart';
import '../design/page_parts.dart';
import '../design/navigation_dock.dart';
import '../design/motion.dart';
import '../l10n/generated/app_localizations.dart';
import '../settings/app_settings.dart';
import '../settings/biometric_lock.dart';
import '../settings/settings_controls.dart';
import 'theme_picker.dart';
import 'about_page.dart';
import 'cloud_pull_page.dart';
import 'bind_keys_page.dart';
import '../workspace/workspace.dart';
import '../workspace/ble_profile.dart';
import '../workspace/host_profile.dart';
import '../workspace/mosh_profile.dart';
import '../workspace/sftp_bookmark.dart';
import '../workspace/ssh_config_import.dart';
import '../workspace/telnet_profile.dart';
import 'groups_page.dart';
import 'host_editor.dart';
import 'host_menu.dart';
import 'protocol_editors.dart';
import 'ble_editor.dart';
import 'resource_lists.dart';
import 'connection_sheets.dart';
import 'key_sheets.dart';
import 'managed_key_editor.dart';
import '../ssh/android_keep_alive.dart';
import '../ssh/credentials.dart';
import '../ssh/connections.dart';
import '../ssh/known_hosts.dart';
import '../workspace/session_info.dart';
import 'terminal_screen.dart';
import 'highlight_page.dart';
import 'quick_commands.dart';
import '../files/local_files.dart';
import '../files/sftp_transfers.dart';
import 'file_actions.dart';
import 'files_screen.dart';
import 'files_page.dart';
import 'tunnels_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.settings, required this.workspace});
  final AppSettings settings;
  final Workspace workspace;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell>
    with WidgetsBindingObserver
    implements ConnectionPrompts {
  final _known = KnownHosts();
  final _vault = Credentials();
  final _keepAlive = AndroidKeepAlive();
  final _fallbackBiometricGate = BiometricGate();
  late final Future<void> _vaultReady;
  bool _vaultError = false;
  late final SshConnections _connections;
  late final Future<void> _knownReady;
  late final Future<void> _filesReady;
  LocalFiles? _localFiles;
  SftpTransfers? _transfers;
  bool _filesError = false;

  @override
  void initState() {
    super.initState();
    _connections = SshConnections(
      knownHosts: _known,
      credentials: _vault,
      unlockKey: _unlockPrivateKey,
      localFiles: () => _localFiles,
      localizations: () => strings,
      findHost: (id) =>
          widget.workspace.hosts.where((h) => h.id == id).firstOrNull,
    );
    _knownReady = _known.load();
    _vaultReady = _vault.load();
    unawaited(
      _vaultReady.catchError((Object _) {
        _vaultError = true;
        _refresh();
      }),
    );
    _vault.addListener(_refresh);
    _filesReady = _loadFiles();
    // Loading failure is reported when connecting rather than trusting an empty store.
    unawaited(_knownReady.catchError((Object _) {}));
    _connections.addListener(_refresh);
    _known.addListener(_refresh);
    WidgetsBinding.instance.addObserver(this);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _loadFiles() async {
    LocalFiles? pendingLocal;
    SftpTransfers? pendingTransfers;
    try {
      final support = await getApplicationSupportDirectory();
      final cache = await getTemporaryDirectory();
      final local = LocalFiles(
        Directory(p.join(support.path, 'files')),
        scratch: Directory(p.join(cache.path, 'files')),
      );
      pendingLocal = local;
      await local.load();
      if (!mounted) return;
      final transfers = SftpTransfers(
        connections: _connections,
        localFiles: local,
      );
      pendingTransfers = transfers;
      await transfers.load();
      if (!mounted) return;
      _localFiles = local..addListener(_refresh);
      _transfers = transfers..addListener(_refresh);
      pendingLocal = null;
      pendingTransfers = null;
    } catch (_) {
      _filesError = true;
    } finally {
      pendingTransfers?.dispose();
      pendingLocal?.dispose();
    }
    _refresh();
  }

  FileActions get _fileActions =>
      FileActions(context, settings, _transfers!, _localFiles!);

  SftpSession _newSftp(
    HostProfile host, {
    SshConnection? reuse,
    String? password,
    String path = '.',
  }) {
    final session = _connections.createSftp(host, reuse: reuse, path: path);
    if (reuse == null || reuse.status != ConnectionStatus.connected) {
      unawaited(_startConnection(session.connection, password));
    }
    return session;
  }

  Future<void> _openBookmark(SftpBookmark bookmark) async {
    final host = widget.workspace.hosts
        .where((h) => h.id == bookmark.hostId)
        .firstOrNull;
    if (host == null) return;
    final existing = _connections.directories
        .where((sf) => sf.connection.host.id == host.id)
        .firstOrNull;
    if (existing != null) {
      _openSftp(existing);
      if (existing.connection.status == ConnectionStatus.connected &&
          existing.client != null) {
        unawaited(_connections.navigate(existing, bookmark.path));
      } else {
        existing.path = bookmark.path;
        if (existing.connection.status == ConnectionStatus.disconnected) {
          unawaited(_startConnection(existing.connection, null));
        }
      }
      return;
    }
    final reusable = _connections.connections
        .where(
          (c) =>
              c.protocol == SessionProtocol.ssh &&
              c.host.id == host.id &&
              c.status == ConnectionStatus.connected,
        )
        .firstOrNull;
    await _connectSftp(host, reuse: reusable, path: bookmark.path);
  }

  Future<void> _connectSftp(
    HostProfile host, {
    SshConnection? reuse,
    String? password,
    String path = '.',
  }) async {
    await _filesReady;
    if (!mounted) return;
    if (_filesError) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(strings.localStorageFailed)));
      return;
    }
    _openSftp(_newSftp(host, reuse: reuse, password: password, path: path));
  }

  void _openSftp(SftpSession session) => Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => FilesScreen(
        connections: _connections,
        transfers: _transfers!,
        localFiles: _localFiles!,
        session: session,
        settings: settings,
        prompts: this,
        workspace: widget.workspace,
        onNewConnection: _newSftp,
        onTunnels: (connection) =>
            _openTunnels(connection.host, connection, strings.files),
        onTab: (index) {
          Navigator.of(context).popUntil((route) => route.isFirst);
          _switchTab(index);
        },
      ),
    ),
  );

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _connections.checkAll();
  }

  void _syncKeepAlive() {
    if (!mounted) return;
    final activeConnections = _connections.connections
        .where(
          (c) =>
              c.status == ConnectionStatus.connected ||
              c.status == ConnectionStatus.connecting,
        )
        .length;
    final activeStandalone = _connections.sessions
        .where(
          (s) =>
              s.protocol != SessionProtocol.ssh &&
              (s.info.status == ConnectionStatus.connected ||
                  s.info.status == ConnectionStatus.connecting),
        )
        .length;
    final activeTransfers =
        _transfers?.tasks.where((t) => t.active).length ?? 0;
    final total = activeConnections + activeStandalone + activeTransfers;
    final s = AppLocalizations.of(context);
    _keepAlive.sync(
      enabled: settings.androidKeepAlive,
      activeCount: total,
      title: 'OxideTerm',
      body: total > 0 ? s.keepAliveStatus(total) : '',
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _keepAlive.dispose();
    _connections.removeListener(_refresh);
    _transfers?.removeListener(_refresh);
    _transfers?.dispose();
    _localFiles?.removeListener(_refresh);
    _localFiles?.dispose();
    _connections.dispose();
    _vault.removeListener(_refresh);
    _vault.dispose();
    _known.removeListener(_refresh);
    _known.dispose();
    super.dispose();
  }

  TerminalSession _createConnection(
    HostProfile host, {
    String? password,
    Map<String, String> hopPasswords = const {},
  }) {
    final session = _connections.create(host);
    unawaited(_startConnection(session.connection, password, hopPasswords));
    return session;
  }

  Future<void> _startConnection(
    SshConnection connection,
    String? secret, [
    Map<String, String> hopPasswords = const {},
  ]) async {
    try {
      await _knownReady;
      final host = connection.host;
      if (host.authentication == Authentication.key ||
          (resolveJumpPath(
                host,
                (id) =>
                    widget.workspace.hosts.where((h) => h.id == id).firstOrNull,
              )?.any((hop) => hop.authentication == Authentication.key) ??
              false)) {
        await _vaultReady;
      }
      if (!mounted) return;
      final pending = _connections.connect(
        connection,
        this,
        password: secret,
        hopPasswords: hopPasswords,
      );
      secret = null;
      await pending;
    } catch (_) {
      _connections.disconnect(connection);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(strings.saveFailed)));
      }
    } finally {
      secret = null;
    }
  }

  void _openTerminal(TerminalSession session) => Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => TerminalScreen(
        connections: _connections,
        session: session,
        settings: settings,
        workspace: widget.workspace,
        prompts: this,
        onNewConnection: _createConnection,
        onTunnels: (connection) =>
            _openTunnels(connection.host, connection, strings.terminal),
        transfers: _transfers,
        localFiles: _localFiles,
      ),
    ),
  );

  void _connectHost(HostProfile host, [String? secret]) =>
      _openTerminal(_createConnection(host, password: secret));

  void _openTunnels(
    HostProfile host, [
    SshConnection? connection,
    String? backLabel,
  ]) => Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => TunnelsPage(
        host: host,
        connection: connection,
        workspace: widget.workspace,
        connections: _connections,
        settings: settings,
        backLabel: backLabel,
        connect: (connection) => _startConnection(connection, null),
        disconnect: (context, connection) => confirmDisconnect(
          context,
          _connections,
          _transfers,
          connection,
          settings,
        ),
      ),
    ),
  );

  @override
  Future<TrustDecision?> trust(
    KnownHostInfo current,
    KnownHostInfo? previous, {
    JumpStep? step,
  }) async {
    if (!mounted) return null;
    final choice = await showDesignSheet<HostTrustChoice>(
      context,
      palette: palette,
      builder: (ctx) => HostTrustSheet(
        current: current,
        previous: previous,
        pathStep: _stepLabel(step),
        palette: palette,
        transparency: settings.transparency,
        onChoose: (choice) => Navigator.pop(ctx, choice),
      ),
    );
    return switch (choice) {
      HostTrustChoice.once => TrustDecision.once,
      HostTrustChoice.save => TrustDecision.save,
      HostTrustChoice.replace => TrustDecision.replace,
      null => null,
    };
  }

  @override
  Future<(String, bool)?> password(
    HostProfile host, {
    bool canRemember = true,
    JumpStep? step,
  }) async {
    if (!mounted) return null;
    final answer = await showDesignSheet<CredentialAnswer>(
      context,
      palette: palette,
      builder: (ctx) => CredentialSheet(
        target: host.endpoint,
        pathStep: _stepLabel(step),
        palette: palette,
        transparency: settings.transparency,
        canRemember:
            canRemember &&
            widget.workspace.hosts.any(
              (h) =>
                  h.id == host.id ||
                  h.proxyChain.any((hop) => hop.id == host.id),
            ),
        onSubmit: (answer) => Navigator.pop(ctx, answer),
      ),
    );
    return answer == null ? null : (answer.secret, answer.remember);
  }

  Future<(String, bool)?> _unlockPrivateKey(
    PrivateKeyInfo key,
    bool failed,
    bool canRemember,
    JumpStep? step,
  ) async {
    if (!mounted) return null;
    final answer = await showDesignSheet<CredentialAnswer>(
      context,
      palette: palette,
      builder: (ctx) => CredentialSheet(
        target: key.name,
        pathStep: _stepLabel(step),
        keyPassphrase: true,
        canRemember: canRemember,
        algorithm: key.algorithm,
        palette: palette,
        transparency: settings.transparency,
        error: failed ? strings.authenticationFailed : null,
        onSubmit: (value) => Navigator.pop(ctx, value),
      ),
    );
    return answer == null ? null : (answer.secret, answer.remember);
  }

  @override
  Future<List<String>?> challenge(
    HostProfile host,
    SSHUserInfoRequest request,
    int round, {
    JumpStep? step,
  }) async {
    if (!mounted) return null;
    return showDesignSheet<List<String>>(
      context,
      palette: palette,
      builder: (ctx) => KeyboardChallengeSheet(
        title: request.name.isEmpty
            ? strings.keyboardInteractive
            : request.name,
        instructions: request.instruction,
        prompts: [
          for (final prompt in request.prompts)
            ChallengePrompt(prompt.promptText, echo: prompt.echo),
        ],
        round: round,
        pathStep: _stepLabel(step),
        palette: palette,
        transparency: settings.transparency,
        onSubmit: (answers) => Navigator.pop(ctx, answers),
      ),
    );
  }

  String? _stepLabel(JumpStep? step) => step == null
      ? null
      : step.index == step.hopCount
      ? strings.destination
      : strings.jumpHopNumber(step.index + 1);

  int _tab = 0;
  bool _searchOpen = false;
  bool _knownHosts = false;
  String _query = '';
  VoidCallback? _refreshSettingsPage;
  double? _dragTransparency;
  bool _saving = false;
  String? _groupFilter;

  AppSettings get settings => widget.settings;
  AppPalette get palette => settings.palette;
  AppLocalizations get strings => AppLocalizations.of(context);
  List<String> get _titles => [
    strings.hosts,
    strings.files,
    strings.keys,
    strings.settings,
  ];

  void _openGroups() => Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => GroupsPage(
        workspace: widget.workspace,
        palette: palette,
        backLabel: _tab == 3 ? strings.settings : strings.hosts,
        dock: _dock(_titles, closeRoute: true),
      ),
    ),
  );

  List<HostProfile> get _keyOwners => [
    ...widget.workspace.hosts,
    for (final m in widget.workspace.moshProfiles) m.toBootstrapHost(),
  ];

  VoidCallback? get _bindKeys {
    if (_vaultError ||
        widget.workspace
            .unboundTargets(_vault.keys.map((k) => k.id).toSet())
            .isEmpty) {
      return null;
    }
    return () async {
      try {
        await _vaultReady;
      } catch (_) {
        _storageError();
        return;
      }
      if (!mounted) return;
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => BindKeysPage(
            settings: settings,
            workspace: widget.workspace,
            vault: _vault,
            onImport: _openKeyEditor,
          ),
        ),
      );
    };
  }

  Future<void> _openKeyEditor() async {
    try {
      await _vaultReady;
    } catch (_) {
      _storageError();
      return;
    }
    if (!mounted) return;
    await showDesignSheet<void>(
      context,
      palette: palette,
      dismissible: false,
      builder: (_) => ManagedKeyEditor(credentials: _vault, settings: settings),
    );
  }

  void _storageError() {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(strings.secureStorageFailed)));
    }
  }

  Future<void> _keyDetails(PrivateKeyInfo key) => showDesignSheet<void>(
    context,
    palette: palette,
    builder: (ctx) => ListenableBuilder(
      listenable: _vault,
      builder: (_, _) {
        final current = _vault.keys.where((k) => k.id == key.id).firstOrNull;
        if (current == null) return const SizedBox.shrink();
        Future<void> write(
          Future<void> Function() action, {
          bool close = false,
        }) async {
          try {
            await action();
            if (close && ctx.mounted) Navigator.pop(ctx);
          } catch (_) {
            _storageError();
          }
        }

        return KeyDetailsSheet(
          keyInfo: current,
          onCopyPublicKey: () =>
              Clipboard.setData(ClipboardData(text: _vault.publicKey(key.id))),
          affectedHosts: _keyOwners
              .where((h) => h.referencesKey(key.id))
              .toList(),
          palette: palette,
          transparency: settings.transparency,
          onRename: (name) => write(() => _vault.rename(key.id, name)),
          onClearPassphrase: () => write(() => _vault.clearPassphrase(key.id)),
          onDelete: () => write(() => _vault.remove(key.id), close: true),
        );
      },
    ),
  );

  Future<void> _openHostEditor([HostProfile? host]) async {
    var saved = false;
    try {
      if (host != null) saved = await _vault.password(host) != null;
    } catch (_) {
      _storageError();
      return;
    }
    if (!mounted) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => ListenableBuilder(
          listenable: _vault,
          builder: (_, _) => HostEditor(
            workspace: widget.workspace,
            palette: palette,
            host: host,
            keys: _vault.keys,
            credentials: _vault,
            passwordSaved: saved,
            transparency: settings.transparency,
            readPassword: (host) async => await _vault.password(host) != null,
            onSaveHopPasswords: (before, hops, drafts) async {
              for (final hop in before) {
                if (!hops.any((current) => current.id == hop.id)) {
                  await _vault.savePassword(hop.profile, null);
                }
              }
              for (final hop in hops) {
                final draft = drafts[hop.id];
                if (draft == null) continue;
                if (!draft.remember) {
                  await _vault.savePassword(hop.profile, null);
                } else if (draft.secret case final secret?) {
                  await _vault.savePassword(hop.profile, secret);
                } else if (await _vault.password(hop.profile) == null) {
                  await _vault.savePassword(hop.profile, null);
                }
              }
            },
            onTestPath:
                (
                  target,
                  password,
                  hopPasswords,
                  ignoreSavedPasswords,
                  active,
                ) async {
                  try {
                    await _knownReady;
                    await _vaultReady;
                    if (!mounted || !active()) {
                      return (ConnectionFailure.cancelled, null);
                    }
                    return await _connections.testPath(
                      target,
                      this,
                      password: password,
                      hopPasswords: hopPasswords,
                      ignoreSavedPasswords: ignoreSavedPasswords,
                      active: active,
                    );
                  } catch (_) {
                    return (ConnectionFailure.storage, null);
                  }
                },
            onSaveCredentials: (profile, secret, remember) async {
              if (!remember) {
                await _vault.savePassword(profile, null);
              } else if (secret != null) {
                await _vault.savePassword(profile, secret);
              } else {
                final saved = await _vault.password(profile);
                if (saved == null ||
                    (saved.isEmpty && !profile.useEmptyPassword)) {
                  await _vault.savePassword(profile, null);
                }
              }
            },
            onImportKey: _openKeyEditor,
            onConnectTelnet: _connectTelnet,
            onConnectMosh: _connectMosh,
            onConnectBle: _connectBle,
            onConnectWithPath: (host, password, hopPasswords) => _openTerminal(
              _createConnection(
                host,
                password: password,
                hopPasswords: hopPasswords,
              ),
            ),
            groupDock: _dock(_titles, closeRoute: true),
          ),
        ),
      ),
    );
  }

  void _manageHost(HostProfile host) => showDesignSheet<void>(
    context,
    palette: palette,
    builder: (sheetContext) => HostMenuSheet(
      host: host,
      workspace: widget.workspace,
      palette: palette,
      transparency: settings.transparency,
      onTerminal: () {
        Navigator.pop(sheetContext);
        _connectHost(host);
      },
      onMosh: () {
        Navigator.pop(sheetContext);
        _connectHostWithMosh(host);
      },
      onSftp: () {
        Navigator.pop(sheetContext);
        _connectSftp(host);
      },
      onTunnels: () {
        Navigator.pop(sheetContext);
        _openTunnels(host);
      },
      onEdit: () {
        Navigator.pop(sheetContext);
        _openHostEditor(host);
      },
      onRemove: (host) async {
        final rules = widget.workspace.tunnelRules
            .where((rule) => rule.hostId == host.id)
            .toList();
        await _vault.savePassword(host, null);
        for (final hop in host.proxyChain) {
          await _vault.savePassword(hop.profile, null);
        }
        await widget.workspace.removeHost(host.id);
        for (final rule in rules) {
          _connections.forgetInactiveTunnel(host.id, rule.id);
        }
      },
    ),
  );

  void _connectTelnet(TelnetProfile profile) =>
      _openTerminal(_connections.openTelnet(profile));

  void _connectMosh(MoshProfile profile) =>
      _openTerminal(_connections.openMosh(profile, this));

  void _connectBle(BleProfile profile) {
    if (profile.needsBinding) {
      _openBleEditor(profile);
      return;
    }
    final session = _connections.openBle(profile);
    if (session == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(strings.bleDeviceAlreadyOpen)));
      return;
    }
    _openTerminal(session);
  }

  void _connectHostWithMosh(HostProfile host) {
    if (host.jumpHostId != null || host.proxyChain.isNotEmpty) {
      showDesignSheet<void>(
        context,
        palette: palette,
        builder: (sheetContext) => SheetFrame(
          palette: palette,
          transparency: settings.transparency,
          children: [
            sheetTitle(host.name, palette, badge: 'Mosh'),
            sheetNote(strings.moshJumpUnsupported, palette),
            sheetActions([
              ActionButton(
                label: strings.cancel,
                palette: palette,
                height: 40,
                onPressed: () => Navigator.pop(sheetContext),
              ),
              ActionButton(
                label: strings.switchToSsh,
                palette: palette,
                primary: true,
                height: 40,
                icon: 'terminal',
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _connectHost(host);
                },
              ),
            ]),
          ],
        ),
      );
      return;
    }
    _connectMosh(
      MoshProfile(
        id: host.id,
        name: host.name,
        address: host.address,
        sshPort: host.port,
        username: host.username,
        authentication: host.authentication,
        groupId: host.groupId,
        keyId: host.keyId,
        useEmptyPassword: host.useEmptyPassword,
      ),
    );
  }

  Future<void> _openTelnetEditor(TelnetProfile profile) => Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => TelnetEditor(
        workspace: widget.workspace,
        palette: palette,
        profile: profile,
        onConnect: _connectTelnet,
        transparency: settings.transparency,
      ),
    ),
  );

  Future<void> _openMoshEditor(MoshProfile profile) => Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => ListenableBuilder(
        listenable: _vault,
        builder: (_, _) => MoshEditor(
          workspace: widget.workspace,
          palette: palette,
          profile: profile,
          keys: _vault.keys,
          onConnect: _connectMosh,
          transparency: settings.transparency,
        ),
      ),
    ),
  );

  Future<void> _openBleEditor(BleProfile profile) => Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => BleEditor(
        workspace: widget.workspace,
        palette: palette,
        profile: profile,
        onConnect: _connectBle,
      ),
    ),
  );

  void _manageBle(BleProfile profile) => showDesignSheet<void>(
    context,
    palette: palette,
    builder: (sheetContext) => ProtocolProfileMenuSheet(
      title: profile.name,
      badge: 'BLE',
      groupId: profile.groupId,
      workspace: widget.workspace,
      palette: palette,
      transparency: settings.transparency,
      onAssignGroup: (groupId) =>
          widget.workspace.saveBleProfile(profile.withGroup(groupId)),
      onTerminal: () {
        Navigator.pop(sheetContext);
        _connectBle(profile);
      },
      onEdit: () {
        Navigator.pop(sheetContext);
        var latest = profile;
        for (final candidate in widget.workspace.bleProfiles) {
          if (candidate.id == profile.id) {
            latest = candidate;
            break;
          }
        }
        _openBleEditor(latest);
      },
      onRemove: () => widget.workspace.removeBleProfile(profile.id),
    ),
  );

  void _manageTelnet(TelnetProfile profile) => showDesignSheet<void>(
    context,
    palette: palette,
    builder: (sheetContext) => ProtocolProfileMenuSheet(
      title: profile.name,
      badge: 'Telnet',
      groupId: profile.groupId,
      workspace: widget.workspace,
      palette: palette,
      transparency: settings.transparency,
      onAssignGroup: (groupId) =>
          widget.workspace.saveTelnetProfile(profile.withGroup(groupId)),
      onTerminal: () {
        Navigator.pop(sheetContext);
        _connectTelnet(profile);
      },
      onEdit: () {
        Navigator.pop(sheetContext);
        _openTelnetEditor(profile);
      },
      onRemove: () => widget.workspace.removeTelnetProfile(profile.id),
    ),
  );

  void _manageMosh(MoshProfile profile) => showDesignSheet<void>(
    context,
    palette: palette,
    builder: (sheetContext) => ProtocolProfileMenuSheet(
      title: profile.name,
      badge: 'Mosh',
      groupId: profile.groupId,
      workspace: widget.workspace,
      palette: palette,
      transparency: settings.transparency,
      onAssignGroup: (groupId) =>
          widget.workspace.saveMoshProfile(profile.withGroup(groupId)),
      onTerminal: () {
        Navigator.pop(sheetContext);
        _connectMosh(profile);
      },
      onEdit: () {
        Navigator.pop(sheetContext);
        _openMoshEditor(profile);
      },
      onRemove: () async {
        await _vault.savePassword(profile.toBootstrapHost(), null);
        await widget.workspace.removeMoshProfile(profile.id);
      },
    ),
  );

  void _quickConnect({bool sftp = false}) => showDesignSheet<void>(
    context,
    palette: palette,
    builder: (sheetContext) => QuickConnectSheet(
      palette: palette,
      transparency: settings.transparency,
      sftp: sftp,
      keys: _vault.keys,
      onConnect: (request) {
        try {
          final parts = request.uri
              .trim()
              .replaceFirst(RegExp(r'^ssh\s+'), '')
              .split(RegExp(r'\s+-p\s+'));
          final uri = Uri.parse(
            parts.first.contains('://') ? parts.first : 'ssh://${parts.first}',
          );
          if (!(uri.scheme == 'ssh' || (sftp && uri.scheme == 'sftp')) ||
              uri.host.isEmpty ||
              parts.length > 2) {
            throw const FormatException();
          }
          final port = parts.length == 2
              ? int.parse(parts[1])
              : uri.hasPort
              ? uri.port
              : 22;
          if (port < 1 || port > 65535) throw const FormatException();
          final credentials = uri.userInfo.split(':');
          final host = HostProfile(
            id: const Uuid().v4(),
            name: uri.host,
            address: uri.host,
            port: port,
            username: credentials.first.isEmpty
                ? 'root'
                : Uri.decodeComponent(credentials.first),
            authentication: request.authentication,
            keyId: request.keyId,
          );
          final secret = credentials.length > 1
              ? Uri.decodeComponent(credentials.sublist(1).join(':'))
              : null;
          Navigator.pop(sheetContext);
          if (sftp) {
            _connectSftp(
              host,
              password: secret,
              path: uri.path.isEmpty ? '.' : Uri.decodeComponent(uri.path),
            );
          } else {
            _connectHost(host, secret);
          }
        } on FormatException {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(strings.addressRequired)));
        }
      },
    ),
  );

  Future<void> _toggleBiometricLock(bool value) async {
    if (_saving) return;
    final gate = BiometricGate.maybeOf(context) ?? _fallbackBiometricGate;
    final result = await gate.verify(strings.biometricPromptReason);
    if (!mounted) return;
    switch (result) {
      case BiometricResult.authenticated:
        await _save(() => settings.setBiometricLock(value));
      case BiometricResult.unavailable:
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.biometricUnavailable)));
      case BiometricResult.failed:
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(strings.biometricFailed)));
    }
  }

  Future<void> _save(Future<void> Function() operation) async {
    if (_saving) return;
    setState(() => _saving = true);
    _refreshSettingsPage?.call();
    try {
      await operation();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(strings.saveFailed)));
      }
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
          _dragTransparency = null;
        });
        _refreshSettingsPage?.call();
      }
    }
  }

  void _switchTab(int index) {
    FocusScope.of(context).unfocus();
    setState(() {
      _tab = index;
      _searchOpen = false;
      _query = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    _syncKeepAlive();
    final titles = [
      strings.hosts,
      strings.files,
      strings.keys,
      strings.settings,
    ];
    final title = titles[_tab];
    final wide = isWideLayout(context);
    final mainColumn = ContentTransition(
      identity: _tab,
      child: Column(
        children: [
          _header(title),
          ContentSizeTransition(
            alignment: Alignment.topCenter,
            child: _searchOpen
                ? _search()
                : const SizedBox(width: double.infinity),
          ),
          Expanded(
            child: _tab == 2
                ? ContentTransition(identity: _knownHosts, child: _body())
                : _body(),
          ),
        ],
      ),
    );
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _switchTab(0);
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: palette.brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: Scaffold(
          body: SafeArea(
            child: wide
                ? Row(
                    children: [
                      _wideSidebar(titles),
                      VerticalDivider(
                        width: .5,
                        thickness: .5,
                        color: palette.hairline,
                      ),
                      Expanded(
                        child: _tab == 3
                            ? _wideSettingsSplit(title)
                            : Stack(
                                children: [
                                  WideContentFrame(child: mainColumn),
                                  if (_tab == 1 &&
                                      _transfers != null &&
                                      _transfers!.tasks.isNotEmpty)
                                    PositionedDirectional(
                                      start: 16,
                                      end: 16,
                                      bottom: 16,
                                      child: WideContentFrame(
                                        child: _hubTransfer(),
                                      ),
                                    ),
                                ],
                              ),
                      ),
                    ],
                  )
                : Stack(
                    children: [
                      mainColumn,
                      if (MediaQuery.viewInsetsOf(context).bottom == 0)
                        DockVignette(palette: palette),
                      if (_tab == 1 &&
                          _transfers != null &&
                          _transfers!.tasks.isNotEmpty)
                        PositionedDirectional(
                          start: 16,
                          end: 16,
                          bottom: 72,
                          child: _hubTransfer(),
                        ),
                      if (MediaQuery.viewInsetsOf(context).bottom == 0)
                        PositionedDirectional(
                          start: 12,
                          end: 12,
                          bottom: 16,
                          child: _dock(titles),
                        ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _wideSidebar(List<String> titles) {
    const icons = ['server', 'folder', 'key', 'sliders'];
    final activeTerminals = _connections.sessions;
    final activeDirs = _connections.directories;
    return SizedBox(
      key: const ValueKey('wide-navigation-sidebar'),
      width: 236,
      child: ColoredBox(
        color: palette.surface.withValues(alpha: .65),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'OxideTerm',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: palette.ink,
                      ),
                    ),
                  ),
                  if (_tab == 0 || _tab == 2)
                    SmallIconButton(
                      icon: 'plus',
                      label: _tab == 0 ? strings.newHost : strings.importKey,
                      onPressed: _tab == 0 ? _openHostEditor : _openKeyEditor,
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Column(
                children: [
                  for (var i = 0; i < titles.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: InkWell(
                        onTap: () => _switchTab(i),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          height: 40,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: _tab == i
                                ? palette.colors['accent-soft']
                                : null,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              DesignIcon(
                                icons[i],
                                size: 17,
                                color: _tab == i
                                    ? palette.accent
                                    : palette.secondary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  titles[i],
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: _tab == i
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                    color: _tab == i
                                        ? palette.accent
                                        : palette.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (activeTerminals.isNotEmpty || activeDirs.isNotEmpty) ...[
              const SizedBox(height: 8),
              Hairline(palette: palette),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 16),
                  children: [
                    if (activeTerminals.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                        child: Text(
                          strings.activeTerminals,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: palette.muted,
                          ),
                        ),
                      ),
                      for (final session in activeTerminals)
                        _sidebarSessionRow(
                          title: session.connection.host.name,
                          connected:
                              session.connection.status ==
                              ConnectionStatus.connected,
                          icon: 'terminal',
                          onTap: () => _openTerminal(session),
                          onClose: () => _connections.closeSession(session),
                        ),
                    ],
                    if (activeDirs.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
                        child: Text(
                          strings.openSftp,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: palette.muted,
                          ),
                        ),
                      ),
                      for (final sf in activeDirs)
                        _sidebarSessionRow(
                          title: sf.connection.host.name,
                          subtitle: sf.path,
                          connected:
                              sf.connection.status ==
                              ConnectionStatus.connected,
                          icon: 'folder',
                          onTap: () => _openSftp(sf),
                          onClose: () => _connections.closeSftp(sf),
                        ),
                    ],
                  ],
                ),
              ),
            ] else
              const Spacer(),
          ],
        ),
      ),
    );
  }

  Widget _sidebarSessionRow({
    required String title,
    String? subtitle,
    required bool connected,
    required String icon,
    required VoidCallback onTap,
    required VoidCallback onClose,
  }) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(10),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: palette.colors[connected ? 'ok' : 'warn'],
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          DesignIcon(icon, size: 14, color: palette.muted),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: palette.ink),
                ),
                if (subtitle != null)
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontFamily: monoFont(context),
                      color: palette.muted,
                    ),
                  ),
              ],
            ),
          ),
          SmallIconButton(
            icon: 'close',
            width: 24,
            iconSize: 12,
            label: strings.close,
            onPressed: onClose,
          ),
        ],
      ),
    ),
  );

  Widget _header(String title) => Padding(
    padding: const EdgeInsetsDirectional.only(start: 12, end: 16),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(
        children: [
          Expanded(
            child: _tab == 0
                ? SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        FilterChipButton(
                          label: strings.all,
                          selected: _groupFilter == null,
                          palette: palette,
                          onPressed: () => setState(() {
                            _query = '';
                            _groupFilter = null;
                          }),
                        ),
                        for (final group in widget.workspace.groups)
                          FilterChipButton(
                            label: group.name,
                            selected: _groupFilter == group.id,
                            palette: palette,
                            onPressed: () =>
                                setState(() => _groupFilter = group.id),
                          ),
                        SmallIconButton(
                          icon: 'edit',
                          label: strings.groups,
                          onPressed: _openGroups,
                        ),
                      ],
                    ),
                  )
                : _tab == 2
                ? SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        FilterChipButton(
                          label: strings.privateKeys(_vault.keys.length),
                          selected: !_knownHosts,
                          palette: palette,
                          onPressed: () => setState(() => _knownHosts = false),
                        ),
                        FilterChipButton(
                          label: strings.knownHosts(_known.entries.length),
                          selected: _knownHosts,
                          palette: palette,
                          onPressed: () => setState(() => _knownHosts = true),
                        ),
                      ],
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -.408,
                      ),
                    ),
                  ),
          ),
          if (_tab < 2)
            SmallIconButton(
              icon: _searchOpen ? 'close' : 'search',
              label: _searchOpen
                  ? strings.closeSearch
                  : _tab == 0
                  ? strings.searchHosts
                  : strings.searchFiles,
              onPressed: () => setState(() {
                _searchOpen = !_searchOpen;
                _query = '';
              }),
            ),
          if (_tab < 2)
            SmallIconButton(
              icon: 'bolt',
              label: _tab == 0 ? strings.quickConnect : strings.quickSftp,
              onPressed: () => _quickConnect(sftp: _tab == 1),
            ),
        ],
      ),
    ),
  );

  Widget _search() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
    child: TextField(
      autofocus: true,
      onChanged: (value) => setState(() => _query = value),
      style: const TextStyle(fontSize: 13),
      decoration: InputDecoration(
        hintText: _tab == 0 ? strings.searchHint : strings.fileSearchHint,
        hintStyle: TextStyle(color: palette.muted, fontSize: 13),
        filled: true,
        fillColor: palette.surface,
        isDense: true,
        contentPadding: const EdgeInsets.all(12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    ),
  );

  Widget _body() {
    return switch (_tab) {
      0 => HostsBody(
        hosts: widget.workspace.hosts,
        telnetProfiles: widget.workspace.telnetProfiles,
        moshProfiles: widget.workspace.moshProfiles,
        bleProfiles: widget.workspace.bleProfiles,
        groups: widget.workspace.groups,
        palette: palette,
        query: _query,
        groupId: _groupFilter,
        onAddHost: _openHostEditor,
        onSync: () => _openSettingsPage('cloud-pull'),
        onManage: _manageHost,
        onConnectTelnet: _connectTelnet,
        onManageTelnet: _manageTelnet,
        onConnectMosh: _connectMosh,
        onManageMosh: _manageMosh,
        onConnectBle: _connectBle,
        onManageBle: _manageBle,
        sessions: _connections.sessions.map((s) => s.info).toList(),
        tunnels: [
          for (final connection in _connections.connections)
            for (final tunnel in connection.tunnels)
              if (tunnel.active || tunnel.status == TunnelStatus.interrupted)
                ResourceRow(
                  name: tunnel.rule.label,
                  detail: tunnelDetail(tunnel.rule),
                  badge: connection.host.name,
                  icon: 'server',
                  palette: palette,
                  height: 58,
                  active: tunnel.status == TunnelStatus.running,
                  warning:
                      tunnel.status != TunnelStatus.running ||
                      tunnel.failure != null,
                  onTap: () =>
                      _openTunnels(connection.host, connection, strings.hosts),
                ),
        ],
        onConnect: _connectHost,
        onSession: (info) => _openTerminal(
          _connections.sessions.firstWhere((s) => s.id == info.id),
        ),
        onCloseSession: (info) => _connections.closeSession(
          _connections.sessions.firstWhere((s) => s.id == info.id),
        ),
      ),
      1 => FilesHubBody(
        palette: palette,
        hosts: widget.workspace.hosts,
        bookmarks: widget.workspace.sftpBookmarks,
        onOpenBookmark: _openBookmark,
        onRemoveBookmark: (b) =>
            unawaited(widget.workspace.removeSftpBookmark(b.id)),
        query: _query,
        sessions: _transfers == null
            ? const []
            : _connections.directories
                  .map(
                    (sf) =>
                        directoryInfo(context, sf, _connections, _transfers!),
                  )
                  .toList(),
        reusable: _connections.connections
            .where(
              (c) =>
                  c.protocol == SessionProtocol.ssh &&
                  c.status == ConnectionStatus.connected &&
                  !_connections.directories.any((sf) => sf.connection == c),
            )
            .map(
              (c) => ConnectionInfo(
                id: c.id,
                host: c.host,
                status: c.status,
                path: '.',
              ),
            )
            .toList(),
        onSession: (info) => _openSftp(
          _connections.directories.firstWhere((sf) => sf.id == info.id),
        ),
        onClose: (info) => _connections.closeSftp(
          _connections.directories.firstWhere((sf) => sf.id == info.id),
        ),
        onReuse: (info) => _connectSftp(
          info.host,
          reuse: _connections.connections.firstWhere((c) => c.id == info.id),
        ),
        onHost: (host) => _connectSftp(host),
        staged:
            _localFiles?.files
                .map(
                  (f) => StagedFileInfo(
                    id: f.id,
                    name: f.name,
                    source: f.source,
                    size: fileSize(context, f.size),
                    time: DateFormat.yMd(
                      Localizations.localeOf(context).toString(),
                    ).add_Hm().format(f.created),
                  ),
                )
                .toList() ??
            const [],
        onStagedFile: (info) => _fileActions.localFile(
          _localFiles!.files.firstWhere((f) => f.id == info.id),
        ),
        onShare: (info) => _fileActions.share(
          _localFiles!.files.firstWhere((f) => f.id == info.id),
        ),
        error: _filesError || _transfers?.restoreFailed == true
            ? strings.localStorageFailed
            : null,
      ),
      2 => KeysBody(
        palette: palette,
        keys: _vault.keys,
        onKey: _keyDetails,
        error: _vaultError && !_knownHosts ? strings.secureStorageFailed : null,
        known: _knownHosts,
        knownHosts: _known.entries,
        onKnownHost: (host) => showDesignSheet<void>(
          context,
          palette: palette,
          builder: (ctx) => KnownHostSheet(
            host: host,
            palette: palette,
            transparency: settings.transparency,
            onRemove: () async {
              await _known.remove(host);
              if (ctx.mounted) Navigator.pop(ctx);
            },
          ),
        ),
        hosts: _keyOwners,
        onBindKeys: _bindKeys,
      ),
      _ => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
        children: _settingsRows(),
      ),
    };
  }

  Widget _hubTransfer() {
    final tasks = _transfers!.tasks;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (tasks.length > 1)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextAction(
              '${strings.transferQueue} · ${tasks.length}',
              palette: palette,
              onPressed: _showTransferQueue,
            ),
          ),
        _taskStrip(context, visibleTransfer(tasks)!),
      ],
    );
  }

  Future<void> _showTransferQueue() => showDesignSheet<void>(
    context,
    palette: palette,
    builder: (sheet) => ListenableBuilder(
      listenable: _transfers!,
      builder: (context, _) => SheetFrame(
        palette: palette,
        transparency: settings.transparency,
        children: [
          sheetTitle(strings.transferQueue, palette),
          for (final task in _transfers!.tasks)
            _taskStrip(context, task, closeSheet: () => Navigator.pop(sheet)),
        ],
      ),
    ),
  );

  Widget _taskStrip(
    BuildContext context,
    FileTransfer task, {
    VoidCallback? closeSheet,
  }) {
    void open() {
      closeSheet?.call();
      final path = p.posix.dirname(task.remotePath);
      final directory = _connections.directories
          .where((sf) => sf.connection == task.connection && sf.path == path)
          .firstOrNull;
      if (directory != null) {
        _openSftp(directory);
        if (task.connection.status == ConnectionStatus.disconnected) {
          unawaited(_startConnection(task.connection, null));
        }
      } else {
        _connectSftp(task.connection.host, reuse: task.connection, path: path);
      }
    }

    return TransferStrip(
      transfer: transferInfo(context, task)!,
      detail: task.restored || closeSheet != null
          ? '${task.connection.host.name} · ${p.posix.dirname(task.remotePath)}'
          : null,
      connected: task.connection.status == ConnectionStatus.connected,
      palette: palette,
      transparency: settings.transparency,
      onCancel: () => _transfers!.cancel(task),
      onRestart: () => _fileActions.retryTransfer(task),
      onResume: !task.canResume ? null : () => _transfers!.resume(task),
      onOpen: open,
      onReconnect: task.connection.status == ConnectionStatus.disconnected
          ? open
          : null,
    );
  }

  String _cursorName(TerminalCursorType type) => switch (type) {
    TerminalCursorType.block => strings.cursorBlock,
    TerminalCursorType.underline => strings.cursorUnderline,
    TerminalCursorType.verticalBar => strings.cursorBar,
  };

  Future<void> _pickCursor() async {
    final type = await showDesignSheet<TerminalCursorType>(
      context,
      palette: palette,
      builder: (sheetContext) => SheetFrame(
        palette: palette,
        transparency: settings.transparency,
        children: [
          sheetTitle(strings.cursorStyle, palette),
          SurfaceGroup(
            palette: palette,
            child: Column(
              children: [
                for (final type in TerminalCursorType.values) ...[
                  if (type != TerminalCursorType.values.first) _divider(),
                  SettingsRow(
                    title: _cursorName(type),
                    trailing: settings.cursorType == type
                        ? DesignIcon('check', color: palette.accent)
                        : const SizedBox(width: 16),
                    onTap: () => Navigator.pop(sheetContext, type),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    if (type != null && mounted) {
      await _save(() => settings.setCursorType(type));
    }
  }

  List<Widget> _settingsRows() => [
    SurfaceGroup(
      palette: palette,
      child: Column(
        children: [
          SettingsRow(
            title: strings.appearance,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final color in [
                  palette.background,
                  palette.accent,
                  palette.colors['ok']!,
                ])
                  Container(
                    width: 9,
                    height: 9,
                    margin: const EdgeInsetsDirectional.only(end: 3),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                const SizedBox(width: 5),
                Flexible(child: _value(palette.name)),
              ],
            ),
            onTap: () => _openSettingsPage('theme'),
          ),
          _divider(),
          SettingsRow(
            title: strings.terminalFont,
            trailing: _value(
              AppSettings.fontLabel(settings.font),
              fontFamily: settings.font,
            ),
            onTap: () => _openSettingsPage('font'),
          ),
          _divider(),
          SettingsRow(
            title: strings.terminalFontSize,
            trailing: Container(
              height: 32,
              decoration: BoxDecoration(
                color: palette.colors['ui-inset-well'],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _fontStep(-1, strings.decreaseFont),
                  NumericSettingInput(
                    value: settings.fontSize,
                    min: 8,
                    max: 32,
                    unit: 'px',
                    embedded: true,
                    label: strings.terminalFontSize,
                    palette: palette,
                    onSubmitted: (value) =>
                        _save(() => settings.setFontSize(value)),
                    onInvalid: () => _invalidNumber(8, 32),
                  ),
                  _fontStep(1, strings.increaseFont),
                ],
              ),
            ),
          ),
          _divider(),
          SettingsRow(
            title: strings.cursorStyle,
            trailing: _value(_cursorName(settings.cursorType)),
            onTap: _saving ? null : _pickCursor,
          ),
          _divider(),
          SettingsRow(
            title: strings.cursorBlink,
            trailing: CompactSwitch(
              value: settings.cursorBlink,
              label: strings.cursorBlink,
              palette: palette,
              onChanged: _saving
                  ? null
                  : (value) => _save(() => settings.setCursorBlink(value)),
            ),
          ),
          _divider(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        strings.glassTransparency,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    NumericSettingInput(
                      value: (_dragTransparency ?? settings.transparency) * 100,
                      min: 0,
                      max: 100,
                      unit: '%',
                      label: strings.glassTransparency,
                      palette: palette,
                      onSubmitted: (value) =>
                          _save(() => settings.setTransparency(value / 100)),
                      onInvalid: () => _invalidNumber(0, 100),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 28,
                  child: Row(
                    children: [
                      Text(
                        strings.percent(0),
                        style: TextStyle(
                          fontSize: 12,
                          fontFamily: settings.font,
                          color: palette.muted,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 4,
                            thumbColor: palette.colors['control-knob'],
                            activeTrackColor: palette.accent,
                            inactiveTrackColor: palette.hairline,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 10,
                              elevation: 0,
                              pressedElevation: 0,
                            ),
                            overlayShape: SliderComponentShape.noOverlay,
                            trackShape: const FullWidthSliderTrack(),
                            padding: EdgeInsets.zero,
                          ),
                          child: Slider(
                            padding: EdgeInsets.zero,
                            value: _dragTransparency ?? settings.transparency,
                            semanticFormatterCallback: strings.percent,
                            onChanged: _saving
                                ? null
                                : (value) =>
                                      setState(() => _dragTransparency = value),
                            onChangeEnd: (value) =>
                                _save(() => settings.setTransparency(value)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        strings.percent(1),
                        style: TextStyle(
                          fontSize: 12,
                          fontFamily: settings.font,
                          color: palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
    const SizedBox(height: 16),
    SurfaceGroup(
      palette: palette,
      child: Column(
        children: [
          SettingsRow(
            title: strings.expandedKeys,
            trailing: CompactSwitch(
              value: settings.expandedKeys,
              label: strings.expandedKeys,
              palette: palette,
              onChanged: _saving
                  ? null
                  : (value) => _save(() => settings.setExpandedKeys(value)),
            ),
          ),
          _divider(),
          SettingsRow(
            title: strings.hardwareKeyboard,
            trailing: CompactSwitch(
              value: settings.hardwareKeyboard,
              label: strings.hardwareKeyboard,
              palette: palette,
              onChanged: _saving
                  ? null
                  : (value) => _save(() => settings.setHardwareKeyboard(value)),
            ),
          ),
          _divider(),
          SettingsRow(
            title: strings.terminalHighlights,
            trailing: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 195),
              child: _value(highlightStatus(strings, settings.highlights)),
            ),
            onTap: () => openHighlights(context, settings, strings.settings),
          ),
          _divider(),
          SettingsRow(
            title: strings.quickCommands,
            trailing: DesignIcon('chevron', size: 14, color: palette.muted),
            onTap: () => showQuickCommands(context, widget.workspace, settings),
          ),
          _divider(),
          SettingsRow(
            title: strings.hostGroups,
            trailing: _value(
              widget.workspace.groups.isEmpty
                  ? strings.notSet
                  : strings.groupCount(widget.workspace.groups.length),
            ),
            onTap: _openGroups,
          ),
          _divider(),
          SettingsRow(
            title: strings.cloudPull,
            trailing: DesignIcon('chevron', size: 14, color: palette.muted),
            onTap: () => _openSettingsPage('cloud-pull'),
          ),
          _divider(),
          SettingsRow(
            title: strings.importSshConfig,
            trailing: DesignIcon('chevron', size: 14, color: palette.muted),
            onTap: _saving ? null : _importSshConfig,
          ),
        ],
      ),
    ),
    const SizedBox(height: 16),
    SurfaceGroup(
      palette: palette,
      child: SettingsRow(
        title: strings.language,
        trailing: _value(
          settings.locale?.languageCode == 'zh' &&
                  settings.locale?.scriptCode == 'Hant'
              ? strings.traditionalChinese
              : switch (settings.locale?.languageCode) {
                  'zh' => strings.simplifiedChinese,
                  'en' => strings.english,
                  'ja' => strings.japanese,
                  'ko' => strings.korean,
                  'fr' => strings.french,
                  'de' => strings.german,
                  'it' => strings.italian,
                  'es' => strings.spanish,
                  'pt' => strings.portugueseBrazil,
                  'vi' => strings.vietnamese,
                  _ => strings.followSystem,
                },
        ),
        onTap: () => _openSettingsPage('language'),
      ),
    ),
    const SizedBox(height: 16),
    SurfaceGroup(
      palette: palette,
      child: Column(
        children: [
          SettingsRow(
            title: strings.biometricLock,
            trailing: CompactSwitch(
              value: settings.biometricLock,
              label: strings.biometricLock,
              palette: palette,
              onChanged: _saving ? null : _toggleBiometricLock,
            ),
          ),
          if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) ...[
            _divider(),
            SettingsRow(
              title: strings.backgroundKeepAlive,
              trailing: CompactSwitch(
                value: settings.androidKeepAlive,
                label: strings.backgroundKeepAlive,
                palette: palette,
                onChanged: _saving
                    ? null
                    : (value) async {
                        await _save(() => settings.setAndroidKeepAlive(value));
                        if (value) {
                          unawaited(_keepAlive.requestPermission());
                        }
                        _syncKeepAlive();
                      },
              ),
            ),
          ],
        ],
      ),
    ),
    const SizedBox(height: 16),
    SurfaceGroup(
      palette: palette,
      child: SettingsRow(
        title: strings.about,
        trailing: DesignIcon('chevron', size: 14, color: palette.muted),
        onTap: () => _openSettingsPage('about'),
      ),
    ),
  ];

  Widget _fontStep(double delta, String label) => IconButton(
    tooltip: label,
    style: IconButton.styleFrom(
      minimumSize: const Size(32, 32),
      fixedSize: const Size(32, 32),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: EdgeInsets.zero,
    ),
    onPressed: _saving
        ? null
        : () => _save(
            () =>
                settings.setFontSize((settings.fontSize + delta).clamp(8, 32)),
          ),
    icon: Text(
      delta < 0 ? '−' : '+',
      textScaler: TextScaler.noScaling,
      style: const TextStyle(fontSize: 14.5),
    ),
  );

  void _invalidNumber(int min, int max) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(strings.numberRange(min, max))));

  Widget _fontPicker() => ListView(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
    children: [
      Container(
        decoration: BoxDecoration(
          color: palette.colors['term-bg'],
          border: Border.all(color: palette.hairline, width: .5),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            'ABCDEFGHIJKLMNOPQRSTUVWXYZ\n'
            'abcdefghijklmnopqrstuvwxyz\n'
            '0123456789  0O 1lI 2Z 5S 8B\n'
            r'{} [] () <> /\ | ~ @ # $ % &'
            '\n-> => != == <= >= && ||\n'
            '\ue0b0 \uf121 \uf013 \u{f0001}\n'
            '${strings.fontPreviewText}',
            style: TextStyle(
              fontFamily: settings.font,
              fontSize: settings.fontSize,
              height: 1.52,
              color: palette.secondary,
            ),
          ),
        ),
      ),
      const SizedBox(height: 16),
      SurfaceGroup(
        palette: palette,
        child: Column(
          children: [
            for (var i = 0; i < AppSettings.fonts.length; i++) ...[
              if (i > 0) _divider(),
              Semantics(
                button: true,
                selected: settings.font == AppSettings.fonts[i],
                enabled: !_saving,
                child: InkWell(
                  onTap: _saving
                      ? null
                      : () =>
                            _save(() => settings.setFont(AppSettings.fonts[i])),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppSettings.fontLabel(AppSettings.fonts[i]),
                                style: TextStyle(
                                  fontFamily: AppSettings.fonts[i],
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                strings.fontNote(
                                  AppSettings.fonts[i] == 'CaskaydiaCove NF'
                                      ? 'Cascadia_Code'
                                      : AppSettings.fonts[i].replaceAll(
                                          ' ',
                                          '_',
                                        ),
                                ),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        if (settings.font == AppSettings.fonts[i])
                          DesignIcon('check', color: palette.accent),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ],
  );

  Widget _divider() => SizedBox(
    height: 0,
    width: double.infinity,
    child: OverflowBox(
      minHeight: .5,
      maxHeight: .5,
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 16),
        child: ColoredBox(color: palette.hairline),
      ),
    ),
  );

  Widget _value(String value, {String? fontFamily}) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Flexible(
        child: Text(
          value,
          style: TextStyle(
            fontSize: fontFamily == null ? 13 : 12,
            color: palette.secondary,
            fontFamily: fontFamily,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ),
      const SizedBox(width: 6),
      DesignIcon('chevron', size: 14, color: palette.muted),
    ],
  );

  Widget _languagePicker() {
    final options = [
      (null, strings.followSystem),
      (const Locale('en'), strings.english),
      (const Locale('zh'), strings.simplifiedChinese),
      (
        const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
        strings.traditionalChinese,
      ),
      (const Locale('ja'), strings.japanese),
      (const Locale('ko'), strings.korean),
      (const Locale('fr'), strings.french),
      (const Locale('de'), strings.german),
      (const Locale('it'), strings.italian),
      (const Locale('es'), strings.spanish),
      (const Locale('pt', 'BR'), strings.portugueseBrazil),
      (const Locale('vi'), strings.vietnamese),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
      children: [
        SurfaceGroup(
          palette: palette,
          child: Column(
            children: [
              for (var i = 0; i < options.length; i++) ...[
                if (i > 0) _divider(),
                Semantics(
                  selected: settings.locale == options[i].$1,
                  child: SettingsRow(
                    title: options[i].$2,
                    trailing: settings.locale == options[i].$1
                        ? DesignIcon('check', color: palette.accent)
                        : const SizedBox.shrink(),
                    onTap: _saving
                        ? null
                        : () => _save(() => settings.setLocale(options[i].$1)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  String _wideSettingsPage = 'theme';

  String _settingsPageTitle(String page) => switch (page) {
    'font' => strings.terminalFont,
    'theme' => strings.appearance,
    'about' => strings.about,
    'cloud-pull' => strings.cloudPull,
    _ => strings.language,
  };

  Widget? _settingsPageTrailing(String page) =>
      page != 'theme' && page != 'font'
      ? null
      : ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 120),
          child: Text(
            page == 'theme'
                ? palette.name
                : '${settings.fontSize.toString().replaceFirst(RegExp(r'\.0$'), '')}px',
            style: TextStyle(
              fontSize: 12,
              color: palette.muted,
              fontFamily: page == 'font' ? settings.font : null,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        );

  Widget _settingsPageBody(String page, {required VoidCallback onOpenHosts}) =>
      switch (page) {
        'font' => _fontPicker(),
        'theme' => _themePicker(),
        'about' => AboutBody(settings: settings),
        'cloud-pull' => ListenableBuilder(
          listenable: Listenable.merge([widget.workspace, _vault]),
          builder: (_, _) => CloudPullBody(
            settings: settings,
            workspace: widget.workspace,
            credentials: _vault,
            onBindKeys: _bindKeys,
            onOpenHosts: onOpenHosts,
          ),
        ),
        _ => _languagePicker(),
      };

  Widget _wideSettingsSplit(String title) {
    final page = _wideSettingsPage;
    return Row(
      key: const ValueKey('wide-settings-split'),
      children: [
        SizedBox(
          width: 320,
          child: Column(
            children: [
              _header(title),
              Expanded(child: _body()),
            ],
          ),
        ),
        VerticalDivider(width: .5, thickness: .5, color: palette.hairline),
        Expanded(
          key: const ValueKey('wide-settings-detail'),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _settingsPageTitle(page),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    ?_settingsPageTrailing(page),
                  ],
                ),
              ),
              Hairline(palette: palette),
              Expanded(
                child: WideContentFrame(
                  maxWidth: 780,
                  child: _settingsPageBody(
                    page,
                    onOpenHosts: () {
                      _groupFilter = null;
                      _switchTab(0);
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _importSshConfig() async {
    try {
      final file = await openFile();
      if (file == null || !mounted) return;
      final content = await file.readAsString();
      if (!mounted) return;
      final parsed = parseSshConfig(content);
      if (parsed.hosts.isEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(strings.sshConfigNoHosts)));
        return;
      }
      final selected = Set<String>.from(parsed.hosts.map((h) => h.id));
      final chosen = await showDesignSheet<List<HostProfile>>(
        context,
        palette: palette,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setSheetState) {
            final s = AppLocalizations.of(ctx);
            return SheetFrame(
              palette: palette,
              transparency: settings.transparency,
              children: [
                sheetTitle(
                  s.importSshConfig,
                  palette,
                  badge: '${selected.length}/${parsed.hosts.length}',
                ),
                if (parsed.skippedDirectives.isNotEmpty) ...[
                  sheetNote(
                    s.sshConfigSkipped(parsed.skippedDirectives.join(', ')),
                    palette,
                  ),
                  const SizedBox(height: 8),
                ],
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 300),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: parsed.hosts.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (_, index) {
                      final host = parsed.hosts[index];
                      final checked = selected.contains(host.id);
                      return SurfaceGroup(
                        palette: palette,
                        child: ResourceRow(
                          name: host.name,
                          detail: host.proxyChain.isEmpty
                              ? host.endpoint
                              : '${host.endpoint} · ${host.proxyChain.map((h) => h.name).join(' → ')}',
                          icon: 'server',
                          palette: palette,
                          active: checked,
                          onTap: () => setSheetState(() {
                            if (!selected.remove(host.id)) {
                              selected.add(host.id);
                            }
                          }),
                          trailing: Icon(
                            checked
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked,
                            size: 20,
                            color: checked ? palette.accent : palette.muted,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                sheetActions([
                  ActionButton(
                    label: s.cancel,
                    palette: palette,
                    onPressed: () => Navigator.pop(ctx),
                  ),
                  ActionButton(
                    label: s.importHostsAction(selected.length),
                    palette: palette,
                    primary: true,
                    onPressed: selected.isEmpty
                        ? null
                        : () => Navigator.pop(
                            ctx,
                            parsed.hosts
                                .where((h) => selected.contains(h.id))
                                .toList(),
                          ),
                  ),
                ]),
              ],
            );
          },
        ),
      );
      if (chosen == null || chosen.isEmpty || !mounted) return;
      await _save(() async {
        for (final host in chosen) {
          await widget.workspace.saveHost(host);
        }
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(strings.sshConfigImported(chosen.length))),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(strings.localStorageFailed)));
      }
    }
  }

  Future<void> _openSettingsPage(String page) async {
    if (isWideLayout(context) && _tab == 3) {
      setState(() => _wideSettingsPage = page);
      return;
    }
    if (_refreshSettingsPage != null) return;
    _refreshSettingsPage = () {};
    Widget buildPage(BuildContext pageContext) => StatefulBuilder(
      builder: (pageContext, setPageState) {
        _refreshSettingsPage = () {
          if (pageContext.mounted) setPageState(() {});
        };
        return ListenableBuilder(
          listenable: settings,
          builder: (_, _) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: palette.brightness == Brightness.dark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark,
            child: Scaffold(
              backgroundColor: palette.background,
              body: SafeArea(
                child: Stack(
                  children: [
                    Column(
                      children: [
                        PageHeader(
                          title: _settingsPageTitle(page),
                          palette: palette,
                          backLabel: _tab == 0
                              ? strings.hosts
                              : strings.settings,
                          onBack: () => Navigator.pop(pageContext),
                          trailing: _settingsPageTrailing(page),
                        ),
                        Expanded(
                          child: WideContentFrame(
                            child: _settingsPageBody(
                              page,
                              onOpenHosts: () {
                                Navigator.pop(pageContext);
                                _groupFilter = null;
                                _switchTab(0);
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                    if ((page == 'theme' || page == 'font') &&
                        !isWideLayout(pageContext) &&
                        MediaQuery.viewInsetsOf(pageContext).bottom == 0) ...[
                      DockVignette(palette: palette),
                      PositionedDirectional(
                        start: 12,
                        end: 12,
                        bottom: 16,
                        child: _dock(_titles, closeRoute: true),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
    final routeSettings = RouteSettings(name: '/settings/$page');
    final PageRoute<void> route = MediaQuery.disableAnimationsOf(context)
        ? PageRouteBuilder<void>(
            settings: routeSettings,
            transitionDuration: Duration.zero,
            reverseTransitionDuration: Duration.zero,
            pageBuilder: (ctx, _, _) => buildPage(ctx),
          )
        : MaterialPageRoute<void>(settings: routeSettings, builder: buildPage);
    try {
      await Navigator.push(context, route);
      await route.completed;
    } finally {
      _refreshSettingsPage = null;
    }
  }

  Widget _themePicker() => ThemePicker(
    settings: settings,
    onSelected: _saving
        ? null
        : (theme) => _save(() => settings.setPalette(theme)),
  );

  Widget _dock(List<String> titles, {bool closeRoute = false}) =>
      NavigationDock(
        palette: palette,
        transparency: _dragTransparency ?? settings.transparency,
        selectedIndex: _tab,
        knownHosts: _knownHosts,
        showAction: !closeRoute && _tab != 1,
        onSelected: (index) {
          if (closeRoute) {
            Navigator.of(context).popUntil((route) => route.isFirst);
          }
          _switchTab(index);
        },
        onAction: _tab == 0
            ? _openHostEditor
            : _tab == 1
            ? () => _quickConnect(sftp: true)
            : _openKeyEditor,
      );
}
