import 'package:flutter/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'settings/app_settings.dart';
import 'workspace/workspace.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final entry in {
      'JetBrains Mono': 'assets/fonts/JetBrainsMono/OFL.txt',
      'Maple Mono': 'assets/fonts/MapleMono/LICENSE.txt',
      'MesloLGM NF': 'assets/fonts/Meslo/LICENSE.txt',
    }.entries) {
      yield LicenseEntryWithLineBreaks([
        entry.key,
      ], await rootBundle.loadString(entry.value));
    }
  });
  final settings = await AppSettings.load();
  final workspace = await Workspace.load();
  runApp(OxideTermApp(settings: settings, workspace: workspace));
}
