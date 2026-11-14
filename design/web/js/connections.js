function formatKeyStorageNote(k) {
  if (!k.encrypted) return '系统安全存储 · 免口令';
  return k.savedPassphrase ? '系统安全存储 · 已存解锁口令' : '系统安全存储 · 需输入私钥口令';
}

function formatHostAuthLabel(h) {
  if (h.authType === 'key') {
    const k = getKeyById(h.keyId);
    return k ? `${k.name} (${k.algo})` : '密钥未选择';
  }
  if (h.authType === 'password') {
    if (h.emptyPassword) return '空密码';
    return h.hasSavedPassword ? '密码 · 已保存' : '密码';
  }
  return '键盘交互';
}

function normalizeSshHost(raw) {
  const s = String(raw || '').trim();
  if (s.startsWith('[') && s.endsWith(']')) return s.slice(1, -1);
  return s;
}

function formatSshEndpoint(hostStr, portNum, hideDefaultPort = false) {
  const bare = normalizeSshHost(hostStr) || '127.0.0.1';
  const hostPart = bare.includes(':') ? `[${bare}]` : bare;
  const p = Number(portNum) || 22;
  if (hideDefaultPort && p === 22) return hostPart;
  return `${hostPart}:${p}`;
}

function parseSshPort(raw) {
  const trimmed = String(raw ?? '').trim();
  if (!trimmed) return { ok: false, error: '请填写端口号（1–65535）' };
  if (!/^\d+$/.test(trimmed)) return { ok: false, error: '端口必须为 1–65535 的整数' };
  const n = Number(trimmed);
  if (n < 1 || n > 65535) return { ok: false, error: '端口范围应为 1–65535' };
  return { ok: true, port: n };
}

function deriveDeterministicFp(hostStr, portNum) {
  const seed = `${normalizeSshHost(hostStr)}:${Number(portNum) || 22}`;
  let h = 2166136261;
  for (let i = 0; i < seed.length; i += 1) {
    h ^= seed.charCodeAt(i);
    h = Math.imul(h, 16777619) >>> 0;
  }
  const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
  let out = '';
  let cur = h || 1;
  for (let i = 0; i < 43; i += 1) {
    cur = (Math.imul(cur, 1664525) + 1013904223 + i * 31) >>> 0;
    out += alphabet[cur % alphabet.length];
  }
  return `SHA256:${out}`;
}

function getServerHostKey(h) {
  const normHost = normalizeSshHost(h.host);
  if (/mismatch|keychange/i.test(normHost) && !h.serverKeyFp) {
    return { algo: 'Ed25519', fp: 'SHA256:9zChangedServerKeyFp8xW7vU6tS5rQ4pO3nM2lK1jI0' };
  }
  return {
    algo: h.serverKeyAlgo || 'Ed25519',
    fp: h.serverKeyFp || deriveDeterministicFp(normHost, h.port)
  };
}

function findKnownHost(hostStr, portNum) {
  const norm = normalizeSshHost(hostStr);
  const p = Number(portNum) || 22;
  return knownHosts.find((kh) => normalizeSshHost(kh.host) === norm && Number(kh.port) === p) || null;
}

function getHostTrustState(h) {
  const kh = findKnownHost(h.host, h.port);
  if (!kh) return 'untrusted';
  const sk = getServerHostKey(h);
  if (kh.fp !== sk.fp || kh.algo !== sk.algo) return 'mismatch';
  return 'trusted';
}

function releaseConnectionIfUnused(connId) {
  const { terms, sftps, tunnels } = getConnConsumers(connId);
  if (terms.length === 0 && sftps.length === 0 && tunnels.length === 0) {
    connections = connections.filter((c) => c.connId !== connId);
  }
}

function closeTerminalSession(sid) {
  const target = sessions.find((s) => s.sid === sid);
  if (!target) return;
  sessions = sessions.filter((s) => s.sid !== sid);
  releaseConnectionIfUnused(target.connId);
  devices.forEach((dev) => {
    if (dev.activeSid === sid) {
      if (sessions.length) {
        dev.activeSid = sessions[0].sid;
        dev.hostId = sessions[0].hostId;
      } else if (dev.route === 'terminal') {
        dev.route = 'hosts';
      }
    }
    dev.popover = null;
  });
}

function closeSftpSession(sftpId) {
  const target = sftpSessions.find((sf) => sf.sftpId === sftpId);
  if (!target) return;
  sftpSessions = sftpSessions.filter((sf) => sf.sftpId !== sftpId);
  releaseConnectionIfUnused(target.connId);
  devices.forEach((dev) => {
    if (dev.activeSftpId === sftpId) {
      if (sftpSessions.length) {
        dev.activeSftpId = sftpSessions[0].sftpId;
        dev.hostId = sftpSessions[0].hostId;
        dev.sftpPath = sftpSessions[0].path;
      } else {
        dev.activeSftpId = '';
      }
      if (dev.route === 'files' && dev.sftpView === 'browser') {
        dev.sftpView = 'hub';
      }
    }
    dev.popover = null;
  });
}

function disconnectWholeConnection(connId) {
  sessions = sessions.filter((s) => s.connId !== connId);
  sftpSessions = sftpSessions.filter((sf) => sf.connId !== connId);
  tunnelInstances = tunnelInstances.filter((ti) => ti.connId !== connId);
  tunnelRules = tunnelRules.filter((r) => r.ephemeralConnId !== connId);
  connections = connections.filter((c) => c.connId !== connId);
  devices.forEach((dev) => {
    if (!sessions.some((s) => s.sid === dev.activeSid)) {
      dev.activeSid = sessions[0]?.sid || 0;
      if (!sessions.length && dev.route === 'terminal') dev.route = 'hosts';
    }
    if (!sftpSessions.some((sf) => sf.sftpId === dev.activeSftpId)) {
      dev.activeSftpId = sftpSessions[0]?.sftpId || '';
      if (dev.route === 'files' && dev.sftpView === 'browser') dev.sftpView = 'hub';
    }
    dev.popover = null;
    dev.sheet = null;
  });
}

function markConnectionDisconnected(connId, reason = '') {
  const conn = getConnection(connId);
  if (!conn) return;
  conn.state = 'disconnected';
  conn.disconnectReason = reason || '';
  sftpSessions.forEach((sf) => {
    if (sf.connId === connId && sf.transfer) {
      sf.transfer.interrupted = true;
    }
  });
  tunnelInstances.forEach((ti) => {
    if (ti.connId === connId && (ti.state === 'running' || ti.state === 'starting')) {
      if (ti._timer) {
        clearTimeout(ti._timer);
        ti._timer = null;
      }
      ti.state = 'disconnected';
      ti.warning = '';
      ti.error = reason
        ? `${reason} · 隧道已停止，重连后需手动重新启动`
        : 'SSH 连接已断开 · 隧道已停止，重连后需手动重新启动';
    }
  });
}

function createLiveConnection(host, resolvedHops = null) {
  const hops = Array.isArray(resolvedHops)
    ? resolvedHops
    : (() => {
        const r = resolveHostJumpChain(host);
        return r.ok ? r.hops : [];
      })();
  const rttMs = hops.length === 0 ? 21 : (24 + hops.length * 22);
  const conn = {
    connId: `conn-${nextConnSeq++}`,
    hostId: host.id,
    endpoint: `${host.user}@${formatSshEndpoint(host.host, host.port)}`,
    rtt: `${rttMs}ms`,
    state: 'connected',
    viaChain: hops.map((hp) => ({
      hopId: hp.hopId || `hop-${nextHopSeq++}`,
      name: getHopDisplayName(hp),
      host: normalizeSshHost(hp.host),
      port: Number(hp.port) || 22,
      user: hp.user || 'root'
    })),
    disconnectReason: '',
    configStale: false
  };
  connections.unshift(conn);
  return conn;
}

function formatViaChainShort(viaChain) {
  if (!Array.isArray(viaChain) || !viaChain.length) return '';
  if (viaChain.length === 1) return `经 ${viaChain[0].name}`;
  return `经 ${viaChain.length} 跳 (${viaChain.map((v) => v.name).join(' → ')})`;
}

function attachTerminalToConnection(d, conn, host) {
  const viaNote = formatViaChainShort(conn.viaChain);
  const ns = {
    sid: nextSid++,
    connId: conn.connId,
    hostId: host.id,
    label: host.name,
    sub: viaNote ? `${viaNote} · bash` : 'bash',
    cwd: host.defaultPath || '/srv/oxide-api',
    mode: 'shell',
    nvimInsert: false,
    nvimLine: 6,
    nvimCol: 10,
    history: conn.viaChain?.length
      ? [{ cmd: `# 已按顺序通过 ${conn.viaChain.map((v) => v.name).join(' → ')} 建立连接`, out: '' }]
      : []
  };
  sessions.unshift(ns);
  d.hostId = host.id;
  d.activeSid = ns.sid;
  d.route = 'terminal';
  d.popover = null;
  d.sheet = null;
}

function attachSftpToConnection(d, conn, host, preferredPath) {
  let sf = sftpSessions.find((x) => x.connId === conn.connId);
  const startPath = preferredPath && FILE_TREE[preferredPath]
    ? preferredPath
    : (FILE_TREE[host.defaultPath] ? host.defaultPath : '/srv/oxide-api');
  if (!sf) {
    sf = {
      sftpId: `sftp-${nextSftpSeq++}`,
      connId: conn.connId,
      hostId: host.id,
      path: startPath,
      transfer: null
    };
    sftpSessions.unshift(sf);
  }
  d.route = 'files';
  d.sftpView = 'browser';
  d.activeSftpId = sf.sftpId;
  d.hostId = host.id;
  d.sftpPath = sf.path;
  d.popover = null;
  d.sheet = null;
}

function parseSshUriIntoForm(form, raw) {
  form.uri = raw;
  const cleaned = raw.replace(/^\s*(?:ssh|sftp)\s+/i, '').trim();
  if (!cleaned) return;
  const flagPort = cleaned.match(/-p\s*(\d+)/i);
  if (flagPort) form.port = flagPort[1];
  const targetMatch = cleaned.match(/([^\s@]+@)?(\[[0-9a-fA-F:]+\]|[a-zA-Z0-9.-]+)(?::(\d+))?/);
  if (targetMatch) {
    if (targetMatch[1]) form.user = targetMatch[1].slice(0, -1);
    if (targetMatch[2]) {
      form.host = normalizeSshHost(targetMatch[2]);
      form.hostError = '';
      if (!flagPort && targetMatch[3]) form.port = targetMatch[3];
      if (!form.name || form.name.startsWith('node-')) {
        form.name = 'node-' + form.host.replace(/[^a-zA-Z0-9]/g, '-').slice(0, 12);
      }
    }
  }
}

function parseQuickTarget(raw) {
  let cleaned = (raw || '').replace(/^\s*(?:ssh|sftp)\s+/i, '').trim();
  if (!cleaned) return null;
  let port = 22;
  const flagPort = cleaned.match(/-p\s*(\d+)/i);
  if (flagPort) {
    port = Number(flagPort[1]) || 22;
    cleaned = cleaned.replace(/-p\s*\d+/i, '').trim();
  }
  let user = '';
  const atIdx = cleaned.indexOf('@');
  if (atIdx > 0) {
    user = cleaned.slice(0, atIdx).trim();
    cleaned = cleaned.slice(atIdx + 1).trim();
  }
  let path = '';
  const bracketMatch = cleaned.match(/^\[([^\]]+)\](?::(\d+))?(?::(\/.*))?$/);
  if (bracketMatch) {
    const host = bracketMatch[1].trim();
    if (bracketMatch[2]) port = Number(bracketMatch[2]) || 22;
    if (bracketMatch[3]) path = bracketMatch[3];
    return host ? { user, host, port, path } : null;
  }
  const colonPath = cleaned.match(/^([^:/\s]+)(?::(\d+))?(?::(\/.*))?$/);
  if (!colonPath) return null;
  const host = colonPath[1];
  if (colonPath[2]) port = Number(colonPath[2]) || 22;
  if (colonPath[3]) path = colonPath[3];
  return { user, host, port, path };
}
