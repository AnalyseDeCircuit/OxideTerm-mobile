function renderConnectionSheet(d, sh) {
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
        ${renderChainStepStripHTML(sh.chainSteps)}
        <div class="sheet-body-note">
          ${sh.stepTag ? `<span class="soft-badge accent">${esc(sh.stepTag)}</span> ` : ''}未在已知主机中找到 <strong class="ink-primary mono-inline">${esc(formatSshEndpoint(h.host, h.port))}</strong>：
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
        ${renderChainStepStripHTML(sh.chainSteps)}
        <div class="sheet-body-note">
          ${sh.stepTag ? `<span class="soft-badge accent">${esc(sh.stepTag)}</span> ` : ''}<strong class="ink-primary mono-inline">${esc(formatSshEndpoint(h.host, h.port))}</strong> 返回的公钥与本地已知主机不一致：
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
        ${renderChainStepStripHTML(sh.chainSteps)}
        <div class="sheet-body-note">
          ${sh.stepTag ? `<span class="soft-badge accent">${esc(sh.stepTag)}</span> ` : ''}私钥 <strong class="ink-primary mono-inline">${esc(key.name)}</strong> 受口令保护：
        </div>
        <div class="sheet-field-group">
          <div class="sheet-field-row">
            <span class="sheet-field-label">私钥口令</span>
            <input type="${sh.showPass ? 'text' : 'password'}" class="sheet-field-input mono" data-unlock-passphrase-input value="${esc(sh.passphrase)}" placeholder="输入私钥口令（示例：oxide）" autocomplete="off">
            <button type="button" class="row-trailing-btn" data-action="toggle-sheet-secret" aria-label="显示或隐藏私钥口令">${svg('eye')}</button>
          </div>
          ${!sh.testConnection ? `<div class="sheet-field-row">
            <span class="sheet-field-label">保存解锁口令</span>
            <button type="button" class="ios-switch ${sh.savePassphrase ? 'on' : ''}" data-action="toggle-unlock-save" role="switch" aria-checked="${sh.savePassphrase}" aria-label="保存解锁口令"><i></i></button>
          </div>` : ''}
        </div>
        ${sh.error ? `<div class="ink-danger">${esc(sh.error)}</div>` : ''}
        <div class="sheet-btn-row">
          <button type="button" class="btn-secondary" data-action="close-overlay">取消</button>
          <button type="button" class="btn-cta" data-action="confirm-key-unlock">解锁并继续</button>
        </div>
      </section>
    `;
  }

  if (sh.type === 'missingkey') {
    const h = sh.host;
    const ownerHostId = d.pendingConnect?.host?.id || h.id || 0;
    const editBtnHtml = sh.isHop
      ? `<button type="button" class="btn-cta" data-edit-failed-hop="${sh.hopIndex}" data-failed-host-id="${ownerHostId}">编辑第 ${sh.hopIndex + 1} 跳</button>`
      : (ownerHostId > 0 ? `<button type="button" class="btn-cta" data-edit-host="${ownerHostId}">编辑连接</button>` : '');
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="dialog" aria-label="选择托管私钥">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong>${svg('key')}需要选择托管密钥</strong>
          <span class="soft-badge warn">${esc(h.name)}</span>
        </div>
        ${renderChainStepStripHTML(sh.chainSteps)}
        <div class="sheet-body-note">
          ${sh.stepTag ? `<span class="soft-badge accent">${esc(sh.stepTag)}</span> ` : ''}当前节点未绑定有效私钥，请选择一把托管密钥继续：
        </div>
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
          ${editBtnHtml}
        </div>
      </section>
    `;
  }

  if (sh.type === 'pwprompt') {
    const h = sh.host;
    const canSave = sh.canSavePassword !== undefined ? Boolean(sh.canSavePassword) : Boolean(h.id > 0);
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="dialog" aria-label="输入登录密码">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong>输入登录密码</strong>
          <span class="soft-badge mono-inline">${esc(h.user)}@${esc(formatSshEndpoint(h.host, h.port, true))}</span>
        </div>
        ${renderChainStepStripHTML(sh.chainSteps)}
        ${sh.stepTag ? `<div class="sheet-body-note"><span class="soft-badge accent">${esc(sh.stepTag)}</span> ${sh.isHop ? '请验证当前跳板节点密码' : '请验证目标主机账号密码'}</div>` : ''}
        <div class="sheet-field-group">
          <div class="sheet-field-row">
            <span class="sheet-field-label">账号密码</span>
            <input type="${sh.showPw ? 'text' : 'password'}" class="sheet-field-input mono" data-conn-password-input value="${esc(sh.password)}" placeholder="${sh.useEmptyPassword ? '已勾选空密码认证' : '输入账号登录密码'}" ${sh.useEmptyPassword ? 'disabled' : ''} autocomplete="off">
            <button type="button" class="row-trailing-btn" data-action="toggle-sheet-secret" aria-label="显示或隐藏密码">${svg('eye')}</button>
          </div>
          ${canSave ? `
            <div class="sheet-field-row">
              <span class="sheet-field-label">${sh.isHop ? '保存此跳密码' : '保存密码'}</span>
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
          <button type="button" class="btn-cta" data-action="confirm-conn-password">继续</button>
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
        ${renderChainStepStripHTML(sh.chainSteps)}
        <div class="sheet-body-note">
          ${sh.stepTag ? `<span class="soft-badge accent">${esc(sh.stepTag)}</span> ` : ''}${isRound1
            ? `服务端 <strong class="ink-primary mono-inline">${esc(formatSshEndpoint(h.host, h.port, true))}</strong> 要求完成多字段键盘交互验证：`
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
}

function connectionClick(btn, d, idx, slotEl) {
  if (btn.dataset.enterSession) {
    const s = getSession(Number(btn.dataset.enterSession));
    if (s) {
      d.activeSid = s.sid;
      d.hostId = s.hostId;
      d.route = 'terminal';
      d.popover = null;
      renderSlot(idx);
    }
    return true;
  }

  if (btn.dataset.closeSession) {
    closeTerminalSession(Number(btn.dataset.closeSession));
    renderStage();
    return true;
  }

  if (btn.dataset.connectHost) {
    const h = getHostById(Number(btn.dataset.connectHost));
    if (h) {
      d.sheet = null;
      d.popover = null;
      startConnectFlow(idx, { host: h, intent: 'ssh' });
    }
    return true;
  }

  if (btn.dataset.openSftpHost) {
    const h = getHostById(Number(btn.dataset.openSftpHost));
    if (h) {
      d.sheet = null;
      d.popover = null;
      startConnectFlow(idx, { host: h, intent: 'sftp' });
    }
    return true;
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
    return true;
  }

  if (btn.dataset.reuseConnSftp) {
    const conn = getConnection(btn.dataset.reuseConnSftp);
    if (conn && conn.state === 'connected') {
      attachSftpToConnection(d, conn, getHost(conn.hostId));
      renderStage();
    }
    return true;
  }

  if (btn.dataset.closeSftp) {
    closeSftpSession(btn.dataset.closeSftp);
    renderStage();
    return true;
  }

  if (btn.dataset.confirmDisconnectConn) {
    d.popover = null;
    d.sheet = { type: 'disconnectconn', connId: btn.dataset.confirmDisconnectConn };
    renderSlot(idx);
    return true;
  }

  if (btn.dataset.execDisconnectConn) {
    d.sheet = null;
    disconnectWholeConnection(btn.dataset.execDisconnectConn);
    renderStage();
    return true;
  }
}

function connectionRecoveryClick(btn, d, idx, slotEl) {
  if (btn.dataset.reconnectConn) {
    const conn = getConnection(btn.dataset.reconnectConn);
    if (conn) {
      startConnectFlow(idx, {
        host: getHost(conn.hostId),
        intent: 'reconnect',
        reconnectConnId: conn.connId
      });
    }
    return true;
  }
}

function connectionTrustClick(btn, d, idx, slotEl) {
  if (btn.dataset.copyFp !== undefined) {
    const fpText = btn.dataset.copyFp;
    navigator.clipboard?.writeText(fpText).catch(() => {});
    if (d.sheet) {
      d.sheet.copied = btn.dataset.copySlot || 'fp';
      renderSlot(idx);
    }
    return true;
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
          host: normalizeSshHost(h.host),
          port: Number(h.port) || 22,
          algo: sk.algo,
          fp: sk.fp
        });
      }
    }
    if (d.pendingConnect) {
      const curStep = d.pendingConnect.steps[d.pendingConnect.currentStepIdx];
      if (curStep) curStep.trustDone = true;
      advanceConnectPipeline(idx);
    } else {
      d.sheet = null;
      renderStage();
    }
    return true;
  }
}

function connectionQuickClick(btn, d, idx, slotEl) {
  if (btn.dataset.quickAuth) {
    if (d.sheet) {
      d.sheet.authType = btn.dataset.quickAuth;
      if (d.sheet.authType === 'key' && !d.sheet.keyId && sshKeys[0]) {
        d.sheet.keyId = sshKeys[0].id;
      }
      d.sheet.error = '';
      renderSlot(idx);
    }
    return true;
  }
}

function connectionAction(btn, d, idx, slotEl) {
  switch (btn.dataset.action) {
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
        return true;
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
        return true;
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
    case 'edit-failed-target': {
      const failedHostId = Number(btn.dataset.failedHostId || 0);
      d.sheet = null;
      d.pendingConnect = null;
      if (d.route !== 'form' && d.route !== 'jump-chain' && failedHostId > 0) {
        const h = getHostById(failedHostId);
        if (h) d.form = makeFormFromHost(h);
      }
      d.route = 'form';
      renderSlot(idx);
      break;
    }
    case 'retry-failed-connect': {
      const retryOpts = d.sheet?.retryOpts ? { ...d.sheet.retryOpts } : null;
      d.sheet = null;
      if (retryOpts) {
        startConnectFlow(idx, retryOpts);
      } else {
        renderSlot(idx);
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
          knownHosts.unshift({ host: normalizeSshHost(h.host), port: Number(h.port) || 22, algo: sk.algo, fp: sk.fp });
        }
        if (d.pendingConnect) {
          const curStep = d.pendingConnect.steps[d.pendingConnect.currentStepIdx];
          if (curStep) curStep.trustDone = true;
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
          return true;
        }
        const expected = key?.passphrase || 'oxide';
        if (rawPass !== expected) {
          sh.error = '私钥口令错误，无法解密该私钥';
          renderSlot(idx);
          return true;
        }
        if (key && sh.savePassphrase && !sh.testConnection) {
          key.savedPassphrase = true;
        }
        sh.passphrase = '';
        sh.error = '';
        if (d.pendingConnect) {
          const curStep = d.pendingConnect.steps[d.pendingConnect.currentStepIdx];
          if (curStep) curStep.keyUnlocked = true;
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
          return true;
        }
        if (!sh.useEmptyPassword && rawPw === 'wrong') {
          sh.error = '认证失败：密码错误，请重试';
          renderSlot(idx);
          return true;
        }
        sh.password = '';
        sh.error = '';
        if (d.pendingConnect) {
          const curStep = d.pendingConnect.steps[d.pendingConnect.currentStepIdx];
          if (curStep) {
            if (sh.savePassword && sh.canSavePassword !== false) {
              persistStepCredentialBinding(d.pendingConnect, curStep, {
                hasSavedPassword: !sh.useEmptyPassword,
                emptyPassword: Boolean(sh.useEmptyPassword)
              });
            }
            curStep.authDone = true;
          }
          advanceConnectPipeline(idx);
        } else {
          if (sh.savePassword && sh.host.id > 0) {
            const target = getHostById(sh.host.id);
            if (target) {
              target.hasSavedPassword = !sh.useEmptyPassword;
              target.emptyPassword = Boolean(sh.useEmptyPassword);
            }
          }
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
            return true;
          }
          if (v0 === 'wrong') {
            sh.error = '第 1 轮键盘交互验证失败，请核对凭据后重试';
            renderSlot(idx);
            return true;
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
            return true;
          }
          if (code.trim() === '000000') {
            sh.error = '验证码无效，请重新输入';
            renderSlot(idx);
            return true;
          }
          sh.code = '';
          sh.error = '';
          if (d.pendingConnect) {
            const curStep = d.pendingConnect.steps[d.pendingConnect.currentStepIdx];
            if (curStep) curStep.authDone = true;
            advanceConnectPipeline(idx);
          } else {
            d.sheet = null;
            renderStage();
          }
        }
      }
      break;
    }
    default: return false;
  }
  return true;
}

function connectionInput(ev, d, idx, slotEl) {
  if (ev.target.matches('[data-unlock-passphrase-input]')) {
    if (d.sheet?.type === 'keyunlock') {
      d.sheet.passphrase = ev.target.value;
      d.sheet.error = '';
    }
    return true;
  }

  if (ev.target.matches('[data-conn-password-input]')) {
    if (d.sheet?.type === 'pwprompt') {
      d.sheet.password = ev.target.value;
      d.sheet.error = '';
    }
    return true;
  }

  if (ev.target.matches('[data-kbi-input]')) {
    if (d.sheet?.type === 'kbi') {
      d.sheet[ev.target.dataset.kbiInput] = ev.target.value;
      d.sheet.error = '';
    }
    return true;
  }
}

function quickConnectionInput(ev, d, idx, slotEl) {
  if (ev.target.matches('[data-quick-ssh-input]')) {
    if (d.sheet) {
      d.sheet.uriValue = ev.target.value;
      d.sheet.error = '';
    }
    return true;
  }
}
