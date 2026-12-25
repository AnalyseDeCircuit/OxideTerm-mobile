import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../design/page_parts.dart';
import '../l10n/generated/app_localizations.dart';
import '../settings/app_settings.dart';

/// Full-screen read-only preview for remote SFTP images with pinch-to-zoom.
class RemoteImagePreviewPage extends StatelessWidget {
  const RemoteImagePreviewPage({
    super.key,
    required this.path,
    required this.bytes,
    required this.sizeLabel,
    required this.settings,
    this.onDownload,
  });

  final String path;
  final Uint8List bytes;
  final String sizeLabel;
  final AppSettings settings;
  final VoidCallback? onDownload;

  @override
  Widget build(BuildContext context) {
    final palette = settings.palette;
    final s = AppLocalizations.of(context);
    final name = p.posix.basename(path);
    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Column(
          children: [
            PageHeader(
              title: name,
              backLabel: s.files,
              palette: palette,
              onBack: () => Navigator.pop(context),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (sizeLabel.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Text(
                        sizeLabel,
                        style: TextStyle(
                          fontSize: 12,
                          fontFamily: settings.font,
                          color: palette.muted,
                        ),
                      ),
                    ),
                  if (onDownload != null)
                    TextAction(
                      s.download,
                      palette: palette,
                      compact: true,
                      onPressed: onDownload,
                    ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 5,
                  child: Image.memory(
                    bytes,
                    fit: BoxFit.contain,
                    errorBuilder: (context, _, _) => Padding(
                      padding: const EdgeInsets.all(24),
                      child: EmptySurface(s.previewBinary, palette: palette),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
