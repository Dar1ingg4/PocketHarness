// End-to-end tests for the PocketHarness gateway + harness adapters.
// Run with: node --test bridge/test/
import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn, spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { startMockOpenAi } from './mock-openai.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const BRIDGE = path.resolve(HERE, '..', 'bridge.mjs');
const MOCK_CLI = path.join(HERE, 'mock-cli.mjs');
const TEST_CLIENT_ID = 'a1b2c3d4e5f60718293a4b5c6d7e8f90';
const defaultTokens = new Map(); // gateway base URL -> provisioned device token
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

function freePort() {
  return new Promise((resolve, reject) => {
    const s = http.createServer();
    s.on('error', reject);
    s.listen(0, '127.0.0.1', () => {
      const p = s.address().port;
      s.close(() => resolve(p));
    });
  });
}

async function startGateway({ harness, extraArgs = [], env = {}, provision = true }) {
  const port = await freePort();
  const home = env.POCKETHARNESS_HOME || fs.mkdtempSync(path.join(os.tmpdir(), 'pocketharness-test-'));
  const args = [BRIDGE, '--port', String(port), '--host', '127.0.0.1', '--harness', harness, ...extraArgs];
  const child = spawn(process.execPath, args, {
    env: { ...process.env, POCKETHARNESS_HOME: home, ...env },
    stdio: ['ignore', 'pipe', 'pipe'],
  });
  let out = '';
  child.stdout.on('data', (c) => { out += c.toString(); });
  child.stderr.on('data', (c) => { out += c.toString(); });
  const base = `http://127.0.0.1:${port}`;
  const started = Date.now();
  while (Date.now() - started < 8000) {
    try {
      const r = await fetch(`${base}/api/auth/info`);
      if (r.ok) {
        const g = { child, base, home, port, log: () => out, token: null };
        if (provision) g.token = await provisionDevice(base);
        return g;
      }
    } catch {}
    if (child.exitCode !== null) throw new Error(`gateway exited early (${child.exitCode}): ${out}`);
    await sleep(100);
  }
  child.kill();
  throw new Error(`gateway did not start: ${out}`);
}

// There is no master-token login anymore: every test device is paired through
// the real flow (password -> request -> approve on the PC -> remembered device).
async function provisionDevice(base) {
  const hdr = { 'X-PocketHarness-Admin': '1' };
  let r = await api(base, 'POST', '/api/admin/password', { token: null, headers: hdr, body: { password: 'secret-1214' } });
  if (r.status !== 200) throw new Error('could not set password: ' + JSON.stringify(r));
  r = await api(base, 'POST', '/api/auth/request', {
    token: null, body: { password: 'secret-1214', deviceName: 'Test runner', platform: 'test', clientId: TEST_CLIENT_ID },
  });
  if (r.status !== 200) throw new Error('could not request access: ' + JSON.stringify(r));
  const req = r.data;
  r = await api(base, 'POST', '/api/admin/approve', {
    token: null, headers: hdr, body: { id: req.requestId, scopes: ['view', 'send', 'models', 'admin', 'userFiles', 'hostFiles'], remember: true },
  });
  if (r.status !== 200) throw new Error('could not approve: ' + JSON.stringify(r));
  r = await api(base, 'POST', '/api/auth/poll', { token: null, body: req });
  if (r.status !== 200 || !r.data.token) throw new Error('could not get the device token: ' + JSON.stringify(r));
  defaultTokens.set(base, r.data.token);
  return r.data.token;
}

function stopGateway(g) {
  return new Promise((resolve) => {
    if (g.child.exitCode !== null) return resolve();
    let done = false;
    const fin = () => { if (!done) { done = true; resolve(); } };
    g.child.once('exit', fin);
    try { g.child.kill(); } catch {}
    setTimeout(() => { try { g.child.kill('SIGKILL'); } catch {} fin(); }, 1500).unref();
  });
}

async function api(base, method, p, { body, token, headers = {} } = {}) {
  const h = { ...headers };
  const tok = token === undefined ? defaultTokens.get(base) : token;
  if (tok) h.Authorization = `Bearer ${tok}`;
  if (body !== undefined) h['Content-Type'] = 'application/json';
  const r = await fetch(base + p, { method, headers: h, body: body !== undefined ? JSON.stringify(body) : undefined });
  let j = null;
  try { j = await r.json(); } catch {}
  return { status: r.status, data: j };
}

async function waitForBlocks(base, sid, pred, timeoutMs = 8000) {
  const started = Date.now();
  let last = null;
  while (Date.now() - started < timeoutMs) {
    last = await api(base, 'GET', `/api/projects/no-project/sessions/${sid}/blocks?limit=60`);
    const blocks = (last.data && last.data.blocks) || [];
    if (pred(blocks)) return blocks;
    await sleep(100);
  }
  throw new Error(`blocks condition not met; last: ${JSON.stringify(last)}`);
}

test('OpenAI-compatible adapter: chat round-trip, models, model switch, interrupt, errors', async () => {
  const mock = await startMockOpenAi();
  const g = await startGateway({
    harness: 'openai',
    extraArgs: ['--openai-base', `http://127.0.0.1:${mock.port}/v1`],
  });
  try {
    const h = await api(g.base, 'GET', '/api/health');
    assert.equal(h.status, 200);
    assert.equal(h.data.app, 'pocketharness-gateway');
    assert.equal(h.data.harness.id, 'openai');
    assert.ok(h.data.harness.capabilities.includes('send'));
    assert.ok(!h.data.harness.capabilities.includes('approvals'));
    assert.equal(h.data.server.reachable, true);
    assert.deepEqual(h.data.adapters.map((a) => a.id).sort(), ['antigravity', 'auto', 'bionic', 'claude', 'cli', 'codex', 'deepseek', 'gemini', 'openai', 'opencode', 'qwen']);

    const hs = await api(g.base, 'GET', '/api/harness');
    assert.equal(hs.data.id, 'openai');

    const proj = await api(g.base, 'GET', '/api/projects');
    assert.equal(proj.data.projects.length, 1);
    assert.equal(proj.data.projects[0].id, 'no-project');

    const nc = await api(g.base, 'POST', '/api/control/new_chat', { body: {} });
    assert.equal(nc.data.ok, true);
    const sid = nc.data.sessionId;
    assert.ok(sid);

    const pr = await api(g.base, 'POST', '/api/control/prompt', {
      body: { projectId: 'no-project', sessionId: sid, text: 'Hello adapter' },
    });
    assert.equal(pr.data.ok, true);

    const blocks = await waitForBlocks(g.base, sid, (bs) => bs.some((b) => b.kind === 'assistant'));
    assert.equal(blocks[0].kind, 'user');
    assert.equal(blocks[0].text, 'Hello adapter');
    const asst = blocks.find((b) => b.kind === 'assistant');
    assert.ok(asst.segments.some((s) => s.type === 'reasoning' && s.text.includes('Mock reasoning')));
    assert.ok(asst.segments.find((s) => s.type === 'text').text.includes('Mock reply to: Hello adapter'));
    assert.equal(blocks.length, 2);

    // "head" unchanged shortcut
    const last = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}`);
    assert.equal(last.data.totalEntries, 2);
    const unch = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}/blocks?head=${last.data.headEntryId}`);
    assert.equal(unch.data.unchanged, true);

    const sess = await api(g.base, 'GET', '/api/projects/no-project/sessions?includeTransient=1');
    const meta = sess.data.sessions.find((s) => s.id === sid);
    assert.equal(meta.title, 'Hello adapter');
    assert.equal(meta.status, 'idle');

    // models + model switch
    const models = await api(g.base, 'GET', `/api/control/models?projectId=no-project&sessionId=${sid}`);
    assert.equal(models.data.ok, true);
    assert.deepEqual(models.data.models.map((m) => m.name), ['mock-deepseek', 'mock-qwen']);
    const setm = await api(g.base, 'POST', '/api/control/model', { body: { sessionId: sid, name: 'mock-qwen' } });
    assert.equal(setm.data.ok, true);
    const models2 = await api(g.base, 'GET', `/api/control/models?projectId=no-project&sessionId=${sid}`);
    assert.equal(models2.data.models.find((m) => m.name === 'mock-qwen').selected, true);

    // upstream error becomes an error block
    await api(g.base, 'POST', '/api/control/prompt', { body: { sessionId: sid, text: 'please fail' } });
    const failed = await waitForBlocks(g.base, sid, (bs) => bs.some((b) => b.kind === 'error'));
    assert.ok(failed.find((b) => b.kind === 'error').message.includes('500'));

    // interrupt while working
    const slow = await api(g.base, 'POST', '/api/control/prompt', { body: { sessionId: sid, text: 'slow job' } });
    assert.equal(slow.data.ok, true);
    await sleep(200);
    const st = await api(g.base, 'GET', '/api/control/status');
    assert.equal(st.data.ui.composer.primaryLabel, 'Interrupt');
    assert.equal(st.data.ui.composer.sessionId, sid);
    // a prompt sent while working waits in the queue
    assert.ok(h.data.harness.capabilities.includes('queue'));
    assert.ok(h.data.harness.capabilities.includes('attachments'));
    const busy = await api(g.base, 'POST', '/api/control/prompt', { body: { sessionId: sid, text: 'one more' } });
    assert.equal(busy.data.ok, true);
    assert.equal(busy.data.queued, true);
    const qid = busy.data.queuedUserTurnId;
    let q = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}/queue`);
    assert.equal(q.data.items.length, 1);
    assert.equal(q.data.items[0].text, 'one more');
    assert.equal(q.data.items[0].id, qid);
    // queue_edit changes the queued text
    let qe = await api(g.base, 'POST', '/api/control/queue_edit', { body: { sessionId: sid, queuedUserTurnId: qid, text: 'one more edited' } });
    assert.equal(qe.data.ok, true);
    q = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}/queue`);
    assert.equal(q.data.items[0].text, 'one more edited');
    // queue_steer flag round-trip
    qe = await api(g.base, 'POST', '/api/control/queue_steer', { body: { sessionId: sid, queuedUserTurnId: qid, steering: true } });
    assert.equal(qe.data.steering, true);
    const intr = await api(g.base, 'POST', '/api/control/interrupt', { body: { sessionId: sid } });
    assert.equal(intr.data.ok, true);
    const after = await waitForBlocks(g.base, sid, (bs) => bs.some((b) => b.kind === 'interrupted'));
    assert.ok(after.some((b) => b.kind === 'interrupted'));
    // a Stop leaves the queue waiting for the user
    await sleep(150);
    q = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}/queue`);
    assert.equal(q.data.items.length, 1);
    // remove drops the queued item
    const qr = await api(g.base, 'POST', '/api/control/queue_remove', { body: { sessionId: sid, queuedUserTurnId: qid } });
    assert.equal(qr.data.ok, true);
    q = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}/queue`);
    assert.equal(q.data.items.length, 0);

    // the queue runs automatically after the current turn finishes
    await api(g.base, 'POST', '/api/control/prompt', { body: { sessionId: sid, text: 'slow 400' } });
    await sleep(80);
    const qp = await api(g.base, 'POST', '/api/control/prompt', { body: { sessionId: sid, text: 'after slow' } });
    assert.equal(qp.data.queued, true);
    const pumped = await waitForBlocks(g.base, sid, (bs) => bs.some((b) => b.kind === 'assistant' && (b.segments || []).some((x) => String(x.text || '').includes('Mock reply to: after slow'))), 8000);
    assert.ok(pumped);
    q = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}/queue`);
    assert.equal(q.data.items.length, 0);

    // queue_send_now aborts the running turn and sends the picked item right away
    await api(g.base, 'POST', '/api/control/prompt', { body: { sessionId: sid, text: 'slow 5000' } });
    await sleep(100);
    const sn = await api(g.base, 'POST', '/api/control/prompt', { body: { sessionId: sid, text: 'send me now' } });
    assert.equal(sn.data.queued, true);
    const ssp = await api(g.base, 'POST', '/api/control/queue_send_now', { body: { sessionId: sid, queuedUserTurnId: sn.data.queuedUserTurnId } });
    assert.equal(ssp.data.ok, true);
    const nowBlocks = await waitForBlocks(g.base, sid, (bs) => bs.some((b) => b.kind === 'assistant' && (b.segments || []).some((x) => String(x.text || '').includes('Mock reply to: send me now'))), 4000);
    assert.ok(nowBlocks);

    // capabilities gate unsupported actions
    const ans = await api(g.base, 'POST', '/api/control/answer', { body: { sessionId: sid, label: 'Yes' } });
    assert.equal(ans.data.ok, false);
    assert.equal(ans.data.error, 'not_supported');
    const ev = await api(g.base, 'POST', '/api/control/eval', { body: { expression: '1+1' } });
    assert.equal(ev.data.ok, false);
    assert.equal(ev.data.error, 'not_supported');
    const rs = await api(g.base, 'POST', '/api/control/reasoning', { body: { sessionId: sid, level: 'high' } });
    assert.equal(rs.data.error, 'not_supported');
  } finally {
    await stopGateway(g);
    mock.server.close();
  }
});

test('CLI adapter: prompt via stdin, failed command, interrupt, no models', async () => {
  const cliCmd = `"${process.execPath}" "${MOCK_CLI}"`;
  const g = await startGateway({ harness: 'cli', extraArgs: ['--cli-command', cliCmd] });
  try {
    const h = await api(g.base, 'GET', '/api/health');
    assert.equal(h.data.harness.id, 'cli');
    assert.equal(h.data.cli.configured, true);
    assert.ok(h.data.harness.capabilities.includes('send'));
    assert.ok(!h.data.harness.capabilities.includes('models'));

    const nc = await api(g.base, 'POST', '/api/control/new_chat', { body: {} });
    const sid = nc.data.sessionId;

    await api(g.base, 'POST', '/api/control/prompt', { body: { sessionId: sid, text: 'ping' } });
    let blocks = await waitForBlocks(g.base, sid, (bs) => bs.some((b) => b.kind === 'assistant'));
    assert.equal(blocks.find((b) => b.kind === 'assistant').segments[0].text, 'CLI reply to: ping');

    await api(g.base, 'POST', '/api/control/prompt', { body: { sessionId: sid, text: 'please fail' } });
    blocks = await waitForBlocks(g.base, sid, (bs) => bs.some((b) => b.kind === 'error'));
    const err = blocks.find((b) => b.kind === 'error');
    assert.equal(err.errorCode, 'command_failed');
    assert.ok(err.message.includes('mock cli failure'));

    const slow = await api(g.base, 'POST', '/api/control/prompt', { body: { sessionId: sid, text: 'slow job' } });
    assert.equal(slow.data.ok, true);
    await sleep(200);
    const st = await api(g.base, 'GET', '/api/control/status');
    assert.equal(st.data.ui.composer.primaryLabel, 'Interrupt');
    const intr = await api(g.base, 'POST', '/api/control/interrupt', { body: { sessionId: sid } });
    assert.equal(intr.data.ok, true);
    blocks = await waitForBlocks(g.base, sid, (bs) => bs.some((b) => b.kind === 'interrupted'));
    assert.ok(blocks.some((b) => b.kind === 'interrupted'));

    const models = await api(g.base, 'GET', '/api/control/models');
    assert.equal(models.data.ok, false);
    assert.equal(models.data.error, 'not_supported');
  } finally {
    await stopGateway(g);
  }
});

test('Gateway access: password, pending request, scopes, admin header, remember, revoke', async () => {
  const home = fs.mkdtempSync(path.join(os.tmpdir(), 'pocketharness-auth-'));
  const g = await startGateway({ harness: 'cli', env: { POCKETHARNESS_HOME: home }, provision: false });
  try {
    // 1. no password set yet
    let info = await api(g.base, 'GET', '/api/auth/info', { token: null });
    assert.equal(info.data.passwordSet, false);
    let r = await api(g.base, 'POST', '/api/auth/request', { token: null, body: { password: 'x', deviceName: 'Test Phone' } });
    assert.equal(r.status, 409);
    assert.equal(r.data.error.code, 'password_not_set');

    // 2. set the password with the CLI (the running gateway reloads access.json)
    const sp = spawnSync(process.execPath, [BRIDGE, '--set-password', 'secret-1214'], {
      env: { ...process.env, POCKETHARNESS_HOME: home },
      encoding: 'utf8',
    });
    assert.equal(sp.status, 0, sp.stderr);
    info = await api(g.base, 'GET', '/api/auth/info', { token: null });
    assert.equal(info.data.passwordSet, true);

    // 3. wrong password / right password
    r = await api(g.base, 'POST', '/api/auth/request', { token: null, body: { password: 'nope', deviceName: 'Test Phone' } });
    assert.equal(r.status, 401);
    assert.equal(r.data.error.code, 'bad_password');
    r = await api(g.base, 'POST', '/api/auth/request', { token: null, body: { password: 'secret-1214', deviceName: 'Test Phone', platform: 'android' } });
    assert.equal(r.status, 200);
    const { requestId, pollToken } = r.data;

    r = await api(g.base, 'POST', '/api/auth/poll', { token: null, body: { requestId, pollToken } });
    assert.equal(r.data.status, 'pending');

    // 4. admin API needs the local header (or master / admin device)
    r = await api(g.base, 'POST', '/api/admin/approve', { token: null, body: { id: requestId, scopes: ['view'], remember: false } });
    assert.equal(r.status, 401);
    r = await api(g.base, 'POST', '/api/admin/approve', {
      token: null, headers: { 'X-Bionic-Admin': '1' }, body: { id: requestId, scopes: ['view'], remember: false },
    });
    assert.equal(r.status, 401, 'old header must not work');
    r = await api(g.base, 'POST', '/api/admin/approve', {
      token: null, headers: { 'X-PocketHarness-Admin': '1' }, body: { id: requestId, scopes: ['view'], remember: false },
    });
    assert.equal(r.status, 200);
    assert.deepEqual(r.data.scopes, ['view']);

    // 5. device token via poll
    r = await api(g.base, 'POST', '/api/auth/poll', { token: null, body: { requestId, pollToken } });
    assert.equal(r.data.status, 'approved');
    assert.ok(r.data.token.startsWith('phd_'));
    const devToken = r.data.token;

    // 6. scopes are enforced
    const me = await api(g.base, 'GET', '/api/auth/me', { token: devToken });
    assert.equal(me.data.isMaster, false);
    assert.deepEqual(me.data.scopes, ['view']);
    assert.equal((await api(g.base, 'GET', '/api/projects', { token: devToken })).status, 200);
    const denied = await api(g.base, 'POST', '/api/control/new_chat', { token: devToken, body: {} });
    assert.equal(denied.status, 403);
    assert.equal(denied.data.error.code, 'insufficient_scope');
    assert.equal((await api(g.base, 'GET', '/api/admin/overview', { token: devToken })).status, 403);

    // 7. admin overview shows the session-only device; admin page is loopback-only
    const ov = await api(g.base, 'GET', '/api/admin/overview', { token: null, headers: { 'X-PocketHarness-Admin': '1' } });
    assert.equal(ov.status, 200);
    const dev = ov.data.devices.find((d) => d.name === 'Test Phone');
    assert.ok(dev);
    assert.equal(dev.remembered, false);
    const page = await fetch(`${g.base}/admin`);
    assert.equal(page.status, 200);
    assert.ok((await page.text()).includes('PocketHarness'));

    // 8. remember=true persists in access.json (hashed token), revoke kills the token
    r = await api(g.base, 'POST', '/api/auth/request', { token: null, body: { password: 'secret-1214', deviceName: 'Tablet' } });
    const req2 = r.data;
    await api(g.base, 'POST', '/api/admin/approve', {
      token: null, headers: { 'X-PocketHarness-Admin': '1' }, body: { id: req2.requestId, scopes: ['view', 'send'], remember: true },
    });
    r = await api(g.base, 'POST', '/api/auth/poll', { token: null, body: req2 });
    const tabToken = r.data.token;
    const raw = fs.readFileSync(path.join(home, 'access.json'), 'utf8');
    assert.ok(!raw.includes(tabToken), 'plaintext device token must not be stored');
    assert.ok(raw.includes('Tablet'));
    const ov2 = await api(g.base, 'GET', '/api/admin/overview', { token: null, headers: { 'X-PocketHarness-Admin': '1' } });
    const tab = ov2.data.devices.find((d) => d.name === 'Tablet');
    assert.equal(tab.remembered, true);
    const rev = await api(g.base, 'POST', '/api/admin/revoke', {
      token: null, headers: { 'X-PocketHarness-Admin': '1' }, body: { id: tab.id },
    });
    assert.equal(rev.status, 200);
    assert.equal((await api(g.base, 'GET', '/api/projects', { token: tabToken })).status, 401);
  } finally {
    await stopGateway(g);
  }
});

test('OpenAI-compatible adapter: image attachments become vision parts, text is inlined, previews are served', async () => {
  const mock = await startMockOpenAi();
  const home = fs.mkdtempSync(path.join(os.tmpdir(), 'ph-openai-att-'));
  const hostDir = fs.mkdtempSync(path.join(os.tmpdir(), 'ph-openai-host-'));
  const png = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==', 'base64');
  fs.writeFileSync(path.join(hostDir, 'pic.png'), png);
  fs.writeFileSync(path.join(hostDir, 'notes.txt'), 'hello host notes');
  const g = await startGateway({
    harness: 'openai',
    extraArgs: ['--openai-base', `http://127.0.0.1:${mock.port}/v1`],
    env: { POCKETHARNESS_HOME: home, POCKETHARNESS_HOST_ROOTS: hostDir },
  });
  try {
    const nc = await api(g.base, 'POST', '/api/control/new_chat', { body: {} });
    const sid = nc.data.sessionId;

    // upload from the phone: pointer upload + host file attachments
    const upRes = await fetch(`${g.base}/api/uploads`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${g.token}`, 'Content-Type': 'text/plain', 'X-File-Name': 'phone.txt' },
      body: 'text from the phone',
    });
    assert.equal(upRes.status, 200);
    const up = (await upRes.json()).upload;

    const pr = await api(g.base, 'POST', '/api/control/prompt', {
      body: {
        sessionId: sid,
        text: 'Look at these',
        attachments: [{ id: up.id }, { hostPath: path.join(hostDir, 'pic.png') }, { hostPath: path.join(hostDir, 'notes.txt') }],
      },
    });
    assert.equal(pr.data.ok, true, JSON.stringify(pr.data));

    const blocks = await waitForBlocks(g.base, sid, (bs) => bs.some((b) => b.kind === 'assistant'));
    const user = blocks.find((b) => b.kind === 'user');
    assert.equal(user.text, 'Look at these');
    assert.equal(user.chips.length, 3);
    assert.deepEqual(user.chips.map((c) => c.name), ['phone.txt', 'pic.png', 'notes.txt']);
    assert.equal(user.images.length, 1);
    assert.equal(user.images[0].mime, 'image/png');
    assert.ok(user.images[0].url.startsWith('/api/projects/no-project/files/'), user.images[0].url);

    // the image preview is served by the gateway with the right mime
    const imgRes = await fetch(`${g.base}${user.images[0].url}`, { headers: { Authorization: `Bearer ${g.token}` } });
    assert.equal(imgRes.status, 200);
    assert.equal(imgRes.headers.get('content-type'), 'image/png');
    assert.deepEqual(Buffer.from(await imgRes.arrayBuffer()), png);

    // the model got vision content parts and the inlined text files
    assert.equal(mock.requests.length, 1);
    const msgs = mock.requests[0].messages;
    const lastUser = msgs[msgs.length - 1];
    assert.ok(Array.isArray(lastUser.content));
    const imageParts = lastUser.content.filter((p) => p.type === 'image_url');
    assert.equal(imageParts.length, 1);
    assert.ok(imageParts[0].image_url.url.startsWith('data:image/png;base64,'));
    assert.equal(Buffer.from(imageParts[0].image_url.url.split(',')[1], 'base64').length, png.length);
    const allText = lastUser.content.filter((p) => p.type === 'text').map((p) => p.text).join('\n');
    assert.ok(allText.includes('text from the phone'), allText);
    assert.ok(allText.includes('hello host notes'), allText);
    assert.ok(allText.includes('Look at these'), allText);

    // the upload was consumed: the user storage is empty again
    const uf = await api(g.base, 'GET', '/api/user-files');
    assert.deepEqual(uf.data.files, []);
  } finally {
    await stopGateway(g);
    mock.server.close();
  }
});
