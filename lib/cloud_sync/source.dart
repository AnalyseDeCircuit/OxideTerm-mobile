enum CloudProvider {
  httpJson,
  webDav,
  s3,
  git,
  gist,
  dropbox,
  oneDrive,
  googleDrive,
}

enum CloudAuth { token, basic, none }

/// One pull's settings. Credentials are passed to the worker and never stored.
class CloudSource {
  const CloudSource({
    required this.provider,
    required this.namespace,
    this.endpoint = '',
    this.token = '',
    this.auth = CloudAuth.token,
    this.username = '',
    this.repository = '',
    this.branch = '',
    this.bucket = '',
    this.region = '',
    this.accessKey = '',
    this.sessionToken = '',
  });

  final CloudProvider provider;
  final String namespace;
  final String endpoint;
  // Bearer token, Basic password, or S3 secret access key.
  final String token;
  final CloudAuth auth;
  final String username;
  // Git repository or Gist ID.
  final String repository;
  final String branch;
  final String bucket;
  final String region;
  final String accessKey;
  final String sessionToken;
}
