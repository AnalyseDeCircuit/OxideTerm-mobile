import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oxideterm_mobile/l10n/generated/app_localizations.dart';

void main() {
  test('every supported locale defines the complete message set', () {
    final template = jsonDecode(
      File('lib/l10n/app_en.arb').readAsStringSync(),
    ) as Map<String, dynamic>;
    final keys = template.keys.where((key) => !key.startsWith('@')).toSet();
    for (final locale in AppLocalizations.supportedLocales) {
      final messages = jsonDecode(
        File('lib/l10n/app_${locale.languageCode}.arb').readAsStringSync(),
      ) as Map<String, dynamic>;
      expect(
        messages.keys.where((key) => !key.startsWith('@')).toSet(),
        keys,
        reason: locale.toString(),
      );
      for (final key in keys) {
        expect(
          (messages[key] as String).trim(),
          isNotEmpty,
          reason: '${locale.languageCode}: $key',
        );
      }
    }
  });

  test(
    'generated messages format placeholders, plural cases and percentages',
    () async {
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      final zh = await AppLocalizations.delegate.load(const Locale('zh'));
      expect(en.itemCount(0), 'No items');
      expect(en.itemCount(1), '1 item');
      expect(en.itemCount(5), '5 items');
      expect(zh.itemCount(0), '暂无条目');
      expect(zh.itemCount(5), '5 项');
      expect(en.privateKeys(1234), 'Private keys (1,234)');
      expect(zh.knownHosts(2), '已知主机（2）');
      expect(en.percent(.32), '32%');
      expect(zh.unavailable('新建连接'), '新建连接（暂未开放）');
    },
  );
}
