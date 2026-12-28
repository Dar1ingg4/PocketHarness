/*
 * Remote approvals for CLI harnesses: the CLI's PermissionRequest hook asks
 * the gateway, the gateway keeps the request open, the phone answers with
 * POST /api/control/answer and the decision travels back to the CLI.
 */
import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const BRIDGE = path.resolve(HERE, '..', 'bridge.mjs');
const MOCK_CLAUDE = path.join(HERE, 'mock-claude.mjs');
const MOCK_CODEX = path.join(HERE, 'mock-codex.mjs');
const TEST_CLIENT_ID = 'b1b2c3d4e5f60718293a4b5c6d7e8f91';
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

async function api(base, method, p, { body, token, headers = {} } = {}) {
  const h = { ...headers };
  if (token) h.Authorization = `Bearer ${token}`;
  if (body !== undefined) h['Content-Type'] = 'application/json';
  const r = await fetch(base + p, { method, headers: h, body: body !== undefined ? JSON.stringify(body) : undefined });
  let j = null;
  try { j = await r.json(); } catch {}
  return { status: r.status, data: j };
}

async function provisionDevice(base) {
  const hdr = { 'X-PocketHarness-Admin': '1' };
  await api(base, 'POST', '/api/admin/password', { headers: hdr, body: { password: 'secret-1214' } });
  const r = await api(base, 'POST', '/api/auth/request', { body: { password: 'secret-1214', deviceName: 'Test runner', platform: 'test', clientId: TEST_CLIENT_ID } });
  if (r.status !== 200) throw new Error('could not request access: ' + JSON.stringify(r));
  const req = r.data;
  const ap = await api(base, 'POST', '/api/admin/approve', { headers: hdr, body: { id: req.requestId, scopes: ['view', 'send', 'models', 'admin'], remember: true } });
  if (ap.status !== 200) throw new Error('could not approve: ' + JSON.stringify(ap));
  const poll = await api(base, 'POST', '/api/auth/poll', { body: req });
  if (poll.status !== 200 || !poll.data.token) throw new Error('could not get the device token: ' + JSON.stringify(poll));
  return poll.data.token;
}

async function startGateway({ harness, extraArgs = [], env = {} }) {
  const port = await freePort();
  const home = env.POCKETHARNESS_HOME || fs.mkdtempSync(path.join(os.tmpdir(), 'pocketharness-approvals-'));
  const args = [BRIDGE, '--port', String(port), '--host', '127.0.0.1', '--no-discovery', '--harness', harness, ...extraArgs];
  const child = spawn(process.execPath, args, { env: { ...process.env, POCKETHARNESS_HOME: home, ...env }, stdio: ['ignore', 'pipe', 'pipe'] });
  let out = '';
  child.stdout.on('data', (c) => { out += c.toString(); });
  child.stderr.on('data', (c) => { out += c.toString(); });
  const base = `http://127.0.0.1:${port}`;
  const started = Date.now();
  while (Date.now() - started < 8000) {
    try {
      const r = await fetch(`${base}/api/auth/info`);
      if (r.ok) return { child, base, home, port, log: () => out, token: await provisionDevice(base) };
    } catch {}
    if (child.exitCode !== null) throw new Error(`gateway exited early (${child.exitCode}): ${out}`);
    await sleep(100);
  }
  child.kill();
  throw new Error(`gateway did not start: ${out}`);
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

async function sendPrompt(base, token, sid, text) {
  const started = Date.now();
  for (;;) {
    const r = await api(base, 'POST', '/api/control/prompt', { token, body: { sessionId: sid, text } });
    if (r.data && r.data.ok) return r;
    if (r.data && r.data.error === 'session_busy' && Date.now() - started < 4000) { await sleep(60); continue; }
    throw new Error('prompt failed: ' + JSON.stringify(r));
  }
}

async function waitPending(base, token, timeoutMs = 8000) {
  const started = Date.now();
  let st = null;
  while (Date.now() - started < timeoutMs) {
    st = await api(base, 'GET', '/api/control/status', { token });
    if (st.data && st.data.ui && st.data.ui.pending) return st.data;
    await sleep(50);
  }
  throw new Error('pending approval did not appear: ' + JSON.stringify(st && st.data));
}

async function waitBlocks(base, token, sid, pred, timeoutMs = 8000) {
  const started = Date.now();
  let last = null;
  while (Date.now() - started < timeoutMs) {
    last = await api(base, 'GET', `/api/projects/no-project/sessions/${sid}/blocks?limit=60`, { token });
    const blocks = (last.data && last.data.blocks) || [];
    if (pred(blocks)) return blocks;
    await sleep(60);
  }
  throw new Error('blocks condition not met; last: ' + JSON.stringify(last && last.data));
}

async function waitIdle(base, token, sid, timeoutMs = 8000) {
  const started = Date.now();
  let meta = null;
  while (Date.now() - started < timeoutMs) {
    meta = await api(base, 'GET', `/api/projects/no-project/sessions/${sid}`, { token });
    if (meta.data && meta.data.session && meta.data.session.status === 'idle') return meta.data.session;
    await sleep(60);
  }
  throw new Error('session did not become idle: ' + JSON.stringify(meta && meta.data));
}

function assistantText(blocks) {
  return blocks.filter((b) => b.kind === 'assistant').map((b) => (b.segments || []).map((s) => s.text || '').join(' ')).join(' ');
}

function readArgs(file) {
  try {
    return fs.readFileSync(file, 'utf8').split(String.fromCharCode(10)).filter(Boolean).map((l) => JSON.parse(l));
  } catch {
    return [];
  }
}

test('Claude Code: a Bash permission request waits for the phone and Allow reaches the CLI', async () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'ph-approvals-'));
  const argsFile = path.join(dir, 'args.jsonl');
  const claudeCmd = `"${process.execPath}" "${MOCK_CLAUDE}"`;
  const g = await startGateway({ harness: 'claude', extraArgs: ['--claude-command', claudeCmd], env: { MOCK_ARGS_FILE: argsFile } });
  const t = { token: g.token };
  try {
    const h = await api(g.base, 'GET', '/api/health', t);
    assert.ok(h.data.harness.capabilities.includes('approvals'), 'approvals capability');

    const r = await api(g.base, 'POST', '/api/control/new_chat', { ...t, body: {} });
    const sid = r.data.sessionId;
    await sendPrompt(g.base, g.token, sid, 'needs approval');

    // The hook blocks: the phone sees the card, the session shows awaiting_approval.
    const st = await waitPending(g.base, g.token);
    assert.equal(st.ui.pending.title, 'Allow Bash?');
    assert.ok(st.ui.pending.question.includes('rm -rf build'), st.ui.pending.question);
    assert.deepEqual(st.ui.pending.choices, ['Allow', 'Deny']);
    assert.equal(st.ui.composer.sessionId, sid);
    const meta = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}`, t);
    assert.equal(meta.data.session.status, 'awaiting_approval');

    // --settings carries the PermissionRequest hook; the phone answer flows back.
    const runs = readArgs(argsFile);
    const sp = runs[0].indexOf('--settings');
    assert.ok(sp > 0, 'expected --settings in ' + JSON.stringify(runs[0]));
    const settings = JSON.parse(fs.readFileSync(runs[0][sp + 1], 'utf8'));
    assert.equal(settings.hooks.PermissionRequest[0].hooks[0].type, 'command');
    assert.ok(settings.hooks.PermissionRequest[0].hooks[0].command.includes('approval-hook.mjs'));

    const ans = await api(g.base, 'POST', '/api/control/answer', { ...t, body: { sessionId: sid, label: 'Allow' } });
    assert.equal(ans.data.ok, true);
    const blocks = await waitBlocks(g.base, g.token, sid, (bs) => bs.some((b) => b.kind === 'turnSummary'));
    assert.ok(assistantText(blocks).includes('"behavior":"allow"'), assistantText(blocks));

    const after = await api(g.base, 'GET', '/api/control/status', t);
    assert.equal(after.data.ui.pending, null);
    assert.equal((await waitIdle(g.base, g.token, sid)).status, 'idle');
  } finally {
    await stopGateway(g);
  }
});

test('Claude Code: Deny and Stop settle the waiting hook', async () => {
  const claudeCmd = `"${process.execPath}" "${MOCK_CLAUDE}"`;
  const g = await startGateway({ harness: 'claude', extraArgs: ['--claude-command', claudeCmd] });
  const t = { token: g.token };
  try {
    const r = await api(g.base, 'POST', '/api/control/new_chat', { ...t, body: {} });
    const sid = r.data.sessionId;

    await sendPrompt(g.base, g.token, sid, 'needs approval');
    await waitPending(g.base, g.token);
    const ans = await api(g.base, 'POST', '/api/control/answer', { ...t, body: { sessionId: sid, label: 'Deny' } });
    assert.equal(ans.data.ok, true);
    const denied = await waitBlocks(g.base, g.token, sid, (bs) => bs.some((b) => b.kind === 'turnSummary'));
    assert.ok(assistantText(denied).includes('"behavior":"deny"'), assistantText(denied));
    assert.ok(assistantText(denied).includes('Denied on the phone.'), assistantText(denied));
    await waitIdle(g.base, g.token, sid);

    // Stop on the PC while the hook is waiting: the turn ends as interrupted.
    await sendPrompt(g.base, g.token, sid, 'needs approval');
    await waitPending(g.base, g.token);
    const ir = await api(g.base, 'POST', '/api/control/interrupt', { ...t, body: { sessionId: sid } });
    assert.equal(ir.data.ok, true);
    const blocks = await waitBlocks(g.base, g.token, sid, (bs) => bs.some((b) => b.kind === 'interrupted'));
    assert.ok(blocks.some((b) => b.kind === 'interrupted'));
    const idle = await waitIdle(g.base, g.token, sid);
    assert.equal(idle.status, 'idle');
    const after = await api(g.base, 'GET', '/api/control/status', t);
    assert.equal(after.data.ui.pending, null);
  } finally {
    await stopGateway(g);
  }
});

test('Codex CLI: approval hook asks the phone and Allow reaches the CLI', async () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'ph-approvals-codex-'));
  const argsFile = path.join(dir, 'args.jsonl');
  const codexCmd = `"${process.execPath}" "${MOCK_CODEX}"`;
  const g = await startGateway({ harness: 'codex', extraArgs: ['--codex-command', codexCmd], env: { MOCK_ARGS_FILE: argsFile } });
  const t = { token: g.token };
  try {
    const h = await api(g.base, 'GET', '/api/health', t);
    assert.ok(h.data.harness.capabilities.includes('approvals'), 'approvals capability');

    const r = await api(g.base, 'POST', '/api/control/new_chat', { ...t, body: {} });
    const sid = r.data.sessionId;
    await sendPrompt(g.base, g.token, sid, 'needs approval');

    const st = await waitPending(g.base, g.token);
    assert.equal(st.ui.pending.title, 'Allow Bash?');
    assert.ok(st.ui.pending.question.includes('rm -rf build'));
    assert.deepEqual(st.ui.pending.choices, ['Allow', 'Deny']);
    assert.equal(st.ui.composer.sessionId, sid);

    const runs = readArgs(argsFile);
    const run = runs[runs.length - 1];
    assert.ok(run.includes('--dangerously-bypass-hook-trust'), JSON.stringify(run));
    assert.ok(run.some((a) => a.startsWith('hooks.PermissionRequest=')), JSON.stringify(run));
    assert.deepEqual(run.slice(run.indexOf('-a'), run.indexOf('-a') + 2), ['-a', 'on-request']);

    const ans = await api(g.base, 'POST', '/api/control/answer', { ...t, body: { sessionId: sid, label: 'Allow' } });
    assert.equal(ans.data.ok, true);
    const blocks = await waitBlocks(g.base, g.token, sid, (bs) => bs.some((b) => b.kind === 'assistant' && b.segments.some((x) => x.type === 'text')));
    assert.ok(assistantText(blocks).includes('"behavior":"allow"'), assistantText(blocks));
    await waitIdle(g.base, g.token, sid);
  } finally {
    await stopGateway(g);
  }
});

test('internal approval endpoint rejects missing or wrong tokens', async () => {
  const claudeCmd = `"${process.execPath}" "${MOCK_CLAUDE}"`;
  const g = await startGateway({ harness: 'claude', extraArgs: ['--claude-command', claudeCmd] });
  try {
    const r1 = await api(g.base, 'POST', '/api/internal/approval', { body: { sessionId: 'x', toolName: 'Bash' } });
    assert.equal(r1.status, 403);
    const r2 = await api(g.base, 'POST', '/api/internal/approval', { headers: { 'x-ph-approval-token': 'wrong' }, body: { sessionId: 'x', toolName: 'Bash' } });
    assert.equal(r2.status, 403);
    const r3 = await api(g.base, 'GET', '/api/internal/approval', { headers: { 'x-ph-approval-token': 'wrong' } });
    assert.equal(r3.status, 405);
  } finally {
    await stopGateway(g);
  }
});
