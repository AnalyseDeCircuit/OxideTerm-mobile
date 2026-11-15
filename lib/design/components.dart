import 'dart:ui';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import 'app_palette.dart';
import 'motion.dart';

class DesignIcon extends StatelessWidget {
  const DesignIcon(this.name, {super.key, this.size = 16, this.color});
  final String name;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/icons/$name.svg',
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(
      color ?? DefaultTextStyle.of(context).style.color!,
      BlendMode.srcIn,
    ),
    excludeFromSemantics: true,
  );
}

class SurfaceGroup extends StatelessWidget {
  const SurfaceGroup({super.key, required this.palette, required this.child});
  final AppPalette palette;
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: palette.surface,
    borderRadius: BorderRadius.circular(20),
    clipBehavior: Clip.antiAlias,
    child: ContentSizeTransition(alignment: Alignment.topCenter, child: child),
  );
}

class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.palette,
    required this.transparency,
    required this.child,
    this.radius = 100,
    this.elevated = false,
  });
  final AppPalette palette;
  final double transparency;
  final Widget child;
  final double radius;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final opaque =
        MediaQuery.highContrastOf(context) ||
        MediaQuery.disableAnimationsOf(context);
    final fill = ((1 - transparency * .86) * 100).round();
    final opacity = elevated
        ? (fill + (100 - fill) * .38).round() / 100
        : fill / 100;
    final content = DecoratedBox(
      decoration: BoxDecoration(
        color: (elevated ? palette.colors['ui-surface-2']! : palette.surface)
            .withValues(alpha: opaque ? 1 : opacity),
        border: Border.all(color: palette.colors['lg-border']!, width: .5),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: child,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: palette.colors['lg-shadow']!,
            offset: const Offset(0, 4),
            blurRadius: 16,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: opaque
            ? content
            : BackdropFilter(
                filter: ImageFilter.compose(
                  // CSS saturate(165%) applied to the backdrop, not the content.
                  outer: const ColorFilter.matrix([
                    1.51155,
                    -.46475,
                    -.0468,
                    0,
                    0,
                    -.13845,
                    1.18525,
                    -.0468,
                    0,
                    0,
                    -.13845,
                    -.46475,
                    1.6032,
                    0,
                    0,
                    0,
                    0,
                    0,
                    1,
                    0,
                  ]),
                  inner: ImageFilter.blur(
                    sigmaX: transparency == 0
                        ? 0
                        : (8 + transparency * 28).roundToDouble(),
                    sigmaY: transparency == 0
                        ? 0
                        : (8 + transparency * 28).roundToDouble(),
                  ),
                ),
                child: content,
              ),
      ),
    );
  }
}

class SmallIconButton extends StatelessWidget {
  const SmallIconButton({
    super.key,
    required this.icon,
    required this.label,
    this.onPressed,
    this.width = 32,
    this.iconSize = 16.5,
    this.color,
  });
  final String icon;
  final String label;
  final VoidCallback? onPressed;
  final double width;
  final double iconSize;
  final Color? color;

  @override
  Widget build(BuildContext context) => PressFeedback(
    enabled: onPressed != null,
    child: IconButton(
      tooltip: label,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        minimumSize: Size.square(width),
        fixedSize: Size.square(width),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: EdgeInsets.zero,
      ),
      icon: DesignIcon(
        icon,
        size: iconSize,
        color: onPressed == null
            ? Theme.of(context).colorScheme.onSurface.withValues(alpha: .3)
            : color ?? Theme.of(context).colorScheme.onSurface,
      ),
    ),
  );
}

class FilterChipButton extends StatelessWidget {
  const FilterChipButton({
    super.key,
    required this.label,
    required this.selected,
    required this.palette,
    required this.onPressed,
    this.height = 28,
    this.horizontalPadding = 11,
    this.selectedColor,
    this.verticalPadding = 2,
  });
  final String label;
  final bool selected;
  final AppPalette palette;
  final VoidCallback onPressed;
  final double height, horizontalPadding;
  final double verticalPadding;
  final Color? selectedColor;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(100),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: verticalPadding),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: AnimatedContainer(
            duration: motionDuration(context),
            curve: motionCurve,
            constraints: BoxConstraints(minHeight: height),
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: 2,
            ),
            decoration: BoxDecoration(
              color: selected
                  ? selectedColor ?? palette.selection
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(100),
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  letterSpacing: 0,
                  fontWeight: FontWeight.w500,
                  color: selected ? palette.ink : palette.muted,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.title,
    required this.trailing,
    this.onTap,
  });
  final String title;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: onTap != null,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: LayoutBuilder(
              builder: (context, constraints) => Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14.5,
                        letterSpacing: 0,
                        fontVariations: [FontVariation('wght', 470)],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: (constraints.maxWidth - 48 - 12).clamp(
                        0,
                        double.infinity,
                      ),
                    ),
                    child: trailing,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
