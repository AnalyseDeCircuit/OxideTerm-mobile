import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

Stream<LicenseEntry> bundledLicenses() async* {
  const assets = <String, List<String>>{
    'JetBrains Mono NF': ['assets/fonts/JetBrainsMono/OFL.txt'],
    'Maple Mono NF CN': ['assets/fonts/MapleMono/LICENSE.txt'],
    'MesloLGM NF': [
      'assets/fonts/Meslo/LICENSE.txt',
      'assets/fonts/Meslo/Apache-2.0.txt',
    ],
    'CaskaydiaCove NF': ['assets/fonts/CaskaydiaCove/OFL.txt'],
    'OxideTerm Mobile / Third-party notices': ['assets/licenses/NOTICE.txt'],
    'universal_ble': ['assets/licenses/ble/universal_ble.txt'],
    'Nerd Fonts': ['assets/licenses/nerd-fonts/NerdFonts.txt'],
    'Nerd Fonts / Codicons': ['assets/licenses/nerd-fonts/Codicons.txt'],
    'Nerd Fonts / Font Awesome': ['assets/licenses/nerd-fonts/FontAwesome.txt'],
    'Nerd Fonts / Material Design': [
      'assets/licenses/nerd-fonts/MaterialDesign.txt',
    ],
    'Nerd Fonts / Octicons': ['assets/licenses/nerd-fonts/Octicons.txt'],
    'Nerd Fonts / Pomicons': ['assets/licenses/nerd-fonts/Pomicons.txt'],
    'Nerd Fonts / Powerline Extra': [
      'assets/licenses/nerd-fonts/PowerlineExtra.txt',
    ],
    'Nerd Fonts / Powerline Symbols': [
      'assets/licenses/nerd-fonts/PowerlineSymbols.txt',
    ],
    'Nerd Fonts / Weather Icons': [
      'assets/licenses/nerd-fonts/WeatherIcons.txt',
    ],
    'Nerd Fonts / Devicon': ['assets/licenses/nerd-fonts/Devicon.txt'],
    'Nerd Fonts / Devicons': ['assets/licenses/nerd-fonts/Devicons.txt'],
    'Nerd Fonts / Hack': ['assets/licenses/nerd-fonts/Hack.txt'],
    'Nerd Fonts / Font Awesome Extension': [
      'assets/licenses/nerd-fonts/FontAwesomeExtension.txt',
    ],
    'Nerd Fonts / Font Logos': ['assets/licenses/nerd-fonts/FontLogos.txt'],
    'Nerd Fonts / Seti UI': ['assets/licenses/nerd-fonts/SetiUI.txt'],
    'Nerd Fonts / IEC Power Symbols': [
      'assets/licenses/nerd-fonts/IECPowerSymbols.txt',
    ],
  };
  for (final entry in assets.entries) {
    final texts = <String>[];
    for (final asset in entry.value) {
      texts.add(await rootBundle.loadString(asset));
    }
    yield LicenseEntryWithLineBreaks([entry.key], texts.join('\n\n'));
  }
  final cloud = jsonDecode(
    await rootBundle.loadString('assets/licenses/cloud_sync.json'),
  ) as Map<String, dynamic>;
  final texts = (cloud['texts'] as List).cast<String>();
  final components = cloud['components'] as Map<String, dynamic>;
  for (final entry in components.entries) {
    final info = entry.value as Map<String, dynamic>;
    final terms = (info['texts'] as List).cast<int>().map((i) => texts[i]);
    yield LicenseEntryWithLineBreaks([
      entry.key,
    ], "${info['licenses']}\n${info['source']}\n\n${terms.join('\n\n')}");
  }
  for (final (file, names) in [
    ('rust-regex', ['regex', 'regex-automata', 'regex-syntax']),
    ('andrew-gallant', ['aho-corasick', 'memchr']),
  ]) {
    final terms = await rootBundle.loadString(
      'assets/licenses/terminal_regex/$file.txt',
    );
    for (final name in names) {
      yield LicenseEntryWithLineBreaks([name], terms);
    }
  }
  final encodingTerms = <String>[
    for (final suffix in ['APACHE', 'MIT', 'WHATWG'])
      await rootBundle.loadString(
        'assets/licenses/terminal_encoding/encoding_rs-$suffix.txt',
      ),
  ];
  yield LicenseEntryWithLineBreaks(
    ['encoding_rs'],
    'encoding_rs is copyright Mozilla Foundation, licensed under '
    'Apache-2.0, MIT or the WHATWG License.\n\n'
    '${encodingTerms.join('\n\n')}',
  );
  if (defaultTargetPlatform == TargetPlatform.android) {
    final components = await rootBundle.loadString(
      'assets/licenses/android/components.txt',
    );
    final apache = await rootBundle.loadString(
      'assets/fonts/Meslo/Apache-2.0.txt',
    );
    final protobuf = await rootBundle.loadString(
      'assets/licenses/android/Protobuf.txt',
    );
    for (final line in components.split('\n')) {
      if (line.isEmpty || line.startsWith('#')) continue;
      final fields = line.split(' ');
      final coordinate = fields.first;
      final artifact = coordinate.substring(0, coordinate.lastIndexOf(':'));
      final license = fields.length > 1 ? protobuf : apache;
      yield LicenseEntryWithLineBreaks([artifact], '$coordinate\n\n$license');
    }
  }
}
