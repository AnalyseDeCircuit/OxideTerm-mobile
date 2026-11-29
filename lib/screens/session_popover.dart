import 'package:material_ui/material_ui.dart';

import '../design/app_palette.dart';
import '../design/components.dart';
import '../design/motion.dart';

class SessionPopover extends StatefulWidget {
  const SessionPopover({
    super.key,
    required this.palette,
    required this.transparency,
    required this.onDismiss,
    required this.child,
    this.visible = true,
    this.compactEnd = false,
  });
  final AppPalette palette;
  final double transparency;
  final VoidCallback onDismiss;
  final Widget child;
  final bool visible;
  final bool compactEnd;
  @override
  State<SessionPopover> createState() => _SessionPopoverState();
}

class _SessionPopoverState extends State<SessionPopover>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _animation;
  Widget? _content;
  bool _compactEnd = false;

  @override
  void initState() {
    super.initState();
    _content = widget.visible ? widget.child : null;
    _compactEnd = widget.compactEnd;
    _controller = AnimationController(vsync: this, duration: motionFast)
      ..addStatusListener((status) {
        if (status == AnimationStatus.dismissed &&
            !widget.visible &&
            _content != null) {
          setState(() => _content = null);
        }
      });
    _animation = CurvedAnimation(parent: _controller, curve: motionCurve);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller.duration = motionDuration(context);
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = widget.visible ? 1 : 0;
    } else if (widget.visible) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  void didUpdateWidget(SessionPopover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible) {
      _content = widget.child;
      _compactEnd = widget.compactEnd;
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    _controller.dispose();
    _content = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _animation,
    builder: (context, _) {
      final content = _content;
      if (content == null) return const SizedBox.shrink();
      final value = _animation.value;
      return IgnorePointer(
        ignoring: !widget.visible,
        child: ExcludeSemantics(
          excluding: !widget.visible,
          child: Opacity(
            opacity: value,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final maxWidth = (constraints.maxWidth - 24).clamp(
                  0.0,
                  double.infinity,
                );
                final scaleFactor = MediaQuery.textScalerOf(context).scale(1);
                final targetWidth = scaleFactor > 1.25 ? 276.0 : 232.0;
                final compactWidth = targetWidth > maxWidth
                    ? maxWidth
                    : targetWidth;
                return Stack(
                  children: [
                    Positioned.fill(
                      child: GestureDetector(
                        onTap: widget.onDismiss,
                        child: ColoredBox(
                          color: widget.palette.colors['scrim-bg']!,
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      top: 44,
                      start: _compactEnd ? null : 12,
                      end: 12,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: (constraints.maxHeight - 52).clamp(
                            0,
                            double.infinity,
                          ),
                          maxWidth: maxWidth,
                        ),
                        child: Transform.translate(
                          offset: Offset(0, -6 * (1 - value)),
                          child: Transform.scale(
                            scale: .98 + .02 * value,
                            alignment: _compactEnd
                                ? AlignmentDirectional.topEnd
                                : Alignment.topCenter,
                            child: GlassSurface(
                              palette: widget.palette,
                              transparency: widget.transparency,
                              elevated: true,
                              radius: 20,
                              child: Material(
                                type: MaterialType.transparency,
                                child: SingleChildScrollView(
                                  padding: _compactEnd
                                      ? const EdgeInsets.symmetric(vertical: 4)
                                      : const EdgeInsets.all(8),
                                  child: _compactEnd
                                      ? SizedBox(
                                          width: compactWidth,
                                          child: content,
                                        )
                                      : content,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
    },
  );
}
