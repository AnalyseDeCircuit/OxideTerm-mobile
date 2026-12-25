import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:xterm/xterm.dart';

const _systemChannel = MethodChannel('com.oxideterm.oxidetermMobile/system');

final _urlPattern = RegExp(
  r'https?://[^\s<>"{}|\\^`\[\]]+',
  caseSensitive: false,
);

/// Extracts logical lines from [terminal]'s scrollback buffer, joining
/// soft-wrapped lines and trimming trailing empty lines.
List<String> extractTerminalLines(Terminal terminal) {
  final buffer = terminal.buffer;
  final lines = <String>[];
  final current = StringBuffer();
  for (var i = 0; i < buffer.lines.length; i++) {
    final line = buffer.lines[i];
    final text = line.getText(0, line.length);
    if (line.isWrapped && lines.isNotEmpty) {
      lines[lines.length - 1] = lines.last + text;
    } else {
      if (current.isNotEmpty) {
        lines.add(current.toString());
        current.clear();
      }
      lines.add(text);
    }
  }
  while (lines.isNotEmpty && lines.last.trimRight().isEmpty) {
    lines.removeLast();
  }
  return lines.map((l) => l.trimRight()).toList(growable: false);
}

/// Extracts unique HTTP/HTTPS URLs from [terminal] ordered most-recent-first.
List<String> extractTerminalUrls(Terminal terminal) {
  final lines = extractTerminalLines(terminal);
  final seen = <String>{};
  final urls = <String>[];
  for (var i = lines.length - 1; i >= 0; i--) {
    final matches = _urlPattern.allMatches(lines[i]).toList();
    for (var j = matches.length - 1; j >= 0; j--) {
      final cleaned = _trimUrlPunctuation(matches[j].group(0)!);
      final uri = Uri.tryParse(cleaned);
      if (uri == null ||
          (uri.scheme != 'http' && uri.scheme != 'https') ||
          uri.host.isEmpty) {
        continue;
      }
      if (seen.add(cleaned)) {
        urls.add(cleaned);
      }
    }
  }
  return urls;
}

String _trimUrlPunctuation(String raw) {
  var value = raw;
  while (value.isNotEmpty) {
    final last = value[value.length - 1];
    if (last == '.' ||
        last == ',' ||
        last == ';' ||
        last == ':' ||
        last == '!' ||
        last == '?' ||
        last == '\'' ||
        last == '"') {
      value = value.substring(0, value.length - 1);
      continue;
    }
    if (last == ')' &&
        '('.allMatches(value).length < ')'.allMatches(value).length) {
      value = value.substring(0, value.length - 1);
      continue;
    }
    break;
  }
  return value;
}

/// Opens an `http://` or `https://` URL in the system browser.
Future<bool> openExternalUrl(String rawUrl) async {
  final uri = Uri.tryParse(rawUrl);
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
    return false;
  }
  try {
    final opened = await _systemChannel.invokeMethod<bool>('openUrl', {
      'url': uri.toString(),
    });
    return opened == true;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}

/// Exports [terminal]'s current scrollback buffer to a temporary `.log` file,
/// opens the system share sheet, and removes the temporary file afterward.
Future<void> exportTerminalLog(
  Terminal terminal, {
  required String hostName,
}) async {
  final lines = extractTerminalLines(terminal);
  final safeName = hostName
      .replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')
      .replaceAll(RegExp(r'_+'), '_');
  final stamp = DateTime.now()
      .toIso8601String()
      .replaceAll(':', '-')
      .split('.')
      .first;
  final dir = await getTemporaryDirectory();
  final file = File(
    p.join(dir.path, '${safeName.isEmpty ? 'terminal' : safeName}-$stamp.log'),
  );
  await file.writeAsString('${lines.join('\n')}\n');
  try {
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path, mimeType: 'text/plain')]),
    );
  } finally {
    if (await file.exists()) {
      try {
        await file.delete();
      } catch (_) {}
    }
  }
}
