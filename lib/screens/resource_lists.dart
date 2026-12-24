import 'package:material_ui/material_ui.dart';

import '../design/app_palette.dart';
import '../design/components.dart';
import '../design/page_parts.dart';
import '../l10n/generated/app_localizations.dart';
import '../workspace/ble_profile.dart';
import '../workspace/host_profile.dart';
import '../workspace/mosh_profile.dart';
import '../workspace/session_info.dart';
import '../workspace/sftp_bookmark.dart';
import '../workspace/telnet_profile.dart';
import 'jump_path_page.dart';

class ResourceRow extends StatelessWidget {
  const ResourceRow({
    super.key,
    required this.name,
    required this.detail,
    required this.icon,
    required this.palette,
    this.badge,
    this.extraBadge,
    this.monoTitle = false,
    this.trailing,
    this.onTap,
    this.onMenu,
    this.menuLabel,
    this.active = false,
    this.warning = false,
    this.height = 56,
  });
  final String name, detail, icon;
  final String? badge, extraBadge, menuLabel;
  final bool monoTitle;
  final AppPalette palette;
  final Widget? trailing;
  final VoidCallback? onTap, onMenu;
  final bool active, warning;
  final double height;
  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(minHeight: height),
    padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
    child: Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: onTap,
            child: Row(
              children: [
                SizedBox(
                  width: 24,
                  height: 24,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      DesignIcon(
                        icon,
                        color: warning
                            ? palette.colors['warn']
                            : active
                            ? palette.ink
                            : palette.muted,
                      ),
                      if (active)
                        PositionedDirectional(
                          end: 0,
                          bottom: 0,
                          child: Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: palette.colors['ok'],
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: monoTitle
                                    ? 13
                                    : height == 52
                                    ? 14.5
                                    : 15.5,
                                fontFamily: monoTitle
                                    ? monoFont(context)
                                    : null,
                                height: 1.25,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -.279,
                              ),
                            ),
                          ),
                          if (badge != null) ...[
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                badge!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.secondary,
                                ),
                              ),
                            ),
                          ],
                          if (extraBadge != null) ...[
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                extraBadge!,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.muted,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: monoFont(context),
                          fontSize: 12,
                          height: 1.4,
                          color: palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        if (onMenu != null) ...[
          const SizedBox(width: 8),
          SmallIconButton(
            icon: 'more',
            label: menuLabel ?? AppLocalizations.of(context).manageNamed(name),
            onPressed: onMenu,
          ),
        ],
      ],
    ),
  );
}

class HostsBody extends StatelessWidget {
  const HostsBody({
    super.key,
    required this.hosts,
    required this.groups,
    required this.palette,
    this.telnetProfiles = const [],
    this.moshProfiles = const [],
    this.bleProfiles = const [],
    this.sessions = const [],
    this.tunnels = const [],
    this.groupId,
    this.query = '',
    this.onConnect,
    this.onManage,
    this.onAddHost,
    this.onSync,
    this.onConnectTelnet,
    this.onManageTelnet,
    this.onConnectMosh,
    this.onManageMosh,
    this.onConnectBle,
    this.onManageBle,
    this.onSession,
    this.onCloseSession,
  });
  final List<HostProfile> hosts;
  final List<TelnetProfile> telnetProfiles;
  final List<MoshProfile> moshProfiles;
  final List<BleProfile> bleProfiles;
  final List<HostGroup> groups;
  final List<TerminalSessionInfo> sessions;
  final List<Widget> tunnels;
  final AppPalette palette;
  final String? groupId;
  final String query;
  final VoidCallback? onAddHost, onSync;
  final ValueChanged<HostProfile>? onConnect, onManage;
  final ValueChanged<TelnetProfile>? onConnectTelnet, onManageTelnet;
  final ValueChanged<MoshProfile>? onConnectMosh, onManageMosh;
  final ValueChanged<BleProfile>? onConnectBle, onManageBle;
  final ValueChanged<TerminalSessionInfo>? onSession, onCloseSession;
  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context), p = palette;
    final lowerQuery = query.toLowerCase();
    String groupName(String? id) =>
        groups.where((g) => g.id == id).firstOrNull?.name ?? s.ungrouped;
    final filtered = hosts
        .where(
          (h) =>
              (groupId == null || h.groupId == groupId) &&
              (lowerQuery.isEmpty ||
                  '${h.name} ${h.endpoint} ${groups.where((g) => g.id == h.groupId).firstOrNull?.name ?? ''} ssh'
                      .toLowerCase()
                      .contains(lowerQuery)),
        )
        .toList();
    final filteredMosh = moshProfiles
        .where(
          (m) =>
              (groupId == null || m.groupId == groupId) &&
              (lowerQuery.isEmpty ||
                  '${m.name} ${m.endpoint} ${groups.where((g) => g.id == m.groupId).firstOrNull?.name ?? ''} mosh'
                      .toLowerCase()
                      .contains(lowerQuery)),
        )
        .toList();
    final filteredTelnet = telnetProfiles
        .where(
          (t) =>
              (groupId == null || t.groupId == groupId) &&
              (lowerQuery.isEmpty ||
                  '${t.name} ${t.endpoint} ${groups.where((g) => g.id == t.groupId).firstOrNull?.name ?? ''} telnet'
                      .toLowerCase()
                      .contains(lowerQuery)),
        )
        .toList();
    final filteredBle = bleProfiles
        .where(
          (b) =>
              (groupId == null || b.groupId == groupId) &&
              (lowerQuery.isEmpty ||
                  '${b.name} ${b.deviceId} ${b.deviceName} ${b.serviceUuid} ${groups.where((g) => g.id == b.groupId).firstOrNull?.name ?? ''} ble'
                      .toLowerCase()
                      .contains(lowerQuery)),
        )
        .toList();
    final totalSaved =
        hosts.length +
        moshProfiles.length +
        telnetProfiles.length +
        bleProfiles.length;
    final totalFiltered =
        filtered.length +
        filteredMosh.length +
        filteredTelnet.length +
        filteredBle.length;
    final rows = <Widget>[
      for (final host in filtered)
        ResourceRow(
          name: host.name,
          detail: [
            host.endpoint,
            if (groupId == null) groupName(host.groupId),
            s.authName(host.authentication.name),
            if (host.jumpHostId != null || host.proxyChain.isNotEmpty)
              jumpPathSummary(s, host, hosts),
          ].join(' · '),
          icon: 'server',
          palette: p,
          onTap: onConnect == null ? null : () => onConnect!(host),
          onMenu: onManage == null ? null : () => onManage!(host),
        ),
      for (final mosh in filteredMosh)
        ResourceRow(
          name: mosh.name,
          badge: 'Mosh',
          detail: [
            mosh.endpoint,
            if (groupId == null) groupName(mosh.groupId),
            s.authName(mosh.authentication.name),
          ].join(' · '),
          icon: 'terminal',
          palette: p,
          onTap: onConnectMosh == null ? null : () => onConnectMosh!(mosh),
          onMenu: onManageMosh == null ? null : () => onManageMosh!(mosh),
        ),
      for (final telnet in filteredTelnet)
        ResourceRow(
          name: telnet.name,
          badge: 'Telnet',
          detail: [
            telnet.endpoint,
            if (groupId == null) groupName(telnet.groupId),
          ].join(' · '),
          icon: 'terminal',
          palette: p,
          onTap: onConnectTelnet == null
              ? null
              : () => onConnectTelnet!(telnet),
          onMenu: onManageTelnet == null ? null : () => onManageTelnet!(telnet),
        ),
      for (final ble in filteredBle)
        ResourceRow(
          name: ble.name,
          badge: 'BLE',
          detail: ble.needsBinding
              ? s.bleDeviceRequired
              : [
                  ble.deviceName.isEmpty ? ble.deviceId : ble.deviceName,
                  if (groupId == null) groupName(ble.groupId),
                  ble.encoding.label,
                ].join(' · '),
          icon: 'terminal',
          palette: p,
          onTap: onConnectBle == null ? null : () => onConnectBle!(ble),
          onMenu: onManageBle == null ? null : () => onManageBle!(ble),
        ),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
      children: [
        if (sessions.isNotEmpty) ...[
          SectionLabel(
            s.activeTerminals,
            palette: p,
            trailing: MaterialLocalizations.of(context)
                .formatDecimal(sessions.length),
          ),
          const SizedBox(height: 8),
          SurfaceGroup(
            palette: p,
            child: Column(
              children: [
                for (var i = 0; i < sessions.length; i++) ...[
                  if (i > 0) Hairline(palette: p, start: 36),
                  _session(context, sessions[i]),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (tunnels.isNotEmpty) ...[
          SectionLabel(
            s.activeTunnels,
            palette: p,
            trailing: MaterialLocalizations.of(context)
                .formatDecimal(tunnels.length),
          ),
          const SizedBox(height: 8),
          SurfaceGroup(
            palette: p,
            child: Column(
              children: [
                for (var i = 0; i < tunnels.length; i++) ...[
                  if (i > 0) Hairline(palette: p, start: 52),
                  tunnels[i],
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (groupId != null || query.isNotEmpty) ...[
          SectionLabel(
            groupId == null
                ? s.hostList
                : groups.where((g) => g.id == groupId).firstOrNull?.name ??
                      s.ungrouped,
            palette: p,
            trailing: MaterialLocalizations.of(context)
                .formatDecimal(totalFiltered),
          ),
          const SizedBox(height: 8),
        ],
        if (totalSaved == 0 &&
            groupId == null &&
            query.isEmpty &&
            onAddHost != null &&
            onSync != null) ...[
          SectionLabel(s.noHosts, palette: p),
          const SizedBox(height: 6),
          SurfaceGroup(
            palette: p,
            child: Column(
              children: [
                SettingsRow(
                  title: s.addHost,
                  trailing: DesignIcon('plus', color: p.accent),
                  onTap: onAddHost,
                ),
                Hairline(palette: p),
                SettingsRow(
                  title: s.syncFromDesktop,
                  trailing: DesignIcon('chevron', size: 14, color: p.muted),
                  onTap: onSync,
                ),
              ],
            ),
          ),
        ] else if (rows.isEmpty)
          EmptySurface(
            totalSaved == 0 && query.isEmpty ? s.noHosts : s.noMatches,
            palette: p,
          )
        else
          SurfaceGroup(
            palette: p,
            child: Column(
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0) Hairline(palette: p, start: 52),
                  rows[i],
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _session(BuildContext context, TerminalSessionInfo session) {
    final s = AppLocalizations.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 16, end: 8),
        child: Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: onSession == null ? null : () => onSession!(session),
                child: Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color:
                            palette.colors[session.status ==
                                    ConnectionStatus.connected
                                ? 'ok'
                                : 'warn'],
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        session.host.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        session.status == ConnectionStatus.connected
                            ? session.command
                            : s.disconnected,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: monoFont(context),
                          fontSize: 12,
                          color: palette.muted,
                        ),
                      ),
                    ),
                    Text(
                      session.latency,
                      style: TextStyle(
                        fontFamily: monoFont(context),
                        fontSize: 12,
                        color: palette.secondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SmallIconButton(
              icon: 'close',
              width: 28,
              iconSize: 13,
              label: s.closeTerminal,
              onPressed: onCloseSession == null
                  ? null
                  : () => onCloseSession!(session),
            ),
          ],
        ),
      ),
    );
  }
}

class KeysBody extends StatelessWidget {
  const KeysBody({
    super.key,
    required this.palette,
    required this.known,
    this.keys = const [],
    this.knownHosts = const [],
    this.hosts = const [],
    this.onKey,
    this.onKnownHost,
    this.onBindKeys,
    this.error,
  });
  final AppPalette palette;
  final bool known;
  final List<PrivateKeyInfo> keys;
  final List<KnownHostInfo> knownHosts;
  final List<HostProfile> hosts;
  final ValueChanged<PrivateKeyInfo>? onKey;
  final ValueChanged<KnownHostInfo>? onKnownHost;
  final VoidCallback? onBindKeys;
  final String? error;
  String _shortFingerprint(String value) => value.length > 26
      ? '${value.substring(0, 14)}…${value.substring(value.length - 6)}'
      : value;
  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
      children: [
        if (!known && onBindKeys != null) ...[
          ActionButton(
            label: s.bindLocalKey,
            palette: palette,
            icon: 'key',
            onPressed: onBindKeys,
          ),
          const SizedBox(height: 12),
        ],
        if (error != null)
          EmptySurface(error!, palette: palette)
        else if (known ? knownHosts.isEmpty : keys.isEmpty)
          EmptySurface(
            known ? s.noKnownHosts : s.noPrivateKeys,
            palette: palette,
          )
        else
          SurfaceGroup(
            palette: palette,
            child: Column(
              children: [
                if (known)
                  for (var i = 0; i < knownHosts.length; i++) ...[
                    if (i > 0) Hairline(palette: palette, start: 52),
                    ResourceRow(
                      name: knownHosts[i].endpoint,
                      detail: _shortFingerprint(knownHosts[i].fingerprint),
                      monoTitle: true,
                      icon: 'shield',
                      badge: knownHosts[i].algorithm,
                      palette: palette,
                      onTap: onKnownHost == null
                          ? null
                          : () => onKnownHost!(knownHosts[i]),
                      trailing: TextAction(
                        s.details,
                        palette: palette,
                        compact: true,
                        onPressed: onKnownHost == null
                            ? null
                            : () => onKnownHost!(knownHosts[i]),
                      ),
                    ),
                  ]
                else
                  for (var i = 0; i < keys.length; i++) ...[
                    if (i > 0) Hairline(palette: palette, start: 52),
                    ResourceRow(
                      name: keys[i].name,
                      detail:
                          '${_shortFingerprint(keys[i].fingerprint)} · ${keys[i].encrypted ? (keys[i].passphraseSaved ? s.passphraseSaved : s.passphraseProtected) : s.systemSecureStorage}',
                      icon: 'key',
                      badge: keys[i].algorithm,
                      extraBadge: hosts.any((h) => h.referencesKey(keys[i].id))
                          ? s.keyReferenceCount(
                              hosts
                                  .where((h) => h.referencesKey(keys[i].id))
                                  .length,
                            )
                          : null,
                      palette: palette,
                      onTap: onKey == null ? null : () => onKey!(keys[i]),
                      onMenu: onKey == null ? null : () => onKey!(keys[i]),
                    ),
                  ],
              ],
            ),
          ),
      ],
    );
  }
}

class FilesHubBody extends StatelessWidget {
  const FilesHubBody({
    super.key,
    required this.palette,
    required this.hosts,
    this.sessions = const [],
    this.reusable = const [],
    this.bookmarks = const [],
    this.query = '',
    this.onSession,
    this.onClose,
    this.onReuse,
    this.onOpenBookmark,
    this.onRemoveBookmark,
    this.onHost,
    this.staged = const [],
    this.onStagedFile,
    this.onShare,
    this.error,
  });
  final AppPalette palette;
  final List<HostProfile> hosts;
  final List<SftpSessionInfo> sessions;
  final List<ConnectionInfo> reusable;
  final List<SftpBookmark> bookmarks;
  final String query;
  final ValueChanged<SftpSessionInfo>? onSession, onClose;
  final ValueChanged<ConnectionInfo>? onReuse;
  final ValueChanged<SftpBookmark>? onOpenBookmark, onRemoveBookmark;
  final ValueChanged<HostProfile>? onHost;
  final List<StagedFileInfo> staged;
  final ValueChanged<StagedFileInfo>? onStagedFile, onShare;
  final String? error;
  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context), p = palette;
    final sessions = this.sessions
        .where(
          (sf) => '${sf.host.name} ${sf.host.endpoint} ${sf.path}'
              .toLowerCase()
              .contains(query.toLowerCase()),
        )
        .toList();
    final reusable = this.reusable
        .where(
          (connection) =>
              '${connection.host.name} ${connection.host.endpoint} ${connection.path}'
                  .toLowerCase()
                  .contains(query.toLowerCase()),
        )
        .toList();
    final hostMap = {for (final h in hosts) h.id: h};
    final filteredBookmarks = [
      for (final bookmark in bookmarks)
        if (hostMap[bookmark.hostId] case final host?)
          if ('${host.name} ${host.endpoint} ${bookmark.path}'
              .toLowerCase()
              .contains(query.toLowerCase()))
            (bookmark: bookmark, host: host),
    ];
    final shown = hosts
        .where(
          (h) =>
              !sessions.any((x) => x.host.id == h.id) &&
              !reusable.any((x) => x.host.id == h.id) &&
              '${h.name} ${h.endpoint}'.toLowerCase().contains(
                query.toLowerCase(),
              ),
        )
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
      children: [
        if (error != null) ...[
          EmptySurface(error!, palette: p),
          const SizedBox(height: 16),
        ],
        if (sessions.isNotEmpty) ...[
          SectionLabel(s.openSftp, palette: p, trailing: '${sessions.length}'),
          const SizedBox(height: 8),
          SurfaceGroup(
            palette: p,
            child: Column(
              children: [
                for (var i = 0; i < sessions.length; i++) ...[
                  if (i > 0) Hairline(palette: p, start: 52),
                  ResourceRow(
                    name: sessions[i].host.name,
                    detail: '${sessions[i].path} · ${sessions[i].connectionId}',
                    badge: sessions[i].status == ConnectionStatus.connecting
                        ? s.connecting
                        : sessions[i].status == ConnectionStatus.disconnected
                        ? s.disconnected
                        : sessions[i].shared
                        ? s.reuseConnection
                        : s.connected,
                    icon: 'folder',
                    palette: p,
                    active: sessions[i].status == ConnectionStatus.connected,
                    onTap: onSession == null
                        ? null
                        : () => onSession!(sessions[i]),
                    trailing: SmallIconButton(
                      icon: 'close',
                      label: s.closeSftp,
                      onPressed: onClose == null
                          ? null
                          : () => onClose!(sessions[i]),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (reusable.isNotEmpty) ...[
          SectionLabel(
            s.reusableConnections,
            palette: p,
            trailing: '${reusable.length}',
          ),
          const SizedBox(height: 8),
          SurfaceGroup(
            palette: p,
            child: Column(
              children: [
                for (var i = 0; i < reusable.length; i++) ...[
                  if (i > 0) Hairline(palette: p, start: 52),
                  ResourceRow(
                    name: reusable[i].host.name,
                    detail: '${reusable[i].path} · ${reusable[i].id}',
                    badge: s.reuseConnection,
                    icon: 'folder',
                    palette: p,
                    active: true,
                    onTap: onReuse == null ? null : () => onReuse!(reusable[i]),
                    trailing: DesignIcon('chevron', size: 14, color: p.muted),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (filteredBookmarks.isNotEmpty) ...[
          SectionLabel(
            s.favoriteDirectories,
            palette: p,
            trailing: MaterialLocalizations.of(context)
                .formatDecimal(filteredBookmarks.length),
          ),
          const SizedBox(height: 8),
          SurfaceGroup(
            palette: p,
            child: Column(
              children: [
                for (var i = 0; i < filteredBookmarks.length; i++) ...[
                  if (i > 0) Hairline(palette: p, start: 52),
                  ResourceRow(
                    name: filteredBookmarks[i].bookmark.path,
                    detail:
                        '${filteredBookmarks[i].host.name} · ${filteredBookmarks[i].host.endpoint}',
                    monoTitle: true,
                    icon: 'star',
                    palette: p,
                    onTap: onOpenBookmark == null
                        ? null
                        : () => onOpenBookmark!(filteredBookmarks[i].bookmark),
                    trailing: onRemoveBookmark == null
                        ? DesignIcon('chevron', size: 14, color: p.muted)
                        : SmallIconButton(
                            icon: 'close',
                            label: s.unfavoriteDirectory,
                            onPressed: () => onRemoveBookmark!(
                              filteredBookmarks[i].bookmark,
                            ),
                          ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        SectionLabel(
          s.hostList,
          palette: p,
          trailing: MaterialLocalizations.of(context)
              .formatDecimal(shown.length),
        ),
        const SizedBox(height: 8),
        if (shown.isEmpty)
          EmptySurface(hosts.isEmpty ? s.noHosts : s.noMatches, palette: p)
        else
          SurfaceGroup(
            palette: p,
            child: Column(
              children: [
                for (var i = 0; i < shown.length; i++) ...[
                  if (i > 0) Hairline(palette: p, start: 52),
                  ResourceRow(
                    name: shown[i].name,
                    detail: [
                      shown[i].endpoint,
                      s.authName(shown[i].authentication.name),
                      if (shown[i].jumpHostId != null ||
                          shown[i].proxyChain.isNotEmpty)
                        jumpPathSummary(s, shown[i], hosts),
                    ].join(' · '),
                    icon: 'server',
                    palette: p,
                    onTap: onHost == null ? null : () => onHost!(shown[i]),
                    trailing: DesignIcon('chevron', size: 14, color: p.muted),
                  ),
                ],
              ],
            ),
          ),
        if (staged.any(
          (f) => '${f.name} ${f.source}'.toLowerCase().contains(
            query.toLowerCase(),
          ),
        )) ...[
          const SizedBox(height: 16),
          SectionLabel(s.localStaging, palette: p),
          const SizedBox(height: 8),
          SurfaceGroup(
            palette: p,
            child: Column(
              children: [
                for (final file in staged.where(
                  (f) => '${f.name} ${f.source}'.toLowerCase().contains(
                    query.toLowerCase(),
                  ),
                ))
                  ResourceRow(
                    name: file.name,
                    detail: '${file.source} · ${file.time}',
                    icon: 'file',
                    palette: p,
                    height: 52,
                    onTap: onStagedFile == null
                        ? null
                        : () => onStagedFile!(file),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          file.size,
                          style: TextStyle(
                            fontSize: 12,
                            fontFamily: monoFont(context),
                            color: p.muted,
                          ),
                        ),
                        const SizedBox(width: 8),
                        SmallIconButton(
                          icon: 'share',
                          label: s.share,
                          onPressed: onShare == null
                              ? null
                              : () => onShare!(file),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
