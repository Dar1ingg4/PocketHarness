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
import { SLASH_COMMANDS, parseSlashText, findSlashCommand, slashSlug, billingPayload } from '../adapters/bionic.mjs';
import { listHostDir, readHostFile, hostMime } from '../hostfiles.mjs';
import { ALL_SCOPES } from '../auth.mjs';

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

async function startGateway({ harness, extraArgs = [], env = {}, provision = true }) {
  const port = await freePort();
  const home = env.POCKETHARNESS_HOME || fs.mkdtempSync(path.join(os.tmpdir(), 'pocketharness-feat-'));
  const child = spawn(process.execPath, [BRIDGE, '--port', String(port), '--host', '127.0.0.1', '--harness', harness, ...extraArgs], {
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

  // User storage keeps files for a week.
  const listed = store.list();
  assert.equal(listed.length, 1);
  assert.equal(listed[0].id, meta.id);
  assert.equal(listed[0].name, '_weird_name_.txt');
  assert.equal(listed[0].size, 5);
  assert.equal(listed[0].mime, 'text/plain');
  assert.ok(listed[0].createdAt > 0);
  const twoDays = new Date(Date.now() - 2 * 24 * 60 * 60 * 1000);
  fs.utimesSync(path.join(dir, `${meta.id}.bin`), twoDays, twoDays);
  fs.utimesSync(path.join(dir, `${meta.id}.json`), twoDays, twoDays);
  assert.equal(store.cleanup(), 0);
  assert.equal(store.get(meta.id) !== null, true);
  const old = new Date(Date.now() - 8 * 24 * 60 * 60 * 1000);
  fs.utimesSync(path.join(dir, `${meta.id}.bin`), old, old);
  fs.utimesSync(path.join(dir, `${meta.id}.json`), old, old);
  assert.equal(store.cleanup(), 2);
  assert.equal(store.get(meta.id), null);
  assert.deepEqual(fs.readdirSync(dir), []);
  assert.deepEqual(store.list(), []);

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
  // The OpenAI-compatible adapter has queue, attachments and files, but no shell mode or projects.
  const g = await startGateway({ harness: 'openai', extraArgs: ['--openai-base', 'http://127.0.0.1:9/v1'], env: { POCKETHARNESS_HOME: home } });
  try {
    const h = await api(g.base, 'GET', '/api/health');
    for (const cap of ['queue', 'attachments', 'files']) assert.ok(h.data.harness.capabilities.includes(cap), cap);
    for (const cap of ['shellMode', 'moveSession', 'createProject', 'approvals', 'slashCommands']) assert.ok(!h.data.harness.capabilities.includes(cap), cap);

    // the queue endpoint needs a real chat
    const q = await api(g.base, 'GET', '/api/projects/no-project/sessions/s1/queue');
    assert.equal(q.status, 404);
    assert.equal(q.data.error.code, 'not_found');

    // queue actions reach the adapter and fail with not_found for an unknown chat
    for (const action of ['queue_remove', 'queue_edit', 'queue_steer', 'queue_send_now']) {
      const r = await api(g.base, 'POST', `/api/control/${action}`, { body: { projectId: 'no-project', sessionId: 's1', queuedUserTurnId: 'x' } });
      assert.equal(r.status, 404, action);
      assert.equal(r.data.error.code, 'not_found', action);
    }
    const sm = await api(g.base, 'POST', '/api/control/shell_mode', { body: { projectId: 'no-project', sessionId: 's1', mode: 'allowAll' } });
    assert.equal(sm.data.ok, false);
    assert.equal(sm.data.error, 'not_supported');

    // moving chats between projects and creating projects are Bionic-only for now
    const mv = await api(g.base, 'POST', '/api/control/move_session', { body: { projectId: 'no-project', sessionId: 's1', targetProjectId: 'p2' } });
    assert.equal(mv.status, 200);
    assert.equal(mv.data.ok, false);
    assert.equal(mv.data.error, 'not_supported');
    const cp = await api(g.base, 'POST', '/api/control/create_project', { body: { name: 'New project' } });
    assert.equal(cp.status, 200);
    assert.equal(cp.data.ok, false);
    assert.equal(cp.data.error, 'not_supported');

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

    // the OpenAI-compatible adapter accepts uploads (attachments capability)
    const up = await fetch(`${g.base}/api/uploads`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${g.token}`, 'Content-Type': 'text/plain', 'X-File-Name': 'a.txt' },
      body: 'hello',
    });
    assert.equal(up.status, 200);
    const upJson = await up.json();
    assert.equal(upJson.ok, true);
    assert.equal(upJson.upload.name, 'a.txt');
    assert.equal(fs.readdirSync(path.join(home, 'uploads')).length, 2); // data + meta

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
    assert.equal((await api(g.base, 'GET', '/api/projects/no-project/sessions/s1/queue', { token: viewToken })).status, 404);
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
    // view-only cannot move chats or create projects ("send" scope)
    for (const [action, body] of [['move_session', { projectId: 'no-project', sessionId: 's1', targetProjectId: 'p2' }], ['create_project', { name: 'New project' }]]) {
      denied = await api(g.base, 'POST', `/api/control/${action}`, { token: viewToken, body });
      assert.equal(denied.status, 403, action);
      assert.equal(denied.data.error.code, 'insufficient_scope', action);
      assert.ok(denied.data.error.message.includes('"send"'), action);
    }

    // device with view+send: sending tasks is allowed, but uploading needs its own "userFiles" permission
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
    assert.equal(upSend.status, 403);
    assert.equal((await upSend.json()).error.code, 'insufficient_scope');
    const upSendBody = await (await fetch(`${g.base}/api/uploads`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${sendToken}`, 'Content-Type': 'text/plain', 'X-File-Name': 'a.txt' },
      body: 'hello',
    })).json();
    assert.ok(String(upSendBody.error.message).includes('userFiles'));
    // send scope is still not admin: shell mode stays forbidden
    denied = await api(g.base, 'POST', '/api/control/shell_mode', { token: sendToken, body: { projectId: 'no-project', sessionId: 's1', mode: 'off' } });
    assert.equal(denied.status, 403);
    assert.equal(denied.data.error.code, 'insufficient_scope');

    // queue actions with send scope reach the adapter (not 403, not insufficient_scope)
    const qr = await api(g.base, 'POST', '/api/control/queue_remove', { token: sendToken, body: { projectId: 'no-project', sessionId: 's1', queuedUserTurnId: 'x' } });
    assert.equal(qr.status, 404);
    assert.equal(qr.data.error.code, 'not_found');
    // send scope may manage chats/projects: reaches the capability gate, not 403
    const mvSend = await api(g.base, 'POST', '/api/control/move_session', { token: sendToken, body: { projectId: 'no-project', sessionId: 's1', targetProjectId: 'p2' } });
    assert.equal(mvSend.status, 200);
    assert.equal(mvSend.data.error, 'not_supported');
    const cpSend = await api(g.base, 'POST', '/api/control/create_project', { token: sendToken, body: { name: 'New project' } });
    assert.equal(cpSend.status, 200);
    assert.equal(cpSend.data.error, 'not_supported');
    // send scope can ask for slash commands: reaches the capability gate, not 403
    const scSend = await api(g.base, 'GET', '/api/control/slash-commands?projectId=no-project&sessionId=s1', { token: sendToken });
    assert.equal(scSend.status, 200);
    assert.equal(scSend.data.supported, false);
  } finally {
    await stopGateway(g);
  }
});

test('billing: plan and usage limits are normalised, nothing secret is exposed', () => {
  const raw = {
    ownerKey: 'user:secret-owner:key:deadbeef',
    billingContext: { type: 'personal' },
    payload: {
      generatedAtIso: '2026-12-22T09:31:34.764Z',
      links: { viewPlansUrl: 'https://lmstudio.ai/plans', managePlanUrl: 'https://lmstudio.ai/settings/plan', getMoreCreditsUrl: 'https://lmstudio.ai/credits' },
      plan: { name: 'Bionic+', monthlyPriceMicrodollars: '20000000', managementUrl: 'https://lmstudio.ai/settings/plan' },
      showCredits: false,
      balanceMicrodollars: null,
      limits: [
        {
          category: 'base',
          modelIdentifier: null,
          weekly: { limitMicrocredits: '10000', remainingMicrocredits: '7330', remainingBasisPoints: 7330, resetsAtIso: '2026-12-28T00:00:00.000Z', canFundNextRequest: true },
        },
        {
          category: null,
          modelIdentifier: 'deepseek-ai/DeepSeek-V4.1-Flash',
          fiveHour: { limitMicrocredits: '500', remainingMicrocredits: '100', remainingBasisPoints: 2000, resetsAtIso: '2026-12-22T12:00:00.000Z', canFundNextRequest: false },
          weekly: { limitMicrocredits: '10000', remainingMicrocredits: '0', remainingBasisPoints: 0, resetsAtIso: '2026-12-28T00:00:00.000Z' },
        },
        { category: 'clamped', weekly: { remainingBasisPoints: 99999, resetsAtIso: 42 } },
        { category: 'no-windows' },
      ],
      models: [{ label: 'DeepSeek V4.1 Flash', modelIdentifier: 'deepseek-ai/DeepSeek-V4.1-Flash' }],
    },
  };
  const out = billingPayload(raw);
  assert.equal(out.ok, true);
  assert.equal(out.supported, true);
  assert.equal(out.available, true);
  assert.equal(out.generatedAtIso, '2026-12-22T09:31:34.764Z');
  assert.deepEqual(out.account, { type: 'personal', organization: null });
  assert.deepEqual(out.plan, { name: 'Bionic+', monthlyPriceMicrodollars: '20000000' });
  assert.equal(out.limits.length, 3);
  assert.equal(out.limits[0].category, 'base');
  assert.equal(out.limits[0].modelIdentifier, null);
  assert.equal(out.limits[0].modelLabel, null);
  assert.deepEqual(out.limits[0].weekly, {
    limitMicrocredits: '10000',
    remainingMicrocredits: '7330',
    remainingBasisPoints: 7330,
    resetsAtIso: '2026-12-28T00:00:00.000Z',
    canFundNextRequest: true,
  });
  assert.equal(out.limits[0].fiveHour, undefined);
  // the model label is resolved for model-specific limits, five-hour windows are kept
  assert.equal(out.limits[1].modelLabel, 'DeepSeek V4.1 Flash');
  assert.equal(out.limits[1].fiveHour.remainingBasisPoints, 2000);
  assert.equal(out.limits[1].fiveHour.canFundNextRequest, false);
  assert.equal(out.limits[1].weekly.remainingBasisPoints, 0);
  // percentage is clamped, a non-string reset time is dropped
  assert.equal(out.limits[2].weekly.remainingBasisPoints, 10000);
  assert.equal(out.limits[2].weekly.resetsAtIso, null);
  // nothing secret or account-identifying survives
  const s = JSON.stringify(out);
  assert.ok(!s.includes('secret-owner'));
  assert.ok(!s.includes('managementUrl'));
  assert.ok(!s.includes('links'));
  assert.ok(!s.includes('deadbeef'));
  // missing payload / organisation account
  assert.deepEqual(billingPayload(null), { ok: true, supported: true, available: false, limits: [] });
  assert.deepEqual(billingPayload({}), { ok: true, supported: true, available: false, limits: [] });
  const org = billingPayload({ billingContext: { type: 'organization', organizationUserName: 'acme' }, payload: { generatedAtIso: 'x', plan: null, limits: [], models: [] } });
  assert.deepEqual(org.account, { type: 'organization', organization: 'acme' });
  assert.equal(org.plan, null);
  assert.deepEqual(org.limits, []);
});

test('storage scopes: userFiles and hostFiles are separate permissions', () => {
  assert.deepEqual([...ALL_SCOPES], ['view', 'send', 'models', 'admin', 'userFiles', 'hostFiles', 'host']);
});

test('host files: listing, hidden entries, parent, traversal guard and reading', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'ph-hostfiles-'));
  fs.mkdirSync(path.join(dir, 'docs'));
  fs.writeFileSync(path.join(dir, 'docs', 'note.txt'), 'hello host');
  fs.writeFileSync(path.join(dir, 'photo.png'), Buffer.from([0x89, 0x50, 0x4e, 0x47]));
  fs.writeFileSync(path.join(dir, '.hidden'), 'secret');
  const prev = process.env.POCKETHARNESS_HOST_ROOTS;
  process.env.POCKETHARNESS_HOST_ROOTS = dir;
  try {
    const real = fs.realpathSync(dir);
    const l = listHostDir('');
    assert.equal(l.ok, true);
    assert.equal(l.path, real);
    assert.equal(l.parent, null);
    assert.deepEqual(l.roots.map((r) => r.path), [path.resolve(dir)]);
    assert.deepEqual(l.entries.map((e) => e.name), ['docs', 'photo.png']);
    assert.equal(l.entries[0].kind, 'dir');
    assert.equal(l.entries[1].kind, 'file');
    assert.equal(l.entries[1].mime, 'image/png');
    assert.equal(l.entries[1].size, 4);

    const sub = listHostDir(path.join(real, 'docs'));
    assert.equal(sub.ok, true);
    assert.equal(sub.parent, real);
    assert.deepEqual(sub.entries.map((e) => e.name), ['note.txt']);
    assert.equal(sub.entries[0].mime, 'text/plain');

    // never leaves the shared roots
    assert.equal(listHostDir(path.dirname(real)).error, 'outside_roots');
    assert.equal(listHostDir(path.join(real, '..')).error, 'outside_roots');
    assert.equal(listHostDir(path.join(real, 'missing')).error, 'host_path_not_found');
    assert.equal(listHostDir(path.join(real, 'photo.png')).error, 'host_path_not_a_directory');

    const rf = readHostFile(path.join(real, 'docs', 'note.txt'));
    assert.equal(rf.ok, true);
    assert.equal(rf.name, 'note.txt');
    assert.equal(rf.mime, 'text/plain');
    assert.equal(rf.buffer.toString(), 'hello host');
    assert.equal(readHostFile(path.join(real, 'docs')).error, 'host_file_not_a_file');
    assert.equal(readHostFile(path.join(real, 'missing.txt')).error, 'host_path_not_found');
    assert.equal(readHostFile(path.join(path.dirname(real), 'outside.txt')).error, 'outside_roots');
    assert.equal(readHostFile('').error, 'path_required');
    assert.equal(hostMime('archive.tar.gz'), 'application/gzip');
    assert.equal(hostMime('Makefile'), 'application/octet-stream');
  } finally {
    if (prev === undefined) delete process.env.POCKETHARNESS_HOST_ROOTS;
    else process.env.POCKETHARNESS_HOST_ROOTS = prev;
  }
});

test('Gateway: user storage, host storage and attachment permissions', async () => {
  const home = fs.mkdtempSync(path.join(os.tmpdir(), 'pocketharness-store-'));
  const hostDir = fs.mkdtempSync(path.join(os.tmpdir(), 'pocketharness-hostdir-'));
  fs.mkdirSync(path.join(hostDir, 'Pictures'));
  fs.mkdirSync(path.join(hostDir, 'sub'));
  fs.writeFileSync(path.join(hostDir, 'readme.txt'), 'from host');
  fs.writeFileSync(path.join(hostDir, 'notes.md'), '# Notes');
  fs.writeFileSync(path.join(hostDir, 'big.txt'), 'x'.repeat(140 * 1024));
  fs.writeFileSync(path.join(hostDir, 'blob.bin'), Buffer.from([0, 1, 2, 3, 255, 254, 0, 7]));
  fs.writeFileSync(path.join(hostDir, 'sub', 'inner.txt'), 'inner text');
  fs.writeFileSync(path.join(hostDir, 'Pictures', 'pic.png'), Buffer.from([0x89, 0x50, 0x4e, 0x47]));
  const g = await startGateway({ harness: 'cli', env: { POCKETHARNESS_HOME: home, POCKETHARNESS_HOST_ROOTS: hostDir } });
  const adminHdr = { 'X-PocketHarness-Admin': '1' };
  async function deviceWith(name, scopes) {
    let r = await api(g.base, 'POST', '/api/auth/request', { token: null, body: { password: 'secret-1214', deviceName: name } });
    const req = r.data;
    await api(g.base, 'POST', '/api/admin/approve', { token: null, headers: adminHdr, body: { id: req.requestId, scopes, remember: false } });
    r = await api(g.base, 'POST', '/api/auth/poll', { token: null, body: req });
    return r.data.token;
  }
  try {
    // the admin overview advertises the two storage permissions
    const info = await api(g.base, 'GET', '/api/admin/overview', { token: null, headers: adminHdr });
    assert.deepEqual(info.data.scopes.map((s) => s.id), ['view', 'send', 'models', 'admin', 'userFiles', 'hostFiles', 'host']);

    const userToken = await deviceWith('User storage phone', ['view', 'send', 'userFiles']);
    const hostToken = await deviceWith('Host storage phone', ['view', 'send', 'hostFiles']);
    const meUser = await api(g.base, 'GET', '/api/auth/me', { token: userToken });
    assert.deepEqual(meUser.data.scopes, ['view', 'send', 'userFiles']);

    // ---- user storage -------------------------------------------------------
    // a file already uploaded from the phone lives in the upload store
    const store = createUploadStore(path.join(home, 'uploads'));
    const saved = store.save(Buffer.from('phone file'), 'note.txt', 'text/plain');

    // userFiles device: lists and removes its uploads, but cannot see host files
    let r = await api(g.base, 'GET', '/api/user-files', { token: userToken });
    assert.equal(r.status, 200);
    assert.equal(r.data.files.length, 1);
    assert.equal(r.data.files[0].id, saved.id);
    assert.equal(r.data.files[0].name, 'note.txt');
    assert.equal(r.data.files[0].size, 10);
    r = await api(g.base, 'GET', '/api/host-files', { token: userToken });
    assert.equal(r.status, 403);
    assert.equal(r.data.error.code, 'insufficient_scope');
    assert.ok(r.data.error.message.includes('hostFiles'));

    // upload: the scope check passes ("userFiles") and the cli harness supports attachments
    const up = await fetch(`${g.base}/api/uploads`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${userToken}`, 'Content-Type': 'text/plain', 'X-File-Name': 'second.txt' },
      body: 'hello',
    });
    assert.equal(up.status, 200);
    const upJson = await up.json();
    assert.equal(upJson.ok, true);
    assert.equal(upJson.upload.name, 'second.txt');
    // the uploaded file is listed in the user storage and can be removed
    r = await api(g.base, 'GET', '/api/user-files', { token: userToken });
    assert.equal(r.data.files.length, 2);
    assert.ok(r.data.files.some((f) => f.id === upJson.upload.id));
    r = await api(g.base, 'POST', '/api/user-files/remove', { token: userToken, body: { id: upJson.upload.id } });
    assert.equal(r.status, 200);

    // hostFiles device cannot touch the user storage
    r = await api(g.base, 'GET', '/api/user-files', { token: hostToken });
    assert.equal(r.status, 403);
    assert.ok(r.data.error.message.includes('userFiles'));
    r = await api(g.base, 'POST', '/api/user-files/remove', { token: hostToken, body: { id: saved.id } });
    assert.equal(r.status, 403);

    // ---- host storage -------------------------------------------------------
    r = await api(g.base, 'GET', '/api/host-files', { token: hostToken });
    assert.equal(r.status, 200);
    assert.equal(r.data.ok, true);
    assert.equal(r.data.path, fs.realpathSync(hostDir));
    assert.equal(r.data.parent, null);
    assert.deepEqual(r.data.entries.map((e) => e.name), ['Pictures', 'sub', 'big.txt', 'blob.bin', 'notes.md', 'readme.txt']);
    assert.equal(r.data.entries[0].kind, 'dir');
    assert.equal(r.data.entries[4].mime, 'text/markdown');
    assert.equal(r.data.entries[5].mime, 'text/plain');
    r = await api(g.base, 'GET', `/api/host-files?path=${encodeURIComponent(path.join(r.data.path, 'Pictures'))}`, { token: hostToken });
    assert.equal(r.status, 200);
    assert.deepEqual(r.data.entries.map((e) => e.name), ['pic.png']);
    assert.equal(r.data.parent, fs.realpathSync(hostDir));
    // outside the shared roots
    r = await api(g.base, 'GET', `/api/host-files?path=${encodeURIComponent(path.dirname(hostDir))}`, { token: hostToken });
    assert.equal(r.status, 403);
    assert.equal(r.data.error.code, 'outside_roots');
    r = await api(g.base, 'POST', '/api/host-files', { token: hostToken, body: {} });
    assert.equal(r.status, 405);

    // ---- host file preview: text, truncation, binary, kinds ------------------
    const hostReadUrl = (p, base) => `/api/host-files/read?path=${encodeURIComponent(p)}${base ? `&base=${encodeURIComponent(base)}` : ''}`;
    r = await api(g.base, 'GET', hostReadUrl(path.join(hostDir, 'readme.txt')), { token: hostToken });
    assert.equal(r.status, 200);
    assert.equal(r.data.kind, 'text');
    assert.equal(r.data.text, 'from host');
    assert.equal(r.data.name, 'readme.txt');
    assert.equal(r.data.mime, 'text/plain');
    assert.equal(r.data.truncated, false);
    assert.equal(r.data.path, fs.realpathSync(path.join(hostDir, 'readme.txt')));
    // a relative path resolves against `base` (the chat's working folder)
    r = await api(g.base, 'GET', hostReadUrl('sub/inner.txt', hostDir), { token: hostToken });
    assert.equal(r.status, 200);
    assert.equal(r.data.text, 'inner text');
    // a large text file is cut at 128 KB and flagged
    r = await api(g.base, 'GET', hostReadUrl(path.join(hostDir, 'big.txt')), { token: hostToken });
    assert.equal(r.status, 200);
    assert.equal(r.data.kind, 'text');
    assert.equal(r.data.truncated, true);
    assert.equal(r.data.size, 140 * 1024);
    assert.equal(r.data.text.length, 128 * 1024);
    // binary: kind/size/type only, no text
    r = await api(g.base, 'GET', hostReadUrl(path.join(hostDir, 'blob.bin')), { token: hostToken });
    assert.equal(r.status, 200);
    assert.equal(r.data.kind, 'binary');
    assert.equal(r.data.text, undefined);
    // an image is flagged as such; perms, folders, missing files and outside roots stay errors
    r = await api(g.base, 'GET', hostReadUrl(path.join(hostDir, 'Pictures', 'pic.png')), { token: hostToken });
    assert.equal(r.status, 200);
    assert.equal(r.data.kind, 'image');
    assert.equal(r.data.text, undefined);
    r = await api(g.base, 'GET', hostReadUrl(path.join(hostDir, 'readme.txt')), { token: userToken });
    assert.equal(r.status, 403);
    assert.equal(r.data.error.code, 'insufficient_scope');
    r = await api(g.base, 'GET', hostReadUrl(path.join(path.dirname(hostDir), 'secret.txt')), { token: hostToken });
    assert.equal(r.status, 403);
    assert.equal(r.data.error.code, 'outside_roots');
    r = await api(g.base, 'GET', hostReadUrl(path.join(hostDir, 'Pictures')), { token: hostToken });
    assert.equal(r.status, 400);
    assert.equal(r.data.error.code, 'host_file_not_a_file');
    r = await api(g.base, 'GET', hostReadUrl(path.join(hostDir, 'nope.txt')), { token: hostToken });
    assert.equal(r.status, 404);
    assert.equal(r.data.error.code, 'host_path_not_found');
    r = await api(g.base, 'POST', '/api/host-files/read', { token: hostToken, body: {} });
    assert.equal(r.status, 405);

    // ---- host file raw bytes (images in the file tab) -----------------------
    const rawUrl = (p, base) => `${g.base}/api/host-files/raw?path=${encodeURIComponent(p)}${base ? `&base=${encodeURIComponent(base)}` : ''}`;
    let rawRes = await fetch(rawUrl(path.join(hostDir, 'Pictures', 'pic.png')), { headers: { Authorization: `Bearer ${hostToken}` } });
    assert.equal(rawRes.status, 200);
    assert.equal(rawRes.headers.get('content-type'), 'image/png');
    assert.equal(rawRes.headers.get('x-content-type-options'), 'nosniff');
    assert.deepEqual(Buffer.from(await rawRes.arrayBuffer()), Buffer.from([0x89, 0x50, 0x4e, 0x47]));
    rawRes = await fetch(rawUrl('sub/inner.txt', hostDir), { headers: { Authorization: `Bearer ${hostToken}` } });
    assert.equal(rawRes.status, 200);
    assert.equal(await rawRes.text(), 'inner text');
    rawRes = await fetch(rawUrl(path.join(hostDir, 'Pictures', 'pic.png')), { headers: { Authorization: `Bearer ${userToken}` } });
    assert.equal(rawRes.status, 403);
    rawRes = await fetch(rawUrl(path.join(path.dirname(hostDir), 'secret.txt')), { headers: { Authorization: `Bearer ${hostToken}` } });
    assert.equal(rawRes.status, 403);

    // ---- prompt attachments need the matching storage permission -------------
    const hostFile = path.join(hostDir, 'readme.txt');
    // userFiles device cannot attach a host file
    r = await api(g.base, 'POST', '/api/control/prompt', {
      token: userToken, body: { projectId: 'no-project', sessionId: 's1', text: 'hi', attachments: [{ hostPath: hostFile, name: 'readme.txt' }] },
    });
    assert.equal(r.status, 403);
    assert.equal(r.data.error.code, 'insufficient_scope');
    assert.ok(r.data.error.message.includes('hostFiles'));
    // hostFiles device cannot attach a user file
    r = await api(g.base, 'POST', '/api/control/prompt', {
      token: hostToken, body: { projectId: 'no-project', sessionId: 's1', text: 'hi', attachments: [{ id: saved.id }] },
    });
    assert.equal(r.status, 403);
    assert.ok(r.data.error.message.includes('userFiles'));
    // the matching permissions pass the scope check (the cli harness then answers cli_not_configured)
    r = await api(g.base, 'POST', '/api/control/prompt', {
      token: hostToken, body: { projectId: 'no-project', sessionId: 's1', text: 'hi', attachments: [{ hostPath: hostFile }] },
    });
    assert.equal(r.status, 200);
    assert.equal(r.data.error, 'cli_not_configured');

    // ---- billing endpoint: view-scoped, read-only, degrades on harnesses without billing ----
    r = await api(g.base, 'GET', '/api/control/billing', { token: userToken });
    assert.equal(r.status, 200);
    assert.deepEqual(r.data, { ok: true, supported: false, available: false, limits: [] });
    r = await api(g.base, 'POST', '/api/control/billing', { token: userToken, body: {} });
    assert.equal(r.status, 405);
    r = await api(g.base, 'GET', '/api/control/billing', { token: null });
    assert.equal(r.status, 401);

    // ---- removing from the user storage -------------------------------------
    r = await api(g.base, 'GET', '/api/user-files', { token: userToken });
    assert.equal(r.data.files.length, 1);
    r = await api(g.base, 'POST', '/api/user-files/remove', { token: userToken, body: { id: saved.id } });
    assert.equal(r.status, 200);
    r = await api(g.base, 'GET', '/api/user-files', { token: userToken });
    assert.equal(r.status, 200);
    assert.deepEqual(r.data.files, []);
    r = await api(g.base, 'POST', '/api/user-files/remove', { token: userToken, body: { id: saved.id } });
    assert.equal(r.status, 404);
  } finally {
    await stopGateway(g);
  }
});
