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
        <button type="button" class="form-row-tap" data-action="open-highlight-settings">
          <span class="form-label">终端高亮</span>
          <span class="row-value-inline">
            <span class="ink-primary">${esc(summarizeHighlightState(highlightSettings))}</span>
            ${svg('chevron')}
          </span>
        </button>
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

function settingsClick(btn, d, idx, slotEl) {
  if (btn.dataset.themeFilter) {
    d.themeFilter = btn.dataset.themeFilter;
    renderSlot(idx);
    return true;
  }

  if (btn.dataset.themePvTab) {
    d.themePreviewTab = btn.dataset.themePvTab;
    renderSlot(idx);
    return true;
  }

  if (btn.dataset.setFont) {
    currentFont = btn.dataset.setFont;
    applyAppearanceSettings();
    renderStage();
    return true;
  }

  if (btn.dataset.stepFontPx) {
    const delta = Number(btn.dataset.stepFontPx);
    termFontPx = Math.max(8, Math.min(32, +(termFontPx + delta).toFixed(1)));
    applyAppearanceSettings();
    renderStage();
    return true;
  }
}

function settingsAction(btn, d, idx, slotEl) {
  switch (btn.dataset.action) {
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
    default: return false;
  }
  return true;
}

function settingsInput(ev, d, idx, slotEl) {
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
    return true;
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
    return true;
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
    return true;
  }
}
