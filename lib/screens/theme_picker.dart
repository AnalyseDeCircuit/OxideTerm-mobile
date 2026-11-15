import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../design/app_palette.dart';
import '../design/components.dart';
import '../design/motion.dart';
import '../design/page_parts.dart';
import '../design/terminal_background.dart';
import '../l10n/generated/app_localizations.dart';
import '../settings/app_settings.dart';
import '../settings/settings_controls.dart';
import '../settings/terminal_background_file.dart';

class ThemePicker extends StatefulWidget {
  const ThemePicker({
    super.key,
    required this.settings,
    required this.onSelected,
  });
  final AppSettings settings;
  final ValueChanged<AppPalette>? onSelected;

  @override
  State<ThemePicker> createState() => _ThemePickerState();
}

class _ThemePickerState extends State<ThemePicker> {
  String _filter = 'all';
  int _preview = 0;
  bool _savingBackground = false;
  double? _dragStrength;
  AppPalette get palette => widget.settings.palette;
  AppLocalizations get strings => AppLocalizations.of(context);
  double get _backgroundStrength =>
      _dragStrength ?? widget.settings.terminalBackgroundStrength;

  Future<void> _saveBackground(Future<void> Function() action) async {
    if (_savingBackground) return;
    setState(() => _savingBackground = true);
    try {
      await action();
    } on TerminalBackgroundError {
      if (mounted) _showBackgroundError(strings.terminalBackgroundInvalid);
    } on Exception {
      if (mounted) _showBackgroundError(strings.localStorageFailed);
    } finally {
      if (mounted) {
        setState(() {
          _savingBackground = false;
          _dragStrength = null;
        });
      }
    }
  }

  void _showBackgroundError(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _chooseBackground() => _saveBackground(() async {
    final image = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          extensions: ['png', 'jpg', 'jpeg', 'webp'],
          mimeTypes: ['image/png', 'image/jpeg', 'image/webp'],
          uniformTypeIdentifiers: [
            'public.png',
            'public.jpeg',
            'org.webmproject.webp',
          ],
        ),
      ],
    );
    if (image == null || !mounted) return;
    await widget.settings.setTerminalBackground(image);
    if (mounted) setState(() => _preview = 0);
  });

  Future<void> _clearBackground() => _saveBackground(() async {
    await widget.settings.setTerminalBackground(null);
    if (mounted) setState(() => _preview = 0);
  });

  @override
  Widget build(BuildContext context) {
    final all = widget.settings.palettes;
    final sections = _filter == 'light'
        ? [
            (
              strings.lightThemes,
              all.where((t) => t.brightness == Brightness.light).toList(),
            ),
          ]
        : [
            if (_filter != 'classic')
              (
                strings.oxideThemes,
                all.where((t) => t.family == 'oxide').toList(),
              ),
            if (_filter != 'oxide')
              (
                strings.classicThemes,
                all.where((t) => t.family == 'classic').toList(),
              ),
          ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns =
            (constraints.maxWidth /
                    (170 * MediaQuery.textScalerOf(context).scale(1)))
                .floor()
                .clamp(1, 4);
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
          children: [
            _previewPanel(),
            const SizedBox(height: 10),
            _backgroundControls(),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(100),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final item in [
                      ('all', strings.allThemes),
                      ('oxide', strings.oxideThemes),
                      ('classic', strings.classicThemes),
                      ('light', strings.lightThemes),
                    ])
                      FilterChipButton(
                        height: 30,
                        verticalPadding: 0,
                        horizontalPadding: 10,
                        selectedColor: palette.colors['ui-surface-2'],
                        label: strings.filterCount(
                          item.$2,
                          all
                              .where(
                                (t) =>
                                    item.$1 == 'all' ||
                                    t.family == item.$1 ||
                                    item.$1 == 'light' &&
                                        t.brightness == Brightness.light,
                              )
                              .length,
                        ),
                        selected: _filter == item.$1,
                        palette: palette,
                        onPressed: () => setState(() => _filter = item.$1),
                      ),
                  ],
                ),
              ),
            ),
            for (final section in sections) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                child: Text(
                  strings.filterCount(section.$1, section.$2.length),
                  style: TextStyle(fontSize: 12, color: palette.muted),
                ),
              ),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: columns,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                mainAxisExtent:
                    108 + MediaQuery.textScalerOf(context).scale(32.5),
                children: [for (final theme in section.$2) _card(theme)],
              ),
              const SizedBox(height: 8),
            ],
          ],
        );
      },
    );
  }

  Widget _backgroundControls() {
    final hasImage = widget.settings.terminalBackground != null;
    final disabled = _savingBackground;
    return SurfaceGroup(
      palette: palette,
      child: Column(
        children: [
          SettingsRow(
            title: strings.terminalBackground,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                Flexible(
                  child: Text(
                    hasImage
                        ? strings.replaceBackgroundImage
                        : strings.chooseBackgroundImage,
                    textAlign: TextAlign.end,
                    style: TextStyle(fontSize: 13, color: palette.muted),
                  ),
                ),
                DesignIcon('chevron', size: 14, color: palette.muted),
              ],
            ),
            onTap: disabled ? null : _chooseBackground,
          ),
          if (hasImage) ...[
            Hairline(palette: palette),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Column(
                children: [
                  ExcludeSemantics(
                    child: Row(
                      spacing: 8,
                      children: [
                        Expanded(
                          child: Text(
                            strings.backgroundImageStrength,
                            style: const TextStyle(fontSize: 14.5),
                          ),
                        ),
                        Text(
                          strings.percent(_backgroundStrength),
                          style: TextStyle(fontSize: 13, color: palette.muted),
                        ),
                      ],
                    ),
                  ),
                  SliderTheme(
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
                      trackShape: const FullWidthSliderTrack(),
                      padding: EdgeInsets.zero,
                    ),
                    child: Semantics(
                      label: strings.backgroundImageStrength,
                      child: Slider(
                        padding: EdgeInsets.zero,
                        value: _backgroundStrength,
                        semanticFormatterCallback: strings.percent,
                        onChanged: disabled
                            ? null
                            : (value) {
                                setState(() {
                                  _preview = 0;
                                  _dragStrength = value;
                                });
                              },
                        onChangeEnd: (value) => _saveBackground(
                          () => widget.settings.setTerminalBackgroundStrength(
                            value,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Hairline(palette: palette),
            SettingsRow(
              title: strings.restoreTerminalSolid,
              trailing: DesignIcon('close', size: 14, color: palette.muted),
              onTap: disabled ? null : _clearBackground,
            ),
          ],
          if (disabled) const LinearProgressIndicator(minHeight: 2),
        ],
      ),
    );
  }

  Widget _previewPanel() => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: palette.background,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: palette.hairline, width: .5),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
          decoration: BoxDecoration(
            color: palette.surface,
            border: Border(
              bottom: BorderSide(color: palette.hairline, width: .5),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  palette.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                flex: 2,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: palette.colors['ui-inset-well'],
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 2,
                      children: [
                        for (final item in [
                          (0, strings.terminal),
                          (1, strings.hosts),
                          (2, 'SFTP'),
                        ])
                          FilterChipButton(
                            label: item.$2,
                            selected: _preview == item.$1,
                            palette: palette,
                            height: 24,
                            verticalPadding: 0,
                            horizontalPadding: 9,
                            selectedColor: palette.colors['ui-surface-2'],
                            onPressed: () => setState(() => _preview = item.$1),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        ContentSizeTransition(
          alignment: Alignment.topCenter,
          child: AnimatedContainer(
            duration: motionDuration(context),
            curve: motionCurve,
            color: _preview == 0
                ? palette.colors['term-bg']
                : palette.background,
            child: _previewContent(),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: palette.surface,
            border: Border(top: BorderSide(color: palette.hairline, width: .5)),
          ),
          child: Row(
            spacing: 4,
            children: [
              Expanded(
                child: Text(
                  palette.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: palette.muted),
                ),
              ),
              for (final token in [
                'ui-bg',
                'ui-surface',
                'accent',
                'term-red',
                'term-green',
                'term-yellow',
                'term-blue',
                'term-magenta',
                'term-cyan',
              ]) ...[
                if (token == 'term-red')
                  Container(
                    width: 1,
                    height: 10,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    color: palette.hairline,
                  ),
                Container(
                  width: 11,
                  height: 9,
                  decoration: BoxDecoration(
                    color: palette.colors[token],
                    borderRadius: BorderRadius.circular(3),
                    border: Border.all(color: palette.hairline, width: .5),
                  ),
                ),
              ],
            ],
          ),
        ),
        Container(
          constraints: const BoxConstraints(minHeight: 32),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: palette.surface,
            border: Border(top: BorderSide(color: palette.hairline, width: .5)),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            runSpacing: 4,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  for (final key in ['Esc', 'Tab', 'Ctrl'])
                    Container(
                      constraints: const BoxConstraints(minHeight: 20),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        color: palette.colors['lg-key'],
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Center(
                        widthFactor: 1,
                        heightFactor: 1,
                        child: Text(
                          key,
                          style: TextStyle(
                            fontFamily: monoFont(context),
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              Text(
                '${AppSettings.fontLabel(widget.settings.font)} · ${widget.settings.fontSize.toString().replaceFirst(RegExp(r'\.0$'), '')}px · ${strings.percent(widget.settings.transparency)}',
                style: TextStyle(
                  fontSize: 12,
                  fontFamily: monoFont(context),
                  color: palette.muted,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _previewContent() {
    final body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: _previewBody(),
    );
    return ContentTransition(
      identity: _preview,
      duration: motionFast,
      child: _preview != 0
          ? body
          : TerminalBackground(
              palette: palette,
              file: widget.settings.terminalBackground,
              strength: _backgroundStrength,
              child: body,
            ),
    );
  }

  // Read-only specimens do not construct workspace records or execute commands.
  Widget _previewBody() {
    if (_preview == 0) {
      final style = TextStyle(
        fontFamily: widget.settings.font,
        fontSize: widget.settings.fontSize,
        height: 1.48,
        color: palette.colors['term-fg'],
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '~/project ',
                  style: TextStyle(color: palette.colors['term-cyan']),
                ),
                TextSpan(
                  text: 'git ',
                  style: TextStyle(color: palette.colors['term-magenta']),
                ),
                TextSpan(
                  text: 'status',
                  style: TextStyle(color: palette.colors['term-blue']),
                ),
              ],
            ),
            style: style,
          ),
          Text(
            '+ ${strings.previewAdded}: src/theme.dart',
            style: style.copyWith(color: palette.colors['term-green']),
          ),
          Text(
            '~ ${strings.previewModified}: pubspec.yaml',
            style: style.copyWith(color: palette.colors['term-yellow']),
          ),
          Text(
            '- ${strings.previewDeleted}: old-theme.dart',
            style: style.copyWith(color: palette.colors['term-red']),
          ),
          Row(
            children: [
              Text(
                '> ',
                style: style.copyWith(color: palette.colors['term-muted']),
              ),
              Container(
                width: widget.settings.fontSize * .6,
                height: widget.settings.fontSize * 1.2,
                color: palette.colors['term-fg'],
              ),
            ],
          ),
        ],
      );
    }
    Widget badge(String label) =>
        Text(label, style: TextStyle(fontSize: 12, color: palette.accent));
    Widget action(String label) => Container(
      constraints: const BoxConstraints(minHeight: 22),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: palette.colors['cta-bg'],
        borderRadius: BorderRadius.circular(100),
      ),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: palette.colors['cta-ink'],
          ),
        ),
      ),
    );
    Widget hostName(String name, {required bool connected}) => Wrap(
      spacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: connected ? palette.colors['ok'] : palette.muted,
          ),
        ),
        Text(
          name,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
        ),
        if (connected) badge(strings.connected),
      ],
    );
    final mono = TextStyle(
      fontSize: 12,
      fontFamily: monoFont(context),
      color: palette.ink,
    );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.hairline, width: .5),
      ),
      child: Column(
        children: _preview == 1
            ? [
                _previewRow(
                  hostName(strings.previewPrimaryHost, connected: true),
                  action(strings.connect),
                ),
                _previewRow(
                  hostName(strings.previewBackupHost, connected: false),
                  Text(
                    'backup.example',
                    style: mono.copyWith(color: palette.muted),
                  ),
                  divider: true,
                ),
              ]
            : [
                _previewRow(
                  Text('/home/demo', style: mono),
                  action('↑ ${strings.upload}'),
                ),
                _previewRow(
                  Text('config.yaml', style: mono),
                  badge(strings.reuseConnection),
                  divider: true,
                ),
              ],
      ),
    );
  }

  Widget _previewRow(Widget leading, Widget trailing, {bool divider = false}) =>
      Container(
        constraints: const BoxConstraints(minHeight: 32),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          border: divider
              ? Border(top: BorderSide(color: palette.hairline, width: .5))
              : null,
        ),
        child: Row(
          children: [
            Expanded(child: leading),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * .35,
              ),
              child: trailing,
            ),
          ],
        ),
      );

  // Typography and color samples are design assets, never terminal output.
  Widget _typeSample(AppPalette theme) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: 'Aa ',
          style: TextStyle(color: theme.colors['term-cyan']),
        ),
        TextSpan(
          text: 'Bb ',
          style: TextStyle(color: theme.colors['term-magenta']),
        ),
        TextSpan(
          text: '012',
          style: TextStyle(color: theme.colors['term-blue']),
        ),
      ],
    ),
    style: TextStyle(
      fontFamily: widget.settings.font,
      fontSize: 12,
      height: 1.48,
    ),
  );

  Widget _colorStrip(AppPalette theme) => ExcludeSemantics(
    child: Row(
      children: [
        for (final token in [
          'term-red',
          'term-green',
          'term-yellow',
          'term-blue',
          'term-magenta',
          'term-cyan',
        ])
          Expanded(
            child: Container(
              height: 5,
              margin: const EdgeInsetsDirectional.only(end: 3),
              decoration: BoxDecoration(
                color: theme.colors[token],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _card(AppPalette theme) {
    final selected = theme.id == palette.id;
    return Semantics(
      button: true,
      selected: selected,
      label: theme.name,
      excludeSemantics: true,
      onTap: widget.onSelected == null ? null : () => widget.onSelected!(theme),
      child: Material(
        color: selected ? palette.colors['ui-surface-2'] : palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? palette.accent : Colors.transparent,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onSelected == null
              ? null
              : () => widget.onSelected!(theme),
          child: Padding(
            padding: const EdgeInsets.all(9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: theme.colors['term-bg'],
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: theme.hairline, width: .5),
                    ),
                    child: ExcludeSemantics(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: _typeSample(theme),
                            ),
                          ),
                          _colorStrip(theme),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              theme.name,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 1),
                            Text(
                              strings.themeDescription(
                                theme.id.replaceAll('-', '_'),
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                color: palette.muted,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      if (selected)
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: Center(
                            child: DesignIcon(
                              'check',
                              size: 14,
                              color: palette.accent,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
