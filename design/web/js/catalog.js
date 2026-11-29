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
  phone: 'M8 3.5h8A1.5 1.5 0 0 1 17.5 5v14a1.5 1.5 0 0 1-1.5 1.5H8A1.5 1.5 0 0 1 6.5 19V5A1.5 1.5 0 0 1 8 3.5zM11 17.5h2',
  highlight: 'M15.5 4.5l4 4L9 19H5v-4L15.5 4.5zM3.5 21h17',
  select: 'M4.5 8V5.5A1.5 1.5 0 0 1 6 4h2.5M19.5 8V5.5A1.5 1.5 0 0 0 18 4h-2.5M4.5 16v2.5A1.5 1.5 0 0 0 6 20h2.5M19.5 16v2.5A1.5 1.5 0 0 1 18 20h-2.5M8.5 9.5h7M8.5 14.5h4.5',
  paste: 'M9 5H6.5A1.5 1.5 0 0 0 5 6.5v13A1.5 1.5 0 0 0 6.5 21h11a1.5 1.5 0 0 0 1.5-1.5v-13A1.5 1.5 0 0 0 17.5 5H15m-6 0a1.5 1.5 0 0 1 1.5-1.5h3A1.5 1.5 0 0 1 15 5m-6 0v1a1 1 0 0 0 1 1h4a1 1 0 0 0 1-1V5',
  power: 'M12 4v8M7.05 8.05a7 7 0 1 0 9.9 0'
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
