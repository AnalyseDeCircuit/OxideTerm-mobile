/* Hallmark · script: OxideTerm Mobile v3.8
 * Zero inline hex/rgb/font-family improvisation · Compositor-only progress (--prog) · Inline validation · Frameless viewport support
 */

const ICONS = {
  search: 'M10.5 3.5a7 7 0 1 0 0 14 7 7 0 0 0 0-14zM15.6 15.6L20 20',
  plus: 'M12 5v14M5 12h14',
  bolt: 'M13 2L4 14h7l-1 8 9-12h-7l1-8z',
  back: 'M14.5 5.5L8 12l6.5 6.5',
  chevron: 'M9.5 6.5L15 12l-5.5 5.5',
  down: 'M6.5 9.5L12 15l5.5-5.5',
  close: 'M6.5 6.5l11 11M17.5 6.5l-11 11',
  server: 'M4 5.5A1.5 1.5 0 0 1 5.5 4h13A1.5 1.5 0 0 1 20 5.5v4A1.5 1.5 0 0 1 18.5 11h-13A1.5 1.5 0 0 1 4 9.5v-4zm0 9A1.5 1.5 0 0 1 5.5 13h13a1.5 1.5 0 0 1 1.5 1.5v4a1.5 1.5 0 0 1-1.5 1.5h-13A1.5 1.5 0 0 1 4 18.5v-4zM7.5 7.5h.01M7.5 16.5h.01',
  terminal: 'M5 7.5L9.5 12 5 16.5M11.5 16.5H19',
  folder: 'M3.5 6.5A1.5 1.5 0 0 1 5 5h4.2l1.8 2H19a1.5 1.5 0 0 1 1.5 1.5v9A1.5 1.5 0 0 1 19 19H5a1.5 1.5 0 0 1-1.5-1.5v-11z',
  file: 'M6 3.5h7.5L18.5 8.5v11A1.5 1.5 0 0 1 17 21H6a1.5 1.5 0 0 1-1.5-1.5V5A1.5 1.5 0 0 1 6 3.5zm7 0v5h5',
  key: 'M14.5 4.5a5 5 0 1 0 0 10 5 5 0 0 0 0-10zM10.8 13.2L4 20v-3h3v-2h2l1.8-1.8z',
  sliders: 'M4 7h9M17 7h3M14 5v4M4 17h3M11 17h9M8 15v4',
  keyboard: 'M3 6.5A1.5 1.5 0 0 1 4.5 5h15A1.5 1.5 0 0 1 21 6.5v11a1.5 1.5 0 0 1-1.5 1.5h-15A1.5 1.5 0 0 1 3 17.5v-11zM6.5 9.5h1M10 9.5h1M13.5 9.5h1M17 9.5h1M6.5 12.5h1M10 12.5h1M13.5 12.5h1M17 12.5h1M8 15.5h8',
  kbHide: 'M4 6h16v9H4zM8 10h8M9 18l3 3 3-3',
  rows: 'M4.5 8.5h15M4.5 15.5h15',
  upload: 'M12 16V4m0 0L7.5 8.5M12 4l4.5 4.5M4.5 19.5h15',
  download: 'M12 4v12m0 0l-4.5-4.5M12 16l4.5-4.5M4.5 19.5h15',
  share: 'M12 3v11m0-11L8 7m4-4l4 4M5 13v6a1.5 1.5 0 0 0 1.5 1.5h11A1.5 1.5 0 0 0 19 19v-6',
  shield: 'M12 3l7.5 3.2v5.3c0 4.6-3.1 8.6-7.5 9.8-4.4-1.2-7.5-5.2-7.5-9.8V6.2L12 3zm-2.2 9l1.7 1.7 3.3-3.4',
  alert: 'M12 4L2.8 19.5h18.4L12 4zm0 5.5v4.5m0 3h.01',
  signal: 'M4 18v-3M8.5 18v-6M13 18V9M17.5 18V5',
  wifi: 'M3.5 8.5a13 13 0 0 1 17 0M6.8 12a8.5 8.5 0 0 1 10.4 0M10.2 15.5a3.8 3.8 0 0 1 3.6 0M12 18.5h.01',
  battery: 'M2.5 7.5h16v9h-16zM20.5 10v4M5 10h11v4H5z',
  code: 'M8.5 8L4.5 12l4 4M15.5 8l4 4-4 4',
  more: 'M5.5 12h.01M12 12h.01M18.5 12h.01',
  eye: 'M2.5 12S6 6 12 6s9.5 6 9.5 6-3.5 6-9.5 6-9.5-6-9.5-6zm9.5 2.5a2.5 2.5 0 1 0 0-5 2.5 2.5 0 0 0 0 5z',
  check: 'M5 12.5l4.5 4.5L19 7.5',
  up: 'M6.5 14.5L12 9l5.5 5.5',
  edit: 'M15.5 4.5l4 4L8 20H4v-4L15.5 4.5z',
  trash: 'M4.5 7h15M9.5 7V5a1 1 0 0 1 1-1h3a1 1 0 0 1 1 1v2M6.5 7l1 12a1.5 1.5 0 0 0 1.5 1.5h6a1.5 1.5 0 0 0 1.5-1.5l1-12',
  copy: 'M9 9h9a1.5 1.5 0 0 1 1.5 1.5v9A1.5 1.5 0 0 1 18 21H9a1.5 1.5 0 0 1-1.5-1.5v-9A1.5 1.5 0 0 1 9 9zm-3 6H5a1.5 1.5 0 0 1-1.5-1.5v-9A1.5 1.5 0 0 1 5 3h9a1.5 1.5 0 0 1 1.5 1.5v1',
  lock: 'M7 11V8a5 5 0 0 1 10 0v3m-1 0H6a1.5 1.5 0 0 0-1.5 1.5v7A1.5 1.5 0 0 0 6 21h12a1.5 1.5 0 0 0 1.5-1.5v-7A1.5 1.5 0 0 0 18 11z',
  tunnel: 'M4 8.5h13m0 0L13.5 5M17 8.5L13.5 12M20 15.5H7m0 0L10.5 12M7 15.5L10.5 19',
  play: 'M7 5.5l11 6.5-11 6.5V5.5z',
  stop: 'M7 7h10v10H7z',
  phone: 'M8 3.5h8A1.5 1.5 0 0 1 17.5 5v14a1.5 1.5 0 0 1-1.5 1.5H8A1.5 1.5 0 0 1 6.5 19V5A1.5 1.5 0 0 1 8 3.5zM11 17.5h2'
};

const THEME_CATALOG = [
  { id: 'default', lineage: 'classic', mode: 'dark', en: 'Default', zh: '近黑背景 · 暖橙强调', shortZh: '近黑 · 暖橙', swatchClass: 'swatch-default' },
  { id: 'oxide', lineage: 'oxide', mode: 'dark', en: 'Oxide', zh: '深棕背景 · 铜橙强调', shortZh: '深棕 · 铜橙', swatchClass: 'swatch-oxide' },
  { id: 'magnetite', lineage: 'oxide', mode: 'dark', en: 'Magnetite', zh: '炭灰背景 · 钢蓝强调', shortZh: '炭灰 · 钢蓝', swatchClass: 'swatch-magnetite' },
  { id: 'silver-oxide', lineage: 'oxide', mode: 'dark', en: 'Silver Oxide', zh: '石墨灰背景 · 银灰强调', shortZh: '石墨灰 · 银灰', swatchClass: 'swatch-silver-oxide' },
  { id: 'hematite', lineage: 'oxide', mode: 'dark', en: 'Hematite', zh: '暖炭灰背景 · 铁锈红强调', shortZh: '暖炭灰 · 铁锈红', swatchClass: 'swatch-hematite' },
  { id: 'cobalt', lineage: 'oxide', mode: 'dark', en: 'Cobalt', zh: '深海蓝背景 · 钴蓝强调', shortZh: '深海蓝 · 钴蓝', swatchClass: 'swatch-cobalt' },
  { id: 'azurite', lineage: 'oxide', mode: 'dark', en: 'Azurite', zh: '深海蓝背景 · 蔚蓝强调', shortZh: '深海蓝 · 蔚蓝', swatchClass: 'swatch-azurite' },
  { id: 'verdigris', lineage: 'oxide', mode: 'dark', en: 'Verdigris', zh: '深青绿背景 · 铜绿强调', shortZh: '深青绿 · 铜绿', swatchClass: 'swatch-verdigris' },
  { id: 'malachite', lineage: 'oxide', mode: 'dark', en: 'Malachite', zh: '深墨绿背景 · 玉绿强调', shortZh: '深墨绿 · 玉绿', swatchClass: 'swatch-malachite' },
  { id: 'chromium-oxide', lineage: 'oxide', mode: 'dark', en: 'Chromium Oxide', zh: '深墨绿背景 · 苔绿强调', shortZh: '深墨绿 · 苔绿', swatchClass: 'swatch-chromium-oxide' },
  { id: 'ochre', lineage: 'oxide', mode: 'dark', en: 'Ochre', zh: '深褐背景 · 赭黄强调', shortZh: '深褐 · 赭黄', swatchClass: 'swatch-ochre' },
  { id: 'cuprite', lineage: 'oxide', mode: 'dark', en: 'Cuprite', zh: '深棕红背景 · 砖红强调', shortZh: '深棕红 · 砖红', swatchClass: 'swatch-cuprite' },
  { id: 'bismuth', lineage: 'oxide', mode: 'dark', en: 'Bismuth', zh: '深紫灰背景 · 灰紫强调', shortZh: '深紫灰 · 灰紫', swatchClass: 'swatch-bismuth' },
  { id: 'paper-oxide', lineage: 'oxide', mode: 'light', en: 'Paper Oxide', zh: '暖纸白背景 · 棕褐强调', shortZh: '暖纸白 · 棕褐', swatchClass: 'swatch-paper-oxide' },
  { id: 'github-dark', lineage: 'classic', mode: 'dark', en: 'GitHub Dark', zh: '墨黑背景 · 天蓝强调', shortZh: '墨黑 · 天蓝', swatchClass: 'swatch-github-dark' },
  { id: 'one-dark', lineage: 'classic', mode: 'dark', en: 'One Dark', zh: '深灰背景 · 天蓝强调', shortZh: '深灰 · 天蓝', swatchClass: 'swatch-one-dark' },
  { id: 'tokyo-night', lineage: 'classic', mode: 'dark', en: 'Tokyo Night', zh: '午夜蓝背景 · 柔蓝强调', shortZh: '午夜蓝 · 柔蓝', swatchClass: 'swatch-tokyo-night' },
  { id: 'catppuccin-mocha', lineage: 'classic', mode: 'dark', en: 'Catppuccin Mocha', zh: '深蓝紫背景 · 柔蓝强调', shortZh: '深蓝紫 · 柔蓝', swatchClass: 'swatch-catppuccin-mocha' },
  { id: 'nord', lineage: 'classic', mode: 'dark', en: 'Nord', zh: '深蓝灰背景 · 冰蓝强调', shortZh: '深蓝灰 · 冰蓝', swatchClass: 'swatch-nord' },
  { id: 'dracula', lineage: 'classic', mode: 'dark', en: 'Dracula', zh: '蓝灰背景 · 淡紫强调', shortZh: '蓝灰 · 淡紫', swatchClass: 'swatch-dracula' },
  { id: 'rose-pine', lineage: 'classic', mode: 'dark', en: 'Rose Pine', zh: '深紫灰背景 · 淡紫强调', shortZh: '深紫灰 · 淡紫', swatchClass: 'swatch-rose-pine' },
  { id: 'kanagawa', lineage: 'classic', mode: 'dark', en: 'Kanagawa', zh: '墨蓝灰背景 · 柔蓝强调', shortZh: '墨蓝灰 · 柔蓝', swatchClass: 'swatch-kanagawa' },
  { id: 'gruvbox-dark', lineage: 'classic', mode: 'dark', en: 'Gruvbox Dark', zh: '暖深灰背景 · 金黄强调', shortZh: '暖深灰 · 金黄', swatchClass: 'swatch-gruvbox-dark' },
  { id: 'monokai', lineage: 'classic', mode: 'dark', en: 'Monokai', zh: '深橄榄灰背景 · 青柠绿强调', shortZh: '橄榄灰 · 青柠绿', swatchClass: 'swatch-monokai' },
  { id: 'solarized-dark', lineage: 'classic', mode: 'dark', en: 'Solarized Dark', zh: '深青背景 · 青绿强调', shortZh: '深青 · 青绿', swatchClass: 'swatch-solarized-dark' },
  { id: 'synthwave-84', lineage: 'classic', mode: 'dark', en: 'Synthwave 84', zh: '深紫背景 · 霓虹粉强调', shortZh: '深紫 · 霓虹粉', swatchClass: 'swatch-synthwave-84' },
  { id: 'fairy-floss', lineage: 'classic', mode: 'dark', en: 'Fairy Floss', zh: '灰紫背景 · 珊瑚粉强调', shortZh: '灰紫 · 珊瑚粉', swatchClass: 'swatch-fairy-floss' },
  { id: 'sakura', lineage: 'classic', mode: 'dark', en: 'Sakura', zh: '深玫瑰灰背景 · 樱粉强调', shortZh: '玫瑰灰 · 樱粉', swatchClass: 'swatch-sakura' },
  { id: 'code-light', lineage: 'classic', mode: 'light', en: 'Code Light', zh: '纯白背景 · 蔚蓝强调', shortZh: '纯白 · 蔚蓝', swatchClass: 'swatch-code-light' },
  { id: 'solarized-light', lineage: 'classic', mode: 'light', en: 'Solarized Light', zh: '米白背景 · 蓝色强调', shortZh: '米白 · 蓝色', swatchClass: 'swatch-solarized-light' },
  { id: 'spring-green', lineage: 'classic', mode: 'light', en: 'Spring Green', zh: '薄荷白背景 · 鲜绿强调', shortZh: '薄荷白 · 鲜绿', swatchClass: 'swatch-spring-green' },
  { id: 'spring-rice', lineage: 'classic', mode: 'light', en: 'Spring Rice', zh: '浅米绿背景 · 黄绿强调', shortZh: '浅米绿 · 黄绿', swatchClass: 'swatch-spring-rice' },
  { id: 'hot-pink', lineage: 'classic', mode: 'light', en: 'Hot Pink', zh: '浅粉背景 · 亮玫红强调', shortZh: '浅粉 · 亮玫红', swatchClass: 'swatch-hot-pink' }
];

const THEME_LABELS = Object.fromEntries(THEME_CATALOG.map((t) => [t.id, t.en]));

const FONT_CATALOG = [
  { id: 'jetbrains', name: 'JetBrains Mono', tokenVar: 'var(--font-opt-jetbrains)', cls: 'font-opt-jetbrains', note: '0O 1lI -> != · 桌面默认' },
  { id: 'sfmono', name: 'SF Mono', tokenVar: 'var(--font-opt-sfmono)', cls: 'font-opt-sfmono', note: '0O 1lI -> != · iOS 原生' },
  { id: 'maple', name: 'Maple Mono', tokenVar: 'var(--font-opt-maple)', cls: 'font-opt-maple', note: '0O 1lI -> != · 中英等宽对齐' },
  { id: 'meslo', name: 'MesloLGM NF', tokenVar: 'var(--font-opt-meslo)', cls: 'font-opt-meslo', note: '0O 1lI -> != · Nerd Font' },
  { id: 'cascadia', name: 'Cascadia Code', tokenVar: 'var(--font-opt-cascadia)', cls: 'font-opt-cascadia', note: '0O 1lI -> != · 连字清晰' },
  { id: 'menlo', name: 'Menlo', tokenVar: 'var(--font-opt-menlo)', cls: 'font-opt-menlo', note: '0O 1lI -> != · 经典终端' }
];

const svg = (name) => `<svg viewBox="0 0 24 24" aria-hidden="true"><path d="${ICONS[name] || ICONS.terminal}"/></svg>`;
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

const INITIAL_SSH_KEYS = [
  { id: 'k1', name: 'id_ed25519_prod', algo: 'Ed25519', encrypted: false, passphrase: '', savedPassphrase: false, fp: 'SHA256:9bK4mP2vQ7xL1nR5tB9cW3yH6jD0sF2gU4iO8pE1A' },
  { id: 'k2', name: 'id_ed25519_personal', algo: 'Ed25519', encrypted: false, passphrase: '', savedPassphrase: false, fp: 'SHA256:5tG7hJ9kL1zX3cV5bN7mQ9wE1rT3yU5iO7pA9dF3Q' },
  { id: 'k3', name: 'legacy_rsa_4096', algo: 'RSA 4096', encrypted: true, passphrase: 'oxide', savedPassphrase: false, fp: 'SHA256:1aM8nB4vC7xZ2lK9jH5gF3dS6aP0oI8uY4tR2xZ9L' }
];

const INITIAL_KNOWN_HOSTS = [
  { host: '10.0.4.12', port: 22, algo: 'Ed25519', fp: 'SHA256:8f9aK2mP4vQ7xL1nR5tB9cW3yH6jD0sF2gU4iO8pE1A' },
  { host: '203.0.113.8', port: 22022, algo: 'ECDSA P-256', fp: 'SHA256:2cV8bN4mQ1wE5rT7yU9iO0pA3sD6fG8hJ2kL4zX6cV0' },
  { host: '10.0.8.41', port: 22, algo: 'Ed25519', fp: 'SHA256:7mK9pL2xQ4vR8nT1bW5yC3hD6sF0gJ4uI8oP2eA7zQ9' },
  { host: '10.0.4.99', port: 22, algo: 'RSA SHA2-512', fp: 'SHA256:3dE1fG5hJ7kL9zX2cV4bN6mQ8wR0tY2uI4oP6aS8dF0' },
  { host: '192.168.31.64', port: 22, algo: 'Ed25519', fp: 'SHA256:5tG7hJ9kL1zX3cV5bN7mQ9wE1rT3yU5iO7pA9sD1fG3' },
  { host: '45.76.102.9', port: 22, algo: 'Ed25519', fp: 'SHA256:1qW3eR5tY7uI9oP2aS4dF6gH8jK0lZ2xC4vB6nM8qW1' },
  { host: '10.0.12.88', port: 22, algo: 'ECDSA P-256', fp: 'SHA256:6zX8cV0bN2mQ4wE6rT8yU0iO2pA4sD6fG8hJ0kL2zX4' }
];

const INITIAL_HOSTS = [
  { id: 1, name: 'prod-api-01', host: '10.0.4.12', port: 22, user: 'deploy', group: '生产', authType: 'key', keyId: 'k1', hasSavedPassword: false, emptyPassword: false, jumpHostId: null, defaultPath: '/srv/oxide-api', serverKeyAlgo: 'Ed25519', serverKeyFp: 'SHA256:8f9aK2mP4vQ7xL1nR5tB9cW3yH6jD0sF2gU4iO8pE1A' },
  { id: 2, name: 'hk-edge-gw', host: '203.0.113.8', port: 22022, user: 'root', group: '生产', authType: 'key', keyId: 'k1', hasSavedPassword: false, emptyPassword: false, jumpHostId: null, defaultPath: '/var/log/nginx', serverKeyAlgo: 'ECDSA P-256', serverKeyFp: 'SHA256:2cV8bN4mQ1wE5rT7yU9iO0pA3sD6fG8hJ2kL4zX6cV0' },
  { id: 3, name: 'staging-worker', host: '10.0.8.41', port: 22, user: 'ubuntu', group: '开发', authType: 'key', keyId: 'k1', hasSavedPassword: false, emptyPassword: false, jumpHostId: 2, defaultPath: '/home/ubuntu', serverKeyAlgo: 'Ed25519', serverKeyFp: 'SHA256:7mK9pL2xQ4vR8nT1bW5yC3hD6sF0gJ4uI8oP2eA7zQ9' },
  { id: 4, name: 'nas-homelab', host: '192.168.31.10', port: 22, user: 'admin', group: '内网', authType: 'password', keyId: '', hasSavedPassword: false, emptyPassword: false, jumpHostId: null, defaultPath: '/srv/oxide-api', serverKeyAlgo: 'ECDSA P-256', serverKeyFp: 'SHA256:4kP9xR2vM7nQ1wL5tB8cY3hF6jD0sG2uI4oE9aZ7xR2' },
  { id: 5, name: 'legacy-db-02', host: '10.0.4.99', port: 22, user: 'postgres', group: '生产', authType: 'key', keyId: 'k3', hasSavedPassword: false, emptyPassword: false, jumpHostId: null, defaultPath: '/srv/oxide-api', serverKeyAlgo: 'RSA SHA2-512', serverKeyFp: 'SHA256:9xK7mP2vQ5lR8nT4wB1yC6hD3sF9gJ0uI5oE2aZ4xK7' },
  { id: 6, name: 'mac-mini-ci', host: '192.168.31.64', port: 22, user: 'alex', group: '开发', authType: 'key', keyId: 'k2', hasSavedPassword: false, emptyPassword: false, jumpHostId: null, defaultPath: '/home/ubuntu', serverKeyAlgo: 'Ed25519', serverKeyFp: 'SHA256:5tG7hJ9kL1zX3cV5bN7mQ9wE1rT3yU5iO7pA9sD1fG3' },
  { id: 7, name: 'tokyo-relay-04', host: '45.76.102.9', port: 22, user: 'deploy', group: '生产', authType: 'kbd', keyId: '', hasSavedPassword: false, emptyPassword: false, jumpHostId: null, defaultPath: '/srv/oxide-api', serverKeyAlgo: 'Ed25519', serverKeyFp: 'SHA256:1qW3eR5tY7uI9oP2aS4dF6gH8jK0lZ2xC4vB6nM8qW1' },
  { id: 8, name: 'gpu-train-a100', host: '10.0.12.88', port: 22, user: 'research', group: '开发', authType: 'password', keyId: '', hasSavedPassword: true, emptyPassword: false, jumpHostId: 2, defaultPath: '/home/ubuntu', serverKeyAlgo: 'ECDSA P-256', serverKeyFp: 'SHA256:6zX8cV0bN2mQ4wE6rT8yU0iO2pA4sD6fG8hJ0kL2zX4' }
];

const INITIAL_CONNECTIONS = [
  { connId: 'conn-1', hostId: 1, endpoint: 'deploy@10.0.4.12:22', rtt: '18ms', state: 'connected' },
  { connId: 'conn-2', hostId: 2, endpoint: 'root@203.0.113.8:22022', rtt: '34ms', state: 'connected' },
  { connId: 'conn-3', hostId: 3, endpoint: 'ubuntu@10.0.8.41:22', rtt: '42ms', state: 'connected' }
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

let hostGroups = [];
let hosts = [];
let knownHosts = [];
let sshKeys = [];
let connections = [];
let sessions = [];
let sftpSessions = [];
let localStageFiles = [];
let tunnelRules = [];
let tunnelInstances = [];
let nextSid = 103;
let nextConnSeq = 4;
let nextSftpSeq = 3;
let nextTunSeq = 4;
let nextTunInstSeq = 2;
let stageMode = 'overview';
let activeScenario = 'overview';
let currentTheme = 'default';
let currentFont = 'jetbrains';
let termFontPx = 13;
let glassTransparency = 36;
let devices = [];

const getThemeMeta = (id) => THEME_CATALOG.find((t) => t.id === id) || THEME_CATALOG[0];
const getFontMeta = (id) => FONT_CATALOG.find((f) => f.id === id) || FONT_CATALOG[0];
const getKeyById = (keyId) => sshKeys.find((k) => k.id === keyId) || null;
const shortFp = (fp) => (fp && fp.length > 26 ? `${fp.slice(0, 14)}…${fp.slice(-6)}` : (fp || ''));

function formatKeyStorageNote(k) {
  if (!k.encrypted) return '系统安全存储 · 免口令';
  return k.savedPassphrase ? '系统安全存储 · 已存解锁口令' : '系统安全存储 · 需输入私钥口令';
}

function formatHostAuthLabel(h) {
  if (h.authType === 'key') {
    const k = getKeyById(h.keyId);
    return k ? `${k.name} (${k.algo})` : '密钥未选择';
  }
  if (h.authType === 'password') {
    if (h.emptyPassword) return '空密码';
    return h.hasSavedPassword ? '密码 · 已保存' : '密码';
  }
  return '键盘交互';
}

function getServerHostKey(h) {
  return {
    algo: h.serverKeyAlgo || 'Ed25519',
    fp: h.serverKeyFp || 'SHA256:6pL8mN2vQ9xR4tW1yC7hD3sF5gJ0uI8oE4aZ2xK9pL8'
  };
}

function findKnownHost(hostStr, portNum) {
  const p = Number(portNum) || 22;
  return knownHosts.find((kh) => kh.host === hostStr && Number(kh.port) === p) || null;
}

function getHostTrustState(h) {
  const kh = findKnownHost(h.host, h.port);
  if (!kh) return 'untrusted';
  const sk = getServerHostKey(h);
  if (kh.fp !== sk.fp || kh.algo !== sk.algo) return 'mismatch';
  return 'trusted';
}

function inspectImportedKeyMaterial(rawPem) {
  const text = String(rawPem || '').trim();
  if (!text) return { status: 'empty', message: '请粘贴或选择 OpenSSH / PEM 私钥内容' };
  if (/PuTTY-User-Key-File/i.test(text) || /\.ppk\b/i.test(text)) {
    return { status: 'unsupported', message: '格式不支持：不支持 PuTTY .ppk，请转换为 OpenSSH 或 PEM 私钥' };
  }
  if (!/-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----/.test(text)) {
    return { status: 'unsupported', message: '格式不支持：未识别到有效的 OpenSSH / PEM 私钥头' };
  }
  const algo = /RSA PRIVATE KEY/i.test(text) ? 'RSA 4096' : (/EC PRIVATE KEY/i.test(text) ? 'ECDSA P-256' : 'Ed25519');
  const encrypted = /ENCRYPTED/i.test(text);
  if (encrypted) {
    return { status: 'encrypted', algo, encrypted: true, message: `需要口令 · 已识别 ${algo} 加密私钥` };
  }
  return { status: 'ready', algo, encrypted: false, message: `读取成功 · ${algo} 私钥（免口令）` };
}

function applyAppearanceSettings() {
  const fm = getFontMeta(currentFont);
  const ratio = Math.max(0, Math.min(100, glassTransparency)) / 100;
  const fillPct = Math.round((1 - ratio * 0.86) * 100);
  const elevPct = Math.min(100, Math.round(fillPct + (100 - fillPct) * 0.38));
  const chromePct = Math.min(100, fillPct + 6);
  const blurPx = glassTransparency === 0 ? 0 : Math.round(8 + ratio * 28);

  const st = document.body.style;
  st.setProperty('--font-mono', fm.tokenVar);
  st.setProperty('--fs-term', `${termFontPx}px`);
  st.setProperty('--glass-fill-alpha', `${fillPct}%`);
  st.setProperty('--glass-elev-alpha', `${elevPct}%`);
  st.setProperty('--glass-chrome-alpha', `${chromePct}%`);
  st.setProperty('--lg-blur', glassTransparency === 0 ? 'none' : `blur(${blurPx}px) saturate(165%)`);

  document.getElementById('btn-opaque')?.classList.toggle('active', glassTransparency === 0);
  document.getElementById('btn-large')?.classList.toggle('active', termFontPx > 13);
}

function makeDefaultForm() {
  return {
    editingHostId: null,
    uri: '',
    name: '',
    host: '',
    port: '22',
    user: 'deploy',
    group: hostGroups[0] || '',
    creatingGroup: false,
    newGroupName: '',
    groupError: '',
    auth: 'key',
    keyId: '',
    password: '',
    askPassword: false,
    savePassword: false,
    keepExistingPassword: false,
    emptyPassword: false,
    showPw: false,
    jumpHostId: null,
    hostError: '',
    authError: ''
  };
}

function invalidateSavedPasswordForEditedTarget(form) {
  const saved = getHostById(form.editingHostId);
  if (!form.keepExistingPassword || !saved) return false;
  if (form.host.trim() === saved.host && Number(form.port) === Number(saved.port)
      && form.user.trim() === saved.user && form.auth === saved.authType) return false;
  // A credential belongs to its authentication endpoint, not the editable profile ID.
  form.keepExistingPassword = false;
  form.savePassword = false;
  return true;
}

function makeFormFromHost(h) {
  return {
    editingHostId: h.id,
    uri: '',
    name: h.name,
    host: h.host,
    port: String(h.port || 22),
    user: h.user,
    group: h.group || '',
    creatingGroup: false,
    newGroupName: '',
    groupError: '',
    auth: h.authType,
    keyId: h.authType === 'key' ? (h.keyId || '') : '',
    password: '',
    savePassword: Boolean(h.hasSavedPassword),
    askPassword: !h.hasSavedPassword && !h.emptyPassword,
    keepExistingPassword: Boolean(h.hasSavedPassword),
    emptyPassword: Boolean(h.emptyPassword),
    showPw: false,
    jumpHostId: h.jumpHostId || null,
    hostError: '',
    authError: ''
  };
}

function makeDefaultTunnelForm(rule = null) {
  return {
    editingRuleId: rule ? rule.id : null,
    type: rule ? rule.type : 'local',
    name: rule ? (rule.name || '') : '',
    bindHost: rule ? rule.bindHost : '127.0.0.1',
    bindPort: rule ? String(rule.bindPort) : '',
    targetHost: rule ? (rule.targetHost || '') : '127.0.0.1',
    targetPort: rule && rule.targetPort ? String(rule.targetPort) : '',
    allowLan: rule ? Boolean(rule.allowLan) : false,
    bindError: '',
    targetError: '',
    bindHostInvalid: false,
    bindPortInvalid: false,
    targetHostInvalid: false,
    targetPortInvalid: false
  };
}

function makeGroupFields() {
  return {
    groupReturnRoute: 'hosts',
    groupDraft: '',
    groupError: '',
    editingGroupIdx: null,
    editingGroupValue: '',
    pendingConnect: null
  };
}

function createDefaultDevices() {
  const sampleCmd = 'docker compose logs -f --tail=20 oxide-api';
  return [
    {
      slotTitle: '主机与活动会话',
      route: 'hosts',
      settingsView: 'root',
      themeFilter: 'all',
      themePreviewTab: 'terminal',
      filter: '全部',
      searchOpen: false,
      query: '',
      sftpView: 'hub',
      sftpSearchOpen: false,
      sftpQuery: '',
      activeSid: 101,
      activeSftpId: 'sftp-1',
      hostId: 1,
      kbOpen: false,
      twoRows: false,
      ctrlState: 0,
      altState: 0,
      cmdInput: '',
      cursorPos: 0,
      pasteGuard: false,
      popover: null,
      sheet: null,
      sftpPath: '/srv/oxide-api',
      showDotfiles: false,
      keysTab: 'private',
      ...makeGroupFields(),
      form: makeDefaultForm(),
      tunnelScope: { mode: 'conn', connId: 'conn-1', hostId: 1, returnRoute: 'hosts' },
      tunnelForm: makeDefaultTunnelForm()
    },
    {
      slotTitle: '终端 · 双行与光学游标',
      route: 'terminal',
      settingsView: 'root',
      themeFilter: 'all',
      themePreviewTab: 'terminal',
      filter: '全部',
      searchOpen: false,
      query: '',
      sftpView: 'hub',
      sftpSearchOpen: false,
      sftpQuery: '',
      activeSid: 101,
      activeSftpId: 'sftp-1',
      hostId: 1,
      kbOpen: true,
      twoRows: true,
      ctrlState: 1,
      altState: 0,
      cmdInput: sampleCmd,
      cursorPos: 23,
      pasteGuard: false,
      popover: null,
      sheet: null,
      sftpPath: '/srv/oxide-api',
      showDotfiles: false,
      keysTab: 'private',
      ...makeGroupFields(),
      form: makeDefaultForm(),
      tunnelScope: { mode: 'conn', connId: 'conn-1', hostId: 1, returnRoute: 'hosts' },
      tunnelForm: makeDefaultTunnelForm()
    },
    {
      slotTitle: '文件 · SFTP 入口与连接复用',
      route: 'files',
      settingsView: 'root',
      themeFilter: 'all',
      themePreviewTab: 'terminal',
      filter: '全部',
      searchOpen: false,
      query: '',
      sftpView: 'hub',
      sftpSearchOpen: false,
      sftpQuery: '',
      activeSid: 101,
      activeSftpId: 'sftp-1',
      hostId: 1,
      kbOpen: false,
      twoRows: false,
      ctrlState: 0,
      altState: 0,
      cmdInput: '',
      cursorPos: 0,
      pasteGuard: false,
      popover: null,
      sheet: null,
      sftpPath: '/srv/oxide-api',
      showDotfiles: false,
      keysTab: 'private',
      ...makeGroupFields(),
      form: makeDefaultForm(),
      tunnelScope: { mode: 'conn', connId: 'conn-1', hostId: 1, returnRoute: 'hosts' },
      tunnelForm: makeDefaultTunnelForm()
    },
    {
      slotTitle: '文件 · 远程目录与传输',
      route: 'files',
      settingsView: 'root',
      themeFilter: 'all',
      themePreviewTab: 'terminal',
      filter: '全部',
      searchOpen: false,
      query: '',
      sftpView: 'browser',
      sftpSearchOpen: false,
      sftpQuery: '',
      activeSid: 101,
      activeSftpId: 'sftp-1',
      hostId: 1,
      kbOpen: false,
      twoRows: false,
      ctrlState: 0,
      altState: 0,
      cmdInput: '',
      cursorPos: 0,
      pasteGuard: false,
      popover: null,
      sheet: null,
      sftpPath: '/srv/oxide-api',
      showDotfiles: true,
      keysTab: 'private',
      ...makeGroupFields(),
      form: makeDefaultForm(),
      tunnelScope: { mode: 'conn', connId: 'conn-1', hostId: 1, returnRoute: 'hosts' },
      tunnelForm: makeDefaultTunnelForm()
    }
  ];
}

function createHostGroup(rawName) {
  const name = String(rawName || '').trim();
  if (!name) return { ok: false, error: '请输入分组名称' };
  if (name === '全部' || name === '未分组') return { ok: false, error: '「全部」与「未分组」为系统保留项' };
  if (hostGroups.includes(name)) return { ok: false, error: `分组「${name}」已存在` };
  hostGroups.push(name);
  return { ok: true, name };
}

function renameHostGroup(idx, rawName) {
  const oldName = hostGroups[idx];
  if (oldName === undefined) return { ok: false, error: '分组不存在' };
  const name = String(rawName || '').trim();
  if (!name) return { ok: false, error: '分组名称不能为空' };
  if (name === '全部' || name === '未分组') return { ok: false, error: '「全部」与「未分组」为系统保留项' };
  if (name !== oldName && hostGroups.includes(name)) return { ok: false, error: `分组「${name}」已存在` };
  hostGroups[idx] = name;
  hosts.forEach((h) => {
    if (h.group === oldName) h.group = name;
  });
  devices.forEach((dev) => {
    if (dev.filter === oldName) dev.filter = name;
    if (dev.form.group === oldName) dev.form.group = name;
  });
  return { ok: true, name };
}

function deleteHostGroup(idx) {
  const oldName = hostGroups[idx];
  if (oldName === undefined) return;
  hostGroups.splice(idx, 1);
  hosts.forEach((h) => {
    if (h.group === oldName) h.group = '';
  });
  devices.forEach((dev) => {
    if (dev.filter === oldName) dev.filter = '全部';
    if (dev.form.group === oldName) dev.form.group = '';
    dev.editingGroupIdx = null;
  });
}

function moveHostGroup(idx, delta) {
  const target = idx + delta;
  if (target < 0 || target >= hostGroups.length) return;
  const tmp = hostGroups[idx];
  hostGroups[idx] = hostGroups[target];
  hostGroups[target] = tmp;
}

function setTheme(themeId) {
  currentTheme = themeId;
  document.body.dataset.theme = themeId;
  applyAppearanceSettings();
  renderStage();
  const activePill = document.querySelector(`.theme-dock [data-set-theme="${themeId}"]`);
  activePill?.scrollIntoView({ block: 'nearest', inline: 'center' });
}

function resetAll() {
  hostGroups = [...INITIAL_GROUPS];
  hosts = INITIAL_HOSTS.map((h) => ({ ...h }));
  knownHosts = INITIAL_KNOWN_HOSTS.map((kh) => ({ ...kh }));
  sshKeys = INITIAL_SSH_KEYS.map((k) => ({ ...k }));
  connections = INITIAL_CONNECTIONS.map((c) => ({ ...c }));
  sessions = INITIAL_SESSIONS.map((s) => ({ ...s, history: [...s.history] }));
  sftpSessions = INITIAL_SFTP_SESSIONS.map((sf) => ({
    ...sf,
    transfer: sf.transfer ? { ...sf.transfer } : null
  }));
  localStageFiles = INITIAL_LOCAL_STAGE.map((f) => ({ ...f }));
  tunnelRules = INITIAL_TUNNEL_RULES.map((r) => ({ ...r }));
  tunnelInstances = INITIAL_TUNNEL_INSTANCES.map((ti) => ({ ...ti }));
  nextSid = 103;
  nextConnSeq = 4;
  nextSftpSeq = 3;
  nextTunSeq = 4;
  nextTunInstSeq = 2;
  devices = createDefaultDevices();
  applyAppearanceSettings();
  renderStage();
}

const FALLBACK_HOST = { id: 0, name: '主机', host: '127.0.0.1', port: 22, user: 'root', group: '', authType: 'key', keyId: '', hasSavedPassword: false, emptyPassword: false, jumpHostId: null, defaultPath: '/srv/oxide-api', serverKeyAlgo: 'Ed25519', serverKeyFp: '' };
const getHost = (id) => hosts.find((h) => h.id === id) || hosts[0] || FALLBACK_HOST;
const getHostById = (id) => hosts.find((h) => h.id === id) || null;
const getConnection = (connId) => connections.find((c) => c.connId === connId) || null;
const getSession = (sid) => sessions.find((s) => s.sid === sid) || sessions[0] || null;
const getSftpSession = (sftpId) => sftpSessions.find((sf) => sf.sftpId === sftpId) || sftpSessions[0] || null;
const hostSessions = (hostId) => sessions.filter((s) => s.hostId === hostId);
const getSessionConnState = (s) => {
  const c = s ? getConnection(s.connId) : null;
  return c ? c.state : 'disconnected';
};
const getSessionRtt = (s) => {
  const c = s ? getConnection(s.connId) : null;
  return c ? c.rtt : '--';
};
const getConnConsumers = (connId) => ({
  terms: sessions.filter((s) => s.connId === connId),
  sftps: sftpSessions.filter((sf) => sf.connId === connId),
  tunnels: tunnelInstances.filter((ti) => ti.connId === connId && (ti.state === 'running' || ti.state === 'starting'))
});

function releaseConnectionIfUnused(connId) {
  const { terms, sftps, tunnels } = getConnConsumers(connId);
  if (terms.length === 0 && sftps.length === 0 && tunnels.length === 0) {
    connections = connections.filter((c) => c.connId !== connId);
  }
}

function closeTerminalSession(sid) {
  const target = sessions.find((s) => s.sid === sid);
  if (!target) return;
  sessions = sessions.filter((s) => s.sid !== sid);
  releaseConnectionIfUnused(target.connId);
  devices.forEach((dev) => {
    if (dev.activeSid === sid) {
      if (sessions.length) {
        dev.activeSid = sessions[0].sid;
        dev.hostId = sessions[0].hostId;
      } else if (dev.route === 'terminal') {
        dev.route = 'hosts';
      }
    }
    dev.popover = null;
  });
}

function closeSftpSession(sftpId) {
  const target = sftpSessions.find((sf) => sf.sftpId === sftpId);
  if (!target) return;
  sftpSessions = sftpSessions.filter((sf) => sf.sftpId !== sftpId);
  releaseConnectionIfUnused(target.connId);
  devices.forEach((dev) => {
    if (dev.activeSftpId === sftpId) {
      if (sftpSessions.length) {
        dev.activeSftpId = sftpSessions[0].sftpId;
        dev.hostId = sftpSessions[0].hostId;
        dev.sftpPath = sftpSessions[0].path;
      } else {
        dev.activeSftpId = '';
      }
      if (dev.route === 'files' && dev.sftpView === 'browser') {
        dev.sftpView = 'hub';
      }
    }
    dev.popover = null;
  });
}

function disconnectWholeConnection(connId) {
  sessions = sessions.filter((s) => s.connId !== connId);
  sftpSessions = sftpSessions.filter((sf) => sf.connId !== connId);
  tunnelInstances = tunnelInstances.filter((ti) => ti.connId !== connId);
  tunnelRules = tunnelRules.filter((r) => r.ephemeralConnId !== connId);
  connections = connections.filter((c) => c.connId !== connId);
  devices.forEach((dev) => {
    if (!sessions.some((s) => s.sid === dev.activeSid)) {
      dev.activeSid = sessions[0]?.sid || 0;
      if (!sessions.length && dev.route === 'terminal') dev.route = 'hosts';
    }
    if (!sftpSessions.some((sf) => sf.sftpId === dev.activeSftpId)) {
      dev.activeSftpId = sftpSessions[0]?.sftpId || '';
      if (dev.route === 'files' && dev.sftpView === 'browser') dev.sftpView = 'hub';
    }
    dev.popover = null;
    dev.sheet = null;
  });
}

function markConnectionDisconnected(connId) {
  const conn = getConnection(connId);
  if (!conn) return;
  conn.state = 'disconnected';
  sftpSessions.forEach((sf) => {
    if (sf.connId === connId && sf.transfer) {
      sf.transfer.interrupted = true;
    }
  });
  tunnelInstances.forEach((ti) => {
    if (ti.connId === connId && (ti.state === 'running' || ti.state === 'starting')) {
      if (ti._timer) {
        clearTimeout(ti._timer);
        ti._timer = null;
      }
      ti.state = 'disconnected';
      ti.warning = '';
      ti.error = 'SSH 连接已断开 · 隧道已停止，重连后需手动重新启动';
    }
  });
}

function createLiveConnection(host) {
  const conn = {
    connId: `conn-${nextConnSeq++}`,
    hostId: host.id,
    endpoint: `${host.user}@${host.host}:${host.port}`,
    rtt: host.jumpHostId ? '46ms' : '21ms',
    state: 'connected'
  };
  connections.unshift(conn);
  return conn;
}

function attachTerminalToConnection(d, conn, host) {
  const jumpHost = host.jumpHostId ? getHostById(host.jumpHostId) : null;
  const ns = {
    sid: nextSid++,
    connId: conn.connId,
    hostId: host.id,
    label: host.name,
    sub: jumpHost ? `经 ${jumpHost.name} · bash` : 'bash',
    cwd: host.defaultPath || '/srv/oxide-api',
    mode: 'shell',
    nvimInsert: false,
    nvimLine: 6,
    nvimCol: 10,
    history: jumpHost ? [{ cmd: `# 已通过跳板机 ${jumpHost.name} 建立连接`, out: '' }] : []
  };
  sessions.unshift(ns);
  d.hostId = host.id;
  d.activeSid = ns.sid;
  d.route = 'terminal';
  d.popover = null;
  d.sheet = null;
}

function attachSftpToConnection(d, conn, host, preferredPath) {
  let sf = sftpSessions.find((x) => x.connId === conn.connId);
  const startPath = preferredPath && FILE_TREE[preferredPath]
    ? preferredPath
    : (FILE_TREE[host.defaultPath] ? host.defaultPath : '/srv/oxide-api');
  if (!sf) {
    sf = {
      sftpId: `sftp-${nextSftpSeq++}`,
      connId: conn.connId,
      hostId: host.id,
      path: startPath,
      transfer: null
    };
    sftpSessions.unshift(sf);
  }
  d.route = 'files';
  d.sftpView = 'browser';
  d.activeSftpId = sf.sftpId;
  d.hostId = host.id;
  d.sftpPath = sf.path;
  d.popover = null;
  d.sheet = null;
}

/* Unified Trust + Auth + Connection Lifecycle Pipeline */
function startConnectFlow(idx, opts) {
  const d = devices[idx];
  const host = opts.host;
  const intent = opts.intent || 'ssh';
  const forceNewConn = Boolean(opts.forceNewConn);

  if (intent !== 'reconnect' && !forceNewConn && host.id > 0) {
    if (intent === 'ssh') {
      const existingTerm = sessions.find((s) => s.hostId === host.id && getSessionConnState(s) === 'connected');
      if (existingTerm) {
        d.activeSid = existingTerm.sid;
        d.hostId = host.id;
        d.route = 'terminal';
        d.popover = null;
        d.sheet = null;
        renderStage();
        return;
      }
      const reusableConn = connections.find((c) => c.hostId === host.id && c.state === 'connected');
      if (reusableConn) {
        attachTerminalToConnection(d, reusableConn, host);
        renderStage();
        return;
      }
    } else if (intent === 'sftp') {
      const targetConnId = opts.reuseConnId || null;
      const reusableConn = targetConnId
        ? connections.find((c) => c.connId === targetConnId && c.state === 'connected')
        : connections.find((c) => c.hostId === host.id && c.state === 'connected');
      if (reusableConn) {
        attachSftpToConnection(d, reusableConn, host, opts.sftpPath);
        renderStage();
        return;
      }
    }
  }

  let jumpHost = null;
  let jumpReady = true;
  if (host.jumpHostId) {
    jumpHost = getHostById(host.jumpHostId);
    if (!jumpHost) {
      d.sheet = { type: 'jumperror', host };
      renderSlot(idx);
      return;
    }
    const liveJump = connections.some((c) => c.hostId === jumpHost.id && c.state === 'connected');
    jumpReady = liveJump;
  }

  d.pendingConnect = {
    intent,
    host,
    jumpHost,
    jumpReady,
    reconnectConnId: opts.reconnectConnId || null,
    sftpPath: opts.sftpPath || null,
    tunnelRuleId: opts.tunnelRuleId || null,
    ephemeralPassword: opts.ephemeralPassword || '',
    rememberPassword: Boolean(opts.rememberPassword),
    emptyPasswordConfirmed: Boolean(opts.emptyPasswordConfirmed),
    stepTrustDone: false,
    stepKeyUnlocked: false,
    stepAuthDone: false
  };
  advanceConnectPipeline(idx);
}

function advanceConnectPipeline(idx) {
  const d = devices[idx];
  const pc = d.pendingConnect;
  if (!pc) return;

  const isJumpStep = Boolean(pc.jumpHost && !pc.jumpReady);
  const target = isJumpStep ? pc.jumpHost : pc.host;
  const stepTag = isJumpStep ? `跳板机 · ${target.name}` : '';

  if (!pc.stepTrustDone) {
    const serverKey = getServerHostKey(target);
    const kh = findKnownHost(target.host, target.port);
    if (!kh) {
      d.sheet = {
        type: 'tofu',
        host: target,
        serverKey,
        intent: pc.intent,
        stepTag,
        copied: ''
      };
      renderSlot(idx);
      return;
    }
    if (kh.fp !== serverKey.fp || kh.algo !== serverKey.algo) {
      d.sheet = {
        type: 'mismatch',
        host: target,
        known: kh,
        serverKey,
        intent: pc.intent,
        stepTag,
        copied: ''
      };
      renderSlot(idx);
      return;
    }
    pc.stepTrustDone = true;
  }

  if (!pc.stepAuthDone) {
    if (target.authType === 'key') {
      const key = getKeyById(target.keyId);
      if (!key) {
        d.sheet = { type: 'missingkey', host: target, stepTag, error: '' };
        renderSlot(idx);
        return;
      }
      if (key.encrypted && !key.savedPassphrase && !pc.stepKeyUnlocked) {
        d.sheet = {
          type: 'keyunlock',
          host: target,
          keyId: key.id,
          stepTag,
          passphrase: '',
          showPass: false,
          savePassphrase: false,
          error: ''
        };
        renderSlot(idx);
        return;
      }
      pc.stepAuthDone = true;
    } else if (target.authType === 'password') {
      const ephem = !isJumpStep ? pc.ephemeralPassword : '';
      const ephemEmpty = !isJumpStep && pc.emptyPasswordConfirmed;
      if (ephem === 'wrong') {
        pc.ephemeralPassword = '';
        d.sheet = {
          type: 'pwprompt',
          host: target,
          stepTag,
          password: '',
          showPw: false,
          savePassword: Boolean(pc.rememberPassword && !isJumpStep),
          useEmptyPassword: false,
          error: '认证失败：登录密码不正确，请重试'
        };
        renderSlot(idx);
        return;
      }
      if (!target.hasSavedPassword && !target.emptyPassword && !ephem && !ephemEmpty) {
        d.sheet = {
          type: 'pwprompt',
          host: target,
          stepTag,
          password: '',
          showPw: false,
          savePassword: Boolean(pc.rememberPassword && !isJumpStep),
          useEmptyPassword: false,
          error: ''
        };
        renderSlot(idx);
        return;
      }
      if (ephem && pc.rememberPassword && !isJumpStep) target.hasSavedPassword = true;
      if (!isJumpStep) pc.ephemeralPassword = '';
      pc.stepAuthDone = true;
    } else if (target.authType === 'kbd') {
      d.sheet = {
        type: 'kbi',
        host: target,
        stepTag,
        round: 1,
        v0: '',
        v1: '',
        code: '',
        showSecret: false,
        error: ''
      };
      renderSlot(idx);
      return;
    }
  }

  if (isJumpStep) {
    pc.jumpReady = true;
    pc.stepTrustDone = false;
    pc.stepKeyUnlocked = false;
    pc.stepAuthDone = false;
    advanceConnectPipeline(idx);
    return;
  }

  d.sheet = null;
  d.popover = null;
  d.pendingConnect = null;

  if (pc.intent === 'reconnect' && pc.reconnectConnId) {
    const conn = getConnection(pc.reconnectConnId);
    if (conn) {
      conn.state = 'connected';
      sessions.forEach((s) => {
        if (s.connId === conn.connId) {
          s.history.push({ cmd: '# 已重新建立 SSH 连接', out: '' });
        }
      });
      tunnelInstances.forEach((ti) => {
        if (ti.connId === conn.connId && ti.state === 'disconnected') {
          ti.error = 'SSH 已重连 · 请手动重新启动隧道';
        }
      });
    }
    renderStage();
    return;
  }

  if (pc.host.isQuickAdhoc) {
    pc.host.id = -(nextConnSeq + 100);
  }
  const conn = createLiveConnection(pc.host);
  if (pc.intent === 'sftp') {
    attachSftpToConnection(d, conn, pc.host, pc.sftpPath);
  } else if (pc.intent === 'tunnel') {
    d.tunnelScope = {
      mode: 'conn',
      connId: conn.connId,
      hostId: pc.host.id,
      returnRoute: d.tunnelScope?.returnRoute || 'hosts'
    };
    d.route = 'tunnels';
    if (pc.tunnelRuleId) {
      execStartTunnelOnConn(idx, pc.tunnelRuleId, conn.connId);
    }
  } else {
    attachTerminalToConnection(d, conn, pc.host);
  }
  renderStage();
}

/* ---------------------------------------------------------
 * SSH Tunnel Helpers & Lifecycle
 * --------------------------------------------------------- */
function formatTunnelEndpoint(hostStr, portNum) {
  const h = String(hostStr || '').trim() || '127.0.0.1';
  const p = String(portNum || '').trim();
  const bare = h.startsWith('[') && h.endsWith(']') ? h.slice(1, -1) : h;
  const hostPart = bare.includes(':') ? `[${bare}]` : bare;
  return p ? `${hostPart}:${p}` : hostPart;
}

function formatTunnelCopyAddress(rule) {
  const ep = formatTunnelEndpoint(rule.bindHost, rule.bindPort);
  return rule.type === 'dynamic' ? `socks5://${ep}` : ep;
}

function isLoopbackHost(raw) {
  const clean = String(raw || '').trim().toLowerCase().replace(/^\[|\]$/g, '');
  return clean === '127.0.0.1' || clean === '::1' || clean === 'localhost';
}

function parseTunnelPort(raw) {
  const trimmed = String(raw ?? '').trim();
  if (!trimmed) return { ok: false, reason: 'required' };
  if (!/^\d+$/.test(trimmed)) return { ok: false, reason: 'invalid' };
  const n = Number(trimmed);
  if (!Number.isSafeInteger(n) || n < 1 || n > 65535) return { ok: false, reason: 'invalid' };
  return { ok: true, port: n };
}

function validateTunnelForm(tf) {
  tf.bindError = '';
  tf.targetError = '';
  tf.bindHostInvalid = false;
  tf.bindPortInvalid = false;
  tf.targetHostInvalid = false;
  tf.targetPortInvalid = false;

  const bindHost = String(tf.bindHost || '').trim();
  if (!bindHost) {
    tf.bindHostInvalid = true;
    tf.bindError = '请输入监听地址（默认 127.0.0.1）';
    return false;
  }
  if (tf.type === 'dynamic' && !isLoopbackHost(bindHost)) {
    tf.bindHostInvalid = true;
    tf.bindError = '无认证 SOCKS5 本轮仅允许监听回环地址 (127.0.0.1 / ::1)';
    return false;
  }
  if (tf.type !== 'dynamic' && !tf.allowLan && !isLoopbackHost(bindHost)) {
    tf.bindHostInvalid = true;
    tf.bindError = '默认仅允许回环地址；若需对外监听请先开启「允许非回环监听」';
    return false;
  }

  const bp = parseTunnelPort(tf.bindPort);
  if (!bp.ok) {
    tf.bindPortInvalid = true;
    tf.bindError = bp.reason === 'required' ? '请输入监听端口 (1–65535)' : '监听端口必须是 1–65535 的整数';
    return false;
  }

  if (tf.type !== 'dynamic') {
    const targetHost = String(tf.targetHost || '').trim();
    if (!targetHost) {
      tf.targetHostInvalid = true;
      tf.targetError = tf.type === 'local' ? '请输入服务器侧目标地址' : '请输入手机侧目标地址';
      return false;
    }
    const tp = parseTunnelPort(tf.targetPort);
    if (!tp.ok) {
      tf.targetPortInvalid = true;
      tf.targetError = tp.reason === 'required' ? '请输入目标端口 (1–65535)' : '目标端口必须是 1–65535 的整数';
      return false;
    }
  }
  return true;
}

function getScopedTunnelRules(scope) {
  if (!scope) return [];
  if (scope.mode === 'conn' && scope.connId) {
    return tunnelRules.filter((r) => (
      (scope.hostId > 0 && r.hostId === scope.hostId) ||
      r.ephemeralConnId === scope.connId
    ));
  }
  return tunnelRules.filter((r) => r.hostId === scope.hostId && !r.ephemeralConnId);
}

function getRuleInstanceForScope(ruleId, scope) {
  const list = tunnelInstances.filter((ti) => ti.ruleId === ruleId);
  if (!list.length) return null;
  if (scope?.mode === 'conn' && scope.connId) {
    return list.find((ti) => ti.connId === scope.connId) || null;
  }
  return (
    list.find((ti) => ti.state === 'running' || ti.state === 'starting') ||
    list.find((ti) => ti.state === 'disconnected' || ti.state === 'failed') ||
    list[0]
  );
}

function settleStartingTunnel(instId, rule) {
  const ti = tunnelInstances.find((x) => x.instId === instId);
  if (!ti || ti.state !== 'starting') return;
  ti._timer = null;

  const conn = getConnection(ti.connId);
  if (!conn || conn.state !== 'connected') {
    ti.state = 'disconnected';
    ti.error = 'SSH 连接已断开 · 重连后需手动重新启动';
    renderStage();
    return;
  }

  const portConflict = tunnelInstances.find((other) => {
    if (other.instId === ti.instId) return false;
    if (other.state !== 'running' && other.state !== 'starting') return false;
    const orule = tunnelRules.find((r) => r.id === other.ruleId);
    if (!orule || Number(orule.bindPort) !== Number(rule.bindPort)) return false;
    if (rule.type === 'remote' && orule.type === 'remote') return other.connId === ti.connId;
    if (rule.type !== 'remote' && orule.type !== 'remote') return true;
    return false;
  });

  if (portConflict || Number(rule.bindPort) === 80 || Number(rule.bindPort) === 443) {
    ti.state = 'failed';
    ti.error = `端口 ${rule.bindPort} 已被占用，请更换监听端口`;
    renderStage();
    return;
  }

  if (rule.type === 'remote' && (!isLoopbackHost(rule.bindHost) || Number(rule.bindPort) === 9443)) {
    ti.state = 'failed';
    ti.error = '服务端拒绝远程端口转发 (GatewayPorts / AllowTcpForwarding 受限)';
    renderStage();
    return;
  }

  ti.state = 'running';
  ti.error = '';
  ti.warning = rule.type !== 'dynamic' && Number(rule.targetPort) === 5432
    ? `已监听 ${formatTunnelEndpoint(rule.bindHost, rule.bindPort)} · 目标 ${formatTunnelEndpoint(rule.targetHost, rule.targetPort)} 暂不可达`
    : '';
  renderStage();
}

function execStartTunnelOnConn(idx, ruleId, connId) {
  const rule = tunnelRules.find((r) => r.id === ruleId);
  const conn = getConnection(connId);
  if (!rule || !conn || conn.state !== 'connected') return;

  let ti = tunnelInstances.find((x) => x.ruleId === ruleId && x.connId === connId);
  if (!ti) {
    ti = { instId: `tinst-${nextTunInstSeq++}`, ruleId, connId, state: 'starting', error: '', warning: '', _timer: null };
    tunnelInstances.unshift(ti);
  } else {
    if (ti._timer) clearTimeout(ti._timer);
    ti.state = 'starting';
    ti.error = '';
    ti.warning = '';
  }
  if (typeof setTimeout === 'function') {
    ti._timer = setTimeout(() => settleStartingTunnel(ti.instId, rule), 220);
  }
  renderSlot(idx);
}

function startTunnelRule(idx, ruleId, explicitConnId = null) {
  const d = devices[idx];
  const rule = tunnelRules.find((r) => r.id === ruleId);
  if (!rule) return;

  if (explicitConnId) {
    const conn = getConnection(explicitConnId);
    if (conn && conn.state === 'connected') {
      execStartTunnelOnConn(idx, ruleId, conn.connId);
      return;
    }
    if (conn && conn.state === 'disconnected') {
      showToast(idx, '先重连 SSH，再手动启动隧道');
      return;
    }
  }

  if (d.tunnelScope?.mode === 'conn' && d.tunnelScope.connId) {
    const scopedConn = getConnection(d.tunnelScope.connId);
    if (scopedConn && scopedConn.state === 'connected') {
      execStartTunnelOnConn(idx, ruleId, scopedConn.connId);
      return;
    }
    if (scopedConn && scopedConn.state === 'disconnected') {
      showToast(idx, '先重连 SSH，再手动启动隧道');
      return;
    }
  }

  const host = getHostById(rule.hostId);
  if (!host) return;
  const liveConns = connections.filter((c) => c.hostId === host.id && c.state === 'connected');
  if (liveConns.length > 1) {
    d.sheet = { type: 'tunnelpickconn', ruleId, hostId: host.id };
    renderSlot(idx);
    return;
  }
  if (liveConns.length === 1) {
    execStartTunnelOnConn(idx, ruleId, liveConns[0].connId);
    return;
  }
  startConnectFlow(idx, { host, intent: 'tunnel', tunnelRuleId: ruleId });
}

function stopTunnelInstance(instId) {
  const ti = tunnelInstances.find((x) => x.instId === instId);
  if (!ti) return;
  if (ti._timer) {
    clearTimeout(ti._timer);
    ti._timer = null;
  }
  const connId = ti.connId;
  tunnelInstances = tunnelInstances.filter((x) => x.instId !== instId);
  releaseConnectionIfUnused(connId);
}

function deleteTunnelRuleConfirmed(ruleId) {
  const related = tunnelInstances.filter((ti) => ti.ruleId === ruleId);
  related.forEach((ti) => stopTunnelInstance(ti.instId));
  tunnelRules = tunnelRules.filter((r) => r.id !== ruleId);
}

function clampCursor(d) {
  const len = d.cmdInput.length;
  if (typeof d.cursorPos !== 'number' || Number.isNaN(d.cursorPos)) d.cursorPos = len;
  d.cursorPos = Math.max(0, Math.min(len, d.cursorPos));
}

function insertAtCursor(d, text) {
  clampCursor(d);
  d.cmdInput = d.cmdInput.slice(0, d.cursorPos) + text + d.cmdInput.slice(d.cursorPos);
  d.cursorPos += text.length;
}

function backspaceAtCursor(d) {
  clampCursor(d);
  if (d.cursorPos > 0) {
    d.cmdInput = d.cmdInput.slice(0, d.cursorPos - 1) + d.cmdInput.slice(d.cursorPos);
    d.cursorPos -= 1;
  }
}

/* ---------------------------------------------------------
 * Shared Chrome: Status Bar & 4-Tab Flat Liquid Glass Dock
 * --------------------------------------------------------- */
function renderStatusBar() {
  const hasLive = connections.some((c) => c.state === 'connected');
  return `
    <div class="ios-status">
      <span>20:04</span>
      <div class="ios-island">${hasLive ? '<span class="island-live-dot" title="活动连接"></span>' : ''}</div>
      <div class="ios-status-right">${svg('signal')}${svg('wifi')}${svg('battery')}</div>
    </div>
  `;
}

function renderBottomDock(d) {
  const tabs = [
    ['hosts', '主机', 'server'],
    ['files', '文件', 'folder'],
    ['keys', '密钥', 'key'],
    ['settings', '设置', 'sliders']
  ];
  const activeTab = d.route === 'groups'
    ? (d.groupReturnRoute === 'settings' ? 'settings' : 'hosts')
    : d.route;

  let fabHTML = '';
  if (d.route === 'hosts') {
    fabHTML = `<button type="button" class="dock-fab lg-lens" data-action="open-new-form" aria-label="新建连接" title="新建连接">${svg('plus')}</button>`;
  } else if (d.route === 'files' && d.sftpView === 'browser') {
    const curSf = getSftpSession(d.activeSftpId);
    const curConn = curSf ? getConnection(curSf.connId) : null;
    if (curConn && curConn.state === 'connected') {
      fabHTML = `<button type="button" class="dock-fab lg-lens" data-action="sftp-upload" aria-label="上传文件" title="上传文件到当前目录">${svg('upload')}</button>`;
    }
  } else if (d.route === 'keys') {
    fabHTML = `<button type="button" class="dock-fab lg-lens" data-action="open-key-sheet" aria-label="导入或生成密钥" title="导入或生成密钥">${svg('plus')}</button>`;
  }

  return `
    <div class="dock-vignette"></div>
    <div class="floating-dock-wrap">
      <nav class="dock-capsule lg-lens" aria-label="主导航">
        ${tabs.map(([r, label, ic]) => `
          <button type="button" class="dock-tab ${activeTab === r ? 'active' : ''}" data-nav="${r}">
            ${svg(ic)}<span>${label}</span>
          </button>
        `).join('')}
      </nav>
      ${fabHTML}
    </div>
  `;
}

/* ---------------------------------------------------------
 * Screen 1: Hosts, Live Terminal Sessions & User-Managed Groups
 * --------------------------------------------------------- */
function renderHostsScreen(d) {
  const hasUngrouped = hosts.some((h) => !h.group);
  if (d.filter === '__ungrouped__' && !hasUngrouped) d.filter = '全部';
  if (d.filter !== '全部' && d.filter !== '__ungrouped__' && !hostGroups.includes(d.filter)) {
    d.filter = '全部';
  }

  const filterItems = [
    ['全部', '全部'],
    ...hostGroups.map((g) => [g, g]),
    ...(hasUngrouped ? [['__ungrouped__', '未分组']] : [])
  ];

  const q = d.query.trim().toLowerCase();
  const visible = hosts.filter((h) => {
    const matchGroup = d.filter === '全部'
      ? true
      : d.filter === '__ungrouped__'
        ? !h.group
        : h.group === d.filter;
    const authLabel = formatHostAuthLabel(h);
    const matchQuery = !q || `${h.name} ${h.host} ${h.user} ${h.group || '未分组'} ${authLabel}`.toLowerCase().includes(q);
    return matchGroup && matchQuery;
  });
  const filterTitle = d.filter === '__ungrouped__' ? '未分组' : d.filter;
  const showHostEyebrow = d.filter !== '全部' || Boolean(q);

  return `
    <header class="nav-row">
      <div class="filter-capsule" role="tablist" aria-label="主机分组">
        ${filterItems.map(([val, label]) => `<button type="button" role="tab" aria-selected="${d.filter === val}" class="${d.filter === val ? 'active' : ''}" data-filter="${esc(val)}">${esc(label)}</button>`).join('')}
        <button type="button" class="group-edit-chip" data-action="open-group-manager" aria-label="管理主机分组" title="自定义与管理分组">
          ${svg('edit')}<span>${hostGroups.length ? '分组' : '新建分组'}</span>
        </button>
      </div>
      <div class="nav-actions">
        <button type="button" class="lg-orb-btn" data-action="toggle-search" aria-label="${d.searchOpen ? '关闭搜索' : '搜索主机'}">${svg(d.searchOpen ? 'close' : 'search')}</button>
        <button type="button" class="lg-orb-btn" data-action="quick-ssh-sheet" aria-label="快速 SSH 连接" title="快速直连终端">${svg('bolt')}</button>
      </div>
    </header>

    ${d.searchOpen ? `
      <label class="inline-search">
        ${svg('search')}
        <input type="text" data-search-input placeholder="主机、IP、用户、分组或密钥" value="${esc(d.query)}" autocomplete="off" spellcheck="false">
      </label>
    ` : ''}

    <div class="scroll-body">
      ${sessions.length ? `
        <section class="section-block" aria-label="活动终端">
          <div class="section-eyebrow">
            <span>活动终端</span>
            <span>${sessions.length}</span>
          </div>
          <div class="active-sessions-group">
            ${sessions.map((s) => {
              const st = getSessionConnState(s);
              const rtt = getSessionRtt(s);
              return `
                <div class="live-row">
                  <button type="button" class="live-row-main" data-enter-session="${s.sid}">
                    <span class="status-dot ${st !== 'connected' ? 'warn' : ''}"></span>
                    <span class="live-name">${esc(s.label)}</span>
                    <span class="live-cmd">${esc(st === 'disconnected' ? '连接已中断 · 画面保留' : s.sub)}</span>
                    <span class="live-rtt">${esc(st === 'connected' ? rtt : '重连')}</span>
                  </button>
                  <button type="button" class="quiet-close-btn" data-close-session="${s.sid}" aria-label="关闭终端 ${esc(s.label)}" title="关闭此终端会话">
                    ${svg('close')}
                  </button>
                </div>
              `;
            }).join('')}
          </div>
        </section>
      ` : ''}

      ${tunnelInstances.length ? `
        <section class="section-block" aria-label="活动隧道">
          <div class="section-eyebrow">
            <span>活动隧道</span>
            <span>${tunnelInstances.length}</span>
          </div>
          <div class="active-sessions-group">
            ${tunnelInstances.map((ti) => {
              const rule = tunnelRules.find((r) => r.id === ti.ruleId);
              if (!rule) return '';
              const conn = getConnection(ti.connId);
              const h = conn ? getHost(conn.hostId) : getHost(rule.hostId);
              const dotCls = ti.state === 'running' ? (ti.warning ? 'warn' : '') : ti.state === 'failed' ? 'danger' : 'warn';
              const stateTxt = ti.state === 'running' ? (ti.warning ? '目标不可达' : '运行中') : ti.state === 'starting' ? '启动中' : ti.state === 'disconnected' ? '已断开' : '失败';
              const typeCode = rule.type === 'local' ? 'L' : rule.type === 'remote' ? 'R' : 'D';
              return `
                <div class="live-row">
                  <button type="button" class="live-row-main" data-open-conn-tunnels="${esc(ti.connId)}" data-open-host-tunnels="${rule.hostId}">
                    <span class="status-dot ${dotCls}"></span>
                    <span class="live-name">${esc(rule.name || formatTunnelEndpoint(rule.bindHost, rule.bindPort))}</span>
                    <span class="live-cmd">${esc(`${typeCode} ${formatTunnelEndpoint(rule.bindHost, rule.bindPort)} · ${h.name}`)}</span>
                    <span class="live-rtt">${esc(stateTxt)}</span>
                  </button>
                  <button type="button" class="quiet-close-btn" data-stop-tunnel-inst="${esc(ti.instId)}" aria-label="停止隧道" title="停止此隧道">
                    ${svg('close')}
                  </button>
                </div>
              `;
            }).join('')}
          </div>
        </section>
      ` : ''}

      <section class="section-block" aria-label="主机列表">
        ${showHostEyebrow ? `
          <div class="section-eyebrow">
            <span>${esc(q ? '筛选结果' : filterTitle)}</span>
            <span>${visible.length}</span>
          </div>
        ` : ''}
        ${visible.length ? `
          <div class="surface-group">
            ${visible.map((h) => {
              const hostConns = connections.filter((c) => c.hostId === h.id && c.state === 'connected');
              const isOnline = hostConns.length > 0;
              const trustState = getHostTrustState(h);
              const isWarn = trustState === 'mismatch';
              const jumpHost = h.jumpHostId ? getHostById(h.jumpHostId) : null;
              const metaParts = [
                `${h.user}@${h.host}${h.port !== 22 ? ':' + h.port : ''}`,
                d.filter === '全部' ? (h.group || '未分组') : null,
                formatHostAuthLabel(h),
                jumpHost ? `经 ${jumpHost.name}` : null
              ].filter(Boolean);
              return `
                <div class="host-row">
                  <button type="button" class="host-row-tap" data-connect-host="${h.id}">
                    <span class="host-glyph ${isOnline ? 'is-active' : isWarn ? 'is-warn' : ''}">
                      ${svg(isWarn ? 'alert' : isOnline ? 'terminal' : 'server')}
                    </span>
                    <span class="host-meta">
                      <span class="host-title-line">
                        <strong>${esc(h.name)}</strong>
                        ${hostConns.length > 1 ? `<span class="soft-badge">×${hostConns.length} 连接</span>` : ''}
                        ${trustState === 'untrusted' ? `<span class="soft-badge accent">新主机</span>` : ''}
                        ${isWarn ? `<span class="soft-badge warn">密钥变更</span>` : ''}
                      </span>
                      <span class="host-sub-line">${esc(metaParts.join(' · '))}</span>
                    </span>
                    ${isOnline ? `<span class="live-rtt">${esc(hostConns[0].rtt)}</span>` : ''}
                  </button>
                  <button type="button" class="row-trailing-btn" data-host-menu="${h.id}" aria-label="管理 ${esc(h.name)}" title="编辑、调组或连接">
                    ${svg('more')}
                  </button>
                </div>
              `;
            }).join('')}
          </div>
        ` : `
          <div class="surface-group empty-state-box">
            无匹配主机
          </div>
        `}
      </section>
    </div>

    ${renderBottomDock(d)}
  `;
}

function renderGroupsManagerScreen(d) {
  const backLabelMap = { hosts: '主机', form: '新建连接', settings: '设置' };
  const backLabel = backLabelMap[d.groupReturnRoute] || '主机';
  const ungroupedCount = hosts.filter((h) => !h.group).length;

  return `
    <header class="nav-row">
      <button type="button" class="text-btn muted nav-back-btn" data-action="close-group-manager">
        ${svg('back')}<span>${backLabel}</span>
      </button>
      <strong class="page-title-sub">主机分组</strong>
      <span class="soft-badge muted">${hostGroups.length} 组</span>
    </header>

    <div class="scroll-body">
      <div class="group-add-bar">
        <input type="text" data-new-group-input value="${esc(d.groupDraft || '')}" placeholder="输入新分组名称（如 香港边缘 / GPU）" autocomplete="off" spellcheck="false">
        <button type="button" class="group-add-btn" data-action="add-host-group">${svg('plus')}<span>添加</span></button>
      </div>
      <div class="form-helper-slot" data-group-error-slot role="alert">${esc(d.groupError || '')}</div>

      <section class="section-block" aria-label="自定义分组列表">
        <div class="section-eyebrow">
          <span>自定义分组</span>
          <span>点击名称可重命名 · 支持排序</span>
        </div>

        ${hostGroups.length ? `
          <div class="surface-group">
            ${hostGroups.map((g, gIdx) => {
              const count = hosts.filter((h) => h.group === g).length;
              const isEditing = d.editingGroupIdx === gIdx;
              return `
                <div class="group-manage-row">
                  ${isEditing ? `
                    <div class="group-rename-row">
                      <input type="text" class="group-rename-input" data-rename-group-input value="${esc(d.editingGroupValue)}" aria-label="重命名分组" autocomplete="off">
                      <button type="button" class="group-save-btn" data-group-save="${gIdx}">保存</button>
                      <button type="button" class="text-btn muted" data-action="cancel-group-edit">取消</button>
                    </div>
                  ` : `
                    <button type="button" class="group-row-main" data-group-edit="${gIdx}" title="点击重命名分组">
                      <strong>${esc(g)}</strong>
                      <span class="soft-badge muted">${count} 台主机</span>
                    </button>
                    <div class="group-row-actions">
                      <button type="button" class="group-icon-btn" data-group-move="-1" data-group-idx="${gIdx}" ${gIdx === 0 ? 'disabled' : ''} aria-label="上移 ${esc(g)}" title="上移">${svg('up')}</button>
                      <button type="button" class="group-icon-btn" data-group-move="1" data-group-idx="${gIdx}" ${gIdx === hostGroups.length - 1 ? 'disabled' : ''} aria-label="下移 ${esc(g)}" title="下移">${svg('down')}</button>
                      <button type="button" class="group-icon-btn" data-group-edit="${gIdx}" aria-label="重命名 ${esc(g)}" title="重命名">${svg('edit')}</button>
                      <button type="button" class="group-icon-btn danger" data-group-delete="${gIdx}" aria-label="删除分组 ${esc(g)}" title="删除分组">${svg('trash')}</button>
                    </div>
                  `}
                </div>
              `;
            }).join('')}
          </div>
        ` : `
          <div class="surface-group empty-state-box">
            暂无自定义分组，在上方输入名称即可创建
          </div>
        `}
      </section>

      <section class="section-block" aria-label="默认未分组">
        <div class="surface-group">
          <div class="form-row">
            <span class="form-label">未分组</span>
            <span class="soft-badge muted">${ungroupedCount} 台主机</span>
          </div>
        </div>
        <div class="quiet-section-label">删除分组不会移除主机，原分组下的主机将自动归入「未分组」。</div>
      </section>
    </div>

    ${renderBottomDock(d)}
  `;
}

/* ---------------------------------------------------------
 * Screen 2: Terminal (Pure CLI/TUI Focus, Vernier Dial, Dual-Row)
 * --------------------------------------------------------- */
function formatYamlSyntaxWithCursor(rawLine, isCurLine, curCol) {
  const len = rawLine.length;
  if (!isCurLine) {
    const colonIdx = rawLine.indexOf(':');
    if (colonIdx > -1 && !rawLine.trimStart().startsWith('-')) {
      return `<span class="t-cyan">${esc(rawLine.slice(0, colonIdx + 1))}</span>${esc(rawLine.slice(colonIdx + 1))}`;
    }
    if (rawLine.trimStart().startsWith('-')) {
      return `<span class="t-amber">${esc(rawLine)}</span>`;
    }
    return esc(rawLine);
  }
  const c = Math.max(0, Math.min(len, curCol ?? 0));
  const before = rawLine.slice(0, c);
  const ch = c < len ? rawLine[c] : ' ';
  const after = c < len ? rawLine.slice(c + 1) : '';
  return `${esc(before)}<span class="term-block-caret">${esc(ch)}</span>${esc(after)}`;
}

function renderPromptCommandWithCursor(d) {
  clampCursor(d);
  const cmd = d.cmdInput;
  if (!cmd.length) {
    return `<span class="term-block-caret">&nbsp;</span>`;
  }
  const c = d.cursorPos;
  const before = cmd.slice(0, c);
  const ch = c < cmd.length ? cmd[c] : ' ';
  const after = c < cmd.length ? cmd.slice(c + 1) : '';
  return `<span class="term-rendered-cmd">${esc(before)}<span class="term-block-caret">${ch === ' ' ? '&nbsp;' : esc(ch)}</span>${esc(after)}</span>`;
}

function renderTerminalContent(d, sess, host) {
  if (sess.mode === 'tui') {
    const curLine = Math.max(1, Math.min(NVIM_RAW_LINES.length, sess.nvimLine || 6));
    const lineStr = NVIM_RAW_LINES[curLine - 1] || '';
    const curCol = Math.max(0, Math.min(lineStr.length, sess.nvimCol ?? 10));

    return `
      <div class="tui-screen">
        <div class="tui-editor">
          ${NVIM_RAW_LINES.map((raw, idx) => {
            const ln = idx + 1;
            const isCur = ln === curLine;
            return `<div class="tui-row ${isCur ? 'active-line' : ''}" data-nvim-line="${ln}"><span class="tui-ln">${ln}</span><span class="tui-code">${formatYamlSyntaxWithCursor(raw, isCur, curCol)}</span></div>`;
          }).join('')}
        </div>
        <div class="tui-nvim-bar">
          <span><span class="nvim-mode ${sess.nvimInsert ? 'insert' : ''}">${sess.nvimInsert ? 'INSERT' : 'NORMAL'}</span> compose.yaml</span>
          <span class="t-muted">utf-8 · ${curLine}:${curCol + 1}</span>
        </div>
        <div class="tui-tmux-bar">
          <span>[oxide] <span class="tui-tmux-active">0:nvim*</span>  1:logs-  2:psql</span>
          <span>84×26 · ${esc(getSessionRtt(sess))}</span>
        </div>
      </div>
    `;
  }

  return `
    <div class="term-canvas" data-action="focus-term-input">
      <p class="term-line"><span class="t-green">${esc(host.user)}@${esc(host.name)}</span>:<span class="t-blue">${esc(sess.cwd || '/srv/oxide-api')}</span>$ docker compose ps</p>
      <p class="term-line pre t-muted">SERVICE      STATE       PORTS</p>
      <p class="term-line pre">oxide-api    <span class="t-green">Up 6 days</span>   127.0.0.1:8080-&gt;8080/tcp</p>
      <p class="term-line pre">postgres     <span class="t-green">Up 6 days</span>   10.0.4.99:5432</p>
      <p class="term-line pre">redis        <span class="t-green">Up 6 days</span>   127.0.0.1:6379</p>

      <p class="term-line term-cmd-gap"><span class="t-green">${esc(host.user)}@${esc(host.name)}</span>:<span class="t-blue">${esc(sess.cwd || '/srv/oxide-api')}</span>$ journalctl -u oxide-api -n 2 --no-pager</p>
      <p class="term-line"><span class="t-muted">20:03:41</span> <span class="t-amber">WARN</span>  slow query 142ms conn=pg_pool_03</p>
      <p class="term-line"><span class="t-muted">20:04:02</span> <span class="t-green">INFO</span>  healthcheck 200 OK (1.1ms)</p>

      ${sess.history.map((item) => `
        <p class="term-line term-cmd-gap"><span class="t-green">${esc(host.user)}@${esc(host.name)}</span>:<span class="t-blue">${esc(sess.cwd || '/srv/oxide-api')}</span>$ ${esc(item.cmd)}</p>
        ${item.out ? `<p class="term-line">${esc(item.out)}</p>` : ''}
      `).join('')}

      <div class="term-prompt-wrap" data-action="focus-term-input">
        <span class="t-green">${esc(host.user)}@${esc(host.name)}</span>:<span class="t-blue">${esc(sess.cwd || '/srv/oxide-api')}</span>$ <span data-cursor-host>${renderPromptCommandWithCursor(d)}</span>
        <input type="text" class="term-hidden-input" data-hidden-shell-input value="${esc(d.cmdInput)}" aria-label="终端命令输入" autocomplete="off" autocapitalize="off" spellcheck="false">
      </div>
    </div>
  `;
}

function renderSoftKeyboard() {
  const r1 = ['q', 'w', 'e', 'r', 't', 'y', 'u', 'i', 'o', 'p'];
  const r2 = ['a', 's', 'd', 'f', 'g', 'h', 'j', 'k', 'l'];
  const r3 = ['z', 'x', 'c', 'v', 'b', 'n', 'm'];
  return `
    <div class="sys-keyboard" aria-label="系统键盘">
      <div class="sys-kb-row">
        ${r1.map((k) => `<button type="button" class="sys-key" data-vk="${k}">${k}</button>`).join('')}
      </div>
      <div class="sys-kb-row row-mid">
        ${r2.map((k) => `<button type="button" class="sys-key" data-vk="${k}">${k}</button>`).join('')}
      </div>
      <div class="sys-kb-row">
        <button type="button" class="sys-key fn" data-vk="SHIFT" aria-label="大写锁定">⇧</button>
        ${r3.map((k) => `<button type="button" class="sys-key" data-vk="${k}">${k}</button>`).join('')}
        <button type="button" class="sys-key fn" data-vk="BACKSPACE" aria-label="退格">⌫</button>
      </div>
      <div class="sys-kb-row">
        <button type="button" class="sys-key fn" data-vk="-">123</button>
        <button type="button" class="sys-key space" data-space-scrub title="单击空格 · 左右滑动移动光标">space</button>
        <button type="button" class="sys-key enter" data-vk="ENTER">return</button>
      </div>
    </div>
  `;
}

function renderTerminalScreen(d) {
  const sess = getSession(d.activeSid) || {
    sid: 999,
    connId: '',
    hostId: d.hostId,
    label: getHost(d.hostId).name,
    sub: 'bash',
    cwd: '/srv/oxide-api',
    mode: 'shell',
    nvimInsert: false,
    nvimLine: 6,
    nvimCol: 12,
    history: []
  };
  const host = getHost(sess.hostId);
  const sessState = getSessionConnState(sess);
  const idx = Math.max(0, sessions.findIndex((s) => s.sid === sess.sid)) + 1;
  const total = Math.max(1, sessions.length);
  const hwMode = document.body.classList.contains('hw-kb-mode');
  const showSoftKb = d.kbOpen && !hwMode;

  const ctrlClass = d.ctrlState === 2 ? 'locked' : d.ctrlState === 1 ? 'armed' : '';
  const altClass = d.altState === 2 ? 'locked' : d.altState === 1 ? 'armed' : '';

  return `
    <header class="term-topbar">
      <button type="button" class="term-icon-btn" data-nav="hosts" aria-label="返回主机列表" title="返回主机列表（连接保持运行）">
        ${svg('back')}
      </button>

      <button type="button" class="term-session-pill" data-action="toggle-session-pop" aria-expanded="${d.popover === 'sessions'}">
        <span class="status-dot ${sessState === 'connected' ? '' : 'warn'}"></span>
        <strong>${esc(host.name)}</strong>
        <span class="session-counter">${idx}/${total}${svg('down')}</span>
      </button>

      <div class="term-right-group">
        <button type="button" class="term-icon-btn ${sess.mode === 'tui' ? 'active' : ''}" data-action="toggle-tui" aria-label="切换 Shell 与全屏 TUI" title="切换普通 Shell / 全屏终端演示">
          ${svg('code')}
        </button>
        <button type="button" class="term-icon-btn" data-action="toggle-more-pop" aria-label="终端更多操作">
          ${svg('more')}
        </button>
      </div>
    </header>

    ${sessState === 'disconnected' ? `
      <div class="term-state-bar">
        <span>连接已中断 · 终端画面已保留</span>
        <div class="inline-btn-pair">
          <button type="button" class="mini-pill-btn" data-reconnect-conn="${esc(sess.connId)}">重连</button>
          <button type="button" class="mini-pill-btn" data-close-session="${sess.sid}">关闭</button>
        </div>
      </div>
    ` : ''}

    ${renderTerminalContent(d, sess, host)}

    ${d.pasteGuard ? `
      <div class="paste-guard lg-lens-elevated">
        <div class="paste-guard-head">
          <span>多行剪贴板 · 确认后插入且不自动回车</span>
          <div class="inline-btn-pair">
            <button type="button" class="text-btn muted" data-action="cancel-paste">取消</button>
            <button type="button" class="text-btn accent" data-action="confirm-paste">插入</button>
          </div>
        </div>
        <pre>systemctl restart oxide-api
journalctl -u oxide-api -n 20 --no-pager</pre>
      </div>
    ` : ''}

    <div class="term-keybar lg-lens" role="toolbar" aria-label="终端快捷栏">
      <div class="keybar-row">
        <button type="button" class="k-btn" data-tkey="Esc">Esc</button>
        <button type="button" class="k-btn" data-tkey="Tab">Tab</button>
        <button type="button" class="k-btn ${ctrlClass}" data-mod="ctrl" title="单击单次，双击锁定">Ctrl</button>
        <button type="button" class="k-btn ${altClass}" data-mod="alt" title="单击单次，双击锁定">Alt</button>

        ${!hwMode ? `
          <div class="vernier-dial" data-scrub-pad title="左右或上下拨动刻度定位光标">
            <button type="button" class="scrub-step-btn" data-cursor-step="-1" aria-label="光标左移">‹</button>
            <div class="vernier-scale"></div>
            <button type="button" class="scrub-step-btn" data-cursor-step="1" aria-label="光标右移">›</button>
          </div>
          <button type="button" class="k-btn ${d.twoRows ? 'armed' : ''}" data-action="toggle-two-rows" aria-label="${d.twoRows ? '收起扩展按键行' : '展开双行按键'}" aria-pressed="${d.twoRows}" title="${d.twoRows ? '收起扩展行' : '展开双行'}">
            ${svg('rows')}
          </button>
          <button type="button" class="k-btn ${d.kbOpen ? 'armed' : ''}" data-action="toggle-kb" aria-label="${d.kbOpen ? '收起软键盘' : '展开软键盘'}">
            ${svg(d.kbOpen ? 'kbHide' : 'keyboard')}
          </button>
        ` : `
          <button type="button" class="k-btn" data-action="trigger-paste">粘贴</button>
        `}
      </div>

      ${!hwMode && d.twoRows ? `
        <div class="keybar-row">
          <div class="key-group-scroll">
            <button type="button" class="k-btn" data-tkey="↑">↑</button>
            <button type="button" class="k-btn" data-tkey="↓">↓</button>
            <button type="button" class="k-btn" data-tkey="←">←</button>
            <button type="button" class="k-btn" data-tkey="→">→</button>
            <button type="button" class="k-btn" data-tkey="|">|</button>
            <button type="button" class="k-btn" data-tkey="/">/</button>
            <button type="button" class="k-btn" data-tkey="-">-</button>
            <button type="button" class="k-btn" data-tkey=":">:</button>
            <button type="button" class="k-btn" data-tkey="_">_</button>
            <button type="button" class="k-btn" data-chord="^C">^C</button>
            <button type="button" class="k-btn" data-chord="^B">^B</button>
            <button type="button" class="k-btn" data-tkey="Home">Home</button>
            <button type="button" class="k-btn" data-tkey="End">End</button>
          </div>
          <button type="button" class="k-btn" data-action="trigger-paste">粘贴</button>
        </div>
      ` : ''}
    </div>

    ${showSoftKb ? renderSoftKeyboard() : ''}

    ${d.popover === 'sessions' ? `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <div class="top-popover lg-lens-elevated" role="dialog" aria-label="活动会话切换">
        ${sessions.map((s) => {
          const st = getSessionConnState(s);
          return `
            <div class="pop-session-item ${s.sid === sess.sid ? 'current' : ''}">
              <span class="status-dot ${st === 'connected' ? '' : 'warn'}"></span>
              <button type="button" class="pop-session-tap" data-switch-sid="${s.sid}">
                <strong>${esc(s.label)}</strong>
                <small>${esc(s.connId)} · ${esc(st === 'connected' ? s.sub : '连接已中断')}</small>
              </button>
              <button type="button" class="quiet-close-btn" data-close-session="${s.sid}" aria-label="关闭终端 ${esc(s.label)}" title="仅关闭此终端">${svg('close')}</button>
            </div>
          `;
        }).join('')}
        <div class="pop-actions-row">
          <button type="button" data-action="dup-shell">${svg('plus')}同连接新终端</button>
          <button type="button" data-action="new-conn-shell">${svg('bolt')}新建独立连接</button>
        </div>
      </div>
    ` : ''}

    ${d.popover === 'more' ? `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <div class="top-popover lg-lens-elevated" role="menu" aria-label="终端操作">
        <div class="pop-actions-row first">
          <button type="button" data-action="toggle-tui">${sess.mode === 'tui' ? 'Shell 视图' : '全屏 TUI 演示'}</button>
          <button type="button" data-action="sim-disconnect">模拟闪断</button>
        </div>
        <div class="pop-actions-row">
          <button type="button" data-action="open-term-tunnels">${svg('tunnel')}端口隧道${(() => { const n = sess.connId ? getConnConsumers(sess.connId).tunnels.length : 0; return n ? ` (${n})` : ''; })()}</button>
          <button type="button" data-action="trigger-paste">粘贴保护预览</button>
        </div>
        <div class="pop-actions-row">
          <button type="button" data-close-session="${sess.sid}">关闭此终端</button>
        </div>
        ${sess.connId ? `
          <div class="pop-actions-row">
            <button type="button" class="danger" data-confirm-disconnect-conn="${esc(sess.connId)}">断开整条连接 (${esc(sess.connId)})</button>
          </div>
        ` : ''}
      </div>
    ` : ''}
  `;
}

/* ---------------------------------------------------------
 * Screen 3: Dedicated '文件' Tab (SFTP Locations Hub + Directory Browser)
 * --------------------------------------------------------- */
function renderTransferStrip(sf) {
  if (!sf || !sf.transfer) return '';
  const tr = sf.transfer;
  const progRatio = Math.max(0, Math.min(1, tr.pct / 100)).toFixed(2);
  return `
    <div class="transfer-lens lg-lens-elevated" role="status">
      <div class="transfer-top">
        <strong>${esc(tr.dir)} ${esc(tr.name)}</strong>
        <span class="transfer-meta">
          <span>${tr.interrupted ? `${tr.pct}% · 传输中断` : `${tr.pct}% · ${esc(tr.speed)}`}</span>
          ${tr.interrupted && getConnection(sf.connId)?.state === 'connected' ? `<button type="button" class="text-btn muted" data-restart-sftp-transfer="${esc(sf.sftpId)}">重新开始</button>` : ''}
          <button type="button" class="text-btn muted" data-cancel-sftp-transfer="${esc(sf.sftpId)}">${tr.interrupted ? '移除' : '取消'}</button>
        </span>
      </div>
      <div class="progress-track"><div class="progress-fill" style="--prog:${progRatio}"></div></div>
    </div>
  `;
}

function renderSftpHubView(d) {
  const q = (d.sftpQuery || '').trim().toLowerCase();

  const openSftpItems = sftpSessions.filter((sf) => {
    const h = getHost(sf.hostId);
    return !q || `${h.name} ${h.host} ${sf.path} ${sf.connId}`.toLowerCase().includes(q);
  });

  const openSftpConnIds = new Set(sftpSessions.map((sf) => sf.connId));
  const reusableConns = connections.filter((c) => {
    if (c.state !== 'connected' || openSftpConnIds.has(c.connId)) return false;
    const h = getHost(c.hostId);
    return !q || `${h.name} ${h.host} ${c.connId}`.toLowerCase().includes(q);
  });

  const busyHostIds = new Set([
    ...sftpSessions.map((sf) => sf.hostId),
    ...reusableConns.map((c) => c.hostId)
  ]);
  const idleHosts = hosts.filter((h) => !busyHostIds.has(h.id) && (!q || `${h.name} ${h.host} ${h.user}`.toLowerCase().includes(q)));
  const cached = localStageFiles.filter((f) => !q || `${f.name} ${f.source}`.toLowerCase().includes(q));
  const anyTransferSf = sftpSessions.find((sf) => sf.transfer) || null;

  return `
    <header class="nav-row">
      <span class="page-title-inline">文件</span>
      <div class="nav-actions">
        <button type="button" class="lg-orb-btn" data-action="toggle-sftp-search" aria-label="${d.sftpSearchOpen ? '关闭筛选' : '搜索位置或文件'}">${svg(d.sftpSearchOpen ? 'close' : 'search')}</button>
        <button type="button" class="lg-orb-btn" data-action="quick-sftp-sheet" aria-label="快速 SFTP 连接" title="快速 SFTP 连接">${svg('bolt')}</button>
      </div>
    </header>

    ${d.sftpSearchOpen ? `
      <label class="inline-search">
        ${svg('search')}
        <input type="text" data-sftp-search-input placeholder="筛选主机目录、连接或暂存文件" value="${esc(d.sftpQuery)}" autocomplete="off" spellcheck="false">
      </label>
    ` : ''}

    <div class="scroll-body ${anyTransferSf ? 'with-transfer' : ''}">
      ${openSftpItems.length ? `
        <section class="section-block" aria-label="活动 SFTP 会话">
          <div class="section-eyebrow">
            <span>已打开 SFTP</span>
            <span>${openSftpItems.length}</span>
          </div>
          <div class="active-sessions-group">
            ${openSftpItems.map((sf) => {
              const h = getHost(sf.hostId);
              const conn = getConnection(sf.connId);
              const isDisc = !conn || conn.state !== 'connected';
              const termsCount = conn ? sessions.filter((s) => s.connId === conn.connId).length : 0;
              const badgeCls = isDisc ? 'warn' : (termsCount > 0 ? 'accent' : '');
              const badgeTxt = isDisc ? '连接已断开' : (termsCount > 0 ? '复用连接' : '已连接');
              const subTxt = isDisc
                ? `${sf.path} · ${sf.connId} · 连接已中断`
                : `${sf.path} · ${conn.connId} · ${conn.rtt}`;
              return `
                <div class="host-row">
                  <button type="button" class="host-row-tap" data-enter-sftp="${esc(sf.sftpId)}">
                    <span class="host-glyph ${isDisc ? 'is-warn' : 'is-active'}">${svg(isDisc ? 'alert' : 'folder')}</span>
                    <span class="host-meta">
                      <span class="host-title-line">
                        <strong>${esc(h.name)}</strong>
                        <span class="soft-badge ${badgeCls}">${badgeTxt}</span>
                      </span>
                      <span class="host-sub-line">${esc(subTxt)}</span>
                    </span>
                  </button>
                  <button type="button" class="quiet-close-btn" data-close-sftp="${esc(sf.sftpId)}" title="仅关闭此 SFTP 会话" aria-label="关闭 ${esc(h.name)} SFTP">
                    ${svg('close')}
                  </button>
                </div>
              `;
            }).join('')}
          </div>
        </section>
      ` : ''}

      ${reusableConns.length ? `
        <section class="section-block" aria-label="可复用活动连接">
          <div class="section-eyebrow">
            <span>可复用连接</span>
            <span>${reusableConns.length}</span>
          </div>
          <div class="surface-group">
            ${reusableConns.map((c) => {
              const h = getHost(c.hostId);
              return `
                <div class="host-row">
                  <button type="button" class="host-row-tap" data-reuse-conn-sftp="${esc(c.connId)}">
                    <span class="host-glyph is-active">${svg('folder')}</span>
                    <span class="host-meta">
                      <span class="host-title-line">
                        <strong>${esc(h.name)}</strong>
                        <span class="soft-badge accent">复用连接</span>
                      </span>
                      <span class="host-sub-line">${esc(h.defaultPath || '/')} · ${esc(c.connId)} · 免重复认证</span>
                    </span>
                    <span class="row-chevron">${svg('chevron')}</span>
                  </button>
                </div>
              `;
            }).join('')}
          </div>
        </section>
      ` : ''}

      <section class="section-block" aria-label="开启 SFTP">
        <div class="section-eyebrow">
          <span>主机列表</span>
          <span>${idleHosts.length}</span>
        </div>
        ${idleHosts.length ? `
          <div class="surface-group">
            ${idleHosts.map((h) => {
              const trustState = getHostTrustState(h);
              const isWarn = trustState === 'mismatch';
              return `
                <div class="host-row">
                  <button type="button" class="host-row-tap" data-open-sftp-host="${h.id}">
                    <span class="host-glyph ${isWarn ? 'is-warn' : ''}">${svg(isWarn ? 'alert' : 'folder')}</span>
                    <span class="host-meta">
                      <span class="host-title-line">
                        <strong>${esc(h.name)}</strong>
                        ${trustState === 'untrusted' ? `<span class="soft-badge accent">新主机</span>` : ''}
                        ${isWarn ? `<span class="soft-badge warn">密钥变更</span>` : ''}
                      </span>
                      <span class="host-sub-line">${esc(h.user)}@${esc(h.host)}${h.port !== 22 ? ':' + h.port : ''} · ${esc(formatHostAuthLabel(h))}</span>
                    </span>
                    <span class="row-chevron">${svg('chevron')}</span>
                  </button>
                </div>
              `;
            }).join('')}
          </div>
        ` : `
          <div class="surface-group empty-state-box">
            所有主机均已有连接
          </div>
        `}
      </section>

      ${cached.length ? `
        <section class="section-block" aria-label="本地暂存">
          <div class="section-eyebrow">
            <span>本地暂存</span>
            <span>${cached.length}</span>
          </div>
          <div class="surface-group">
            ${cached.map((f) => `
              <div class="file-item">
                <button type="button" class="file-main-tap" data-stage-preview="${esc(f.name)}">
                  <span class="file-icon is-file">${svg('file')}</span>
                  <span class="file-info">
                    <strong>${esc(f.name)}</strong>
                    <small>${esc(f.source)} · ${esc(f.time)}</small>
                  </span>
                </button>
                <span class="file-size-col">${esc(f.size)}</span>
                <button type="button" class="row-trailing-btn" data-share-local="${esc(f.name)}" title="导出或分享" aria-label="分享 ${esc(f.name)}">
                  ${svg('share')}
                </button>
              </div>
            `).join('')}
          </div>
        </section>
      ` : ''}
    </div>

    ${renderTransferStrip(anyTransferSf)}
    ${renderBottomDock(d)}
  `;
}

function renderSftpBrowserView(d) {
  const curSf = getSftpSession(d.activeSftpId);
  if (!curSf) {
    d.sftpView = 'hub';
    return renderSftpHubView(d);
  }
  const host = getHost(curSf.hostId);
  const conn = getConnection(curSf.connId);
  const isDisconnected = !conn || conn.state !== 'connected';
  const termsOnConn = conn ? sessions.filter((s) => s.connId === conn.connId).length : 0;

  const currentPath = FILE_TREE[curSf.path] ? curSf.path : (FILE_TREE[d.sftpPath] ? d.sftpPath : (host.defaultPath || '/srv/oxide-api'));
  curSf.path = currentPath;
  d.sftpPath = currentPath;
  const rootBase = currentPath.startsWith('/var/log/nginx')
    ? '/var/log/nginx'
    : currentPath.startsWith('/home/ubuntu')
      ? '/home/ubuntu'
      : '/srv/oxide-api';

  const rawEntries = FILE_TREE[currentPath] || FILE_TREE['/srv/oxide-api'];
  const entries = rawEntries.filter((e) => d.showDotfiles || !e.hidden);
  const segments = currentPath.split('/').filter(Boolean);

  const badgeCls = isDisconnected ? 'warn' : (termsOnConn > 0 ? 'accent' : 'muted');
  const badgeText = isDisconnected
    ? '连接已断开'
    : (termsOnConn > 0 ? `复用连接 · ${conn.connId}` : `已连接 · ${conn.connId}`);

  return `
    <header class="nav-row">
      <button type="button" class="text-btn muted nav-back-btn" data-action="sftp-back-hub">
        ${svg('back')}<span>位置</span>
      </button>

      <button type="button" class="sftp-mount-pill" data-action="toggle-sftp-pop" aria-expanded="${d.popover === 'sftp-hosts'}">
        <span class="status-dot ${isDisconnected ? 'warn' : ''}"></span>
        <strong>${esc(host.name)}</strong>
        ${svg('down')}
      </button>

      <div class="nav-actions">
        <button type="button" class="dotfile-pill ${d.showDotfiles ? 'active' : ''}" data-action="toggle-dotfiles" aria-label="切换显示隐藏文件" title="显示隐藏文件">.*</button>
        <button type="button" class="lg-orb-btn" data-action="toggle-sftp-more-pop" aria-label="SFTP 连接操作" title="连接与会话操作">${svg('more')}</button>
      </div>
    </header>

    ${isDisconnected ? `
      <div class="sftp-state-bar" role="status">
        <span>连接已断开 · 当前为断线前快照</span>
        <div class="inline-btn-pair">
          <button type="button" class="sftp-state-btn" data-reconnect-conn="${esc(curSf.connId)}">重连</button>
          <button type="button" class="sftp-state-btn" data-close-sftp="${esc(curSf.sftpId)}">关闭</button>
        </div>
      </div>
    ` : ''}

    <div class="crumb-bar">
      <div class="crumbs" aria-label="目录路径">
        <button type="button" data-sftp-cd="${esc(rootBase)}" ${isDisconnected ? 'disabled' : ''}>/</button>
        ${segments.map((seg, idx) => {
          const candidate = '/' + segments.slice(0, idx + 1).join('/');
          const target = FILE_TREE[candidate] ? candidate : rootBase;
          return `<span>/</span><button type="button" data-sftp-cd="${esc(target)}" ${isDisconnected ? 'disabled' : ''}>${esc(seg)}</button>`;
        }).join('')}
      </div>
      <span class="soft-badge ${badgeCls}">${esc(badgeText)}</span>
    </div>

    <div class="scroll-body ${curSf.transfer ? 'with-transfer' : ''}">
      <div class="surface-group">
        ${entries.map((item) => `
          <div class="file-item">
            <button type="button" class="file-main-tap" data-file-tap="${esc(item.name)}" data-file-type="${item.type}" ${isDisconnected ? 'disabled' : ''}>
              <span class="file-icon ${item.type === 'file' ? 'is-file' : ''}">
                ${svg(item.type === 'file' ? 'file' : 'folder')}
              </span>
              <span class="file-info">
                <strong>${esc(item.name)}</strong>
                <small>${esc(item.perm)} · ${esc(item.meta)}</small>
              </span>
            </button>
            ${item.size ? `<span class="file-size-col">${esc(item.size)}</span>` : ''}
            ${item.type === 'file' ? `
              <button type="button" class="row-trailing-btn" data-download-file="${esc(item.name)}" ${isDisconnected ? 'disabled' : ''} aria-label="下载 ${esc(item.name)}" title="下载到本地暂存">
                ${svg('download')}
              </button>
            ` : `<span class="row-chevron">${svg('chevron')}</span>`}
          </div>
        `).join('')}
      </div>
    </div>

    ${d.popover === 'sftp-hosts' ? `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <div class="top-popover lg-lens-elevated" role="dialog" aria-label="切换 SFTP 会话">
        ${sftpSessions.map((sf) => {
          const h = getHost(sf.hostId);
          const c = getConnection(sf.connId);
          const disc = !c || c.state !== 'connected';
          const shared = c ? sessions.some((s) => s.connId === c.connId) : false;
          return `
            <div class="pop-session-item ${sf.sftpId === curSf.sftpId ? 'current' : ''}">
              <span class="status-dot ${disc ? 'warn' : ''}"></span>
              <button type="button" class="pop-session-tap" data-enter-sftp="${esc(sf.sftpId)}">
                <strong>${esc(h.name)}</strong>
                <small>${esc(sf.path)} · ${esc(sf.connId)} · ${disc ? '已断开' : (shared ? '复用连接' : '已连接')}</small>
              </button>
              <button type="button" class="quiet-close-btn" data-close-sftp="${esc(sf.sftpId)}" aria-label="关闭 ${esc(h.name)} SFTP" title="仅关闭此 SFTP">${svg('close')}</button>
            </div>
          `;
        }).join('')}
        <div class="pop-actions-row">
          <button type="button" data-action="new-conn-sftp">${svg('bolt')}新建独立连接</button>
          <button type="button" data-action="sftp-back-hub">${svg('folder')}全部位置</button>
        </div>
      </div>
    ` : ''}

    ${d.popover === 'sftp-more' ? `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <div class="top-popover lg-lens-elevated" role="menu" aria-label="SFTP 连接操作">
        <div class="pop-actions-row first">
          <button type="button" data-action="sim-sftp-disconnect">模拟闪断</button>
          <button type="button" data-action="open-sftp-tunnels">${svg('tunnel')}端口隧道${(() => { const n = curSf.connId ? getConnConsumers(curSf.connId).tunnels.length : 0; return n ? ` (${n})` : ''; })()}</button>
        </div>
        <div class="pop-actions-row">
          <button type="button" data-close-sftp="${esc(curSf.sftpId)}">关闭此 SFTP</button>
        </div>
        <div class="pop-actions-row">
          <button type="button" class="danger" data-confirm-disconnect-conn="${esc(curSf.connId)}">断开整条连接 (${esc(curSf.connId)})</button>
        </div>
      </div>
    ` : ''}

    ${renderTransferStrip(curSf)}
    ${renderBottomDock(d)}
  `;
}

function renderFilesScreen(d) {
  return d.sftpView === 'browser' ? renderSftpBrowserView(d) : renderSftpHubView(d);
}

/* ---------------------------------------------------------
 * Screen 4: New / Edit Connection Form (Desktop-Aligned Auth & Save Semantics)
 * --------------------------------------------------------- */
function renderFormScreen(d) {
  const f = d.form;
  if (f.group && !hostGroups.includes(f.group)) f.group = '';
  const isEditing = Boolean(f.editingHostId);
  const jumpHost = f.jumpHostId ? getHostById(f.jumpHostId) : null;
  const jumpLabel = jumpHost ? `${jumpHost.name} (${jumpHost.user}@${jumpHost.host})` : '不使用';

  let pwPlaceholder = '输入登录密码';
  if (f.emptyPassword) {
    pwPlaceholder = '已启用空密码认证';
  } else if (f.keepExistingPassword && f.savePassword && !f.password) {
    pwPlaceholder = '已保存密码（留空保持不变）';
  } else if (f.savePassword) {
    pwPlaceholder = '输入要保存的登录密码';
  }

  return `
    <header class="nav-row">
      <button type="button" class="text-btn muted" data-nav="hosts">取消</button>
      <strong class="page-title-sub">${isEditing ? '编辑连接' : '新建连接'}</strong>
      ${isEditing
        ? `<span class="soft-badge muted">配置 ${f.editingHostId}</span>`
        : `<button type="button" class="text-btn accent" data-action="fill-demo-uri">示例</button>`
      }
    </header>

    <div class="scroll-body form-scroll">
      ${!isEditing ? `
        <label class="quick-uri-box">
          <span>ssh</span>
          <input type="text" data-uri-input value="${esc(f.uri)}" placeholder="user@host -p 2222 自动解析" autocomplete="off" spellcheck="false">
        </label>
      ` : ''}

      <div class="surface-group">
        <div class="form-row">
          <span class="form-label">名称</span>
          <input type="text" class="form-input" data-form-field="name" value="${esc(f.name)}" placeholder="sg-edge-02">
        </div>
        <div class="form-row ${f.hostError ? 'is-invalid' : ''}">
          <span class="form-label">地址</span>
          <div class="host-port-split">
            <input type="text" class="form-input mono" data-form-field="host" value="${esc(f.host)}" aria-invalid="${Boolean(f.hostError)}" placeholder="IP 或域名">
            <span class="port-divider">:</span>
            <input type="text" class="form-input port-input" data-form-field="port" value="${esc(f.port)}" aria-label="端口">
          </div>
        </div>
        <div class="form-row-stack">
          <div class="stack-row-head">
            <span class="form-label">分组</span>
            <button type="button" class="text-btn accent" data-action="open-group-manager">管理分组</button>
          </div>
          <div class="group-chip-list" role="radiogroup" aria-label="所属分组">
            <button type="button" class="group-chip ${!f.group ? 'active' : ''}" data-select-form-group="">未分组</button>
            ${hostGroups.map((g) => `<button type="button" class="group-chip ${f.group === g ? 'active' : ''}" data-select-form-group="${esc(g)}">${esc(g)}</button>`).join('')}
            <button type="button" class="group-chip dashed" data-action="toggle-form-new-group">${svg('plus')}<span>新建</span></button>
          </div>
          ${f.creatingGroup ? `
            <div class="group-inline-create">
              <input type="text" data-form-new-group-input value="${esc(f.newGroupName || '')}" placeholder="输入新分组名称" autocomplete="off">
              <button type="button" class="group-save-btn" data-action="confirm-form-new-group">创建</button>
            </div>
            ${f.groupError ? `<div class="ink-danger">${esc(f.groupError)}</div>` : ''}
          ` : ''}
        </div>
      </div>
      <div class="form-helper-slot" data-host-error-slot role="alert">${esc(f.hostError || '')}</div>

      <div class="surface-group">
        <div class="form-row">
          <span class="form-label">用户</span>
          <input type="text" class="form-input mono" data-form-field="user" value="${esc(f.user)}" placeholder="root / deploy">
        </div>
        <div class="form-row">
          <span class="form-label">认证</span>
          <div class="inline-seg" role="radiogroup" aria-label="认证方式">
            ${[['key', '密钥'], ['password', '密码'], ['kbd', '键盘交互']].map(([val, txt]) => `
              <button type="button" class="${f.auth === val ? 'active' : ''}" data-auth-mode="${val}">${txt}</button>
            `).join('')}
          </div>
        </div>
        ${f.auth === 'key' ? `
          <div class="form-row-stack">
            <div class="stack-row-head">
              <span class="form-label">托管密钥</span>
              <button type="button" class="text-btn accent" data-action="open-key-sheet-from-form">+ 导入 / 生成</button>
            </div>
            ${sshKeys.length ? `
              <div class="key-pick-list" role="radiogroup" aria-label="选择托管密钥">
                ${sshKeys.map((k) => {
                  const sel = f.keyId === k.id;
                  return `
                    <button type="button" class="key-pick-item ${sel ? 'active' : ''}" data-select-form-key="${esc(k.id)}">
                      <span class="key-pick-main">
                        <strong>${esc(k.name)}</strong>
                        <span class="soft-badge">${esc(k.algo)}</span>
                        ${k.encrypted ? `<span class="soft-badge ${k.savedPassphrase ? 'muted' : 'accent'}">${k.savedPassphrase ? '已存口令' : '口令保护'}</span>` : ''}
                      </span>
                      ${sel ? `<span class="check-glyph">${svg('check')}</span>` : ''}
                    </button>
                  `;
                }).join('')}
              </div>
            ` : `
              <div class="ink-tertiary">暂无托管密钥，请点击右上角导入或生成</div>
            `}
          </div>
        ` : f.auth === 'password' ? `
          <div class="form-row password-entry-row">
            <span class="form-label">密码输入</span>
            <div class="inline-seg password-entry-seg" role="group" aria-label="密码输入">
              ${[[false, '表单输入'], [true, '连接时询问']].map(([ask, label]) => `
                <button type="button" class="${Boolean(f.askPassword) === ask ? 'active' : ''}" data-action="set-password-entry" data-ask="${ask}" aria-pressed="${Boolean(f.askPassword) === ask}">${label}</button>
              `).join('')}
            </div>
          </div>
          ${!f.askPassword ? `
          <div class="form-row">
            <span class="form-label">密码</span>
            <input type="${f.showPw ? 'text' : 'password'}" class="form-input mono" data-form-field="password" value="${esc(f.password)}" placeholder="${esc(pwPlaceholder)}" ${f.emptyPassword ? 'disabled' : ''}>
            <button type="button" class="row-trailing-btn" data-action="toggle-pw" aria-label="${f.showPw ? '隐藏密码' : '显示密码'}">${svg('eye')}</button>
          </div>
          <div class="form-row">
            <span class="form-label">保存密码</span>
            <button type="button" class="ios-switch ${f.savePassword ? 'on' : ''}" data-action="toggle-save-password" role="switch" aria-checked="${f.savePassword}" aria-label="保存密码"><i></i></button>
          </div>
          <div class="form-row">
            <span class="form-label">使用空密码</span>
            <button type="button" class="ios-switch ${f.emptyPassword ? 'on' : ''}" data-action="toggle-empty-password" role="switch" aria-checked="${f.emptyPassword}" aria-label="明确使用空密码认证"><i></i></button>
          </div>
          ` : ''}
        ` : `
          <div class="form-row">
            <span class="form-label">服务端质询</span>
            <span class="soft-badge muted">连接时响应一轮或多轮输入</span>
          </div>
        `}
      </div>
      <div class="form-helper-slot" data-auth-error-slot role="alert">${esc(f.authError || '')}</div>

      <div class="surface-group">
        <div class="form-row">
          <span class="form-label">跳板机</span>
          <button type="button" class="text-btn mono-inline ink-primary" data-action="cycle-jump">
            <span>${esc(jumpLabel)}</span>${svg('chevron')}
          </button>
        </div>
      </div>
    </div>

    <div class="form-bottom-bar">
      <button type="button" class="btn-secondary" data-action="save-host-only">仅保存</button>
      <button type="button" class="btn-cta" data-action="save-and-connect">${svg('terminal')}<span>连接</span></button>
    </div>
  `;
}

/* ---------------------------------------------------------
 * Screen 5 & 6: Keys & Known Hosts, Settings
 * --------------------------------------------------------- */
function renderKeysScreen(d) {
  return `
    <header class="nav-row">
      <div class="filter-capsule" role="tablist" aria-label="密钥视图">
        <button type="button" role="tab" aria-selected="${d.keysTab === 'private'}" class="${d.keysTab === 'private' ? 'active' : ''}" data-keys-tab="private">私钥 (${sshKeys.length})</button>
        <button type="button" role="tab" aria-selected="${d.keysTab === 'known'}" class="${d.keysTab === 'known' ? 'active' : ''}" data-keys-tab="known">已知主机 (${knownHosts.length})</button>
      </div>
    </header>

    <div class="scroll-body">
      ${d.keysTab === 'private' ? `
        ${sshKeys.length ? `
          <div class="surface-group">
            ${sshKeys.map((k) => {
              const refCount = hosts.filter((h) => h.authType === 'key' && h.keyId === k.id).length;
              return `
                <div class="host-row">
                  <button type="button" class="host-row-tap" data-key-menu="${esc(k.id)}">
                    <span class="host-glyph">${svg('key')}</span>
                    <span class="host-meta">
                      <span class="host-title-line">
                        <strong>${esc(k.name)}</strong>
                        <span class="soft-badge">${esc(k.algo)}</span>
                        ${refCount ? `<span class="soft-badge muted">${refCount} 台引用</span>` : ''}
                      </span>
                      <span class="host-sub-line">${esc(shortFp(k.fp))} · ${esc(formatKeyStorageNote(k))}</span>
                    </span>
                  </button>
                  <button type="button" class="row-trailing-btn" data-key-menu="${esc(k.id)}" aria-label="管理密钥 ${esc(k.name)}" title="重命名或删除密钥">
                    ${svg('more')}
                  </button>
                </div>
              `;
            }).join('')}
          </div>
        ` : `
          <div class="surface-group empty-state-box">暂无托管私钥，点击右下角 + 导入或生成</div>
        `}
      ` : `
        ${knownHosts.length ? `
          <div class="surface-group">
            ${knownHosts.map((kh, khIdx) => {
              const matchedHost = hosts.find((h) => h.host === kh.host && Number(h.port) === Number(kh.port));
              const isMismatch = matchedHost ? getHostTrustState(matchedHost) === 'mismatch' : false;
              const ep = `${kh.host}${Number(kh.port) !== 22 ? ':' + kh.port : ''}`;
              return `
                <div class="host-row">
                  <button type="button" class="host-row-tap" data-known-detail="${khIdx}">
                    <span class="host-glyph ${isMismatch ? 'is-warn' : ''}">${svg(isMismatch ? 'alert' : 'shield')}</span>
                    <span class="host-meta">
                      <span class="host-title-line">
                        <strong class="mono-endpoint">${esc(ep)}</strong>
                        <span class="soft-badge">${esc(kh.algo)}</span>
                        ${isMismatch ? '<span class="soft-badge warn">密钥变更</span>' : ''}
                      </span>
                      <span class="host-sub-line">${esc(shortFp(kh.fp))}</span>
                    </span>
                  </button>
                  ${isMismatch && matchedHost
                    ? `<button type="button" class="text-btn accent" data-connect-host="${matchedHost.id}">核实</button>`
                    : `<button type="button" class="text-btn muted" data-known-detail="${khIdx}">详情</button>`
                  }
                </div>
              `;
            }).join('')}
          </div>
        ` : `
          <div class="surface-group empty-state-box">暂无已保存的服务器主机密钥</div>
        `}
      `}
    </div>

    ${renderBottomDock(d)}
  `;
}

function renderThemeCard(t) {
  const active = currentTheme === t.id;
  return `
    <button type="button" class="theme-card ${active ? 'active' : ''}" data-set-theme="${t.id}" title="${esc(t.en)} · ${esc(t.zh)}">
      <div class="theme-swatch-box" data-theme-id="${t.id}">
        <div class="pv-top" aria-hidden="true">
          <span class="pv-ui-chips"><span>Aa</span><i class="u-bg"></i><i class="u-bdr"></i></span>
          <span class="pv-acc-pill">Aa</span>
        </div>
        <div class="pv-body" aria-hidden="true">
          <div><span class="pv-cyn">~/app</span> <span class="pv-mag">git</span> <span class="pv-blu">status</span></div>
          <div><span class="pv-grn">+theme</span> <span class="pv-amb">~Cargo</span> <span class="pv-red">-old</span> <i class="pv-caret"></i></div>
        </div>
        <div class="pv-palette" aria-hidden="true">
          <i class="p-red"></i><i class="p-grn"></i><i class="p-amb"></i><i class="p-blu"></i><i class="p-mag"></i><i class="p-cyn"></i>
        </div>
      </div>
      <div class="theme-card-foot">
        <div class="theme-card-name">
          <strong>${esc(t.en)}</strong>
          <span>${esc(t.zh)}</span>
        </div>
        ${active ? `<span class="check-glyph">${svg('check')}</span>` : ''}
      </div>
    </button>
  `;
}

function renderThemePickerSubpage(d) {
  const curMeta = getThemeMeta(currentTheme);
  const oxideThemes = THEME_CATALOG.filter((t) => t.lineage === 'oxide');
  const classicThemes = THEME_CATALOG.filter((t) => t.lineage === 'classic');
  const lightThemes = THEME_CATALOG.filter((t) => t.mode === 'light');
  const pvTab = d.themePreviewTab || 'terminal';
  const tf = d.themeFilter || 'all';

  let previewBody = '';
  if (pvTab === 'hosts') {
    previewBody = `
      <div class="theme-preview-ui">
        <div class="pv-mini-group">
          <div class="pv-mini-row">
            <span class="pv-mini-left"><i class="status-dot"></i>prod-api-01 <span class="soft-badge accent">已连接</span></span>
            <span class="pv-mini-cta">直连</span>
          </div>
          <div class="pv-mini-row">
            <span class="pv-mini-left"><i class="status-dot idle"></i>hk-edge-gw</span>
            <span class="mono-inline ink-tertiary">203.0.113.8:22022</span>
          </div>
        </div>
      </div>
    `;
  } else if (pvTab === 'sftp') {
    previewBody = `
      <div class="theme-preview-ui">
        <div class="pv-mini-group">
          <div class="pv-mini-row">
            <span class="pv-mini-left mono-inline">/srv/oxide-api</span>
            <span class="pv-mini-cta">↑ 上传</span>
          </div>
          <div class="pv-mini-row">
            <span class="pv-mini-left mono-inline">src/theme.rs</span>
            <span class="soft-badge accent">复用连接</span>
          </div>
        </div>
      </div>
    `;
  } else {
    previewBody = `
      <div class="theme-preview-term">
        <div><span class="t-cyan">~/project</span> <span class="t-purple">git</span> <span class="t-blue">status</span></div>
        <div class="t-green">+ 新文件：src/theme.rs</div>
        <div class="t-amber">~ 已修改：Cargo.toml</div>
        <div class="t-red">- 已删除：old-theme.toml</div>
        <div><span class="t-muted">&gt;</span> <span class="term-block-caret">&nbsp;</span></div>
      </div>
    `;
  }

  let sectionsHtml = '';
  if (tf === 'oxide') {
    sectionsHtml = `
      <section class="section-block" aria-label="Oxide 系列主题">
        <div class="quiet-section-label"><span>Oxide 系列 · ${oxideThemes.length}</span></div>
        <div class="theme-grid">${oxideThemes.map(renderThemeCard).join('')}</div>
      </section>
    `;
  } else if (tf === 'classic') {
    sectionsHtml = `
      <section class="section-block" aria-label="经典与其他主题">
        <div class="quiet-section-label"><span>经典 / 其他 · ${classicThemes.length}</span></div>
        <div class="theme-grid">${classicThemes.map(renderThemeCard).join('')}</div>
      </section>
    `;
  } else if (tf === 'light') {
    sectionsHtml = `
      <section class="section-block" aria-label="浅色主题">
        <div class="quiet-section-label"><span>浅色主题 · ${lightThemes.length}</span></div>
        <div class="theme-grid">${lightThemes.map(renderThemeCard).join('')}</div>
      </section>
    `;
  } else {
    sectionsHtml = `
      <section class="section-block" aria-label="Oxide 系列主题">
        <div class="quiet-section-label"><span>Oxide 系列 · ${oxideThemes.length}</span></div>
        <div class="theme-grid">${oxideThemes.map(renderThemeCard).join('')}</div>
      </section>
      <section class="section-block" aria-label="经典与其他主题">
        <div class="quiet-section-label"><span>经典 / 其他 · ${classicThemes.length}</span></div>
        <div class="theme-grid">${classicThemes.map(renderThemeCard).join('')}</div>
      </section>
    `;
  }

  return `
    <header class="nav-row">
      <button type="button" class="text-btn muted nav-back-btn" data-action="settings-back-root">
        ${svg('back')}<span>设置</span>
      </button>
      <span class="page-title-sub">外观主题</span>
      <span class="soft-badge muted">${esc(curMeta.en)}</span>
    </header>

    <div class="scroll-body">
      <div class="theme-preview-stage">
        <div class="theme-preview-chrome">
          <span class="left"><i class="status-dot"></i>${esc(curMeta.en)}</span>
          <div class="theme-pv-tabs" role="tablist" aria-label="主题预览视图">
            <button type="button" role="tab" aria-selected="${pvTab === 'terminal'}" class="${pvTab === 'terminal' ? 'active' : ''}" data-theme-pv-tab="terminal">终端</button>
            <button type="button" role="tab" aria-selected="${pvTab === 'hosts'}" class="${pvTab === 'hosts' ? 'active' : ''}" data-theme-pv-tab="hosts">主机</button>
            <button type="button" role="tab" aria-selected="${pvTab === 'sftp'}" class="${pvTab === 'sftp' ? 'active' : ''}" data-theme-pv-tab="sftp">SFTP</button>
          </div>
        </div>

        ${previewBody}

        <div class="live-ansi-strip" aria-hidden="true">
          <span>${esc(curMeta.zh)}</span>
          <i class="u-bg"></i><i class="u-surf"></i><i class="u-acc"></i>
          <b class="swatch-sep"></b>
          <i class="a-red"></i><i class="a-grn"></i><i class="a-amb"></i><i class="a-blu"></i><i class="a-mag"></i><i class="a-cyn"></i>
        </div>

        <div class="theme-preview-bar">
          <div class="theme-preview-keys">
            <span>Esc</span><span>Tab</span><span>Ctrl</span>
          </div>
          <span class="mono-inline ink-tertiary"><span data-font-px-meta>${esc(getFontMeta(currentFont).name)} · ${termFontPx}px</span> · <span data-opacity-readout>${glassTransparency}%</span></span>
        </div>
      </div>

      <div class="theme-filter-bar" role="tablist" aria-label="主题分组筛选">
        <button type="button" role="tab" aria-selected="${tf === 'all'}" class="${tf === 'all' ? 'active' : ''}" data-theme-filter="all">全部 ${THEME_CATALOG.length}</button>
        <button type="button" role="tab" aria-selected="${tf === 'oxide'}" class="${tf === 'oxide' ? 'active' : ''}" data-theme-filter="oxide">Oxide ${oxideThemes.length}</button>
        <button type="button" role="tab" aria-selected="${tf === 'classic'}" class="${tf === 'classic' ? 'active' : ''}" data-theme-filter="classic">经典 ${classicThemes.length}</button>
        <button type="button" role="tab" aria-selected="${tf === 'light'}" class="${tf === 'light' ? 'active' : ''}" data-theme-filter="light">浅色 ${lightThemes.length}</button>
      </div>

      ${sectionsHtml}
    </div>

    ${renderBottomDock(d)}
  `;
}

function renderFontPickerSubpage(d) {
  return `
    <header class="nav-row">
      <button type="button" class="text-btn muted nav-back-btn" data-action="settings-back-root">
        ${svg('back')}<span>设置</span>
      </button>
      <span class="page-title-sub">终端字体</span>
      <span class="mono-inline ink-tertiary" data-font-px-only>${termFontPx}px</span>
    </header>

    <div class="scroll-body">
      <div class="font-specimen-card">
        <div><span class="t-green">deploy@prod-api</span>:<span class="t-blue">~</span>$ ssh -p 22022 hk-edge</div>
        <div class="t-muted">0O 1lI | {} [] () -&gt; != === ~/srv</div>
      </div>

      <div class="surface-group">
        ${FONT_CATALOG.map((f) => {
          const active = currentFont === f.id;
          return `
            <button type="button" class="font-option-row" data-set-font="${f.id}">
              <span class="font-option-meta ${f.cls}">
                <strong>${esc(f.name)}</strong>
                <span>${esc(f.note)}</span>
              </span>
              ${active ? `<span class="check-glyph">${svg('check')}</span>` : ''}
            </button>
          `;
        }).join('')}
      </div>
    </div>

    ${renderBottomDock(d)}
  `;
}

function renderSettingsScreen(d) {
  if (d.settingsView === 'theme') return renderThemePickerSubpage(d);
  if (d.settingsView === 'font') return renderFontPickerSubpage(d);

  const hwKb = document.body.classList.contains('hw-kb-mode');
  const fm = getFontMeta(currentFont);

  return `
    <header class="nav-row">
      <span class="page-title-inline">设置</span>
    </header>

    <div class="scroll-body">
      <div class="surface-group">
        <button type="button" class="form-row-tap" data-action="open-theme-picker">
          <span class="form-label">外观主题</span>
          <span class="row-value-inline">
            <span class="theme-trio" aria-hidden="true"><i class="c-bg"></i><i class="c-accent"></i><i class="c-green"></i></span>
            <span class="ink-primary">${esc(THEME_LABELS[currentTheme])}</span>
            ${svg('chevron')}
          </span>
        </button>

        <button type="button" class="form-row-tap" data-action="open-font-picker">
          <span class="form-label">终端字体</span>
          <span class="row-value-inline mono">
            <span class="ink-primary">${esc(fm.name)}</span>
            ${svg('chevron')}
          </span>
        </button>

        <div class="form-row">
          <span class="form-label">终端字号</span>
          <div class="px-input-capsule">
            <button type="button" class="px-step-btn" data-step-font-px="-1" aria-label="减小字号">−</button>
            <label class="unit-input-box">
              <input type="number" inputmode="decimal" min="8" max="32" step="0.5" value="${termFontPx}" data-font-px-input aria-label="终端字号像素值">
              <span>px</span>
            </label>
            <button type="button" class="px-step-btn" data-step-font-px="1" aria-label="增大字号">+</button>
          </div>
        </div>

        <div class="form-row-stack">
          <div class="stack-row-head">
            <span class="form-label">玻璃透明度</span>
            <label class="unit-input-box">
              <input type="number" inputmode="numeric" min="0" max="100" step="1" value="${glassTransparency}" data-opacity-input aria-label="玻璃透明度百分比数值">
              <span>%</span>
            </label>
          </div>
          <div class="slider-wrap">
            <span class="slider-bound">0%</span>
            <input type="range" class="flat-slider" min="0" max="100" step="1" value="${glassTransparency}" style="--pct:${glassTransparency}%" data-opacity-slider aria-label="玻璃透明度滑杆">
            <span class="slider-bound">100%</span>
          </div>
        </div>
      </div>

      <div class="surface-group">
        <div class="form-row">
          <span class="form-label">默认展开双行按键</span>
          <button type="button" class="ios-switch ${d.twoRows ? 'on' : ''}" data-action="toggle-two-rows" role="switch" aria-checked="${d.twoRows}" aria-label="默认展开双行按键"><i></i></button>
        </div>
        <div class="form-row">
          <span class="form-label">外接键盘精简栏</span>
          <button type="button" class="ios-switch ${hwKb ? 'on' : ''}" data-global="toggle-hwkb" role="switch" aria-checked="${hwKb}" aria-label="外接键盘精简栏"><i></i></button>
        </div>
        <button type="button" class="form-row-tap" data-action="open-group-manager">
          <span class="form-label">主机分组</span>
          <span class="row-value-inline">
            <span class="ink-primary">${hostGroups.length ? `${hostGroups.length} 个分组` : '未设置'}</span>
            ${svg('chevron')}
          </span>
        </button>
      </div>
    </div>

    ${renderBottomDock(d)}
  `;
}

/* ---------------------------------------------------------
 * Flat Liquid Glass Bottom Sheets (Auth, Keys, Host Trust & Lifecycle)
 * --------------------------------------------------------- */
function renderSheet(d) {
  if (!d.sheet) return '';
  const sh = d.sheet;

  if (sh.type === 'tofu') {
    const h = sh.host;
    const sk = sh.serverKey || getServerHostKey(h);
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="dialog" aria-label="首次连接主机确认">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong>${svg('shield')}信任新主机密钥</strong>
          <span class="soft-badge">${esc(sk.algo)}</span>
        </div>
        <div class="sheet-body-note">
          ${sh.stepTag ? `<span class="soft-badge accent">${esc(sh.stepTag)}</span> ` : ''}未在已知主机中找到 <strong class="ink-primary mono-inline">${esc(h.host)}:${h.port}</strong>：
        </div>
        <div class="fp-card">
          <div class="fp-card-head">
            <span>服务器公钥指纹 (${esc(sk.algo)})</span>
            <button type="button" class="copy-chip-btn" data-copy-fp="${esc(sk.fp)}" data-copy-slot="tofu">${sh.copied === 'tofu' ? '已复制' : '复制'}</button>
          </div>
          <div class="fp-full-text">${esc(sk.fp)}</div>
        </div>
        <div class="sheet-btn-row triple">
          <button type="button" class="btn-secondary" data-action="close-overlay">取消</button>
          <button type="button" class="btn-secondary" data-tofu-choice="once">仅信任本次</button>
          <button type="button" class="btn-cta" data-tofu-choice="save">信任并保存</button>
        </div>
      </section>
    `;
  }

  if (sh.type === 'mismatch') {
    const h = sh.host;
    const kh = sh.known;
    const sk = sh.serverKey || getServerHostKey(h);
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="alertdialog" aria-label="主机密钥变更警告">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong class="ink-danger">${svg('alert')}主机密钥已变更</strong>
          <span class="soft-badge warn">连接已拦截</span>
        </div>
        <div class="sheet-body-note">
          ${sh.stepTag ? `<span class="soft-badge accent">${esc(sh.stepTag)}</span> ` : ''}<strong class="ink-primary mono-inline">${esc(h.host)}:${h.port}</strong> 返回的公钥与本地已知主机不一致：
        </div>
        <div class="fp-card">
          <div class="fp-card-head">
            <span>已保存指纹 (${esc(kh.algo)})</span>
            <button type="button" class="copy-chip-btn" data-copy-fp="${esc(kh.fp)}" data-copy-slot="old">${sh.copied === 'old' ? '已复制' : '复制'}</button>
          </div>
          <div class="fp-full-text">${esc(kh.fp)}</div>
        </div>
        <div class="fp-card danger">
          <div class="fp-card-head">
            <span>当前服务端指纹 (${esc(sk.algo)})</span>
            <button type="button" class="copy-chip-btn" data-copy-fp="${esc(sk.fp)}" data-copy-slot="new">${sh.copied === 'new' ? '已复制' : '复制'}</button>
          </div>
          <div class="fp-full-text danger">${esc(sk.fp)}</div>
        </div>
        <div class="sheet-btn-row">
          <button type="button" class="btn-secondary" data-action="close-overlay">中止连接</button>
          <button type="button" class="btn-danger-fill" data-action="replace-host-key">替换密钥并连接</button>
        </div>
      </section>
    `;
  }

  if (sh.type === 'knownhostdetail') {
    const kh = knownHosts[sh.khIdx];
    if (!kh) return '';
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="dialog" aria-label="已知主机详情">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong class="mono-inline">${esc(kh.host)}:${kh.port}</strong>
          <span class="soft-badge">${esc(kh.algo)}</span>
        </div>
        <div class="fp-card">
          <div class="fp-card-head">
            <span>完整公钥指纹（SSH 与 SFTP 共用）</span>
            <button type="button" class="copy-chip-btn" data-copy-fp="${esc(kh.fp)}" data-copy-slot="known">${sh.copied === 'known' ? '已复制' : '复制'}</button>
          </div>
          <div class="fp-full-text">${esc(kh.fp)}</div>
        </div>
        <div class="sheet-btn-row">
          <button type="button" class="btn-secondary" data-action="close-overlay">关闭</button>
          <button type="button" class="btn-danger-fill" data-delete-known-host="${sh.khIdx}">移除信任记录</button>
        </div>
      </section>
    `;
  }

  if (sh.type === 'keyunlock') {
    const key = getKeyById(sh.keyId);
    if (!key) return '';
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="dialog" aria-label="解锁加密私钥">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong>${svg('lock')}解锁加密私钥</strong>
          <span class="soft-badge">${esc(key.algo)}</span>
        </div>
        <div class="sheet-body-note">
          ${sh.stepTag ? `<span class="soft-badge accent">${esc(sh.stepTag)}</span> ` : ''}私钥 <strong class="ink-primary mono-inline">${esc(key.name)}</strong> 受口令保护：
        </div>
        <div class="sheet-field-group">
          <div class="sheet-field-row">
            <span class="sheet-field-label">私钥口令</span>
            <input type="${sh.showPass ? 'text' : 'password'}" class="sheet-field-input mono" data-unlock-passphrase-input value="${esc(sh.passphrase)}" placeholder="输入私钥口令（示例：oxide）" autocomplete="off">
            <button type="button" class="row-trailing-btn" data-action="toggle-sheet-secret" aria-label="显示或隐藏私钥口令">${svg('eye')}</button>
          </div>
          <div class="sheet-field-row">
            <span class="sheet-field-label">保存解锁口令</span>
            <button type="button" class="ios-switch ${sh.savePassphrase ? 'on' : ''}" data-action="toggle-unlock-save" role="switch" aria-checked="${sh.savePassphrase}" aria-label="保存解锁口令"><i></i></button>
          </div>
        </div>
        ${sh.error ? `<div class="ink-danger">${esc(sh.error)}</div>` : ''}
        <div class="sheet-btn-row">
          <button type="button" class="btn-secondary" data-action="close-overlay">取消</button>
          <button type="button" class="btn-cta" data-action="confirm-key-unlock">解锁并连接</button>
        </div>
      </section>
    `;
  }

  if (sh.type === 'missingkey') {
    const h = sh.host;
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="dialog" aria-label="选择托管私钥">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong>${svg('key')}需要选择托管密钥</strong>
          <span class="soft-badge warn">${esc(h.name)}</span>
        </div>
        <div class="sheet-body-note">当前连接未绑定有效私钥，请选择一把托管密钥继续：</div>
        ${sshKeys.length ? `
          <div class="key-pick-list">
            ${sshKeys.map((k) => `
              <button type="button" class="key-pick-item" data-bind-missing-key="${esc(k.id)}">
                <span class="key-pick-main">
                  <strong>${esc(k.name)}</strong>
                  <span class="soft-badge">${esc(k.algo)}</span>
                  ${k.encrypted ? '<span class="soft-badge accent">口令保护</span>' : ''}
                </span>
                <span class="row-chevron">${svg('chevron')}</span>
              </button>
            `).join('')}
          </div>
        ` : `<div class="ink-tertiary">当前无托管私钥，请先导入或生成。</div>`}
        <div class="sheet-btn-row">
          <button type="button" class="btn-secondary" data-action="close-overlay">取消</button>
          <button type="button" class="btn-cta" data-edit-host="${h.id}">编辑连接</button>
        </div>
      </section>
    `;
  }

  if (sh.type === 'pwprompt') {
    const h = sh.host;
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="dialog" aria-label="输入登录密码">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong>输入登录密码</strong>
          <span class="soft-badge mono-inline">${esc(h.user)}@${esc(h.host)}</span>
        </div>
        ${sh.stepTag ? `<div class="sheet-body-note"><span class="soft-badge accent">${esc(sh.stepTag)}</span> 请验证跳板机账号密码</div>` : ''}
        <div class="sheet-field-group">
          <div class="sheet-field-row">
            <span class="sheet-field-label">账号密码</span>
            <input type="${sh.showPw ? 'text' : 'password'}" class="sheet-field-input mono" data-conn-password-input value="${esc(sh.password)}" placeholder="${sh.useEmptyPassword ? '已勾选空密码认证' : '输入账号登录密码'}" ${sh.useEmptyPassword ? 'disabled' : ''} autocomplete="off">
            <button type="button" class="row-trailing-btn" data-action="toggle-sheet-secret" aria-label="显示或隐藏密码">${svg('eye')}</button>
          </div>
          ${h.id > 0 ? `
            <div class="sheet-field-row">
              <span class="sheet-field-label">保存密码</span>
              <button type="button" class="ios-switch ${sh.savePassword ? 'on' : ''}" data-action="toggle-conn-save-pw" role="switch" aria-checked="${sh.savePassword}" aria-label="保存密码"><i></i></button>
            </div>
          ` : ''}
          <div class="sheet-field-row">
            <span class="sheet-field-label">明确使用空密码</span>
            <button type="button" class="ios-switch ${sh.useEmptyPassword ? 'on' : ''}" data-action="toggle-conn-empty-pw" role="switch" aria-checked="${sh.useEmptyPassword}" aria-label="明确使用空密码"><i></i></button>
          </div>
        </div>
        ${sh.error ? `<div class="ink-danger">${esc(sh.error)}</div>` : ''}
        <div class="sheet-btn-row">
          <button type="button" class="btn-secondary" data-action="close-overlay">取消</button>
          <button type="button" class="btn-cta" data-action="confirm-conn-password">连接</button>
        </div>
      </section>
    `;
  }

  if (sh.type === 'kbi') {
    const h = sh.host;
    const isRound1 = sh.round === 1;
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="dialog" aria-label="键盘交互认证">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong>${isRound1 ? 'PAM 网关身份质询' : '二次验证码核验'}</strong>
          <span class="soft-badge accent">第 ${sh.round}/2 轮</span>
        </div>
        <div class="sheet-body-note">
          ${sh.stepTag ? `<span class="soft-badge accent">${esc(sh.stepTag)}</span> ` : ''}${isRound1
            ? `服务端 <strong class="ink-primary mono-inline">${esc(h.host)}</strong> 要求完成多字段键盘交互验证：`
            : `服务端已通过第 1 轮核验，请输入动态验证码（输入 000000 可测试重试）：`
          }
        </div>
        ${isRound1 ? `
          <div class="kbi-prompt-stack">
            <label class="kbi-prompt-box">
              <span class="kbi-prompt-head">
                <span>LDAP Password:</span>
                <span class="soft-badge muted">不回显</span>
              </span>
              <input type="password" class="kbi-prompt-input" data-kbi-input="v0" value="${esc(sh.v0)}" placeholder="输入任意口令（输入 wrong 可测试失败重试）" autocomplete="off">
            </label>
            <label class="kbi-prompt-box">
              <span class="kbi-prompt-head">
                <span>Session Reason / Ticket:</span>
                <span class="soft-badge muted">回显</span>
              </span>
              <input type="text" class="kbi-prompt-input" data-kbi-input="v1" value="${esc(sh.v1)}" placeholder="例如 ops-402（选填，明文回显）" autocomplete="off">
            </label>
          </div>
        ` : `
          <div class="kbi-prompt-stack">
            <label class="kbi-prompt-box">
              <span class="kbi-prompt-head">
                <span>Verification code (6 digits):</span>
                <span class="soft-badge muted">回显</span>
              </span>
              <input type="text" inputmode="numeric" class="kbi-prompt-input" data-kbi-input="code" value="${esc(sh.code)}" placeholder="例如 829401" autocomplete="off">
            </label>
          </div>
        `}
        ${sh.error ? `<div class="ink-danger">${esc(sh.error)}</div>` : ''}
        <div class="sheet-btn-row">
          <button type="button" class="btn-secondary" data-action="close-overlay">取消</button>
          <button type="button" class="btn-cta" data-action="submit-kbi-round">${isRound1 ? '继续下一轮' : '提交并连接'}</button>
        </div>
      </section>
    `;
  }

  if (sh.type === 'keyadd') {
    const isImport = sh.mode === 'import';
    const parsed = isImport ? inspectImportedKeyMaterial(sh.pem) : null;
    const statusCls = !parsed ? '' : (parsed.status === 'ready' ? 'ok' : parsed.status === 'encrypted' ? 'warn' : parsed.status === 'unsupported' ? 'danger' : '');

    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="dialog" aria-label="导入或生成密钥">
        <div class="sheet-grabber"></div>
        <div class="sheet-seg-bar" role="tablist" aria-label="密钥来源">
          <button type="button" role="tab" aria-selected="${isImport}" class="${isImport ? 'active' : ''}" data-keyadd-mode="import">导入私钥</button>
          <button type="button" role="tab" aria-selected="${!isImport}" class="${!isImport ? 'active' : ''}" data-keyadd-mode="generate">生成密钥</button>
        </div>

        ${isImport ? `
          <div class="group-chip-list" aria-label="导入示例预设">
            ${Object.entries(IMPORT_KEY_SAMPLES).map(([sampleKey, s]) => `
              <button type="button" class="group-chip ${sh.sampleKey === sampleKey ? 'active' : ''}" data-load-key-sample="${sampleKey}">${esc(s.label)}</button>
            `).join('')}
          </div>
          <textarea class="key-pem-area" data-key-pem-input placeholder="粘贴 OpenSSH 或 PEM 私钥内容" spellcheck="false">${esc(sh.pem || '')}</textarea>
          <div class="sheet-status-line ${statusCls}">
            <span>${esc(parsed.message)}</span>
          </div>
          <div class="sheet-field-group">
            <div class="sheet-field-row">
              <span class="sheet-field-label">显示名称</span>
              <input type="text" class="sheet-field-input mono" data-new-key-name value="${esc(sh.name)}" placeholder="corp_rsa_4096" autocomplete="off">
            </div>
            ${parsed.status === 'encrypted' ? `
              <div class="sheet-field-row">
                <span class="sheet-field-label">私钥口令</span>
                <input type="${sh.showPass ? 'text' : 'password'}" class="sheet-field-input mono" data-import-passphrase-input value="${esc(sh.passphrase)}" placeholder="验证私钥口令（示例：oxide）" autocomplete="off">
                <button type="button" class="row-trailing-btn" data-action="toggle-sheet-secret" aria-label="显示或隐藏私钥口令">${svg('eye')}</button>
              </div>
              <div class="sheet-field-row">
                <span class="sheet-field-label">保存解锁口令</span>
                <button type="button" class="ios-switch ${sh.savePassphrase ? 'on' : ''}" data-action="toggle-keyadd-save-pass" role="switch" aria-checked="${sh.savePassphrase}" aria-label="保存解锁口令"><i></i></button>
              </div>
            ` : ''}
          </div>
        ` : `
          <div class="sheet-title-bar">
            <strong>${svg('key')}生成软件私钥</strong>
            <span class="soft-badge">Ed25519 · 系统安全存储</span>
          </div>
          <div class="sheet-field-group">
            <div class="sheet-field-row">
              <span class="sheet-field-label">显示名称</span>
              <input type="text" class="sheet-field-input mono" data-new-key-name value="${esc(sh.name)}" placeholder="id_ed25519_mobile" autocomplete="off">
            </div>
            <div class="sheet-field-row">
              <span class="sheet-field-label">私钥口令（选填）</span>
              <input type="${sh.showPass ? 'text' : 'password'}" class="sheet-field-input mono" data-import-passphrase-input value="${esc(sh.passphrase)}" placeholder="留空则免口令" autocomplete="off">
              <button type="button" class="row-trailing-btn" data-action="toggle-sheet-secret" aria-label="显示或隐藏私钥口令">${svg('eye')}</button>
            </div>
            ${sh.passphrase ? `
              <div class="sheet-field-row">
                <span class="sheet-field-label">保存解锁口令</span>
                <button type="button" class="ios-switch ${sh.savePassphrase ? 'on' : ''}" data-action="toggle-keyadd-save-pass" role="switch" aria-checked="${sh.savePassphrase}" aria-label="保存解锁口令"><i></i></button>
              </div>
            ` : ''}
          </div>
        `}
        ${sh.error ? `<div class="ink-danger">${esc(sh.error)}</div>` : ''}
        <div class="sheet-btn-row">
          <button type="button" class="btn-secondary" data-action="close-keyadd">取消</button>
          <button type="button" class="btn-cta" data-action="confirm-keyadd">${isImport ? '导入并托管' : '生成并存入'}</button>
        </div>
      </section>
    `;
  }

  if (sh.type === 'keymenu') {
    const key = getKeyById(sh.keyId);
    if (!key) return '';
    const affectedHosts = hosts.filter((h) => h.authType === 'key' && h.keyId === key.id);
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="dialog" aria-label="管理托管私钥">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong>${svg('key')}${esc(key.name)}</strong>
          <span class="soft-badge">${esc(key.algo)}</span>
        </div>
        <div class="fp-card">
          <div class="fp-card-head">
            <span>公钥指纹 · ID: ${esc(key.id)}</span>
            <button type="button" class="copy-chip-btn" data-copy-fp="${esc(key.fp)}" data-copy-slot="keyfp">${sh.copied === 'keyfp' ? '已复制' : '复制'}</button>
          </div>
          <div class="fp-full-text">${esc(key.fp)}</div>
        </div>
        <div class="sheet-field-group">
          <div class="sheet-field-row">
            <span class="sheet-field-label">重命名</span>
            <input type="text" class="sheet-field-input mono" data-rename-key-input value="${esc(sh.renameValue)}" autocomplete="off">
            <button type="button" class="text-btn accent" data-action="save-key-rename">保存</button>
          </div>
          ${key.encrypted && key.savedPassphrase ? `
            <div class="sheet-field-row">
              <span class="sheet-field-label">已保存解锁口令</span>
              <button type="button" class="text-btn danger" data-action="clear-saved-key-pass">清除口令</button>
            </div>
          ` : ''}
        </div>
        ${sh.error ? `<div class="ink-danger">${esc(sh.error)}</div>` : ''}
        ${sh.confirmDelete ? `
          <div class="impact-list">
            <div class="ink-danger">确认删除私钥「${esc(key.name)}」？</div>
            ${affectedHosts.length ? `
              <div>以下 ${affectedHosts.length} 台主机正在引用该密钥 ID，删除后将失去绑定私钥：</div>
              ${affectedHosts.map((h) => `<div class="impact-item"><strong>${esc(h.name)}</strong><span class="mono-inline">${esc(h.user)}@${esc(h.host)}</span></div>`).join('')}
            ` : `<div>当前没有主机引用此密钥。</div>`}
          </div>
          <div class="sheet-btn-row">
            <button type="button" class="btn-secondary" data-action="cancel-key-delete">返回</button>
            <button type="button" class="btn-danger-fill" data-action="confirm-key-delete">确认删除</button>
          </div>
        ` : `
          <div class="sheet-btn-row">
            <button type="button" class="btn-secondary" data-action="close-overlay">关闭</button>
            <button type="button" class="btn-danger-fill" data-action="ask-key-delete">删除私钥</button>
          </div>
        `}
      </section>
    `;
  }

  if (sh.type === 'disconnectconn') {
    const conn = getConnection(sh.connId);
    if (!conn) return '';
    const h = getHost(conn.hostId);
    const { terms, sftps, tunnels } = getConnConsumers(conn.connId);
    const activeTransfers = sftps.filter((sf) => sf.transfer).map((sf) => sf.transfer);
    const tunnelSummary = tunnels.map((ti) => {
      const r = tunnelRules.find((x) => x.id === ti.ruleId);
      if (!r) return ti.instId;
      const code = r.type === 'local' ? 'L' : r.type === 'remote' ? 'R' : 'D';
      return `${code} ${formatTunnelEndpoint(r.bindHost, r.bindPort)}`;
    });
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="alertdialog" aria-label="断开整条连接确认">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong class="ink-danger">${svg('alert')}断开整条连接</strong>
          <span class="soft-badge mono-inline">${esc(conn.connId)}</span>
        </div>
        <div class="sheet-body-note">
          将关闭与 <strong class="ink-primary mono-inline">${esc(h.name)}</strong> 的底层 SSH 连接，以下活动通道都会终止：
        </div>
        <div class="impact-list">
          <div class="impact-item">
            <span>终端会话</span>
            <strong>${terms.length ? `${terms.length} 个（${terms.map((t) => t.sub).join('、')}）` : '无'}</strong>
          </div>
          <div class="impact-item">
            <span>SFTP 目录</span>
            <strong>${sftps.length ? sftps.map((sf) => sf.path).join('、') : '无'}</strong>
          </div>
          <div class="impact-item">
            <span>活动隧道</span>
            <strong>${tunnels.length ? `${tunnels.length} 条（${tunnelSummary.join('、')}）` : '无'}</strong>
          </div>
          ${activeTransfers.length ? `
            <div class="impact-item">
              <span>进行中传输</span>
              <strong class="ink-danger">${activeTransfers.map((tr) => `${tr.dir} ${tr.name} (${tr.pct}%)`).join('、')}</strong>
            </div>
          ` : ''}
        </div>
        <div class="sheet-btn-row">
          <button type="button" class="btn-secondary" data-action="close-overlay">取消</button>
          <button type="button" class="btn-danger-fill" data-exec-disconnect-conn="${esc(conn.connId)}">断开整条连接</button>
        </div>
      </section>
    `;
  }

  if (sh.type === 'jumperror') {
    const h = sh.host;
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="alertdialog" aria-label="跳板机缺失">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong class="ink-danger">${svg('alert')}跳板机不可用</strong>
        </div>
        <div class="sheet-body-note">所引用的跳板主机已被移除，请编辑连接重新指定。</div>
        <div class="sheet-btn-row">
          <button type="button" class="btn-secondary" data-action="close-overlay">取消</button>
          <button type="button" class="btn-cta" data-edit-host="${h.id}">编辑连接</button>
        </div>
      </section>
    `;
  }

  if (sh.type === 'quickuri' || sh.type === 'quicksftp') {
    const isSftp = sh.type === 'quicksftp';
    const qAuth = sh.authType || 'password';
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="dialog" aria-label="快速连接">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar"><strong>${isSftp ? '快速开启 SFTP' : '快速直连终端'}</strong></div>
        <label class="quick-uri-box">
          <span>${isSftp ? 'sftp' : 'ssh'}</span>
          <input type="text" data-quick-ssh-input value="${esc(sh.uriValue ?? (isSftp ? 'ubuntu@10.0.8.41:/home/ubuntu' : 'deploy@45.76.102.9'))}" placeholder="user@host:22" autocomplete="off">
        </label>
        <div class="sheet-field-group">
          <div class="sheet-field-row">
            <span class="sheet-field-label">新目标认证</span>
            <div class="inline-seg" role="radiogroup" aria-label="快速连接认证方式">
              ${[['password', '密码'], ['key', '密钥'], ['kbd', '键盘交互']].map(([val, txt]) => `
                <button type="button" class="${qAuth === val ? 'active' : ''}" data-quick-auth="${val}">${txt}</button>
              `).join('')}
            </div>
          </div>
          ${qAuth === 'key' && sshKeys.length ? `
            <div class="sheet-field-row">
              <span class="sheet-field-label">托管密钥</span>
              <button type="button" class="text-btn mono-inline ink-primary" data-action="cycle-quick-key">
                <span>${esc(getKeyById(sh.keyId)?.name || sshKeys[0].name)}</span>${svg('chevron')}
              </button>
            </div>
          ` : ''}
        </div>
        ${sh.error ? `<div class="ink-danger">${esc(sh.error)}</div>` : ''}
        <div class="sheet-btn-row">
          <button type="button" class="btn-secondary" data-action="close-overlay">取消</button>
          <button type="button" class="btn-cta" data-action="${isSftp ? 'exec-quick-sftp' : 'exec-quick-ssh'}">${isSftp ? '打开目录' : '连接'}</button>
        </div>
      </section>
    `;
  }

  if (sh.type === 'filepreview') {
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="dialog" aria-label="文件预览">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong class="mono-inline">${esc(sh.name)}</strong>
          <span class="soft-badge">${esc(sh.size)}</span>
        </div>
        <div class="fp-box preview-scroll">${esc(sh.content)}</div>
        <div class="sheet-btn-row">
          <button type="button" class="btn-secondary" data-action="close-overlay">关闭</button>
          ${sh.isLocal
            ? `<button type="button" class="btn-cta" data-share-local="${esc(sh.name)}">${svg('share')}<span>导出分享</span></button>`
            : `<button type="button" class="btn-cta" data-download-file="${esc(sh.name)}">${svg('download')}<span>下载到暂存</span></button>`
          }
        </div>
      </section>
    `;
  }

  if (sh.type === 'overwrite') {
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="dialog" aria-label="同名文件处理">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong>同名文件</strong>
          <span class="soft-badge warn">compose.yaml</span>
        </div>
        <div class="sheet-body-note">
          目标目录已存在 <strong class="ink-primary mono-inline">compose.yaml (1.8 KB)</strong>：
        </div>
        <div class="sheet-btn-row">
          <button type="button" class="btn-secondary" data-action="close-overlay">取消</button>
          <button type="button" class="btn-secondary" data-upload-mode="keep">保留两者</button>
          <button type="button" class="btn-cta" data-upload-mode="overwrite">覆盖</button>
        </div>
      </section>
    `;
  }

  if (sh.type === 'hostmenu') {
    const h = hosts.find((x) => x.id === sh.hostId);
    if (!h) return '';
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="dialog" aria-label="主机分组与快捷管理">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong>${esc(h.name)}</strong>
          <span class="soft-badge mono-inline">${esc(formatHostAuthLabel(h))}</span>
        </div>
        <div class="sheet-body-note">所属分组（点击立即移动，或新建分组）：</div>
        <div class="group-chip-list" role="radiogroup" aria-label="移动至分组">
          <button type="button" class="group-chip ${!h.group ? 'active' : ''}" data-assign-host-group="" data-target-host="${h.id}">未分组</button>
          ${hostGroups.map((g) => `<button type="button" class="group-chip ${h.group === g ? 'active' : ''}" data-assign-host-group="${esc(g)}" data-target-host="${h.id}">${esc(g)}</button>`).join('')}
          <button type="button" class="group-chip dashed" data-action="toggle-sheet-new-group">${svg('plus')}<span>新建</span></button>
        </div>
        ${sh.creatingGroup ? `
          <div class="group-inline-create">
            <input type="text" data-sheet-new-group-input value="${esc(sh.newGroupName || '')}" placeholder="输入新分组名称" autocomplete="off">
            <button type="button" class="group-save-btn" data-action="confirm-sheet-new-group">创建并移入</button>
          </div>
          ${sh.groupError ? `<div class="ink-danger">${esc(sh.groupError)}</div>` : ''}
        ` : ''}
        <div class="surface-group">
          <button type="button" class="form-row-tap" data-open-host-tunnels="${h.id}">
            <span class="form-label">端口隧道</span>
            <span class="row-value-inline">
              <span class="ink-primary">${(() => {
                const rulesCount = tunnelRules.filter((r) => r.hostId === h.id && !r.ephemeralConnId).length;
                const liveCount = tunnelInstances.filter((ti) => {
                  const r = tunnelRules.find((x) => x.id === ti.ruleId);
                  return r && r.hostId === h.id && (ti.state === 'running' || ti.state === 'starting');
                }).length;
                return liveCount ? `${rulesCount} 条规则 · ${liveCount} 运行中` : `${rulesCount} 条规则`;
              })()}</span>
              ${svg('chevron')}
            </span>
          </button>
        </div>
        <div class="sheet-action-grid cols-4">
          <button type="button" class="sheet-action-btn" data-connect-host="${h.id}">${svg('terminal')}<span>终端</span></button>
          <button type="button" class="sheet-action-btn" data-open-sftp-host="${h.id}">${svg('folder')}<span>SFTP</span></button>
          <button type="button" class="sheet-action-btn" data-edit-host="${h.id}">${svg('edit')}<span>编辑</span></button>
          <button type="button" class="sheet-action-btn danger" data-delete-host="${h.id}">${svg('trash')}<span>删除</span></button>
        </div>
      </section>
    `;
  }

  if (sh.type === 'tunnelpickconn') {
    const h = getHost(sh.hostId);
    const liveConns = connections.filter((c) => c.hostId === sh.hostId && c.state === 'connected');
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="dialog" aria-label="选择所属 SSH 连接">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong>选择承载隧道的连接</strong>
          <span class="soft-badge muted">${esc(h.name)}</span>
        </div>
        <div class="sheet-body-note">当前主机存在多条活动连接，请指定隧道归属：</div>
        <div class="tunnel-pick-conn-list">
          ${liveConns.map((c) => {
            const { terms, sftps, tunnels } = getConnConsumers(c.connId);
            return `
              <button type="button" class="tunnel-pick-conn-btn" data-pick-tunnel-conn="${esc(c.connId)}" data-pick-tunnel-rule="${esc(sh.ruleId)}">
                <span>
                  <strong class="mono-inline">${esc(c.connId)}</strong>
                  <small>${terms.length} 终端 · ${sftps.length} SFTP · ${tunnels.length} 隧道</small>
                </span>
                ${svg('chevron')}
              </button>
            `;
          }).join('')}
        </div>
        <div class="sheet-btn-row">
          <button type="button" class="btn-secondary" data-action="close-overlay">取消</button>
          <button type="button" class="btn-cta" data-new-tunnel-conn-rule="${esc(sh.ruleId)}">${svg('bolt')}<span>新建独立连接</span></button>
        </div>
      </section>
    `;
  }

  if (sh.type === 'tunnelmenu') {
    const rule = tunnelRules.find((r) => r.id === sh.ruleId);
    if (!rule) return '';
    const ti = getRuleInstanceForScope(rule.id, d.tunnelScope);
    const st = ti ? ti.state : 'stopped';
    const typeCode = rule.type === 'local' ? 'L' : rule.type === 'remote' ? 'R' : 'D';
    const bindEp = formatTunnelEndpoint(rule.bindHost, rule.bindPort);
    const stateLabel = st === 'running'
      ? `运行中 · ${ti.connId}`
      : st === 'starting'
        ? '启动中…'
        : st === 'failed'
          ? '启动失败'
          : st === 'disconnected'
            ? '连接已断开'
            : '已停止';
    const badgeCls = st === 'running' ? (ti.warning ? 'warn' : 'accent') : st === 'stopped' ? 'muted' : 'warn';

    if (sh.confirmDelete) {
      return `
        <div class="overlay-scrim" data-action="close-overlay"></div>
        <section class="bottom-sheet lg-lens-elevated" role="alertdialog" aria-label="删除运行中隧道确认">
          <div class="sheet-grabber"></div>
          <div class="sheet-title-bar">
            <strong class="ink-danger">${svg('alert')}删除隧道规则</strong>
            <span class="soft-badge mono-inline">${esc(bindEp)}</span>
          </div>
          <div class="sheet-body-note">
            该规则正在运行。删除将<strong class="ink-primary">先停止当前隧道实例</strong>，不会断开同连接的终端或 SFTP。
          </div>
          <div class="sheet-btn-row">
            <button type="button" class="btn-secondary" data-action="cancel-tunnel-menu-delete">返回</button>
            <button type="button" class="btn-danger-fill" data-confirm-delete-tunnel="${esc(rule.id)}">停止并删除</button>
          </div>
        </section>
      `;
    }

    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="dialog" aria-label="管理隧道规则">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong>${esc(rule.name || bindEp)}</strong>
          <span class="soft-badge ${badgeCls}">${typeCode} · ${esc(stateLabel)}</span>
        </div>
        <div class="tunnel-flow-strip">
          ${renderTunnelFlowHTML(rule.type, rule.bindHost, rule.bindPort, rule.targetHost, rule.targetPort, st === 'running')}
        </div>
        ${ti?.error ? `<div class="sheet-status-line danger">${esc(ti.error)}</div>` : ''}
        ${ti?.warning ? `<div class="sheet-status-line warn">${esc(ti.warning)}</div>` : ''}
        <div class="sheet-action-grid cols-4">
          <button type="button" class="sheet-action-btn" data-copy-tunnel="${esc(rule.id)}">${svg('copy')}<span>复制地址</span></button>
          ${st === 'running' || st === 'starting' ? `
            <button type="button" class="sheet-action-btn" data-stop-tunnel-inst="${esc(ti.instId)}">${svg('stop')}<span>${st === 'starting' ? '取消' : '停止'}</span></button>
          ` : `
            <button type="button" class="sheet-action-btn" data-start-tunnel="${esc(rule.id)}">${svg('play')}<span>${st === 'failed' ? '重试' : '启动'}</span></button>
          `}
          <button type="button" class="sheet-action-btn" data-edit-tunnel="${esc(rule.id)}">${svg('edit')}<span>编辑</span></button>
          <button type="button" class="sheet-action-btn danger" data-delete-tunnel="${esc(rule.id)}">${svg('trash')}<span>删除</span></button>
        </div>
      </section>
    `;
  }

  if (sh.type === 'tunneldelete') {
    const rule = tunnelRules.find((r) => r.id === sh.ruleId);
    if (!rule) return '';
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="alertdialog" aria-label="删除运行中隧道确认">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong class="ink-danger">${svg('alert')}删除隧道规则</strong>
          <span class="soft-badge mono-inline">${esc(formatTunnelEndpoint(rule.bindHost, rule.bindPort))}</span>
        </div>
        <div class="sheet-body-note">
          该规则正在运行。删除规则将<strong class="ink-primary">先停止当前运行中的隧道实例</strong>，但不会断开同连接的其他终端或 SFTP。
        </div>
        <div class="sheet-btn-row">
          <button type="button" class="btn-secondary" data-action="close-overlay">取消</button>
          <button type="button" class="btn-danger-fill" data-confirm-delete-tunnel="${esc(rule.id)}">停止并删除</button>
        </div>
      </section>
    `;
  }

  return '';
}

/* ---------------------------------------------------------
 * Screen: SSH Tunnels & Rule Form
 * --------------------------------------------------------- */
function renderTunnelFlowHTML(type, bindHost, bindPort, targetHost, targetPort, animate = true) {
  const bEp = formatTunnelEndpoint(bindHost || '127.0.0.1', bindPort || '端口');
  const tEp = formatTunnelEndpoint(targetHost || '目标地址', targetPort || '端口');

  const isRemote = type === 'remote';
  const dirClass = !animate ? 'is-static' : (isRemote ? 'is-rtl' : 'is-ltr');
  const leftRole = isRemote ? '手机侧' : '手机监听';
  const leftEp = isRemote ? tEp : bEp;
  const rightRole = type === 'dynamic' ? '动态目标' : (isRemote ? '服务器监听' : '服务器侧');
  const rightEp = type === 'dynamic' ? 'SOCKS5 转发' : (isRemote ? bEp : tEp);

  return `
    <div class="tunnel-diagram ${dirClass}" aria-hidden="true">
      <div class="tunnel-node">
        <span class="tunnel-node-icon ${animate && !isRemote ? 'is-source' : ''}">${svg('phone')}</span>
        <span class="tunnel-node-role">${esc(leftRole)}</span>
        <strong class="tunnel-node-ep">${esc(leftEp)}</strong>
      </div>
      <div class="tunnel-wire">
        <span class="tunnel-wire-track">
          ${animate ? '<i class="tunnel-pulse p1"></i><i class="tunnel-pulse p2"></i>' : ''}
        </span>
        <span class="tunnel-wire-badge">${svg('lock')}<span>SSH ${isRemote ? '◀' : '▶'}</span></span>
      </div>
      <div class="tunnel-node">
        <span class="tunnel-node-icon ${animate && isRemote ? 'is-source' : ''}">${svg('server')}</span>
        <span class="tunnel-node-role">${esc(rightRole)}</span>
        <strong class="tunnel-node-ep">${esc(rightEp)}</strong>
      </div>
    </div>
  `;
}

function formatTunnelCompactSubline(r) {
  const bindEp = formatTunnelEndpoint(r.bindHost, r.bindPort);
  if (r.type === 'dynamic') return `SOCKS5 · ${bindEp}`;
  const targetEp = formatTunnelEndpoint(r.targetHost, r.targetPort);
  if (r.type === 'local') return `${bindEp} → 远端 ${targetEp}`;
  return `远端 ${bindEp} → 本机 ${targetEp}`;
}

function renderTunnelsScreen(d) {
  const scope = d.tunnelScope || { mode: 'host', connId: '', hostId: d.hostId || 1, returnRoute: 'hosts' };
  const conn = scope.mode === 'conn' && scope.connId ? getConnection(scope.connId) : null;
  const host = conn ? getHost(conn.hostId) : getHost(scope.hostId);
  const scopedRules = getScopedTunnelRules(scope);
  const isConnDisc = scope.mode === 'conn' && (!conn || conn.state !== 'connected');

  const returnTarget = scope.returnRoute || 'hosts';
  const backLabel = returnTarget === 'terminal' ? '终端' : returnTarget === 'files' ? '文件' : '返回';

  return `
    <header class="nav-row">
      <button type="button" class="text-btn accent" data-action="tunnel-back">${svg('back')}<span>${esc(backLabel)}</span></button>
      <strong class="page-title-sub">端口隧道</strong>
      <div class="nav-actions">
        <button type="button" class="lg-orb-btn" data-action="open-tunnel-more" aria-label="隧道演示选项" title="隧道演示与空状态">${svg('more')}</button>
        <button type="button" class="lg-orb-btn" data-action="new-tunnel-rule" aria-label="新建隧道规则" title="新建端口转发规则">${svg('plus')}</button>
      </div>
    </header>

    <div class="scroll-body tunnel-screen-enter">
      ${isConnDisc ? `
        <div class="term-state-bar">
          <span>底层 SSH 已断开 · 重连后需手动重启隧道</span>
          ${conn ? `<button type="button" class="mini-pill-btn" data-reconnect-conn="${esc(conn.connId)}">重连</button>` : ''}
        </div>
      ` : ''}

      <section class="section-block" aria-label="隧道规则列表">
        <div class="section-eyebrow">
          <span class="tunnel-scope-eyebrow">
            <span class="status-dot ${conn ? (conn.state === 'connected' ? '' : 'warn') : 'idle'}"></span>
            <span>${esc(host.name)}${conn ? ` · ${esc(conn.connId)}` : ''}</span>
          </span>
          <span>${scopedRules.length}</span>
        </div>
        ${scopedRules.length ? `
          <div class="surface-group">
            ${scopedRules.map((r) => {
              const ti = getRuleInstanceForScope(r.id, scope);
              const st = ti ? ti.state : 'stopped';
              const typeCode = r.type === 'local' ? 'L' : r.type === 'remote' ? 'R' : 'D';
              const bindEp = formatTunnelEndpoint(r.bindHost, r.bindPort);
              const glyphCls = st === 'running'
                ? (ti.warning ? 'is-warn' : 'is-running')
                : st === 'failed'
                  ? 'is-danger'
                  : st === 'starting' || st === 'disconnected'
                    ? 'is-warn'
                    : '';

              const inlineBadge = st === 'starting'
                ? `<span class="soft-badge warn">启动中</span>`
                : st === 'failed'
                  ? `<span class="soft-badge warn">失败</span>`
                  : st === 'disconnected'
                    ? `<span class="soft-badge warn">已断开</span>`
                    : (st === 'running' && ti?.warning)
                      ? `<span class="soft-badge warn">目标不可达</span>`
                      : r.allowLan
                        ? `<span class="soft-badge muted">非回环</span>`
                        : '';

              const alertLine = ti?.error
                ? { cls: 'is-error', text: ti.error }
                : ti?.warning
                  ? { cls: 'is-warn', text: ti.warning }
                  : null;

              const isSwitchOn = st === 'running' || st === 'starting';
              const switchAttr = isSwitchOn
                ? `data-stop-tunnel-inst="${esc(ti.instId)}"`
                : `data-start-tunnel="${esc(r.id)}"`;

              return `
                <div class="tunnel-clean-row" data-tunnel-row="${esc(r.id)}">
                  <button type="button" class="tunnel-clean-main" data-tunnel-menu="${esc(r.id)}">
                    <span class="tunnel-glyph ${glyphCls}">${typeCode}</span>
                    <span class="tunnel-clean-meta">
                      <span class="tunnel-clean-title">
                        <strong>${esc(r.name || bindEp)}</strong>
                        ${inlineBadge}
                        ${svg('chevron')}
                      </span>
                      <span class="tunnel-clean-sub">${esc(formatTunnelCompactSubline(r))}</span>
                      ${alertLine ? `<span class="tunnel-meta-line ${alertLine.cls}">${esc(alertLine.text)}</span>` : ''}
                    </span>
                  </button>
                  <button
                    type="button"
                    class="ios-switch tunnel-switch ${st === 'running' ? 'on is-ok' : st === 'starting' ? 'on is-starting' : ''}"
                    ${switchAttr}
                    role="switch"
                    aria-checked="${isSwitchOn}"
                    aria-label="${isSwitchOn ? '停止' : '启动'} ${esc(r.name || bindEp)}"
                  ><i></i></button>
                </div>
              `;
            }).join('')}
          </div>
        ` : `
          <div class="surface-group empty-state-box">
            <div>暂无端口转发规则</div>
            <div style="margin-top:10px">
              <button type="button" class="tunnel-action-pill primary" data-action="new-tunnel-rule">${svg('plus')}<span>新建规则</span></button>
            </div>
          </div>
        `}
      </section>
    </div>

    ${d.popover === 'tunnel-more' ? `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <div class="top-popover lg-lens-elevated" role="menu" aria-label="隧道原型辅助操作">
        <div class="pop-actions-row first">
          <button type="button" data-action="clear-scoped-tunnels">清空当前规则</button>
          <button type="button" data-action="restore-demo-tunnels">恢复示例规则</button>
        </div>
        ${conn && conn.state === 'connected' ? `
          <div class="pop-actions-row">
            <button type="button" data-action="sim-tunnel-disconnect">模拟连接闪断</button>
            <button type="button" class="danger" data-confirm-disconnect-conn="${esc(conn.connId)}">断开整条连接</button>
          </div>
        ` : ''}
      </div>
    ` : ''}
  `;
}

function renderTunnelFormScreen(d) {
  const tf = d.tunnelForm || makeDefaultTunnelForm();
  const isEditing = Boolean(tf.editingRuleId);
  const existingInst = isEditing ? getRuleInstanceForScope(tf.editingRuleId, d.tunnelScope) : null;
  const isRunning = existingInst && (existingInst.state === 'running' || existingInst.state === 'starting');
  const bindGroupTitle = tf.type === 'remote' ? '服务器监听端' : '手机监听端';
  const targetGroupTitle = tf.type === 'local' ? '目标端（由服务器访问）' : '目标端（由手机访问）';

  return `
    <header class="nav-row">
      <button type="button" class="text-btn muted" data-action="cancel-tunnel-form">取消</button>
      <strong class="page-title-sub">${isEditing ? '编辑隧道' : '新建隧道'}</strong>
      <span class="soft-badge accent mono-inline">${tf.type === 'local' ? 'L 本地' : tf.type === 'remote' ? 'R 远程' : 'D SOCKS5'}</span>
    </header>

    <div class="scroll-body form-scroll tunnel-screen-enter">
      ${isRunning ? `
        <div class="tunnel-notice-bar">
          <span>规则正在运行 · 保存修改会先停止当前实例，避免继续使用旧端点</span>
        </div>
      ` : ''}

      <div class="surface-group">
        <div class="form-row">
          <span class="form-label">名称</span>
          <input type="text" class="form-input" data-tunnel-field="name" value="${esc(tf.name)}" placeholder="可选备注，如 API 调试">
        </div>
        <div class="form-row">
          <span class="form-label">类型</span>
          <div class="inline-seg" role="radiogroup" aria-label="转发类型">
            ${[['local', '本地 L'], ['remote', '远程 R'], ['dynamic', '动态 D']].map(([val, txt]) => `
              <button type="button" class="${tf.type === val ? 'active' : ''}" data-tunnel-type="${val}">${txt}</button>
            `).join('')}
          </div>
        </div>
      </div>

      <div class="tunnel-flow-strip" aria-label="转发方向">
        ${renderTunnelFlowHTML(tf.type, tf.bindHost, tf.bindPort, tf.targetHost, tf.targetPort)}
      </div>

      <section class="section-block">
        <div class="section-eyebrow">
          <span>${bindGroupTitle}</span>
        </div>
        <div class="surface-group">
          <div class="form-row ${tf.bindHostInvalid ? 'is-invalid' : ''}">
            <span class="form-label">监听地址</span>
            <input type="text" class="form-input mono" data-tunnel-field="bindHost" value="${esc(tf.bindHost)}" placeholder="127.0.0.1 或 ::1" autocomplete="off" spellcheck="false">
          </div>
          <div class="form-row ${tf.bindPortInvalid ? 'is-invalid' : ''}">
            <span class="form-label">监听端口</span>
            <input type="text" inputmode="numeric" class="form-input mono" data-tunnel-field="bindPort" value="${esc(tf.bindPort)}" placeholder="1–65535" autocomplete="off">
          </div>
          ${tf.type !== 'dynamic' ? `
            <div class="form-row">
              <span class="form-label">允许非回环监听</span>
              <button type="button" class="ios-switch ${tf.allowLan ? 'on' : ''}" data-action="toggle-tunnel-lan" role="switch" aria-checked="${tf.allowLan}" aria-label="允许非回环监听"><i></i></button>
            </div>
            ${tf.allowLan ? `
              <div class="tunnel-inline-note warn">
                允许绑定 0.0.0.0 或局域网地址，同网段设备可能访问；远程监听是否生效仍受服务端 GatewayPorts 策略限制。
              </div>
            ` : ''}
          ` : `
            <div class="tunnel-inline-note">
              无认证 SOCKS5 (TCP CONNECT)，仅监听本机回环；目的地由使用代理的应用指定。
            </div>
          `}
        </div>
        <div class="form-helper-slot" role="alert">${esc(tf.bindError || '')}</div>
      </section>

      ${tf.type !== 'dynamic' ? `
        <section class="section-block">
          <div class="section-eyebrow">
            <span>${targetGroupTitle}</span>
          </div>
          <div class="surface-group">
            <div class="form-row ${tf.targetHostInvalid ? 'is-invalid' : ''}">
              <span class="form-label">目标地址</span>
              <input type="text" class="form-input mono" data-tunnel-field="targetHost" value="${esc(tf.targetHost)}" placeholder="127.0.0.1 / 内网 IP / IPv6" autocomplete="off" spellcheck="false">
            </div>
            <div class="form-row ${tf.targetPortInvalid ? 'is-invalid' : ''}">
              <span class="form-label">目标端口</span>
              <input type="text" inputmode="numeric" class="form-input mono" data-tunnel-field="targetPort" value="${esc(tf.targetPort)}" placeholder="1–65535" autocomplete="off">
            </div>
          </div>
          <div class="form-helper-slot" role="alert">${esc(tf.targetError || '')}</div>
        </section>
      ` : ''}
    </div>

    <div class="form-bottom-bar">
      <button type="button" class="btn-secondary" data-action="save-tunnel-only">${isRunning ? '停止并保存' : '仅保存'}</button>
      <button type="button" class="btn-cta" data-action="save-tunnel-start">${svg('play')}<span>${isRunning ? '保存并重启' : '保存并启动'}</span></button>
    </div>
  `;
}

/* ---------------------------------------------------------
 * Stage Rendering
 * --------------------------------------------------------- */
const ROUTE_TITLES = {
  hosts: '主机与活动会话',
  groups: '主机分组管理',
  terminal: 'SSH 终端',
  files: '文件 · SFTP',
  form: '新建连接',
  tunnels: '端口隧道',
  'tunnel-form': '新建隧道',
  keys: '密钥与已知主机',
  settings: '设置'
};

function renderDeviceHTML(d, idx) {
  const isTerm = d.route === 'terminal';
  const hwMode = document.body.classList.contains('hw-kb-mode');
  const phoneClasses = [
    'phone-frame',
    isTerm ? 'is-terminal' : '',
    isTerm && d.kbOpen && !hwMode ? 'kb-expanded' : '',
    hwMode ? 'hw-keyboard' : ''
  ].filter(Boolean).join(' ');

  let bodyHTML = '';
  switch (d.route) {
    case 'hosts': bodyHTML = renderHostsScreen(d); break;
    case 'groups': bodyHTML = renderGroupsManagerScreen(d); break;
    case 'terminal': bodyHTML = renderTerminalScreen(d); break;
    case 'files': bodyHTML = renderFilesScreen(d); break;
    case 'form': bodyHTML = renderFormScreen(d); break;
    case 'tunnels': bodyHTML = renderTunnelsScreen(d); break;
    case 'tunnel-form': bodyHTML = renderTunnelFormScreen(d); break;
    case 'keys': bodyHTML = renderKeysScreen(d); break;
    case 'settings': bodyHTML = renderSettingsScreen(d); break;
    default: bodyHTML = renderHostsScreen(d);
  }

  const num = String(idx + 1).padStart(2, '0');
  const dynamicRouteTitle = d.route === 'form' && d.form?.editingHostId
    ? '编辑连接'
    : d.route === 'tunnel-form' && d.tunnelForm?.editingRuleId
      ? '编辑隧道'
      : ROUTE_TITLES[d.route];
  const titleText = stageMode === 'overview' ? d.slotTitle : dynamicRouteTitle;

  return `
    <section class="device-slot" data-slot="${idx}">
      <div class="slot-caption">
        <span class="slot-caption-left">
          <span class="slot-idx">${num}</span>
          <strong>${esc(titleText)}</strong>
        </span>
        <span>${esc(stageMode === 'focus' ? THEME_LABELS[currentTheme] : '')}</span>
      </div>
      <div class="${phoneClasses}">
        ${renderStatusBar()}
        <div class="app-viewport">
          ${bodyHTML}
          ${renderSheet(d)}
        </div>
      </div>
    </section>
  `;
}

function renderStage() {
  const grid = document.getElementById('devices-grid');
  document.body.classList.toggle('frameless-mode', stageMode === 'frameless');
  grid.classList.toggle('focus-mode', stageMode === 'focus');
  const list = stageMode === 'overview' ? devices : [devices[0]];
  grid.innerHTML = list.map((d, i) => renderDeviceHTML(d, i)).join('');
  syncStudioButtons();
}

function renderSlot(idx) {
  const grid = document.getElementById('devices-grid');
  if (stageMode !== 'overview' && idx !== 0) return;
  const target = grid.querySelector(`[data-slot="${idx}"]`);
  if (!target) {
    renderStage();
    return;
  }
  const wrapper = document.createElement('div');
  wrapper.innerHTML = renderDeviceHTML(devices[idx], idx).trim();
  target.replaceWith(wrapper.firstElementChild);
}

/* Strictly reserved for invisible OS/background handoffs (Gate 16) */
function showToast(idx, text) {
  const slot = document.querySelector(`[data-slot="${idx}"] .phone-frame`);
  if (!slot) return;
  slot.querySelector('.hud-toast')?.remove();
  const el = document.createElement('div');
  el.className = 'hud-toast lg-lens-elevated';
  el.textContent = text;
  slot.appendChild(el);
  clearTimeout(el._t);
  el._t = setTimeout(() => el.remove(), 1400);
}

function syncStudioButtons() {
  document.querySelectorAll('[data-set-theme]').forEach((b) => {
    b.classList.toggle('active', b.dataset.setTheme === currentTheme);
  });
  document.querySelectorAll('[data-stage-mode]').forEach((b) => {
    b.classList.toggle('active', b.dataset.stageMode === stageMode);
  });
  document.querySelectorAll('[data-scenario]').forEach((b) => {
    b.classList.toggle('active', b.dataset.scenario === activeScenario);
  });
  document.getElementById('btn-opaque')?.classList.toggle('active', glassTransparency === 0);
  document.getElementById('btn-large')?.classList.toggle('active', termFontPx > 13);
  document.getElementById('btn-hwkb')?.classList.toggle('active', document.body.classList.contains('hw-kb-mode'));
}

/* ---------------------------------------------------------
 * Vernier Optical Dial & Spacebar Gesture Cursor Scrubbing
 * --------------------------------------------------------- */
let scrubCtx = null;

function stepTerminalCursor(idx, dx, dy) {
  const d = devices[idx];
  const sess = getSession(d.activeSid);
  if (!sess) return;

  if (sess.mode === 'tui') {
    const maxLine = NVIM_RAW_LINES.length;
    sess.nvimLine = Math.max(1, Math.min(maxLine, (sess.nvimLine || 6) + dy));
    const lineLen = (NVIM_RAW_LINES[sess.nvimLine - 1] || '').length;
    sess.nvimCol = Math.max(0, Math.min(lineLen, (sess.nvimCol ?? 0) + dx));
    const slotEl = document.querySelector(`[data-slot="${idx}"]`);
    const tui = slotEl?.querySelector('.tui-screen');
    if (tui) {
      const dummy = document.createElement('div');
      dummy.innerHTML = renderTerminalContent(d, sess, getHost(sess.hostId)).trim();
      tui.replaceWith(dummy.firstElementChild);
    }
  } else {
    if (!d.cmdInput.length) {
      d.cmdInput = 'docker compose logs -f --tail=20 oxide-api';
      d.cursorPos = Math.floor(d.cmdInput.length / 2);
    }
    clampCursor(d);
    d.cursorPos = Math.max(0, Math.min(d.cmdInput.length, d.cursorPos + dx));
    const hostSpan = document.querySelector(`[data-slot="${idx}"] [data-cursor-host]`);
    if (hostSpan) {
      hostSpan.innerHTML = renderPromptCommandWithCursor(d);
    }
  }
}

document.addEventListener('pointerdown', (ev) => {
  const stepBtn = ev.target.closest('[data-cursor-step]');
  if (stepBtn) return;

  const pad = ev.target.closest('[data-scrub-pad], [data-space-scrub]');
  if (!pad) return;
  const slotEl = pad.closest('[data-slot]');
  if (!slotEl) return;

  const idx = Number(slotEl.dataset.slot);
  const isSpace = pad.hasAttribute('data-space-scrub');
  pad.setPointerCapture?.(ev.pointerId);
  scrubCtx = {
    idx,
    el: pad,
    isSpace,
    moved: false,
    lastX: ev.clientX,
    lastY: ev.clientY,
    accX: 0,
    accY: 0,
    visualOffset: 0
  };
  if (!isSpace) pad.classList.add('scrubbing');
});

document.addEventListener('pointermove', (ev) => {
  if (!scrubCtx) return;
  const dxPx = ev.clientX - scrubCtx.lastX;
  const dyPx = ev.clientY - scrubCtx.lastY;
  scrubCtx.lastX = ev.clientX;
  scrubCtx.lastY = ev.clientY;
  scrubCtx.accX += dxPx;
  scrubCtx.accY += dyPx;
  scrubCtx.visualOffset += dxPx;

  scrubCtx.el.style.setProperty('--dial-pos', `${scrubCtx.visualOffset}px`);

  const stepX = Math.trunc(scrubCtx.accX / 8);
  const stepY = scrubCtx.isSpace ? 0 : Math.trunc(scrubCtx.accY / 13);

  if (stepX !== 0 || stepY !== 0) {
    if (!scrubCtx.moved) {
      scrubCtx.moved = true;
      scrubCtx.el.classList.add('scrubbing');
    }
    scrubCtx.accX -= stepX * 8;
    scrubCtx.accY -= stepY * 13;
    stepTerminalCursor(scrubCtx.idx, stepX, stepY);
  }
});

function finishScrub() {
  if (!scrubCtx) return;
  const ctx = scrubCtx;
  scrubCtx = null;
  ctx.el.classList.remove('scrubbing');
  if (ctx.isSpace && !ctx.moved) {
    const d = devices[ctx.idx];
    const sess = getSession(d.activeSid);
    if (sess && sess.mode !== 'tui') {
      insertAtCursor(d, ' ');
      renderSlot(ctx.idx);
    }
  }
}
document.addEventListener('pointerup', finishScrub);
document.addEventListener('pointercancel', finishScrub);

/* ---------------------------------------------------------
 * Scenario Presets
 * --------------------------------------------------------- */
function applyScenario(name) {
  activeScenario = name;
  if (name === 'overview') {
    stageMode = 'overview';
    renderStage();
    return;
  }
  if (stageMode === 'overview') stageMode = 'focus';
  const d = devices[0];
  d.popover = null;
  d.sheet = null;
  d.pendingConnect = null;
  d.pasteGuard = false;

  switch (name) {
    case 'hosts':
      d.route = 'hosts';
      break;
    case 'groups':
      d.groupReturnRoute = 'hosts';
      d.route = 'groups';
      d.editingGroupIdx = null;
      d.groupError = '';
      break;
    case 'term-kb': {
      let s = getSession(101) || sessions[0];
      if (!s) {
        const h = getHost(1);
        const conn = connections.find((c) => c.hostId === h.id) || createLiveConnection(h);
        conn.state = 'connected';
        s = attachTerminalToConnection(d, conn, h);
      } else {
        const conn = getConnection(s.connId);
        if (conn) conn.state = 'connected';
      }
      s.mode = 'shell';
      d.activeSid = s.sid;
      d.route = 'terminal';
      d.kbOpen = true;
      d.twoRows = true;
      d.ctrlState = 1;
      if (!d.cmdInput) {
        d.cmdInput = 'docker compose logs -f --tail=20 oxide-api';
        d.cursorPos = 23;
      }
      break;
    }
    case 'term-tui': {
      let s = getSession(101) || sessions[0];
      if (!s) {
        const h = getHost(1);
        const conn = connections.find((c) => c.hostId === h.id) || createLiveConnection(h);
        conn.state = 'connected';
        s = attachTerminalToConnection(d, conn, h);
      } else {
        const conn = getConnection(s.connId);
        if (conn) conn.state = 'connected';
      }
      s.mode = 'tui';
      d.activeSid = s.sid;
      d.route = 'terminal';
      d.kbOpen = false;
      d.twoRows = true;
      break;
    }
    case 'term-disconnect': {
      let s = getSession(101) || sessions[0];
      if (!s) {
        const h = getHost(1);
        const conn = createLiveConnection(h);
        s = attachTerminalToConnection(d, conn, h);
      }
      s.mode = 'shell';
      markConnectionDisconnected(s.connId);
      d.activeSid = s.sid;
      d.route = 'terminal';
      d.kbOpen = false;
      break;
    }
    case 'files-hub':
      d.route = 'files';
      d.sftpView = 'hub';
      break;
    case 'files': {
      let sf = getSftpSession('sftp-1') || sftpSessions[0];
      if (!sf) {
        const h = getHost(1);
        const conn = connections.find((c) => c.hostId === h.id) || createLiveConnection(h);
        conn.state = 'connected';
        sf = attachSftpToConnection(d, conn, h, '/srv/oxide-api');
      } else {
        const conn = getConnection(sf.connId);
        if (conn) conn.state = 'connected';
      }
      d.route = 'files';
      d.sftpView = 'browser';
      d.activeSftpId = sf.sftpId;
      d.hostId = sf.hostId;
      d.sftpPath = sf.path;
      d.showDotfiles = true;
      break;
    }
    case 'form':
      d.form = makeDefaultForm();
      d.route = 'form';
      break;
    case 'kbi': {
      d.route = 'hosts';
      renderStage();
      const kbiHost = getHostById(7) || hosts.find((h) => h.authType === 'kbd') || hosts[0];
      if (kbiHost) startConnectFlow(0, { host: kbiHost, intent: 'ssh', forceNewConn: true });
      return;
    }
    case 'tofu': {
      d.route = 'hosts';
      renderStage();
      const tofuHost = getHostById(4) || hosts.find((h) => getHostTrustState(h) === 'untrusted') || hosts[0];
      if (tofuHost) startConnectFlow(0, { host: tofuHost, intent: 'ssh', forceNewConn: true });
      return;
    }
    case 'mismatch': {
      d.route = 'hosts';
      renderStage();
      const mmHost = getHostById(5) || hosts.find((h) => getHostTrustState(h) === 'mismatch') || hosts[0];
      if (mmHost) startConnectFlow(0, { host: mmHost, intent: 'ssh', forceNewConn: true });
      return;
    }
    case 'keys':
      d.route = 'keys';
      d.keysTab = 'private';
      break;
    case 'settings':
      d.route = 'settings';
      d.settingsView = 'root';
      break;
    case 'theme-picker':
      d.route = 'settings';
      d.settingsView = 'theme';
      break;
    case 'tunnels':
      d.tunnelScope = { mode: 'conn', connId: 'conn-1', hostId: 1, returnRoute: 'hosts' };
      d.route = 'tunnels';
      break;
  }
  renderStage();
}

/* ---------------------------------------------------------
 * Command Execution & URI Parsing Helpers
 * --------------------------------------------------------- */
function executeShellCommand(idx) {
  const d = devices[idx];
  const sess = getSession(d.activeSid);
  if (!sess || getSessionConnState(sess) !== 'connected') return;
  const host = getHost(sess.hostId);
  const cmd = d.cmdInput.trim();
  d.cmdInput = '';
  d.cursorPos = 0;

  if (!cmd) {
    sess.history.push({ cmd: '', out: '' });
    renderSlot(idx);
    return;
  }
  if (cmd === 'clear') {
    sess.history = [];
    renderSlot(idx);
    return;
  }
  if (cmd === 'vim' || cmd === 'nvim' || cmd === 'tmux') {
    sess.mode = 'tui';
    renderSlot(idx);
    return;
  }
  if (cmd === 'exit') {
    closeTerminalSession(sess.sid);
    renderStage();
    return;
  }
  const responses = {
    help: 'ls · pwd · whoami · df -h · uptime · vim · clear · exit',
    ls: 'compose.yaml  Caddyfile  config/  logs/  migrations/  release-20261113.tar.zst',
    pwd: sess.cwd || '/srv/oxide-api',
    whoami: host.user,
    'df -h': '/dev/vda1   80G   24G   52G  32% /',
    uptime: '20:04:08 up 42 days, 7:27, 2 users, load average: 0.14, 0.19, 0.12'
  };
  sess.history.push({
    cmd,
    out: responses[cmd] || `已执行: ${cmd}`
  });
  sess.sub = cmd;
  renderStage();
  const canvas = document.querySelector(`[data-slot="${idx}"] .term-canvas`);
  if (canvas) canvas.scrollTop = canvas.scrollHeight;
}

function parseSshUriIntoForm(form, raw) {
  form.uri = raw;
  const cleaned = raw.replace(/^\s*(?:ssh|sftp)\s+/i, '').trim();
  if (!cleaned) return;
  const portMatch = cleaned.match(/(?:-p\s*(\d+)|:(\d+))\b/);
  if (portMatch) form.port = portMatch[1] || portMatch[2];
  const targetMatch = cleaned.match(/([^\s@]+@)?([a-zA-Z0-9.-]+|\[[0-9a-fA-F:]+\])/);
  if (targetMatch) {
    if (targetMatch[1]) form.user = targetMatch[1].slice(0, -1);
    if (targetMatch[2]) {
      form.host = targetMatch[2];
      form.hostError = '';
      if (!form.name || form.name.startsWith('node-')) {
        form.name = 'node-' + targetMatch[2].replace(/[^a-zA-Z0-9]/g, '-').slice(0, 12);
      }
    }
  }
}

function parseQuickTarget(raw) {
  let cleaned = (raw || '').replace(/^\s*(?:ssh|sftp)\s+/i, '').trim();
  if (!cleaned) return null;
  let port = 22;
  const flagPort = cleaned.match(/-p\s*(\d+)/i);
  if (flagPort) {
    port = Number(flagPort[1]) || 22;
    cleaned = cleaned.replace(/-p\s*\d+/i, '').trim();
  }
  let user = '';
  const atIdx = cleaned.indexOf('@');
  if (atIdx > 0) {
    user = cleaned.slice(0, atIdx).trim();
    cleaned = cleaned.slice(atIdx + 1).trim();
  }
  let path = '';
  const colonPath = cleaned.match(/^([^:/\s]+)(?::(\d+))?(?::(\/.*))?$/);
  if (!colonPath) return null;
  const host = colonPath[1];
  if (colonPath[2]) port = Number(colonPath[2]) || 22;
  if (colonPath[3]) path = colonPath[3];
  return { user, host, port, path };
}

/* ---------------------------------------------------------
 * Click / Input / Keyboard Delegation
 * --------------------------------------------------------- */
document.addEventListener('click', (ev) => {
  const themeSwatch = ev.target.closest('[data-set-theme]');
  if (themeSwatch) {
    setTheme(themeSwatch.dataset.setTheme);
    return;
  }

  const stageBtn = ev.target.closest('[data-stage-mode]');
  if (stageBtn) {
    stageMode = stageBtn.dataset.stageMode;
    activeScenario = stageMode === 'overview' ? 'overview' : 'hosts';
    renderStage();
    return;
  }

  const scenBtn = ev.target.closest('[data-scenario]');
  if (scenBtn) {
    applyScenario(scenBtn.dataset.scenario);
    return;
  }

  const globalBtn = ev.target.closest('[data-global]');
  if (globalBtn) {
    const g = globalBtn.dataset.global;
    if (g === 'toggle-opaque') {
      glassTransparency = glassTransparency === 0 ? 36 : 0;
      applyAppearanceSettings();
    }
    if (g === 'toggle-large') {
      const nextMap = { 12: 13, 13: 15, 14: 16, 15: 18, 16: 18, 18: 13 };
      termFontPx = nextMap[termFontPx] || 15;
      applyAppearanceSettings();
    }
    if (g === 'toggle-hwkb') document.body.classList.toggle('hw-kb-mode');
    if (g === 'reset') {
      document.body.classList.remove('hw-kb-mode', 'frameless-mode');
      stageMode = 'overview';
      activeScenario = 'overview';
      currentFont = 'jetbrains';
      termFontPx = 13;
      glassTransparency = 36;
      setTheme('default');
      resetAll();
      return;
    }
    renderStage();
    return;
  }

  const slotEl = ev.target.closest('[data-slot]');
  if (!slotEl) return;
  const idx = Number(slotEl.dataset.slot);
  const d = devices[idx];

  const stepBtn = ev.target.closest('[data-cursor-step]');
  if (stepBtn) {
    stepTerminalCursor(idx, Number(stepBtn.dataset.cursorStep), 0);
    return;
  }

  if (ev.target.closest('[data-space-scrub]')) return;

  const btn = ev.target.closest('button, [data-action], [data-nvim-line]');
  if (!btn || btn.disabled) return;

  if (btn.dataset.themeFilter) {
    d.themeFilter = btn.dataset.themeFilter;
    renderSlot(idx);
    return;
  }

  if (btn.dataset.themePvTab) {
    d.themePreviewTab = btn.dataset.themePvTab;
    renderSlot(idx);
    return;
  }

  if (btn.dataset.setFont) {
    currentFont = btn.dataset.setFont;
    applyAppearanceSettings();
    renderStage();
    return;
  }

  if (btn.dataset.stepFontPx) {
    const delta = Number(btn.dataset.stepFontPx);
    termFontPx = Math.max(8, Math.min(32, +(termFontPx + delta).toFixed(1)));
    applyAppearanceSettings();
    renderStage();
    return;
  }

  if (btn.dataset.nav) {
    const nextRoute = btn.dataset.nav;
    if (nextRoute === 'files' && d.route === 'files' && d.sftpView === 'browser') {
      d.sftpView = 'hub';
    } else if (nextRoute === 'settings' && d.route === 'settings' && d.settingsView !== 'root') {
      d.settingsView = 'root';
    } else {
      d.route = nextRoute;
    }
    d.editingGroupIdx = null;
    d.groupError = '';
    d.popover = null;
    d.sheet = null;
    d.pendingConnect = null;
    renderSlot(idx);
    return;
  }

  if (btn.dataset.filter) {
    d.filter = btn.dataset.filter;
    renderSlot(idx);
    return;
  }

  if (btn.dataset.hostMenu) {
    d.sheet = {
      type: 'hostmenu',
      hostId: Number(btn.dataset.hostMenu),
      creatingGroup: false,
      newGroupName: '',
      groupError: ''
    };
    renderSlot(idx);
    return;
  }

  if (btn.dataset.editHost) {
    const h = getHostById(Number(btn.dataset.editHost));
    if (h) {
      d.sheet = null;
      d.popover = null;
      d.pendingConnect = null;
      d.form = makeFormFromHost(h);
      d.route = 'form';
      renderSlot(idx);
    }
    return;
  }

  if (btn.dataset.assignHostGroup !== undefined) {
    const target = hosts.find((x) => x.id === Number(btn.dataset.targetHost));
    if (target) {
      target.group = btn.dataset.assignHostGroup;
    }
    if (d.sheet) {
      d.sheet.creatingGroup = false;
      d.sheet.groupError = '';
    }
    renderStage();
    return;
  }

  if (btn.dataset.deleteHost) {
    const hid = Number(btn.dataset.deleteHost);
    hosts = hosts.filter((x) => x.id !== hid);
    hosts.forEach((x) => {
      if (x.jumpHostId === hid) x.jumpHostId = null;
    });
    connections
      .filter((c) => c.hostId === hid)
      .map((c) => c.connId)
      .forEach((cid) => disconnectWholeConnection(cid));
    devices.forEach((dev) => {
      if (dev.hostId === hid) dev.hostId = hosts[0]?.id || 0;
      if (dev.sheet?.hostId === hid || dev.sheet?.host?.id === hid) {
        dev.sheet = null;
        dev.pendingConnect = null;
      }
    });
    d.sheet = null;
    d.pendingConnect = null;
    renderStage();
    return;
  }

  if (btn.dataset.selectFormGroup !== undefined) {
    d.form.group = btn.dataset.selectFormGroup;
    d.form.creatingGroup = false;
    d.form.groupError = '';
    renderSlot(idx);
    return;
  }

  if (btn.dataset.selectFormKey) {
    d.form.keyId = btn.dataset.selectFormKey;
    d.form.authError = '';
    renderSlot(idx);
    return;
  }

  if (btn.dataset.groupMove !== undefined) {
    moveHostGroup(Number(btn.dataset.groupIdx), Number(btn.dataset.groupMove));
    d.editingGroupIdx = null;
    d.groupError = '';
    renderStage();
    return;
  }

  if (btn.dataset.groupEdit !== undefined) {
    const gIdx = Number(btn.dataset.groupEdit);
    d.editingGroupIdx = gIdx;
    d.editingGroupValue = hostGroups[gIdx] || '';
    d.groupError = '';
    renderSlot(idx);
    const input = document.querySelector(`[data-slot="${idx}"] [data-rename-group-input]`);
    if (input) {
      input.focus();
      input.select();
    }
    return;
  }

  if (btn.dataset.groupSave !== undefined) {
    const gIdx = Number(btn.dataset.groupSave);
    const rawVal = document.querySelector(`[data-slot="${idx}"] [data-rename-group-input]`)?.value ?? d.editingGroupValue;
    const res = renameHostGroup(gIdx, rawVal);
    if (!res.ok) {
      d.editingGroupValue = rawVal;
      d.groupError = res.error;
      renderSlot(idx);
      document.querySelector(`[data-slot="${idx}"] [data-rename-group-input]`)?.focus();
      return;
    }
    d.editingGroupIdx = null;
    d.groupError = '';
    renderStage();
    return;
  }

  if (btn.dataset.groupDelete !== undefined) {
    deleteHostGroup(Number(btn.dataset.groupDelete));
    d.groupError = '';
    renderStage();
    return;
  }

  if (btn.dataset.enterSession) {
    const s = getSession(Number(btn.dataset.enterSession));
    if (s) {
      d.activeSid = s.sid;
      d.hostId = s.hostId;
      d.route = 'terminal';
      d.popover = null;
      renderSlot(idx);
    }
    return;
  }

  if (btn.dataset.closeSession) {
    closeTerminalSession(Number(btn.dataset.closeSession));
    renderStage();
    return;
  }

  if (btn.dataset.connectHost) {
    const h = getHostById(Number(btn.dataset.connectHost));
    if (h) {
      d.sheet = null;
      d.popover = null;
      startConnectFlow(idx, { host: h, intent: 'ssh' });
    }
    return;
  }

  if (btn.dataset.openSftpHost) {
    const h = getHostById(Number(btn.dataset.openSftpHost));
    if (h) {
      d.sheet = null;
      d.popover = null;
      startConnectFlow(idx, { host: h, intent: 'sftp' });
    }
    return;
  }

  if (btn.dataset.enterSftp) {
    const sf = getSftpSession(btn.dataset.enterSftp);
    if (sf) {
      d.activeSftpId = sf.sftpId;
      d.hostId = sf.hostId;
      d.sftpPath = sf.path;
      d.route = 'files';
      d.sftpView = 'browser';
      d.popover = null;
      renderSlot(idx);
    }
    return;
  }

  if (btn.dataset.reuseConnSftp) {
    const conn = getConnection(btn.dataset.reuseConnSftp);
    if (conn && conn.state === 'connected') {
      attachSftpToConnection(d, conn, getHost(conn.hostId));
      renderStage();
    }
    return;
  }

  if (btn.dataset.closeSftp) {
    closeSftpSession(btn.dataset.closeSftp);
    renderStage();
    return;
  }

  if (btn.dataset.confirmDisconnectConn) {
    d.popover = null;
    d.sheet = { type: 'disconnectconn', connId: btn.dataset.confirmDisconnectConn };
    renderSlot(idx);
    return;
  }

  if (btn.dataset.execDisconnectConn) {
    d.sheet = null;
    disconnectWholeConnection(btn.dataset.execDisconnectConn);
    renderStage();
    return;
  }

  if (btn.dataset.openConnTunnels) {
    const connId = btn.dataset.openConnTunnels;
    const conn = getConnection(connId);
    const hostId = Number(btn.dataset.openHostTunnels || conn?.hostId || d.hostId || 1);
    d.popover = null;
    d.sheet = null;
    d.tunnelScope = { mode: 'conn', connId, hostId, returnRoute: d.route === 'terminal' || d.route === 'files' ? d.route : 'hosts' };
    d.route = 'tunnels';
    renderSlot(idx);
    return;
  }

  if (btn.dataset.openHostTunnels) {
    const hostId = Number(btn.dataset.openHostTunnels);
    d.popover = null;
    d.sheet = null;
    d.tunnelScope = { mode: 'host', connId: '', hostId, returnRoute: 'hosts' };
    d.route = 'tunnels';
    renderSlot(idx);
    return;
  }

  if (btn.dataset.tunnelMenu) {
    d.popover = null;
    d.sheet = { type: 'tunnelmenu', ruleId: btn.dataset.tunnelMenu, confirmDelete: false };
    renderSlot(idx);
    return;
  }

  if (btn.dataset.startTunnel) {
    if (d.sheet?.type === 'tunnelmenu') d.sheet = null;
    startTunnelRule(idx, btn.dataset.startTunnel);
    return;
  }

  if (btn.dataset.stopTunnelInst) {
    if (d.sheet?.type === 'tunnelmenu') d.sheet = null;
    stopTunnelInstance(btn.dataset.stopTunnelInst);
    renderStage();
    return;
  }

  if (btn.dataset.copyTunnel) {
    const rule = tunnelRules.find((r) => r.id === btn.dataset.copyTunnel);
    if (rule) {
      const addr = formatTunnelCopyAddress(rule);
      navigator.clipboard?.writeText?.(addr).catch(() => {});
      if (d.sheet?.type === 'tunnelmenu') {
        d.sheet = null;
        renderSlot(idx);
      }
      showToast(idx, `已复制 ${addr}`);
    }
    return;
  }

  if (btn.dataset.editTunnel) {
    const rule = tunnelRules.find((r) => r.id === btn.dataset.editTunnel);
    if (rule) {
      d.sheet = null;
      d.tunnelForm = makeDefaultTunnelForm(rule);
      d.route = 'tunnel-form';
      renderSlot(idx);
    }
    return;
  }

  if (btn.dataset.deleteTunnel) {
    const ruleId = btn.dataset.deleteTunnel;
    const inst = getRuleInstanceForScope(ruleId, d.tunnelScope);
    if (inst && (inst.state === 'running' || inst.state === 'starting')) {
      if (d.sheet?.type === 'tunnelmenu') {
        d.sheet.confirmDelete = true;
      } else {
        d.sheet = { type: 'tunneldelete', ruleId };
      }
      renderSlot(idx);
    } else {
      d.sheet = null;
      deleteTunnelRuleConfirmed(ruleId);
      renderStage();
    }
    return;
  }

  if (btn.dataset.confirmDeleteTunnel) {
    deleteTunnelRuleConfirmed(btn.dataset.confirmDeleteTunnel);
    d.sheet = null;
    renderStage();
    return;
  }

  if (btn.dataset.pickTunnelConn) {
    const connId = btn.dataset.pickTunnelConn;
    const ruleId = btn.dataset.pickTunnelRule;
    d.sheet = null;
    d.tunnelScope = { mode: 'conn', connId, hostId: getConnection(connId)?.hostId || d.hostId, returnRoute: d.tunnelScope?.returnRoute || 'hosts' };
    execStartTunnelOnConn(idx, ruleId, connId);
    renderStage();
    return;
  }

  if (btn.dataset.newTunnelConnRule) {
    const ruleId = btn.dataset.newTunnelConnRule;
    const rule = tunnelRules.find((r) => r.id === ruleId);
    d.sheet = null;
    if (rule) {
      startConnectFlow(idx, { host: getHost(rule.hostId), intent: 'tunnel', tunnelRuleId: ruleId, forceNewConn: true });
    }
    return;
  }

  if (btn.dataset.tunnelType) {
    const nextType = btn.dataset.tunnelType;
    if (d.tunnelForm) {
      d.tunnelForm.type = nextType;
      d.tunnelForm.bindError = '';
      d.tunnelForm.targetError = '';
      d.tunnelForm.bindHostInvalid = false;
      d.tunnelForm.bindPortInvalid = false;
      d.tunnelForm.targetHostInvalid = false;
      d.tunnelForm.targetPortInvalid = false;
      if (nextType === 'dynamic') {
        d.tunnelForm.allowLan = false;
        if (!isLoopbackHost(d.tunnelForm.bindHost)) d.tunnelForm.bindHost = '127.0.0.1';
      }
      renderSlot(idx);
    }
    return;
  }

  if (btn.dataset.reconnectConn) {
    const conn = getConnection(btn.dataset.reconnectConn);
    if (conn) {
      startConnectFlow(idx, {
        host: getHost(conn.hostId),
        intent: 'reconnect',
        reconnectConnId: conn.connId
      });
    }
    return;
  }

  if (btn.dataset.restartSftpTransfer) {
    const sf = sftpSessions.find((item) => item.sftpId === btn.dataset.restartSftpTransfer);
    if (sf?.transfer?.interrupted && getConnection(sf.connId)?.state === 'connected') {
      sf.transfer = { ...sf.transfer, pct: 0, speed: '等待传输', interrupted: false };
      renderStage();
    }
    return;
  }

  if (btn.dataset.cancelSftpTransfer) {
    const sf = getSftpSession(btn.dataset.cancelSftpTransfer);
    if (sf) {
      sf.transfer = null;
      renderStage();
    }
    return;
  }

  if (btn.dataset.copyFp !== undefined) {
    const fpText = btn.dataset.copyFp;
    navigator.clipboard?.writeText(fpText).catch(() => {});
    if (d.sheet) {
      d.sheet.copied = btn.dataset.copySlot || 'fp';
      renderSlot(idx);
    }
    return;
  }

  if (btn.dataset.tofuChoice) {
    const choice = btn.dataset.tofuChoice;
    if (d.sheet?.type === 'tofu' && choice === 'save') {
      const h = d.sheet.host;
      const sk = d.sheet.serverKey;
      const existing = findKnownHost(h.host, h.port);
      if (existing) {
        existing.algo = sk.algo;
        existing.fp = sk.fp;
      } else {
        knownHosts.unshift({
          host: h.host,
          port: Number(h.port) || 22,
          algo: sk.algo,
          fp: sk.fp
        });
      }
    }
    if (d.pendingConnect) {
      d.pendingConnect.stepTrustDone = true;
      advanceConnectPipeline(idx);
    } else {
      d.sheet = null;
      renderStage();
    }
    return;
  }

  if (btn.dataset.knownDetail !== undefined) {
    d.sheet = {
      type: 'knownhostdetail',
      khIdx: Number(btn.dataset.knownDetail),
      copied: ''
    };
    renderSlot(idx);
    return;
  }

  if (btn.dataset.deleteKnownHost !== undefined) {
    const khIdx = Number(btn.dataset.deleteKnownHost);
    if (khIdx >= 0 && khIdx < knownHosts.length) {
      knownHosts.splice(khIdx, 1);
    }
    d.sheet = null;
    renderStage();
    return;
  }

  if (btn.dataset.keyMenu) {
    const k = getKeyById(btn.dataset.keyMenu);
    if (k) {
      d.sheet = {
        type: 'keymenu',
        keyId: k.id,
        renameValue: k.name,
        confirmDelete: false,
        copied: '',
        error: ''
      };
      renderSlot(idx);
    }
    return;
  }

  if (btn.dataset.keyaddMode) {
    if (d.sheet?.type === 'keyadd') {
      d.sheet.mode = btn.dataset.keyaddMode;
      d.sheet.error = '';
      if (d.sheet.mode === 'generate') {
        d.sheet.name = `id_ed25519_${sshKeys.length + 1}`;
        d.sheet.passphrase = '';
        d.sheet.savePassphrase = false;
      } else if (!d.sheet.pem) {
        const defSample = IMPORT_KEY_SAMPLES.ed25519;
        d.sheet.sampleKey = 'ed25519';
        d.sheet.pem = defSample.pem;
        d.sheet.name = defSample.suggestedName;
        d.sheet.passphrase = '';
        d.sheet.savePassphrase = false;
      }
      renderSlot(idx);
    }
    return;
  }

  if (btn.dataset.loadKeySample) {
    const sk = btn.dataset.loadKeySample;
    const sample = IMPORT_KEY_SAMPLES[sk];
    if (d.sheet?.type === 'keyadd' && sample) {
      d.sheet.sampleKey = sk;
      d.sheet.pem = sample.pem;
      d.sheet.name = sample.suggestedName;
      d.sheet.passphrase = '';
      d.sheet.savePassphrase = false;
      d.sheet.error = '';
      renderSlot(idx);
    }
    return;
  }

  if (btn.dataset.bindMissingKey) {
    const kid = btn.dataset.bindMissingKey;
    if (d.sheet?.type === 'missingkey' && getKeyById(kid)) {
      d.sheet.host.keyId = kid;
      if (d.sheet.host.id > 0) {
        const saved = getHostById(d.sheet.host.id);
        if (saved) saved.keyId = kid;
      }
      advanceConnectPipeline(idx);
    }
    return;
  }

  if (btn.dataset.quickAuth) {
    if (d.sheet) {
      d.sheet.authType = btn.dataset.quickAuth;
      if (d.sheet.authType === 'key' && !d.sheet.keyId && sshKeys[0]) {
        d.sheet.keyId = sshKeys[0].id;
      }
      d.sheet.error = '';
      renderSlot(idx);
    }
    return;
  }

  if (btn.dataset.stagePreview) {
    const item = localStageFiles.find((f) => f.name === btn.dataset.stagePreview);
    if (item) {
      d.sheet = { type: 'filepreview', name: item.name, size: item.size, content: item.content, isLocal: true };
      renderSlot(idx);
    }
    return;
  }

  if (btn.dataset.shareLocal) {
    const fname = btn.dataset.shareLocal;
    d.sheet = null;
    renderSlot(idx);
    showToast(idx, `系统分享面板已调起 · ${fname}`);
    return;
  }

  if (btn.dataset.switchSid) {
    const s = getSession(Number(btn.dataset.switchSid));
    if (s) {
      d.activeSid = s.sid;
      d.hostId = s.hostId;
      d.popover = null;
      renderSlot(idx);
    }
    return;
  }

  if (btn.dataset.mod) {
    const prop = btn.dataset.mod === 'ctrl' ? 'ctrlState' : 'altState';
    d[prop] = (d[prop] + 1) % 3;
    renderSlot(idx);
    return;
  }

  if (btn.dataset.chord) {
    const ch = btn.dataset.chord;
    const sess = getSession(d.activeSid);
    if (!sess || getSessionConnState(sess) !== 'connected') return;
    if (ch === '^C') {
      if (sess.mode === 'shell') {
        sess.history.push({ cmd: d.cmdInput + '^C', out: '' });
        d.cmdInput = '';
        d.cursorPos = 0;
      }
      renderSlot(idx);
    } else if (ch === '^B') {
      sess.mode = 'tui';
      renderSlot(idx);
    }
    return;
  }

  if (btn.dataset.tkey) {
    const key = btn.dataset.tkey;
    const sess = getSession(d.activeSid);
    if (d.pasteGuard && key === 'Esc') {
      d.pasteGuard = false;
      renderSlot(idx);
      return;
    }
    if (!sess || getSessionConnState(sess) !== 'connected') return;
    if (key === '←' || key === '→') {
      stepTerminalCursor(idx, key === '←' ? -1 : 1, 0);
      return;
    }
    if (sess.mode === 'tui') {
      if (key === 'Esc') {
        sess.nvimInsert = false;
      } else if (key === '↓') {
        stepTerminalCursor(idx, 0, 1);
        return;
      } else if (key === '↑') {
        stepTerminalCursor(idx, 0, -1);
        return;
      } else if (key === 'Home') {
        sess.nvimCol = 0;
      } else if (key === 'End') {
        sess.nvimCol = (NVIM_RAW_LINES[sess.nvimLine - 1] || '').length;
      } else if (key === ':') {
        sess.nvimInsert = false;
      }
      if (d.ctrlState === 1) d.ctrlState = 0;
      if (d.altState === 1) d.altState = 0;
      renderSlot(idx);
      return;
    }

    if (key === 'Esc') {
      d.cmdInput = '';
      d.cursorPos = 0;
    } else if (key === 'Home') {
      d.cursorPos = 0;
    } else if (key === 'End') {
      d.cursorPos = d.cmdInput.length;
    } else if (key === '↑') {
      d.cmdInput = 'systemctl status oxide-api';
      d.cursorPos = d.cmdInput.length;
    } else if (key === '↓') {
      d.cmdInput = 'docker compose logs -f --tail=20 oxide-api';
      d.cursorPos = d.cmdInput.length;
    } else if (key === 'Tab') {
      insertAtCursor(d, '  ');
    } else if (['/', '-', '|', ':', '~', '_', '$'].includes(key)) {
      insertAtCursor(d, key);
    }
    if (d.ctrlState === 1) d.ctrlState = 0;
    if (d.altState === 1) d.altState = 0;
    renderSlot(idx);
    return;
  }

  if (btn.dataset.vk !== undefined) {
    const vk = btn.dataset.vk;
    const sess = getSession(d.activeSid);
    if (!sess || getSessionConnState(sess) !== 'connected') return;
    if (d.ctrlState > 0 && vk.toLowerCase() === 'c') {
      sess.history.push({ cmd: d.cmdInput + '^C', out: '' });
      d.cmdInput = '';
      d.cursorPos = 0;
      if (d.ctrlState === 1) d.ctrlState = 0;
      renderSlot(idx);
      return;
    }
    if (sess.mode === 'tui') {
      if (vk === 'i') sess.nvimInsert = true;
      if (vk === 'j') { stepTerminalCursor(idx, 0, 1); return; }
      if (vk === 'k') { stepTerminalCursor(idx, 0, -1); return; }
      if (vk === 'h') { stepTerminalCursor(idx, -1, 0); return; }
      if (vk === 'l') { stepTerminalCursor(idx, 1, 0); return; }
      renderSlot(idx);
      return;
    }
    if (vk === 'BACKSPACE') backspaceAtCursor(d);
    else if (vk === 'ENTER') { executeShellCommand(idx); return; }
    else if (vk !== 'SHIFT') insertAtCursor(d, vk);

    if (d.ctrlState === 1) d.ctrlState = 0;
    if (d.altState === 1) d.altState = 0;
    renderSlot(idx);
    return;
  }

  if (btn.dataset.nvimLine) {
    const sess = getSession(d.activeSid);
    if (sess && getSessionConnState(sess) === 'connected') {
      sess.nvimLine = Number(btn.dataset.nvimLine);
      renderSlot(idx);
    }
    return;
  }

  if (btn.dataset.sftpCd) {
    const curSf = getSftpSession(d.activeSftpId);
    const curConn = curSf ? getConnection(curSf.connId) : null;
    if (curSf && curConn && curConn.state === 'connected' && FILE_TREE[btn.dataset.sftpCd]) {
      curSf.path = btn.dataset.sftpCd;
      d.sftpPath = btn.dataset.sftpCd;
      renderSlot(idx);
    }
    return;
  }

  if (btn.dataset.fileTap) {
    const curSf = getSftpSession(d.activeSftpId);
    const curConn = curSf ? getConnection(curSf.connId) : null;
    if (!curSf || !curConn || curConn.state !== 'connected') return;
    const type = btn.dataset.fileType;
    const name = btn.dataset.fileTap;
    const entries = FILE_TREE[curSf.path] || [];
    const found = entries.find((f) => f.name === name);
    if (type === 'up' && found?.meta && FILE_TREE[found.meta]) {
      curSf.path = found.meta;
      d.sftpPath = found.meta;
    } else if (type === 'dir') {
      const nextPath = `${curSf.path}/${name}`;
      if (FILE_TREE[nextPath]) {
        curSf.path = nextPath;
        d.sftpPath = nextPath;
      }
    } else if (found && !found.binary) {
      d.sheet = { type: 'filepreview', name: found.name, size: found.size, content: found.content, isLocal: false };
    } else if (found) {
      curSf.transfer = { dir: '↓', name: found.name, pct: 42, speed: '7.1 MB/s', interrupted: false };
    }
    renderSlot(idx);
    return;
  }

  if (btn.dataset.downloadFile) {
    const curSf = getSftpSession(d.activeSftpId);
    const curConn = curSf ? getConnection(curSf.connId) : null;
    if (!curSf || !curConn || curConn.state !== 'connected') return;
    const fname = btn.dataset.downloadFile;
    const host = getHost(curSf.hostId);
    const entries = FILE_TREE[curSf.path] || [];
    const found = entries.find((f) => f.name === fname);
    if (found && !localStageFiles.some((x) => x.name === fname)) {
      localStageFiles.unshift({
        name: fname,
        source: host.name,
        size: found.size || '2.0 KB',
        time: '刚刚',
        content: found.content || '[二进制归档文件]'
      });
    }
    d.sheet = null;
    curSf.transfer = { dir: '↓', name: fname, pct: 74, speed: '5.9 MB/s', interrupted: false };
    renderStage();
    return;
  }

  if (btn.dataset.uploadMode) {
    const curSf = getSftpSession(d.activeSftpId);
    const curConn = curSf ? getConnection(curSf.connId) : null;
    d.sheet = null;
    if (curSf && curConn && curConn.state === 'connected') {
      const mode = btn.dataset.uploadMode;
      curSf.transfer = {
        dir: '↑',
        name: mode === 'keep' ? 'compose.yaml.new' : 'compose.yaml',
        pct: 86,
        speed: '3.2 MB/s',
        interrupted: false
      };
    }
    renderSlot(idx);
    return;
  }

  if (btn.dataset.keysTab) {
    d.keysTab = btn.dataset.keysTab;
    renderSlot(idx);
    return;
  }

  if (btn.dataset.authMode) {
    d.form.auth = btn.dataset.authMode;
    invalidateSavedPasswordForEditedTarget(d.form);
    d.form.authError = '';
    renderSlot(idx);
    return;
  }

  switch (btn.dataset.action) {
    case 'focus-term-input':
      slotEl.querySelector('[data-hidden-shell-input]')?.focus({ preventScroll: true });
      break;
    case 'toggle-two-rows':
      d.twoRows = !d.twoRows;
      renderSlot(idx);
      break;
    case 'open-theme-picker':
      d.settingsView = 'theme';
      renderSlot(idx);
      break;
    case 'open-font-picker':
      d.settingsView = 'font';
      renderSlot(idx);
      break;
    case 'settings-back-root':
      d.settingsView = 'root';
      renderSlot(idx);
      break;
    case 'cycle-theme': {
      const order = Object.keys(THEME_LABELS);
      setTheme(order[(order.indexOf(currentTheme) + 1) % order.length]);
      break;
    }
    case 'toggle-search':
      d.searchOpen = !d.searchOpen;
      if (!d.searchOpen) d.query = '';
      renderSlot(idx);
      if (d.searchOpen) document.querySelector(`[data-slot="${idx}"] [data-search-input]`)?.focus();
      break;
    case 'toggle-sftp-search':
      d.sftpSearchOpen = !d.sftpSearchOpen;
      if (!d.sftpSearchOpen) d.sftpQuery = '';
      renderSlot(idx);
      if (d.sftpSearchOpen) document.querySelector(`[data-slot="${idx}"] [data-sftp-search-input]`)?.focus();
      break;
    case 'sftp-back-hub':
      d.sftpView = 'hub';
      d.popover = null;
      renderSlot(idx);
      break;
    case 'toggle-sftp-pop':
      d.popover = d.popover === 'sftp-hosts' ? null : 'sftp-hosts';
      renderSlot(idx);
      break;
    case 'toggle-sftp-more-pop':
      d.popover = d.popover === 'sftp-more' ? null : 'sftp-more';
      renderSlot(idx);
      break;
    case 'quick-ssh-sheet':
      d.sheet = {
        type: 'quickuri',
        uriValue: 'deploy@45.76.102.9',
        authType: 'password',
        keyId: sshKeys[0]?.id || '',
        error: ''
      };
      renderSlot(idx);
      break;
    case 'quick-sftp-sheet':
      d.sheet = {
        type: 'quicksftp',
        uriValue: 'ubuntu@10.0.8.41:/home/ubuntu',
        authType: 'password',
        keyId: sshKeys[0]?.id || '',
        error: ''
      };
      renderSlot(idx);
      break;
    case 'cycle-quick-key': {
      if (d.sheet && sshKeys.length) {
        const curIdx = sshKeys.findIndex((k) => k.id === d.sheet.keyId);
        d.sheet.keyId = sshKeys[(curIdx + 1) % sshKeys.length].id;
        renderSlot(idx);
      }
      break;
    }
    case 'exec-quick-ssh':
    case 'exec-quick-sftp': {
      const isSftp = btn.dataset.action === 'exec-quick-sftp';
      const raw = document.querySelector(`[data-slot="${idx}"] [data-quick-ssh-input]`)?.value ?? d.sheet?.uriValue ?? '';
      const parsed = parseQuickTarget(raw);
      if (!parsed || !parsed.host) {
        if (d.sheet) {
          d.sheet.uriValue = raw;
          d.sheet.error = '请输入有效的 user@host[:port] 地址';
          renderSlot(idx);
        }
        return;
      }
      const matched = hosts.find(
        (h) => h.host === parsed.host && Number(h.port) === Number(parsed.port) && (!parsed.user || h.user === parsed.user)
      );
      if (matched) {
        d.sheet = null;
        startConnectFlow(idx, {
          host: matched,
          intent: isSftp ? 'sftp' : 'ssh',
          sftpPath: parsed.path || matched.defaultPath
        });
        return;
      }
      const qAuth = d.sheet?.authType || 'password';
      const qKeyId = qAuth === 'key' ? (d.sheet?.keyId || sshKeys[0]?.id || '') : '';
      const adhocHost = {
        id: 0,
        isQuickAdhoc: true,
        name: parsed.host,
        host: parsed.host,
        port: parsed.port,
        user: parsed.user || 'root',
        group: '',
        authType: qAuth,
        keyId: qKeyId,
        hasSavedPassword: false,
        emptyPassword: false,
        jumpHostId: null,
        defaultPath: parsed.path || '/srv/oxide-api',
        serverKeyAlgo: 'ECDSA P-256',
        serverKeyFp: 'SHA256:6pL8mN2vQ9xR4tW1yC7hD3sF5gJ0uI8oE4aZ2xK9pL8'
      };
      d.sheet = null;
      startConnectFlow(idx, {
        host: adhocHost,
        intent: isSftp ? 'sftp' : 'ssh',
        sftpPath: parsed.path || '/srv/oxide-api'
      });
      break;
    }
    case 'open-new-form':
      d.sheet = null;
      d.pendingConnect = null;
      d.form = makeDefaultForm();
      d.route = 'form';
      renderSlot(idx);
      break;
    case 'fill-demo-uri':
      parseSshUriIntoForm(d.form, 'ssh root@45.76.102.9 -p 22022');
      d.form.name = 'tokyo-edge-03';
      d.form.hostError = '';
      renderSlot(idx);
      break;
    case 'open-group-manager':
      d.groupReturnRoute = d.route === 'groups' ? (d.groupReturnRoute || 'hosts') : d.route;
      d.route = 'groups';
      d.sheet = null;
      d.popover = null;
      d.editingGroupIdx = null;
      d.groupError = '';
      renderSlot(idx);
      break;
    case 'close-group-manager':
      d.route = d.groupReturnRoute || 'hosts';
      d.editingGroupIdx = null;
      d.groupError = '';
      renderSlot(idx);
      break;
    case 'add-host-group': {
      const rawVal = document.querySelector(`[data-slot="${idx}"] [data-new-group-input]`)?.value ?? d.groupDraft;
      const res = createHostGroup(rawVal);
      if (!res.ok) {
        d.groupDraft = rawVal;
        d.groupError = res.error;
        renderSlot(idx);
        document.querySelector(`[data-slot="${idx}"] [data-new-group-input]`)?.focus();
        break;
      }
      d.groupDraft = '';
      d.groupError = '';
      renderStage();
      break;
    }
    case 'cancel-group-edit':
      d.editingGroupIdx = null;
      d.groupError = '';
      renderSlot(idx);
      break;
    case 'toggle-form-new-group':
      d.form.creatingGroup = !d.form.creatingGroup;
      d.form.groupError = '';
      renderSlot(idx);
      if (d.form.creatingGroup) {
        document.querySelector(`[data-slot="${idx}"] [data-form-new-group-input]`)?.focus();
      }
      break;
    case 'confirm-form-new-group': {
      const rawVal = document.querySelector(`[data-slot="${idx}"] [data-form-new-group-input]`)?.value ?? d.form.newGroupName;
      const res = createHostGroup(rawVal);
      if (!res.ok) {
        d.form.newGroupName = rawVal;
        d.form.groupError = res.error;
        renderSlot(idx);
        document.querySelector(`[data-slot="${idx}"] [data-form-new-group-input]`)?.focus();
        break;
      }
      d.form.group = res.name;
      d.form.newGroupName = '';
      d.form.creatingGroup = false;
      d.form.groupError = '';
      renderStage();
      break;
    }
    case 'toggle-sheet-new-group':
      if (d.sheet) {
        d.sheet.creatingGroup = !d.sheet.creatingGroup;
        d.sheet.groupError = '';
        renderSlot(idx);
        if (d.sheet.creatingGroup) {
          document.querySelector(`[data-slot="${idx}"] [data-sheet-new-group-input]`)?.focus();
        }
      }
      break;
    case 'confirm-sheet-new-group': {
      if (d.sheet?.type === 'hostmenu') {
        const rawVal = document.querySelector(`[data-slot="${idx}"] [data-sheet-new-group-input]`)?.value ?? d.sheet.newGroupName;
        const res = createHostGroup(rawVal);
        if (!res.ok) {
          d.sheet.newGroupName = rawVal;
          d.sheet.groupError = res.error;
          renderSlot(idx);
          document.querySelector(`[data-slot="${idx}"] [data-sheet-new-group-input]`)?.focus();
          break;
        }
        const target = hosts.find((x) => x.id === d.sheet.hostId);
        if (target) target.group = res.name;
        d.sheet.newGroupName = '';
        d.sheet.creatingGroup = false;
        d.sheet.groupError = '';
        renderStage();
      }
      break;
    }
    case 'cycle-jump': {
      const candidates = [null, ...hosts.filter((x) => x.id !== d.form.editingHostId).map((x) => x.id)];
      const curIdx = candidates.indexOf(d.form.jumpHostId ?? null);
      d.form.jumpHostId = candidates[(curIdx + 1) % candidates.length];
      renderSlot(idx);
      break;
    }
    case 'set-password-entry': {
      const askPassword = btn.dataset.ask === 'true';
      if (Boolean(d.form.askPassword) === askPassword) break;
      d.form.askPassword = askPassword;
      d.form.password = '';
      d.form.emptyPassword = false;
      d.form.savePassword = false;
      d.form.keepExistingPassword = false;
      d.form.authError = '';
      renderSlot(idx);
      break;
    }
    case 'toggle-pw':
      d.form.showPw = !d.form.showPw;
      renderSlot(idx);
      break;
    case 'toggle-save-password':
      d.form.savePassword = !d.form.savePassword;
      if (!d.form.savePassword) d.form.keepExistingPassword = false;
      d.form.authError = '';
      renderSlot(idx);
      break;
    case 'toggle-empty-password':
      d.form.emptyPassword = !d.form.emptyPassword;
      if (d.form.emptyPassword) d.form.password = '';
      d.form.authError = '';
      renderSlot(idx);
      break;
    case 'save-host-only':
    case 'save-and-connect': {
      const f = d.form;
      invalidateSavedPasswordForEditedTarget(f);
      f.hostError = '';
      f.authError = '';
      if (!f.host.trim()) {
        f.hostError = '请填写主机 IP 或域名';
        renderSlot(idx);
        document.querySelector(`[data-slot="${idx}"] [data-form-field="host"]`)?.focus();
        return;
      }
      if (f.auth === 'key' && (!f.keyId || !getKeyById(f.keyId))) {
        f.authError = '请选择一把托管密钥，或先导入 / 生成私钥';
        renderSlot(idx);
        return;
      }
      if (f.auth === 'password' && !f.askPassword && !f.emptyPassword && !f.password && !f.keepExistingPassword
          && (f.savePassword || btn.dataset.action === 'save-and-connect')) {
        f.authError = '请输入密码，或选择连接时询问。';
        renderSlot(idx);
        return;
      }

      const existing = f.editingHostId ? getHostById(f.editingHostId) : null;
      const savedHost = existing || {
        id: Math.max(0, ...hosts.map((h) => h.id)) + 1,
        defaultPath: '/srv/oxide-api',
        serverKeyAlgo: 'Ed25519',
        serverKeyFp: 'SHA256:6pL8mN2vQ9xR4tW1yC7hD3sF5gJ0uI8oE4aZ2xK9pL8'
      };
      savedHost.name = f.name.trim() || f.host.trim();
      savedHost.host = f.host.trim();
      savedHost.port = Number(f.port) || 22;
      savedHost.user = f.user.trim() || 'root';
      savedHost.group = f.group || '';
      savedHost.authType = f.auth;
      savedHost.keyId = f.auth === 'key' ? f.keyId : '';
      const rememberPassword = f.auth === 'password' && !f.askPassword && !f.emptyPassword && Boolean(f.savePassword);
      savedHost.hasSavedPassword = rememberPassword
        && (btn.dataset.action === 'save-host-only' || f.keepExistingPassword);
      savedHost.emptyPassword = f.auth === 'password' && !f.askPassword && Boolean(f.emptyPassword);
      savedHost.jumpHostId = f.jumpHostId || null;

      if (!existing) {
        hosts.unshift(savedHost);
      }

      const ephemPw = f.auth === 'password' && !f.askPassword && !f.emptyPassword ? f.password : '';
      f.password = '';
      if (btn.dataset.action === 'save-host-only') {
        d.route = 'hosts';
        renderStage();
      } else {
        const ephemEmpty = f.auth === 'password' && !f.askPassword && Boolean(f.emptyPassword);
        startConnectFlow(idx, {
          host: savedHost,
          intent: 'ssh',
          forceNewConn: Boolean(existing),
          ephemeralPassword: ephemPw,
          rememberPassword,
          emptyPasswordConfirmed: ephemEmpty
        });
      }
      break;
    }
    case 'replace-host-key': {
      if (d.sheet?.type === 'mismatch') {
        const h = d.sheet.host;
        const sk = d.sheet.serverKey;
        const kh = findKnownHost(h.host, h.port);
        if (kh) {
          kh.algo = sk.algo;
          kh.fp = sk.fp;
        } else {
          knownHosts.unshift({ host: h.host, port: Number(h.port) || 22, algo: sk.algo, fp: sk.fp });
        }
        if (d.pendingConnect) {
          d.pendingConnect.stepTrustDone = true;
          advanceConnectPipeline(idx);
        } else {
          d.sheet = null;
          renderStage();
        }
      }
      break;
    }
    case 'toggle-sheet-secret':
      if (d.sheet) {
        if ('showPass' in d.sheet) d.sheet.showPass = !d.sheet.showPass;
        if ('showPw' in d.sheet) d.sheet.showPw = !d.sheet.showPw;
        renderSlot(idx);
      }
      break;
    case 'toggle-unlock-save':
      if (d.sheet?.type === 'keyunlock') {
        d.sheet.savePassphrase = !d.sheet.savePassphrase;
        renderSlot(idx);
      }
      break;
    case 'confirm-key-unlock': {
      const sh = d.sheet;
      if (sh?.type === 'keyunlock') {
        const key = getKeyById(sh.keyId);
        const rawPass = document.querySelector(`[data-slot="${idx}"] [data-unlock-passphrase-input]`)?.value ?? sh.passphrase;
        sh.passphrase = rawPass;
        if (!rawPass) {
          sh.error = '请输入私钥口令';
          renderSlot(idx);
          return;
        }
        const expected = key?.passphrase || 'oxide';
        if (rawPass !== expected) {
          sh.error = '私钥口令错误，无法解密该私钥';
          renderSlot(idx);
          return;
        }
        if (key && sh.savePassphrase) {
          key.savedPassphrase = true;
        }
        sh.passphrase = '';
        sh.error = '';
        if (d.pendingConnect) {
          d.pendingConnect.stepKeyUnlocked = true;
          advanceConnectPipeline(idx);
        } else {
          d.sheet = null;
          renderStage();
        }
      }
      break;
    }
    case 'toggle-conn-save-pw':
      if (d.sheet?.type === 'pwprompt') {
        d.sheet.savePassword = !d.sheet.savePassword;
        d.sheet.error = '';
        renderSlot(idx);
      }
      break;
    case 'toggle-conn-empty-pw':
      if (d.sheet?.type === 'pwprompt') {
        d.sheet.useEmptyPassword = !d.sheet.useEmptyPassword;
        if (d.sheet.useEmptyPassword) d.sheet.password = '';
        d.sheet.error = '';
        renderSlot(idx);
      }
      break;
    case 'confirm-conn-password': {
      const sh = d.sheet;
      if (sh?.type === 'pwprompt') {
        const rawPw = document.querySelector(`[data-slot="${idx}"] [data-conn-password-input]`)?.value ?? sh.password;
        sh.password = rawPw;
        if (!sh.useEmptyPassword && !rawPw) {
          sh.error = '尚未输入密码；若服务端允许空密码，请开启「明确使用空密码」';
          renderSlot(idx);
          return;
        }
        if (!sh.useEmptyPassword && rawPw === 'wrong') {
          sh.error = '认证失败：密码错误，请重试';
          renderSlot(idx);
          return;
        }
        if (sh.savePassword && sh.host.id > 0) {
          const target = getHostById(sh.host.id);
          if (target) {
            target.hasSavedPassword = !sh.useEmptyPassword;
            target.emptyPassword = Boolean(sh.useEmptyPassword);
          }
        }
        sh.password = '';
        sh.error = '';
        if (d.pendingConnect) {
          d.pendingConnect.stepAuthDone = true;
          advanceConnectPipeline(idx);
        } else {
          d.sheet = null;
          renderStage();
        }
      }
      break;
    }
    case 'submit-kbi-round': {
      const sh = d.sheet;
      if (sh?.type === 'kbi') {
        if (sh.round === 1) {
          const v0 = document.querySelector(`[data-slot="${idx}"] [data-kbi-input="v0"]`)?.value ?? sh.v0;
          const v1 = document.querySelector(`[data-slot="${idx}"] [data-kbi-input="v1"]`)?.value ?? sh.v1;
          sh.v0 = v0;
          sh.v1 = v1;
          if (!v0) {
            sh.error = '请填写 LDAP Password';
            renderSlot(idx);
            return;
          }
          if (v0 === 'wrong') {
            sh.error = '第 1 轮键盘交互验证失败，请核对凭据后重试';
            renderSlot(idx);
            return;
          }
          sh.round = 2;
          sh.v0 = '';
          sh.v1 = '';
          sh.error = '';
          renderSlot(idx);
        } else {
          const code = document.querySelector(`[data-slot="${idx}"] [data-kbi-input="code"]`)?.value ?? sh.code;
          sh.code = code;
          if (!code.trim()) {
            sh.error = '请输入动态验证码';
            renderSlot(idx);
            return;
          }
          if (code.trim() === '000000') {
            sh.error = '验证码无效，请重新输入';
            renderSlot(idx);
            return;
          }
          sh.code = '';
          sh.error = '';
          if (d.pendingConnect) {
            d.pendingConnect.stepAuthDone = true;
            advanceConnectPipeline(idx);
          } else {
            d.sheet = null;
            renderStage();
          }
        }
      }
      break;
    }
    case 'toggle-session-pop':
      d.popover = d.popover === 'sessions' ? null : 'sessions';
      renderSlot(idx);
      break;
    case 'toggle-more-pop':
      d.popover = d.popover === 'more' ? null : 'more';
      renderSlot(idx);
      break;
    case 'close-overlay':
      d.popover = null;
      d.sheet = null;
      d.pendingConnect = null;
      renderSlot(idx);
      break;
    case 'toggle-tui': {
      const s = getSession(d.activeSid);
      if (s && getSessionConnState(s) === 'connected') {
        s.mode = s.mode === 'tui' ? 'shell' : 'tui';
      }
      d.popover = null;
      renderStage();
      break;
    }
    case 'sim-disconnect': {
      const s = getSession(d.activeSid);
      if (s) markConnectionDisconnected(s.connId);
      d.popover = null;
      renderStage();
      break;
    }
    case 'sim-sftp-disconnect': {
      const curSf = getSftpSession(d.activeSftpId);
      if (curSf) markConnectionDisconnected(curSf.connId);
      d.popover = null;
      renderStage();
      break;
    }
    case 'dup-shell': {
      const cur = getSession(d.activeSid);
      const conn = cur ? getConnection(cur.connId) : null;
      d.popover = null;
      if (conn && conn.state === 'connected') {
        attachTerminalToConnection(d, conn, getHost(cur.hostId));
        renderStage();
      } else if (cur) {
        startConnectFlow(idx, {
          host: getHost(cur.hostId),
          intent: 'reconnect',
          reconnectConnId: cur.connId
        });
      }
      break;
    }
    case 'new-conn-shell': {
      const cur = getSession(d.activeSid);
      d.popover = null;
      startConnectFlow(idx, {
        host: getHost(cur ? cur.hostId : d.hostId),
        intent: 'ssh',
        forceNewConn: true
      });
      break;
    }
    case 'new-conn-sftp': {
      const curSf = getSftpSession(d.activeSftpId);
      d.popover = null;
      startConnectFlow(idx, {
        host: getHost(curSf ? curSf.hostId : d.hostId),
        intent: 'sftp',
        forceNewConn: true
      });
      break;
    }
    case 'trigger-paste':
      d.popover = null;
      d.pasteGuard = !d.pasteGuard;
      renderSlot(idx);
      break;
    case 'cancel-paste':
      d.pasteGuard = false;
      renderSlot(idx);
      break;
    case 'confirm-paste':
      d.pasteGuard = false;
      d.cmdInput = 'systemctl restart oxide-api && journalctl -u oxide-api -n 20';
      d.cursorPos = d.cmdInput.length;
      renderSlot(idx);
      break;
    case 'toggle-kb':
      d.kbOpen = !d.kbOpen;
      renderSlot(idx);
      break;
    case 'toggle-dotfiles':
      d.showDotfiles = !d.showDotfiles;
      renderSlot(idx);
      break;
    case 'sftp-upload':
      d.sheet = { type: 'overwrite' };
      renderSlot(idx);
      break;
    case 'open-key-sheet':
    case 'open-key-sheet-from-form': {
      const defSample = IMPORT_KEY_SAMPLES.ed25519;
      d.sheet = {
        type: 'keyadd',
        mode: 'import',
        returnToForm: btn.dataset.action === 'open-key-sheet-from-form',
        sampleKey: 'ed25519',
        pem: defSample.pem,
        name: defSample.suggestedName,
        passphrase: '',
        showPass: false,
        savePassphrase: false,
        error: ''
      };
      renderSlot(idx);
      break;
    }
    case 'toggle-keyadd-save-pass':
      if (d.sheet?.type === 'keyadd') {
        d.sheet.savePassphrase = !d.sheet.savePassphrase;
        renderSlot(idx);
      }
      break;
    case 'close-keyadd':
      d.sheet = null;
      renderSlot(idx);
      break;
    case 'confirm-keyadd': {
      const sh = d.sheet;
      if (sh?.type !== 'keyadd') break;
      const rawName = document.querySelector(`[data-slot="${idx}"] [data-new-key-name]`)?.value?.trim();
      const rawPass = document.querySelector(`[data-slot="${idx}"] [data-import-passphrase-input]`)?.value ?? sh.passphrase;
      sh.name = rawName || sh.name;
      sh.passphrase = rawPass;

      if (sh.mode === 'import') {
        const rawPem = document.querySelector(`[data-slot="${idx}"] [data-key-pem-input]`)?.value ?? sh.pem;
        sh.pem = rawPem;
        const parsed = inspectImportedKeyMaterial(rawPem);
        if (parsed.status === 'empty' || parsed.status === 'unsupported') {
          sh.error = parsed.message;
          renderSlot(idx);
          return;
        }
        if (parsed.status === 'encrypted') {
          if (!rawPass) {
            sh.error = '该私钥受口令保护，请输入私钥口令以完成验证';
            renderSlot(idx);
            return;
          }
          const sample = IMPORT_KEY_SAMPLES[sh.sampleKey];
          const expected = sample?.expectedPass || 'oxide';
          if (rawPass === 'wrong' || (sample?.expectedPass && rawPass !== expected)) {
            sh.error = '私钥口令错误，无法解密该私钥';
            renderSlot(idx);
            return;
          }
        }
        const newKey = {
          id: `k${Date.now()}`,
          name: rawName || `imported_${parsed.algo.toLowerCase().replace(/[^a-z0-9]/g, '_')}`,
          algo: parsed.algo,
          encrypted: parsed.encrypted,
          passphrase: parsed.encrypted ? rawPass : '',
          savedPassphrase: parsed.encrypted ? Boolean(sh.savePassphrase) : false,
          fp: parsed.algo.startsWith('RSA')
            ? 'SHA256:4rT8yU2iO6pA9sD1fG3hJ5kL7zX9cV2bN4mQ6wE8rT0'
            : 'SHA256:7xP2mK4rT8yU1iO3pA5sD7fG9hJ1kL3zX5cV7bN9mQ2'
        };
        sshKeys.unshift(newKey);
        if (sh.returnToForm) {
          d.form.keyId = newKey.id;
          d.form.authError = '';
        } else {
          d.keysTab = 'private';
        }
        d.sheet = null;
        renderStage();
      } else {
        const keyName = rawName || `id_ed25519_${sshKeys.length + 1}`;
        const hasPass = Boolean(rawPass);
        const newKey = {
          id: `k${Date.now()}`,
          name: keyName,
          algo: 'Ed25519',
          encrypted: hasPass,
          passphrase: hasPass ? rawPass : '',
          savedPassphrase: hasPass ? Boolean(sh.savePassphrase) : false,
          fp: 'SHA256:7xP2mN4vQ9xR4tW1yC7hD3sF5gJ0uI8oE4aZ2xK9kM4R'
        };
        sshKeys.unshift(newKey);
        if (sh.returnToForm) {
          d.form.keyId = newKey.id;
          d.form.authError = '';
        } else {
          d.keysTab = 'private';
        }
        d.sheet = null;
        renderStage();
      }
      break;
    }
    case 'save-key-rename': {
      const sh = d.sheet;
      if (sh?.type === 'keymenu') {
        const val = (document.querySelector(`[data-slot="${idx}"] [data-rename-key-input]`)?.value ?? sh.renameValue).trim();
        if (!val) {
          sh.error = '密钥显示名称不能为空';
          renderSlot(idx);
          return;
        }
        const key = getKeyById(sh.keyId);
        if (key) key.name = val;
        sh.renameValue = val;
        sh.error = '';
        renderStage();
      }
      break;
    }
    case 'clear-saved-key-pass': {
      const sh = d.sheet;
      if (sh?.type === 'keymenu') {
        const key = getKeyById(sh.keyId);
        if (key) key.savedPassphrase = false;
        renderStage();
      }
      break;
    }
    case 'ask-key-delete':
      if (d.sheet?.type === 'keymenu') {
        d.sheet.confirmDelete = true;
        renderSlot(idx);
      }
      break;
    case 'cancel-key-delete':
      if (d.sheet?.type === 'keymenu') {
        d.sheet.confirmDelete = false;
        renderSlot(idx);
      }
      break;
    case 'confirm-key-delete': {
      const sh = d.sheet;
      if (sh?.type === 'keymenu') {
        const kid = sh.keyId;
        sshKeys = sshKeys.filter((k) => k.id !== kid);
        hosts.forEach((h) => {
          if (h.authType === 'key' && h.keyId === kid) h.keyId = '';
        });
        devices.forEach((dev) => {
          if (dev.form.keyId === kid) dev.form.keyId = '';
        });
        d.sheet = null;
        renderStage();
      }
      break;
    }
    case 'open-term-tunnels': {
      const sess = getSession(d.activeSid);
      d.popover = null;
      d.tunnelScope = { mode: 'conn', connId: sess?.connId || '', hostId: sess?.hostId || d.hostId, returnRoute: 'terminal' };
      d.route = 'tunnels';
      renderSlot(idx);
      break;
    }
    case 'open-sftp-tunnels': {
      const sf = getSftpSession(d.activeSftpId);
      d.popover = null;
      d.tunnelScope = { mode: 'conn', connId: sf?.connId || '', hostId: sf?.hostId || d.hostId, returnRoute: 'files' };
      d.route = 'tunnels';
      renderSlot(idx);
      break;
    }
    case 'tunnel-back':
      d.popover = null;
      d.route = d.tunnelScope?.returnRoute || 'hosts';
      renderSlot(idx);
      break;
    case 'open-tunnel-more':
      d.popover = d.popover === 'tunnel-more' ? null : 'tunnel-more';
      renderSlot(idx);
      break;
    case 'new-tunnel-rule':
      d.popover = null;
      d.tunnelForm = makeDefaultTunnelForm();
      d.route = 'tunnel-form';
      renderSlot(idx);
      break;
    case 'clear-scoped-tunnels': {
      const scopedIds = new Set(getScopedTunnelRules(d.tunnelScope).map((r) => r.id));
      scopedIds.forEach((id) => deleteTunnelRuleConfirmed(id));
      d.popover = null;
      renderStage();
      break;
    }
    case 'restore-demo-tunnels':
      tunnelRules = INITIAL_TUNNEL_RULES.map((r) => ({ ...r }));
      tunnelInstances = INITIAL_TUNNEL_INSTANCES.map((ti) => ({ ...ti }));
      d.popover = null;
      renderStage();
      break;
    case 'sim-tunnel-disconnect':
      if (d.tunnelScope?.connId) {
        markConnectionDisconnected(d.tunnelScope.connId);
      }
      d.popover = null;
      renderStage();
      break;
    case 'cancel-tunnel-form':
      d.route = 'tunnels';
      renderSlot(idx);
      break;
    case 'cancel-tunnel-menu-delete':
      if (d.sheet?.type === 'tunnelmenu') {
        d.sheet.confirmDelete = false;
        renderSlot(idx);
      }
      break;
    case 'toggle-tunnel-lan':
      if (d.tunnelForm && d.tunnelForm.type !== 'dynamic') {
        d.tunnelForm.allowLan = !d.tunnelForm.allowLan;
        d.tunnelForm.bindError = '';
        d.tunnelForm.bindHostInvalid = false;
        renderSlot(idx);
      }
      break;
    case 'save-tunnel-only':
    case 'save-tunnel-start': {
      const tf = d.tunnelForm;
      if (!tf || !validateTunnelForm(tf)) {
        renderSlot(idx);
        return;
      }
      const scope = d.tunnelScope || { mode: 'host', connId: '', hostId: d.hostId || 1, returnRoute: 'hosts' };
      const bindPort = Number(tf.bindPort.trim());
      const targetPort = tf.type === 'dynamic' ? '' : Number(tf.targetPort.trim());
      const isEphemeral = scope.hostId <= 0 && scope.connId;
      let savedRule = null;

      if (tf.editingRuleId) {
        savedRule = tunnelRules.find((r) => r.id === tf.editingRuleId);
        if (savedRule) {
          const prevInst = getRuleInstanceForScope(savedRule.id, scope);
          if (prevInst && (prevInst.state === 'running' || prevInst.state === 'starting')) {
            stopTunnelInstance(prevInst.instId);
          }
          savedRule.type = tf.type;
          savedRule.name = tf.name.trim();
          savedRule.bindHost = tf.bindHost.trim();
          savedRule.bindPort = bindPort;
          savedRule.targetHost = tf.type === 'dynamic' ? '' : tf.targetHost.trim();
          savedRule.targetPort = targetPort;
          savedRule.allowLan = tf.type !== 'dynamic' && tf.allowLan;
        }
      } else {
        savedRule = {
          id: `tun-${nextTunSeq++}`,
          hostId: scope.hostId,
          ephemeralConnId: isEphemeral ? scope.connId : null,
          type: tf.type,
          name: tf.name.trim(),
          bindHost: tf.bindHost.trim(),
          bindPort,
          targetHost: tf.type === 'dynamic' ? '' : tf.targetHost.trim(),
          targetPort,
          allowLan: tf.type !== 'dynamic' && tf.allowLan
        };
        tunnelRules.unshift(savedRule);
      }

      d.route = 'tunnels';
      if (btn.dataset.action === 'save-tunnel-start' && savedRule) {
        startTunnelRule(idx, savedRule.id);
      } else {
        renderStage();
      }
      break;
    }
  }
});

document.addEventListener('input', (ev) => {
  const slotEl = ev.target.closest('[data-slot]');
  if (!slotEl) return;
  const idx = Number(slotEl.dataset.slot);
  const d = devices[idx];

  if (ev.target.matches('[data-tunnel-field]')) {
    const field = ev.target.dataset.tunnelField;
    if (d.tunnelForm) {
      d.tunnelForm[field] = ev.target.value;
      if (field === 'bindHost' || field === 'bindPort') {
        d.tunnelForm.bindError = '';
        d.tunnelForm.bindHostInvalid = false;
        d.tunnelForm.bindPortInvalid = false;
      } else if (field === 'targetHost' || field === 'targetPort') {
        d.tunnelForm.targetError = '';
        d.tunnelForm.targetHostInvalid = false;
        d.tunnelForm.targetPortInvalid = false;
      }
      const flowEl = document.querySelector(`[data-slot="${idx}"] .tunnel-flow-strip`);
      if (flowEl) {
        flowEl.innerHTML = renderTunnelFlowHTML(
          d.tunnelForm.type,
          d.tunnelForm.bindHost,
          d.tunnelForm.bindPort,
          d.tunnelForm.targetHost,
          d.tunnelForm.targetPort
        );
      }
    }
    return;
  }

  if (ev.target.matches('[data-search-input]')) {
    d.query = ev.target.value;
    const pos = ev.target.selectionStart;
    renderSlot(idx);
    const input = document.querySelector(`[data-slot="${idx}"] [data-search-input]`);
    if (input) {
      input.focus();
      input.setSelectionRange(pos, pos);
    }
    return;
  }

  if (ev.target.matches('[data-sftp-search-input]')) {
    d.sftpQuery = ev.target.value;
    const pos = ev.target.selectionStart;
    renderSlot(idx);
    const input = document.querySelector(`[data-slot="${idx}"] [data-sftp-search-input]`);
    if (input) {
      input.focus();
      input.setSelectionRange(pos, pos);
    }
    return;
  }

  if (ev.target.matches('[data-hidden-shell-input]')) {
    d.cmdInput = ev.target.value;
    d.cursorPos = ev.target.selectionStart ?? d.cmdInput.length;
    const hostSpan = slotEl.querySelector('[data-cursor-host]');
    if (hostSpan) hostSpan.innerHTML = renderPromptCommandWithCursor(d);
    return;
  }

  if (ev.target.matches('[data-uri-input]')) {
    parseSshUriIntoForm(d.form, ev.target.value);
    const pos = ev.target.selectionStart;
    renderSlot(idx);
    const input = document.querySelector(`[data-slot="${idx}"] [data-uri-input]`);
    if (input) {
      input.focus();
      input.setSelectionRange(pos, pos);
    }
    return;
  }

  if (ev.target.matches('[data-font-px-input]')) {
    const parsed = parseFloat(ev.target.value);
    if (!Number.isNaN(parsed) && parsed >= 8 && parsed <= 32) {
      termFontPx = +parsed.toFixed(1);
      applyAppearanceSettings();
      document.querySelectorAll('[data-font-px-input]').forEach((el) => {
        if (el !== ev.target) el.value = String(termFontPx);
      });
      document.querySelectorAll('[data-font-px-only]').forEach((el) => {
        el.textContent = `${termFontPx}px`;
      });
      document.querySelectorAll('[data-font-px-meta]').forEach((el) => {
        el.textContent = `${getFontMeta(currentFont).name} · ${termFontPx}px`;
      });
    }
    return;
  }

  if (ev.target.matches('[data-opacity-input]')) {
    const parsed = parseInt(ev.target.value, 10);
    if (!Number.isNaN(parsed) && parsed >= 0 && parsed <= 100) {
      glassTransparency = parsed;
      applyAppearanceSettings();
      document.querySelectorAll('[data-opacity-input]').forEach((el) => {
        if (el !== ev.target) el.value = String(glassTransparency);
      });
      document.querySelectorAll('[data-opacity-slider]').forEach((el) => {
        el.value = String(glassTransparency);
        el.style.setProperty('--pct', `${glassTransparency}%`);
      });
      document.querySelectorAll('[data-opacity-readout]').forEach((el) => {
        el.textContent = el.closest('.theme-preview-chrome') ? `玻璃 ${glassTransparency}%` : `${glassTransparency}%`;
      });
    }
    return;
  }

  if (ev.target.matches('[data-opacity-slider]')) {
    glassTransparency = Number(ev.target.value);
    applyAppearanceSettings();
    document.querySelectorAll('[data-opacity-slider]').forEach((el) => {
      if (el !== ev.target) el.value = String(glassTransparency);
      el.style.setProperty('--pct', `${glassTransparency}%`);
    });
    document.querySelectorAll('[data-opacity-input]').forEach((el) => {
      el.value = String(glassTransparency);
    });
    document.querySelectorAll('[data-opacity-readout]').forEach((el) => {
      el.textContent = el.closest('.theme-preview-chrome') ? `玻璃 ${glassTransparency}%` : `${glassTransparency}%`;
    });
    return;
  }

  if (ev.target.matches('[data-new-group-input]')) {
    d.groupDraft = ev.target.value;
    if (d.groupError) {
      d.groupError = '';
      const errSlot = slotEl.querySelector('[data-group-error-slot]');
      if (errSlot) errSlot.textContent = '';
    }
    return;
  }

  if (ev.target.matches('[data-rename-group-input]')) {
    d.editingGroupValue = ev.target.value;
    if (d.groupError) {
      d.groupError = '';
      const errSlot = slotEl.querySelector('[data-group-error-slot]');
      if (errSlot) errSlot.textContent = '';
    }
    return;
  }

  if (ev.target.matches('[data-form-new-group-input]')) {
    d.form.newGroupName = ev.target.value;
    if (d.form.groupError) d.form.groupError = '';
    return;
  }

  if (ev.target.matches('[data-sheet-new-group-input]')) {
    if (d.sheet) {
      d.sheet.newGroupName = ev.target.value;
      if (d.sheet.groupError) d.sheet.groupError = '';
    }
    return;
  }

  if (ev.target.matches('[data-unlock-passphrase-input]')) {
    if (d.sheet?.type === 'keyunlock') {
      d.sheet.passphrase = ev.target.value;
      d.sheet.error = '';
    }
    return;
  }

  if (ev.target.matches('[data-conn-password-input]')) {
    if (d.sheet?.type === 'pwprompt') {
      d.sheet.password = ev.target.value;
      d.sheet.error = '';
    }
    return;
  }

  if (ev.target.matches('[data-kbi-input]')) {
    if (d.sheet?.type === 'kbi') {
      d.sheet[ev.target.dataset.kbiInput] = ev.target.value;
      d.sheet.error = '';
    }
    return;
  }

  if (ev.target.matches('[data-new-key-name]')) {
    if (d.sheet?.type === 'keyadd') {
      d.sheet.name = ev.target.value;
      d.sheet.error = '';
    }
    return;
  }

  if (ev.target.matches('[data-import-passphrase-input]')) {
    if (d.sheet?.type === 'keyadd') {
      const prevHas = Boolean(d.sheet.passphrase);
      d.sheet.passphrase = ev.target.value;
      d.sheet.error = '';
      if (d.sheet.mode === 'generate' && prevHas !== Boolean(d.sheet.passphrase)) {
        const pos = ev.target.selectionStart;
        renderSlot(idx);
        const inp = document.querySelector(`[data-slot="${idx}"] [data-import-passphrase-input]`);
        if (inp) {
          inp.focus();
          inp.setSelectionRange(pos, pos);
        }
      }
    }
    return;
  }

  if (ev.target.matches('[data-key-pem-input]')) {
    if (d.sheet?.type === 'keyadd') {
      d.sheet.pem = ev.target.value;
      d.sheet.sampleKey = '';
      d.sheet.error = '';
      const pos = ev.target.selectionStart;
      renderSlot(idx);
      const area = document.querySelector(`[data-slot="${idx}"] [data-key-pem-input]`);
      if (area) {
        area.focus();
        area.setSelectionRange(pos, pos);
      }
    }
    return;
  }

  if (ev.target.matches('[data-rename-key-input]')) {
    if (d.sheet?.type === 'keymenu') {
      d.sheet.renameValue = ev.target.value;
      d.sheet.error = '';
    }
    return;
  }

  if (ev.target.matches('[data-quick-ssh-input]')) {
    if (d.sheet) {
      d.sheet.uriValue = ev.target.value;
      d.sheet.error = '';
    }
    return;
  }

  if (ev.target.dataset.formField) {
    const field = ev.target.dataset.formField;
    d.form[field] = ev.target.value;
    if (invalidateSavedPasswordForEditedTarget(d.form)) {
      const caret = ev.target.selectionStart;
      renderSlot(idx);
      const input = document.querySelector(`[data-slot="${idx}"] [data-form-field="${field}"]`);
      input?.focus();
      if (caret != null) input?.setSelectionRange(caret, caret);
      return;
    }
    if (field === 'password' && d.form.authError) {
      d.form.authError = '';
      const errSlot = slotEl.querySelector('[data-auth-error-slot]');
      if (errSlot) errSlot.textContent = '';
    }
    if (field === 'host' && d.form.hostError && ev.target.value.trim()) {
      d.form.hostError = '';
      ev.target.setAttribute('aria-invalid', 'false');
      ev.target.closest('.form-row')?.classList.remove('is-invalid');
      const errSlot = slotEl.querySelector('[data-host-error-slot]');
      if (errSlot) errSlot.textContent = '';
    }
  }
});

document.addEventListener('focusout', (ev) => {
  if (ev.target.matches('[data-font-px-input]')) {
    const parsed = parseFloat(ev.target.value);
    termFontPx = Number.isNaN(parsed) ? 13 : Math.max(8, Math.min(32, +parsed.toFixed(1)));
    ev.target.value = String(termFontPx);
    applyAppearanceSettings();
    renderStage();
  } else if (ev.target.matches('[data-opacity-input]')) {
    const parsed = parseInt(ev.target.value, 10);
    glassTransparency = Number.isNaN(parsed) ? 36 : Math.max(0, Math.min(100, parsed));
    ev.target.value = String(glassTransparency);
    applyAppearanceSettings();
    renderStage();
  }
});

document.addEventListener('keydown', (ev) => {
  const slotEl = ev.target.closest('[data-slot]');
  if (!slotEl) return;
  const idx = Number(slotEl.dataset.slot);
  const d = devices[idx];

  if (ev.target.matches('[data-new-group-input]') && ev.key === 'Enter') {
    ev.preventDefault();
    slotEl.querySelector('[data-action="add-host-group"]')?.click();
    return;
  }

  if (ev.target.matches('[data-rename-group-input]')) {
    if (ev.key === 'Enter') {
      ev.preventDefault();
      slotEl.querySelector('[data-group-save]')?.click();
    } else if (ev.key === 'Escape') {
      ev.preventDefault();
      d.editingGroupIdx = null;
      d.groupError = '';
      renderSlot(idx);
    }
    return;
  }

  if (ev.target.matches('[data-form-new-group-input]') && ev.key === 'Enter') {
    ev.preventDefault();
    slotEl.querySelector('[data-action="confirm-form-new-group"]')?.click();
    return;
  }

  if (ev.target.matches('[data-sheet-new-group-input]') && ev.key === 'Enter') {
    ev.preventDefault();
    slotEl.querySelector('[data-action="confirm-sheet-new-group"]')?.click();
    return;
  }

  if (ev.target.matches('[data-unlock-passphrase-input]') && ev.key === 'Enter') {
    ev.preventDefault();
    slotEl.querySelector('[data-action="confirm-key-unlock"]')?.click();
    return;
  }

  if (ev.target.matches('[data-conn-password-input]') && ev.key === 'Enter') {
    ev.preventDefault();
    slotEl.querySelector('[data-action="confirm-conn-password"]')?.click();
    return;
  }

  if (ev.target.matches('[data-kbi-input]') && ev.key === 'Enter') {
    ev.preventDefault();
    slotEl.querySelector('[data-action="submit-kbi-round"]')?.click();
    return;
  }

  if (ev.target.matches('[data-quick-ssh-input]') && ev.key === 'Enter') {
    ev.preventDefault();
    const targetAction = d.sheet?.type === 'quicksftp' ? 'exec-quick-sftp' : 'exec-quick-ssh';
    slotEl.querySelector(`[data-action="${targetAction}"]`)?.click();
    return;
  }

  if (ev.target.matches('[data-hidden-shell-input]')) {
    if (ev.key === 'Enter') {
      ev.preventDefault();
      executeShellCommand(idx);
      document.querySelector(`[data-slot="${idx}"] [data-hidden-shell-input]`)?.focus();
    } else if (ev.key === 'ArrowLeft') {
      ev.preventDefault();
      stepTerminalCursor(idx, -1, 0);
    } else if (ev.key === 'ArrowRight') {
      ev.preventDefault();
      stepTerminalCursor(idx, 1, 0);
    }
  }
});

resetAll();
