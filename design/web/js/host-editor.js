/* ---------------------------------------------------------
 * Screen 4: New / Edit Connection Form + Jump Chain & Hop Editor
 * --------------------------------------------------------- */

function renderFormScreen(d) {
  const f = d.form;
  if (f.group && !hostGroups.includes(f.group)) f.group = '';
  const isEditing = Boolean(f.editingHostId);
  const jumpSummary = formatFormJumpSummary(f);
  const tr = f.lastTestResult;
  const testSummaryTxt = !tr
    ? '验证可达、指纹与认证'
    : tr.ok
      ? `已通过 · ${tr.steps.length} 节点`
      : tr.failCategory || '未通过';
  const testSummaryCls = !tr ? 'ink-tertiary' : tr.ok ? 'ink-ok' : 'ink-danger';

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
      <div class="surface-group">
        <div class="form-row">
          <span class="form-label">名称</span>
          <input type="text" class="form-input" data-form-field="name" value="${esc(f.name)}" placeholder="sg-edge-02">
        </div>
        <div class="form-row ${f.hostError ? 'is-invalid' : ''}">
          <span class="form-label">地址</span>
          <input type="text" class="form-input mono" data-form-field="host" value="${esc(f.host)}" aria-invalid="${Boolean(f.hostError)}" placeholder="IP / 域名 / IPv6" autocomplete="off" spellcheck="false">
        </div>
        <div class="form-row ${f.portError ? 'is-invalid' : ''}">
          <span class="form-label">端口</span>
          <input type="text" inputmode="numeric" class="form-input mono" data-form-field="port" value="${esc(f.port)}" aria-invalid="${Boolean(f.portError)}" aria-label="端口" placeholder="22" autocomplete="off">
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
      <div class="form-helper-slot" data-host-error-slot role="alert">${esc(f.hostError || f.portError || '')}</div>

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
        <button type="button" class="form-row-tap" data-action="open-jump-chain">
          <span class="form-label">连接路径</span>
          <span class="row-value-inline">
            ${f.legacyJumpError ? '<span class="soft-badge warn">失效</span>' : ''}
            <span class="${f.legacyJumpError ? 'ink-danger' : 'ink-primary'} row-value-trunc" data-jump-summary-text>${esc(jumpSummary)}</span>
            ${svg('chevron')}
          </span>
        </button>
        <button type="button" class="form-row-tap" data-action="test-form-connection">
          <span class="form-label">测试连接</span>
          <span class="row-value-inline">
            <span class="${testSummaryCls} row-value-trunc" data-test-summary-text>${esc(testSummaryTxt)}</span>
            ${svg('chevron')}
          </span>
        </button>
      </div>
      <div class="form-helper-slot" data-jump-error-slot role="alert">${esc(f.jumpError || '')}</div>
    </div>

    <div class="form-bottom-bar">
      <button type="button" class="btn-secondary" data-action="save-host-only">仅保存</button>
      <button type="button" class="btn-cta" data-action="save-and-connect">${svg('terminal')}<span>连接</span></button>
    </div>
  `;
}

function validateTargetFormAndChain(f, requireConnectPassword) {
  invalidateSavedPasswordForEditedTarget(f);
  f.hostError = '';
  f.portError = '';
  f.authError = '';
  f.jumpError = '';

  if (!normalizeSshHost(f.host)) {
    f.hostError = '请填写主机 IP、域名或 IPv6 地址';
    return { ok: false, focusField: 'host' };
  }
  const portRes = parseSshPort(f.port);
  if (!portRes.ok) {
    f.portError = portRes.error;
    return { ok: false, focusField: 'port' };
  }
  if (f.auth === 'key' && (!f.keyId || !getKeyById(f.keyId))) {
    f.authError = '请选择一把托管密钥，或先导入 / 生成私钥';
    return { ok: false };
  }
  if (
    f.auth === 'password'
    && !f.askPassword
    && !f.emptyPassword
    && !f.password
    && !f.keepExistingPassword
    && (f.savePassword || requireConnectPassword)
  ) {
    f.authError = '请输入密码，或选择连接时询问。';
    return { ok: false };
  }
  if (f.legacyJumpError) {
    f.jumpError = f.legacyJumpError.message || '所引用的跳板主机不可用，请进入连接路径修复或改为直连';
    return { ok: false };
  }
  const hops = f.proxyChain || [];
  for (let i = 0; i < hops.length; i += 1) {
    const hp = hops[i];
    if (!normalizeSshHost(hp.host)) {
      f.jumpError = `第 ${i + 1} 跳缺少主机地址，请完善后再继续`;
      return { ok: false, hopIdx: i };
    }
    const hpPort = parseSshPort(hp.port);
    if (!hpPort.ok) {
      f.jumpError = `第 ${i + 1} 跳${hpPort.error}`;
      return { ok: false, hopIdx: i };
    }
    if (hp.auth === 'key' && (!hp.keyId || !getKeyById(hp.keyId))) {
      f.jumpError = `第 ${i + 1} 跳未选择有效的托管密钥`;
      return { ok: false, hopIdx: i };
    }
  }
  return { ok: true, targetPort: portRes.port };
}

function hostEditorClick(btn, d, idx, slotEl) {
  if (btn.dataset.selectFormKey) {
    d.form.keyId = btn.dataset.selectFormKey;
    d.form.authError = '';
    renderSlot(idx);
    return true;
  }
}

function hostAuthClick(btn, d, idx, slotEl) {
  if (btn.dataset.authMode) {
    d.form.auth = btn.dataset.authMode;
    invalidateSavedPasswordForEditedTarget(d.form);
    if (d.form.auth === 'key' && !d.form.keyId && sshKeys[0]) {
      d.form.keyId = sshKeys[0].id;
    }
    d.form.authError = '';
    d.form.lastTestResult = null;
    renderSlot(idx);
    return true;
  }
}

function hostEditorAction(btn, d, idx, slotEl) {
  switch (btn.dataset.action) {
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
    case 'test-form-connection': {
      const f = d.form;
      const check = validateTargetFormAndChain(f, false);
      if (!check.ok) {
        if (d.route === 'jump-chain' && (f.hostError || f.portError || f.authError) && !f.jumpError) {
          d.route = 'form';
        }
        renderSlot(idx);
        if (check.focusField) {
          document.querySelector(`[data-slot="${idx}"] [data-form-field="${check.focusField}"]`)?.focus();
        }
        return true;
      }
      const existing = f.editingHostId ? getHostById(f.editingHostId) : null;
      const cleanHost = normalizeSshHost(f.host);
      const tempTarget = {
        id: existing ? existing.id : 0,
        name: f.name.trim() || cleanHost,
        host: cleanHost,
        port: check.targetPort,
        user: f.user.trim() || 'root',
        authType: f.auth,
        keyId: f.auth === 'key' ? f.keyId : '',
        hasSavedPassword: f.auth === 'password' && !f.askPassword && !f.emptyPassword && Boolean(f.keepExistingPassword),
        emptyPassword: f.auth === 'password' && !f.askPassword && Boolean(f.emptyPassword),
        serverKeyAlgo: existing?.serverKeyAlgo || '',
        serverKeyFp: existing?.serverKeyFp || ''
      };
      const ephemPw = f.auth === 'password' && !f.askPassword && !f.emptyPassword ? f.password : '';
      const rememberPassword = f.auth === 'password' && !f.askPassword && !f.emptyPassword && Boolean(f.savePassword);
      const ephemEmpty = f.auth === 'password' && !f.askPassword && Boolean(f.emptyPassword);
      startConnectFlow(idx, {
        host: tempTarget,
        intent: 'test',
        fromForm: true,
        draftHops: f.proxyChain,
        targetFormRef: f,
        ephemeralPassword: ephemPw,
        rememberPassword,
        emptyPasswordConfirmed: ephemEmpty
      });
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
      d.form.lastTestResult = null;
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
      d.form.lastTestResult = null;
      renderSlot(idx);
      break;
    case 'save-host-only':
    case 'save-and-connect': {
      const f = d.form;
      const isSaveOnly = btn.dataset.action === 'save-host-only';
      const check = validateTargetFormAndChain(f, !isSaveOnly);
      if (!check.ok) {
        renderSlot(idx);
        if (check.focusField) {
          document.querySelector(`[data-slot="${idx}"] [data-form-field="${check.focusField}"]`)?.focus();
        }
        return true;
      }

      const existing = f.editingHostId ? getHostById(f.editingHostId) : null;
      const prevSignature = existing
        ? JSON.stringify({
            host: normalizeSshHost(existing.host),
            port: Number(existing.port) || 22,
            user: existing.user,
            authType: existing.authType,
            keyId: existing.keyId || '',
            jumpHostId: existing.jumpHostId ?? null,
            proxyChain: (existing.proxyChain || []).map((hp) => ({
              host: normalizeSshHost(hp.host),
              port: Number(hp.port) || 22,
              user: hp.user,
              authType: hp.authType,
              keyId: hp.keyId || ''
            }))
          })
        : '';

      const cleanTargetHost = normalizeSshHost(f.host);
      const savedHost = existing || {
        id: Math.max(0, ...hosts.map((h) => h.id)) + 1,
        defaultPath: '/srv/oxide-api',
        serverKeyAlgo: 'Ed25519',
        serverKeyFp: deriveDeterministicFp(cleanTargetHost, check.targetPort)
      };
      savedHost.name = f.name.trim() || cleanTargetHost;
      savedHost.host = cleanTargetHost;
      savedHost.port = check.targetPort;
      savedHost.user = f.user.trim() || 'root';
      savedHost.group = f.group || '';
      savedHost.authType = f.auth;
      savedHost.keyId = f.auth === 'key' ? f.keyId : '';
      const rememberPassword = f.auth === 'password' && !f.askPassword && !f.emptyPassword && Boolean(f.savePassword);
      savedHost.hasSavedPassword = rememberPassword
        && (isSaveOnly || f.keepExistingPassword);
      savedHost.emptyPassword = f.auth === 'password' && !f.askPassword && Boolean(f.emptyPassword);

      // Persist self-contained SavedProxyHop[] and migrate away from legacy jumpHostId on save
      const hopEphemeralPasswords = [];
      const hopRememberPasswords = [];
      savedHost.jumpHostId = null;
      savedHost.proxyChain = (f.proxyChain || []).map((hp) => {
        const hpPort = parseSshPort(hp.port).port || 22;
        const cleanHopHost = normalizeSshHost(hp.host);
        const rememberHopPw = hp.auth === 'password' && !hp.askPassword && !hp.emptyPassword && Boolean(hp.savePassword);
        const ephemHopPw = hp.auth === 'password' && !hp.askPassword && !hp.emptyPassword ? (hp.ephemeralPassword || '') : '';
        hopEphemeralPasswords.push(ephemHopPw);
        hopRememberPasswords.push(rememberHopPw);
        const savedHopPw = rememberHopPw && ((isSaveOnly && Boolean(ephemHopPw)) || Boolean(hp.keepExistingPassword));
        if (savedHopPw) hp.keepExistingPassword = true;
        hp.ephemeralPassword = '';
        return {
          hopId: hp.hopId || `hop-${nextHopSeq++}`,
          name: (hp.name || '').trim(),
          host: cleanHopHost,
          port: hpPort,
          user: (hp.user || '').trim() || 'root',
          authType: hp.auth,
          keyId: hp.auth === 'key' ? (hp.keyId || '') : '',
          hasSavedPassword: savedHopPw,
          emptyPassword: hp.auth === 'password' && !hp.askPassword && Boolean(hp.emptyPassword),
          sourceHostId: hp.sourceHostId ?? null,
          serverKeyAlgo: hp.serverKeyAlgo || '',
          serverKeyFp: hp.serverKeyFp || ''
        };
      });

      if (!existing) {
        hosts.unshift(savedHost);
      } else {
        const nextSignature = JSON.stringify({
          host: normalizeSshHost(savedHost.host),
          port: Number(savedHost.port) || 22,
          user: savedHost.user,
          authType: savedHost.authType,
          keyId: savedHost.keyId || '',
          jumpHostId: savedHost.jumpHostId ?? null,
          proxyChain: (savedHost.proxyChain || []).map((hp) => ({
            host: normalizeSshHost(hp.host),
            port: Number(hp.port) || 22,
            user: hp.user,
            authType: hp.authType,
            keyId: hp.keyId || ''
          }))
        });
        if (prevSignature !== nextSignature) {
          connections.forEach((c) => {
            if (c.hostId === savedHost.id) c.configStale = true;
          });
        }
      }

      f.editingHostId = savedHost.id;
      f.legacyJumpError = null;
      f.legacyJumpMode = false;
      const ephemPw = f.auth === 'password' && !f.askPassword && !f.emptyPassword ? f.password : '';
      f.password = '';
      if (isSaveOnly) {
        d.route = 'hosts';
        renderStage();
      } else {
        const ephemEmpty = f.auth === 'password' && !f.askPassword && Boolean(f.emptyPassword);
        startConnectFlow(idx, {
          host: savedHost,
          intent: 'ssh',
          fromForm: true,
          targetFormRef: f,
          forceNewConn: Boolean(existing),
          ephemeralPassword: ephemPw,
          rememberPassword,
          emptyPasswordConfirmed: ephemEmpty,
          hopEphemeralPasswords,
          hopRememberPasswords
        });
      }
      break;
    }
    default: return false;
  }
  return true;
}

function hostEditorInput(ev, d, idx, slotEl) {
  if (ev.target.matches('[data-uri-input]')) {
    parseSshUriIntoForm(d.form, ev.target.value);
    const pos = ev.target.selectionStart;
    renderSlot(idx);
    const input = document.querySelector(`[data-slot="${idx}"] [data-uri-input]`);
    if (input) {
      input.focus();
      input.setSelectionRange(pos, pos);
    }
    return true;
  }
}

function targetFieldsInput(ev, d, idx, slotEl) {
  if (ev.target.dataset.formField) {
    const field = ev.target.dataset.formField;
    d.form[field] = ev.target.value;
    if (field === 'host' || field === 'port' || field === 'user' || field === 'password') {
      d.form.lastTestResult = null;
    }
    if (invalidateSavedPasswordForEditedTarget(d.form)) {
      const caret = ev.target.selectionStart;
      renderSlot(idx);
      const input = document.querySelector(`[data-slot="${idx}"] [data-form-field="${field}"]`);
      input?.focus();
      if (caret != null) input?.setSelectionRange(caret, caret);
      return true;
    }
    if (field === 'password' && d.form.authError) {
      d.form.authError = '';
      const errSlot = slotEl.querySelector('[data-auth-error-slot]');
      if (errSlot) errSlot.textContent = '';
    }
    if (field === 'port' && d.form.portError && ev.target.value.trim()) {
      d.form.portError = '';
      ev.target.setAttribute('aria-invalid', 'false');
      ev.target.closest('.form-row')?.classList.remove('is-invalid');
      const errSlot = slotEl.querySelector('[data-host-error-slot]');
      if (errSlot) errSlot.textContent = d.form.hostError || '';
    }
    if (field === 'host' && d.form.hostError && ev.target.value.trim()) {
      d.form.hostError = '';
      ev.target.setAttribute('aria-invalid', 'false');
      ev.target.closest('.form-row')?.classList.remove('is-invalid');
      const errSlot = slotEl.querySelector('[data-host-error-slot]');
      if (errSlot) errSlot.textContent = d.form.portError || '';
    }
  }
}
