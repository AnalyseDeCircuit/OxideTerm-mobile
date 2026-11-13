import 'package:material_ui/material_ui.dart';

import 'l10n/generated/app_localizations.dart';
import 'screens/app_shell.dart';
import 'design/app_palette.dart';
import 'settings/app_settings.dart';
import 'workspace/workspace.dart';

class OxideTermApp extends StatelessWidget {
  const OxideTermApp({
    super.key,
    required this.settings,
    required this.workspace,
  });
  final AppSettings settings;
  final Workspace workspace;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([settings, workspace]),
    builder: (context, child) => MaterialApp(
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      theme: settings.palette.theme.copyWith(
        extensions: [MonoTypography(settings.font)],
      ),
      locale: settings.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      // Use the delegates for the extracted Material/Cupertino packages.
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: AppShell(settings: settings, workspace: workspace),
    ),
  );
}
