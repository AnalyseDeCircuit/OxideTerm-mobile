import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:xterm/xterm.dart';

import '../design/app_palette.dart';
import '../design/terminal_background.dart';
import '../terminal/highlight.dart';
import 'terminal_background_file.dart';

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
    this._cursorType,
    this._cursorBlink,
    this._terminalBackground,
    this._terminalBackgroundStrength,
    this._terminalBackgroundFit,
    this._terminalBackgroundAlignX,
    this._terminalBackgroundAlignY,
    this._highlights,
    this._biometricLock,
    this._androidKeepAlive,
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
  TerminalCursorType _cursorType;
  bool _cursorBlink;
  File? _terminalBackground;
  double _terminalBackgroundStrength;
  TerminalBackgroundFit _terminalBackgroundFit;
  double _terminalBackgroundAlignX;
  double _terminalBackgroundAlignY;
  HighlightSettings _highlights;
  bool _biometricLock;
  bool _androidKeepAlive;
  HighlightSettings get highlights => _highlights;

  static const _backgroundKey = 'terminalBackgroundImage';
  static const _strengthKey = 'terminalBackgroundStrength';
  static const _fitKey = 'terminalBackgroundFit';
  static const _alignXKey = 'terminalBackgroundAlignX';
  static const _alignYKey = 'terminalBackgroundAlignY';
  static const _highlightKey = 'terminalHighlights';
  static const _biometricKey = 'biometricLock';
  static const _androidKeepAliveKey = 'androidKeepAlive';

  static const fonts = [
    'JetBrains Mono',
    'Maple Mono',
    'MesloLGM NF',
    'CaskaydiaCove NF',
  ];
  static String fontLabel(String family) => switch (family) {
    'JetBrains Mono' => 'JetBrains Mono NF',
    'Maple Mono' => 'Maple Mono NF CN',
    _ => family,
  };
  String get font => _font;
  double get fontSize => _fontSize;
  bool get expandedKeys => _expandedKeys;
  bool get hardwareKeyboard => _hardwareKeyboard;
  TerminalCursorType get cursorType => _cursorType;
  bool get cursorBlink => _cursorBlink;
  File? get terminalBackground => _terminalBackground;
  double get terminalBackgroundStrength => _terminalBackgroundStrength;
  TerminalBackgroundFit get terminalBackgroundFit => _terminalBackgroundFit;
  double get terminalBackgroundAlignX => _terminalBackgroundAlignX;
  double get terminalBackgroundAlignY => _terminalBackgroundAlignY;
  Alignment get terminalBackgroundAlignment => Alignment(
    _terminalBackgroundAlignX * 2 - 1,
    _terminalBackgroundAlignY * 2 - 1,
  );
  bool get biometricLock => _biometricLock;
  bool get androidKeepAlive => _androidKeepAlive;

  Locale? get locale => _locale;
  AppPalette get palette => palettes.firstWhere((item) => item.id == _themeId);
  double get transparency => _transparency;

  static Future<AppSettings> load() async {
    final storage = SharedPreferencesAsync();
    final palettes = await AppPalette.load();
    final language = await storage.getString('language');
    final themeId = await storage.getString('theme') ?? 'default';
    final transparency = await storage.getDouble('glassTransparency') ?? .36;
    final cursorType = await storage.getString('terminalCursorType');
    final font = await storage.getString('terminalFont');
    final imageId = await storage.getString(_backgroundKey);
    File? image;
    if (imageId != null && Uuid.isValidUUID(fromString: imageId)) {
      final file = await terminalBackgroundFile(imageId);
      if (await file.exists()) image = file;
    }
    final fitName = await storage.getString(_fitKey);
    return AppSettings._(
      storage,
      palettes,
      _decodeLocale(language),
      palettes.any((item) => item.id == themeId) ? themeId : 'default',
      transparency.clamp(0, 1),
      fonts.contains(font) ? font! : fonts.first,
      (await storage.getDouble('terminalFontSize') ?? 13).clamp(8, 32),
      await storage.getBool('expandedKeys') ?? false,
      await storage.getBool('hardwareKeyboard') ?? false,
      TerminalCursorType.values
              .where((type) => type.name == cursorType)
              .firstOrNull ??
          TerminalCursorType.block,
      await storage.getBool('terminalCursorBlink') ?? false,
      image,
      (await storage.getDouble(_strengthKey) ?? .6).clamp(0, 1),
      TerminalBackgroundFit.values
              .where((fit) => fit.name == fitName)
              .firstOrNull ??
          TerminalBackgroundFit.cover,
      (await storage.getDouble(_alignXKey) ?? .5).clamp(0, 1),
      (await storage.getDouble(_alignYKey) ?? .5).clamp(0, 1),
      _readHighlights(await storage.getString(_highlightKey)),
      await storage.getBool(_biometricKey) ?? false,
      await storage.getBool(_androidKeepAliveKey) ?? true,
    );
  }

  static HighlightSettings _readHighlights(String? encoded) {
    try {
      return HighlightSettings.fromJson(
        encoded == null ? null : jsonDecode(encoded),
      );
    } on FormatException {
      return const HighlightSettings();
    }
  }

  Future<void> setHighlights(HighlightSettings next) async {
    final previous = _highlights;
    _highlights = next;
    notifyListeners();
    try {
      await _storage.setString(_highlightKey, jsonEncode(next.toJson()));
    } on Exception {
      if (identical(_highlights, next)) {
        _highlights = previous;
        notifyListeners();
      }
      rethrow;
    }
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

  Future<void> setCursorType(TerminalCursorType value) async {
    await _storage.setString('terminalCursorType', value.name);
    _cursorType = value;
    notifyListeners();
  }

  Future<void> setCursorBlink(bool value) async {
    await _storage.setBool('terminalCursorBlink', value);
    _cursorBlink = value;
    notifyListeners();
  }

  Future<void> setTerminalBackground(XFile? source) async {
    final previous = _terminalBackground;
    final next = source == null ? null : await importTerminalBackground(source);
    try {
      if (next == null) {
        await _storage.remove(_backgroundKey);
      } else {
        await _storage.setString(
          _backgroundKey,
          p.basenameWithoutExtension(next.path),
        );
      }
    } on Exception {
      await next?.delete();
      rethrow;
    }
    _terminalBackground = next;
    _terminalBackgroundAlignX = .5;
    _terminalBackgroundAlignY = .5;
    await _storage.setDouble(_alignXKey, .5);
    await _storage.setDouble(_alignYKey, .5);
    notifyListeners();
    if (previous != null) {
      await FileImage(previous).evict();
      if (await previous.exists()) await previous.delete();
    }
  }

  Future<void> setTerminalBackgroundStrength(double value) async {
    final strength = value.clamp(0.0, 1.0);
    await _storage.setDouble(_strengthKey, strength);
    _terminalBackgroundStrength = strength;
    notifyListeners();
  }

  Future<void> setTerminalBackgroundFit(TerminalBackgroundFit value) async {
    await _storage.setString(_fitKey, value.name);
    _terminalBackgroundFit = value;
    notifyListeners();
  }

  Future<void> setTerminalBackgroundAlignment(double x, double y) async {
    final nextX = x.clamp(0.0, 1.0);
    final nextY = y.clamp(0.0, 1.0);
    await _storage.setDouble(_alignXKey, nextX);
    await _storage.setDouble(_alignYKey, nextY);
    _terminalBackgroundAlignX = nextX;
    _terminalBackgroundAlignY = nextY;
    notifyListeners();
  }

  Future<void> setBiometricLock(bool value) async {
    await _storage.setBool(_biometricKey, value);
    _biometricLock = value;
    notifyListeners();
  }

  Future<void> setAndroidKeepAlive(bool value) async {
    await _storage.setBool(_androidKeepAliveKey, value);
    _androidKeepAlive = value;
    notifyListeners();
  }
}
