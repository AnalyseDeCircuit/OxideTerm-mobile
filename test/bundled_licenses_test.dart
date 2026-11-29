import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oxideterm_mobile/bundled_licenses.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'font assets include complete licenses and glyph attributions',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final texts = {
        await for (final entry in bundledLicenses())
          entry.packages.single: entry.paragraphs
              .map((paragraph) => paragraph.text)
              .join('\n'),
      };
      expect(
        texts.keys,
        containsAll([
          'JetBrains Mono NF',
          'Maple Mono NF CN',
          'MesloLGM NF',
          'CaskaydiaCove NF',
          'OxideTerm Mobile / Third-party notices',
          'Nerd Fonts',
          'Nerd Fonts / Codicons',
          'Nerd Fonts / Font Awesome',
          'Nerd Fonts / Material Design',
          'Nerd Fonts / Octicons',
          'Nerd Fonts / Pomicons',
          'Nerd Fonts / Powerline Extra',
          'Nerd Fonts / Powerline Symbols',
          'Nerd Fonts / Weather Icons',
          'Nerd Fonts / Devicon',
          'Nerd Fonts / Devicons',
          'Nerd Fonts / Hack',
          'Nerd Fonts / Font Awesome Extension',
          'Nerd Fonts / Font Logos',
          'Nerd Fonts / Seti UI',
          'Nerd Fonts / IEC Power Symbols',
        ]),
      );
      expect(
        texts['JetBrains Mono NF'],
        contains('The JetBrains Mono Project Authors'),
      );
      expect(
        texts['Maple Mono NF CN'],
        contains('The Maple Mono Project Authors'),
      );
      expect(
        texts['CaskaydiaCove NF'],
        contains('Reserved Font Name Cascadia Code'),
      );
      expect(
        texts['MesloLGM NF'],
        allOf(
          contains('Copyright 2009, 2010, 2013 André Berg'),
          contains('9. Accepting Warranty or Additional Liability.'),
          contains('END OF TERMS AND CONDITIONS'),
        ),
      );
      expect(
        texts['Nerd Fonts / Codicons'],
        contains(
          'Creative Commons Attribution 4.0 International Public License',
        ),
      );
      expect(
        texts['Nerd Fonts / Font Logos'],
        contains('released into the public domain'),
      );
      expect(
        texts['automerge 0.12.0'],
        allOf(
          contains('the Automerge contributors'),
          contains('Permission is hereby granted'),
        ),
      );
      for (final name in [
        'regex',
        'regex-automata',
        'regex-syntax',
        'aho-corasick',
        'memchr',
      ]) {
        expect(
          texts[name],
          allOf(
            contains(
              name.startsWith('regex')
                  ? 'The Rust Project Developers'
                  : 'Andrew Gallant',
            ),
            contains('THE SOFTWARE IS PROVIDED "AS IS"'),
          ),
          reason: name,
        );
      }
    },
  );
}
