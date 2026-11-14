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

function renderTunnelsSheet(d, sh) {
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
}

function tunnelsClick(btn, d, idx, slotEl) {
  if (btn.dataset.openConnTunnels) {
    const connId = btn.dataset.openConnTunnels;
    const conn = getConnection(connId);
    const hostId = Number(btn.dataset.openHostTunnels || conn?.hostId || d.hostId || 1);
    d.popover = null;
    d.sheet = null;
    d.tunnelScope = { mode: 'conn', connId, hostId, returnRoute: d.route === 'terminal' || d.route === 'files' ? d.route : 'hosts' };
    d.route = 'tunnels';
    renderSlot(idx);
    return true;
  }

  if (btn.dataset.openHostTunnels) {
    const hostId = Number(btn.dataset.openHostTunnels);
    d.popover = null;
    d.sheet = null;
    d.tunnelScope = { mode: 'host', connId: '', hostId, returnRoute: 'hosts' };
    d.route = 'tunnels';
    renderSlot(idx);
    return true;
  }

  if (btn.dataset.tunnelMenu) {
    d.popover = null;
    d.sheet = { type: 'tunnelmenu', ruleId: btn.dataset.tunnelMenu, confirmDelete: false };
    renderSlot(idx);
    return true;
  }

  if (btn.dataset.startTunnel) {
    if (d.sheet?.type === 'tunnelmenu') d.sheet = null;
    startTunnelRule(idx, btn.dataset.startTunnel);
    return true;
  }

  if (btn.dataset.stopTunnelInst) {
    if (d.sheet?.type === 'tunnelmenu') d.sheet = null;
    stopTunnelInstance(btn.dataset.stopTunnelInst);
    renderStage();
    return true;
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
    return true;
  }

  if (btn.dataset.editTunnel) {
    const rule = tunnelRules.find((r) => r.id === btn.dataset.editTunnel);
    if (rule) {
      d.sheet = null;
      d.tunnelForm = makeDefaultTunnelForm(rule);
      d.route = 'tunnel-form';
      renderSlot(idx);
    }
    return true;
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
    return true;
  }

  if (btn.dataset.confirmDeleteTunnel) {
    deleteTunnelRuleConfirmed(btn.dataset.confirmDeleteTunnel);
    d.sheet = null;
    renderStage();
    return true;
  }

  if (btn.dataset.pickTunnelConn) {
    const connId = btn.dataset.pickTunnelConn;
    const ruleId = btn.dataset.pickTunnelRule;
    d.sheet = null;
    d.tunnelScope = { mode: 'conn', connId, hostId: getConnection(connId)?.hostId || d.hostId, returnRoute: d.tunnelScope?.returnRoute || 'hosts' };
    execStartTunnelOnConn(idx, ruleId, connId);
    renderStage();
    return true;
  }

  if (btn.dataset.newTunnelConnRule) {
    const ruleId = btn.dataset.newTunnelConnRule;
    const rule = tunnelRules.find((r) => r.id === ruleId);
    d.sheet = null;
    if (rule) {
      startConnectFlow(idx, { host: getHost(rule.hostId), intent: 'tunnel', tunnelRuleId: ruleId, forceNewConn: true });
    }
    return true;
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
    return true;
  }
}

function tunnelsAction(btn, d, idx, slotEl) {
  switch (btn.dataset.action) {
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
        return true;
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
    default: return false;
  }
  return true;
}

function tunnelsInput(ev, d, idx, slotEl) {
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
    return true;
  }
}
