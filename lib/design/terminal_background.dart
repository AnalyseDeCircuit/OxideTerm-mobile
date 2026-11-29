import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'app_palette.dart';

/// How a terminal background image fits the terminal viewport.
enum TerminalBackgroundFit { cover, contain, fill, tile }

/// The image is clipped to the text area, behind the terminal's cell colors.
class TerminalBackground extends StatelessWidget {
  const TerminalBackground({
    super.key,
    required this.palette,
    required this.file,
    required this.strength,
    this.fit = TerminalBackgroundFit.cover,
    this.alignment = Alignment.center,
    required this.child,
  });

  final AppPalette palette;
  final File? file;
  final double strength;
  final TerminalBackgroundFit fit;
  final Alignment alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final background = palette.colors['term-bg']!;
    final image = file;
    if (image == null || strength == 0 || MediaQuery.highContrastOf(context)) {
      return ColoredBox(color: background, child: child);
    }

    final boxFit = switch (fit) {
      TerminalBackgroundFit.cover => BoxFit.cover,
      TerminalBackgroundFit.contain => BoxFit.contain,
      TerminalBackgroundFit.fill => BoxFit.fill,
      TerminalBackgroundFit.tile => BoxFit.none,
    };
    final repeat = fit == TerminalBackgroundFit.tile
        ? ImageRepeat.repeat
        : ImageRepeat.noRepeat;

    return ColoredBox(
      color: background,
      child: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: ClipRect(
                child: Image.file(
                  image,
                  fit: boxFit,
                  repeat: repeat,
                  alignment: alignment,
                  // Updating the color filter repaints even with a cached image.
                  color: const Color(0xffffffff)
                      .withValues(alpha: _imageAlpha(background)),
                  colorBlendMode: BlendMode.dstIn,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }

  double _imageAlpha(Color background) {
    final foreground = palette.colors['term-fg']!.computeLuminance();
    final base = background.computeLuminance();
    final lightText = foreground > base;
    double contrast(double behind) => lightText
        ? (foreground + .05) / (behind + .05)
        : (behind + .05) / (foreground + .05);

    // Bound even the brightest/darkest pixels under the normal text color.
    final target = math.min(4.5, contrast(base));
    final worst = lightText ? const Color(0xffffffff) : const Color(0xff000000);
    double contrastAt(double alpha) => contrast(
      Color.alphaBlend(
        worst.withValues(alpha: alpha),
        background,
      ).computeLuminance(),
    );
    final desired = .32 * strength;
    if (contrastAt(desired) >= target) return desired;
    var low = 0.0;
    var high = desired;
    for (var i = 0; i < 8; i++) {
      final mid = (low + high) / 2;
      if (contrastAt(mid) < target) {
        high = mid;
      } else {
        low = mid;
      }
    }
    return low;
  }
}
