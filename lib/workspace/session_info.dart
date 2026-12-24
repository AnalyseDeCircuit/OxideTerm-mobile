import 'host_profile.dart';

enum ConnectionStatus { connected, disconnected, connecting }

enum SessionProtocol { ssh, mosh, telnet, ble }

class StagedFileInfo {
  const StagedFileInfo({
    this.id = '',
    required this.name,
    required this.source,
    required this.time,
    required this.size,
  });
  final String id, name, source, time, size;
}

class ConnectionInfo {
  const ConnectionInfo({
    required this.id,
    required this.host,
    required this.status,
    this.path = '/',
    this.latency = '',
  });
  final String id, path, latency;
  final HostProfile host;
  final ConnectionStatus status;
}

class TerminalSessionInfo {
  const TerminalSessionInfo({
    required this.id,
    required this.connectionId,
    required this.host,
    required this.command,
    required this.status,
    this.protocol = SessionProtocol.ssh,
    this.latency = '',
    this.exited = false,
    this.exitCode,
  });
  final String id, connectionId, command, latency;
  final HostProfile host;
  final ConnectionStatus status;
  final SessionProtocol protocol;
  final bool exited;
  final int? exitCode;
}

class PrivateKeyInfo {
  const PrivateKeyInfo({
    required this.id,
    required this.name,
    required this.algorithm,
    required this.fingerprint,
    this.encrypted = false,
    this.passphraseSaved = false,
  });
  final String id, name, algorithm, fingerprint;
  final bool encrypted, passphraseSaved;
}

class KnownHostInfo {
  const KnownHostInfo({
    required this.address,
    required this.port,
    required this.algorithm,
    required this.fingerprint,
  });
  final String address, algorithm, fingerprint;
  final int port;
  String get endpoint => '$address:$port';
}

class RemoteEntry {
  const RemoteEntry({
    required this.name,
    required this.permissions,
    required this.detail,
    required this.directory,
    this.size = '',
    this.symbolicLink = false,
  });
  final String name, permissions, detail, size;
  final bool directory;
  final bool symbolicLink;
}

class TransferInfo {
  const TransferInfo({
    required this.name,
    required this.progress,
    required this.speed,
    required this.upload,
    this.interrupted = false,
    this.complete = false,
    this.needsConfirmation = false,
    this.message,
  });
  final String name, speed;
  final double progress;
  final bool upload, interrupted, complete;
  final bool needsConfirmation;
  final String? message;
}

class SftpSessionInfo {
  const SftpSessionInfo({
    required this.id,
    required this.connectionId,
    required this.host,
    required this.path,
    required this.status,
    this.shared = false,
    this.entries = const [],
    this.transfer,
  });
  final String id, connectionId, path;
  final HostProfile host;
  final ConnectionStatus status;
  final bool shared;
  final List<RemoteEntry> entries;
  final TransferInfo? transfer;
}
