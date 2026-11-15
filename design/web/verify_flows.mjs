import vm from 'node:vm';
import { readPrototypeSources } from './source-files.mjs';

const { scripts, html } = readPrototypeSources();

// Minimal DOM shim for event delegation and querySelector
class MockElement {
  constructor(tag = 'div', attrs = {}) {
    this.tagName = tag.toUpperCase();
    this.attrs = { ...attrs };
    this.dataset = {};
    this.classList = {
      _set: new Set(),
      toggle(c, force) { force === undefined ? (this._set.has(c) ? this._set.delete(c) : this._set.add(c)) : (force ? this._set.add(c) : this._set.delete(c)); },
      add(c) { this._set.add(c); },
      remove(c) { this._set.delete(c); },
      contains(c) { return this._set.has(c); }
    };
    this.style = { setProperty() {} };
    this.value = attrs.value ?? '';
    this.disabled = false;
    this.innerHTML = '';
    this.children = [];
    this.parentElement = null;
  }
  setAttribute(k, v) {
    this.attrs[k] = String(v);
    if (k.startsWith('data-')) {
      const camel = k.slice(5).replace(/-([a-z])/g, (_, c) => c.toUpperCase());
      this.dataset[camel] = String(v);
    }
  }
  getAttribute(k) { return this.attrs[k] ?? null; }
  hasAttribute(k) { return k in this.attrs; }
  matches() { return false; }
  closest() { return null; }
  querySelector() { return null; }
  querySelectorAll() { return []; }
  focus() {}
  select() {}
  setSelectionRange() {}
  appendChild(c) { c.parentElement = this; this.children.push(c); return c; }
  remove() {}
  replaceWith() {}
  scrollIntoView() {}
}

const listeners = {};
const grid = new MockElement('div', { id: 'devices-grid' });
const body = new MockElement('body');
body.classList = {
  _set: new Set(),
  toggle(c, force) { force === undefined ? (this._set.has(c) ? this._set.delete(c) : this._set.add(c)) : (force ? this._set.add(c) : this._set.delete(c)); },
  add(c) { this._set.add(c); },
  remove(c) { this._set.delete(c); },
  contains(c) { return this._set.has(c); }
};

const documentMock = {
  body,
  getElementById(id) { return id === 'devices-grid' ? grid : null; },
  querySelector() { return null; },
  querySelectorAll() { return []; },
  createElement(tag) { return new MockElement(tag); },
  addEventListener(type, fn) { (listeners[type] ||= []).push(fn); }
};

const ctx = vm.createContext({
  document: documentMock,
  navigator: { clipboard: { writeText: () => Promise.resolve() } },
  setTimeout,
  clearTimeout,
  console,
  Date,
  Math,
  Number,
  String,
  Boolean,
  Array,
  Object,
  Set,
  Map
});

// Expose state only inside this VM; the browser app has no test-only interface.
for (const { file, source } of scripts) {
  vm.runInContext(source, ctx, { filename: file });
}
vm.runInContext(`globalThis.__test = {
  getState: () => ({ hosts, knownHosts, sshKeys, connections, sessions, sftpSessions, devices, hostGroups, tunnelRules, tunnelInstances, highlightSettings }),
  closeTerminalSession,
  markConnectionDisconnected,
  createLiveConnection,
  settleStartingTunnel,
  renderHighlightedLineHTML,
  makeFormFromHost,
  makeDefaultForm,
  resetAll
};`, ctx);

const t = ctx.__test;
const assert = (cond, msg) => {
  if (!cond) throw new Error(`ASSERTION FAILED: ${msg}`);
};


function event(type, data, value = '', selector = '') {
  const slot = new MockElement(); slot.dataset.slot = '0';
  const target = new MockElement(); target.dataset = data; target.value = value;
  target.closest = s => s === '[data-slot]' ? slot : s === 'button, [data-action], [data-nvim-line]' ? target : null;
  target.matches = s => s === selector;
  for (const fn of listeners[type] || []) fn({target, preventDefault() {}, stopPropagation() {}});
}
const click = data => event('click', data);
const action = name => click({action:name});
const input = (field, value) => event('input', {formField:field}, value);
const sheetInput = (selector, data, value) => event('input', data, value, selector);
const state = () => t.getState();
const device = () => state().devices[0];
let failures = 0;
function test(name, run) {
  t.resetAll();
  try { run(); console.log('PASS '+name); } catch(e) { failures++; console.error('FAIL '+name+': '+e.message); }
}
test('removed features stay absent and new hosts have no selected sample key',()=>{
  assert(!scripts.some(({source}) => /自动接入\s*tmux|重连\s*tmux|Secure Enclave|Face ID|导入桌面\s*\.oxide|oxideimport/i.test(source)),'removed features must stay absent');
  assert(html.includes('data-scenario="term-disconnect"'),'disconnect scenario remains accessible');
  assert(t.makeDefaultForm().keyId==='','new hosts must not preselect a sample key');
  const form=t.makeFormFromHost(state().hosts.find(h=>h.id===5));
  assert(form.auth==='key' && form.keyId==='k3','RSA edit form must retain its key reference');
});
for (const [field,value] of [['host','203.0.113.200'],['port','2222'],['user','another']]) {
  test('changing '+field+' clears old password association',()=>{
    click({editHost:'8'}); input(field,value); action('save-host-only');
    assert(!state().hosts.find(h=>h.id===8).hasSavedPassword,'old endpoint password must not follow edited identity');
    assert(device().route==='hosts','configuration remains saveable without password');
  });
}
test('renaming retains matching saved password',()=>{
  click({editHost:'8'});input('name','renamed');action('save-host-only');
  assert(state().hosts.find(h=>h.id===8).hasSavedPassword,'rename must retain credential');
});
for(const save of [false,true]){
  test('wrong password fails with save='+save,()=>{
    click({editHost:'4'});click({action:'set-password-entry',ask:'false'});input('password','wrong');if(save)action('toggle-save-password');
    action('save-and-connect');click({tofuChoice:'once'});
    assert(device().sheet?.type==='pwprompt' && device().sheet.error.includes('不正确'),'wrong password must fail authentication');
    assert(!state().hosts.find(h=>h.id===4).hasSavedPassword,'failed password must not be marked saved');
    assert(!state().connections.some(c=>c.hostId===4),'failed auth must not create connection');
    sheetInput('[data-conn-password-input]',{},'example-valid');action('confirm-conn-password');
    assert(state().connections.some(c=>c.hostId===4),'retry must connect');
    assert(state().hosts.find(h=>h.id===4).hasSavedPassword===save,'retry must honor save choice');
    assert(device().form.password==='','form must not retain attempted password');
  });
}
test('cancel trust clears temporary form password',()=>{
  click({editHost:'4'});click({action:'set-password-entry',ask:'false'});input('password','example-valid');action('save-and-connect');action('close-overlay');
  assert(device().pendingConnect===null && device().sheet===null,'cancel must end pending connection');
  assert(device().form.password==='','cancel must not leave the temporary password in form');
  assert(!state().connections.some(c=>c.hostId===4),'cancel must not connect');
});
for(const choice of ['once','save']){
  test('TOFU '+choice+' uses click handler',()=>{
    click({connectHost:'4'});click({tofuChoice:choice});
    assert(device().sheet.type==='pwprompt','trust must precede authentication');
    assert(state().knownHosts.some(k=>k.host==='192.168.31.10')===(choice==='save'),'known host persistence must follow button');
    action('close-overlay');click({connectHost:'4'});
    assert(device().sheet.type===(choice==='save'?'pwprompt':'tofu'),'next attempt must reflect trust scope');
  });
}
test('KBI both rounds, retry, and cancellation use events',()=>{
  click({connectHost:'7'});
  sheetInput('[data-kbi-input]',{kbiInput:'v0'},'example-valid');action('submit-kbi-round');
  assert(device().sheet.round===2,'first round must advance');
  sheetInput('[data-kbi-input]',{kbiInput:'code'},'000000');action('submit-kbi-round');
  assert(device().sheet.error.includes('无效'),'invalid code must remain in challenge');
  action('close-overlay');
  assert(!state().connections.some(c=>c.hostId===7),'cancel must not create connection');
  click({connectHost:'7'});
  sheetInput('[data-kbi-input]',{kbiInput:'v0'},'example-valid');action('submit-kbi-round');
  sheetInput('[data-kbi-input]',{kbiInput:'code'},'123456');action('submit-kbi-round');
  assert(state().connections.some(c=>c.hostId===7),'valid two-round response must connect');
});
test('RSA save and host key replacement then unlock',()=>{
  click({editHost:'5'});action('save-host-only');click({connectHost:'5'});
  assert(device().sheet.type==='mismatch','changed host key must block');
  action('replace-host-key');
  assert(device().sheet.type==='keyunlock','encrypted RSA key must require unlock');
  sheetInput('[data-unlock-passphrase-input]',{},'wrong');action('confirm-key-unlock');
  assert(device().sheet.error.includes('错误'),'incorrect key passphrase must fail');
  const key=state().sshKeys.find(k=>k.id==='k3');
  sheetInput('[data-unlock-passphrase-input]',{},'oxide');action('confirm-key-unlock');
  assert(state().hosts.find(h=>h.id===5).keyId==='k3' && key.algo==='RSA 4096','RSA identity remains correct');
  assert(state().connections.some(c=>c.hostId===5),'successful unlock must connect');
});
test('reconnect leaves transfer interrupted until explicit restart',()=>{
  t.markConnectionDisconnected('conn-1');
  const sf=state().sftpSessions.find(s=>s.sftpId==='sftp-1');
  click({restartSftpTransfer:'sftp-1'});
  assert(sf.transfer.interrupted && sf.transfer.pct===68,'cannot restart while disconnected');
  click({reconnectConn:'conn-1'});
  assert(state().connections.find(c=>c.connId==='conn-1').state==='connected','connection restored');
  assert(sf.transfer.interrupted===true && sf.transfer.pct===68,'reconnect must not claim transfer resumed');
  click({restartSftpTransfer:'sftp-1'});
  assert(sf.transfer.pct===0 && sf.transfer.interrupted===false,'explicit retry starts at zero');
});
test('terminal and SFTP close independently',()=>{
  t.closeTerminalSession(101);
  assert(state().connections.some(c=>c.connId==='conn-1'),'SFTP retains underlying connection');
  assert(state().sftpSessions.find(s=>s.sftpId==='sftp-1').transfer.pct===68,'transfer remains unchanged');
  click({execDisconnectConn:'conn-1'});
  assert(!state().connections.some(c=>c.connId==='conn-1')&&!state().sftpSessions.some(s=>s.connId==='conn-1'),'whole disconnect removes consumers');
});
test('tunnel form validation, save vs start, and copy format',()=>{
  click({openHostTunnels:'1'});
  assert(device().route==='tunnels','opens tunnels route');
  action('new-tunnel-rule');
  assert(device().route==='tunnel-form','opens tunnel form');
  const tunInput=(f,v)=>event('input',{tunnelField:f},v,'[data-tunnel-field]');
  tunInput('bindPort','70000');
  action('save-tunnel-only');
  assert(device().route==='tunnel-form' && device().tunnelForm.bindPortInvalid,'invalid port stays on form');
  tunInput('bindHost','0.0.0.0');
  tunInput('bindPort','8888');
  action('save-tunnel-only');
  assert(device().tunnelForm.bindHostInvalid,'non-loopback requires explicit allowLan');
  click({tunnelType:'dynamic'});
  assert(device().tunnelForm.bindHost==='127.0.0.1','dynamic forces loopback');
  tunInput('bindPort','1081');
  action('save-tunnel-only');
  assert(device().route==='tunnels','valid dynamic rule saves');
  const saved=state().tunnelRules.find(r=>r.bindPort===1081);
  assert(saved && !state().tunnelInstances.some(ti=>ti.ruleId===saved.id),'save-only must not auto-start');
});
test('tunnel multi-connection pick, starting/running/failed/warning states',()=>{
  const extraConn=t.createLiveConnection(state().hosts.find(h=>h.id===1));
  click({openHostTunnels:'1'});
  click({startTunnel:'tun-2'});
  assert(device().sheet?.type==='tunnelpickconn','multi-conn host must ask user to pick connection');
  click({pickTunnelConn:extraConn.connId,pickTunnelRule:'tun-2'});
  const inst=state().tunnelInstances.find(ti=>ti.ruleId==='tun-2');
  assert(inst && inst.connId===extraConn.connId && inst.state==='starting','selected conn starts tunnel');
  t.settleStartingTunnel(inst.instId,state().tunnelRules.find(r=>r.id==='tun-2'));
  assert(inst.state==='running','settles into running');
  const tunInput=(f,v)=>event('input',{tunnelField:f},v,'[data-tunnel-field]');
  action('new-tunnel-rule');
  tunInput('bindPort','80');
  tunInput('targetPort','3000');
  action('save-tunnel-start');
  const failInst=state().tunnelInstances.find(ti=>ti.ruleId===state().tunnelRules[0].id);
  t.settleStartingTunnel(failInst.instId,state().tunnelRules[0]);
  assert(failInst.state==='failed' && failInst.error.includes('占用'),'port 80 triggers occupied failure');
  action('new-tunnel-rule');
  tunInput('bindPort','5433');
  tunInput('targetPort','5432');
  action('save-tunnel-start');
  const warnInst=state().tunnelInstances.find(ti=>ti.ruleId===state().tunnelRules[0].id);
  t.settleStartingTunnel(warnInst.instId,state().tunnelRules[0]);
  assert(warnInst.state==='running' && warnInst.warning.includes('不可达'),'listening warns when target unreachable');
});
test('tunnel connection ownership, disconnect, manual restart, and delete confirm',()=>{
  t.closeTerminalSession(101);
  click({closeSftp:'sftp-1'});
  assert(state().connections.some(c=>c.connId==='conn-1'),'running tunnel retains conn-1 after terminal and SFTP close');
  t.markConnectionDisconnected('conn-1');
  const t1=state().tunnelInstances.find(ti=>ti.instId==='tinst-1');
  assert(t1.state==='disconnected','SSH disconnect stops running tunnel');
  click({openConnTunnels:'conn-1',openHostTunnels:'1'});
  click({startTunnel:'tun-1'});
  assert(state().connections.find(c=>c.connId==='conn-1').state==='disconnected','Start must not reconnect SSH');
  click({reconnectConn:'conn-1'});
  assert(state().connections.find(c=>c.connId==='conn-1').state==='connected','conn-1 reconnects');
  assert(t1.state==='disconnected','reconnect must NOT auto-resume tunnel');
  click({openConnTunnels:'conn-1',openHostTunnels:'1'});
  click({startTunnel:'tun-1'});
  t.settleStartingTunnel(t1.instId,state().tunnelRules.find(r=>r.id==='tun-1'));
  assert(t1.state==='running','manual restart succeeds');
  click({deleteTunnel:'tun-1'});
  assert(device().sheet?.type==='tunneldelete','deleting running tunnel requires confirmation');
  click({confirmDeleteTunnel:'tun-1'});
  assert(!state().tunnelRules.some(r=>r.id==='tun-1') && !state().tunnelInstances.some(ti=>ti.ruleId==='tun-1'),'confirmed delete stops and removes rule');
});

const hopInput = (field, value) => event('input', { hopField: field }, value, '[data-hop-field]');

test('multi-hop creation mixes saved snapshot (single-hop only, no password echo) and custom IPv6 hop, reorders, removes, saves, and reopens identically', () => {
  const initialHostCount = state().hosts.length;
  action('open-new-form');
  input('name', 'core-ledger-db');
  input('host', '10.99.0.5');
  input('port', '2220');
  input('user', 'ledger');
  click({ selectFormKey: 'k1' });

  action('open-jump-chain');
  assert(device().route === 'jump-chain', 'opens jump chain editor');
  assert(!grid.innerHTML.includes('发起第一跳 TCP 与 SSH 握手') && !grid.innerHTML.includes('不经过跳板机转发'), '0-hop chain omits redundant explanatory subtitles');
  action('open-pick-saved-hop');
  assert(device().sheet?.type === 'hoppick', 'opens saved host picker sheet');
  // Host #8 itself has a 2-hop proxyChain and saved password: picking #8 must add ONLY #8 itself and never echo plaintext password
  click({ pickSavedHop: '8' });
  assert(device().form.proxyChain.length === 1, 'picking multi-hop host adds only that single node');
  assert(device().form.proxyChain[0].host === '10.0.12.88' && device().form.proxyChain[0].password === '' && device().form.proxyChain[0].ephemeralPassword === '', 'snapshot copies endpoint without echoing password');

  // Add custom inline IPv6 hop with separate port
  action('open-new-custom-hop');
  assert(device().route === 'hop-form', 'opens custom hop form');
  hopInput('name', 'ipv6-edge');
  hopInput('host', '[2001:db8::a1]');
  hopInput('port', '70000');
  action('confirm-hop-form');
  assert(device().route === 'hop-form' && device().hopForm.portError.includes('65535'), 'invalid hop port blocks confirm');
  hopInput('port', '2222');
  hopInput('user', 'bastion');
  click({ hopAuth: 'password' });
  click({ action: 'set-hop-password-entry', ask: 'true' });
  action('confirm-hop-form');
  assert(device().route === 'jump-chain' && device().form.proxyChain.length === 2, 'custom IPv6 hop added to chain');
  assert(state().hosts.length === initialHostCount, 'custom hop is not forced into saved hosts list');

  // Open hop menu and reorder custom IPv6 hop to Hop 1, then add & remove a temporary 3rd hop via hopmenu
  click({ hopMenu: '1' });
  assert(device().sheet?.type === 'hopmenu' && device().sheet?.hopIdx === 1, 'opens hopmenu sheet for Hop 2');
  click({ hopMove: '-1', hopIdx: '1' });
  assert(device().sheet === null && device().form.proxyChain[0].host === '2001:db8::a1' && device().form.proxyChain[1].host === '10.0.12.88', 'reorder via hopmenu updates sequence and closes sheet');
  action('open-pick-saved-hop');
  click({ pickSavedHop: '1' });
  assert(device().form.proxyChain.length === 3, 'third hop appended');
  click({ hopMenu: '2' });
  assert(device().sheet?.type === 'hopmenu' && device().sheet?.hopIdx === 2, 'opens hopmenu sheet for Hop 3');
  click({ hopRemove: '2' });
  assert(device().sheet === null && device().form.proxyChain.length === 2, 'remove via hopmenu removes hop and closes sheet');

  action('close-jump-chain');
  action('save-host-only');
  assert(device().route === 'hosts' && state().hosts.length === initialHostCount + 1, 'saves new multi-hop target host');
  const created = state().hosts[0];
  assert(created.jumpHostId === null && Array.isArray(created.proxyChain) && created.proxyChain.length === 2, 'persists ordered SavedProxyHop[]');

  // Reopen and verify exact sequence, separate ports, users, and auth types
  click({ editHost: String(created.id) });
  assert(device().form.proxyChain.length === 2, 'reopened form restores 2 hops');
  assert(device().form.proxyChain[0].host === '2001:db8::a1' && device().form.proxyChain[0].port === '2222' && device().form.proxyChain[0].user === 'bastion' && device().form.proxyChain[0].auth === 'password', 'Hop 1 restored identically');
  assert(device().form.proxyChain[1].host === '10.0.12.88' && device().form.proxyChain[1].port === '22' && device().form.proxyChain[1].keepExistingPassword === true, 'Hop 2 restored identically');
});

test('empty saved hosts picker renders empty state and switches cleanly to custom hop', () => {
  for (const id of state().hosts.map((h) => h.id)) {
    click({ deleteHost: String(id) });
  }
  assert(state().hosts.length === 0, 'all saved hosts removed');
  action('open-new-form');
  action('open-jump-chain');
  action('open-pick-saved-hop');
  assert(device().sheet?.type === 'hoppick' && grid.innerHTML.includes('暂无可作为跳点的已保存主机'), 'empty saved hosts state shown');
  action('switch-hoppick-to-custom');
  assert(device().sheet === null && device().route === 'hop-form', 'switches directly to custom hop form');
});

test('SavedProxyHop snapshot stays isolated when origin host is renamed/edited/deleted, while legacy jumpHostId blocks broken/self/cycle references without direct fallback', () => {
  // Modify and then delete Host #2 (hk-edge-gw)
  click({ editHost: '2' });
  input('name', 'mutated-gw');
  input('host', '198.51.100.99');
  input('port', '2200');
  action('save-host-only');
  const h8AfterEdit = state().hosts.find((h) => h.id === 8);
  assert(h8AfterEdit.proxyChain[0].host === '203.0.113.8' && h8AfterEdit.proxyChain[0].port === 22022 && h8AfterEdit.proxyChain[0].name === 'hk-edge-gw', 'editing origin host #2 does not mutateSavedProxyHop on #8');

  click({ deleteHost: '2' });
  assert(h8AfterEdit.proxyChain[0].host === '203.0.113.8', 'deleting origin host #2 leaves #8 SavedProxyHop intact');
  click({ connectHost: '8' });
  assert(state().connections.some((c) => c.hostId === 8 && c.state === 'connected' && c.viaChain.length === 2), '#8 still connects through its self-contained 2-hop snapshot');

  // Legacy Host #3 (jumpHostId: 2, proxyChain: null): close existing conn-3 first, then try connecting #3
  click({ execDisconnectConn: 'conn-3' });
  const connCountBefore = state().connections.length;
  click({ connectHost: '3' });
  assert(device().sheet?.type === 'jumperror' && state().connections.length === connCountBefore, 'missing legacy jumpHostId blocks connect instead of falling back to direct');
  click({ editHostChain: '3' });
  assert(device().route === 'jump-chain' && device().form.legacyJumpError?.errorType === 'missing', 'repair action opens jump-chain with missing-hop alert');
  action('close-jump-chain');
  action('save-host-only');
  assert(device().route === 'form' && device().form.jumpError.includes('已删除'), 'cannot silently save broken legacy jump without explicit resolution');
  action('open-jump-chain');
  action('clear-legacy-jump-error');
  action('close-jump-chain');
  action('save-host-only');
  assert(device().route === 'hosts' && state().hosts.find((h) => h.id === 3).jumpHostId === null, 'explicit switch to direct resolves broken legacy jump');

  // Legacy self-reference and cycle checks
  const h1 = state().hosts.find((h) => h.id === 1);
  const h6 = state().hosts.find((h) => h.id === 6);
  click({ execDisconnectConn: 'conn-1' });
  h1.proxyChain = null;
  h1.jumpHostId = 1;
  click({ connectHost: '1' });
  assert(device().sheet?.type === 'jumperror' && device().sheet.errorInfo.errorType === 'self', 'self-referencing jumpHostId is blocked');
  action('close-overlay');
  h1.jumpHostId = 6;
  h6.proxyChain = null;
  h6.jumpHostId = 1;
  click({ connectHost: '1' });
  assert(device().sheet?.type === 'jumperror' && device().sheet.errorInfo.errorType === 'cycle', 'cyclic jumpHostId chain is blocked');
});

test('sequential per-hop trust & auth, hop-scoped password persistence, and cancel stopping downstream hops', () => {
  action('open-new-form');
  input('name', 'deep-vault');
  input('host', '10.77.0.9');
  input('port', '22');
  input('user', 'vault');
  click({ authMode: 'password' });
  click({ action: 'set-password-entry', ask: 'true' });

  action('open-jump-chain');
  // Hop 1: untrusted + password (ask)
  action('open-new-custom-hop');
  hopInput('name', 'hop1-entry');
  hopInput('host', '198.51.100.11');
  hopInput('port', '22');
  hopInput('user', 'jump1');
  click({ hopAuth: 'password' });
  click({ action: 'set-hop-password-entry', ask: 'true' });
  action('confirm-hop-form');

  // Hop 2: untrusted + 2-round KBI
  action('open-new-custom-hop');
  hopInput('name', 'hop2-otp');
  hopInput('host', '198.51.100.12');
  hopInput('port', '2222');
  hopInput('user', 'jump2');
  click({ hopAuth: 'kbd' });
  action('confirm-hop-form');
  action('close-jump-chain');

  action('save-and-connect');
  const savedVault = state().hosts[0];
  // Step 1: Hop 1 TOFU
  assert(device().sheet?.type === 'tofu' && device().sheet.stepTag.includes('第 1/3 步 · 第 1 跳'), 'prompts TOFU for Hop 1 first');
  // Cancel on Hop 1 must halt immediately without touching Hop 2 or Target
  action('close-overlay');
  assert(!state().knownHosts.some((k) => k.host === '198.51.100.12' || k.host === '10.77.0.9'), 'cancel on Hop 1 never reaches Hop 2 or Target');
  assert(!state().connections.some((c) => c.hostId === savedVault.id), 'cancel creates no connection');

  // Retry connect and walk all 3 steps sequentially
  click({ connectHost: String(savedVault.id) });
  click({ tofuChoice: 'save' });
  assert(device().sheet?.type === 'pwprompt' && device().sheet.isHop === true && device().sheet.stepTag.includes('第 1 跳'), 'prompts password for Hop 1');
  action('toggle-conn-save-pw');
  sheetInput('[data-conn-password-input]', {}, 'hop1-secret');
  action('confirm-conn-password');
  assert(savedVault.proxyChain[0].hasSavedPassword === true && savedVault.hasSavedPassword === false, 'saving Hop 1 password scopes strictly to Hop 1, leaving target untouched');

  // Step 2: Hop 2 TOFU + 2-round KBI
  assert(device().sheet?.type === 'tofu' && device().sheet.stepTag.includes('第 2/3 步 · 第 2 跳'), 'advances to Hop 2 TOFU');
  click({ tofuChoice: 'save' });
  assert(device().sheet?.type === 'kbi' && device().sheet.stepTag.includes('第 2 跳'), 'prompts KBI for Hop 2');
  sheetInput('[data-kbi-input]', { kbiInput: 'v0' }, 'ldap-ok');
  action('submit-kbi-round');
  sheetInput('[data-kbi-input]', { kbiInput: 'code' }, '654321');
  action('submit-kbi-round');

  // Step 3: Target TOFU + Target password (not saved)
  assert(device().sheet?.type === 'tofu' && device().sheet.stepTag.includes('第 3/3 步 · 目标主机'), 'advances to Target TOFU');
  click({ tofuChoice: 'save' });
  assert(device().sheet?.type === 'pwprompt' && device().sheet.isHop === false, 'prompts password for Target');
  sheetInput('[data-conn-password-input]', {}, 'target-secret');
  action('confirm-conn-password');

  const conn = state().connections.find((c) => c.hostId === savedVault.id);
  assert(conn && conn.state === 'connected' && conn.viaChain.length === 2 && conn.viaChain[0].name === 'hop1-entry' && conn.viaChain[1].name === 'hop2-otp', 'creates live connection with ordered 2-hop viaChain');
});

test('pinpoints unreachable, auth failure, forwarding denied, and fingerprint mismatch per node while preserving form draft', () => {
  // Prepare knownHosts for deterministic test hops so we isolate exact failure categories
  click({ editHost: '8' });
  action('open-jump-chain');

  // 1) 2nd-hop unreachable (:2299) -> Hop 1 passes, Hop 2 fails with 到不了这一跳, Target stays pending
  click({ editHop: '1' });
  hopInput('port', '2299');
  action('confirm-hop-form');
  action('test-form-connection');
  assert(device().sheet?.type === 'chainresult' && device().sheet.failKind === 'unreachable' && device().sheet.failCategory === '到不了这一跳', 'pinpoints 到不了这一跳');
  assert(device().sheet.failedHopIndex === 1 && device().sheet.steps[0].state === 'done' && device().sheet.steps[1].state === 'failed' && device().sheet.steps[2].state === 'pending', 'Hop 1 done, Hop 2 failed, Target pending');
  click({ editFailedHop: '1', failedHostId: '8' });
  assert(device().route === 'hop-form' && device().hopForm.editingHopIdx === 1 && device().form.proxyChain.length === 2, 'edit-failed-hop opens Hop 2 with full chain draft intact');

  // 2) 2nd-hop server auth rejected (user = baduser) -> 这一跳认证失败
  hopInput('port', '2222');
  hopInput('user', 'baduser');
  action('confirm-hop-form');
  action('test-form-connection');
  assert(device().sheet?.type === 'chainresult' && device().sheet.failKind === 'auth' && device().sheet.failCategory === '这一跳认证失败' && device().sheet.failedHopIndex === 1, 'pinpoints 2nd-hop 这一跳认证失败');
  assert(device().sheet.steps[2].state === 'pending', 'Target never runs when Hop 2 auth fails');
  action('close-overlay');

  // 3) 1st-hop forwarding denied (host contains nofwd) -> 这一跳无法通往下一处
  click({ editHop: '1' });
  hopInput('user', 'ops');
  action('confirm-hop-form');
  click({ editHop: '0' });
  hopInput('host', 'nofwd.bastion.internal');
  action('confirm-hop-form');
  action('test-form-connection');
  click({ tofuChoice: 'once' });
  assert(device().sheet?.type === 'chainresult' && device().sheet.failKind === 'forward' && device().sheet.failCategory === '这一跳无法通往下一处' && device().sheet.failedHopIndex === 0, 'pinpoints Hop 1 这一跳无法通往下一处');
  assert(device().sheet.steps[1].state === 'pending' && device().sheet.steps[2].state === 'pending', 'Hop 2 and Target never run when Hop 1 refuses direct-tcpip');
  action('close-overlay');

  // 4) Target failure after 2 valid hops -> Hop 1 & Hop 2 done, Target fails with 这一跳认证失败
  click({ editHop: '0' });
  hopInput('host', '203.0.113.8');
  action('confirm-hop-form');
  action('close-jump-chain');
  input('user', 'baduser');
  action('test-form-connection');
  assert(device().sheet?.type === 'chainresult' && device().sheet.failCategory === '这一跳认证失败' && device().sheet.failedHopIndex === -1, 'pinpoints Target auth failure');
  assert(device().sheet.steps[0].state === 'done' && device().sheet.steps[1].state === 'done' && device().sheet.steps[2].state === 'failed', 'both hops passed before Target failed');
  click({ action: 'edit-failed-target', failedHostId: '8' });
  assert(device().route === 'form' && device().form.proxyChain.length === 2, 'edit-failed-target returns to form preserving 2-hop chain');

  // 5) Hop fingerprint mismatch blocks at that hop
  const kh = state().knownHosts.find((k) => k.host === '10.12.0.2' && k.port === 2222);
  kh.fp = 'SHA256:0000000000000000000000000000000000000000000';
  input('user', 'researcher');
  action('test-form-connection');
  assert(device().sheet?.type === 'mismatch' && device().sheet.stepTag.includes('第 2/3 步 · 第 2 跳'), 'fingerprint mismatch on Hop 2 blocks at Hop 2');
  action('close-overlay');
});

test('lightweight test-connection verifies full multi-hop trust and auth without opening terminal or creating online connection', () => {
  const beforeConns = state().connections.length;
  const beforeTerms = state().sessions.length;
  click({ editHost: '8' });
  // Remove Hop 2 from knownHosts so we prove test-connection still enforces host trust!
  const khIdx = state().knownHosts.findIndex((k) => k.host === '10.12.0.2' && k.port === 2222);
  if (khIdx >= 0) state().knownHosts.splice(khIdx, 1);

  action('test-form-connection');
  assert(device().sheet?.type === 'tofu' && device().sheet.stepTag.includes('第 2 跳'), 'test-connection never bypasses known_hosts verification');
  click({ tofuChoice: 'once' });
  assert(device().sheet?.type === 'chainresult' && device().sheet.ok === true && device().sheet.isTest === true, 'test-connection reports pass sheet');
  assert(device().sheet.steps.length === 3 && device().sheet.steps.every((s) => s.state === 'done'), 'all 3 steps verified');
  assert(state().connections.length === beforeConns && state().sessions.length === beforeTerms && device().route === 'form', 'creates zero live connections or terminal sessions');

  // Testing a changed hop must not update credentials on the old endpoint.
  action('close-overlay');
  const savedHop = state().hosts.find((h) => h.id === 8).proxyChain[0];
  click({ editHop: '0' });
  hopInput('host', 'bastion.example.test');
  click({ hopAuth: 'password' });
  click({ action: 'set-hop-password-entry', ask: 'false' });
  hopInput('password', 'fixture-pass');
  action('toggle-hop-save-password');
  action('confirm-hop-form');
  action('test-form-connection');
  assert(device().sheet?.type === 'tofu', 'the unsaved endpoint needs its own trust decision');
  click({ tofuChoice: 'once' });
  click({ tofuChoice: 'once' });
  assert(device().sheet?.type === 'chainresult' && device().sheet.ok, 'the unsaved path still tests successfully');
  assert(savedHop.host === '203.0.113.8' && savedHop.authType === 'key' && !savedHop.hasSavedPassword, 'the password for the draft endpoint does not change the saved hop');
});

test('SSH, SFTP, and Port Forwarding share target multi-hop connection without borrowing jump host session, and upstream jump drop requires manual tunnel/transfer restart', () => {
  // Open standalone session directly to jump host #2 (hk-edge-gw)
  click({ connectHost: '2' });
  const jumpStandaloneConn = state().connections.find((c) => c.hostId === 2 && c.state === 'connected');
  assert(jumpStandaloneConn, 'standalone connection to jump host #2 established');

  // Open SFTP to multi-hop host #8 (whose Hop 1 is 203.0.113.8:22022)
  click({ openSftpHost: '8' });
  const targetConn = state().connections.find((c) => c.hostId === 8 && c.state === 'connected');
  assert(targetConn && targetConn.connId !== jumpStandaloneConn.connId && targetConn.viaChain.length === 2, 'target SFTP establishes its own 2-hop connection and never borrows standalone jump connection');
  const sf8 = state().sftpSessions.find((s) => s.hostId === 8 && s.connId === targetConn.connId);
  assert(sf8, 'SFTP attached to target multi-hop connection');
  sf8.transfer = { dir: '↓', name: 'weights.safetensors', pct: 55, speed: '12.4 MB/s', interrupted: false };

  // Open SSH terminal and a tunnel on #8 -> both reuse targetConn!
  const connCountBeforeTerm = state().connections.length;
  click({ connectHost: '8' });
  assert(state().connections.length === connCountBeforeTerm, 'SSH terminal reuses live target multi-hop connection');
  const term8 = state().sessions.find((s) => s.hostId === 8 && s.connId === targetConn.connId);
  assert(term8, 'terminal attached to targetConn');

  click({ openConnTunnels: targetConn.connId, openHostTunnels: '8' });
  action('new-tunnel-rule');
  const tunInput = (f, v) => event('input', { tunnelField: f }, v, '[data-tunnel-field]');
  tunInput('name', 'TensorBoard');
  tunInput('bindPort', '6006');
  tunInput('targetPort', '6006');
  action('save-tunnel-start');
  const tunInst = state().tunnelInstances.find((ti) => ti.connId === targetConn.connId);
  t.settleStartingTunnel(tunInst.instId, state().tunnelRules.find((r) => r.id === tunInst.ruleId));
  assert(tunInst.state === 'running', 'tunnel runs over multi-hop targetConn');

  // Simulate upstream jump host drop from terminal
  click({ enterSession: String(term8.sid) });
  action('sim-jump-disconnect');
  assert(targetConn.state === 'disconnected' && targetConn.disconnectReason.includes('hk-edge-gw'), 'upstream jump drop disconnects targetConn with jump attribution');
  assert(jumpStandaloneConn.state === 'connected', 'independent standalone jump connection is separate runtime instance');
  assert(tunInst.state === 'disconnected' && sf8.transfer.interrupted === true, 'downstream tunnel stops and active SFTP transfer marks interrupted');

  // Reconnect targetConn -> re-runs chain, keeps tunnel & transfer unresumed until explicit user action
  click({ reconnectConn: targetConn.connId });
  assert(targetConn.state === 'connected' && targetConn.disconnectReason === '', 'targetConn reconnected through 2-hop chain');
  assert(tunInst.state === 'disconnected' && sf8.transfer.interrupted === true, 'reconnect does not auto-resume tunnel or SFTP transfer');
});

test('terminal highlight layers toggle independently and semantic defaults to OFF', () => {
  click({ tab: 'settings' });
  action('open-highlight-settings');
  assert(device().route === 'highlights', 'navigated to highlight settings');
  const hl = state().highlightSettings;
  assert(hl.rulesEnabled === true && hl.semanticEnabled === false, 'rules enabled and semantic defaults to false');
  const initialCount = hl.rules.length;
  assert(initialCount >= 3, 'seed rules exist in prototype');

  action('toggle-hl-rules');
  assert(hl.rulesEnabled === false && hl.rules.length === initialCount && hl.semanticEnabled === false, 'disabling rules keeps saved rules and leaves semantic untouched');

  action('toggle-hl-semantic');
  assert(hl.semanticEnabled === true && hl.rulesEnabled === false, 'enabling semantic leaves rulesEnabled false');

  click({ hlScheme: 'conservative' });
  assert(hl.semanticScheme === 'conservative', 'semantic scheme switches to conservative');

  action('toggle-hl-rules');
  action('toggle-hl-semantic');
  assert(hl.rulesEnabled === true && hl.semanticEnabled === false, 'both layers toggle cleanly back');
});

test('highlight rule form validates keyword vs Rust-safe regex and preserves saved rule on invalid cancel', () => {
  click({ tab: 'settings' });
  action('open-highlight-settings');
  const hlInput = (f, v) => event('input', { hlField: f }, v, '[data-hl-field]');

  // Test keyword literal dot & non-word-boundary matching via renderHighlightedLineHTML
  action('new-highlight-rule');
  assert(device().route === 'highlight-form', 'opened new highlight rule form');
  hlInput('label', 'Literal Dot');
  hlInput('pattern', '10.0');
  action('confirm-highlight-rule');
  assert(device().route === 'highlights', 'valid keyword rule saved');
  const literalRule = state().highlightSettings.rules[0];
  assert(literalRule.isRegex === false && literalRule.preserveBackground === true, 'keyword rule keeps preserveBackground=true default');

  // Verify keyword '.' does NOT match '10X0' and matches substring '10.0' inside '10.0.4.99'
  const lineNoMatch = t.renderHighlightedLineHTML('10X0', [], state().highlightSettings);
  assert(!lineNoMatch.includes('hl-seg'), 'keyword dot is literal and does not match 10X0');
  const lineMatch = t.renderHighlightedLineHTML('host=10.0.4.99', [], state().highlightSettings);
  assert(lineMatch.includes('hl-seg') && lineMatch.includes('10.0'), 'keyword matches substring without word boundaries');

  // Edit that rule with invalid regexes and ensure save is blocked without overwriting saved pattern
  click({ editHlRule: literalRule.id });
  click({ hlRegex: 'true' });

  hlInput('pattern', '');
  action('confirm-highlight-rule');
  assert(device().route === 'highlight-form' && device().highlightForm.error.length > 0, 'empty pattern blocked');

  hlInput('pattern', 'a'.repeat(513));
  action('confirm-highlight-rule');
  assert(device().route === 'highlight-form' && device().highlightForm.error.includes('512'), 'pattern > 512 chars blocked');

  hlInput('pattern', '[unclosed');
  action('confirm-highlight-rule');
  assert(device().route === 'highlight-form' && device().highlightForm.error.length > 0, 'invalid regex syntax blocked');

  hlInput('pattern', '.*');
  action('confirm-highlight-rule');
  assert(device().route === 'highlight-form' && device().highlightForm.error.length > 0, 'empty-matching regex blocked');

  hlInput('pattern', '(?=ERROR)E');
  action('confirm-highlight-rule');
  assert(device().route === 'highlight-form' && device().highlightForm.error.length > 0, 'lookaround regex blocked for Rust compatibility');

  action('cancel-highlight-form');
  assert(device().route === 'highlights' && literalRule.pattern === '10.0' && literalRule.isRegex === false, 'cancelling invalid edit preserves previous saved rule');

  // Valid regex that matches 0 lines in preview is still valid and saveable
  action('new-highlight-rule');
  click({ hlRegex: 'true' });
  hlInput('pattern', 'ZXCVBNM_[0-9]+');
  action('confirm-highlight-rule');
  assert(device().route === 'highlights' && state().highlightSettings.rules.some((r) => r.pattern === 'ZXCVBNM_[0-9]+'), 'zero-match valid regex saves cleanly');
});

test('highlight priority reorder, logical_line CJK+EN matching, and ANSI preservation over semantic coloring', () => {
  click({ tab: 'settings' });
  action('open-highlight-settings');
  const cfg = state().highlightSettings;

  // Initially 'ERROR timeout' (rule-1) is above 'ERROR' (rule-2)
  const sampleConflict = '20:04:12 ERROR timeout waiting for upstream 10.0.4.99:5432';
  const htmlBefore = t.renderHighlightedLineHTML(sampleConflict, [], cfg);
  assert(htmlBefore.includes('ERROR timeout'), 'higher priority ERROR timeout matches full span first');

  // Move 'ERROR' (hr-2) up so it has higher priority than 'ERROR timeout'
  click({ hlMenu: 'hr-2' });
  assert(device().sheet?.type === 'hlrulemenu', 'opened rule menu sheet');
  click({ hlMove: '-1', hlId: 'hr-2' });
  assert(cfg.rules[0].id === 'hr-2', 'hr-2 moved to top priority');
  const htmlAfter = t.renderHighlightedLineHTML(sampleConflict, [], cfg);
  assert(!htmlAfter.includes('>ERROR timeout<') && htmlAfter.includes('>ERROR<'), 'when ERROR is higher priority, overlapping ERROR timeout is skipped while non-overlapping matches still apply');

  // logical_line bilingual CJK+EN rule highlights whole line
  action('new-highlight-rule');
  const hlInput = (f, v) => event('input', { hlField: f }, v, '[data-hl-field]');
  hlInput('label', '连接超时整行');
  hlInput('pattern', '连接池超时');
  click({ hlScope: 'logical_line' });
  action('confirm-highlight-rule');
  const cjkLine = '20:04:13 WARN  连接池超时 retrying gateway hk-edge-02 (142ms) 请检查路由';
  const cjkHtml = t.renderHighlightedLineHTML(cjkLine, [], cfg);
  assert(cjkHtml.includes('hl-seg') && cjkHtml.includes(`>${cjkLine}<`), 'logical_line rule marks entire bilingual CJK+EN line');

  // Semantic coloring ON: explicit ANSI spans are NOT overwritten, unstyled text gets semantic spans
  action('toggle-hl-semantic');
  const mixedAnsi = t.renderHighlightedLineHTML('oxide-api    Up 6 days   10.0.4.99:5432', [{ start: 13, end: 22, cls: 't-green' }], cfg);
  assert(mixedAnsi.includes('<span class="t-green">Up 6 days</span>'), 'explicit ANSI green span preserved untouched');
  assert(mixedAnsi.includes('<span class="t-blue">10.0.4.99:5432</span>'), 'unstyled IPv4 gets semantic coloring when semanticEnabled is true');
});

test('terminal session temporary highlight override stays isolated, resets cleanly, and links to global rules without dropping SSH', () => {
  const sid = 101;
  click({ enterSession: String(sid) });
  assert(device().route === 'terminal', 'entered terminal session 101');
  const sess = state().sessions.find((s) => s.sid === sid);
  const connIdBefore = sess.connId;
  const globalRulesBefore = state().highlightSettings.rulesEnabled;
  const globalSemanticBefore = state().highlightSettings.semanticEnabled;

  // Open terminal more menu -> highlights
  action('toggle-more-pop');
  action('open-term-highlights');
  assert(device().sheet?.type === 'highlightsession', 'opened terminal highlight session override sheet');

  // Toggle session-only rules & semantic
  action('toggle-session-hl-rules');
  action('toggle-session-hl-semantic');
  assert(sess.highlightOverride !== null, 'session override created');
  assert(sess.highlightOverride.rulesEnabled === !globalRulesBefore, 'session rules toggled independently');
  assert(sess.highlightOverride.semanticEnabled === !globalSemanticBefore, 'session semantic toggled independently');
  assert(state().highlightSettings.rulesEnabled === globalRulesBefore && state().highlightSettings.semanticEnabled === globalSemanticBefore, 'global defaults remain untouched');

  // Reset session override
  action('reset-session-hl-override');
  assert(sess.highlightOverride === null, 'session override cleared back to global default');

  // Jump to global rules from terminal sheet and return without closing session
  action('open-highlights-from-terminal');
  assert(device().route === 'highlights' && device().highlightReturnRoute === 'terminal', 'navigated to global highlights from terminal');
  action('close-highlights');
  assert(device().route === 'terminal' && sess.connId === connIdBefore, 'returned cleanly to terminal without closing session or changing connection');
});

if(failures)process.exitCode=1;
