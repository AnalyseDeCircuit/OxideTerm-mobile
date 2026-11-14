import 'package:material_ui/material_ui.dart';

import '../design/app_palette.dart';
import '../design/components.dart';
import '../design/motion.dart';

class SessionPopover extends StatelessWidget {
  const SessionPopover({
    super.key,
    required this.palette,
    required this.transparency,
    required this.onDismiss,
    required this.child,
  });
  final AppPalette palette;
  final double transparency;
  final VoidCallback onDismiss;
  final Widget child;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: onDismiss,
            child: ColoredBox(color: palette.colors['scrim-bg']!),
          ),
        ),
        PositionedDirectional(
          top: 44,
          start: 12,
          end: 12,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: (constraints.maxHeight - 52).clamp(0, double.infinity),
            ),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: motionDuration(context),
              curve: motionCurve,
              builder: (context, value, child) => Transform.translate(
                offset: Offset(0, -6 * (1 - value)),
                child: Transform.scale(
                  scale: .98 + .02 * value,
                  alignment: Alignment.topCenter,
                  child: child,
                ),
              ),
              child: GlassSurface(
                palette: palette,
                transparency: transparency,
                elevated: true,
                radius: 20,
                child: Material(
                  type: MaterialType.transparency,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(8),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
