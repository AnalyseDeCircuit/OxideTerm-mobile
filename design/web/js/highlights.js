/* ---------------------------------------------------------
 * Terminal Highlight Rules, Regex Validation & Semantic Coloring
 * --------------------------------------------------------- */
const MAX_HIGHLIGHT_RULES = 32;
const MAX_HIGHLIGHT_PATTERN_LENGTH = 512;

const HIGHLIGHT_FG_SWATCHES = [
  { hex: '#f8fafc', name: '亮白' },
  { hex: '#fef2f2', name: '雪红' },
  { hex: '#fbbf24', name: '金黄' },
  { hex: '#34d399', name: '翠绿' },
  { hex: '#60a5fa', name: '天蓝' },
  { hex: '#e879f9', name: '亮紫' }
];

const HIGHLIGHT_ACCENT_SWATCHES = [
  { hex: '#991b1b', name: '深红' },
  { hex: '#dc2626', name: '正红' },
  { hex: '#d97706', name: '琥珀' },
  { hex: '#059669', name: '翠绿' },
  { hex: '#2563eb', name: '钴蓝' },
  { hex: '#7c3aed', name: '紫罗兰' }
];

const INITIAL_HIGHLIGHT_RULES = [
  {
    id: 'hr-1',
    label: '错误超时',
    pattern: 'ERROR timeout',
    isRegex: false,
    caseSensitive: false,
    matchScope: 'match',
    renderMode: 'background',
    preserveBackground: false,
    foreground: '#fef2f2',
    background: '#991b1b',
    enabled: true,
    priority: 3
  },
  {
    id: 'hr-2',
    label: '错误关键字',
    pattern: 'ERROR',
    isRegex: false,
    caseSensitive: false,
    matchScope: 'match',
    renderMode: 'background',
    preserveBackground: false,
    foreground: '#fef2f2',
    background: '#dc2626',
    enabled: true,
    priority: 2
  },
  {
    id: 'hr-3',
    label: '慢耗时',
    pattern: '\\b\\d+(?:\\.\\d+)?ms\\b',
    isRegex: true,
    caseSensitive: false,
    matchScope: 'match',
    renderMode: 'underline',
    preserveBackground: true,
    foreground: '#fbbf24',
    background: '#d97706',
    enabled: true,
    priority: 1
  }
];

const HIGHLIGHT_PREVIEW_LINES = [
  {
    text: '20:04:12 ERROR timeout waiting for upstream 10.0.4.99:5432',
    ansiSpans: []
  },
  {
    text: '20:04:13 WARN  连接池超时 retrying gateway hk-edge-02 (142ms) 请检查路由',
    ansiSpans: []
  },
  {
    text: '+ modified: src/highlight.rs (18ms)',
    ansiSpans: [
      { start: 0, end: 11, cls: 't-green' },
      { start: 12, end: 28, cls: 't-cyan' }
    ]
  },
  {
    text: '20:04:15 INFO  commit 8a4f2c1 deployed on 192.168.1.24 --no-pager',
    ansiSpans: []
  }
];

function createDefaultHighlightSettings() {
  return {
    rulesEnabled: true,
    semanticEnabled: false,
    semanticScheme: 'balanced',
    rules: INITIAL_HIGHLIGHT_RULES.map((r) => ({ ...r }))
  };
}

function makeDefaultHighlightForm(rule = null, returnRoute = 'highlights') {
  return {
    editingRuleId: rule ? rule.id : null,
    returnRoute,
    label: rule ? (rule.label || '') : '',
    pattern: rule ? (rule.pattern || '') : '',
    isRegex: rule ? Boolean(rule.isRegex) : false,
    caseSensitive: rule ? Boolean(rule.caseSensitive) : false,
    matchScope: rule ? (rule.matchScope || 'match') : 'match',
    renderMode: rule ? (rule.renderMode || 'background') : 'background',
    // Desktop default: new rules preserve existing theme and ANSI backgrounds.
    preserveBackground: rule ? Boolean(rule.preserveBackground) : true,
    foreground: rule ? (rule.foreground || '#f8fafc') : '#f8fafc',
    background: rule ? (rule.background || '#991b1b') : '#991b1b',
    enabled: rule ? Boolean(rule.enabled) : true,
    error: ''
  };
}

function reindexHighlightRules(rules) {
  const total = rules.length;
  rules.forEach((r, idx) => {
    r.priority = total - idx;
  });
}

function getEffectiveHighlightConfig(sess) {
  const ov = sess?.highlightOverride || null;
  return {
    rulesEnabled: ov ? ov.rulesEnabled : highlightSettings.rulesEnabled,
    semanticEnabled: ov ? ov.semanticEnabled : highlightSettings.semanticEnabled,
    semanticScheme: ov ? (ov.semanticScheme || 'balanced') : highlightSettings.semanticScheme,
    rules: highlightSettings.rules
  };
}

function validateHighlightRuleDraft(draft) {
  const pattern = String(draft?.pattern ?? '').trim();
  if (!pattern) {
    return { ok: false, code: 'empty-pattern', message: '请输入匹配内容' };
  }
  if (Array.from(pattern).length > MAX_HIGHLIGHT_PATTERN_LENGTH) {
    return { ok: false, code: 'pattern-too-long', message: `匹配内容不能超过 ${MAX_HIGHLIGHT_PATTERN_LENGTH} 个字符` };
  }
  if (!draft?.isRegex) {
    return { ok: true, pattern, regex: null };
  }
  // Reject JS-only lookarounds and backreferences that Rust's regex crate rejects.
  if (/\(\?[=!<]/.test(pattern) || /\\[1-9]/.test(pattern)) {
    return { ok: false, code: 'unsupported-regex', message: '暂不支持环视或反向引用（桌面 Rust 正则引擎不支持）' };
  }
  let compiled;
  try {
    compiled = new RegExp(pattern, draft.caseSensitive ? 'gu' : 'giu');
  } catch {
    return { ok: false, code: 'invalid-regex', message: '正则表达式语法无效' };
  }
  if (compiled.test('')) {
    return { ok: false, code: 'empty-match', message: '正则不能匹配空字符串，请收窄表达式' };
  }
  compiled.lastIndex = 0;
  return { ok: true, pattern, regex: compiled };
}

function collectRuleMatchesOnLine(text, rule) {
  const validation = validateHighlightRuleDraft(rule);
  if (!validation.ok) return [];
  const matches = [];
  if (!rule.isRegex) {
    const needle = rule.caseSensitive ? validation.pattern : validation.pattern.toLowerCase();
    const hay = rule.caseSensitive ? text : text.toLowerCase();
    let from = 0;
    while (from < hay.length) {
      const idx = hay.indexOf(needle, from);
      if (idx === -1) break;
      matches.push({ rule, start: idx, end: idx + needle.length });
      from = idx + Math.max(1, needle.length);
    }
  } else {
    const re = validation.regex;
    re.lastIndex = 0;
    let m;
    while ((m = re.exec(text)) !== null) {
      if (m[0].length === 0) {
        re.lastIndex += 1;
        continue;
      }
      matches.push({ rule, start: m.index, end: m.index + m[0].length });
    }
  }
  if (rule.matchScope === 'logical_line' && matches.length > 0) {
    return [{ rule, start: 0, end: text.length }];
  }
  return matches;
}

function acceptHighlightMatches(text, rules) {
  const candidates = [];
  for (const rule of rules) {
    if (!rule.enabled) continue;
    candidates.push(...collectRuleMatchesOnLine(text, rule));
  }
  candidates.sort((a, b) => (
    (b.rule.priority - a.rule.priority)
    || (a.start - b.start)
    || ((b.end - b.start) - (a.end - a.start))
  ));
  const accepted = [];
  for (const cand of candidates) {
    if (accepted.some((ex) => cand.start < ex.end && cand.end > ex.start)) continue;
    accepted.push(cand);
  }
  accepted.sort((a, b) => a.start - b.start);
  return accepted;
}

function classifySemanticSpans(text, scheme) {
  const spans = [];
  const pushRegex = (re, cls) => {
    re.lastIndex = 0;
    let m;
    while ((m = re.exec(text)) !== null) {
      if (!m[0]) break;
      spans.push({ start: m.index, end: m.index + m[0].length, cls });
    }
  };
  pushRegex(/\b\d{2}:\d{2}:\d{2}(?:\.\d+)?\b/g, 't-muted');
  pushRegex(/\b(?:ERROR|FATAL|PANIC)\b/g, 't-red');
  pushRegex(/\b(?:WARN|WARNING)\b/g, 't-amber');
  pushRegex(/\b(?:INFO|OK)\b/g, 't-green');
  pushRegex(/\b(?:DEBUG|TRACE)\b/g, 't-cyan');
  pushRegex(/\b\d{1,3}(?:\.\d{1,3}){3}(?::\d{1,5})?\b/g, 't-blue');
  if (scheme === 'balanced') {
    pushRegex(/(?:^|\s)(--?[a-zA-Z0-9_-]+)\b/g, 't-purple');
    pushRegex(/\b\d+(?:\.\d+)?(?:ms|s|MB|KB|%)\b/g, 't-cyan');
    pushRegex(/\b[0-9a-f]{7,12}\b/g, 't-amber');
  }
  return spans;
}

function renderHighlightedLineHTML(text, ansiSpans, config) {
  if (!text) return '';
  const accepted = config?.rulesEnabled ? acceptHighlightMatches(text, config.rules || []) : [];
  const semanticSpans = config?.semanticEnabled
    ? classifySemanticSpans(text, config.semanticScheme || 'balanced')
    : [];

  const charRule = new Array(text.length).fill(null);
  for (const m of accepted) {
    for (let i = m.start; i < m.end; i += 1) charRule[i] = m.rule;
  }
  const charAnsi = new Array(text.length).fill('');
  for (const a of ansiSpans || []) {
    for (let i = a.start; i < a.end && i < text.length; i += 1) charAnsi[i] = a.cls;
  }
  const charSem = new Array(text.length).fill('');
  for (const s of semanticSpans) {
    for (let i = s.start; i < s.end && i < text.length; i += 1) {
      if (!charSem[i]) charSem[i] = s.cls;
    }
  }

  let html = '';
  let i = 0;
  while (i < text.length) {
    const r = charRule[i];
    const ansiCls = charAnsi[i];
    const semCls = charSem[i];
    const effCls = r ? '' : (ansiCls || semCls);
    let j = i + 1;
    while (j < text.length) {
      const nr = charRule[j];
      const nEffCls = nr ? '' : (charAnsi[j] || charSem[j]);
      if (nr !== r || nEffCls !== effCls) break;
      j += 1;
    }
    const chunk = esc(text.slice(i, j));
    if (!r) {
      html += effCls ? `<span class="${effCls}">${chunk}</span>` : chunk;
    } else {
      const classes = ['hl-seg'];
      const styles = [];
      if (r.foreground) styles.push(`color:${esc(r.foreground)}`);
      if (r.renderMode === 'background' && !r.preserveBackground && r.background) {
        classes.push('has-bg');
        styles.push(`background:${esc(r.background)}`);
      } else if (r.renderMode === 'underline' && r.background) {
        classes.push('is-underline');
        styles.push(`--hl-accent:${esc(r.background)}`);
      } else if (r.renderMode === 'outline' && r.background) {
        classes.push('is-outline');
        styles.push(`--hl-accent:${esc(r.background)}`);
      }
      html += `<span class="${classes.join(' ')}" style="${styles.join(';')}">${chunk}</span>`;
    }
    i = j;
  }
  return html;
}

function summarizeHighlightState(cfg) {
  const activeCount = (cfg.rules || []).filter((r) => r.enabled).length;
  const ruleText = cfg.rulesEnabled ? `${activeCount} 条规则` : '规则关';
  const semText = cfg.semanticEnabled
    ? (cfg.semanticScheme === 'conservative' ? '语义·保守' : '语义·均衡')
    : '语义关';
  return `${ruleText} · ${semText}`;
}

/* ---------------------------------------------------------
 * Screen: Terminal Highlights Settings & Rule Form
 * --------------------------------------------------------- */
function renderHighlightsScreen(d) {
  const cfg = highlightSettings;
  const rules = cfg.rules || [];
  const returnLabel = d.highlightReturnRoute === 'terminal' ? '终端' : '设置';

  return `
    <header class="nav-row">
      <button type="button" class="text-btn accent nav-back-btn" data-action="close-highlights">${svg('back')}<span>${returnLabel}</span></button>
      <strong class="page-title-sub">终端高亮</strong>
      <button type="button" class="text-btn accent" data-action="new-highlight-rule">+ 新建</button>
    </header>

    <div class="scroll-body form-scroll tunnel-screen-enter">
      <div class="hl-preview-card" aria-label="高亮实时预览">
        <div class="hl-preview-head">
          <span>实时效果预览</span>
          <span>${esc(summarizeHighlightState(cfg))}</span>
        </div>
        ${HIGHLIGHT_PREVIEW_LINES.map((line) => (
          `<p class="hl-preview-line">${renderHighlightedLineHTML(line.text, line.ansiSpans, cfg)}</p>`
        )).join('')}
      </div>

      <div class="surface-group">
        <div class="form-row">
          <span class="form-label">自定义规则</span>
          <button type="button" class="ios-switch ${cfg.rulesEnabled ? 'on' : ''}" data-action="toggle-hl-rules" role="switch" aria-checked="${cfg.rulesEnabled}" aria-label="自定义规则开关"><i></i></button>
        </div>
        <div class="form-row">
          <span class="form-label">语义着色</span>
          <button type="button" class="ios-switch ${cfg.semanticEnabled ? 'on' : ''}" data-action="toggle-hl-semantic" role="switch" aria-checked="${cfg.semanticEnabled}" aria-label="语义着色开关"><i></i></button>
        </div>
        ${cfg.semanticEnabled ? `
          <div class="form-row">
            <span class="form-label">语义方案</span>
            <div class="inline-seg" role="radiogroup" aria-label="语义着色方案">
              ${[['balanced', '均衡'], ['conservative', '保守']].map(([val, label]) => `
                <button type="button" class="${cfg.semanticScheme === val ? 'active' : ''}" data-hl-scheme="${val}">${label}</button>
              `).join('')}
            </div>
          </div>
        ` : ''}
      </div>

      <section class="section-block" aria-label="高亮规则列表">
        <div class="section-eyebrow">
          <span>规则优先级</span>
          <span>上方优先 · ${rules.length}/${MAX_HIGHLIGHT_RULES}</span>
        </div>

        ${rules.length ? `
          <div class="surface-group">
            ${rules.map((r, rIdx) => {
              const modeTag = r.isRegex ? '正则' : '关键词';
              const scopeTag = r.matchScope === 'logical_line' ? '整行' : '';
              const bgTag = r.preserveBackground ? '保底色' : '';
              const swatch = (!r.preserveBackground || r.renderMode !== 'background') ? r.background : r.foreground;
              return `
                <div class="hl-rule-row ${r.enabled ? '' : 'is-disabled'}" data-hl-row="${esc(r.id)}">
                  <button type="button" class="hl-rule-tap" data-edit-hl-rule="${esc(r.id)}">
                    <span class="hl-prio-chip" style="--hl-swatch:${esc(swatch || r.foreground || '#f8fafc')}">${rIdx + 1}</span>
                    <span class="hl-rule-meta">
                      <span class="hl-rule-title">
                        <strong>${esc(r.label || r.pattern)}</strong>
                        <span class="soft-badge muted">${modeTag}</span>
                        ${scopeTag ? `<span class="soft-badge accent">${scopeTag}</span>` : ''}
                        ${bgTag ? `<span class="soft-badge muted">${bgTag}</span>` : ''}
                      </span>
                      <span class="hl-rule-pattern">${esc(r.pattern)}</span>
                    </span>
                  </button>
                  <div class="hl-rule-actions">
                    <button type="button" class="row-trailing-btn hl-more-btn" data-hl-menu="${esc(r.id)}" aria-label="管理规则 ${esc(r.label || r.pattern)}">${svg('more')}</button>
                    <button type="button" class="ios-switch ${r.enabled ? 'on' : ''}" data-toggle-hl-rule="${esc(r.id)}" role="switch" aria-checked="${r.enabled}" aria-label="启用规则 ${esc(r.label || r.pattern)}"><i></i></button>
                  </div>
                </div>
              `;
            }).join('')}
          </div>
        ` : `
          <div class="surface-group empty-state-box">
            <div>暂无自定义高亮规则</div>
            <div style="margin-top:10px">
              <button type="button" class="tunnel-action-pill primary" data-action="new-highlight-rule">${svg('plus')}<span>新建规则</span></button>
            </div>
          </div>
        `}
      </section>
    </div>
  `;
}

function renderHighlightFormScreen(d) {
  const hf = d.highlightForm || makeDefaultHighlightForm();
  const isEditing = Boolean(hf.editingRuleId);
  const validation = validateHighlightRuleDraft(hf);
  let totalHits = 0;
  const draftRule = {
    id: hf.editingRuleId || 'draft',
    label: hf.label,
    pattern: hf.pattern,
    isRegex: hf.isRegex,
    caseSensitive: hf.caseSensitive,
    matchScope: hf.matchScope,
    renderMode: hf.renderMode,
    preserveBackground: hf.preserveBackground,
    foreground: hf.foreground,
    background: hf.background,
    enabled: true,
    priority: 99
  };

  if (validation.ok) {
    for (const line of HIGHLIGHT_PREVIEW_LINES) {
      totalHits += collectRuleMatchesOnLine(line.text, draftRule).length;
    }
  }

  const testLine = HIGHLIGHT_PREVIEW_LINES[0];
  const testHtml = validation.ok
    ? renderHighlightedLineHTML(testLine.text, [], { rulesEnabled: true, semanticEnabled: false, rules: [draftRule] })
    : esc(testLine.text);

  const statusText = !hf.pattern.trim()
    ? '输入内容后实时试匹配'
    : !validation.ok
      ? validation.message
      : totalHits > 0
        ? `有命中 · ${totalHits} 处`
        : '未命中（有效规则）';
  const statusCls = !hf.pattern.trim()
    ? 'ink-tertiary'
    : !validation.ok
      ? 'ink-danger'
      : totalHits > 0
        ? 'ink-ok'
        : 'ink-secondary';

  return `
    <header class="nav-row">
      <button type="button" class="text-btn muted" data-action="cancel-highlight-form">取消</button>
      <strong class="page-title-sub">${isEditing ? '编辑规则' : '新建规则'}</strong>
      <span class="soft-badge ${hf.isRegex ? 'accent' : 'muted'}">${hf.isRegex ? '正则' : '关键词'}</span>
    </header>

    <div class="scroll-body form-scroll tunnel-screen-enter">
      <div class="hl-test-card" aria-label="规则试匹配预览">
        <div class="hl-test-head">
          <span class="ink-tertiary">试匹配样张</span>
          <span class="${statusCls}" data-hl-match-status>${esc(statusText)}</span>
        </div>
        <div class="hl-test-sample">${testHtml}</div>
      </div>

      <div class="surface-group">
        <div class="form-row">
          <span class="form-label">名称</span>
          <input type="text" class="form-input" data-hl-field="label" value="${esc(hf.label)}" placeholder="选填，如 错误超时" autocomplete="off">
        </div>
        <div class="form-row ${hf.error ? 'is-invalid' : ''}">
          <span class="form-label">匹配内容</span>
          <input type="text" class="form-input mono" data-hl-field="pattern" value="${esc(hf.pattern)}" aria-invalid="${Boolean(hf.error)}" placeholder="${hf.isRegex ? '\\bERROR\\b' : '关键词字面匹配'}" autocomplete="off" spellcheck="false">
        </div>
        <div class="form-row">
          <span class="form-label">匹配方式</span>
          <div class="inline-seg" role="radiogroup" aria-label="匹配方式">
            ${[[false, '关键词'], [true, '正则']].map(([isRe, txt]) => `
              <button type="button" class="${Boolean(hf.isRegex) === isRe ? 'active' : ''}" data-hl-regex="${isRe}">${txt}</button>
            `).join('')}
          </div>
        </div>
        <div class="form-row">
          <span class="form-label">区分大小写</span>
          <button type="button" class="ios-switch ${hf.caseSensitive ? 'on' : ''}" data-action="toggle-hl-case" role="switch" aria-checked="${hf.caseSensitive}" aria-label="区分大小写"><i></i></button>
        </div>
        <div class="form-row">
          <span class="form-label">高亮范围</span>
          <div class="inline-seg" role="radiogroup" aria-label="高亮范围">
            ${[['match', '仅命中'], ['logical_line', '整条逻辑行']].map(([sc, txt]) => `
              <button type="button" class="${hf.matchScope === sc ? 'active' : ''}" data-hl-scope="${sc}">${txt}</button>
            `).join('')}
          </div>
        </div>
      </div>
      <div class="form-helper-slot" data-hl-error-slot role="alert">${esc(hf.error || '')}</div>

      <div class="surface-group">
        <div class="form-row">
          <span class="form-label">样式</span>
          <div class="inline-seg" role="radiogroup" aria-label="高亮样式">
            ${[['background', '底色'], ['underline', '下划线'], ['outline', '描边']].map(([rm, txt]) => `
              <button type="button" class="${hf.renderMode === rm ? 'active' : ''}" data-hl-mode="${rm}">${txt}</button>
            `).join('')}
          </div>
        </div>
        <div class="form-row">
          <span class="form-label">保留原背景</span>
          <button type="button" class="ios-switch ${hf.preserveBackground ? 'on' : ''}" data-action="toggle-hl-preserve-bg" role="switch" aria-checked="${hf.preserveBackground}" aria-label="保留原背景"><i></i></button>
        </div>
        <div class="form-row">
          <span class="form-label">文字颜色</span>
          <div class="hl-swatch-row" role="radiogroup" aria-label="选择文字颜色">
            ${HIGHLIGHT_FG_SWATCHES.map((sw) => `
              <button type="button" class="hl-swatch-btn ${hf.foreground === sw.hex ? 'active' : ''}" style="background:${sw.hex}" data-hl-fg="${sw.hex}" aria-label="文字颜色 ${sw.name}" title="${sw.name}"></button>
            `).join('')}
          </div>
        </div>
        <div class="form-row">
          <span class="form-label">${hf.renderMode === 'background' ? '底色' : '线条颜色'}</span>
          <div class="hl-swatch-row" role="radiogroup" aria-label="选择底色或线条颜色">
            ${HIGHLIGHT_ACCENT_SWATCHES.map((sw) => `
              <button type="button" class="hl-swatch-btn ${hf.background === sw.hex ? 'active' : ''}" style="background:${sw.hex}" data-hl-bg="${sw.hex}" aria-label="${sw.name}" title="${sw.name}"></button>
            `).join('')}
          </div>
        </div>
      </div>
    </div>

    <div class="form-bottom-bar">
      <button type="button" class="btn-secondary" data-action="cancel-highlight-form">取消</button>
      <button type="button" class="btn-cta" data-action="confirm-highlight-rule">${svg('check')}<span>${isEditing ? '保存规则' : '添加规则'}</span></button>
    </div>
  `;
}

/* ---------------------------------------------------------
 * Sheets: Terminal Session Quick Control & Rule Action Menu
 * --------------------------------------------------------- */
function renderHighlightsSheet(d, sh) {
  if (sh.type === 'hlrulemenu') {
    const rules = highlightSettings.rules || [];
    const rIdx = rules.findIndex((r) => r.id === sh.ruleId);
    const rule = rIdx >= 0 ? rules[rIdx] : null;
    if (!rule) return '';
    const canUp = rIdx > 0;
    const canDown = rIdx < rules.length - 1;
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="dialog" aria-label="管理高亮规则">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong>${esc(rule.label || rule.pattern)}</strong>
          <span class="soft-badge accent">优先级 #${rIdx + 1}</span>
        </div>
        <div class="fp-box">${esc(rule.pattern)}</div>
        <div class="sheet-action-grid cols-4">
          <button type="button" class="sheet-action-btn" data-edit-hl-rule="${esc(rule.id)}">${svg('edit')}<span>编辑</span></button>
          <button type="button" class="sheet-action-btn" data-hl-move="-1" data-hl-id="${esc(rule.id)}" ${canUp ? '' : 'disabled'}>${svg('up')}<span>上移</span></button>
          <button type="button" class="sheet-action-btn" data-hl-move="1" data-hl-id="${esc(rule.id)}" ${canDown ? '' : 'disabled'}>${svg('down')}<span>下移</span></button>
          <button type="button" class="sheet-action-btn danger" data-hl-delete="${esc(rule.id)}">${svg('trash')}<span>删除</span></button>
        </div>
      </section>
    `;
  }

  if (sh.type === 'highlightsession') {
    const sess = getSession(d.activeSid);
    const hasOverride = Boolean(sess?.highlightOverride);
    const eff = getEffectiveHighlightConfig(sess);
    const rules = eff.rules || [];
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="dialog" aria-label="当前会话终端高亮">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong>终端高亮</strong>
          <span class="soft-badge ${hasOverride ? 'accent' : 'muted'}">${hasOverride ? '当前会话临时覆盖' : '使用全局默认'}</span>
        </div>
        <div class="sheet-field-group">
          <div class="sheet-field-row">
            <span class="sheet-field-label">自定义规则</span>
            <button type="button" class="ios-switch ${eff.rulesEnabled ? 'on' : ''}" data-action="toggle-session-hl-rules" role="switch" aria-checked="${eff.rulesEnabled}" aria-label="当前会话自定义规则"><i></i></button>
          </div>
          <div class="sheet-field-row">
            <span class="sheet-field-label">语义着色</span>
            <button type="button" class="ios-switch ${eff.semanticEnabled ? 'on' : ''}" data-action="toggle-session-hl-semantic" role="switch" aria-checked="${eff.semanticEnabled}" aria-label="当前会话语义着色"><i></i></button>
          </div>
        </div>
        ${rules.length ? `
          <div class="hl-sheet-rule-list" aria-label="已保存规则">
            ${rules.map((r, rIdx) => `
              <div class="hl-sheet-rule-row">
                <div class="hl-sheet-rule-info">
                  <span class="soft-badge muted">#${rIdx + 1}</span>
                  <strong>${esc(r.label || r.pattern)}</strong>
                  <small>${esc(r.pattern)}</small>
                </div>
                <button type="button" class="ios-switch ${r.enabled ? 'on' : ''}" data-toggle-hl-rule="${esc(r.id)}" role="switch" aria-checked="${r.enabled}" aria-label="启用规则 ${esc(r.label || r.pattern)}"><i></i></button>
              </div>
            `).join('')}
          </div>
        ` : ''}
        <div class="sheet-btn-row">
          ${hasOverride
            ? '<button type="button" class="btn-secondary" data-action="reset-session-hl-override">恢复全局默认</button>'
            : '<button type="button" class="btn-secondary" data-action="close-overlay">关闭</button>'
          }
          <button type="button" class="btn-cta" data-action="open-highlights-from-terminal">管理全局规则</button>
        </div>
      </section>
    `;
  }
}

/* ---------------------------------------------------------
 * Highlight Events Delegation
 * --------------------------------------------------------- */
function ensureSessionHighlightOverride(sess) {
  if (!sess) return null;
  if (!sess.highlightOverride) {
    sess.highlightOverride = {
      rulesEnabled: highlightSettings.rulesEnabled,
      semanticEnabled: highlightSettings.semanticEnabled,
      semanticScheme: highlightSettings.semanticScheme
    };
  }
  return sess.highlightOverride;
}

function highlightsClick(btn, d, idx, slotEl) {
  if (btn.dataset.hlScheme) {
    highlightSettings.semanticScheme = btn.dataset.hlScheme;
    renderStage();
    return true;
  }

  if (btn.dataset.hlMenu) {
    d.sheet = { type: 'hlrulemenu', ruleId: btn.dataset.hlMenu };
    renderSlot(idx);
    return true;
  }

  if (btn.dataset.toggleHlRule) {
    const rule = highlightSettings.rules.find((r) => r.id === btn.dataset.toggleHlRule);
    if (rule) {
      rule.enabled = !rule.enabled;
      renderStage();
    }
    return true;
  }

  if (btn.dataset.editHlRule) {
    const rule = highlightSettings.rules.find((r) => r.id === btn.dataset.editHlRule);
    if (rule) {
      d.sheet = null;
      d.highlightForm = makeDefaultHighlightForm(rule, 'highlights');
      d.route = 'highlight-form';
      renderSlot(idx);
    }
    return true;
  }

  if (btn.dataset.hlMove !== undefined) {
    const ruleId = btn.dataset.hlId;
    const delta = Number(btn.dataset.hlMove);
    const arr = highlightSettings.rules;
    const curIdx = arr.findIndex((r) => r.id === ruleId);
    const nextIdx = curIdx + delta;
    if (curIdx >= 0 && nextIdx >= 0 && nextIdx < arr.length) {
      const [moved] = arr.splice(curIdx, 1);
      arr.splice(nextIdx, 0, moved);
      reindexHighlightRules(arr);
      if (d.sheet?.type === 'hlrulemenu') d.sheet = null;
      renderStage();
    }
    return true;
  }

  if (btn.dataset.hlDelete) {
    highlightSettings.rules = highlightSettings.rules.filter((r) => r.id !== btn.dataset.hlDelete);
    reindexHighlightRules(highlightSettings.rules);
    if (d.sheet?.type === 'hlrulemenu') d.sheet = null;
    renderStage();
    return true;
  }

  if (btn.dataset.hlRegex !== undefined && d.highlightForm) {
    d.highlightForm.isRegex = btn.dataset.hlRegex === 'true';
    d.highlightForm.error = '';
    renderSlot(idx);
    return true;
  }

  if (btn.dataset.hlScope && d.highlightForm) {
    d.highlightForm.matchScope = btn.dataset.hlScope;
    renderSlot(idx);
    return true;
  }

  if (btn.dataset.hlMode && d.highlightForm) {
    d.highlightForm.renderMode = btn.dataset.hlMode;
    renderSlot(idx);
    return true;
  }

  if (btn.dataset.hlFg && d.highlightForm) {
    d.highlightForm.foreground = btn.dataset.hlFg;
    renderSlot(idx);
    return true;
  }

  if (btn.dataset.hlBg && d.highlightForm) {
    d.highlightForm.background = btn.dataset.hlBg;
    renderSlot(idx);
    return true;
  }
}

function highlightsAction(btn, d, idx, slotEl) {
  switch (btn.dataset.action) {
    case 'open-highlight-settings':
      d.highlightReturnRoute = 'settings';
      d.route = 'highlights';
      renderSlot(idx);
      break;
    case 'open-term-highlights':
      d.popover = null;
      d.sheet = { type: 'highlightsession' };
      renderSlot(idx);
      break;
    case 'open-highlights-from-terminal':
      d.sheet = null;
      d.highlightReturnRoute = 'terminal';
      d.route = 'highlights';
      renderSlot(idx);
      break;
    case 'close-highlights':
      d.route = d.highlightReturnRoute || 'settings';
      renderSlot(idx);
      break;
    case 'toggle-hl-rules':
      highlightSettings.rulesEnabled = !highlightSettings.rulesEnabled;
      renderStage();
      break;
    case 'toggle-hl-semantic':
      highlightSettings.semanticEnabled = !highlightSettings.semanticEnabled;
      renderStage();
      break;
    case 'toggle-session-hl-rules': {
      const sess = getSession(d.activeSid);
      const ov = ensureSessionHighlightOverride(sess);
      if (ov) {
        ov.rulesEnabled = !ov.rulesEnabled;
        renderStage();
      }
      break;
    }
    case 'toggle-session-hl-semantic': {
      const sess = getSession(d.activeSid);
      const ov = ensureSessionHighlightOverride(sess);
      if (ov) {
        ov.semanticEnabled = !ov.semanticEnabled;
        renderStage();
      }
      break;
    }
    case 'reset-session-hl-override': {
      const sess = getSession(d.activeSid);
      if (sess) {
        sess.highlightOverride = null;
        renderStage();
      }
      break;
    }
    case 'new-highlight-rule':
      if (highlightSettings.rules.length >= MAX_HIGHLIGHT_RULES) {
        showToast(idx, `最多支持 ${MAX_HIGHLIGHT_RULES} 条高亮规则`);
        return true;
      }
      d.highlightForm = makeDefaultHighlightForm(null, 'highlights');
      d.route = 'highlight-form';
      renderSlot(idx);
      break;
    case 'cancel-highlight-form':
      d.route = d.highlightForm?.returnRoute || 'highlights';
      d.highlightForm = null;
      renderSlot(idx);
      break;
    case 'toggle-hl-case':
      if (d.highlightForm) {
        d.highlightForm.caseSensitive = !d.highlightForm.caseSensitive;
        renderSlot(idx);
      }
      break;
    case 'toggle-hl-preserve-bg':
      if (d.highlightForm) {
        d.highlightForm.preserveBackground = !d.highlightForm.preserveBackground;
        renderSlot(idx);
      }
      break;
    case 'confirm-highlight-rule': {
      const hf = d.highlightForm;
      if (!hf) break;
      const check = validateHighlightRuleDraft(hf);
      if (!check.ok) {
        hf.error = check.message;
        renderSlot(idx);
        document.querySelector(`[data-slot="${idx}"] [data-hl-field="pattern"]`)?.focus();
        return true;
      }
      const nextRule = {
        id: hf.editingRuleId || `hr-${nextHighlightRuleSeq++}`,
        label: hf.label.trim(),
        pattern: check.pattern,
        isRegex: Boolean(hf.isRegex),
        caseSensitive: Boolean(hf.caseSensitive),
        matchScope: hf.matchScope || 'match',
        renderMode: hf.renderMode || 'background',
        preserveBackground: Boolean(hf.preserveBackground),
        foreground: hf.foreground || '#f8fafc',
        background: hf.background || '#991b1b',
        enabled: hf.enabled !== false,
        priority: 1
      };
      if (hf.editingRuleId) {
        const curIdx = highlightSettings.rules.findIndex((r) => r.id === hf.editingRuleId);
        if (curIdx >= 0) {
          nextRule.priority = highlightSettings.rules[curIdx].priority;
          highlightSettings.rules[curIdx] = nextRule;
        } else {
          highlightSettings.rules.unshift(nextRule);
        }
      } else {
        highlightSettings.rules.unshift(nextRule);
      }
      reindexHighlightRules(highlightSettings.rules);
      const backTo = hf.returnRoute || 'highlights';
      d.highlightForm = null;
      d.route = backTo;
      renderStage();
      break;
    }
    default: return false;
  }
  return true;
}

function highlightsInput(ev, d, idx, slotEl) {
  if (ev.target.dataset.hlField) {
    const field = ev.target.dataset.hlField;
    if (!d.highlightForm) return true;
    d.highlightForm[field] = ev.target.value;
    if (field === 'pattern') {
      d.highlightForm.error = '';
      ev.target.setAttribute('aria-invalid', 'false');
      ev.target.closest('.form-row')?.classList.remove('is-invalid');
      const errSlot = slotEl.querySelector('[data-hl-error-slot]');
      if (errSlot) errSlot.textContent = '';

      const caret = ev.target.selectionStart;
      renderSlot(idx);
      const inputEl = document.querySelector(`[data-slot="${idx}"] [data-hl-field="pattern"]`);
      inputEl?.focus();
      if (caret != null) inputEl?.setSelectionRange(caret, caret);
    }
    return true;
  }
}
