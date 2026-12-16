import 'package:material_ui/material_ui.dart';

import '../design/app_palette.dart';
import '../design/motion.dart';
import '../l10n/generated/app_localizations.dart';
import '../workspace/host_profile.dart';

class AuthenticationRow extends StatelessWidget {
  const AuthenticationRow({
    super.key,
    required this.palette,
    required this.value,
    required this.onChanged,
    this.quick = false,
  });

  final AppPalette palette;
  final Authentication value;
  final ValueChanged<Authentication> onChanged;
  final bool quick;

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    final modes = quick
        ? const [
            Authentication.password,
            Authentication.key,
            Authentication.keyboardInteractive,
          ]
        : Authentication.values;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: quick ? 12 : 16,
        vertical: quick ? 5 : 6,
      ),
      child: OverflowBar(
        alignment: MainAxisAlignment.spaceBetween,
        spacing: quick ? 8 : 12,
        overflowSpacing: 4,
        overflowAlignment: OverflowBarAlignment.start,
        children: [
          Text(
            quick ? s.newTargetAuth : s.authentication,
            style: TextStyle(
              fontSize: quick ? 12 : 14.5,
              fontVariations: [FontVariation('wght', quick ? 540 : 470)],
              color: quick ? palette.secondary : palette.ink,
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: palette.colors['ui-inset-well'],
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Wrap(
                children: [
                  for (final mode in modes)
                    Semantics(
                      selected: value == mode,
                      button: true,
                      child: InkWell(
                        onTap: () => onChanged(mode),
                        child: AnimatedContainer(
                          duration: motionDuration(context),
                          curve: motionCurve,
                          constraints: const BoxConstraints(minHeight: 28),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: value == mode
                                ? palette.colors['ui-surface-2']
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(100),
                          ),
                          child: Center(
                            widthFactor: 1,
                            heightFactor: 1,
                            child: Text(
                              s.authName(mode.name),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: value == mode
                                    ? palette.ink
                                    : palette.muted,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
