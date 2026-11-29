import 'package:path/path.dart' as p;

/// A bookmarked remote SFTP directory scoped to a saved SSH host.
class SftpBookmark {
  const SftpBookmark({
    required this.id,
    required this.hostId,
    required this.path,
  });

  final String id;
  final String hostId;
  final String path;

  static String normalizePath(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final normalized = p.posix.normalize(trimmed);
    if (normalized.length > 1 && normalized.endsWith('/')) {
      return normalized.substring(0, normalized.length - 1);
    }
    return normalized;
  }

  /// Short display name for compact chips (last path segment, or `/` for root).
  String get shortLabel {
    if (path == '/' || path == '.') return path;
    final base = p.posix.basename(path);
    return base.isEmpty ? path : base;
  }

  bool get valid => id.isNotEmpty && hostId.isNotEmpty && path.isNotEmpty;

  Map<String, Object?> toJson() => {'id': id, 'hostId': hostId, 'path': path};

  factory SftpBookmark.fromJson(Map<String, dynamic> data) => SftpBookmark(
    id: data['id'] as String,
    hostId: data['hostId'] as String,
    path: normalizePath(data['path'] as String),
  );
}
