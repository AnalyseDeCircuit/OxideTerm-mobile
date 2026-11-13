import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class AppPalette {
  AppPalette.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      name = json['name'] as String,
      family = json['lineage'] as String,
      brightness = json['mode'] == 'light' ? Brightness.light : Brightness.dark,
      colors = (json['colors'] as Map<String, dynamic>).map(
        (key, value) => MapEntry(key, Color(int.parse(value as String))),
      );

  final String id;
  final String name;
  final String family;
  final Brightness brightness;
  final Map<String, Color> colors;

  Color get background => colors['ui-bg']!;
  Color get surface => colors['ui-surface']!;
  Color get ink => colors['ui-ink']!;
  Color get secondary => colors['ui-ink-secondary']!;
  Color get muted => colors['ui-ink-tertiary']!;
  Color get accent => colors['accent']!;
  Color get hairline => colors['ui-hairline']!;
  Color get selection => colors['lg-pill-on']!;

  static Future<List<AppPalette>> load() async {
    final data = jsonDecode(
      await rootBundle.loadString('assets/design/themes.json'),
    ) as List;
    return data
        .map((item) => AppPalette.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  ThemeData get theme {
    final base = ThemeData(brightness: brightness);
    return base.copyWith(
      scaffoldBackgroundColor: background,
      extensions: const [MonoTypography('JetBrains Mono')],
      colorScheme: base.colorScheme.copyWith(
        primary: accent,
        surface: surface,
        onSurface: ink,
        onSurfaceVariant: secondary,
        outline: hairline,
      ),
      textTheme: base.textTheme
          .apply(bodyColor: ink, displayColor: ink)
          .copyWith(
            bodyMedium: TextStyle(
              fontFamily: base.textTheme.bodyMedium?.fontFamily,
              fontSize: 13,
              letterSpacing: 0,
              color: ink,
            ),
          ),
      splashFactory: NoSplash.splashFactory,
      dividerColor: hairline,
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: TextStyle(color: ink, fontSize: 13),
      ),
    );
  }
}

class MonoTypography extends ThemeExtension<MonoTypography> {
  const MonoTypography(this.family);
  final String family;
  @override
  MonoTypography copyWith({String? family}) =>
      MonoTypography(family ?? this.family);
  @override
  MonoTypography lerp(covariant MonoTypography? other, double t) =>
      t < .5 ? this : other ?? this;
}

String monoFont(BuildContext context) =>
    Theme.of(context).extension<MonoTypography>()?.family ?? 'JetBrains Mono';
