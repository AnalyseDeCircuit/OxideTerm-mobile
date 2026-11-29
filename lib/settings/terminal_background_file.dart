import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

enum TerminalBackgroundError implements Exception { invalidImage }

Future<XFile?> pickTerminalBackground() async {
  if (Platform.isIOS || Platform.isAndroid) {
    const channel = MethodChannel(
      'com.oxideterm.oxidetermMobile/terminal_background',
    );
    try {
      final bytes = await channel.invokeMethod<Uint8List>('pickPhoto');
      return bytes == null ? null : XFile.fromData(bytes);
    } on PlatformException catch (error) {
      if (error.code == 'invalidPhoto') {
        throw TerminalBackgroundError.invalidImage;
      }
      rethrow;
    }
  }
  return openFile(
    acceptedTypeGroups: const [
      XTypeGroup(
        extensions: ['png', 'jpg', 'jpeg', 'webp'],
        mimeTypes: ['image/png', 'image/jpeg', 'image/webp'],
        uniformTypeIdentifiers: [
          'public.png',
          'public.jpeg',
          'org.webmproject.webp',
        ],
      ),
    ],
  );
}

Future<File> terminalBackgroundFile(String id) async {
  final support = await getApplicationSupportDirectory();
  return File(p.join(support.path, 'terminal-background', '$id.png'));
}

Future<File> importTerminalBackground(XFile source) async {
  const maxBytes = 20 * 1024 * 1024;
  const maxPixels = 50000000;
  const maxEdge = 2048;
  final length = await source.length();
  if (length < 12 || length > maxBytes) {
    throw TerminalBackgroundError.invalidImage;
  }
  final bytes = await source.readAsBytes();
  if (bytes.length < 12 || bytes.length > maxBytes) {
    throw TerminalBackgroundError.invalidImage;
  }
  bool matches(int offset, List<int> signature) {
    for (var i = 0; i < signature.length; i++) {
      if (bytes[offset + i] != signature[i]) return false;
    }
    return true;
  }

  if (!matches(0, const [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]) &&
      !matches(0, const [0xff, 0xd8, 0xff]) &&
      !(matches(0, const [0x52, 0x49, 0x46, 0x46]) &&
          matches(8, const [0x57, 0x45, 0x42, 0x50]))) {
    throw TerminalBackgroundError.invalidImage;
  }

  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  ui.ImageDescriptor? descriptor;
  ui.Codec? codec;
  ui.Image? image;
  final List<int> pixels;
  try {
    descriptor = await ui.ImageDescriptor.encoded(buffer);
    final width = descriptor.width;
    final height = descriptor.height;
    if (width * height > maxPixels) throw TerminalBackgroundError.invalidImage;
    // Keep one screen-sized frame, without the original file or its metadata.
    final scale = math.min(1.0, maxEdge / math.max(width, height));
    codec = await descriptor.instantiateCodec(
      targetWidth: math.max(1, (width * scale).round()),
      targetHeight: math.max(1, (height * scale).round()),
    );
    image = (await codec.getNextFrame()).image;
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    if (png == null) throw TerminalBackgroundError.invalidImage;
    pixels = png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes);
  } on Exception {
    throw TerminalBackgroundError.invalidImage;
  } finally {
    image?.dispose();
    codec?.dispose();
    descriptor?.dispose();
    buffer.dispose();
  }

  final file = await terminalBackgroundFile(const Uuid().v4());
  await file.parent.create(recursive: true);
  try {
    return await file.writeAsBytes(pixels, flush: true);
  } on FileSystemException {
    if (await file.exists()) await file.delete();
    rethrow;
  }
}
