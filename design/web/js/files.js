/* ---------------------------------------------------------
 * Screen 3: Dedicated '文件' Tab (SFTP Locations Hub + Directory Browser)
 * --------------------------------------------------------- */
function renderTransferStrip(sf) {
  if (!sf || !sf.transfer) return '';
  const tr = sf.transfer;
  const progRatio = Math.max(0, Math.min(1, tr.pct / 100)).toFixed(2);
  return `
    <div class="transfer-lens lg-lens-elevated" role="status">
      <div class="transfer-top">
        <strong>${esc(tr.dir)} ${esc(tr.name)}</strong>
        <span class="transfer-meta">
          <span>${tr.interrupted ? `${tr.pct}% · 传输中断` : `${tr.pct}% · ${esc(tr.speed)}`}</span>
          ${tr.interrupted && getConnection(sf.connId)?.state === 'connected' ? `<button type="button" class="text-btn muted" data-restart-sftp-transfer="${esc(sf.sftpId)}">重新开始</button>` : ''}
          <button type="button" class="text-btn muted" data-cancel-sftp-transfer="${esc(sf.sftpId)}">${tr.interrupted ? '移除' : '取消'}</button>
        </span>
      </div>
      <div class="progress-track"><div class="progress-fill" style="--prog:${progRatio}"></div></div>
    </div>
  `;
}

function renderSftpHubView(d) {
  const q = (d.sftpQuery || '').trim().toLowerCase();

  const openSftpItems = sftpSessions.filter((sf) => {
    const h = getHost(sf.hostId);
    return !q || `${h.name} ${h.host} ${sf.path} ${sf.connId}`.toLowerCase().includes(q);
  });

  const openSftpConnIds = new Set(sftpSessions.map((sf) => sf.connId));
  const reusableConns = connections.filter((c) => {
    if (c.state !== 'connected' || openSftpConnIds.has(c.connId)) return false;
    const h = getHost(c.hostId);
    return !q || `${h.name} ${h.host} ${c.connId}`.toLowerCase().includes(q);
  });

  const busyHostIds = new Set([
    ...sftpSessions.map((sf) => sf.hostId),
    ...reusableConns.map((c) => c.hostId)
  ]);
  const idleHosts = hosts.filter((h) => !busyHostIds.has(h.id) && (!q || `${h.name} ${h.host} ${h.user}`.toLowerCase().includes(q)));
  const cached = localStageFiles.filter((f) => !q || `${f.name} ${f.source}`.toLowerCase().includes(q));
  const anyTransferSf = sftpSessions.find((sf) => sf.transfer) || null;

  return `
    <header class="nav-row">
      <span class="page-title-inline">文件</span>
      <div class="nav-actions">
        <button type="button" class="lg-orb-btn" data-action="toggle-sftp-search" aria-label="${d.sftpSearchOpen ? '关闭筛选' : '搜索位置或文件'}">${svg(d.sftpSearchOpen ? 'close' : 'search')}</button>
        <button type="button" class="lg-orb-btn" data-action="quick-sftp-sheet" aria-label="快速 SFTP 连接" title="快速 SFTP 连接">${svg('bolt')}</button>
      </div>
    </header>

    ${d.sftpSearchOpen ? `
      <label class="inline-search">
        ${svg('search')}
        <input type="text" data-sftp-search-input placeholder="筛选主机目录、连接或暂存文件" value="${esc(d.sftpQuery)}" autocomplete="off" spellcheck="false">
      </label>
    ` : ''}

    <div class="scroll-body ${anyTransferSf ? 'with-transfer' : ''}">
      ${openSftpItems.length ? `
        <section class="section-block" aria-label="活动 SFTP 会话">
          <div class="section-eyebrow">
            <span>已打开 SFTP</span>
            <span>${openSftpItems.length}</span>
          </div>
          <div class="active-sessions-group">
            ${openSftpItems.map((sf) => {
              const h = getHost(sf.hostId);
              const conn = getConnection(sf.connId);
              const isDisc = !conn || conn.state !== 'connected';
              const termsCount = conn ? sessions.filter((s) => s.connId === conn.connId).length : 0;
              const badgeCls = isDisc ? 'warn' : (termsCount > 0 ? 'accent' : '');
              const badgeTxt = isDisc ? '连接已断开' : (termsCount > 0 ? '复用连接' : '已连接');
              const subTxt = isDisc
                ? `${sf.path} · ${sf.connId} · 连接已中断`
                : `${sf.path} · ${conn.connId} · ${conn.rtt}`;
              return `
                <div class="host-row">
                  <button type="button" class="host-row-tap" data-enter-sftp="${esc(sf.sftpId)}">
                    <span class="host-glyph ${isDisc ? 'is-warn' : 'is-active'}">${svg(isDisc ? 'alert' : 'folder')}</span>
                    <span class="host-meta">
                      <span class="host-title-line">
                        <strong>${esc(h.name)}</strong>
                        <span class="soft-badge ${badgeCls}">${badgeTxt}</span>
                      </span>
                      <span class="host-sub-line">${esc(subTxt)}</span>
                    </span>
                  </button>
                  <button type="button" class="quiet-close-btn" data-close-sftp="${esc(sf.sftpId)}" title="仅关闭此 SFTP 会话" aria-label="关闭 ${esc(h.name)} SFTP">
                    ${svg('close')}
                  </button>
                </div>
              `;
            }).join('')}
          </div>
        </section>
      ` : ''}

      ${reusableConns.length ? `
        <section class="section-block" aria-label="可复用活动连接">
          <div class="section-eyebrow">
            <span>可复用连接</span>
            <span>${reusableConns.length}</span>
          </div>
          <div class="surface-group">
            ${reusableConns.map((c) => {
              const h = getHost(c.hostId);
              return `
                <div class="host-row">
                  <button type="button" class="host-row-tap" data-reuse-conn-sftp="${esc(c.connId)}">
                    <span class="host-glyph is-active">${svg('folder')}</span>
                    <span class="host-meta">
                      <span class="host-title-line">
                        <strong>${esc(h.name)}</strong>
                        <span class="soft-badge accent">复用连接</span>
                      </span>
                      <span class="host-sub-line">${esc(h.defaultPath || '/')} · ${esc(c.connId)} · 免重复认证</span>
                    </span>
                    <span class="row-chevron">${svg('chevron')}</span>
                  </button>
                </div>
              `;
            }).join('')}
          </div>
        </section>
      ` : ''}

      <section class="section-block" aria-label="开启 SFTP">
        <div class="section-eyebrow">
          <span>主机列表</span>
          <span>${idleHosts.length}</span>
        </div>
        ${idleHosts.length ? `
          <div class="surface-group">
            ${idleHosts.map((h) => {
              const trustState = getHostTrustState(h);
              const routeCheck = resolveHostJumpChain(h);
              const isWarn = trustState === 'mismatch' || !routeCheck.ok;
              const routeBadge = formatHostRouteBadge(h);
              const subParts = [
                `${h.user}@${formatSshEndpoint(h.host, h.port, true)}`,
                formatHostAuthLabel(h),
                routeBadge
              ].filter(Boolean);
              return `
                <div class="host-row">
                  <button type="button" class="host-row-tap" data-open-sftp-host="${h.id}">
                    <span class="host-glyph ${isWarn ? 'is-warn' : ''}">${svg(isWarn ? 'alert' : 'folder')}</span>
                    <span class="host-meta">
                      <span class="host-title-line">
                        <strong>${esc(h.name)}</strong>
                        ${trustState === 'untrusted' ? `<span class="soft-badge accent">新主机</span>` : ''}
                        ${trustState === 'mismatch' ? `<span class="soft-badge warn">密钥变更</span>` : ''}
                        ${!routeCheck.ok ? `<span class="soft-badge warn">跳板失效</span>` : ''}
                      </span>
                      <span class="host-sub-line">${esc(subParts.join(' · '))}</span>
                    </span>
                    <span class="row-chevron">${svg('chevron')}</span>
                  </button>
                </div>
              `;
            }).join('')}
          </div>
        ` : `
          <div class="surface-group empty-state-box">
            所有主机均已有连接
          </div>
        `}
      </section>

      ${cached.length ? `
        <section class="section-block" aria-label="本地暂存">
          <div class="section-eyebrow">
            <span>本地暂存</span>
            <span>${cached.length}</span>
          </div>
          <div class="surface-group">
            ${cached.map((f) => `
              <div class="file-item">
                <button type="button" class="file-main-tap" data-stage-preview="${esc(f.name)}">
                  <span class="file-icon is-file">${svg('file')}</span>
                  <span class="file-info">
                    <strong>${esc(f.name)}</strong>
                    <small>${esc(f.source)} · ${esc(f.time)}</small>
                  </span>
                </button>
                <span class="file-size-col">${esc(f.size)}</span>
                <button type="button" class="row-trailing-btn" data-share-local="${esc(f.name)}" title="导出或分享" aria-label="分享 ${esc(f.name)}">
                  ${svg('share')}
                </button>
              </div>
            `).join('')}
          </div>
        </section>
      ` : ''}
    </div>

    ${renderTransferStrip(anyTransferSf)}
    ${renderBottomDock(d)}
  `;
}

function renderSftpBrowserView(d) {
  const curSf = getSftpSession(d.activeSftpId);
  if (!curSf) {
    d.sftpView = 'hub';
    return renderSftpHubView(d);
  }
  const host = getHost(curSf.hostId);
  const conn = getConnection(curSf.connId);
  const isDisconnected = !conn || conn.state !== 'connected';
  const termsOnConn = conn ? sessions.filter((s) => s.connId === conn.connId).length : 0;

  const currentPath = FILE_TREE[curSf.path] ? curSf.path : (FILE_TREE[d.sftpPath] ? d.sftpPath : (host.defaultPath || '/srv/oxide-api'));
  curSf.path = currentPath;
  d.sftpPath = currentPath;
  const rootBase = currentPath.startsWith('/var/log/nginx')
    ? '/var/log/nginx'
    : currentPath.startsWith('/home/ubuntu')
      ? '/home/ubuntu'
      : '/srv/oxide-api';

  const rawEntries = FILE_TREE[currentPath] || FILE_TREE['/srv/oxide-api'];
  const entries = rawEntries.filter((e) => d.showDotfiles || !e.hidden);
  const segments = currentPath.split('/').filter(Boolean);

  const badgeCls = isDisconnected ? 'warn' : (termsOnConn > 0 ? 'accent' : 'muted');
  const badgeText = isDisconnected
    ? '连接已断开'
    : (termsOnConn > 0 ? `复用连接 · ${conn.connId}` : `已连接 · ${conn.connId}`);

  return `
    <header class="nav-row">
      <button type="button" class="text-btn muted nav-back-btn" data-action="sftp-back-hub">
        ${svg('back')}<span>位置</span>
      </button>

      <button type="button" class="sftp-mount-pill" data-action="toggle-sftp-pop" aria-expanded="${d.popover === 'sftp-hosts'}">
        <span class="status-dot ${isDisconnected ? 'warn' : ''}"></span>
        <strong>${esc(host.name)}</strong>
        ${svg('down')}
      </button>

      <div class="nav-actions">
        <button type="button" class="dotfile-pill ${d.showDotfiles ? 'active' : ''}" data-action="toggle-dotfiles" aria-label="切换显示隐藏文件" title="显示隐藏文件">.*</button>
        <button type="button" class="lg-orb-btn" data-action="toggle-sftp-more-pop" aria-label="SFTP 连接操作" title="连接与会话操作">${svg('more')}</button>
      </div>
    </header>

    ${isDisconnected ? `
      <div class="sftp-state-bar" role="status">
        <span>${esc(conn?.disconnectReason ? `${conn.disconnectReason} · 当前为断线前快照` : '连接已断开 · 当前为断线前快照')}</span>
        <div class="inline-btn-pair">
          <button type="button" class="sftp-state-btn" data-reconnect-conn="${esc(curSf.connId)}">重连</button>
          <button type="button" class="sftp-state-btn" data-close-sftp="${esc(curSf.sftpId)}">关闭</button>
        </div>
      </div>
    ` : ''}

    <div class="crumb-bar">
      <div class="crumbs" aria-label="目录路径">
        <button type="button" data-sftp-cd="${esc(rootBase)}" ${isDisconnected ? 'disabled' : ''}>/</button>
        ${segments.map((seg, idx) => {
          const candidate = '/' + segments.slice(0, idx + 1).join('/');
          const target = FILE_TREE[candidate] ? candidate : rootBase;
          return `<span>/</span><button type="button" data-sftp-cd="${esc(target)}" ${isDisconnected ? 'disabled' : ''}>${esc(seg)}</button>`;
        }).join('')}
      </div>
      <span class="soft-badge ${badgeCls}">${esc(badgeText)}</span>
    </div>

    <div class="scroll-body ${curSf.transfer ? 'with-transfer' : ''}">
      <div class="surface-group">
        ${entries.map((item) => `
          <div class="file-item">
            <button type="button" class="file-main-tap" data-file-tap="${esc(item.name)}" data-file-type="${item.type}" ${isDisconnected ? 'disabled' : ''}>
              <span class="file-icon ${item.type === 'file' ? 'is-file' : ''}">
                ${svg(item.type === 'file' ? 'file' : 'folder')}
              </span>
              <span class="file-info">
                <strong>${esc(item.name)}</strong>
                <small>${esc(item.perm)} · ${esc(item.meta)}</small>
              </span>
            </button>
            ${item.size ? `<span class="file-size-col">${esc(item.size)}</span>` : ''}
            ${item.type === 'file' ? `
              <button type="button" class="row-trailing-btn" data-download-file="${esc(item.name)}" ${isDisconnected ? 'disabled' : ''} aria-label="下载 ${esc(item.name)}" title="下载到本地暂存">
                ${svg('download')}
              </button>
            ` : `<span class="row-chevron">${svg('chevron')}</span>`}
          </div>
        `).join('')}
      </div>
    </div>

    ${d.popover === 'sftp-hosts' ? `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <div class="top-popover lg-lens-elevated" role="dialog" aria-label="切换 SFTP 会话">
        ${sftpSessions.map((sf) => {
          const h = getHost(sf.hostId);
          const c = getConnection(sf.connId);
          const disc = !c || c.state !== 'connected';
          const shared = c ? sessions.some((s) => s.connId === c.connId) : false;
          return `
            <div class="pop-session-item ${sf.sftpId === curSf.sftpId ? 'current' : ''}">
              <span class="status-dot ${disc ? 'warn' : ''}"></span>
              <button type="button" class="pop-session-tap" data-enter-sftp="${esc(sf.sftpId)}">
                <strong>${esc(h.name)}</strong>
                <small>${esc(sf.path)} · ${esc(sf.connId)} · ${disc ? '已断开' : (shared ? '复用连接' : '已连接')}</small>
              </button>
              <button type="button" class="quiet-close-btn" data-close-sftp="${esc(sf.sftpId)}" aria-label="关闭 ${esc(h.name)} SFTP" title="仅关闭此 SFTP">${svg('close')}</button>
            </div>
          `;
        }).join('')}
        <div class="pop-actions-row">
          <button type="button" data-action="new-conn-sftp">${svg('bolt')}新建独立连接</button>
          <button type="button" data-action="sftp-back-hub">${svg('folder')}全部位置</button>
        </div>
      </div>
    ` : ''}

    ${d.popover === 'sftp-more' ? `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <div class="top-popover lg-lens-elevated" role="menu" aria-label="SFTP 连接操作">
        <div class="pop-actions-row first">
          <button type="button" data-action="sim-sftp-disconnect">模拟闪断</button>
          <button type="button" data-action="open-sftp-tunnels">${svg('tunnel')}端口隧道${(() => { const n = curSf.connId ? getConnConsumers(curSf.connId).tunnels.length : 0; return n ? ` (${n})` : ''; })()}</button>
        </div>
        ${conn?.viaChain?.length ? `
          <div class="pop-actions-row">
            <button type="button" data-action="sim-sftp-jump-disconnect">模拟跳板闪断 (${esc(conn.viaChain[0].name)})</button>
          </div>
        ` : ''}
        <div class="pop-actions-row">
          <button type="button" data-close-sftp="${esc(curSf.sftpId)}">关闭此 SFTP</button>
        </div>
        <div class="pop-actions-row">
          <button type="button" class="danger" data-confirm-disconnect-conn="${esc(curSf.connId)}">断开整条连接 (${esc(curSf.connId)})</button>
        </div>
      </div>
    ` : ''}

    ${renderTransferStrip(curSf)}
    ${renderBottomDock(d)}
  `;
}

function renderFilesScreen(d) {
  return d.sftpView === 'browser' ? renderSftpBrowserView(d) : renderSftpHubView(d);
}

function renderFilesSheet(d, sh) {
  if (sh.type === 'filepreview') {
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="dialog" aria-label="文件预览">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong class="mono-inline">${esc(sh.name)}</strong>
          <span class="soft-badge">${esc(sh.size)}</span>
        </div>
        <div class="fp-box preview-scroll">${esc(sh.content)}</div>
        <div class="sheet-btn-row">
          <button type="button" class="btn-secondary" data-action="close-overlay">关闭</button>
          ${sh.isLocal
            ? `<button type="button" class="btn-cta" data-share-local="${esc(sh.name)}">${svg('share')}<span>导出分享</span></button>`
            : `<button type="button" class="btn-cta" data-download-file="${esc(sh.name)}">${svg('download')}<span>下载到暂存</span></button>`
          }
        </div>
      </section>
    `;
  }

  if (sh.type === 'overwrite') {
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="dialog" aria-label="同名文件处理">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong>同名文件</strong>
          <span class="soft-badge warn">compose.yaml</span>
        </div>
        <div class="sheet-body-note">
          目标目录已存在 <strong class="ink-primary mono-inline">compose.yaml (1.8 KB)</strong>：
        </div>
        <div class="sheet-btn-row">
          <button type="button" class="btn-secondary" data-action="close-overlay">取消</button>
          <button type="button" class="btn-secondary" data-upload-mode="keep">保留两者</button>
          <button type="button" class="btn-cta" data-upload-mode="overwrite">覆盖</button>
        </div>
      </section>
    `;
  }
}

function filesClick(btn, d, idx, slotEl) {
  if (btn.dataset.restartSftpTransfer) {
    const sf = sftpSessions.find((item) => item.sftpId === btn.dataset.restartSftpTransfer);
    if (sf?.transfer?.interrupted && getConnection(sf.connId)?.state === 'connected') {
      sf.transfer = { ...sf.transfer, pct: 0, speed: '等待传输', interrupted: false };
      renderStage();
    }
    return true;
  }

  if (btn.dataset.cancelSftpTransfer) {
    const sf = getSftpSession(btn.dataset.cancelSftpTransfer);
    if (sf) {
      sf.transfer = null;
      renderStage();
    }
    return true;
  }
}

function filesPreviewClick(btn, d, idx, slotEl) {
  if (btn.dataset.stagePreview) {
    const item = localStageFiles.find((f) => f.name === btn.dataset.stagePreview);
    if (item) {
      d.sheet = { type: 'filepreview', name: item.name, size: item.size, content: item.content, isLocal: true };
      renderSlot(idx);
    }
    return true;
  }

  if (btn.dataset.shareLocal) {
    const fname = btn.dataset.shareLocal;
    d.sheet = null;
    renderSlot(idx);
    showToast(idx, `系统分享面板已调起 · ${fname}`);
    return true;
  }
}

function fileBrowserClick(btn, d, idx, slotEl) {
  if (btn.dataset.sftpCd) {
    const curSf = getSftpSession(d.activeSftpId);
    const curConn = curSf ? getConnection(curSf.connId) : null;
    if (curSf && curConn && curConn.state === 'connected' && FILE_TREE[btn.dataset.sftpCd]) {
      curSf.path = btn.dataset.sftpCd;
      d.sftpPath = btn.dataset.sftpCd;
      renderSlot(idx);
    }
    return true;
  }

  if (btn.dataset.fileTap) {
    const curSf = getSftpSession(d.activeSftpId);
    const curConn = curSf ? getConnection(curSf.connId) : null;
    if (!curSf || !curConn || curConn.state !== 'connected') return;
    const type = btn.dataset.fileType;
    const name = btn.dataset.fileTap;
    const entries = FILE_TREE[curSf.path] || [];
    const found = entries.find((f) => f.name === name);
    if (type === 'up' && found?.meta && FILE_TREE[found.meta]) {
      curSf.path = found.meta;
      d.sftpPath = found.meta;
    } else if (type === 'dir') {
      const nextPath = `${curSf.path}/${name}`;
      if (FILE_TREE[nextPath]) {
        curSf.path = nextPath;
        d.sftpPath = nextPath;
      }
    } else if (found && !found.binary) {
      d.sheet = { type: 'filepreview', name: found.name, size: found.size, content: found.content, isLocal: false };
    } else if (found) {
      curSf.transfer = { dir: '↓', name: found.name, pct: 42, speed: '7.1 MB/s', interrupted: false };
    }
    renderSlot(idx);
    return true;
  }

  if (btn.dataset.downloadFile) {
    const curSf = getSftpSession(d.activeSftpId);
    const curConn = curSf ? getConnection(curSf.connId) : null;
    if (!curSf || !curConn || curConn.state !== 'connected') return;
    const fname = btn.dataset.downloadFile;
    const host = getHost(curSf.hostId);
    const entries = FILE_TREE[curSf.path] || [];
    const found = entries.find((f) => f.name === fname);
    if (found && !localStageFiles.some((x) => x.name === fname)) {
      localStageFiles.unshift({
        name: fname,
        source: host.name,
        size: found.size || '2.0 KB',
        time: '刚刚',
        content: found.content || '[二进制归档文件]'
      });
    }
    d.sheet = null;
    curSf.transfer = { dir: '↓', name: fname, pct: 74, speed: '5.9 MB/s', interrupted: false };
    renderStage();
    return true;
  }

  if (btn.dataset.uploadMode) {
    const curSf = getSftpSession(d.activeSftpId);
    const curConn = curSf ? getConnection(curSf.connId) : null;
    d.sheet = null;
    if (curSf && curConn && curConn.state === 'connected') {
      const mode = btn.dataset.uploadMode;
      curSf.transfer = {
        dir: '↑',
        name: mode === 'keep' ? 'compose.yaml.new' : 'compose.yaml',
        pct: 86,
        speed: '3.2 MB/s',
        interrupted: false
      };
    }
    renderSlot(idx);
    return true;
  }
}

function filesAction(btn, d, idx, slotEl) {
  switch (btn.dataset.action) {
    case 'toggle-sftp-search':
      d.sftpSearchOpen = !d.sftpSearchOpen;
      if (!d.sftpSearchOpen) d.sftpQuery = '';
      renderSlot(idx);
      if (d.sftpSearchOpen) document.querySelector(`[data-slot="${idx}"] [data-sftp-search-input]`)?.focus();
      break;
    case 'sftp-back-hub':
      d.sftpView = 'hub';
      d.popover = null;
      renderSlot(idx);
      break;
    case 'toggle-sftp-pop':
      d.popover = d.popover === 'sftp-hosts' ? null : 'sftp-hosts';
      renderSlot(idx);
      break;
    case 'toggle-sftp-more-pop':
      d.popover = d.popover === 'sftp-more' ? null : 'sftp-more';
      renderSlot(idx);
      break;
    case 'sim-sftp-disconnect': {
      const curSf = getSftpSession(d.activeSftpId);
      if (curSf) markConnectionDisconnected(curSf.connId);
      d.popover = null;
      renderStage();
      break;
    }
    case 'sim-sftp-jump-disconnect': {
      const curSf = getSftpSession(d.activeSftpId);
      const conn = curSf ? getConnection(curSf.connId) : null;
      if (conn) {
        const hopName = conn.viaChain?.[0]?.name || '跳板机';
        markConnectionDisconnected(conn.connId, `跳板机 ${hopName} 连接已中断`);
      }
      d.popover = null;
      renderStage();
      break;
    }
    case 'new-conn-sftp': {
      const curSf = getSftpSession(d.activeSftpId);
      d.popover = null;
      startConnectFlow(idx, {
        host: getHost(curSf ? curSf.hostId : d.hostId),
        intent: 'sftp',
        forceNewConn: true
      });
      break;
    }
    case 'toggle-dotfiles':
      d.showDotfiles = !d.showDotfiles;
      renderSlot(idx);
      break;
    case 'sftp-upload':
      d.sheet = { type: 'overwrite' };
      renderSlot(idx);
      break;
    default: return false;
  }
  return true;
}

function filesInput(ev, d, idx, slotEl) {
  if (ev.target.matches('[data-sftp-search-input]')) {
    d.sftpQuery = ev.target.value;
    const pos = ev.target.selectionStart;
    renderSlot(idx);
    const input = document.querySelector(`[data-slot="${idx}"] [data-sftp-search-input]`);
    if (input) {
      input.focus();
      input.setSelectionRange(pos, pos);
    }
    return true;
  }
}
