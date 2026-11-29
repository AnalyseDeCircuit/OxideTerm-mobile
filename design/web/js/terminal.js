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

  const hlConfig = getEffectiveHighlightConfig(sess);
  const dockerHeader = renderHighlightedLineHTML('SERVICE      STATE       PORTS', [], hlConfig);
  const dockerApi = renderHighlightedLineHTML('oxide-api    Up 6 days   127.0.0.1:8080->8080/tcp', [{ start: 13, end: 22, cls: 't-green' }], hlConfig);
  const dockerPg = renderHighlightedLineHTML('postgres     Up 6 days   10.0.4.99:5432', [{ start: 13, end: 22, cls: 't-green' }], hlConfig);
  const dockerRedis = renderHighlightedLineHTML('redis        Up 6 days   127.0.0.1:6379', [{ start: 13, end: 22, cls: 't-green' }], hlConfig);
  const logWarn = renderHighlightedLineHTML('20:03:41 WARN  slow query 142ms conn=pg_pool_03', [{ start: 0, end: 8, cls: 't-muted' }, { start: 9, end: 13, cls: 't-amber' }], hlConfig);
  const logInfo = renderHighlightedLineHTML('20:04:02 INFO  healthcheck 200 OK (1.1ms)', [{ start: 0, end: 8, cls: 't-muted' }, { start: 9, end: 13, cls: 't-green' }], hlConfig);

  return `
    <div class="term-canvas" data-action="focus-term-input">
      <p class="term-line"><span class="t-green">${esc(host.user)}@${esc(host.name)}</span>:<span class="t-blue">${esc(sess.cwd || '/srv/oxide-api')}</span>$ docker compose ps</p>
      <p class="term-line pre t-muted">${dockerHeader}</p>
      <p class="term-line pre">${dockerApi}</p>
      <p class="term-line pre">${dockerPg}</p>
      <p class="term-line pre">${dockerRedis}</p>

      <p class="term-line term-cmd-gap"><span class="t-green">${esc(host.user)}@${esc(host.name)}</span>:<span class="t-blue">${esc(sess.cwd || '/srv/oxide-api')}</span>$ journalctl -u oxide-api -n 2 --no-pager</p>
      <p class="term-line">${logWarn}</p>
      <p class="term-line">${logInfo}</p>

      ${sess.history.map((item) => `
        <p class="term-line term-cmd-gap"><span class="t-green">${esc(host.user)}@${esc(host.name)}</span>:<span class="t-blue">${esc(sess.cwd || '/srv/oxide-api')}</span>$ ${esc(item.cmd)}</p>
        ${item.out ? `<p class="term-line">${renderHighlightedLineHTML(item.out, [], hlConfig)}</p>` : ''}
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
        <span>${esc(getConnection(sess.connId)?.disconnectReason ? `${getConnection(sess.connId).disconnectReason} · 终端画面已保留` : '连接已中断 · 终端画面已保留')}</span>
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

    ${d.popover === 'more' ? (() => {
      const conn = sess.connId ? getConnection(sess.connId) : null;
      const tunnelCount = sess.connId ? getConnConsumers(sess.connId).tunnels.length : 0;
      const groups = [
        [
          { attrs: 'data-action="trigger-paste"', icon: 'paste', label: '粘贴保护预览' },
          { attrs: 'data-action="toggle-tui"', icon: 'terminal', label: sess.mode === 'tui' ? 'Shell 视图' : '全屏 TUI 演示' },
          { attrs: 'data-action="sim-disconnect"', icon: 'alert', label: '模拟闪断' },
          ...(conn?.viaChain?.length ? [{ attrs: 'data-action="sim-jump-disconnect"', icon: 'server', label: `模拟跳板闪断 (${conn.viaChain[0].name})` }] : [])
        ],
        [
          { attrs: 'data-action="open-term-tunnels"', icon: 'tunnel', label: '端口隧道', count: tunnelCount > 0 ? String(tunnelCount) : '' },
          { attrs: 'data-action="open-term-highlights"', icon: 'highlight', label: '高亮' }
        ],
        [
          { attrs: `data-close-session="${sess.sid}"`, icon: 'close', label: '关闭此终端' },
          ...(sess.connId ? [{ attrs: `data-confirm-disconnect-conn="${esc(sess.connId)}"`, icon: 'power', label: '断开整条连接', count: sess.connId, danger: true }] : [])
        ]
      ];
      return `
        <div class="overlay-scrim" data-action="close-overlay"></div>
        <div class="top-popover top-menu-compact lg-lens-elevated" role="menu" aria-label="终端操作">
          ${groups.map((items, gIdx) => `
            ${gIdx > 0 ? '<div class="pop-menu-divider" role="separator"></div>' : ''}
            <div class="pop-menu-group">
              ${items.map((item) => `
                <button type="button" class="pop-menu-item${item.danger ? ' danger' : ''}" role="menuitem" ${item.attrs}>
                  ${svg(item.icon)}
                  <span class="pop-menu-label">${esc(item.label)}</span>
                  ${item.count ? `<span class="pop-menu-count">${esc(item.count)}</span>` : ''}
                </button>
              `).join('')}
            </div>
          `).join('')}
        </div>
      `;
    })() : ''}
  `;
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

function terminalClick(btn, d, idx, slotEl) {
  if (btn.dataset.switchSid) {
    const s = getSession(Number(btn.dataset.switchSid));
    if (s) {
      d.activeSid = s.sid;
      d.hostId = s.hostId;
      d.popover = null;
      renderSlot(idx);
    }
    return true;
  }

  if (btn.dataset.mod) {
    const prop = btn.dataset.mod === 'ctrl' ? 'ctrlState' : 'altState';
    d[prop] = (d[prop] + 1) % 3;
    renderSlot(idx);
    return true;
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
    return true;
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
    return true;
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
    return true;
  }

  if (btn.dataset.nvimLine) {
    const sess = getSession(d.activeSid);
    if (sess && getSessionConnState(sess) === 'connected') {
      sess.nvimLine = Number(btn.dataset.nvimLine);
      renderSlot(idx);
    }
    return true;
  }
}

function terminalAction(btn, d, idx, slotEl) {
  switch (btn.dataset.action) {
    case 'focus-term-input':
      slotEl.querySelector('[data-hidden-shell-input]')?.focus({ preventScroll: true });
      break;
    case 'toggle-two-rows':
      d.twoRows = !d.twoRows;
      renderSlot(idx);
      break;
    case 'toggle-session-pop':
      d.popover = d.popover === 'sessions' ? null : 'sessions';
      renderSlot(idx);
      break;
    case 'toggle-more-pop':
      d.popover = d.popover === 'more' ? null : 'more';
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
    case 'sim-jump-disconnect': {
      const s = getSession(d.activeSid);
      const conn = s ? getConnection(s.connId) : null;
      if (conn) {
        const hopName = conn.viaChain?.[0]?.name || '跳板机';
        markConnectionDisconnected(conn.connId, `跳板机 ${hopName} 连接已中断`);
      }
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
    default: return false;
  }
  return true;
}

function terminalInput(ev, d, idx, slotEl) {
  if (ev.target.matches('[data-hidden-shell-input]')) {
    d.cmdInput = ev.target.value;
    d.cursorPos = ev.target.selectionStart ?? d.cmdInput.length;
    const hostSpan = slotEl.querySelector('[data-cursor-host]');
    if (hostSpan) hostSpan.innerHTML = renderPromptCommandWithCursor(d);
    return true;
  }
}
