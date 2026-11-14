function createHostGroup(rawName) {
  const name = String(rawName || '').trim();
  if (!name) return { ok: false, error: '请输入分组名称' };
  if (name === '全部' || name === '未分组') return { ok: false, error: '「全部」与「未分组」为系统保留项' };
  if (hostGroups.includes(name)) return { ok: false, error: `分组「${name}」已存在` };
  hostGroups.push(name);
  return { ok: true, name };
}

function renameHostGroup(idx, rawName) {
  const oldName = hostGroups[idx];
  if (oldName === undefined) return { ok: false, error: '分组不存在' };
  const name = String(rawName || '').trim();
  if (!name) return { ok: false, error: '分组名称不能为空' };
  if (name === '全部' || name === '未分组') return { ok: false, error: '「全部」与「未分组」为系统保留项' };
  if (name !== oldName && hostGroups.includes(name)) return { ok: false, error: `分组「${name}」已存在` };
  hostGroups[idx] = name;
  hosts.forEach((h) => {
    if (h.group === oldName) h.group = name;
  });
  devices.forEach((dev) => {
    if (dev.filter === oldName) dev.filter = name;
    if (dev.form.group === oldName) dev.form.group = name;
  });
  return { ok: true, name };
}

function deleteHostGroup(idx) {
  const oldName = hostGroups[idx];
  if (oldName === undefined) return;
  hostGroups.splice(idx, 1);
  hosts.forEach((h) => {
    if (h.group === oldName) h.group = '';
  });
  devices.forEach((dev) => {
    if (dev.filter === oldName) dev.filter = '全部';
    if (dev.form.group === oldName) dev.form.group = '';
    dev.editingGroupIdx = null;
  });
}

function moveHostGroup(idx, delta) {
  const target = idx + delta;
  if (target < 0 || target >= hostGroups.length) return;
  const tmp = hostGroups[idx];
  hostGroups[idx] = hostGroups[target];
  hostGroups[target] = tmp;
}

/* ---------------------------------------------------------
 * Screen 1: Hosts, Live Terminal Sessions & User-Managed Groups
 * --------------------------------------------------------- */
function renderHostsScreen(d) {
  const hasUngrouped = hosts.some((h) => !h.group);
  if (d.filter === '__ungrouped__' && !hasUngrouped) d.filter = '全部';
  if (d.filter !== '全部' && d.filter !== '__ungrouped__' && !hostGroups.includes(d.filter)) {
    d.filter = '全部';
  }

  const filterItems = [
    ['全部', '全部'],
    ...hostGroups.map((g) => [g, g]),
    ...(hasUngrouped ? [['__ungrouped__', '未分组']] : [])
  ];

  const q = d.query.trim().toLowerCase();
  const visible = hosts.filter((h) => {
    const matchGroup = d.filter === '全部'
      ? true
      : d.filter === '__ungrouped__'
        ? !h.group
        : h.group === d.filter;
    const authLabel = formatHostAuthLabel(h);
    const matchQuery = !q || `${h.name} ${h.host} ${h.user} ${h.group || '未分组'} ${authLabel}`.toLowerCase().includes(q);
    return matchGroup && matchQuery;
  });
  const filterTitle = d.filter === '__ungrouped__' ? '未分组' : d.filter;
  const showHostEyebrow = d.filter !== '全部' || Boolean(q);

  return `
    <header class="nav-row">
      <div class="filter-capsule" role="tablist" aria-label="主机分组">
        ${filterItems.map(([val, label]) => `<button type="button" role="tab" aria-selected="${d.filter === val}" class="${d.filter === val ? 'active' : ''}" data-filter="${esc(val)}">${esc(label)}</button>`).join('')}
        <button type="button" class="group-edit-chip" data-action="open-group-manager" aria-label="管理主机分组" title="自定义与管理分组">
          ${svg('edit')}<span>${hostGroups.length ? '分组' : '新建分组'}</span>
        </button>
      </div>
      <div class="nav-actions">
        <button type="button" class="lg-orb-btn" data-action="toggle-search" aria-label="${d.searchOpen ? '关闭搜索' : '搜索主机'}">${svg(d.searchOpen ? 'close' : 'search')}</button>
        <button type="button" class="lg-orb-btn" data-action="quick-ssh-sheet" aria-label="快速 SSH 连接" title="快速直连终端">${svg('bolt')}</button>
      </div>
    </header>

    ${d.searchOpen ? `
      <label class="inline-search">
        ${svg('search')}
        <input type="text" data-search-input placeholder="主机、IP、用户、分组或密钥" value="${esc(d.query)}" autocomplete="off" spellcheck="false">
      </label>
    ` : ''}

    <div class="scroll-body">
      ${sessions.length ? `
        <section class="section-block" aria-label="活动终端">
          <div class="section-eyebrow">
            <span>活动终端</span>
            <span>${sessions.length}</span>
          </div>
          <div class="active-sessions-group">
            ${sessions.map((s) => {
              const st = getSessionConnState(s);
              const rtt = getSessionRtt(s);
              return `
                <div class="live-row">
                  <button type="button" class="live-row-main" data-enter-session="${s.sid}">
                    <span class="status-dot ${st !== 'connected' ? 'warn' : ''}"></span>
                    <span class="live-name">${esc(s.label)}</span>
                    <span class="live-cmd">${esc(st === 'disconnected' ? '连接已中断 · 画面保留' : s.sub)}</span>
                    <span class="live-rtt">${esc(st === 'connected' ? rtt : '重连')}</span>
                  </button>
                  <button type="button" class="quiet-close-btn" data-close-session="${s.sid}" aria-label="关闭终端 ${esc(s.label)}" title="关闭此终端会话">
                    ${svg('close')}
                  </button>
                </div>
              `;
            }).join('')}
          </div>
        </section>
      ` : ''}

      ${tunnelInstances.length ? `
        <section class="section-block" aria-label="活动隧道">
          <div class="section-eyebrow">
            <span>活动隧道</span>
            <span>${tunnelInstances.length}</span>
          </div>
          <div class="active-sessions-group">
            ${tunnelInstances.map((ti) => {
              const rule = tunnelRules.find((r) => r.id === ti.ruleId);
              if (!rule) return '';
              const conn = getConnection(ti.connId);
              const h = conn ? getHost(conn.hostId) : getHost(rule.hostId);
              const dotCls = ti.state === 'running' ? (ti.warning ? 'warn' : '') : ti.state === 'failed' ? 'danger' : 'warn';
              const stateTxt = ti.state === 'running' ? (ti.warning ? '目标不可达' : '运行中') : ti.state === 'starting' ? '启动中' : ti.state === 'disconnected' ? '已断开' : '失败';
              const typeCode = rule.type === 'local' ? 'L' : rule.type === 'remote' ? 'R' : 'D';
              return `
                <div class="live-row">
                  <button type="button" class="live-row-main" data-open-conn-tunnels="${esc(ti.connId)}" data-open-host-tunnels="${rule.hostId}">
                    <span class="status-dot ${dotCls}"></span>
                    <span class="live-name">${esc(rule.name || formatTunnelEndpoint(rule.bindHost, rule.bindPort))}</span>
                    <span class="live-cmd">${esc(`${typeCode} ${formatTunnelEndpoint(rule.bindHost, rule.bindPort)} · ${h.name}`)}</span>
                    <span class="live-rtt">${esc(stateTxt)}</span>
                  </button>
                  <button type="button" class="quiet-close-btn" data-stop-tunnel-inst="${esc(ti.instId)}" aria-label="停止隧道" title="停止此隧道">
                    ${svg('close')}
                  </button>
                </div>
              `;
            }).join('')}
          </div>
        </section>
      ` : ''}

      <section class="section-block" aria-label="主机列表">
        ${showHostEyebrow ? `
          <div class="section-eyebrow">
            <span>${esc(q ? '筛选结果' : filterTitle)}</span>
            <span>${visible.length}</span>
          </div>
        ` : ''}
        ${visible.length ? `
          <div class="surface-group">
            ${visible.map((h) => {
              const hostConns = connections.filter((c) => c.hostId === h.id && c.state === 'connected');
              const isOnline = hostConns.length > 0;
              const trustState = getHostTrustState(h);
              const routeCheck = resolveHostJumpChain(h);
              const isWarn = trustState === 'mismatch' || !routeCheck.ok;
              const routeBadge = formatHostRouteBadge(h);
              const metaParts = [
                `${h.user}@${formatSshEndpoint(h.host, h.port, true)}`,
                d.filter === '全部' ? (h.group || '未分组') : null,
                formatHostAuthLabel(h),
                routeBadge
              ].filter(Boolean);
              return `
                <div class="host-row">
                  <button type="button" class="host-row-tap" data-connect-host="${h.id}">
                    <span class="host-glyph ${isOnline ? 'is-active' : isWarn ? 'is-warn' : ''}">
                      ${svg(isWarn ? 'alert' : isOnline ? 'terminal' : 'server')}
                    </span>
                    <span class="host-meta">
                      <span class="host-title-line">
                        <strong>${esc(h.name)}</strong>
                        ${hostConns.length > 1 ? `<span class="soft-badge">×${hostConns.length} 连接</span>` : ''}
                        ${trustState === 'untrusted' ? `<span class="soft-badge accent">新主机</span>` : ''}
                        ${trustState === 'mismatch' ? `<span class="soft-badge warn">密钥变更</span>` : ''}
                        ${!routeCheck.ok ? `<span class="soft-badge warn">跳板失效</span>` : ''}
                      </span>
                      <span class="host-sub-line">${esc(metaParts.join(' · '))}</span>
                    </span>
                    ${isOnline ? `<span class="live-rtt">${esc(hostConns[0].rtt)}</span>` : ''}
                  </button>
                  <button type="button" class="row-trailing-btn" data-host-menu="${h.id}" aria-label="管理 ${esc(h.name)}" title="编辑、调组或连接">
                    ${svg('more')}
                  </button>
                </div>
              `;
            }).join('')}
          </div>
        ` : `
          <div class="surface-group empty-state-box">
            无匹配主机
          </div>
        `}
      </section>
    </div>

    ${renderBottomDock(d)}
  `;
}

function renderGroupsManagerScreen(d) {
  const backLabelMap = { hosts: '主机', form: '新建连接', settings: '设置' };
  const backLabel = backLabelMap[d.groupReturnRoute] || '主机';
  const ungroupedCount = hosts.filter((h) => !h.group).length;

  return `
    <header class="nav-row">
      <button type="button" class="text-btn muted nav-back-btn" data-action="close-group-manager">
        ${svg('back')}<span>${backLabel}</span>
      </button>
      <strong class="page-title-sub">主机分组</strong>
      <span class="soft-badge muted">${hostGroups.length} 组</span>
    </header>

    <div class="scroll-body">
      <div class="group-add-bar">
        <input type="text" data-new-group-input value="${esc(d.groupDraft || '')}" placeholder="输入新分组名称（如 香港边缘 / GPU）" autocomplete="off" spellcheck="false">
        <button type="button" class="group-add-btn" data-action="add-host-group">${svg('plus')}<span>添加</span></button>
      </div>
      <div class="form-helper-slot" data-group-error-slot role="alert">${esc(d.groupError || '')}</div>

      <section class="section-block" aria-label="自定义分组列表">
        <div class="section-eyebrow">
          <span>自定义分组</span>
          <span>点击名称可重命名 · 支持排序</span>
        </div>

        ${hostGroups.length ? `
          <div class="surface-group">
            ${hostGroups.map((g, gIdx) => {
              const count = hosts.filter((h) => h.group === g).length;
              const isEditing = d.editingGroupIdx === gIdx;
              return `
                <div class="group-manage-row">
                  ${isEditing ? `
                    <div class="group-rename-row">
                      <input type="text" class="group-rename-input" data-rename-group-input value="${esc(d.editingGroupValue)}" aria-label="重命名分组" autocomplete="off">
                      <button type="button" class="group-save-btn" data-group-save="${gIdx}">保存</button>
                      <button type="button" class="text-btn muted" data-action="cancel-group-edit">取消</button>
                    </div>
                  ` : `
                    <button type="button" class="group-row-main" data-group-edit="${gIdx}" title="点击重命名分组">
                      <strong>${esc(g)}</strong>
                      <span class="soft-badge muted">${count} 台主机</span>
                    </button>
                    <div class="group-row-actions">
                      <button type="button" class="group-icon-btn" data-group-move="-1" data-group-idx="${gIdx}" ${gIdx === 0 ? 'disabled' : ''} aria-label="上移 ${esc(g)}" title="上移">${svg('up')}</button>
                      <button type="button" class="group-icon-btn" data-group-move="1" data-group-idx="${gIdx}" ${gIdx === hostGroups.length - 1 ? 'disabled' : ''} aria-label="下移 ${esc(g)}" title="下移">${svg('down')}</button>
                      <button type="button" class="group-icon-btn" data-group-edit="${gIdx}" aria-label="重命名 ${esc(g)}" title="重命名">${svg('edit')}</button>
                      <button type="button" class="group-icon-btn danger" data-group-delete="${gIdx}" aria-label="删除分组 ${esc(g)}" title="删除分组">${svg('trash')}</button>
                    </div>
                  `}
                </div>
              `;
            }).join('')}
          </div>
        ` : `
          <div class="surface-group empty-state-box">
            暂无自定义分组，在上方输入名称即可创建
          </div>
        `}
      </section>

      <section class="section-block" aria-label="默认未分组">
        <div class="surface-group">
          <div class="form-row">
            <span class="form-label">未分组</span>
            <span class="soft-badge muted">${ungroupedCount} 台主机</span>
          </div>
        </div>
        <div class="quiet-section-label">删除分组不会移除主机，原分组下的主机将自动归入「未分组」。</div>
      </section>
    </div>

    ${renderBottomDock(d)}
  `;
}

function renderHostsSheet(d, sh) {
  if (sh.type === 'hostmenu') {
    const h = hosts.find((x) => x.id === sh.hostId);
    if (!h) return '';
    return `
      <div class="overlay-scrim" data-action="close-overlay"></div>
      <section class="bottom-sheet lg-lens-elevated" role="dialog" aria-label="主机分组与快捷管理">
        <div class="sheet-grabber"></div>
        <div class="sheet-title-bar">
          <strong>${esc(h.name)}</strong>
          <span class="soft-badge mono-inline">${esc(formatHostAuthLabel(h))}</span>
        </div>
        <div class="sheet-body-note">所属分组（点击立即移动，或新建分组）：</div>
        <div class="group-chip-list" role="radiogroup" aria-label="移动至分组">
          <button type="button" class="group-chip ${!h.group ? 'active' : ''}" data-assign-host-group="" data-target-host="${h.id}">未分组</button>
          ${hostGroups.map((g) => `<button type="button" class="group-chip ${h.group === g ? 'active' : ''}" data-assign-host-group="${esc(g)}" data-target-host="${h.id}">${esc(g)}</button>`).join('')}
          <button type="button" class="group-chip dashed" data-action="toggle-sheet-new-group">${svg('plus')}<span>新建</span></button>
        </div>
        ${sh.creatingGroup ? `
          <div class="group-inline-create">
            <input type="text" data-sheet-new-group-input value="${esc(sh.newGroupName || '')}" placeholder="输入新分组名称" autocomplete="off">
            <button type="button" class="group-save-btn" data-action="confirm-sheet-new-group">创建并移入</button>
          </div>
          ${sh.groupError ? `<div class="ink-danger">${esc(sh.groupError)}</div>` : ''}
        ` : ''}
        <div class="surface-group">
          <button type="button" class="form-row-tap" data-open-host-tunnels="${h.id}">
            <span class="form-label">端口隧道</span>
            <span class="row-value-inline">
              <span class="ink-primary">${(() => {
                const rulesCount = tunnelRules.filter((r) => r.hostId === h.id && !r.ephemeralConnId).length;
                const liveCount = tunnelInstances.filter((ti) => {
                  const r = tunnelRules.find((x) => x.id === ti.ruleId);
                  return r && r.hostId === h.id && (ti.state === 'running' || ti.state === 'starting');
                }).length;
                return liveCount ? `${rulesCount} 条规则 · ${liveCount} 运行中` : `${rulesCount} 条规则`;
              })()}</span>
              ${svg('chevron')}
            </span>
          </button>
        </div>
        <div class="sheet-action-grid cols-4">
          <button type="button" class="sheet-action-btn" data-connect-host="${h.id}">${svg('terminal')}<span>终端</span></button>
          <button type="button" class="sheet-action-btn" data-open-sftp-host="${h.id}">${svg('folder')}<span>SFTP</span></button>
          <button type="button" class="sheet-action-btn" data-edit-host="${h.id}">${svg('edit')}<span>编辑</span></button>
          <button type="button" class="sheet-action-btn danger" data-delete-host="${h.id}">${svg('trash')}<span>删除</span></button>
        </div>
      </section>
    `;
  }
}

function hostsClick(btn, d, idx, slotEl) {
  if (btn.dataset.filter) {
    d.filter = btn.dataset.filter;
    renderSlot(idx);
    return true;
  }

  if (btn.dataset.hostMenu) {
    d.sheet = {
      type: 'hostmenu',
      hostId: Number(btn.dataset.hostMenu),
      creatingGroup: false,
      newGroupName: '',
      groupError: ''
    };
    renderSlot(idx);
    return true;
  }

  if (btn.dataset.editHost) {
    const h = getHostById(Number(btn.dataset.editHost));
    if (h) {
      d.sheet = null;
      d.popover = null;
      d.pendingConnect = null;
      d.form = makeFormFromHost(h);
      d.route = 'form';
      renderSlot(idx);
    }
    return true;
  }

  if (btn.dataset.assignHostGroup !== undefined) {
    const target = hosts.find((x) => x.id === Number(btn.dataset.targetHost));
    if (target) {
      target.group = btn.dataset.assignHostGroup;
    }
    if (d.sheet) {
      d.sheet.creatingGroup = false;
      d.sheet.groupError = '';
    }
    renderStage();
    return true;
  }

  if (btn.dataset.deleteHost) {
    const hid = Number(btn.dataset.deleteHost);
    hosts = hosts.filter((x) => x.id !== hid);
    // Do NOT silently clear legacy jumpHostId references: broken legacy jump references must surface explicit errors instead of downgrading to direct!
    connections
      .filter((c) => c.hostId === hid)
      .map((c) => c.connId)
      .forEach((cid) => disconnectWholeConnection(cid));
    devices.forEach((dev) => {
      if (dev.hostId === hid) dev.hostId = hosts[0]?.id || 0;
      if (dev.sheet?.hostId === hid || dev.sheet?.host?.id === hid) {
        dev.sheet = null;
        dev.pendingConnect = null;
      }
    });
    d.sheet = null;
    d.pendingConnect = null;
    renderStage();
    return true;
  }

  if (btn.dataset.selectFormGroup !== undefined) {
    d.form.group = btn.dataset.selectFormGroup;
    d.form.creatingGroup = false;
    d.form.groupError = '';
    renderSlot(idx);
    return true;
  }
}

function hostsGroupsClick(btn, d, idx, slotEl) {
  if (btn.dataset.groupMove !== undefined) {
    moveHostGroup(Number(btn.dataset.groupIdx), Number(btn.dataset.groupMove));
    d.editingGroupIdx = null;
    d.groupError = '';
    renderStage();
    return true;
  }

  if (btn.dataset.groupEdit !== undefined) {
    const gIdx = Number(btn.dataset.groupEdit);
    d.editingGroupIdx = gIdx;
    d.editingGroupValue = hostGroups[gIdx] || '';
    d.groupError = '';
    renderSlot(idx);
    const input = document.querySelector(`[data-slot="${idx}"] [data-rename-group-input]`);
    if (input) {
      input.focus();
      input.select();
    }
    return true;
  }

  if (btn.dataset.groupSave !== undefined) {
    const gIdx = Number(btn.dataset.groupSave);
    const rawVal = document.querySelector(`[data-slot="${idx}"] [data-rename-group-input]`)?.value ?? d.editingGroupValue;
    const res = renameHostGroup(gIdx, rawVal);
    if (!res.ok) {
      d.editingGroupValue = rawVal;
      d.groupError = res.error;
      renderSlot(idx);
      document.querySelector(`[data-slot="${idx}"] [data-rename-group-input]`)?.focus();
      return;
    }
    d.editingGroupIdx = null;
    d.groupError = '';
    renderStage();
    return true;
  }

  if (btn.dataset.groupDelete !== undefined) {
    deleteHostGroup(Number(btn.dataset.groupDelete));
    d.groupError = '';
    renderStage();
    return true;
  }
}

function hostsAction(btn, d, idx, slotEl) {
  switch (btn.dataset.action) {
    case 'toggle-search':
      d.searchOpen = !d.searchOpen;
      if (!d.searchOpen) d.query = '';
      renderSlot(idx);
      if (d.searchOpen) document.querySelector(`[data-slot="${idx}"] [data-search-input]`)?.focus();
      break;
    case 'open-group-manager':
      d.groupReturnRoute = d.route === 'groups' ? (d.groupReturnRoute || 'hosts') : d.route;
      d.route = 'groups';
      d.sheet = null;
      d.popover = null;
      d.editingGroupIdx = null;
      d.groupError = '';
      renderSlot(idx);
      break;
    case 'close-group-manager':
      d.route = d.groupReturnRoute || 'hosts';
      d.editingGroupIdx = null;
      d.groupError = '';
      renderSlot(idx);
      break;
    case 'add-host-group': {
      const rawVal = document.querySelector(`[data-slot="${idx}"] [data-new-group-input]`)?.value ?? d.groupDraft;
      const res = createHostGroup(rawVal);
      if (!res.ok) {
        d.groupDraft = rawVal;
        d.groupError = res.error;
        renderSlot(idx);
        document.querySelector(`[data-slot="${idx}"] [data-new-group-input]`)?.focus();
        break;
      }
      d.groupDraft = '';
      d.groupError = '';
      renderStage();
      break;
    }
    case 'cancel-group-edit':
      d.editingGroupIdx = null;
      d.groupError = '';
      renderSlot(idx);
      break;
    case 'toggle-form-new-group':
      d.form.creatingGroup = !d.form.creatingGroup;
      d.form.groupError = '';
      renderSlot(idx);
      if (d.form.creatingGroup) {
        document.querySelector(`[data-slot="${idx}"] [data-form-new-group-input]`)?.focus();
      }
      break;
    case 'confirm-form-new-group': {
      const rawVal = document.querySelector(`[data-slot="${idx}"] [data-form-new-group-input]`)?.value ?? d.form.newGroupName;
      const res = createHostGroup(rawVal);
      if (!res.ok) {
        d.form.newGroupName = rawVal;
        d.form.groupError = res.error;
        renderSlot(idx);
        document.querySelector(`[data-slot="${idx}"] [data-form-new-group-input]`)?.focus();
        break;
      }
      d.form.group = res.name;
      d.form.newGroupName = '';
      d.form.creatingGroup = false;
      d.form.groupError = '';
      renderStage();
      break;
    }
    case 'toggle-sheet-new-group':
      if (d.sheet) {
        d.sheet.creatingGroup = !d.sheet.creatingGroup;
        d.sheet.groupError = '';
        renderSlot(idx);
        if (d.sheet.creatingGroup) {
          document.querySelector(`[data-slot="${idx}"] [data-sheet-new-group-input]`)?.focus();
        }
      }
      break;
    case 'confirm-sheet-new-group': {
      if (d.sheet?.type === 'hostmenu') {
        const rawVal = document.querySelector(`[data-slot="${idx}"] [data-sheet-new-group-input]`)?.value ?? d.sheet.newGroupName;
        const res = createHostGroup(rawVal);
        if (!res.ok) {
          d.sheet.newGroupName = rawVal;
          d.sheet.groupError = res.error;
          renderSlot(idx);
          document.querySelector(`[data-slot="${idx}"] [data-sheet-new-group-input]`)?.focus();
          break;
        }
        const target = hosts.find((x) => x.id === d.sheet.hostId);
        if (target) target.group = res.name;
        d.sheet.newGroupName = '';
        d.sheet.creatingGroup = false;
        d.sheet.groupError = '';
        renderStage();
      }
      break;
    }
    default: return false;
  }
  return true;
}

function hostsInput(ev, d, idx, slotEl) {
  if (ev.target.matches('[data-search-input]')) {
    d.query = ev.target.value;
    const pos = ev.target.selectionStart;
    renderSlot(idx);
    const input = document.querySelector(`[data-slot="${idx}"] [data-search-input]`);
    if (input) {
      input.focus();
      input.setSelectionRange(pos, pos);
    }
    return true;
  }
}

function groupFieldsInput(ev, d, idx, slotEl) {
  if (ev.target.matches('[data-new-group-input]')) {
    d.groupDraft = ev.target.value;
    if (d.groupError) {
      d.groupError = '';
      const errSlot = slotEl.querySelector('[data-group-error-slot]');
      if (errSlot) errSlot.textContent = '';
    }
    return true;
  }

  if (ev.target.matches('[data-rename-group-input]')) {
    d.editingGroupValue = ev.target.value;
    if (d.groupError) {
      d.groupError = '';
      const errSlot = slotEl.querySelector('[data-group-error-slot]');
      if (errSlot) errSlot.textContent = '';
    }
    return true;
  }

  if (ev.target.matches('[data-form-new-group-input]')) {
    d.form.newGroupName = ev.target.value;
    if (d.form.groupError) d.form.groupError = '';
    return true;
  }

  if (ev.target.matches('[data-sheet-new-group-input]')) {
    if (d.sheet) {
      d.sheet.newGroupName = ev.target.value;
      if (d.sheet.groupError) d.sheet.groupError = '';
    }
    return true;
  }
}
