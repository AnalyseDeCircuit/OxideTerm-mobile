import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';

Future<void> main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) return;
    final code = input.config.code;
    final arch = code.targetArchitecture;
    final os = code.targetOS;
    final env = <String, String>{};
    final String target;
    final String extension;
    if (os == OS.android) {
      final (rust, clang) = switch (arch) {
        Architecture.arm => (
          'armv7-linux-androideabi',
          'armv7a-linux-androideabi',
        ),
        Architecture.arm64 => (
          'aarch64-linux-android',
          'aarch64-linux-android',
        ),
        Architecture.x64 => ('x86_64-linux-android', 'x86_64-linux-android'),
        _ => throw UnsupportedError('Unsupported Android ABI: $arch'),
      };
      target = rust;
      final compiler = code.cCompiler?.compiler;
      if (compiler == null) {
        throw StateError('Android NDK compiler is required.');
      }
      final commandExtension = Platform.isWindows ? '.cmd' : '';
      env['CARGO_TARGET_${target.toUpperCase().replaceAll('-', '_')}_LINKER'] =
          compiler
              .resolve(
                '$clang${code.android.targetNdkApi}-clang$commandExtension',
              )
              .toFilePath();
      extension = 'so';
    } else if (os == OS.iOS) {
      final device = code.iOS.targetSdk == IOSSdk.iPhoneOS;
      target = switch ((device, arch)) {
        (true, Architecture.arm64) => 'aarch64-apple-ios',
        (false, Architecture.arm64) => 'aarch64-apple-ios-sim',
        (false, Architecture.x64) => 'x86_64-apple-ios',
        _ => throw UnsupportedError('Unsupported iOS ABI: $arch'),
      };
      env['IPHONEOS_DEPLOYMENT_TARGET'] =
          '${code.iOS.deploymentVersion.major}.${code.iOS.deploymentVersion.minor}';
      extension = 'dylib';
    } else {
      final cpu = switch (arch) {
        Architecture.arm64 => 'aarch64',
        Architecture.x64 => 'x86_64',
        _ => throw UnsupportedError('Unsupported host ABI: $arch'),
      };
      (target, extension) = switch (os) {
        OS.macOS => ('$cpu-apple-darwin', 'dylib'),
        OS.linux => ('$cpu-unknown-linux-gnu', 'so'),
        OS.windows => ('$cpu-pc-windows-msvc', 'dll'),
        _ => throw UnsupportedError('Unsupported build target: $os'),
      };
    }
    for (final (crate, name, asset) in [
      ('cloud_sync', 'oxide_mobile_sync', 'cloud_sync/native_reader.dart'),
      ('terminal_regex', 'oxide_terminal_regex', 'terminal/native_regex.dart'),
      (
        'terminal_encoding',
        'oxide_terminal_encoding',
        'terminal/native_codec.dart',
      ),
    ]) {
      final source = input.packageRoot.resolve('native/$crate/');
      final library = '${os == OS.windows ? '' : 'lib'}$name.$extension';
      final targetDir = input.outputDirectory.resolve('cargo/');
      final result = await Process.run(
        'cargo',
        [
          'build',
          '--locked',
          '--release',
          '--target',
          target,
          '--target-dir',
          targetDir.toFilePath(),
        ],
        workingDirectory: source.toFilePath(),
        environment: env,
      );
      if (result.exitCode != 0) {
        throw StateError('Building $crate: ${result.stderr}');
      }
      output.assets.code.add(
        CodeAsset(
          package: input.packageName,
          name: asset,
          linkMode: DynamicLoadingBundled(),
          file: targetDir.resolve('$target/release/$library'),
        ),
      );
      output.dependencies.addAll([
        source.resolve('Cargo.toml'),
        source.resolve('Cargo.lock'),
        if (crate == 'cloud_sync')
          for (final f in Directory.fromUri(
            source.resolve('vendor/oxideterm-sync-core/'),
          ).listSync(recursive: true).whereType<File>())
            f.uri,
        for (final f in Directory.fromUri(
          source.resolve('src/'),
        ).listSync(recursive: true).whereType<File>())
          f.uri,
      ]);
    }
  });
}
