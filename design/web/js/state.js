let hostGroups = [];
let hosts = [];
let knownHosts = [];
let sshKeys = [];
let connections = [];
let sessions = [];
let sftpSessions = [];
let localStageFiles = [];
let tunnelRules = [];
let tunnelInstances = [];
let nextSid = 103;
let nextConnSeq = 4;
let nextSftpSeq = 3;
let nextTunSeq = 4;
let nextTunInstSeq = 2;
let nextHopSeq = 10;
let highlightSettings = { rulesEnabled: true, semanticEnabled: false, semanticScheme: 'balanced', rules: [] };
let nextHighlightRuleSeq = 4;
let stageMode = 'overview';
let activeScenario = 'overview';
let currentTheme = 'default';
let currentFont = 'jetbrains';
let termFontPx = 13;
let glassTransparency = 36;
let devices = [];

const getThemeMeta = (id) => THEME_CATALOG.find((t) => t.id === id) || THEME_CATALOG[0];
const getFontMeta = (id) => FONT_CATALOG.find((f) => f.id === id) || FONT_CATALOG[0];
const getKeyById = (keyId) => sshKeys.find((k) => k.id === keyId) || null;
const shortFp = (fp) => (fp && fp.length > 26 ? `${fp.slice(0, 14)}…${fp.slice(-6)}` : (fp || ''));

function applyAppearanceSettings() {
  const fm = getFontMeta(currentFont);
  const ratio = Math.max(0, Math.min(100, glassTransparency)) / 100;
  const fillPct = Math.round((1 - ratio * 0.86) * 100);
  const elevPct = Math.min(100, Math.round(fillPct + (100 - fillPct) * 0.38));
  const chromePct = Math.min(100, fillPct + 6);
  const blurPx = glassTransparency === 0 ? 0 : Math.round(8 + ratio * 28);

  const st = document.body.style;
  st.setProperty('--font-mono', fm.tokenVar);
  st.setProperty('--fs-term', `${termFontPx}px`);
  st.setProperty('--glass-fill-alpha', `${fillPct}%`);
  st.setProperty('--glass-elev-alpha', `${elevPct}%`);
  st.setProperty('--glass-chrome-alpha', `${chromePct}%`);
  st.setProperty('--lg-blur', glassTransparency === 0 ? 'none' : `blur(${blurPx}px) saturate(165%)`);

  document.getElementById('btn-opaque')?.classList.toggle('active', glassTransparency === 0);
  document.getElementById('btn-large')?.classList.toggle('active', termFontPx > 13);
}

function makeDefaultForm() {
  return {
    editingHostId: null,
    uri: '',
    name: '',
    host: '',
    port: '22',
    user: 'deploy',
    group: hostGroups[0] || '',
    creatingGroup: false,
    newGroupName: '',
    groupError: '',
    auth: 'key',
    keyId: '',
    password: '',
    askPassword: false,
    savePassword: false,
    keepExistingPassword: false,
    emptyPassword: false,
    showPw: false,
    jumpHostId: null,
    proxyChain: [],
    legacyJumpMode: false,
    legacyJumpError: null,
    lastTestResult: null,
    hostError: '',
    portError: '',
    authError: '',
    jumpError: ''
  };
}

function invalidateSavedPasswordForEditedTarget(form) {
  const saved = getHostById(form.editingHostId);
  if (!form.keepExistingPassword || !saved) return false;
  const parsedPort = parseSshPort(form.port);
  const curPort = parsedPort.ok ? parsedPort.port : -1;
  if (
    normalizeSshHost(form.host) === normalizeSshHost(saved.host)
    && curPort === Number(saved.port)
    && form.user.trim() === saved.user
    && form.auth === saved.authType
  ) {
    return false;
  }
  // A credential belongs to its authentication endpoint, not the editable profile ID.
  form.keepExistingPassword = false;
  form.savePassword = false;
  return true;
}

function makeFormFromHost(h) {
  const resolved = resolveHostJumpChain(h);
  return {
    editingHostId: h.id,
    uri: '',
    name: h.name,
    host: h.host,
    port: String(h.port || 22),
    user: h.user,
    group: h.group || '',
    creatingGroup: false,
    newGroupName: '',
    groupError: '',
    auth: h.authType,
    keyId: h.authType === 'key' ? (h.keyId || '') : '',
    password: '',
    savePassword: Boolean(h.hasSavedPassword),
    askPassword: !h.hasSavedPassword && !h.emptyPassword,
    keepExistingPassword: Boolean(h.hasSavedPassword),
    emptyPassword: Boolean(h.emptyPassword),
    showPw: false,
    jumpHostId: null,
    proxyChain: resolved.ok
      ? resolved.hops.map((hp) => makeHopDraftFromSavedHop(hp))
      : (resolved.partialHops || []).map((hp) => makeHopDraftFromSavedHop(hp)),
    legacyJumpMode: resolved.mode === 'legacy' || !resolved.ok,
    legacyJumpError: resolved.ok
      ? null
      : { errorType: resolved.errorType, brokenId: resolved.brokenId, message: resolved.message },
    lastTestResult: null,
    hostError: '',
    portError: '',
    authError: '',
    jumpError: resolved.ok ? '' : resolved.message
  };
}

function makeDefaultTunnelForm(rule = null) {
  return {
    editingRuleId: rule ? rule.id : null,
    type: rule ? rule.type : 'local',
    name: rule ? (rule.name || '') : '',
    bindHost: rule ? rule.bindHost : '127.0.0.1',
    bindPort: rule ? String(rule.bindPort) : '',
    targetHost: rule ? (rule.targetHost || '') : '127.0.0.1',
    targetPort: rule && rule.targetPort ? String(rule.targetPort) : '',
    allowLan: rule ? Boolean(rule.allowLan) : false,
    bindError: '',
    targetError: '',
    bindHostInvalid: false,
    bindPortInvalid: false,
    targetHostInvalid: false,
    targetPortInvalid: false
  };
}

function makeGroupFields() {
  return {
    groupReturnRoute: 'hosts',
    groupDraft: '',
    groupError: '',
    editingGroupIdx: null,
    editingGroupValue: '',
    pendingConnect: null,
    hopForm: makeDefaultHopForm(),
    highlightReturnRoute: 'settings',
    highlightForm: null
  };
}

function createDefaultDevices() {
  const sampleCmd = 'docker compose logs -f --tail=20 oxide-api';
  return [
    {
      slotTitle: '主机与活动会话',
      route: 'hosts',
      settingsView: 'root',
      themeFilter: 'all',
      themePreviewTab: 'terminal',
      filter: '全部',
      searchOpen: false,
      query: '',
      sftpView: 'hub',
      sftpSearchOpen: false,
      sftpQuery: '',
      activeSid: 101,
      activeSftpId: 'sftp-1',
      hostId: 1,
      kbOpen: false,
      twoRows: false,
      ctrlState: 0,
      altState: 0,
      cmdInput: '',
      cursorPos: 0,
      pasteGuard: false,
      popover: null,
      sheet: null,
      sftpPath: '/srv/oxide-api',
      showDotfiles: false,
      keysTab: 'private',
      ...makeGroupFields(),
      form: makeDefaultForm(),
      tunnelScope: { mode: 'conn', connId: 'conn-1', hostId: 1, returnRoute: 'hosts' },
      tunnelForm: makeDefaultTunnelForm()
    },
    {
      slotTitle: '终端 · 双行与光学游标',
      route: 'terminal',
      settingsView: 'root',
      themeFilter: 'all',
      themePreviewTab: 'terminal',
      filter: '全部',
      searchOpen: false,
      query: '',
      sftpView: 'hub',
      sftpSearchOpen: false,
      sftpQuery: '',
      activeSid: 101,
      activeSftpId: 'sftp-1',
      hostId: 1,
      kbOpen: true,
      twoRows: true,
      ctrlState: 1,
      altState: 0,
      cmdInput: sampleCmd,
      cursorPos: 23,
      pasteGuard: false,
      popover: null,
      sheet: null,
      sftpPath: '/srv/oxide-api',
      showDotfiles: false,
      keysTab: 'private',
      ...makeGroupFields(),
      form: makeDefaultForm(),
      tunnelScope: { mode: 'conn', connId: 'conn-1', hostId: 1, returnRoute: 'hosts' },
      tunnelForm: makeDefaultTunnelForm()
    },
    {
      slotTitle: '文件 · SFTP 入口与连接复用',
      route: 'files',
      settingsView: 'root',
      themeFilter: 'all',
      themePreviewTab: 'terminal',
      filter: '全部',
      searchOpen: false,
      query: '',
      sftpView: 'hub',
      sftpSearchOpen: false,
      sftpQuery: '',
      activeSid: 101,
      activeSftpId: 'sftp-1',
      hostId: 1,
      kbOpen: false,
      twoRows: false,
      ctrlState: 0,
      altState: 0,
      cmdInput: '',
      cursorPos: 0,
      pasteGuard: false,
      popover: null,
      sheet: null,
      sftpPath: '/srv/oxide-api',
      showDotfiles: false,
      keysTab: 'private',
      ...makeGroupFields(),
      form: makeDefaultForm(),
      tunnelScope: { mode: 'conn', connId: 'conn-1', hostId: 1, returnRoute: 'hosts' },
      tunnelForm: makeDefaultTunnelForm()
    },
    {
      slotTitle: '文件 · 远程目录与传输',
      route: 'files',
      settingsView: 'root',
      themeFilter: 'all',
      themePreviewTab: 'terminal',
      filter: '全部',
      searchOpen: false,
      query: '',
      sftpView: 'browser',
      sftpSearchOpen: false,
      sftpQuery: '',
      activeSid: 101,
      activeSftpId: 'sftp-1',
      hostId: 1,
      kbOpen: false,
      twoRows: false,
      ctrlState: 0,
      altState: 0,
      cmdInput: '',
      cursorPos: 0,
      pasteGuard: false,
      popover: null,
      sheet: null,
      sftpPath: '/srv/oxide-api',
      showDotfiles: true,
      keysTab: 'private',
      ...makeGroupFields(),
      form: makeDefaultForm(),
      tunnelScope: { mode: 'conn', connId: 'conn-1', hostId: 1, returnRoute: 'hosts' },
      tunnelForm: makeDefaultTunnelForm()
    }
  ];
}

function setTheme(themeId) {
  currentTheme = themeId;
  document.body.dataset.theme = themeId;
  applyAppearanceSettings();
  renderStage();
  const activePill = document.querySelector(`.theme-dock [data-set-theme="${themeId}"]`);
  activePill?.scrollIntoView({ block: 'nearest', inline: 'center' });
}

function resetAll() {
  hostGroups = [...INITIAL_GROUPS];
  hosts = INITIAL_HOSTS.map((h) => ({
    ...h,
    proxyChain: Array.isArray(h.proxyChain) ? h.proxyChain.map((hp) => ({ ...hp })) : null
  }));
  knownHosts = INITIAL_KNOWN_HOSTS.map((kh) => ({ ...kh }));
  sshKeys = INITIAL_SSH_KEYS.map((k) => ({ ...k }));
  connections = INITIAL_CONNECTIONS.map((c) => ({
    ...c,
    viaChain: Array.isArray(c.viaChain) ? c.viaChain.map((hp) => ({ ...hp })) : []
  }));
  sessions = INITIAL_SESSIONS.map((s) => ({ ...s, history: [...s.history], highlightOverride: null }));
  sftpSessions = INITIAL_SFTP_SESSIONS.map((sf) => ({
    ...sf,
    transfer: sf.transfer ? { ...sf.transfer } : null
  }));
  localStageFiles = INITIAL_LOCAL_STAGE.map((f) => ({ ...f }));
  tunnelRules = INITIAL_TUNNEL_RULES.map((r) => ({ ...r }));
  tunnelInstances = INITIAL_TUNNEL_INSTANCES.map((ti) => ({ ...ti }));
  nextSid = 103;
  nextConnSeq = 4;
  nextSftpSeq = 3;
  nextTunSeq = 4;
  nextTunInstSeq = 2;
  nextHopSeq = 10;
  highlightSettings = createDefaultHighlightSettings();
  nextHighlightRuleSeq = 4;
  devices = createDefaultDevices();
  applyAppearanceSettings();
  renderStage();
}

const FALLBACK_HOST = { id: 0, name: '主机', host: '127.0.0.1', port: 22, user: 'root', group: '', authType: 'key', keyId: '', hasSavedPassword: false, emptyPassword: false, jumpHostId: null, proxyChain: [], defaultPath: '/srv/oxide-api', serverKeyAlgo: 'Ed25519', serverKeyFp: '' };
const getHost = (id) => hosts.find((h) => h.id === id) || hosts[0] || FALLBACK_HOST;
const getHostById = (id) => hosts.find((h) => h.id === id) || null;
const getConnection = (connId) => connections.find((c) => c.connId === connId) || null;
const getSession = (sid) => sessions.find((s) => s.sid === sid) || sessions[0] || null;
const getSftpSession = (sftpId) => sftpSessions.find((sf) => sf.sftpId === sftpId) || sftpSessions[0] || null;
const hostSessions = (hostId) => sessions.filter((s) => s.hostId === hostId);
const getSessionConnState = (s) => {
  const c = s ? getConnection(s.connId) : null;
  return c ? c.state : 'disconnected';
};
const getSessionRtt = (s) => {
  const c = s ? getConnection(s.connId) : null;
  return c ? c.rtt : '--';
};
const getConnConsumers = (connId) => ({
  terms: sessions.filter((s) => s.connId === connId),
  sftps: sftpSessions.filter((sf) => sf.connId === connId),
  tunnels: tunnelInstances.filter((ti) => ti.connId === connId && (ti.state === 'running' || ti.state === 'starting'))
});
