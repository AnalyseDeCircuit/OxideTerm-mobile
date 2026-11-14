const INITIAL_SSH_KEYS = [
  { id: 'k1', name: 'id_ed25519_prod', algo: 'Ed25519', encrypted: false, passphrase: '', savedPassphrase: false, fp: 'SHA256:9bK4mP2vQ7xL1nR5tB9cW3yH6jD0sF2gU4iO8pE1A' },
  { id: 'k2', name: 'id_ed25519_personal', algo: 'Ed25519', encrypted: false, passphrase: '', savedPassphrase: false, fp: 'SHA256:5tG7hJ9kL1zX3cV5bN7mQ9wE1rT3yU5iO7pA9dF3Q' },
  { id: 'k3', name: 'legacy_rsa_4096', algo: 'RSA 4096', encrypted: true, passphrase: 'oxide', savedPassphrase: false, fp: 'SHA256:1aM8nB4vC7xZ2lK9jH5gF3dS6aP0oI8uY4tR2xZ9L' }
];

const INITIAL_KNOWN_HOSTS = [
  { host: '10.0.4.12', port: 22, algo: 'Ed25519', fp: 'SHA256:8f9aK2mP4vQ7xL1nR5tB9cW3yH6jD0sF2gU4iO8pE1A' },
  { host: '203.0.113.8', port: 22022, algo: 'ECDSA P-256', fp: 'SHA256:2cV8bN4mQ1wE5rT7yU9iO0pA3sD6fG8hJ2kL4zX6cV0' },
  { host: '10.12.0.2', port: 2222, algo: 'Ed25519', fp: 'SHA256:5mN7bV9cX1zL3kJ5hG7fD9sA2pO4iU6yT8rE0wQ2mN4' },
  { host: '10.0.8.41', port: 22, algo: 'Ed25519', fp: 'SHA256:7mK9pL2xQ4vR8nT1bW5yC3hD6sF0gJ4uI8oP2eA7zQ9' },
  { host: '10.0.4.99', port: 22, algo: 'RSA SHA2-512', fp: 'SHA256:3dE1fG5hJ7kL9zX2cV4bN6mQ8wR0tY2uI4oP6aS8dF0' },
  { host: '192.168.31.64', port: 22, algo: 'Ed25519', fp: 'SHA256:5tG7hJ9kL1zX3cV5bN7mQ9wE1rT3yU5iO7pA9sD1fG3' },
  { host: '45.76.102.9', port: 22, algo: 'Ed25519', fp: 'SHA256:1qW3eR5tY7uI9oP2aS4dF6gH8jK0lZ2xC4vB6nM8qW1' },
  { host: '10.0.12.88', port: 22, algo: 'ECDSA P-256', fp: 'SHA256:6zX8cV0bN2mQ4wE6rT8yU0iO2pA4sD6fG8hJ0kL2zX4' }
];

const INITIAL_HOSTS = [
  { id: 1, name: 'prod-api-01', host: '10.0.4.12', port: 22, user: 'deploy', group: '生产', authType: 'key', keyId: 'k1', hasSavedPassword: false, emptyPassword: false, jumpHostId: null, proxyChain: [], defaultPath: '/srv/oxide-api', serverKeyAlgo: 'Ed25519', serverKeyFp: 'SHA256:8f9aK2mP4vQ7xL1nR5tB9cW3yH6jD0sF2gU4iO8pE1A' },
  { id: 2, name: 'hk-edge-gw', host: '203.0.113.8', port: 22022, user: 'root', group: '生产', authType: 'key', keyId: 'k1', hasSavedPassword: false, emptyPassword: false, jumpHostId: null, proxyChain: [], defaultPath: '/var/log/nginx', serverKeyAlgo: 'ECDSA P-256', serverKeyFp: 'SHA256:2cV8bN4mQ1wE5rT7yU9iO0pA3sD6fG8hJ2kL4zX6cV0' },
  // Host #3 intentionally uses legacy jumpHostId (proxyChain: null) to verify legacy path display & broken-reference protection.
  { id: 3, name: 'staging-worker', host: '10.0.8.41', port: 22, user: 'ubuntu', group: '开发', authType: 'key', keyId: 'k1', hasSavedPassword: false, emptyPassword: false, jumpHostId: 2, proxyChain: null, defaultPath: '/home/ubuntu', serverKeyAlgo: 'Ed25519', serverKeyFp: 'SHA256:7mK9pL2xQ4vR8nT1bW5yC3hD6sF0gJ4uI8oP2eA7zQ9' },
  { id: 4, name: 'nas-homelab', host: '192.168.31.10', port: 22, user: 'admin', group: '内网', authType: 'password', keyId: '', hasSavedPassword: false, emptyPassword: false, jumpHostId: null, proxyChain: [], defaultPath: '/srv/oxide-api', serverKeyAlgo: 'ECDSA P-256', serverKeyFp: 'SHA256:4kP9xR2vM7nQ1wL5tB8cY3hF6jD0sG2uI4oE9aZ7xR2' },
  { id: 5, name: 'legacy-db-02', host: '10.0.4.99', port: 22, user: 'postgres', group: '生产', authType: 'key', keyId: 'k3', hasSavedPassword: false, emptyPassword: false, jumpHostId: null, proxyChain: [], defaultPath: '/srv/oxide-api', serverKeyAlgo: 'RSA SHA2-512', serverKeyFp: 'SHA256:9xK7mP2vQ5lR8nT4wB1yC6hD3sF9gJ0uI5oE2aZ4xK7' },
  { id: 6, name: 'mac-mini-ci', host: '192.168.31.64', port: 22, user: 'alex', group: '开发', authType: 'key', keyId: 'k2', hasSavedPassword: false, emptyPassword: false, jumpHostId: null, proxyChain: [], defaultPath: '/home/ubuntu', serverKeyAlgo: 'Ed25519', serverKeyFp: 'SHA256:5tG7hJ9kL1zX3cV5bN7mQ9wE1rT3yU5iO7pA9sD1fG3' },
  { id: 7, name: 'tokyo-relay-04', host: '45.76.102.9', port: 22, user: 'deploy', group: '生产', authType: 'kbd', keyId: '', hasSavedPassword: false, emptyPassword: false, jumpHostId: null, proxyChain: [], defaultPath: '/srv/oxide-api', serverKeyAlgo: 'Ed25519', serverKeyFp: 'SHA256:1qW3eR5tY7uI9oP2aS4dF6gH8jK0lZ2xC4vB6nM8qW1' },
  {
    id: 8,
    name: 'gpu-train-a100',
    host: '10.0.12.88',
    port: 22,
    user: 'research',
    group: '开发',
    authType: 'password',
    keyId: '',
    hasSavedPassword: true,
    emptyPassword: false,
    jumpHostId: null,
    proxyChain: [
      {
        hopId: 'hop-init-1',
        name: 'hk-edge-gw',
        host: '203.0.113.8',
        port: 22022,
        user: 'root',
        authType: 'key',
        keyId: 'k1',
        hasSavedPassword: false,
        emptyPassword: false,
        sourceHostId: 2,
        serverKeyAlgo: 'ECDSA P-256',
        serverKeyFp: 'SHA256:2cV8bN4mQ1wE5rT7yU9iO0pA3sD6fG8hJ2kL4zX6cV0'
      },
      {
        hopId: 'hop-init-2',
        name: 'ai-zone-bastion',
        host: '10.12.0.2',
        port: 2222,
        user: 'ops',
        authType: 'key',
        keyId: 'k1',
        hasSavedPassword: false,
        emptyPassword: false,
        sourceHostId: null,
        serverKeyAlgo: 'Ed25519',
        serverKeyFp: 'SHA256:5mN7bV9cX1zL3kJ5hG7fD9sA2pO4iU6yT8rE0wQ2mN4'
      }
    ],
    defaultPath: '/home/ubuntu',
    serverKeyAlgo: 'ECDSA P-256',
    serverKeyFp: 'SHA256:6zX8cV0bN2mQ4wE6rT8yU0iO2pA4sD6fG8hJ0kL2zX4'
  }
];

const INITIAL_CONNECTIONS = [
  { connId: 'conn-1', hostId: 1, endpoint: 'deploy@10.0.4.12:22', rtt: '18ms', state: 'connected', viaChain: [], disconnectReason: '' },
  { connId: 'conn-2', hostId: 2, endpoint: 'root@203.0.113.8:22022', rtt: '34ms', state: 'connected', viaChain: [], disconnectReason: '' },
  {
    connId: 'conn-3',
    hostId: 3,
    endpoint: 'ubuntu@10.0.8.41:22',
    rtt: '42ms',
    state: 'connected',
    viaChain: [{ hopId: 'hop-c3-1', name: 'hk-edge-gw', host: '203.0.113.8', port: 22022, user: 'root' }],
    disconnectReason: ''
  }
];

const INITIAL_SESSIONS = [
  { sid: 101, connId: 'conn-1', hostId: 1, label: 'prod-api-01', sub: 'nvim compose.yaml', cwd: '/srv/oxide-api', mode: 'shell', nvimInsert: false, nvimLine: 6, nvimCol: 14, history: [] },
  { sid: 102, connId: 'conn-2', hostId: 2, label: 'hk-edge-gw', sub: 'tail -f /var/log/nginx/error.log', cwd: '/var/log/nginx', mode: 'shell', nvimInsert: false, nvimLine: 4, nvimCol: 6, history: [] }
];

const INITIAL_SFTP_SESSIONS = [
  { sftpId: 'sftp-1', connId: 'conn-1', hostId: 1, path: '/srv/oxide-api', transfer: { dir: '↓', name: 'release-20261113.tar.zst', pct: 68, speed: '6.4 MB/s', interrupted: false } },
  { sftpId: 'sftp-2', connId: 'conn-3', hostId: 3, path: '/home/ubuntu', transfer: null }
];

const INITIAL_LOCAL_STAGE = [
  { name: 'nginx.conf', source: 'hk-edge-gw', size: '2.4 KB', time: '19:32', content: 'upstream oxide_backend {\n  server 127.0.0.1:8080 keepalive=64;\n}\nserver {\n  listen 443 ssl http2;\n  server_name api.oxideterm.dev;\n}' },
  { name: 'oxide-api.log', source: 'prod-api-01', size: '196 KB', time: '昨天', content: '18:54:09 INFO  listening on 127.0.0.1:8080\n18:54:12 INFO  worker pool ready (threads=8)\n18:55:01 WARN  slow query 142ms on sessions_idx' }
];

const INITIAL_TUNNEL_RULES = [
  { id: 'tun-1', hostId: 1, ephemeralConnId: null, type: 'local', name: 'API 调试', bindHost: '127.0.0.1', bindPort: 8080, targetHost: '127.0.0.1', targetPort: 3000, allowLan: false },
  { id: 'tun-2', hostId: 1, ephemeralConnId: null, type: 'dynamic', name: '内网 SOCKS5', bindHost: '127.0.0.1', bindPort: 1080, targetHost: '', targetPort: '', allowLan: false },
  { id: 'tun-3', hostId: 2, ephemeralConnId: null, type: 'remote', name: '回调调试', bindHost: '127.0.0.1', bindPort: 9000, targetHost: '127.0.0.1', targetPort: 3000, allowLan: false }
];

const INITIAL_TUNNEL_INSTANCES = [
  { instId: 'tinst-1', ruleId: 'tun-1', connId: 'conn-1', state: 'running', error: '', warning: '' }
];

const IMPORT_KEY_SAMPLES = {
  ed25519: {
    label: 'Ed25519 免口令',
    suggestedName: 'id_ed25519_imported',
    pem: '-----BEGIN OPENSSH PRIVATE KEY-----\nb3BlbnNzaC1rZXktdjEAAAAABG5vbmUAAAAEbm9uZQ==\n-----END OPENSSH PRIVATE KEY-----',
    expectedPass: ''
  },
  rsa_enc: {
    label: 'RSA 加密私钥',
    suggestedName: 'corp_rsa_4096',
    pem: '-----BEGIN RSA PRIVATE KEY-----\nProc-Type: 4,ENCRYPTED\nDEK-Info: AES-256-CTR,9F2A4C8E1B7D03A6\nMIIJKAIBAAKCAgEA7xR9mP2vQ5lR8nT4wB1y...\n-----END RSA PRIVATE KEY-----',
    expectedPass: 'oxide'
  },
  ppk_bad: {
    label: 'PuTTY .ppk（不支持）',
    suggestedName: 'legacy_putty',
    pem: 'PuTTY-User-Key-File-2: ssh-rsa\nEncryption: none\nComment: imported-from-putty',
    expectedPass: ''
  }
};

const FILE_TREE = {
  '/srv/oxide-api': [
    { type: 'dir', name: 'config', perm: 'drwxr-xr-x', meta: '4 项', size: '' },
    { type: 'dir', name: 'logs', perm: 'drwxr-xr-x', meta: '12 项', size: '' },
    { type: 'dir', name: 'migrations', perm: 'drwxr-xr-x', meta: '28 项', size: '' },
    { type: 'file', name: 'compose.yaml', perm: '-rw-r--r--', meta: '14:20', size: '1.8 KB', content: 'services:\n  oxide-api:\n    image: ghcr.io/oxideterm/api:2.4.1\n    restart: unless-stopped\n    ports:\n      - "127.0.0.1:8080:8080"\n    env_file: .env.production' },
    { type: 'file', name: '.env.production', hidden: true, perm: '-rw-------', meta: '昨天', size: '640 B', content: 'RUST_LOG=info,oxide_api=debug\nDATABASE_URL=postgres://deploy@10.0.4.99:5432/oxide\nREDIS_URL=redis://127.0.0.1:6379/0' },
    { type: 'file', name: 'Caddyfile', perm: '-rw-r--r--', meta: '11-08', size: '920 B', content: 'api.oxideterm.dev {\n  reverse_proxy 127.0.0.1:8080\n  encode zstd gzip\n}' },
    { type: 'file', name: 'release-20261113.tar.zst', perm: '-rw-r--r--', meta: '09:12', size: '48.2 MB', binary: true }
  ],
  '/srv/oxide-api/config': [
    { type: 'up', name: '..', perm: '上级目录', meta: '/srv/oxide-api', size: '' },
    { type: 'file', name: 'nginx.conf', perm: '-rw-r--r--', meta: '11-10', size: '2.4 KB', content: 'upstream oxide_backend {\n  server 127.0.0.1:8080 keepalive=64;\n}\nserver {\n  listen 443 ssl http2;\n  server_name api.oxideterm.dev;\n}' },
    { type: 'file', name: 'sshd_hardening.conf', perm: '-rw-r--r--', meta: '11-02', size: '910 B', content: 'PasswordAuthentication no\nPubkeyAuthentication yes\nKbdInteractiveAuthentication no' }
  ],
  '/srv/oxide-api/logs': [
    { type: 'up', name: '..', perm: '上级目录', meta: '/srv/oxide-api', size: '' },
    { type: 'file', name: 'oxide-api.log', perm: '-rw-r-----', meta: '刚刚', size: '196 KB', content: '18:54:09 INFO  listening on 127.0.0.1:8080\n18:54:12 INFO  worker pool ready (threads=8)\n18:55:01 WARN  slow query 142ms on sessions_idx' }
  ],
  '/srv/oxide-api/migrations': [
    { type: 'up', name: '..', perm: '上级目录', meta: '/srv/oxide-api', size: '' },
    { type: 'file', name: '20261101_init.sql', perm: '-rw-r--r--', meta: '11-01', size: '4.1 KB', content: 'CREATE TABLE hosts (\n  id uuid PRIMARY KEY,\n  label text NOT NULL,\n  endpoint text NOT NULL\n);' }
  ],
  '/var/log/nginx': [
    { type: 'file', name: 'access.log', perm: '-rw-r-----', meta: '刚刚', size: '14.6 MB', binary: true },
    { type: 'file', name: 'error.log', perm: '-rw-r-----', meta: '2 分钟前', size: '84 KB', content: '2026/11/13 19:58:12 [warn] 4120#4120: *8912 upstream response buffered\n2026/11/13 20:01:44 [notice] 4120#4120: signal process started' },
    { type: 'file', name: 'tls_upstream.conf', perm: '-rw-r--r--', meta: '11-04', size: '1.1 KB', content: 'ssl_protocols TLSv1.3;\nssl_prefer_server_ciphers off;' }
  ],
  '/home/ubuntu': [
    { type: 'dir', name: 'deploy', perm: 'drwxr-xr-x', meta: '6 项', size: '' },
    { type: 'file', name: '.bashrc', hidden: true, perm: '-rw-r--r--', meta: '10-19', size: '3.5 KB', content: 'export EDITOR=nvim\nalias k=kubectl' },
    { type: 'file', name: 'worker.toml', perm: '-rw-r--r--', meta: '18:10', size: '1.2 KB', content: '[worker]\nconcurrency = 16\nqueue = "oxide-jobs"' },
    { type: 'file', name: 'heap-snapshot.prof', perm: '-rw-------', meta: '16:45', size: '29.4 MB', binary: true }
  ],
  '/home/ubuntu/deploy': [
    { type: 'up', name: '..', perm: '上级目录', meta: '/home/ubuntu', size: '' },
    { type: 'file', name: 'rollout.sh', perm: '-rwxr-xr-x', meta: '11-11', size: '680 B', content: '#!/usr/bin/env bash\nsystemctl restart staging-worker' }
  ]
};

const NVIM_RAW_LINES = [
  'services:',
  '  oxide-api:',
  '    image: ghcr.io/oxideterm/api:2.4.1',
  '    restart: unless-stopped',
  '    ports:',
  '      - "127.0.0.1:8080:8080"',
  '    environment:',
  '      - RUST_LOG=info,oxide=debug',
  '    volumes:',
  '      - ./config:/etc/oxide:ro',
  '  redis:',
  '    image: redis:7.4-alpine',
  '    command: redis-server --appendonly yes'
];

const INITIAL_GROUPS = ['生产', '开发', '内网'];
