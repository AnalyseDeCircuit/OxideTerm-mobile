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

/* ---------------------------------------------------------
 * Screen 5 & 6: Keys & Known Hosts, Settings
 * --------------------------------------------------------- */
function countKeyReferences(keyId) {
  let count = 0;
  hosts.forEach((h) => {
    if (h.authType === 'key' && h.keyId === keyId) count += 1;
    if (Array.isArray(h.proxyChain)) {
      h.proxyChain.forEach((hp) => {
        if (hp.authType === 'key' && hp.keyId === keyId) count += 1;
      });
    }
  });
  return count;
}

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
              const refCount = countKeyReferences(k.id);
              return `
                <div class="host-row">
                  <button type="button" class="host-row-tap" data-key-menu="${esc(k.id)}">
                    <span class="host-glyph">${svg('key')}</span>
                    <span class="host-meta">
                      <span class="host-title-line">
                        <strong>${esc(k.name)}</strong>
                        <span class="soft-badge">${esc(k.algo)}</span>
                        ${refCount ? `<span class="soft-badge muted">${refCount} 处引用</span>` : ''}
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
              const matchedHost = hosts.find((h) => normalizeSshHost(h.host) === normalizeSshHost(kh.host) && Number(h.port) === Number(kh.port));
              const isMismatch = matchedHost ? getHostTrustState(matchedHost) === 'mismatch' : false;
              const ep = formatSshEndpoint(kh.host, kh.port, true);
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

function renderKeysSheet(d, sh) {
  if (sh.type === 'knownhostdetail') {
    const kh = knownHosts[sh.khIdx];
    if (!kh) return '';
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="dialog" aria-label="已知主机详情">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong class="mono-inline">${esc(formatSshEndpoint(kh.host, kh.port))}</strong>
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
    const affectedHosts = hosts.filter((h) => (
      (h.authType === 'key' && h.keyId === key.id)
      || (Array.isArray(h.proxyChain) && h.proxyChain.some((hp) => hp.authType === 'key' && hp.keyId === key.id))
    ));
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
              <div>以下 ${affectedHosts.length} 项配置（目标主机或跳板节点）引用了该密钥 ID，删除后将失去绑定私钥：</div>
              ${affectedHosts.map((h) => `<div class="impact-item"><strong>${esc(h.name)}</strong><span class="mono-inline">${esc(h.user)}@${esc(formatSshEndpoint(h.host, h.port, true))}</span></div>`).join('')}
            ` : `<div>当前没有主机或跳点引用此密钥。</div>`}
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
}

function keysClick(btn, d, idx, slotEl) {
  if (btn.dataset.knownDetail !== undefined) {
    d.sheet = {
      type: 'knownhostdetail',
      khIdx: Number(btn.dataset.knownDetail),
      copied: ''
    };
    renderSlot(idx);
    return true;
  }

  if (btn.dataset.deleteKnownHost !== undefined) {
    const khIdx = Number(btn.dataset.deleteKnownHost);
    if (khIdx >= 0 && khIdx < knownHosts.length) {
      knownHosts.splice(khIdx, 1);
    }
    d.sheet = null;
    renderStage();
    return true;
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
    return true;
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
    return true;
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
    return true;
  }

  if (btn.dataset.bindMissingKey) {
    const kid = btn.dataset.bindMissingKey;
    if (d.sheet?.type === 'missingkey' && getKeyById(kid)) {
      if (d.pendingConnect) {
        const curStep = d.pendingConnect.steps[d.pendingConnect.currentStepIdx];
        if (curStep) persistStepCredentialBinding(d.pendingConnect, curStep, { keyId: kid });
        advanceConnectPipeline(idx);
      } else {
        d.sheet.host.keyId = kid;
        if (d.sheet.host.id > 0) {
          const saved = getHostById(d.sheet.host.id);
          if (saved) saved.keyId = kid;
        }
        d.sheet = null;
        renderStage();
      }
    }
    return true;
  }
}

function keyTabsClick(btn, d, idx, slotEl) {
  if (btn.dataset.keysTab) {
    d.keysTab = btn.dataset.keysTab;
    renderSlot(idx);
    return true;
  }
}

function keysAction(btn, d, idx, slotEl) {
  switch (btn.dataset.action) {
    case 'open-key-sheet':
    case 'open-key-sheet-from-form':
    case 'open-key-sheet-from-hop': {
      const defSample = IMPORT_KEY_SAMPLES.ed25519;
      d.sheet = {
        type: 'keyadd',
        mode: 'import',
        returnToForm: btn.dataset.action === 'open-key-sheet-from-form',
        returnToHopForm: btn.dataset.action === 'open-key-sheet-from-hop',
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
          return true;
        }
        if (parsed.status === 'encrypted') {
          if (!rawPass) {
            sh.error = '该私钥受口令保护，请输入私钥口令以完成验证';
            renderSlot(idx);
            return true;
          }
          const sample = IMPORT_KEY_SAMPLES[sh.sampleKey];
          const expected = sample?.expectedPass || 'oxide';
          if (rawPass === 'wrong' || (sample?.expectedPass && rawPass !== expected)) {
            sh.error = '私钥口令错误，无法解密该私钥';
            renderSlot(idx);
            return true;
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
        if (sh.returnToHopForm && d.hopForm) {
          d.hopForm.keyId = newKey.id;
          d.hopForm.authError = '';
        } else if (sh.returnToForm) {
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
        if (sh.returnToHopForm && d.hopForm) {
          d.hopForm.keyId = newKey.id;
          d.hopForm.authError = '';
        } else if (sh.returnToForm) {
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
          return true;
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
          if (Array.isArray(h.proxyChain)) {
            h.proxyChain.forEach((hp) => {
              if (hp.authType === 'key' && hp.keyId === kid) hp.keyId = '';
            });
          }
        });
        devices.forEach((dev) => {
          if (dev.form.keyId === kid) dev.form.keyId = '';
          if (Array.isArray(dev.form.proxyChain)) {
            dev.form.proxyChain.forEach((hp) => {
              if (hp.keyId === kid) hp.keyId = '';
            });
          }
          if (dev.hopForm?.keyId === kid) dev.hopForm.keyId = '';
        });
        d.sheet = null;
        renderStage();
      }
      break;
    }
    default: return false;
  }
  return true;
}

function keysInput(ev, d, idx, slotEl) {
  if (ev.target.matches('[data-new-key-name]')) {
    if (d.sheet?.type === 'keyadd') {
      d.sheet.name = ev.target.value;
      d.sheet.error = '';
    }
    return true;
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
    return true;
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
    return true;
  }

  if (ev.target.matches('[data-rename-key-input]')) {
    if (d.sheet?.type === 'keymenu') {
      d.sheet.renameValue = ev.target.value;
      d.sheet.error = '';
    }
    return true;
  }
}
