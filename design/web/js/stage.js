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
 * Stage Rendering
 * --------------------------------------------------------- */
const ROUTE_TITLES = {
  hosts: '主机与活动会话',
  groups: '主机分组管理',
  terminal: 'SSH 终端',
  files: '文件 · SFTP',
  form: '新建连接',
  'jump-chain': '连接路径',
  'hop-form': '添加自定义跳点',
  tunnels: '端口隧道',
  'tunnel-form': '新建隧道',
  keys: '密钥与已知主机',
  settings: '设置',
  highlights: '终端高亮',
  'highlight-form': '高亮规则'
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
    case 'jump-chain': bodyHTML = renderJumpChainScreen(d); break;
    case 'hop-form': bodyHTML = renderHopFormScreen(d); break;
    case 'tunnels': bodyHTML = renderTunnelsScreen(d); break;
    case 'tunnel-form': bodyHTML = renderTunnelFormScreen(d); break;
    case 'keys': bodyHTML = renderKeysScreen(d); break;
    case 'settings': bodyHTML = renderSettingsScreen(d); break;
    case 'highlights': bodyHTML = renderHighlightsScreen(d); break;
    case 'highlight-form': bodyHTML = renderHighlightFormScreen(d); break;
    default: bodyHTML = renderHostsScreen(d);
  }

  const num = String(idx + 1).padStart(2, '0');
  const dynamicRouteTitle = d.route === 'form' && d.form?.editingHostId
    ? '编辑连接'
    : d.route === 'hop-form' && d.hopForm?.editingHopIdx != null
      ? '编辑跳点'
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
    case 'jump-chain': {
      const jumpHostDemo = getHostById(8) || getHostById(3) || hosts[0];
      d.form = jumpHostDemo ? makeFormFromHost(jumpHostDemo) : makeDefaultForm();
      d.route = 'jump-chain';
      break;
    }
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

function renderSheet(d) {
  if (!d.sheet) return '';
  const sh = d.sheet;
  return renderConnectionSheet(d, sh) ??
    renderKeysSheet(d, sh) ??
    renderJumpHostsSheet(d, sh) ??
    renderHighlightsSheet(d, sh) ??
    renderFilesSheet(d, sh) ??
    renderHostsSheet(d, sh) ??
    renderTunnelsSheet(d, sh) ?? '';
}
