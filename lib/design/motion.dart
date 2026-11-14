import 'package:material_ui/material_ui.dart';

// Match the prototype's --dur-fast, --dur-med and --ease-out tokens.
const motionFast = Duration(milliseconds: 140);
const motionMedium = Duration(milliseconds: 220);
const motionCurve = Cubic(.16, 1, .3, 1);

Duration motionDuration(
  BuildContext context, [
  Duration duration = motionFast,
]) => MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;

/// Keep departing content visible, but never interactive or announced twice.
class ContentTransition extends StatelessWidget {
  const ContentTransition({
    super.key,
    required this.identity,
    required this.child,
    this.duration = motionMedium,
  });

  final Object? identity;
  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: motionDuration(context, duration),
    switchInCurve: const Interval(.5, 1, curve: motionCurve),
    switchOutCurve: const Interval(.5, 1, curve: motionCurve),
    layoutBuilder: (current, previous) => Stack(
      alignment: Alignment.topCenter,
      children: [
        if (!MediaQuery.disableAnimationsOf(context))
          for (final child in previous)
            IgnorePointer(
              child: ExcludeFocus(child: ExcludeSemantics(child: child)),
            ),
        ?current,
      ],
    ),
    child: KeyedSubtree(key: ValueKey(identity), child: child),
  );
}

class ContentSizeTransition extends StatefulWidget {
  const ContentSizeTransition({
    super.key,
    required this.child,
    this.alignment = Alignment.topCenter,
  });
  final Widget child;
  final AlignmentGeometry alignment;

  @override
  State<ContentSizeTransition> createState() => _ContentSizeTransitionState();
}

class _ContentSizeTransitionState extends State<ContentSizeTransition> {
  // Keep form fields and their focus when reduced motion changes at runtime.
  final _contentKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final content = KeyedSubtree(key: _contentKey, child: widget.child);
    // A zero-duration AnimatedSize completes during layout in this Flutter SDK.
    // Bypass it entirely when animation is disabled.
    if (MediaQuery.disableAnimationsOf(context)) return content;
    return AnimatedSize(
      duration: motionMedium,
      curve: motionCurve,
      alignment: widget.alignment,
      child: content,
    );
  }
}

/// Visual press feedback without competing with the child's tap/drag gestures.
class PressFeedback extends StatefulWidget {
  const PressFeedback({super.key, required this.child, this.enabled = true});
  final Widget child;
  final bool enabled;

  @override
  State<PressFeedback> createState() => _PressFeedbackState();
}

class _PressFeedbackState extends State<PressFeedback> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: widget.enabled ? (_) => _setPressed(true) : null,
    onPointerUp: (_) => _setPressed(false),
    onPointerCancel: (_) => _setPressed(false),
    onPointerMove: (_) => _setPressed(false),
    child: AnimatedScale(
      scale:
          _pressed && widget.enabled && !MediaQuery.disableAnimationsOf(context)
          ? .97
          : 1,
      duration: motionDuration(context),
      curve: motionCurve,
      child: widget.child,
    ),
  );
}
