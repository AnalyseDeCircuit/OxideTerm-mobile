/* ---------------------------------------------------------
 * SSH Jump Host / ProxyChain Resolution & SavedProxyHop Helpers
 * --------------------------------------------------------- */
function cloneSavedHop(hp) {
  return {
    hopId: hp.hopId || `hop-${nextHopSeq++}`,
    name: hp.name || '',
    host: normalizeSshHost(hp.host),
    port: Number(hp.port) || 22,
    user: hp.user || 'root',
    authType: hp.authType || 'key',
    keyId: hp.authType === 'key' ? (hp.keyId || '') : '',
    hasSavedPassword: Boolean(hp.hasSavedPassword),
    emptyPassword: Boolean(hp.emptyPassword),
    sourceHostId: hp.sourceHostId ?? null,
    serverKeyAlgo: hp.serverKeyAlgo || '',
    serverKeyFp: hp.serverKeyFp || ''
  };
}

function snapshotHostAsSavedHop(srcHost, hopIdOverride = null) {
  return {
    hopId: hopIdOverride || `hop-${nextHopSeq++}`,
    name: srcHost.name || '',
    host: normalizeSshHost(srcHost.host),
    port: Number(srcHost.port) || 22,
    user: srcHost.user || 'root',
    authType: srcHost.authType || 'key',
    keyId: srcHost.authType === 'key' ? (srcHost.keyId || '') : '',
    hasSavedPassword: Boolean(srcHost.hasSavedPassword),
    emptyPassword: Boolean(srcHost.emptyPassword),
    sourceHostId: srcHost.id > 0 ? srcHost.id : null,
    serverKeyAlgo: srcHost.serverKeyAlgo || '',
    serverKeyFp: srcHost.serverKeyFp || ''
  };
}

function resolveHostJumpChain(host) {
  if (!host) return { ok: true, mode: 'direct', hops: [] };
  if (Array.isArray(host.proxyChain)) {
    const hops = host.proxyChain.map((hp) => cloneSavedHop(hp));
    return { ok: true, mode: hops.length ? 'chain' : 'direct', hops };
  }
  if (host.jumpHostId != null) {
    const visited = new Set();
    if (host.id > 0) visited.add(host.id);
    const chain = [];
    let curId = host.jumpHostId;
    while (curId != null) {
      if (host.id > 0 && curId === host.id && chain.length === 0) {
        return {
          ok: false,
          mode: 'legacy-error',
          errorType: 'self',
          brokenId: curId,
          partialHops: [],
          message: `跳板配置指向目标自身（#${curId}），已阻止连接`
        };
      }
      if (visited.has(curId)) {
        return {
          ok: false,
          mode: 'legacy-error',
          errorType: 'cycle',
          brokenId: curId,
          partialHops: chain.reverse(),
          message: `跳板配置存在循环引用（#${curId}），已阻止连接`
        };
      }
      const jh = getHostById(curId);
      if (!jh) {
        return {
          ok: false,
          mode: 'legacy-error',
          errorType: 'missing',
          brokenId: curId,
          partialHops: chain.reverse(),
          message: `所引用的跳板主机（#${curId}）已删除，未自动改为直连`
        };
      }
      visited.add(curId);
      chain.push(snapshotHostAsSavedHop(jh, `legacy-hop-${jh.id}`));
      if (Array.isArray(jh.proxyChain)) {
        const prefix = jh.proxyChain.map((hp) => cloneSavedHop(hp));
        return { ok: true, mode: 'legacy', hops: [...prefix, ...chain.reverse()] };
      }
      curId = jh.jumpHostId ?? null;
    }
    const ordered = chain.reverse();
    return { ok: true, mode: ordered.length ? 'legacy' : 'direct', hops: ordered };
  }
  return { ok: true, mode: 'direct', hops: [] };
}

function getHopDisplayName(hop) {
  const n = String(hop.name || '').trim();
  if (n) return n;
  return formatSshEndpoint(hop.host, hop.port, true);
}

function formatHostRouteBadge(host) {
  const res = resolveHostJumpChain(host);
  if (!res.ok) return '跳板引用失效';
  if (!res.hops.length) return null;
  if (res.hops.length === 1) return `经 ${getHopDisplayName(res.hops[0])}`;
  return `经 ${res.hops.length} 跳 · ${getHopDisplayName(res.hops[0])} → ${getHopDisplayName(res.hops[res.hops.length - 1])}`;
}

function makeHopDraftFromSavedHop(hp) {
  const auth = hp.authType || 'key';
  return {
    hopId: hp.hopId || `hop-${nextHopSeq++}`,
    name: hp.name || '',
    host: normalizeSshHost(hp.host),
    port: String(hp.port || 22),
    user: hp.user || 'root',
    auth,
    keyId: auth === 'key' ? (hp.keyId || '') : '',
    password: '',
    ephemeralPassword: '',
    askPassword: auth === 'password' ? (!hp.hasSavedPassword && !hp.emptyPassword) : false,
    savePassword: Boolean(hp.hasSavedPassword),
    keepExistingPassword: Boolean(hp.hasSavedPassword),
    emptyPassword: Boolean(hp.emptyPassword),
    originEndpoint: {
      host: normalizeSshHost(hp.host),
      port: Number(hp.port) || 22,
      user: hp.user || 'root',
      auth
    },
    sourceHostId: hp.sourceHostId ?? null,
    serverKeyAlgo: hp.serverKeyAlgo || '',
    serverKeyFp: hp.serverKeyFp || ''
  };
}

function applySavedHostToHopDraft(srcHost) {
  // Desktop SavedProxyHop rule: copies ONLY this single host's endpoint & auth metadata (never its proxyChain and never plaintext secrets).
  const snap = snapshotHostAsSavedHop(srcHost);
  return makeHopDraftFromSavedHop(snap);
}

function makeDefaultHopForm(existingDraft = null, editingHopIdx = null, returnRoute = 'jump-chain') {
  if (existingDraft) {
    return {
      editingHopIdx,
      returnRoute,
      hopId: existingDraft.hopId || `hop-${nextHopSeq++}`,
      name: existingDraft.name || '',
      host: existingDraft.host || '',
      port: String(existingDraft.port || '22'),
      user: existingDraft.user || 'root',
      auth: existingDraft.auth || 'key',
      keyId: existingDraft.auth === 'key' ? (existingDraft.keyId || '') : '',
      password: existingDraft.ephemeralPassword || '',
      askPassword: Boolean(existingDraft.askPassword),
      savePassword: Boolean(existingDraft.savePassword),
      keepExistingPassword: Boolean(existingDraft.keepExistingPassword),
      emptyPassword: Boolean(existingDraft.emptyPassword),
      showPw: false,
      originEndpoint: existingDraft.originEndpoint ? { ...existingDraft.originEndpoint } : null,
      sourceHostId: existingDraft.sourceHostId ?? null,
      serverKeyAlgo: existingDraft.serverKeyAlgo || '',
      serverKeyFp: existingDraft.serverKeyFp || '',
      hostError: '',
      portError: '',
      authError: ''
    };
  }
  return {
    editingHopIdx: null,
    returnRoute,
    hopId: `hop-${nextHopSeq++}`,
    name: '',
    host: '',
    port: '22',
    user: 'root',
    auth: 'key',
    keyId: sshKeys[0]?.id || '',
    password: '',
    askPassword: false,
    savePassword: false,
    keepExistingPassword: false,
    emptyPassword: false,
    showPw: false,
    originEndpoint: null,
    sourceHostId: null,
    serverKeyAlgo: '',
    serverKeyFp: '',
    hostError: '',
    portError: '',
    authError: ''
  };
}

function invalidateSavedPasswordForEditedHop(hf) {
  if (!hf || !hf.keepExistingPassword || !hf.originEndpoint) return false;
  const parsedPort = parseSshPort(hf.port);
  const curPort = parsedPort.ok ? parsedPort.port : -1;
  if (
    normalizeSshHost(hf.host) === hf.originEndpoint.host
    && curPort === hf.originEndpoint.port
    && hf.user.trim() === hf.originEndpoint.user
    && hf.auth === hf.originEndpoint.auth
  ) {
    return false;
  }
  hf.keepExistingPassword = false;
  hf.savePassword = false;
  return true;
}

function formatHopDraftAuthLabel(hop) {
  if (hop.auth === 'key') {
    const k = getKeyById(hop.keyId);
    return k ? `密钥 · ${k.name}` : '密钥未选择';
  }
  if (hop.auth === 'password') {
    if (hop.emptyPassword) return '空密码';
    if (hop.keepExistingPassword || hop.savePassword) return '密码 · 已保存';
    if (hop.ephemeralPassword) return '密码 · 本次已填';
    return '密码 · 连接时询问';
  }
  return '键盘交互';
}

function formatTargetDraftAuthLabel(f) {
  if (f.auth === 'key') {
    const k = getKeyById(f.keyId);
    return k ? `密钥 · ${k.name}` : '密钥未选择';
  }
  if (f.auth === 'password') {
    if (f.emptyPassword) return '空密码';
    if (f.keepExistingPassword || f.savePassword) return '密码 · 已保存';
    return f.askPassword ? '密码 · 连接时询问' : '密码';
  }
  return '键盘交互';
}

function formatFormJumpSummary(f) {
  if (f.legacyJumpError) return '跳板引用已失效';
  const hops = f.proxyChain || [];
  if (!hops.length) return '直连';
  if (hops.length === 1) return `经 1 跳 · ${getHopDisplayName(hops[0])}`;
  return `经 ${hops.length} 跳 · ${getHopDisplayName(hops[0])} → ${getHopDisplayName(hops[hops.length - 1])}`;
}

function renderJumpChainScreen(d) {
  const f = d.form;
  const hops = f.proxyChain || [];
  const tr = f.lastTestResult;
  const targetTitle = f.name.trim() || normalizeSshHost(f.host) || '待填写目标主机';
  const targetEp = f.host.trim()
    ? `${f.user.trim() || 'root'}@${formatSshEndpoint(f.host, f.port)}`
    : '';

  const rightBadge = f.legacyJumpError
    ? '<span class="soft-badge warn">路径失效</span>'
    : hops.length
      ? `<span class="soft-badge accent">经 ${hops.length} 跳</span>`
      : '<span class="soft-badge muted">直连</span>';

  const targetStepRes = tr?.steps?.find((s) => s.role === 'target') || null;

  return `
    <header class="nav-row">
      <button type="button" class="text-btn accent nav-back-btn" data-action="close-jump-chain">${svg('back')}<span>返回</span></button>
      <strong class="page-title-sub">连接路径</strong>
      ${rightBadge}
    </header>

    <div class="scroll-body form-scroll tunnel-screen-enter">
      <section class="section-block" aria-label="有序连接链路">
        <div class="surface-group route-chain-group">
          <div class="route-node-row is-origin">
            <span class="route-rail"><i class="route-dot origin">${svg('phone')}</i></span>
            <div class="route-node-body">
              <div class="route-node-title">
                <strong>本机</strong>
                <span class="soft-badge muted">起点</span>
              </div>
            </div>
          </div>

          ${f.legacyJumpError ? `
            <div class="route-node-row is-error-hop" role="alert">
              <span class="route-rail"><i class="route-dot danger">!</i></span>
              <div class="route-error-main">
                <div class="route-node-body">
                  <div class="route-node-title">
                    <strong class="ink-danger">跳板引用已失效</strong>
                    <span class="soft-badge warn">已阻止连接</span>
                  </div>
                  <div class="route-node-sub ink-danger">${esc(f.legacyJumpError.message)}</div>
                </div>
                <button type="button" class="mini-pill-btn" data-action="clear-legacy-jump-error">改为直连</button>
              </div>
            </div>
          ` : ''}

          ${hops.map((hop, hIdx) => {
            const hopStep = tr?.steps?.find((s) => s.role === 'hop' && s.hopIndex === hIdx) || null;
            const isFailed = hopStep?.state === 'failed' || tr?.failedHopIndex === hIdx;
            const isPassed = hopStep?.state === 'done';
            const dotCls = isFailed ? 'danger' : isPassed ? 'ok' : 'hop';
            const originTag = f.legacyJumpMode && hop.sourceHostId
              ? '兼容旧配置'
              : hop.sourceHostId
                ? '已存快照'
                : '自定义';
            return `
              <div class="route-node-row is-hop ${isFailed ? 'is-failed' : ''}" data-hop-row="${hIdx}">
                <span class="route-rail"><i class="route-dot ${dotCls}">${hIdx + 1}</i></span>
                <button type="button" class="route-hop-tap" data-edit-hop="${hIdx}">
                  <span class="route-node-title">
                    <strong>${esc(getHopDisplayName(hop))}</strong>
                    <span class="soft-badge muted">${esc(originTag)}</span>
                    ${isPassed ? '<span class="soft-badge ok">已通过</span>' : ''}
                    ${isFailed ? `<span class="soft-badge warn">${esc(tr.failCategory || '失败')}</span>` : ''}
                  </span>
                  <span class="route-node-sub">
                    <span class="mono-endpoint route-ep-text">${esc(hop.user || 'root')}@${esc(formatSshEndpoint(hop.host, hop.port))}</span>
                    <span class="route-meta-sep" aria-hidden="true">·</span>
                    <span class="route-auth-text">${esc(formatHopDraftAuthLabel(hop))}</span>
                  </span>
                  ${isFailed && tr?.failDetail ? `<span class="route-node-err">${esc(tr.failDetail)}</span>` : ''}
                </button>
                <button type="button" class="row-trailing-btn hop-more-btn" data-hop-menu="${hIdx}" aria-label="管理第 ${hIdx + 1} 跳" title="管理此跳">${svg('more')}</button>
              </div>
            `;
          }).join('')}

          <div class="route-node-row is-target ${targetStepRes?.state === 'failed' ? 'is-failed' : ''}">
            <span class="route-rail is-last"><i class="route-dot ${targetStepRes?.state === 'failed' ? 'danger' : targetStepRes?.state === 'done' ? 'ok' : 'target'}">${svg('server')}</i></span>
            <div class="route-node-body">
              <div class="route-node-title">
                <strong>${esc(targetTitle)}</strong>
                <span class="soft-badge accent">终点</span>
                ${!hops.length && !f.legacyJumpError ? '<span class="soft-badge muted">直连</span>' : ''}
                ${targetStepRes?.state === 'done' ? '<span class="soft-badge ok">已通过</span>' : ''}
                ${targetStepRes?.state === 'failed' ? `<span class="soft-badge warn">${esc(tr.failCategory || '失败')}</span>` : ''}
              </div>
              <div class="route-node-sub">
                ${targetEp
                  ? `<span class="mono-endpoint route-ep-text">${esc(targetEp)}</span>`
                  : '<span class="route-auth-text">未填目标地址</span>'
                }
                <span class="route-meta-sep" aria-hidden="true">·</span>
                <span class="route-auth-text">${esc(formatTargetDraftAuthLabel(f))}</span>
              </div>
              ${targetStepRes?.state === 'failed' && tr?.failDetail ? `<div class="route-node-err">${esc(tr.failDetail)}</div>` : ''}
            </div>
          </div>
        </div>
      </section>

      <div class="jump-add-pair">
        <button type="button" class="jump-add-btn" data-action="open-pick-saved-hop">${svg('server')}<span>从已保存主机添加</span></button>
        <button type="button" class="jump-add-btn" data-action="open-new-custom-hop">${svg('plus')}<span>添加自定义跳点</span></button>
      </div>
      <div class="form-helper-slot" data-jump-error-slot role="alert">${esc(f.jumpError || '')}</div>
    </div>

    <div class="form-bottom-bar">
      <button type="button" class="btn-secondary" data-action="test-form-connection">测试整条路径</button>
      <button type="button" class="btn-cta" data-action="close-jump-chain">${svg('check')}<span>完成</span></button>
    </div>
  `;
}

function renderHopFormScreen(d) {
  const hf = d.hopForm || makeDefaultHopForm();
  const isEditing = hf.editingHopIdx !== null && hf.editingHopIdx !== undefined;
  const hopNumber = isEditing ? hf.editingHopIdx + 1 : (d.form.proxyChain?.length || 0) + 1;

  let pwPlaceholder = '输入此跳登录密码';
  if (hf.emptyPassword) {
    pwPlaceholder = '已启用空密码认证';
  } else if (hf.keepExistingPassword && hf.savePassword && !hf.password) {
    pwPlaceholder = '已保存此跳密码（留空保持不变）';
  } else if (hf.savePassword) {
    pwPlaceholder = '输入要保存的此跳密码';
  }

  return `
    <header class="nav-row">
      <button type="button" class="text-btn muted" data-action="cancel-hop-form">取消</button>
      <strong class="page-title-sub">${isEditing ? `编辑第 ${hopNumber} 跳` : '添加自定义跳点'}</strong>
      <span class="soft-badge accent">第 ${hopNumber} 跳</span>
    </header>

    <div class="scroll-body form-scroll tunnel-screen-enter">
      <div class="surface-group">
        <div class="form-row">
          <span class="form-label">备注名</span>
          <input type="text" class="form-input" data-hop-field="name" value="${esc(hf.name)}" placeholder="选填，如 bastion-hk" autocomplete="off">
        </div>
        <div class="form-row ${hf.hostError ? 'is-invalid' : ''}">
          <span class="form-label">地址</span>
          <input type="text" class="form-input mono" data-hop-field="host" value="${esc(hf.host)}" aria-invalid="${Boolean(hf.hostError)}" placeholder="IP / 域名 / IPv6" autocomplete="off" spellcheck="false">
        </div>
        <div class="form-row ${hf.portError ? 'is-invalid' : ''}">
          <span class="form-label">端口</span>
          <input type="text" inputmode="numeric" class="form-input mono" data-hop-field="port" value="${esc(hf.port)}" aria-invalid="${Boolean(hf.portError)}" aria-label="跳点端口" placeholder="22" autocomplete="off">
        </div>
      </div>
      <div class="form-helper-slot" data-hop-host-error-slot role="alert">${esc(hf.hostError || hf.portError || '')}</div>

      <div class="surface-group">
        <div class="form-row">
          <span class="form-label">用户</span>
          <input type="text" class="form-input mono" data-hop-field="user" value="${esc(hf.user)}" placeholder="root / ops" autocomplete="off" spellcheck="false">
        </div>
        <div class="form-row">
          <span class="form-label">认证</span>
          <div class="inline-seg" role="radiogroup" aria-label="跳点认证方式">
            ${[['key', '密钥'], ['password', '密码'], ['kbd', '键盘交互']].map(([val, txt]) => `
              <button type="button" class="${hf.auth === val ? 'active' : ''}" data-hop-auth="${val}">${txt}</button>
            `).join('')}
          </div>
        </div>
        ${hf.auth === 'key' ? `
          <div class="form-row-stack">
            <div class="stack-row-head">
              <span class="form-label">托管密钥</span>
              <button type="button" class="text-btn accent" data-action="open-key-sheet-from-hop">+ 导入 / 生成</button>
            </div>
            ${sshKeys.length ? `
              <div class="key-pick-list" role="radiogroup" aria-label="选择此跳托管密钥">
                ${sshKeys.map((k) => {
                  const sel = hf.keyId === k.id;
                  return `
                    <button type="button" class="key-pick-item ${sel ? 'active' : ''}" data-select-hop-key="${esc(k.id)}">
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
        ` : hf.auth === 'password' ? `
          <div class="form-row password-entry-row">
            <span class="form-label">密码输入</span>
            <div class="inline-seg password-entry-seg" role="group" aria-label="此跳密码输入">
              ${[[false, '表单输入'], [true, '连接时询问']].map(([ask, label]) => `
                <button type="button" class="${Boolean(hf.askPassword) === ask ? 'active' : ''}" data-action="set-hop-password-entry" data-ask="${ask}" aria-pressed="${Boolean(hf.askPassword) === ask}">${label}</button>
              `).join('')}
            </div>
          </div>
          ${!hf.askPassword ? `
            <div class="form-row">
              <span class="form-label">密码</span>
              <input type="${hf.showPw ? 'text' : 'password'}" class="form-input mono" data-hop-field="password" value="${esc(hf.password)}" placeholder="${esc(pwPlaceholder)}" ${hf.emptyPassword ? 'disabled' : ''} autocomplete="off">
              <button type="button" class="row-trailing-btn" data-action="toggle-hop-pw" aria-label="${hf.showPw ? '隐藏密码' : '显示密码'}">${svg('eye')}</button>
            </div>
            <div class="form-row">
              <span class="form-label">保存密码</span>
              <button type="button" class="ios-switch ${hf.savePassword ? 'on' : ''}" data-action="toggle-hop-save-password" role="switch" aria-checked="${hf.savePassword}" aria-label="保存此跳密码"><i></i></button>
            </div>
            <div class="form-row">
              <span class="form-label">使用空密码</span>
              <button type="button" class="ios-switch ${hf.emptyPassword ? 'on' : ''}" data-action="toggle-hop-empty-password" role="switch" aria-checked="${hf.emptyPassword}" aria-label="此跳使用空密码"><i></i></button>
            </div>
          ` : ''}
        ` : `
          <div class="form-row">
            <span class="form-label">服务端质询</span>
            <span class="soft-badge muted">连接此跳时响应一轮或多轮输入</span>
          </div>
        `}
      </div>
      <div class="form-helper-slot" data-hop-auth-error-slot role="alert">${esc(hf.authError || '')}</div>
    </div>

    <div class="form-bottom-bar">
      <button type="button" class="btn-secondary" data-action="cancel-hop-form">取消</button>
      <button type="button" class="btn-cta" data-action="confirm-hop-form">${svg('check')}<span>${isEditing ? '更新跳点' : '加入路径'}</span></button>
    </div>
  `;
}

/* ---------------------------------------------------------
 * Flat Liquid Glass Bottom Sheets (Auth, Keys, Host Trust & Lifecycle)
 * --------------------------------------------------------- */
function renderChainStepStripHTML(chainSteps) {
  if (!Array.isArray(chainSteps) || chainSteps.length <= 1) return '';
  return `
    <div class="chain-step-strip" aria-label="多跳连接进度">
      ${chainSteps.map((st, idx) => {
        const cls = st.state === 'done'
          ? 'is-done'
          : st.state === 'failed'
            ? 'is-failed'
            : st.state === 'current'
              ? 'is-current'
              : 'is-pending';
        const mark = st.state === 'done' ? '✓' : st.state === 'failed' ? '!' : String(idx + 1);
        return `
          ${idx > 0 ? '<span class="chain-step-arrow">→</span>' : ''}
          <span class="chain-step-pill ${cls}">
            <i>${mark}</i>
            <span>${esc(st.label)}</span>
          </span>
        `;
      }).join('')}
    </div>
  `;
}

function renderJumpHostsSheet(d, sh) {
  if (sh.type === 'hopmenu') {
    const hops = d.form?.proxyChain || [];
    const hIdx = Number(sh.hopIdx);
    const hop = hops[hIdx];
    if (!hop) return '';
    const originTag = d.form?.legacyJumpMode && hop.sourceHostId
      ? '兼容旧配置'
      : hop.sourceHostId
        ? '已存快照'
        : '自定义';
    const ep = `${hop.user || 'root'}@${formatSshEndpoint(hop.host, hop.port)}`;
    const canUp = hIdx > 0;
    const canDown = hIdx < hops.length - 1;
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="dialog" aria-label="管理第 ${hIdx + 1} 跳">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong>${esc(getHopDisplayName(hop))}</strong>
          <span class="soft-badge accent">第 ${hIdx + 1} 跳 · ${esc(originTag)}</span>
        </div>
        <div class="fp-box hop-detail-box">
          <div>${esc(ep)}</div>
          <div class="ink-secondary">${esc(formatHopDraftAuthLabel(hop))}</div>
        </div>
        <div class="sheet-action-grid cols-4">
          <button type="button" class="sheet-action-btn" data-edit-hop="${hIdx}">${svg('edit')}<span>编辑</span></button>
          <button type="button" class="sheet-action-btn" data-hop-move="-1" data-hop-idx="${hIdx}" ${canUp ? '' : 'disabled'}>${svg('up')}<span>上移</span></button>
          <button type="button" class="sheet-action-btn" data-hop-move="1" data-hop-idx="${hIdx}" ${canDown ? '' : 'disabled'}>${svg('down')}<span>下移</span></button>
          <button type="button" class="sheet-action-btn danger" data-hop-remove="${hIdx}">${svg('trash')}<span>移除</span></button>
        </div>
      </section>
    `;
  }

  if (sh.type === 'jumperror') {
    const h = sh.host;
    const msg = sh.errorInfo?.message || '所引用的跳板主机不可用，未自动降级为直连。请编辑连接路径重新指定。';
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="alertdialog" aria-label="跳板路径失效">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong class="ink-danger">${svg('alert')}连接路径不可用</strong>
          <span class="soft-badge warn">已阻止直连</span>
        </div>
        <div class="sheet-body-note">${esc(msg)}</div>
        <div class="sheet-btn-row">
          <button type="button" class="btn-secondary" data-action="close-overlay">取消</button>
          <button type="button" class="btn-cta" data-edit-host-chain="${h.id}">修复路径</button>
        </div>
      </section>
    `;
  }

  if (sh.type === 'hoppick') {
    const excludeId = d.form?.editingHostId || 0;
    const candidates = hosts.filter((x) => x.id !== excludeId);
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="dialog" aria-label="从已保存主机添加跳点">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong>从已保存主机添加跳点</strong>
          <span class="soft-badge muted">${candidates.length} 台可选</span>
        </div>
        ${candidates.length ? `
          <div class="sheet-body-note">仅添加所选主机单跳信息，不递归继承其跳板链，也不会回显已保存密码：</div>
          <div class="hop-pick-list">
            ${candidates.map((cand) => {
              const hasOwnJump = Boolean(
                (Array.isArray(cand.proxyChain) && cand.proxyChain.length > 0)
                || (cand.proxyChain == null && cand.jumpHostId != null)
              );
              return `
                <button type="button" class="hop-pick-btn" data-pick-saved-hop="${cand.id}">
                  <span class="hop-pick-main">
                    <strong>${esc(cand.name)}</strong>
                    <small class="mono-endpoint">${esc(cand.user)}@${esc(formatSshEndpoint(cand.host, cand.port))} · ${esc(formatHostAuthLabel(cand))}</small>
                  </span>
                  <span class="hop-pick-right">
                    ${hasOwnJump ? '<span class="soft-badge muted">仅此节点</span>' : ''}
                    ${svg('plus')}
                  </span>
                </button>
              `;
            }).join('')}
          </div>
          <div class="sheet-btn-row">
            <button type="button" class="btn-secondary" data-action="close-overlay">取消</button>
            <button type="button" class="btn-secondary" data-action="switch-hoppick-to-custom">改填自定义跳点</button>
          </div>
        ` : `
          <div class="surface-group empty-state-box">
            <div>暂无可作为跳点的已保存主机</div>
            <div class="ink-tertiary" style="margin-top:4px">可直接填写自定义跳点，无需先保存为主机</div>
          </div>
          <div class="sheet-btn-row">
            <button type="button" class="btn-secondary" data-action="close-overlay">取消</button>
            <button type="button" class="btn-cta" data-action="switch-hoppick-to-custom">${svg('plus')}<span>添加自定义跳点</span></button>
          </div>
        `}
      </section>
    `;
  }

  if (sh.type === 'chainresult') {
    const steps = sh.steps || [];
    const isOk = Boolean(sh.ok);
    const failedIsHop = !isOk && sh.failedHopIndex >= 0;
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="${isOk ? 'dialog' : 'alertdialog'}" aria-label="${isOk ? '连接测试结果' : '连接路径失败定位'}">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong class="${isOk ? 'ink-ok' : 'ink-danger'}">${svg(isOk ? 'shield' : 'alert')}${esc(sh.failTitle || (isOk ? '连接测试通过' : '连接未完成'))}</strong>
          <span class="soft-badge ${isOk ? 'ok' : 'warn'}">${esc(isOk ? '仅验证未建会话' : (sh.failCategory || '连接失败'))}</span>
        </div>
        ${sh.failDetail ? `<div class="sheet-body-note">${esc(sh.failDetail)}</div>` : ''}
        <div class="impact-list chain-result-list">
          ${steps.map((st) => {
            const stBadge = st.state === 'done'
              ? '<span class="soft-badge ok">已通过</span>'
              : st.state === 'failed'
                ? `<span class="soft-badge warn">${esc(st.failCategory || sh.failCategory || '失败')}</span>`
                : '<span class="soft-badge muted">未执行</span>';
            return `
              <div class="impact-item chain-result-item ${st.state === 'failed' ? 'is-failed' : ''}">
                <span class="chain-result-left">
                  <strong>${esc(st.roleLabel)} · ${esc(st.label)}</strong>
                  <small class="mono-endpoint">${esc(st.endpoint)}</small>
                </span>
                ${stBadge}
              </div>
            `;
          }).join('')}
        </div>
        ${isOk ? `
          <div class="sheet-btn-row">
            <button type="button" class="btn-cta" data-action="close-overlay">完成</button>
          </div>
        ` : `
          <div class="sheet-btn-row ${sh.retryOpts ? 'triple' : ''}">
            <button type="button" class="btn-secondary" data-action="close-overlay">关闭</button>
            ${failedIsHop
              ? `<button type="button" class="btn-secondary" data-edit-failed-hop="${sh.failedHopIndex}" data-failed-host-id="${sh.hostId || 0}">修改第 ${sh.failedHopIndex + 1} 跳</button>`
              : `<button type="button" class="btn-secondary" data-action="edit-failed-target" data-failed-host-id="${sh.hostId || 0}">修改目标</button>`
            }
            ${sh.retryOpts ? `<button type="button" class="btn-cta" data-action="retry-failed-connect">重试</button>` : ''}
          </div>
        `}
      </section>
    `;
  }
}

function jumpHostsClick(btn, d, idx, slotEl) {
  if (btn.dataset.pickSavedHop) {
    const srcHost = getHostById(Number(btn.dataset.pickSavedHop));
    if (srcHost) {
      d.form.proxyChain = [...(d.form.proxyChain || []), applySavedHostToHopDraft(srcHost)];
      d.form.legacyJumpError = null;
      d.form.legacyJumpMode = false;
      d.form.jumpError = '';
      d.form.lastTestResult = null;
      d.sheet = null;
      renderSlot(idx);
    }
    return true;
  }

  if (btn.dataset.hopMenu !== undefined) {
    const hopIdx = Number(btn.dataset.hopMenu);
    if (d.form?.proxyChain?.[hopIdx]) {
      d.sheet = { type: 'hopmenu', hopIdx };
      renderSlot(idx);
    }
    return true;
  }

  if (btn.dataset.editHop !== undefined) {
    const hopIdx = Number(btn.dataset.editHop);
    const existingHop = d.form.proxyChain?.[hopIdx];
    if (existingHop) {
      d.sheet = null;
      d.hopForm = makeDefaultHopForm(existingHop, hopIdx, d.route === 'jump-chain' ? 'jump-chain' : 'form');
      d.route = 'hop-form';
      renderSlot(idx);
    }
    return true;
  }

  if (btn.dataset.hopMove !== undefined) {
    const hopIdx = Number(btn.dataset.hopIdx);
    const delta = Number(btn.dataset.hopMove);
    const arr = d.form.proxyChain || [];
    const nextIdx = hopIdx + delta;
    if (hopIdx >= 0 && hopIdx < arr.length && nextIdx >= 0 && nextIdx < arr.length) {
      const [moved] = arr.splice(hopIdx, 1);
      arr.splice(nextIdx, 0, moved);
      d.form.legacyJumpMode = false;
      d.form.jumpError = '';
      d.form.lastTestResult = null;
      if (d.sheet?.type === 'hopmenu') d.sheet = null;
      renderSlot(idx);
    }
    return true;
  }

  if (btn.dataset.hopRemove !== undefined) {
    const hopIdx = Number(btn.dataset.hopRemove);
    const arr = d.form.proxyChain || [];
    if (hopIdx >= 0 && hopIdx < arr.length) {
      arr.splice(hopIdx, 1);
      d.form.legacyJumpMode = false;
      d.form.jumpError = '';
      d.form.lastTestResult = null;
      if (d.sheet?.type === 'hopmenu') d.sheet = null;
      renderSlot(idx);
    }
    return true;
  }

  if (btn.dataset.hopAuth) {
    if (d.hopForm) {
      d.hopForm.auth = btn.dataset.hopAuth;
      invalidateSavedPasswordForEditedHop(d.hopForm);
      if (d.hopForm.auth === 'key' && !d.hopForm.keyId && sshKeys[0]) {
        d.hopForm.keyId = sshKeys[0].id;
      }
      d.hopForm.authError = '';
      renderSlot(idx);
    }
    return true;
  }

  if (btn.dataset.selectHopKey) {
    if (d.hopForm) {
      d.hopForm.keyId = btn.dataset.selectHopKey;
      d.hopForm.authError = '';
      renderSlot(idx);
    }
    return true;
  }

  if (btn.dataset.editHostChain) {
    const h = getHostById(Number(btn.dataset.editHostChain));
    if (h) {
      d.sheet = null;
      d.popover = null;
      d.pendingConnect = null;
      d.form = makeFormFromHost(h);
      d.route = 'jump-chain';
      renderSlot(idx);
    }
    return true;
  }

  if (btn.dataset.editFailedHop !== undefined) {
    const failedHopIdx = Number(btn.dataset.editFailedHop);
    const failedHostId = Number(btn.dataset.failedHostId || 0);
    d.sheet = null;
    d.pendingConnect = null;
    if (d.route !== 'form' && d.route !== 'jump-chain' && failedHostId > 0) {
      const h = getHostById(failedHostId);
      if (h) d.form = makeFormFromHost(h);
    }
    const targetHop = d.form?.proxyChain?.[failedHopIdx];
    if (targetHop) {
      d.hopForm = makeDefaultHopForm(targetHop, failedHopIdx, 'jump-chain');
      d.route = 'hop-form';
    } else {
      d.route = 'jump-chain';
    }
    renderSlot(idx);
    return true;
  }
}

function jumpHostsAction(btn, d, idx, slotEl) {
  switch (btn.dataset.action) {
    case 'open-jump-chain':
      d.form.jumpError = '';
      d.route = 'jump-chain';
      renderSlot(idx);
      break;
    case 'close-jump-chain':
      d.route = 'form';
      renderSlot(idx);
      break;
    case 'clear-legacy-jump-error':
      d.form.legacyJumpError = null;
      d.form.legacyJumpMode = false;
      d.form.proxyChain = [];
      d.form.jumpError = '';
      d.form.lastTestResult = null;
      renderSlot(idx);
      break;
    case 'open-pick-saved-hop':
      d.sheet = { type: 'hoppick' };
      renderSlot(idx);
      break;
    case 'switch-hoppick-to-custom':
    case 'open-new-custom-hop':
      d.sheet = null;
      d.hopForm = makeDefaultHopForm(null, null, 'jump-chain');
      d.route = 'hop-form';
      renderSlot(idx);
      break;
    case 'set-hop-password-entry': {
      if (!d.hopForm) break;
      const askPassword = btn.dataset.ask === 'true';
      if (Boolean(d.hopForm.askPassword) === askPassword) break;
      d.hopForm.askPassword = askPassword;
      d.hopForm.password = '';
      d.hopForm.emptyPassword = false;
      d.hopForm.savePassword = false;
      d.hopForm.keepExistingPassword = false;
      d.hopForm.authError = '';
      renderSlot(idx);
      break;
    }
    case 'toggle-hop-pw':
      if (d.hopForm) {
        d.hopForm.showPw = !d.hopForm.showPw;
        renderSlot(idx);
      }
      break;
    case 'toggle-hop-save-password':
      if (d.hopForm) {
        d.hopForm.savePassword = !d.hopForm.savePassword;
        if (!d.hopForm.savePassword) d.hopForm.keepExistingPassword = false;
        d.hopForm.authError = '';
        renderSlot(idx);
      }
      break;
    case 'toggle-hop-empty-password':
      if (d.hopForm) {
        d.hopForm.emptyPassword = !d.hopForm.emptyPassword;
        if (d.hopForm.emptyPassword) d.hopForm.password = '';
        d.hopForm.authError = '';
        renderSlot(idx);
      }
      break;
    case 'cancel-hop-form':
      d.route = d.hopForm?.returnRoute || 'jump-chain';
      d.hopForm = null;
      renderSlot(idx);
      break;
    case 'confirm-hop-form': {
      const hf = d.hopForm;
      if (!hf) break;
      invalidateSavedPasswordForEditedHop(hf);
      hf.hostError = '';
      hf.portError = '';
      hf.authError = '';
      if (!normalizeSshHost(hf.host)) {
        hf.hostError = '请填写此跳主机 IP、域名或 IPv6 地址';
        renderSlot(idx);
        document.querySelector(`[data-slot="${idx}"] [data-hop-field="host"]`)?.focus();
        return true;
      }
      const portRes = parseSshPort(hf.port);
      if (!portRes.ok) {
        hf.portError = portRes.error;
        renderSlot(idx);
        document.querySelector(`[data-slot="${idx}"] [data-hop-field="port"]`)?.focus();
        return true;
      }
      if (hf.auth === 'key' && (!hf.keyId || !getKeyById(hf.keyId))) {
        hf.authError = '请选择此跳使用的托管密钥，或先导入 / 生成私钥';
        renderSlot(idx);
        return true;
      }
      if (
        hf.auth === 'password'
        && !hf.askPassword
        && !hf.emptyPassword
        && !hf.password
        && !hf.keepExistingPassword
        && hf.savePassword
      ) {
        hf.authError = '请输入要保存的此跳密码，或改为连接时询问';
        renderSlot(idx);
        return true;
      }
      const cleanHost = normalizeSshHost(hf.host);
      const cleanUser = hf.user.trim() || 'root';
      const nextDraft = {
        hopId: hf.hopId || `hop-${nextHopSeq++}`,
        name: hf.name.trim(),
        host: cleanHost,
        port: String(portRes.port),
        user: cleanUser,
        auth: hf.auth,
        keyId: hf.auth === 'key' ? hf.keyId : '',
        password: '',
        ephemeralPassword: hf.auth === 'password' && !hf.askPassword && !hf.emptyPassword ? hf.password : '',
        askPassword: hf.auth === 'password' ? Boolean(hf.askPassword) : false,
        savePassword: hf.auth === 'password' && !hf.askPassword && !hf.emptyPassword && Boolean(hf.savePassword),
        keepExistingPassword: hf.auth === 'password' && !hf.askPassword && !hf.emptyPassword && Boolean(hf.keepExistingPassword),
        emptyPassword: hf.auth === 'password' && !hf.askPassword && Boolean(hf.emptyPassword),
        originEndpoint: {
          host: cleanHost,
          port: portRes.port,
          user: cleanUser,
          auth: hf.auth
        },
        sourceHostId: hf.sourceHostId ?? null,
        serverKeyAlgo: hf.serverKeyAlgo || '',
        serverKeyFp: hf.serverKeyFp || ''
      };
      if (!Array.isArray(d.form.proxyChain)) d.form.proxyChain = [];
      if (hf.editingHopIdx !== null && hf.editingHopIdx !== undefined && hf.editingHopIdx < d.form.proxyChain.length) {
        d.form.proxyChain[hf.editingHopIdx] = nextDraft;
      } else {
        d.form.proxyChain.push(nextDraft);
      }
      d.form.legacyJumpError = null;
      d.form.legacyJumpMode = false;
      d.form.jumpError = '';
      d.form.lastTestResult = null;
      const backTo = hf.returnRoute || 'jump-chain';
      d.hopForm = null;
      d.route = backTo;
      renderSlot(idx);
      break;
    }
    default: return false;
  }
  return true;
}

function jumpHostsInput(ev, d, idx, slotEl) {
  if (ev.target.dataset.hopField) {
    const field = ev.target.dataset.hopField;
    if (d.hopForm) {
      d.hopForm[field] = ev.target.value;
      if (invalidateSavedPasswordForEditedHop(d.hopForm)) {
        const caret = ev.target.selectionStart;
        renderSlot(idx);
        const input = document.querySelector(`[data-slot="${idx}"] [data-hop-field="${field}"]`);
        input?.focus();
        if (caret != null) input?.setSelectionRange(caret, caret);
        return true;
      }
      if (field === 'password' && d.hopForm.authError) {
        d.hopForm.authError = '';
        const errSlot = slotEl.querySelector('[data-hop-auth-error-slot]');
        if (errSlot) errSlot.textContent = '';
      }
      if ((field === 'host' || field === 'port') && (d.hopForm.hostError || d.hopForm.portError)) {
        if (field === 'host') d.hopForm.hostError = '';
        if (field === 'port') d.hopForm.portError = '';
        ev.target.setAttribute('aria-invalid', 'false');
        ev.target.closest('.form-row')?.classList.remove('is-invalid');
        const errSlot = slotEl.querySelector('[data-hop-host-error-slot]');
        if (errSlot) errSlot.textContent = d.hopForm.hostError || d.hopForm.portError || '';
      }
    }
    return true;
  }
}
