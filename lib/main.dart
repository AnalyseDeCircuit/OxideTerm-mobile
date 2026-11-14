import 'package:flutter/widgets.dart';
import 'package:flutter/foundation.dart';

import 'app.dart';
import 'bundled_licenses.dart';
import 'settings/app_settings.dart';
import 'workspace/workspace.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(bundledLicenses);
  final settings = await AppSettings.load();
  final workspace = await Workspace.load();
  runApp(OxideTermApp(settings: settings, workspace: workspace));
}
