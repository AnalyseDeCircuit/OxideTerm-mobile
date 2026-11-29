import 'package:material_ui/material_ui.dart';

import '../design/app_palette.dart';
import '../design/page_parts.dart';
import '../l10n/generated/app_localizations.dart';
import 'connection_sheets.dart';

class FilePreviewSheet extends StatelessWidget {
  const FilePreviewSheet({
    super.key,
    required this.name,
    required this.size,
    required this.content,
    required this.palette,
    required this.transparency,
    this.local = false,
    this.onEdit,
    this.onExport,
    this.onDelete,
    this.truncated = false,
  });
  final String name, size, content;
  final AppPalette palette;
  final double transparency;
  final bool local, truncated;
  final VoidCallback? onEdit, onExport, onDelete;
  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    return SheetFrame(
      palette: palette,
      transparency: transparency,
      children: [
        sheetTitle(name, palette, badge: size),
        Container(
          constraints: const BoxConstraints(maxHeight: 168),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: palette.colors['ui-inset-well'],
            borderRadius: BorderRadius.circular(14),
          ),
          child: SingleChildScrollView(
            child: SelectableText(
              content,
              style: TextStyle(
                fontSize: 12,
                height: 1.55,
                fontFamily: monoFont(context),
              ),
            ),
          ),
        ),
        if (truncated) sheetNote(s.previewTruncated, palette),
        sheetActions([
          ActionButton(
            label: s.close,
            palette: palette,
            onPressed: () => Navigator.pop(context),
          ),
          if (onEdit != null)
            ActionButton(
              label: s.edit,
              palette: palette,
              icon: 'edit',
              onPressed: onEdit,
            ),
          ActionButton(
            label: local ? s.share : s.downloadLocal,
            palette: palette,
            primary: true,
            icon: local ? 'share' : 'download',
            onPressed: onExport,
          ),
        ]),
        if (onDelete != null)
          TextAction(s.delete, palette: palette, onPressed: onDelete),
      ],
    );
  }
}

enum FileConflictChoice { keepBoth, overwrite }

class FileConflictSheet extends StatelessWidget {
  const FileConflictSheet({
    super.key,
    required this.name,
    required this.size,
    required this.palette,
    required this.transparency,
    required this.onChoose,
    this.targetChanged = false,
    this.canConfirm = true,
    this.allowKeepBoth = true,
  });
  final String name;
  final String? size;
  final bool targetChanged, canConfirm, allowKeepBoth;
  final AppPalette palette;
  final double transparency;
  final ValueChanged<FileConflictChoice?> onChoose;
  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    return SheetFrame(
      palette: palette,
      transparency: transparency,
      children: [
        sheetTitle(
          targetChanged ? s.reconfirmUpload : s.sameName,
          palette,
          badge: name,
        ),
        if (targetChanged) sheetNote(s.fileConflict, palette),
        if (size case final value?)
          sheetNote(s.fileExistsNote(name, value), palette),
        if (!canConfirm) sheetNote(s.fileUnsupported, palette),
        sheetActions([
          ActionButton(
            label: s.cancel,
            palette: palette,
            onPressed: () => onChoose(null),
          ),
          if (allowKeepBoth && size != null)
            ActionButton(
              label: s.keepBoth,
              palette: palette,
              onPressed: () => onChoose(FileConflictChoice.keepBoth),
            ),
          ActionButton(
            label: size == null ? s.upload : s.overwrite,
            palette: palette,
            primary: true,
            onPressed: canConfirm
                ? () => onChoose(FileConflictChoice.overwrite)
                : null,
          ),
        ]),
      ],
    );
  }
}
