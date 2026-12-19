import 'dart:convert';

import '../ssh/credentials.dart';
import '../workspace/host_profile.dart';
import '../workspace/workspace.dart';
import 'pull.dart';
import 'ssh_import.dart';
import 'sync_worker.dart';
import 'workspace_sync.dart';

enum PasswordAction { download, upload, clear, skip }

class PasswordTarget {
  PasswordTarget(this.owner, this.host, this.hop, this.mosh);
  final HostProfile owner, host;
  final int? hop;
  final bool mosh;

  // This is a request to the native reader, not a keychain identifier. The
  // reader independently checks the merged endpoint before deriving the ID.
  String get key => jsonEncode([
    mosh ? 'mosh' : 'connection',
    owner.id,
    hop,
    host.address,
    host.port,
    host.username,
  ]);

  static Iterable<PasswordTarget> forHost(
    HostProfile host, {
    bool mosh = false,
  }) sync* {
    bool eligible(HostProfile h) =>
        h.authentication == Authentication.password && !h.useEmptyPassword;
    if (eligible(host)) yield PasswordTarget(host, host, null, mosh);
    for (final (i, hop) in host.proxyChain.indexed) {
      if (eligible(hop.profile)) {
        yield PasswordTarget(host, hop.profile, i, false);
      }
    }
  }
}

class PasswordChange {
  PasswordChange(this.target, this.options, this.action);
  final PasswordTarget target;
  final List<PasswordAction> options;
  PasswordAction? action;
}

/// Keep values out of host profiles, general-purpose previews and widgets.
class PasswordPlan {
  PasswordPlan._(this.revision);
  final int revision;
  final changes = <PasswordChange>[];
  final _incoming = <String, String>{};
  final _outgoing = <String, String>{};

  static Future<PasswordPlan> preview(
    CloudSyncWorker worker,
    Workspace workspace,
    Credentials vault,
  ) async {
    final plan = PasswordPlan._(vault.passwordRevision);
    final data = worker.preview!;
    final hosts = data['merged'] as Map<String, dynamic>;
    final moshes = data['moshes']['merged'] as Map<String, dynamic>;
    final targets = [
      for (final item in syncUpdates(workspace, hosts, hosts.keys))
        ...PasswordTarget.forHost(item.host),
      for (final item in syncMoshUpdates(workspace, moshes, moshes.keys))
        if (item.profile.valid)
          ...PasswordTarget.forHost(item.profile.toBootstrapHost(), mosh: true),
    ];
    final local = {
      for (final host in workspace.hosts)
        for (final t in PasswordTarget.forHost(host)) t.key: t.host,
      for (final profile in workspace.moshProfiles)
        for (final t in PasswordTarget.forHost(
          profile.toBootstrapHost(),
          mosh: true,
        ))
          t.key: t.host,
    };
    final remote = await worker.passwords(targets.map((t) => t.key));
    for (final target in targets) {
      final key = target.key;
      final current = local[key];
      if (remote.containsKey(key) && remote[key] == null) {
        plan.changes.add(PasswordChange(target, const [], PasswordAction.skip));
        continue;
      }
      final saved = current == null ? null : await vault.password(current);
      final cloud = remote[key];
      if ((saved ?? '') == (cloud ?? '')) continue;
      final options = <PasswordAction>[];
      if (saved != null && saved.isNotEmpty) {
        plan._outgoing[key] = saved;
        options.add(PasswordAction.upload);
      }
      if (cloud != null) {
        plan._incoming[key] = cloud;
        options.add(
          cloud.isEmpty ? PasswordAction.clear : PasswordAction.download,
        );
      }
      plan.changes.add(
        PasswordChange(target, [
          ...options,
          PasswordAction.skip,
        ], options.length == 1 ? options.single : null),
      );
    }
    return plan;
  }

  bool get ready => changes.every((c) => c.action != null);

  Map<String, String> uploads() => {
    for (final c in changes)
      if (c.action == PasswordAction.upload)
        c.target.key: _outgoing[c.target.key]!,
  };

  // A new jump receives its device-local ID only when preparing the workspace.
  Future<void> apply(
    Credentials vault,
    Iterable<PasswordTarget> actual,
    Future<void> Function() persist,
  ) {
    if (!ready) throw StateError('Unresolved passwords');
    final slots = <String, HostProfile>{};
    final seen = <String>{};
    final duplicates = <String>{};
    for (final target in actual) {
      slots[target.key] = target.host;
      if (!seen.add(target.host.id)) duplicates.add(target.host.id);
    }
    final updates = <HostProfile, String?>{};
    for (final c in changes) {
      if (c.action == PasswordAction.skip) continue;
      final key = c.target.key;
      final host = slots[key];
      if (host == null || duplicates.contains(host.id)) {
        throw StateError('Refresh password targets');
      }
      if (c.action != PasswordAction.upload) {
        updates[host] = c.action == PasswordAction.clear
            ? null
            : _incoming[key]!;
      }
    }
    return vault.applyPasswords(revision, updates, persist);
  }

  void clear() {
    _incoming.clear();
    _outgoing.clear();
    changes.clear();
  }
}

class PasswordImport {
  PasswordImport(this.candidates, this._values);
  final List<SshImportCandidate> candidates;
  final Map<String, String?> _values;

  static Future<PasswordImport> load(
    CloudSource source,
    String password,
    bool enabled,
  ) => readCloudSnapshot(source, password, (reader) {
    final candidates = mapSshImportCandidates(
      reader.records(const [sshSyncResource]),
    );
    return PasswordImport(
      candidates,
      enabled
          ? reader.passwords([
              for (final item in candidates)
                if (item.host case final host?)
                  for (final target in PasswordTarget.forHost(host)) target.key,
            ])
          : <String, String?>{},
    );
  });

  bool hasPassword(HostProfile host) =>
      PasswordTarget.forHost(host)
          .any((t) => _values[t.key]?.isNotEmpty == true);

  Map<HostProfile, String> selected(Iterable<HostProfile> hosts) => {
    for (final host in hosts)
      for (final t in PasswordTarget.forHost(host))
        if (_values[t.key] case final String value when value.isNotEmpty)
          t.host: value,
  };

  void forget(Iterable<HostProfile> hosts) {
    for (final host in hosts) {
      for (final t in PasswordTarget.forHost(host)) {
        _values.remove(t.key);
      }
    }
  }

  void clear() => _values.clear();
}
