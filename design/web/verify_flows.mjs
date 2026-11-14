import fs from 'node:fs';
import vm from 'node:vm';

const appJs = fs.readFileSync(new URL('./app.js', import.meta.url), 'utf8');
const html = fs.readFileSync(new URL('./index.html', import.meta.url), 'utf8');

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
const wrapped = `${appJs}
;globalThis.__test = {
  getState: () => ({ hosts, knownHosts, sshKeys, connections, sessions, sftpSessions, devices, hostGroups, tunnelRules, tunnelInstances }),
  closeTerminalSession,
  markConnectionDisconnected,
  createLiveConnection,
  settleStartingTunnel,
  makeFormFromHost,
  makeDefaultForm,
  resetAll
};`;

vm.runInContext(wrapped, ctx);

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
  assert(!/自动接入\s*tmux|重连\s*tmux|Secure Enclave|Face ID|导入桌面\s*\.oxide|oxideimport/i.test(appJs),'removed features must stay absent');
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
if(failures)process.exitCode=1;
