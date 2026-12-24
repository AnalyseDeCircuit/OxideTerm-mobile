import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart' show SystemChannels;
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/app_localizations.dart';
import 'app_palette.dart';
import 'components.dart';
import 'motion.dart';

class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    required this.palette,
    this.backLabel,
    this.onBack,
    this.trailing,
    this.showBackIcon = true,
    this.compactSides = false,
  });
  final String title;
  final AppPalette palette;
  final String? backLabel;
  final VoidCallback? onBack;
  final Widget? trailing;
  final bool showBackIcon;
  final bool compactSides;
  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 44),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final label = backLabel ?? AppLocalizations.of(context).back;
          final backStyle = Theme.of(context).textTheme.bodyMedium!
              .copyWith(fontSize: 13, color: palette.secondary);
          final painter = TextPainter(
            text: TextSpan(text: label, style: backStyle),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          )..layout();
          final sideLimit = constraints.maxWidth * (compactSides ? .23 : .3);
          final labeledWidth = painter.width + 16 + (showBackIcon ? 16 : 0);
          final iconOnly = showBackIcon && labeledWidth > sideLimit;
          final sideWidth = iconOnly && trailing == null
              ? 44.0.clamp(0.0, sideLimit)
              : sideLimit;
          final backWidth = (iconOnly ? 32.0 : labeledWidth).clamp(
            0.0,
            sideLimit,
          );
          painter.dispose();
          return Row(
            spacing: 8,
            children: [
              if (onBack != null)
                SizedBox(
                  width: sideWidth,
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    heightFactor: 1,
                    child: SizedBox(
                      width: backWidth,
                      child: Tooltip(
                        message: AppLocalizations.of(context).back,
                        child: InkWell(
                          onTap: onBack,
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            child: Row(
                              children: [
                                if (showBackIcon)
                                  DesignIcon(
                                    'back',
                                    size: 16,
                                    color: palette.secondary,
                                  ),
                                if (!iconOnly)
                                  Flexible(
                                    child: Text(
                                      label,
                                      style: backStyle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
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
              Expanded(
                child: Text(
                  title,
                  textAlign: onBack == null
                      ? TextAlign.start
                      : TextAlign.center,
                  style: TextStyle(
                    fontSize: onBack == null ? 17 : 15.5,
                    fontWeight: FontWeight.w600,
                    fontVariations: [
                      FontVariation('wght', onBack == null ? 650 : 620),
                    ],
                    letterSpacing: onBack == null ? -.408 : -.279,
                  ),
                ),
              ),
              if (onBack != null)
                SizedBox(
                  width: sideWidth,
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    heightFactor: 1,
                    child: trailing,
                  ),
                )
              else if (trailing != null)
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: sideLimit),
                  child: trailing!,
                ),
            ],
          );
        },
      ),
    ),
  );
}

class Hairline extends StatelessWidget {
  const Hairline({super.key, required this.palette, this.start = 16});
  final AppPalette palette;
  final double start;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 0,
    width: double.infinity,
    child: OverflowBox(
      minHeight: .5,
      maxHeight: .5,
      alignment: Alignment.topCenter,
      child: Padding(
        padding: EdgeInsetsDirectional.only(start: start),
        child: ColoredBox(color: palette.hairline),
      ),
    ),
  );
}

class ActionButton extends StatelessWidget {
  const ActionButton({
    super.key,
    required this.label,
    required this.palette,
    this.onPressed,
    this.primary = false,
    this.danger = false,
    this.height = 44,
    this.icon,
    this.fontSize,
    this.filledDanger = true,
  });
  final String label;
  final AppPalette palette;
  final VoidCallback? onPressed;
  final bool primary;
  final bool danger;
  final double height;
  final String? icon;
  final double? fontSize;
  final bool filledDanger;
  @override
  Widget build(BuildContext context) {
    final background = danger
        ? palette.colors[filledDanger
              ? 'danger'
              : height == 36
              ? 'lg-key'
              : 'danger-soft']!
        : primary
        ? palette.colors['cta-bg']!
        : height == 40 || height == 36
        ? palette.colors['lg-key']!
        : palette.surface;
    final foreground = danger
        ? palette.colors[filledDanger ? 'danger-ink' : 'danger']!
        : primary
        ? palette.colors['cta-ink']!
        : palette.ink;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: Opacity(
        opacity: onPressed == null ? .55 : 1,
        child: PressFeedback(
          enabled: onPressed != null,
          child: Material(
            color: background,
            animationDuration: motionDuration(context),
            borderRadius: BorderRadius.circular(
              height == 44
                  ? 14
                  : height == 40
                  ? 12
                  : 10,
            ),
            child: InkWell(
              onTap: onPressed,
              borderRadius: BorderRadius.circular(
                height == 44
                    ? 14
                    : height == 40
                    ? 12
                    : 10,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: height),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (icon != null) ...[
                        DesignIcon(
                          icon!,
                          size: height == 40 ? 14 : 16,
                          color: foreground,
                        ),
                        const SizedBox(width: 6),
                      ],
                      Flexible(
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: fontSize ?? (height == 44 ? 13 : 12),
                            fontWeight: FontWeight.w600,
                            color: foreground,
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
    );
  }
}

class TextAction extends StatelessWidget {
  const TextAction(
    this.label, {
    super.key,
    required this.palette,
    this.onPressed,
    this.danger = false,
    this.compact = false,
  });
  final String label;
  final AppPalette palette;
  final VoidCallback? onPressed;
  final bool danger;
  final bool compact;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onPressed != null,
    child: InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        constraints: BoxConstraints(minHeight: compact ? 24 : 32),
        padding: EdgeInsets.symmetric(horizontal: 8, vertical: compact ? 2 : 4),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            label,
            style: TextStyle(
              fontSize: compact ? 12 : 13,
              fontWeight: FontWeight.w500,
              color: (danger ? palette.colors['danger']! : palette.accent)
                  .withValues(alpha: onPressed == null ? .45 : 1),
            ),
          ),
        ),
      ),
    ),
  );
}

class GroupChip extends StatelessWidget {
  const GroupChip(
    this.label, {
    super.key,
    required this.palette,
    required this.onPressed,
    this.selected = false,
    this.icon,
  });
  final String label;
  final AppPalette palette;
  final VoidCallback? onPressed;
  final bool selected;
  final String? icon;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(100),
      child: AnimatedContainer(
        duration: motionDuration(context),
        curve: motionCurve,
        constraints: const BoxConstraints(minHeight: 30),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
        decoration: BoxDecoration(
          color: selected
              ? palette.colors['accent-soft']
              : palette.colors['ui-inset-well'],
          borderRadius: BorderRadius.circular(100),
          border: Border.all(
            color: selected ? palette.accent : palette.hairline,
            width: .5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              DesignIcon(icon!, size: 12, color: palette.accent),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? palette.accent : palette.secondary,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// Flutter Android adds TYPE_TEXT_VARIATION_VISIBLE_PASSWORD when suggestions
// are disabled. Keep ordinary text on the user's IME without autocorrection.
bool get plainTextSuggestions =>
    defaultTargetPlatform == TargetPlatform.android;

class InlineField extends StatelessWidget {
  const InlineField({
    super.key,
    required this.controller,
    required this.label,
    required this.palette,
    this.hint,
    this.mono = false,
    this.obscure = false,
    this.sensitive = false,
    this.enabled = true,
    this.keyboardType,
    this.textInputAction,
    this.onChanged,
    this.onSubmitted,
    this.align = TextAlign.end,
    this.maxLines = 1,
    this.fontSize,
    this.contentPadding = const EdgeInsets.symmetric(vertical: 8),
    this.lineHeight,
    this.focusNode,
  });
  final TextEditingController controller;
  final String label;
  final String? hint;
  final AppPalette palette;
  final bool mono, obscure, enabled;
  // Includes revealed secrets and multiline private keys.
  final bool sensitive;
  final FocusNode? focusNode;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextAlign align;
  final int maxLines;
  final double? fontSize;
  final EdgeInsetsGeometry contentPadding;
  final double? lineHeight;
  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: TextField(
      controller: controller,
      focusNode: focusNode,
      obscureText: obscure,
      enabled: enabled,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      maxLines: obscure ? 1 : maxLines,
      autocorrect: false,
      enableSuggestions: plainTextSuggestions && !obscure && !sensitive,
      enableIMEPersonalizedLearning: false,
      textAlign: align,
      style: TextStyle(
        fontSize: fontSize ?? (mono ? 13 : 14.5),
        height: lineHeight,
        fontFamily: mono ? monoFont(context) : null,
        color: palette.ink,
        letterSpacing: 0,
      ),
      decoration: InputDecoration(
        isDense: true,
        border: InputBorder.none,
        hintText: hint,
        hintStyle: TextStyle(color: palette.muted),
        contentPadding: contentPadding,
      ),
    ),
  );
}

/// Focuses an inline field and asks the platform to show the input method.
void focusInlineField(FocusNode focusNode) {
  focusNode.requestFocus();
  SystemChannels.textInput.invokeMethod<void>('TextInput.show');
}

class FieldRow extends StatelessWidget {
  const FieldRow({
    super.key,
    required this.label,
    required this.child,
    this.sheet = false,
  });
  final String label;
  final Widget child;
  final bool sheet;
  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(minHeight: sheet ? 42 : 44),
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: sheet ? 12 : 16),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: 48,
                maxWidth: constraints.maxWidth * .5,
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: sheet ? 12 : 14.5,
                  fontVariations: [FontVariation('wght', sheet ? 540 : 470)],
                  color: sheet
                      ? Theme.of(context).colorScheme.onSurfaceVariant
                      : null,
                ),
              ),
            ),
            SizedBox(width: sheet ? 8 : 12),
            Expanded(child: child),
          ],
        ),
      ),
    ),
  );
}

class InsetGroup extends StatelessWidget {
  const InsetGroup({super.key, required this.palette, required this.child});
  final AppPalette palette;
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: palette.colors['ui-inset-well'],
      border: Border.all(color: palette.hairline, width: .5),
      borderRadius: BorderRadius.circular(14),
    ),
    child: child,
  );
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(
    this.title, {
    super.key,
    required this.palette,
    this.trailing,
  });
  final String title;
  final AppPalette palette;
  final String? trailing;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: palette.muted,
            ),
          ),
        ),
        if (trailing != null)
          Flexible(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Text(
                trailing!,
                textAlign: TextAlign.end,
                style: TextStyle(fontSize: 12, color: palette.muted),
              ),
            ),
          ),
      ],
    ),
  );
}

class EmptySurface extends StatelessWidget {
  const EmptySurface(this.text, {super.key, required this.palette});
  final String text;
  final AppPalette palette;
  @override
  Widget build(BuildContext context) => SurfaceGroup(
    palette: palette,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 13, color: palette.muted),
      ),
    ),
  );
}

class SheetFrame extends StatelessWidget {
  const SheetFrame({
    super.key,
    required this.palette,
    required this.transparency,
    required this.children,
  });
  final AppPalette palette;
  final double transparency;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => GlassSurface(
    palette: palette,
    transparency: transparency,
    elevated: true,
    radius: 34,
    child: Material(
      type: MaterialType.transparency,
      child: ContentSizeTransition(
        alignment: Alignment.bottomCenter,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16.5, 12.5, 16.5, 20.5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.muted.withValues(alpha: .4),
                    borderRadius: BorderRadius.circular(100),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(height: 12),
                children[i],
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

/// Window width breakpoint for switching to wide-screen (iPad / landscape tablet) layout.
const double kWideLayoutBreakpoint = 840;

bool isWideLayout(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= kWideLayoutBreakpoint;

/// Centers and constrains list/form content on wide windows while leaving
/// phone widths untouched.
class WideContentFrame extends StatelessWidget {
  const WideContentFrame({super.key, required this.child, this.maxWidth = 740});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    if (!isWideLayout(context)) return child;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

Future<T?> showDesignSheet<T>(
  BuildContext context, {
  required AppPalette palette,
  required WidgetBuilder builder,
  bool dismissible = true,
}) {
  if (isWideLayout(context)) {
    return showDialog<T>(
      context: context,
      barrierDismissible: dismissible,
      barrierColor: palette.colors['scrim-bg'],
      builder: (dialogContext) => Center(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            24,
            24,
            24 + MediaQuery.viewInsetsOf(dialogContext).bottom,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 500,
              maxHeight:
                  MediaQuery.sizeOf(dialogContext).height -
                  MediaQuery.viewInsetsOf(dialogContext).bottom -
                  48,
            ),
            child: Material(
              type: MaterialType.transparency,
              child: builder(dialogContext),
            ),
          ),
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: dismissible,
    enableDrag: dismissible,
    backgroundColor: Colors.transparent,
    barrierColor: palette.colors['scrim-bg'],
    sheetAnimationStyle: AnimationStyle(
      duration: motionDuration(context, motionMedium),
      reverseDuration: motionDuration(context),
    ),
    builder: (context) => Padding(
      padding: EdgeInsets.fromLTRB(
        8,
        8,
        8,
        8 +
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight:
              MediaQuery.sizeOf(context).height -
              MediaQuery.viewInsetsOf(context).bottom -
              MediaQuery.paddingOf(context).top -
              16,
        ),
        child: builder(context),
      ),
    ),
  );
}
