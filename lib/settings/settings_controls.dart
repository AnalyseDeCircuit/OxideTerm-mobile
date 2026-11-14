import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../design/app_palette.dart';
import '../design/motion.dart';

class CompactSwitch extends StatelessWidget {
  const CompactSwitch({
    super.key,
    required this.value,
    required this.label,
    required this.palette,
    required this.onChanged,
    this.layoutHeight = 44,
    this.activeColor,
  });
  final bool value;
  final String label;
  final AppPalette palette;
  final ValueChanged<bool>? onChanged;
  final double layoutHeight;
  final Color? activeColor;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    toggled: value,
    enabled: onChanged != null,
    child: InkWell(
      onTap: onChanged == null ? null : () => onChanged!(!value),
      borderRadius: BorderRadius.circular(24),
      child: SizedBox(
        width: 40,
        height: layoutHeight,
        child: Center(
          child: AnimatedContainer(
            duration: motionDuration(context),
            curve: motionCurve,
            width: 40,
            height: 24,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: value
                  ? activeColor ?? palette.colors['ok']
                  : palette.colors['switch-off'],
              borderRadius: BorderRadius.circular(24),
            ),
            child: AnimatedAlign(
              duration: motionDuration(context),
              curve: motionCurve,
              alignment: value
                  ? AlignmentDirectional.centerEnd
                  : AlignmentDirectional.centerStart,
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: palette.colors['control-knob'],
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class NumericSettingInput extends StatefulWidget {
  const NumericSettingInput({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.unit,
    required this.label,
    required this.palette,
    required this.onSubmitted,
    required this.onInvalid,
    this.embedded = false,
  });
  final double value;
  final double min;
  final double max;
  final String unit;
  final String label;
  final AppPalette palette;
  final ValueChanged<double> onSubmitted;
  final VoidCallback onInvalid;
  final bool embedded;

  @override
  State<NumericSettingInput> createState() => _NumericSettingInputState();
}

class _NumericSettingInputState extends State<NumericSettingInput> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  late NumberFormat _format;
  static const _numberStyle = TextStyle(
    fontSize: 13,
    fontFamily: 'JetBrains Mono',
    height: 1.2,
    letterSpacing: 0,
    fontWeight: FontWeight.w600,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _format = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toString(),
    );
    _controller.text = _format.format(widget.value);
  }

  @override
  void didUpdateWidget(NumericSettingInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _controller.text = _format.format(widget.value);
    }
  }

  void _submit() {
    final value = _format.tryParse(_controller.text)?.toDouble();
    if (value == null ||
        !value.isFinite ||
        value < widget.min ||
        value > widget.max) {
      widget.onInvalid();
      _controller.text = _format.format(widget.value);
    } else if (value != widget.value) {
      widget.onSubmitted(value);
    }
    _focus.unfocus();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final numberStyle = _numberStyle.copyWith(fontFamily: monoFont(context));
    final painter = TextPainter(
      text: TextSpan(text: _controller.text, style: numberStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    // Keep the design's minimum width; decimals also need room for the caret.
    final inputWidth = (painter.width + 3).ceilToDouble().clamp(
      36.0,
      MediaQuery.sizeOf(context).width * .3,
    );
    painter.dispose();
    return Container(
      height: 32,
      padding: EdgeInsets.symmetric(horizontal: widget.embedded ? 6 : 8),
      decoration: BoxDecoration(
        color: widget.embedded ? null : widget.palette.colors['ui-inset-well'],
        borderRadius: widget.embedded ? null : BorderRadius.circular(8),
        border: widget.embedded
            ? Border.symmetric(
                vertical: BorderSide(color: widget.palette.hairline, width: .5),
              )
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: inputWidth,
            child: Semantics(
              label: widget.label,
              child: TextField(
                controller: _controller,
                focusNode: _focus,
                textAlign: TextAlign.end,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.done,
                onEditingComplete: _submit,
                onChanged: (_) => setState(() {}),
                onTapOutside: (_) {
                  if (_focus.hasFocus) _submit();
                },
                style: numberStyle,
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
          ),
          const SizedBox(width: 2),
          Text(
            widget.unit,
            style: TextStyle(
              fontSize: 12,
              fontFamily: monoFont(context),
              height: 1.2,
              letterSpacing: 0,
              color: widget.palette.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class FullWidthSliderTrack extends RoundedRectSliderTrackShape {
  const FullWidthSliderTrack();

  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) => Rect.fromLTWH(
    offset.dx,
    offset.dy + (parentBox.size.height - 4) / 2,
    parentBox.size.width,
    4,
  );
}
