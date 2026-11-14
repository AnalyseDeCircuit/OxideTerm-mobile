import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../design/components.dart';
import '../design/page_parts.dart';
import '../l10n/generated/app_localizations.dart';
import '../settings/app_settings.dart';

class AboutBody extends StatefulWidget {
  const AboutBody({super.key, required this.settings});
  final AppSettings settings;

  @override
  State<AboutBody> createState() => _AboutBodyState();
}

class _AboutBodyState extends State<AboutBody> {
  final _info = PackageInfo.fromPlatform();

  @override
  Widget build(BuildContext context) {
    final p = widget.settings.palette;
    final s = AppLocalizations.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        SurfaceGroup(
          palette: p,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset(
                    'assets/branding/app_icon.png',
                    width: 48,
                    height: 48,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.appTitle,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      FutureBuilder<PackageInfo>(
                        future: _info,
                        builder: (context, snapshot) => Text(
                          snapshot.hasError
                              ? s.versionUnavailable
                              : snapshot.data == null
                              ? '…'
                              : s.appVersion(
                                  snapshot.data!.version,
                                  snapshot.data!.buildNumber,
                                ),
                          style: TextStyle(fontSize: 13, color: p.secondary),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        SurfaceGroup(
          palette: p,
          child: SettingsRow(
            title: s.openSourceLicenses,
            trailing: DesignIcon('chevron', size: 14, color: p.muted),
            onTap: () =>
                _open(context, LicenseListPage(settings: widget.settings)),
          ),
        ),
      ],
    );
  }
}

void _open(BuildContext context, Widget page) {
  final PageRoute<void> route = MediaQuery.disableAnimationsOf(context)
      ? PageRouteBuilder<void>(
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (_, _, _) => page,
        )
      : MaterialPageRoute<void>(builder: (_) => page);
  Navigator.push(context, route);
}

class LicenseListPage extends StatefulWidget {
  const LicenseListPage({super.key, required this.settings});
  final AppSettings settings;

  @override
  State<LicenseListPage> createState() => _LicenseListPageState();
}

class _LicenseListPageState extends State<LicenseListPage> {
  late Future<Map<String, List<LicenseEntry>>> _licenses = _load();

  Future<Map<String, List<LicenseEntry>>> _load() async {
    final packages = <String, List<LicenseEntry>>{};
    await for (final entry in LicenseRegistry.licenses) {
      for (final package in entry.packages) {
        (packages[package] ??= []).add(entry);
      }
    }
    return packages;
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.settings.palette;
    final s = AppLocalizations.of(context);
    return _LicenseLayout(
      settings: widget.settings,
      backLabel: s.about,
      child: FutureBuilder<Map<String, List<LicenseEntry>>>(
        future: _licenses,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    s.licensesLoadFailed,
                    style: TextStyle(color: p.secondary),
                  ),
                  const SizedBox(height: 12),
                  ActionButton(
                    label: s.retry,
                    palette: p,
                    onPressed: () => setState(() => _licenses = _load()),
                  ),
                ],
              ),
            );
          }
          final data = snapshot.data;
          if (data == null) {
            return Center(child: CircularProgressIndicator(color: p.accent));
          }
          final names = data.keys.toList()
            ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SurfaceGroup(
                palette: p,
                child: Column(
                  children: [
                    for (var i = 0; i < names.length; i++) ...[
                      if (i > 0) Hairline(palette: p),
                      SettingsRow(
                        title: names[i],
                        trailing: DesignIcon(
                          'chevron',
                          size: 14,
                          color: p.muted,
                        ),
                        onTap: () => _open(
                          context,
                          _LicenseTextPage(
                            settings: widget.settings,
                            name: names[i],
                            entries: data[names[i]]!,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LicenseTextPage extends StatelessWidget {
  const _LicenseTextPage({
    required this.settings,
    required this.name,
    required this.entries,
  });
  final AppSettings settings;
  final String name;
  final List<LicenseEntry> entries;

  @override
  Widget build(BuildContext context) => _LicenseLayout(
    settings: settings,
    child: SelectionArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            name,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          for (final entry in entries)
            for (final paragraph in entry.paragraphs)
              Padding(
                padding: EdgeInsetsDirectional.only(
                  start: paragraph.indent < 0 ? 0 : paragraph.indent * 12.0,
                  bottom: 12,
                ),
                child: Text(
                  paragraph.text,
                  textAlign: paragraph.indent == LicenseParagraph.centeredIndent
                      ? TextAlign.center
                      : TextAlign.start,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: settings.palette.secondary,
                  ),
                ),
              ),
        ],
      ),
    ),
  );
}

class _LicenseLayout extends StatelessWidget {
  const _LicenseLayout({
    required this.settings,
    this.backLabel,
    required this.child,
  });
  final AppSettings settings;
  final String? backLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: settings.palette.background,
    body: SafeArea(
      child: Column(
        children: [
          PageHeader(
            title: AppLocalizations.of(context).licenses,
            palette: settings.palette,
            backLabel: backLabel,
            onBack: () => Navigator.pop(context),
          ),
          Expanded(child: child),
        ],
      ),
    ),
  );
}
