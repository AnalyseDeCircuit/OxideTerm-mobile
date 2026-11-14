/* ---------------------------------------------------------
 * Multi-Hop Sequential Trust + Auth + Forwarding Pipeline
 * --------------------------------------------------------- */
function isStepUnreachable(node) {
  const h = normalizeSshHost(node.host).toLowerCase();
  const p = Number(node.port) || 22;
  return node.simFailure === 'unreachable'
    || p === 2299
    || /unreachable|offline|timeout|^192\.0\.2\./.test(h);
}

function isStepServerAuthRejected(node) {
  const h = normalizeSshHost(node.host).toLowerCase();
  const u = String(node.user || '').trim().toLowerCase();
  return node.simFailure === 'auth'
    || /badauth|deny-auth|reject-auth/.test(h)
    || u === 'baduser';
}

function isStepForwardDenied(node) {
  const h = normalizeSshHost(node.host).toLowerCase();
  const p = Number(node.port) || 22;
  return node.simFailure === 'forward'
    || p === 2298
    || /nofwd|deny-fwd|no-forward/.test(h);
}

function wipePendingConnectSecrets(pc) {
  if (!pc || !Array.isArray(pc.steps)) return;
  pc.steps.forEach((st) => {
    st.ephemeralPassword = '';
  });
}

function buildChainStepsSummary(pc) {
  return pc.steps.map((st, i) => ({
    stepIndex: i,
    role: st.role,
    hopIndex: st.hopIndex,
    roleLabel: st.role === 'hop' ? `第 ${st.hopIndex + 1} 跳` : '目标主机',
    label: st.label,
    endpoint: `${st.node.user}@${formatSshEndpoint(st.node.host, st.node.port)}`,
    state: i < pc.currentStepIdx ? 'done' : i === pc.currentStepIdx ? (st.status === 'failed' ? 'failed' : 'current') : 'pending',
    failCategory: st.failCategory || '',
    failDetail: st.failDetail || ''
  }));
}

function failConnectPipelineStep(idx, curStep, failKind, failCategory, failTitle, failDetail) {
  const d = devices[idx];
  const pc = d.pendingConnect;
  if (!pc) return;
  curStep.status = 'failed';
  curStep.failKind = failKind;
  curStep.failCategory = failCategory;
  curStep.failDetail = failDetail;
  const summary = buildChainStepsSummary(pc);
  wipePendingConnectSecrets(pc);

  if (pc.fromForm || d.route === 'form' || d.route === 'jump-chain') {
    d.form.lastTestResult = {
      ok: false,
      isTest: pc.intent === 'test',
      failedStepIndex: pc.currentStepIdx,
      failedHopIndex: curStep.hopIndex,
      failKind,
      failCategory,
      failTitle,
      failDetail,
      steps: summary
    };
  }

  const retryOpts = pc.retrySpec ? { ...pc.retrySpec } : null;
  d.pendingConnect = null;
  d.sheet = {
    type: 'chainresult',
    ok: false,
    isTest: pc.intent === 'test',
    hostId: pc.host.id || 0,
    failedStepIndex: pc.currentStepIdx,
    failedHopIndex: curStep.hopIndex,
    failKind,
    failCategory,
    failTitle,
    failDetail,
    steps: summary,
    retryOpts
  };
  renderSlot(idx);
}

function startConnectFlow(idx, opts) {
  const d = devices[idx];
  const host = opts.host;
  const intent = opts.intent || 'ssh';
  const forceNewConn = Boolean(opts.forceNewConn);

  // Explicit connection reuse ONLY for live non-stale target connections (never borrows a jump host's standalone session).
  if (intent !== 'reconnect' && intent !== 'test' && !forceNewConn && host.id > 0) {
    if (intent === 'ssh') {
      const existingTerm = sessions.find((s) => {
        if (s.hostId !== host.id) return false;
        const c = getConnection(s.connId);
        return c && c.state === 'connected' && !c.configStale;
      });
      if (existingTerm) {
        d.activeSid = existingTerm.sid;
        d.hostId = host.id;
        d.route = 'terminal';
        d.popover = null;
        d.sheet = null;
        renderStage();
        return;
      }
      const reusableConn = connections.find((c) => c.hostId === host.id && c.state === 'connected' && !c.configStale);
      if (reusableConn) {
        attachTerminalToConnection(d, reusableConn, host);
        renderStage();
        return;
      }
    } else if (intent === 'sftp') {
      const targetConnId = opts.reuseConnId || null;
      const reusableConn = targetConnId
        ? connections.find((c) => c.connId === targetConnId && c.state === 'connected')
        : connections.find((c) => c.hostId === host.id && c.state === 'connected' && !c.configStale);
      if (reusableConn) {
        attachSftpToConnection(d, reusableConn, host, opts.sftpPath);
        renderStage();
        return;
      }
    }
  }

  let hopItems = [];
  let isLegacyChain = false;
  if (Array.isArray(opts.draftHops)) {
    hopItems = opts.draftHops.map((dh, hIdx) => ({
      hopIndex: hIdx,
      draftRef: dh,
      savedHopIndex: opts.savedHostRef ? hIdx : -1,
      legacyHostId: null,
      ephemeralPassword: dh.ephemeralPassword || '',
      rememberPassword: Boolean(dh.savePassword),
      emptyPasswordConfirmed: Boolean(dh.emptyPassword),
      node: {
        id: 0,
        hopId: dh.hopId,
        name: getHopDisplayName(dh),
        host: normalizeSshHost(dh.host),
        port: Number(dh.port) || 22,
        user: dh.user.trim() || 'root',
        authType: dh.auth,
        keyId: dh.auth === 'key' ? dh.keyId : '',
        hasSavedPassword: Boolean(dh.keepExistingPassword),
        emptyPassword: Boolean(dh.emptyPassword),
        serverKeyAlgo: dh.serverKeyAlgo || '',
        serverKeyFp: dh.serverKeyFp || '',
        simFailure: dh.simFailure || ''
      }
    }));
  } else {
    const resolved = resolveHostJumpChain(host);
    if (!resolved.ok) {
      d.sheet = { type: 'jumperror', host, errorInfo: resolved };
      renderSlot(idx);
      return;
    }
    isLegacyChain = resolved.mode === 'legacy';
    hopItems = resolved.hops.map((hp, hIdx) => ({
      hopIndex: hIdx,
      draftRef: null,
      savedHopIndex: Array.isArray(host.proxyChain) ? hIdx : -1,
      legacyHostId: isLegacyChain ? (hp.sourceHostId || null) : null,
      ephemeralPassword: (opts.hopEphemeralPasswords && opts.hopEphemeralPasswords[hIdx]) || '',
      rememberPassword: Boolean(opts.hopRememberPasswords ? opts.hopRememberPasswords[hIdx] : hp.hasSavedPassword),
      emptyPasswordConfirmed: Boolean(hp.emptyPassword),
      node: {
        id: isLegacyChain && hp.sourceHostId ? hp.sourceHostId : 0,
        hopId: hp.hopId,
        name: getHopDisplayName(hp),
        host: normalizeSshHost(hp.host),
        port: Number(hp.port) || 22,
        user: hp.user || 'root',
        authType: hp.authType || 'key',
        keyId: hp.authType === 'key' ? (hp.keyId || '') : '',
        hasSavedPassword: Boolean(hp.hasSavedPassword),
        emptyPassword: Boolean(hp.emptyPassword),
        serverKeyAlgo: hp.serverKeyAlgo || '',
        serverKeyFp: hp.serverKeyFp || '',
        simFailure: hp.simFailure || ''
      }
    }));
  }

  const steps = [
    ...hopItems.map((item) => ({
      role: 'hop',
      hopIndex: item.hopIndex,
      label: item.node.name,
      node: item.node,
      draftRef: item.draftRef,
      savedHopIndex: item.savedHopIndex,
      legacyHostId: item.legacyHostId,
      canSaveCredential: intent !== 'test' && Boolean(host.id > 0 || item.draftRef || item.legacyHostId),
      ephemeralPassword: item.ephemeralPassword,
      rememberPassword: item.rememberPassword,
      emptyPasswordConfirmed: item.emptyPasswordConfirmed,
      reachChecked: false,
      trustDone: false,
      keyUnlocked: false,
      authDone: false,
      forwardDone: false,
      status: 'pending'
    })),
    {
      role: 'target',
      hopIndex: -1,
      label: host.name || normalizeSshHost(host.host),
      node: host,
      draftRef: opts.targetFormRef || null,
      savedHopIndex: -1,
      legacyHostId: null,
      canSaveCredential: intent !== 'test' && Boolean(host.id > 0 || opts.targetFormRef),
      ephemeralPassword: opts.ephemeralPassword || '',
      rememberPassword: Boolean(opts.rememberPassword),
      emptyPasswordConfirmed: Boolean(opts.emptyPasswordConfirmed),
      reachChecked: false,
      trustDone: false,
      keyUnlocked: false,
      authDone: false,
      forwardDone: true,
      status: 'pending'
    }
  ];

  d.pendingConnect = {
    intent,
    host,
    fromForm: Boolean(opts.fromForm),
    fromFormDraft: Boolean(opts.draftHops),
    reconnectConnId: opts.reconnectConnId || null,
    sftpPath: opts.sftpPath || null,
    tunnelRuleId: opts.tunnelRuleId || null,
    steps,
    currentStepIdx: 0,
    retrySpec: {
      host,
      intent,
      forceNewConn,
      fromForm: Boolean(opts.fromForm),
      draftHops: opts.draftHops || null,
      targetFormRef: opts.targetFormRef || null,
      reconnectConnId: opts.reconnectConnId || null,
      sftpPath: opts.sftpPath || null,
      tunnelRuleId: opts.tunnelRuleId || null
    }
  };
  advanceConnectPipeline(idx);
}

function persistStepCredentialBinding(pc, curStep, patch) {
  // A test may use a draft endpoint that does not match the saved profile.
  // Never write its credentials back to the old target or hop.
  if (pc.intent === 'test') {
    Object.assign(curStep.node, patch);
    return;
  }
  if (curStep.role === 'target') {
    if (patch.keyId !== undefined) {
      curStep.node.keyId = patch.keyId;
      if (pc.host.id > 0) {
        const saved = getHostById(pc.host.id);
        if (saved) saved.keyId = patch.keyId;
      }
      if (curStep.draftRef) curStep.draftRef.keyId = patch.keyId;
    }
    if (patch.hasSavedPassword !== undefined) {
      curStep.node.hasSavedPassword = patch.hasSavedPassword;
      if (pc.host.id > 0) {
        const saved = getHostById(pc.host.id);
        if (saved) saved.hasSavedPassword = patch.hasSavedPassword;
      }
      if (curStep.draftRef) {
        curStep.draftRef.savePassword = patch.hasSavedPassword;
        curStep.draftRef.keepExistingPassword = patch.hasSavedPassword;
      }
    }
    if (patch.emptyPassword !== undefined) {
      curStep.node.emptyPassword = patch.emptyPassword;
      if (pc.host.id > 0) {
        const saved = getHostById(pc.host.id);
        if (saved) saved.emptyPassword = patch.emptyPassword;
      }
      if (curStep.draftRef) curStep.draftRef.emptyPassword = patch.emptyPassword;
    }
    return;
  }

  // Hop-scoped persistence: updates ONLY this hop (or legacy jump host if legacy mode), never echoing into other hops or target.
  if (patch.keyId !== undefined) {
    curStep.node.keyId = patch.keyId;
    if (curStep.draftRef) curStep.draftRef.keyId = patch.keyId;
    if (pc.host.id > 0) {
      const savedOwner = getHostById(pc.host.id);
      if (savedOwner && Array.isArray(savedOwner.proxyChain) && savedOwner.proxyChain[curStep.hopIndex]) {
        savedOwner.proxyChain[curStep.hopIndex].keyId = patch.keyId;
      }
    }
    if (curStep.legacyHostId) {
      const legacyJh = getHostById(curStep.legacyHostId);
      if (legacyJh) legacyJh.keyId = patch.keyId;
    }
  }
  if (patch.hasSavedPassword !== undefined) {
    curStep.node.hasSavedPassword = patch.hasSavedPassword;
    if (curStep.draftRef) {
      curStep.draftRef.savePassword = patch.hasSavedPassword;
      curStep.draftRef.keepExistingPassword = patch.hasSavedPassword;
    }
    if (pc.host.id > 0) {
      const savedOwner = getHostById(pc.host.id);
      if (savedOwner && Array.isArray(savedOwner.proxyChain) && savedOwner.proxyChain[curStep.hopIndex]) {
        savedOwner.proxyChain[curStep.hopIndex].hasSavedPassword = patch.hasSavedPassword;
      }
    }
    if (curStep.legacyHostId) {
      const legacyJh = getHostById(curStep.legacyHostId);
      if (legacyJh) legacyJh.hasSavedPassword = patch.hasSavedPassword;
    }
  }
  if (patch.emptyPassword !== undefined) {
    curStep.node.emptyPassword = patch.emptyPassword;
    if (curStep.draftRef) curStep.draftRef.emptyPassword = patch.emptyPassword;
    if (pc.host.id > 0) {
      const savedOwner = getHostById(pc.host.id);
      if (savedOwner && Array.isArray(savedOwner.proxyChain) && savedOwner.proxyChain[curStep.hopIndex]) {
        savedOwner.proxyChain[curStep.hopIndex].emptyPassword = patch.emptyPassword;
      }
    }
    if (curStep.legacyHostId) {
      const legacyJh = getHostById(curStep.legacyHostId);
      if (legacyJh) legacyJh.emptyPassword = patch.emptyPassword;
    }
  }
}

function advanceConnectPipeline(idx) {
  const d = devices[idx];
  const pc = d.pendingConnect;
  if (!pc) return;

  while (pc.currentStepIdx < pc.steps.length) {
    const curStep = pc.steps[pc.currentStepIdx];
    const target = curStep.node;
    const total = pc.steps.length;
    const stepNum = pc.currentStepIdx + 1;
    const isMultiStep = total > 1;
    const rolePrefix = curStep.role === 'hop' ? `第 ${curStep.hopIndex + 1} 跳` : '目标主机';
    const stepTag = isMultiStep
      ? `第 ${stepNum}/${total} 步 · ${rolePrefix} · ${curStep.label}`
      : (pc.intent === 'test' ? `测试连接 · ${curStep.label}` : '');
    const chainSteps = isMultiStep ? buildChainStepsSummary(pc) : null;

    // 1. Reachability check ("到不了这一跳")
    if (!curStep.reachChecked) {
      if (isStepUnreachable(target)) {
        const title = curStep.role === 'hop'
          ? `到不了第 ${curStep.hopIndex + 1} 跳 (${curStep.label})`
          : `到不了目标主机 (${curStep.label})`;
        const detail = `无法建立到 ${formatSshEndpoint(target.host, target.port)} 的 TCP/SSH 连接（连接超时或拒绝连接）`;
        failConnectPipelineStep(idx, curStep, 'unreachable', '到不了这一跳', title, detail);
        return;
      }
      curStep.reachChecked = true;
    }

    // 2. Host key trust verification (never bypassed, including test-connection)
    if (!curStep.trustDone) {
      const serverKey = getServerHostKey(target);
      const kh = findKnownHost(target.host, target.port);
      if (!kh) {
        d.sheet = {
          type: 'tofu',
          host: target,
          serverKey,
          intent: pc.intent,
          stepTag,
          chainSteps,
          copied: ''
        };
        renderSlot(idx);
        return;
      }
      if (kh.fp !== serverKey.fp || kh.algo !== serverKey.algo) {
        if (pc.fromForm || d.route === 'form' || d.route === 'jump-chain') {
          d.form.lastTestResult = {
            ok: false,
            isTest: pc.intent === 'test',
            failedStepIndex: pc.currentStepIdx,
            failedHopIndex: curStep.hopIndex,
            failKind: 'mismatch',
            failCategory: '主机指纹变更',
            failTitle: `${rolePrefix}主机密钥已变更`,
            failDetail: `${formatSshEndpoint(target.host, target.port)} 返回的公钥与本地已知主机不一致`,
            steps: buildChainStepsSummary(pc)
          };
        }
        d.sheet = {
          type: 'mismatch',
          host: target,
          known: kh,
          serverKey,
          intent: pc.intent,
          stepTag,
          chainSteps,
          copied: ''
        };
        renderSlot(idx);
        return;
      }
      curStep.trustDone = true;
    }

    // 3. Per-step authentication ("这一跳认证失败")
    if (!curStep.authDone) {
      if (isStepServerAuthRejected(target)) {
        const title = curStep.role === 'hop'
          ? `第 ${curStep.hopIndex + 1} 跳认证失败 (${curStep.label})`
          : `目标主机认证失败 (${curStep.label})`;
        const detail = `${target.user}@${formatSshEndpoint(target.host, target.port)} 拒绝了当前${target.authType === 'key' ? '密钥' : '认证凭据'}（Permission denied）`;
        failConnectPipelineStep(idx, curStep, 'auth', '这一跳认证失败', title, detail);
        return;
      }

      if (target.authType === 'key') {
        const key = getKeyById(target.keyId);
        if (!key) {
          d.sheet = { type: 'missingkey', host: target, stepTag, chainSteps, isHop: curStep.role === 'hop', hopIndex: curStep.hopIndex, error: '' };
          renderSlot(idx);
          return;
        }
        if (key.encrypted && !key.savedPassphrase && !curStep.keyUnlocked) {
          d.sheet = {
            type: 'keyunlock',
            host: target,
            keyId: key.id,
            stepTag,
            chainSteps,
            passphrase: '',
            showPass: false,
            savePassphrase: false,
            testConnection: pc.intent === 'test',
            error: ''
          };
          renderSlot(idx);
          return;
        }
        curStep.authDone = true;
      } else if (target.authType === 'password') {
        const ephem = curStep.ephemeralPassword;
        const ephemEmpty = curStep.emptyPasswordConfirmed;
        if (ephem === 'wrong') {
          curStep.ephemeralPassword = '';
          if (curStep.draftRef) curStep.draftRef.ephemeralPassword = '';
          if (pc.fromForm || d.route === 'form' || d.route === 'jump-chain') {
            d.form.lastTestResult = {
              ok: false,
              isTest: pc.intent === 'test',
              failedStepIndex: pc.currentStepIdx,
              failedHopIndex: curStep.hopIndex,
              failKind: 'auth',
              failCategory: '这一跳认证失败',
              failTitle: `${rolePrefix}认证失败 (${curStep.label})`,
              failDetail: '登录密码不正确',
              steps: buildChainStepsSummary(pc)
            };
          }
          d.sheet = {
            type: 'pwprompt',
            host: target,
            stepTag,
            chainSteps,
            isHop: curStep.role === 'hop',
            canSavePassword: curStep.canSaveCredential,
            password: '',
            showPw: false,
            savePassword: Boolean(curStep.rememberPassword),
            useEmptyPassword: false,
            error: '认证失败：登录密码不正确，请重试'
          };
          renderSlot(idx);
          return;
        }
        if (!target.hasSavedPassword && !target.emptyPassword && !ephem && !ephemEmpty) {
          d.sheet = {
            type: 'pwprompt',
            host: target,
            stepTag,
            chainSteps,
            isHop: curStep.role === 'hop',
            canSavePassword: curStep.canSaveCredential,
            password: '',
            showPw: false,
            savePassword: Boolean(curStep.rememberPassword),
            useEmptyPassword: false,
            error: ''
          };
          renderSlot(idx);
          return;
        }
        if (ephem && curStep.rememberPassword) {
          persistStepCredentialBinding(pc, curStep, { hasSavedPassword: true, emptyPassword: false });
        }
        curStep.ephemeralPassword = '';
        if (curStep.draftRef) curStep.draftRef.ephemeralPassword = '';
        curStep.authDone = true;
      } else if (target.authType === 'kbd') {
        d.sheet = {
          type: 'kbi',
          host: target,
          stepTag,
          chainSteps,
          round: 1,
          v0: '',
          v1: '',
          code: '',
          showSecret: false,
          error: ''
        };
        renderSlot(idx);
        return;
      }
    }

    // 4. Intermediate hop direct-tcpip forwarding check ("这一跳无法通往下一处")
    if (curStep.role === 'hop' && !curStep.forwardDone) {
      const nextStep = pc.steps[pc.currentStepIdx + 1];
      if (isStepForwardDenied(target)) {
        const nextEp = nextStep ? formatSshEndpoint(nextStep.node.host, nextStep.node.port) : '下一节点';
        const nextName = nextStep ? nextStep.label : '目标';
        const title = `第 ${curStep.hopIndex + 1} 跳无法通往下一处 (${curStep.label})`;
        const detail = `已在 ${curStep.label} 完成认证，但该跳拒绝向 ${nextName} (${nextEp}) 打开 direct-tcpip 转发通道（如 AllowTcpForwarding no 或访问策略限制）`;
        failConnectPipelineStep(idx, curStep, 'forward', '这一跳无法通往下一处', title, detail);
        return;
      }
      curStep.forwardDone = true;
    }

    curStep.status = 'done';
    pc.currentStepIdx += 1;
  }

  const finalSummary = pc.steps.map((st, i) => ({
    stepIndex: i,
    role: st.role,
    hopIndex: st.hopIndex,
    roleLabel: st.role === 'hop' ? `第 ${st.hopIndex + 1} 跳` : '目标主机',
    label: st.label,
    endpoint: `${st.node.user}@${formatSshEndpoint(st.node.host, st.node.port)}`,
    state: 'done',
    failCategory: '',
    failDetail: ''
  }));
  const establishedHops = pc.steps
    .filter((st) => st.role === 'hop')
    .map((st) => ({
      hopId: st.node.hopId || `hop-${nextHopSeq++}`,
      name: st.label,
      host: normalizeSshHost(st.node.host),
      port: Number(st.node.port) || 22,
      user: st.node.user || 'root'
    }));

  wipePendingConnectSecrets(pc);
  d.popover = null;
  d.pendingConnect = null;

  // Lightweight Test Connection: verifies full path + trust + auth, opens NO terminal/SFTP, creates NO online connection.
  if (pc.intent === 'test') {
    d.form.lastTestResult = {
      ok: true,
      isTest: true,
      failedStepIndex: -1,
      failedHopIndex: -1,
      failKind: '',
      failCategory: '',
      failTitle: '整条路径验证通过',
      failDetail: establishedHops.length
        ? `已按顺序验证 ${establishedHops.length} 个跳点与目标主机，未开启终端会话`
        : '已验证直连目标主机可达且认证通过，未开启终端会话',
      steps: finalSummary
    };
    d.sheet = {
      type: 'chainresult',
      ok: true,
      isTest: true,
      hostId: pc.host.id || 0,
      failedStepIndex: -1,
      failedHopIndex: -1,
      failKind: '',
      failCategory: '',
      failTitle: '连接测试通过',
      failDetail: d.form.lastTestResult.failDetail,
      steps: finalSummary,
      retryOpts: null
    };
    renderSlot(idx);
    return;
  }

  d.sheet = null;
  if (d.form) d.form.lastTestResult = null;

  if (pc.intent === 'reconnect' && pc.reconnectConnId) {
    const conn = getConnection(pc.reconnectConnId);
    if (conn) {
      conn.state = 'connected';
      conn.disconnectReason = '';
      conn.configStale = false;
      conn.viaChain = establishedHops;
      const viaMsg = establishedHops.length
        ? `# 已重新通过 ${establishedHops.map((v) => v.name).join(' → ')} 建立 SSH 连接`
        : '# 已重新建立 SSH 连接';
      sessions.forEach((s) => {
        if (s.connId === conn.connId) {
          s.history.push({ cmd: viaMsg, out: '' });
        }
      });
      tunnelInstances.forEach((ti) => {
        if (ti.connId === conn.connId && ti.state === 'disconnected') {
          ti.error = 'SSH 已重连 · 请手动重新启动隧道';
        }
      });
    }
    renderStage();
    return;
  }

  if (pc.host.isQuickAdhoc) {
    pc.host.id = -(nextConnSeq + 100);
  }
  const conn = createLiveConnection(pc.host, establishedHops);
  if (pc.intent === 'sftp') {
    attachSftpToConnection(d, conn, pc.host, pc.sftpPath);
  } else if (pc.intent === 'tunnel') {
    d.tunnelScope = {
      mode: 'conn',
      connId: conn.connId,
      hostId: pc.host.id,
      returnRoute: d.tunnelScope?.returnRoute || 'hosts'
    };
    d.route = 'tunnels';
    if (pc.tunnelRuleId) {
      execStartTunnelOnConn(idx, pc.tunnelRuleId, conn.connId);
    }
  } else {
    attachTerminalToConnection(d, conn, pc.host);
  }
  renderStage();
}
