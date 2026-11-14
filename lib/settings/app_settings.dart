import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design/app_palette.dart';

class AppSettings extends ChangeNotifier {
  AppSettings._(
    this._storage,
    this.palettes,
    this._locale,
    this._themeId,
    this._transparency,
    this._font,
    this._fontSize,
    this._expandedKeys,
    this._hardwareKeyboard,
  );

  final SharedPreferencesAsync _storage;
  final List<AppPalette> palettes;
  Locale? _locale;
  String _themeId;
  double _transparency;
  String _font;
  double _fontSize;
  bool _expandedKeys;
  bool _hardwareKeyboard;

  static const fonts = [
    'JetBrains Mono',
    'SF Mono',
    'Maple Mono',
    'MesloLGM NF',
    'Cascadia Code',
    'Menlo',
  ];
  static const bundledFonts = ['JetBrains Mono', 'Maple Mono', 'MesloLGM NF'];
  String get font => _font;
  double get fontSize => _fontSize;
  bool get expandedKeys => _expandedKeys;
  bool get hardwareKeyboard => _hardwareKeyboard;

  Locale? get locale => _locale;
  AppPalette get palette => palettes.firstWhere((item) => item.id == _themeId);
  double get transparency => _transparency;

  static Future<AppSettings> load() async {
    final storage = SharedPreferencesAsync();
    final palettes = await AppPalette.load();
    final language = await storage.getString('language');
    final themeId = await storage.getString('theme') ?? 'default';
    final transparency = await storage.getDouble('glassTransparency') ?? .36;
    return AppSettings._(
      storage,
      palettes,
      _decodeLocale(language),
      palettes.any((item) => item.id == themeId) ? themeId : 'default',
      transparency.clamp(0, 1),
      await storage.getString('terminalFont') ?? 'JetBrains Mono',
      (await storage.getDouble('terminalFontSize') ?? 13).clamp(8, 32),
      await storage.getBool('expandedKeys') ?? false,
      await storage.getBool('hardwareKeyboard') ?? false,
    );
  }

  static Locale? _decodeLocale(String? code) => switch (code) {
    'en' => const Locale('en'),
    'zh' => const Locale('zh'),
    'zh_Hant' => const Locale.fromSubtags(
      languageCode: 'zh',
      scriptCode: 'Hant',
    ),
    'ja' => const Locale('ja'),
    'ko' => const Locale('ko'),
    'fr' => const Locale('fr'),
    'de' => const Locale('de'),
    'it' => const Locale('it'),
    'es' => const Locale('es'),
    'pt_BR' => const Locale('pt', 'BR'),
    'vi' => const Locale('vi'),
    _ => null,
  };

  static String _encodeLocale(Locale value) => [
    value.languageCode,
    if (value.scriptCode != null) value.scriptCode!,
    if (value.countryCode != null) value.countryCode!,
  ].join('_');

  Future<void> setLocale(Locale? value) async {
    if (value == null) {
      await _storage.remove('language');
    } else {
      await _storage.setString('language', _encodeLocale(value));
    }
    _locale = value;
    notifyListeners();
  }

  Future<void> setPalette(AppPalette value) async {
    await _storage.setString('theme', value.id);
    _themeId = value.id;
    notifyListeners();
  }

  Future<void> setTransparency(double value) async {
    await _storage.setDouble('glassTransparency', value);
    _transparency = value;
    notifyListeners();
  }

  Future<void> setFont(String value) async {
    await _storage.setString('terminalFont', value);
    _font = value;
    notifyListeners();
  }

  Future<void> setFontSize(double value) async {
    await _storage.setDouble('terminalFontSize', value);
    _fontSize = value;
    notifyListeners();
  }

  Future<void> setExpandedKeys(bool value) async {
    await _storage.setBool('expandedKeys', value);
    _expandedKeys = value;
    notifyListeners();
  }

  Future<void> setHardwareKeyboard(bool value) async {
    await _storage.setBool('hardwareKeyboard', value);
    _hardwareKeyboard = value;
    notifyListeners();
  }
}
