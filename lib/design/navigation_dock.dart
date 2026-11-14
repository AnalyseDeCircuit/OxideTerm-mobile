import 'package:material_ui/material_ui.dart';

import '../l10n/generated/app_localizations.dart';
import 'app_palette.dart';
import 'components.dart';
import 'motion.dart';

class NavigationDock extends StatelessWidget {
  const NavigationDock({
    super.key,
    required this.palette,
    required this.transparency,
    required this.selectedIndex,
    required this.onSelected,
    this.knownHosts = false,
    this.onAction,
    this.showAction = true,
    this.actionIcon,
    this.actionLabel,
  });
  final AppPalette palette;
  final double transparency;
  final int selectedIndex;
  final bool knownHosts;
  final ValueChanged<int> onSelected;
  final VoidCallback? onAction;
  final bool showAction;
  final String? actionIcon, actionLabel;
  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final titles = [
      strings.hosts,
      strings.files,
      strings.keys,
      strings.settings,
    ];
    final action = switch (selectedIndex) {
      0 => strings.newHost,
      1 => strings.quickSftp,
      _ => strings.newKey,
    };
    final hasAction =
        showAction && selectedIndex < 3 && !(selectedIndex == 2 && knownHosts);
    final tabWidths = [
      for (var i = 0; i < titles.length; i++) _tabWidth(context, titles[i], i),
    ];
    final tabFlex = [for (final width in tabWidths) (width * 1000).round()];
    final totalFlex = tabFlex.reduce((a, b) => a + b);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 430),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: GlassSurface(
                palette: palette,
                transparency: transparency,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4.5,
                    vertical: 4,
                  ),
                  child: SizedBox(
                    width: tabWidths.reduce((a, b) => a + b) + 6,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final unit = (constraints.maxWidth - 6) / totalFlex;
                        final start =
                            tabFlex
                                    .take(selectedIndex)
                                    .fold<int>(0, (a, b) => a + b) *
                                unit +
                            selectedIndex * 2;
                        return Stack(
                          children: [
                            AnimatedPositionedDirectional(
                              duration: motionDuration(context, motionMedium),
                              curve: motionCurve,
                              start: start,
                              top: 0,
                              bottom: 0,
                              width: tabFlex[selectedIndex] * unit,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: palette.selection,
                                  borderRadius: BorderRadius.circular(100),
                                ),
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: 2,
                              children: [
                                for (var i = 0; i < titles.length; i++)
                                  Expanded(
                                    flex: tabFlex[i],
                                    child: Semantics(
                                      selected: selectedIndex == i,
                                      button: true,
                                      label: titles[i],
                                      excludeSemantics: true,
                                      onTap: () => onSelected(i),
                                      child: Tooltip(
                                        message: titles[i],
                                        child: Material(
                                          type: MaterialType.transparency,
                                          borderRadius: BorderRadius.circular(
                                            100,
                                          ),
                                          child: PressFeedback(
                                            child: InkWell(
                                              onTap: () => onSelected(i),
                                              borderRadius:
                                                  BorderRadius.circular(100),
                                              child: ConstrainedBox(
                                                constraints:
                                                    const BoxConstraints(
                                                      minHeight: 36,
                                                    ),
                                                child: Padding(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                        vertical: 8,
                                                      ),
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    children: [
                                                      DesignIcon(
                                                        [
                                                          'server',
                                                          'folder',
                                                          'key',
                                                          'sliders',
                                                        ][i],
                                                        size: 14.5,
                                                        color:
                                                            selectedIndex == i
                                                            ? palette.ink
                                                            : palette.secondary,
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Flexible(
                                                        child: Text(
                                                          titles[i],
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style: TextStyle(
                                                            fontSize: 12,
                                                            fontWeight:
                                                                selectedIndex ==
                                                                    i
                                                                ? FontWeight
                                                                      .w600
                                                                : FontWeight
                                                                      .w500,
                                                            color:
                                                                selectedIndex ==
                                                                    i
                                                                ? palette.ink
                                                                : palette
                                                                      .secondary,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            if (hasAction) ...[
              const SizedBox(width: 8),
              GlassSurface(
                palette: palette,
                transparency: transparency,
                child: SmallIconButton(
                  width: 44,
                  iconSize: 18,
                  icon: actionIcon ?? (selectedIndex == 1 ? 'bolt' : 'plus'),
                  label: actionLabel ?? action,
                  onPressed: onAction,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  double _tabWidth(BuildContext context, String title, int index) {
    final painter = TextPainter(
      text: TextSpan(
        text: title,
        style: Theme.of(context).textTheme.bodyMedium!.copyWith(
          fontSize: 12,
          fontWeight: selectedIndex == index
              ? FontWeight.w600
              : FontWeight.w500,
        ),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width + 20 + 14.5 + 4;
    painter.dispose();
    return width;
  }
}

class DockVignette extends StatelessWidget {
  const DockVignette({super.key, required this.palette});
  final AppPalette palette;
  @override
  Widget build(BuildContext context) => PositionedDirectional(
    start: 0,
    end: 0,
    bottom: 0,
    height: 80,
    child: IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            stops: const [.12, .55, 1],
            colors: [
              palette.background,
              palette.background.withValues(alpha: .72),
              palette.background.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    ),
  );
}
