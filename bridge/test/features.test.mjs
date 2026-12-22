// Tests for uploads, the queue endpoint, attachment capability and the
// permission scopes of the newer control actions.
// Run with: node --test bridge/test/*.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn, spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { createUploadStore, sanitizeFileName, sanitizeMime, MAX_UPLOAD_BYTES } from '../uploads.mjs';
import { SLASH_COMMANDS, parseSlashText, findSlashCommand, slashSlug } from '../adapters/bionic.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const BRIDGE = path.resolve(HERE, '..', 'bridge.mjs');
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

async function startGateway({ harness, env = {}, provision = true }) {
  const port = await freePort();
  const home = env.POCKETHARNESS_HOME || fs.mkdtempSync(path.join(os.tmpdir(), 'pocketharness-feat-'));
  const child = spawn(process.execPath, [BRIDGE, '--port', String(port), '--host', '127.0.0.1', '--harness', harness], {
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
    token: null, headers: hdr, body: { id: req.requestId, scopes: ['view', 'send', 'models', 'admin'], remember: true },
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

test('slash commands: parsing typed text and matching built-in commands', () => {
  assert.equal(SLASH_COMMANDS.length, 7);
  assert.deepEqual(SLASH_COMMANDS.map((c) => c.keyword), ['/compact', '/archive', '/fork', '/review', '/rename', '/create-skill', '/install-skill']);

  assert.deepEqual(parseSlashText('/compact'), { key: 'compact', args: '' });
  assert.deepEqual(parseSlashText('  /rename  My chat  '), { key: 'rename', args: 'My chat' });
  assert.deepEqual(parseSlashText('/code-review'), { key: 'code-review', args: '' });
  assert.equal(parseSlashText('/usr/bin is broken'), null);
  assert.equal(parseSlashText('hello /compact'), null);
  assert.equal(parseSlashText('/'), null);
  assert.equal(parseSlashText(''), null);

  assert.equal(findSlashCommand('/compact').id, 'compact');
  assert.equal(findSlashCommand('compact').id, 'compact');
  assert.equal(findSlashCommand('Compact').id, 'compact');
  assert.equal(findSlashCommand('Rename Session').id, 'rename');
  assert.equal(findSlashCommand('/code-review').id, 'code-review');
  assert.equal(findSlashCommand('/review').id, 'code-review');
  assert.equal(findSlashCommand('install-skill').id, 'install-skill');
  assert.equal(findSlashCommand('/nope'), null);
  assert.equal(slashSlug('Rename Session'), 'rename-session');
  assert.equal(slashSlug('/Create  Skill'), 'create-skill');
  assert.equal(findSlashCommand('rename').mode, 'dialog');
  assert.equal(findSlashCommand('compact').mode, 'direct');
});

test('upload store: save, read, sanitize, remove, cleanup', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'ph-uploads-'));
  const store = createUploadStore(dir);

  const meta = store.save(Buffer.from('hello'), '../weird/name?.txt', 'text/plain; charset=utf-8');
  assert.match(meta.id, /^[a-f0-9]{24}$/);
  assert.equal(meta.name, '_weird_name_.txt');
  assert.equal(meta.size, 5);
  assert.equal(meta.mime, 'text/plain');
  assert.ok(fs.existsSync(path.join(dir, `${meta.id}.bin`)));
  assert.ok(fs.existsSync(path.join(dir, `${meta.id}.json`)));

  const got = store.get(meta.id);
  assert.equal(got.name, '_weird_name_.txt');
  assert.equal(got.size, 5);
  assert.equal(fs.readFileSync(got.path, 'utf8'), 'hello');

  assert.equal(store.get('../../etc/passwd'), null);
  assert.equal(store.get('0'.repeat(24)), null);
  assert.equal(store.remove('../../etc/passwd'), false);

  const old = new Date(Date.now() - 2 * 24 * 60 * 60 * 1000);
  fs.utimesSync(path.join(dir, `${meta.id}.bin`), old, old);
  fs.utimesSync(path.join(dir, `${meta.id}.json`), old, old);
  assert.equal(store.cleanup(), 2);
  assert.equal(store.get(meta.id), null);
  assert.deepEqual(fs.readdirSync(dir), []);

  const fresh = store.save(Buffer.from('x'), 'a.png', 'image/png');
  assert.equal(store.remove(fresh.id), true);
  assert.equal(store.get(fresh.id), null);
  assert.equal(store.cleanup(), 0);

  assert.equal(MAX_UPLOAD_BYTES, 25 * 1024 * 1024);
  assert.equal(sanitizeFileName(''), 'file');
  assert.equal(sanitizeFileName('...hidden'), 'hidden');
  assert.equal(sanitizeFileName('a\u0000b\nc'), 'abc');
  assert.ok(sanitizeFileName('x'.repeat(300) + '.txt').length <= 120);
  assert.ok(sanitizeFileName('x'.repeat(300) + '.txt').endsWith('.txt'));
  assert.equal(sanitizeMime('bad mime'), 'application/octet-stream');
  assert.equal(sanitizeMime('IMAGE/PNG'), 'image/png');
});

test('Gateway: uploads, queue and new control actions are capability- and scope-gated', async () => {
  const home = fs.mkdtempSync(path.join(os.tmpdir(), 'pocketharness-feat-'));
  const g = await startGateway({ harness: 'cli', env: { POCKETHARNESS_HOME: home } });
  try {
    // capabilities of a harness without queue/attachments/shellMode
    const h = await api(g.base, 'GET', '/api/health');
    for (const cap of ['queue', 'attachments', 'shellMode']) assert.ok(!h.data.harness.capabilities.includes(cap));

    // queue endpoint degrades gracefully
    const q = await api(g.base, 'GET', '/api/projects/no-project/sessions/s1/queue');
    assert.equal(q.status, 200);
    assert.deepEqual(q.data, { ok: true, supported: false, items: [] });

    // new control actions answer not_supported instead of failing hard
    for (const action of ['queue_remove', 'queue_edit', 'queue_steer', 'queue_send_now']) {
      const r = await api(g.base, 'POST', `/api/control/${action}`, { body: { projectId: 'no-project', sessionId: 's1', queuedUserTurnId: 'x' } });
      assert.equal(r.data.ok, false, action);
      assert.equal(r.data.error, 'not_supported', action);
    }
    const sm = await api(g.base, 'POST', '/api/control/shell_mode', { body: { projectId: 'no-project', sessionId: 's1', mode: 'allowAll' } });
    assert.equal(sm.data.ok, false);
    assert.equal(sm.data.error, 'not_supported');

    // slash commands: a harness without them reports supported:false / not_supported
    const sc = await api(g.base, 'GET', '/api/control/slash-commands?projectId=no-project&sessionId=s1');
    assert.equal(sc.status, 200);
    assert.deepEqual(sc.data, { ok: true, supported: false, commands: [] });
    const scRun = await api(g.base, 'POST', '/api/control/slash_command', { body: { projectId: 'no-project', sessionId: 's1', command: 'compact' } });
    assert.equal(scRun.status, 200);
    assert.equal(scRun.data.ok, false);
    assert.equal(scRun.data.error, 'not_supported');
    const scPost = await api(g.base, 'POST', '/api/control/slash-commands', { body: {} });
    assert.equal(scPost.status, 405);

    // uploads on a harness without attachments
    const up = await fetch(`${g.base}/api/uploads`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${g.token}`, 'Content-Type': 'text/plain', 'X-File-Name': 'a.txt' },
      body: 'hello',
    });
    assert.equal(up.status, 400);
    const upJson = await up.json();
    assert.equal(upJson.error.code, 'not_supported');
    assert.deepEqual(fs.readdirSync(path.join(home, 'uploads')), []);

    // device token with view-only scope
    spawnSync(process.execPath, [BRIDGE, '--set-password', 'secret-1214'], {
      env: { ...process.env, POCKETHARNESS_HOME: home },
      encoding: 'utf8',
    });
    let r = await api(g.base, 'POST', '/api/auth/request', { token: null, body: { password: 'secret-1214', deviceName: 'Phone' } });
    const req1 = r.data;
    await api(g.base, 'POST', '/api/admin/approve', {
      token: null, headers: { 'X-PocketHarness-Admin': '1' }, body: { id: req1.requestId, scopes: ['view'], remember: false },
    });
    r = await api(g.base, 'POST', '/api/auth/poll', { token: null, body: req1 });
    const viewToken = r.data.token;
    assert.ok(viewToken);

    // view scope: can read the queue, cannot upload, cannot change shell mode
    assert.equal((await api(g.base, 'GET', '/api/projects/no-project/sessions/s1/queue', { token: viewToken })).status, 200);
    const upDenied = await fetch(`${g.base}/api/uploads`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${viewToken}`, 'Content-Type': 'text/plain', 'X-File-Name': 'a.txt' },
      body: 'hello',
    });
    assert.equal(upDenied.status, 403);
    assert.equal((await upDenied.json()).error.code, 'insufficient_scope');
    // view-only: no slash command list either
    const scDenied = await api(g.base, 'GET', '/api/control/slash-commands?projectId=no-project&sessionId=s1', { token: viewToken });
    assert.equal(scDenied.status, 403);
    assert.equal(scDenied.data.error.code, 'insufficient_scope');
    let denied = await api(g.base, 'POST', '/api/control/shell_mode', { token: viewToken, body: { projectId: 'no-project', sessionId: 's1', mode: 'off' } });
    assert.equal(denied.status, 403);
    assert.equal(denied.data.error.code, 'insufficient_scope');
    assert.ok(denied.data.error.message.includes('"admin"'));

    // device with view+send: upload passes the scope check, hits the capability gate
    r = await api(g.base, 'POST', '/api/auth/request', { token: null, body: { password: 'secret-1214', deviceName: 'Phone 2' } });
    const req2 = r.data;
    await api(g.base, 'POST', '/api/admin/approve', {
      token: null, headers: { 'X-PocketHarness-Admin': '1' }, body: { id: req2.requestId, scopes: ['view', 'send'], remember: false },
    });
    r = await api(g.base, 'POST', '/api/auth/poll', { token: null, body: req2 });
    const sendToken = r.data.token;
    const upSend = await fetch(`${g.base}/api/uploads`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${sendToken}`, 'Content-Type': 'text/plain', 'X-File-Name': 'a.txt' },
      body: 'hello',
    });
    assert.equal(upSend.status, 400);
    assert.equal((await upSend.json()).error.code, 'not_supported');
    // send scope is still not admin: shell mode stays forbidden
    denied = await api(g.base, 'POST', '/api/control/shell_mode', { token: sendToken, body: { projectId: 'no-project', sessionId: 's1', mode: 'off' } });
    assert.equal(denied.status, 403);
    assert.equal(denied.data.error.code, 'insufficient_scope');

    // queue actions with send scope reach the capability gate (not 403)
    const qr = await api(g.base, 'POST', '/api/control/queue_remove', { token: sendToken, body: { projectId: 'no-project', sessionId: 's1', queuedUserTurnId: 'x' } });
    assert.equal(qr.status, 200);
    assert.equal(qr.data.error, 'not_supported');
    // send scope can ask for slash commands: reaches the capability gate, not 403
    const scSend = await api(g.base, 'GET', '/api/control/slash-commands?projectId=no-project&sessionId=s1', { token: sendToken });
    assert.equal(scSend.status, 200);
    assert.equal(scSend.data.supported, false);
  } finally {
    await stopGateway(g);
  }
});
