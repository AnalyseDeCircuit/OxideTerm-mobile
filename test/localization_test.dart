import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oxideterm_mobile/l10n/generated/app_localizations.dart';

bool _isJsonWhitespace(int code) =>
    code == 0x20 || code == 0x09 || code == 0x0a || code == 0x0d;

List<String> _topLevelKeys(String raw) {
  final keys = <String>[];
  var depth = 0;
  var inString = false;
  var escaped = false;
  final token = StringBuffer();
  for (var i = 0; i < raw.length; i++) {
    final code = raw.codeUnitAt(i);
    if (inString) {
      if (escaped) {
        token.writeCharCode(code);
        escaped = false;
      } else if (code == 0x5c) {
        token.writeCharCode(code);
        escaped = true;
      } else if (code == 0x22) {
        inString = false;
        if (depth == 1) {
          var next = i + 1;
          while (next < raw.length && _isJsonWhitespace(raw.codeUnitAt(next))) {
            next++;
          }
          if (next < raw.length && raw.codeUnitAt(next) == 0x3a) {
            keys.add(jsonDecode('"${token.toString()}"') as String);
          }
        }
      } else {
        token.writeCharCode(code);
      }
      continue;
    }
    if (code == 0x22) {
      inString = true;
      escaped = false;
      token.clear();
    } else if (code == 0x7b || code == 0x5b) {
      depth++;
    } else if (code == 0x7d || code == 0x5d) {
      depth--;
    }
  }
  return keys;
}

void main() {
  test('every supported locale defines the complete message set', () {
    final template = jsonDecode(
      File('lib/l10n/app_en.arb').readAsStringSync(),
    ) as Map<String, dynamic>;
    final keys = template.keys.where((key) => !key.startsWith('@')).toSet();
    for (final locale in AppLocalizations.supportedLocales) {
      final tag = locale.toString();
      final messages = jsonDecode(
        File('lib/l10n/app_$tag.arb').readAsStringSync(),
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

  test('no locale defines duplicate top-level message keys', () {
    for (final locale in AppLocalizations.supportedLocales) {
      final tag = locale.toString();
      final raw = File('lib/l10n/app_$tag.arb').readAsStringSync();
      jsonDecode(raw);
      final counts = <String, int>{};
      for (final key in _topLevelKeys(raw)) {
        counts.update(key, (count) => count + 1, ifAbsent: () => 1);
      }
      final duplicates = [
        for (final entry in counts.entries)
          if (entry.value > 1) entry.key,
      ];
      expect(duplicates, isEmpty, reason: tag);
    }
  });

  test('top-level key scan ignores indentation and nested keys', () {
    const raw = '''
{
    "title": "One",
    "meta": {
        "title": "Inner"
    },
    "title": "Two"
}
''';
    expect(_topLevelKeys(raw), ['title', 'meta', 'title']);
  });

  test(
    'generated messages format placeholders, plural cases and percentages',
    () async {
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      final zh = await AppLocalizations.delegate.load(const Locale('zh'));
      final zhHant = await AppLocalizations.delegate.load(
        const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
      );
      final ja = await AppLocalizations.delegate.load(const Locale('ja'));
      final ko = await AppLocalizations.delegate.load(const Locale('ko'));
      final fr = await AppLocalizations.delegate.load(const Locale('fr'));
      final de = await AppLocalizations.delegate.load(const Locale('de'));
      final it = await AppLocalizations.delegate.load(const Locale('it'));
      final es = await AppLocalizations.delegate.load(const Locale('es'));
      final ptBr = await AppLocalizations.delegate.load(
        const Locale('pt', 'BR'),
      );
      final vi = await AppLocalizations.delegate.load(const Locale('vi'));
      expect(en.itemCount(0), 'No items');
      expect(en.itemCount(1), '1 item');
      expect(en.itemCount(5), '5 items');
      expect(zh.itemCount(0), '暂无条目');
      expect(zh.itemCount(5), '5 项');
      expect(zhHant.itemCount(0), '暫無項目');
      expect(zhHant.itemCount(5), '5 項');
      expect(ja.itemCount(0), '項目なし');
      expect(ja.itemCount(5), '5 件');
      expect(ko.itemCount(0), '항목 없음');
      expect(ko.itemCount(5), '5개');
      expect(fr.itemCount(0), 'Aucun élément');
      expect(fr.itemCount(1), '1 élément');
      expect(fr.itemCount(5), '5 éléments');
      expect(de.itemCount(0), 'Keine Elemente');
      expect(de.itemCount(1), '1 Element');
      expect(de.itemCount(5), '5 Elemente');
      expect(en.privateKeys(1234), 'Private keys (1,234)');
      expect(zh.knownHosts(2), '已知主机（2）');
      expect(zhHant.knownHosts(2), '已知主機（2）');
      expect(ja.knownHosts(2), '既知のホスト（2）');
      expect(ko.knownHosts(2), '알려진 호스트 (2)');
      expect(fr.knownHosts(2), 'Hôtes connus (2)');
      expect(de.knownHosts(2), 'Bekannte Hosts (2)');
      expect(en.percent(.32), '32%');
      expect(zh.unavailable('新建连接'), '新建连接（暂未开放）');
      expect(zhHant.unavailable('新增連線'), '新增連線（暫未開放）');
      expect(ja.unavailable('新規接続'), '新規接続（未対応）');
      expect(ko.unavailable('새 연결'), '새 연결(아직 지원되지 않음)');
      expect(
        fr.unavailable('Nouvelle connexion'),
        'Nouvelle connexion (non disponible)',
      );
      expect(
        de.unavailable('Neue Verbindung'),
        'Neue Verbindung (noch nicht verfügbar)',
      );
      expect(it.itemCount(0), 'Nessun elemento');
      expect(it.itemCount(1), '1 elemento');
      expect(it.itemCount(5), '5 elementi');
      expect(it.knownHosts(2), 'Host conosciuti (2)');
      expect(
        it.unavailable('Nuova connessione'),
        'Nuova connessione (non ancora disponibile)',
      );
      expect(es.itemCount(0), 'Sin elementos');
      expect(es.itemCount(1), '1 elemento');
      expect(es.itemCount(5), '5 elementos');
      expect(es.knownHosts(2), 'Hosts conocidos (2)');
      expect(
        es.unavailable('Nueva conexión'),
        'Nueva conexión (no disponible)',
      );
      expect(ptBr.itemCount(0), 'Nenhum item');
      expect(ptBr.itemCount(1), '1 item');
      expect(ptBr.itemCount(5), '5 itens');
      expect(ptBr.knownHosts(2), 'Hosts conhecidos (2)');
      expect(ptBr.unavailable('Nova conexão'), 'Nova conexão (indisponível)');
      expect(vi.itemCount(0), 'Không có mục nào');
      expect(vi.itemCount(1), '1 mục');
      expect(vi.itemCount(5), '5 mục');
      expect(vi.knownHosts(2), 'Máy chủ đã biết (2)');
      expect(vi.unavailable('Kết nối mới'), 'Kết nối mới (chưa hỗ trợ)');
      expect(en.microconHelper, 'Microcon Helper');
      expect(
        en.mcBaudOk('115200', 'Bridge'),
        '✓ Baud rate set to 115200 → Bridge',
      );
      expect(
        en.mcOutOfRange('1200', '921600'),
        '✗ Baud rate is out of range (1200–921600).',
      );
      expect(zh.mcFailed('测试'), '✗ 失败：测试');
      expect(en.mcDetailMtu('247'), 'Current MTU: 247');
      expect(zh.mcDetailMtu('247'), '当前 MTU: 247');
      expect(zh.mcDetailJoiner, '，');
    },
  );
}
