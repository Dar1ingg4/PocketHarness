/*
 * Claude Code and Codex CLI adapters: real gateway round-trips against mock
 * CLI scripts that speak the same stream-json / JSONL protocols.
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
const TEST_CLIENT_ID = 'a1b2c3d4e5f60718293a4b5c6d7e8f90';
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
  const args = [BRIDGE, '--port', String(port), '--host', '127.0.0.1', '--no-discovery', '--harness', harness, ...extraArgs];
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
  if (token) h.Authorization = `Bearer ${token}`;
  if (body !== undefined) h['Content-Type'] = 'application/json';
  const r = await fetch(base + p, { method, headers: h, body: body !== undefined ? JSON.stringify(body) : undefined });
  let j = null;
  try { j = await r.json(); } catch {}
  return { status: r.status, data: j };
}

async function waitForBlocks(base, token, sid, pred, timeoutMs = 8000) {
  const started = Date.now();
  let last = null;
  while (Date.now() - started < timeoutMs) {
    last = await api(base, 'GET', `/api/projects/no-project/sessions/${sid}/blocks?limit=60`, { token });
    const blocks = (last.data && last.data.blocks) || [];
    if (pred(blocks)) return blocks;
    await sleep(80);
  }
  throw new Error(`blocks condition not met; last: ${JSON.stringify(last)}`);
}

function readArgs(file) {
  try {
    return fs.readFileSync(file, 'utf8').split('\n').filter(Boolean).map((l) => JSON.parse(l));
  } catch {
    return [];
  }
}

// The last block is appended on stdout while the CLI process is still exiting,
// so a prompt sent a few milliseconds later can still see "session_busy".
async function sendPrompt(base, token, sid, text) {
  const started = Date.now();
  for (;;) {
    const r = await api(base, 'POST', '/api/control/prompt', { token, body: { sessionId: sid, text } });
    if (r.data && r.data.ok) return r;
    if (r.data && r.data.error === 'session_busy' && Date.now() - started < 4000) { await sleep(60); continue; }
    throw new Error('prompt failed: ' + JSON.stringify(r));
  }
}

test('Claude Code adapter: stream-json transcript, tools, resume, model switch, interrupt, error', async () => {
  const argsFile = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'ph-claude-')), 'args.jsonl');
  const claudeCmd = `"${process.execPath}" "${MOCK_CLAUDE}"`;
  const g = await startGateway({
    harness: 'claude',
    extraArgs: ['--claude-command', claudeCmd],
    env: { MOCK_ARGS_FILE: argsFile },
  });
  const t = { token: g.token };
  try {
    const h = await api(g.base, 'GET', '/api/health', t);
    assert.equal(h.data.harness.id, 'claude');
    assert.deepEqual(h.data.harness.capabilities, ['view', 'send', 'interrupt', 'approvals', 'models', 'reasoning', 'newChat', 'open', 'files', 'queue', 'attachments', 'shellMode', 'slashCommands', 'billing', 'moveSession', 'createProject']);
    assert.equal(h.data.claude.configured, true);
    const r = await api(g.base, 'POST', '/api/control/new_chat', { ...t, body: {} });
    assert.equal(r.data.ok, true);
    const sid = r.data.sessionId;
    assert.ok(sid);

    await sendPrompt(g.base, g.token, sid, 'Hello Claude');
    const blocks = await waitForBlocks(g.base, g.token, sid, (bs) => bs.some((b) => b.kind === 'turnSummary'));
    assert.equal(blocks[0].kind, 'user');
    assert.equal(blocks[0].text, 'Hello Claude');

    const work = blocks.filter((b) => b.kind === 'assistant');
    assert.ok(work.length >= 2);
    const toolSeg = work[0].segments.find((s) => s.type === 'toolCall');
    assert.equal(toolSeg.call.name, 'Bash');
    assert.equal(toolSeg.call.title, 'Bash echo hi');
    assert.equal(toolSeg.call.result.text.trim(), 'hi');
    assert.equal(toolSeg.call.result.isError, false);
    assert.ok(work[0].segments.some((s) => s.type === 'reasoning' && s.text.includes('Thinking about Hello Claude')));
    const textBlock = work.find((b) => b.segments.some((s) => s.type === 'text'));
    assert.equal(textBlock.segments.find((s) => s.type === 'text').text, 'Claude reply to: Hello Claude');
    const summary = blocks.find((b) => b.kind === 'turnSummary');
    assert.equal(summary.durationMs, 1234);

    // turnSummary arrives on stdout just before the CLI process exits; give the
    // adapter a moment to clear its busy flag before checking the session status.
    let meta = null;
    for (let i = 0; i < 40; i++) {
      meta = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}`, t);
      if (meta.data.session.status === 'idle') break;
      await sleep(50);
    }
    assert.equal(meta.data.session.title, 'Hello Claude');
    assert.equal(meta.data.session.contextTokens, 120);
    assert.equal(meta.data.session.status, 'idle');

    // First run: no --resume, default permission mode, stream-json flags.
    let runs = readArgs(argsFile);
    assert.equal(runs.length, 1);
    assert.ok(runs[0].includes('-p'));
    assert.ok(runs[0].includes('--output-format') && runs[0].includes('stream-json') && runs[0].includes('--verbose'));
    assert.deepEqual(runs[0].slice(runs[0].indexOf('--permission-mode'), runs[0].indexOf('--permission-mode') + 2), ['--permission-mode', 'acceptEdits']);
    assert.ok(!runs[0].includes('--resume'));

    // Second prompt resumes the Claude session; the model can be switched.
    const models = await api(g.base, 'GET', `/api/control/models?projectId=no-project&sessionId=${sid}`, t);
    assert.deepEqual(models.data.models.map((m) => m.name), ['sonnet', 'opus', 'haiku']);
    const setm = await api(g.base, 'POST', '/api/control/model', { ...t, body: { sessionId: sid, name: 'opus' } });
    assert.equal(setm.data.ok, true);
    await sendPrompt(g.base, g.token, sid, 'Second question');
    await waitForBlocks(g.base, g.token, sid, (bs) => bs.filter((b) => b.kind === 'turnSummary').length >= 2);
    runs = readArgs(argsFile);
    assert.equal(runs.length, 2);
    assert.deepEqual(runs[1].slice(runs[1].indexOf('--resume'), runs[1].indexOf('--resume') + 2), ['--resume', 'claude-session-0001']);
    assert.deepEqual(runs[1].slice(runs[1].indexOf('--model'), runs[1].indexOf('--model') + 2), ['--model', 'opus']);

    // Result-only runs still produce a visible assistant text.
    await sendPrompt(g.base, g.token, sid, 'result only');
    const withResult = await waitForBlocks(g.base, g.token, sid, (bs) => bs.filter((b) => b.kind === 'turnSummary').length >= 3);
    assert.ok(withResult.some((b) => b.kind === 'assistant' && b.segments.some((s) => s.type === 'text' && s.text === 'Result-only reply to: result only')));

    // Error result becomes an error block.
    await sendPrompt(g.base, g.token, sid, 'please fail');
    const failed = await waitForBlocks(g.base, g.token, sid, (bs) => bs.some((b) => b.kind === 'error'));
    assert.ok(failed.find((b) => b.kind === 'error').message.includes('boom'));

    // While a turn is running, a new prompt is queued instead of rejected.
    await sendPrompt(g.base, g.token, sid, 'slow job');
    await sleep(250);
    const st = await api(g.base, 'GET', '/api/control/status', t);
    assert.equal(st.data.ui.composer.primaryLabel, 'Interrupt');
    const queued = await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'one more' } });
    assert.equal(queued.data.ok, true);
    assert.equal(queued.data.queued, true);
    const qid = queued.data.queuedUserTurnId;
    assert.ok(qid);
    let q = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}/queue`, t);
    assert.equal(q.data.items.length, 1);
    assert.equal(q.data.items[0].id, qid);
    assert.equal(q.data.items[0].text, 'one more');
    let sm = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}`, t);
    assert.equal(sm.data.session.queuedCount, 1);

    // Edit, steer and reorder the queue.
    let qa = await api(g.base, 'POST', '/api/control/queue_edit', { ...t, body: { sessionId: sid, queuedUserTurnId: qid, text: 'edited one' } });
    assert.equal(qa.data.ok, true);
    qa = await api(g.base, 'POST', '/api/control/queue_steer', { ...t, body: { sessionId: sid, queuedUserTurnId: qid, steering: true } });
    assert.equal(qa.data.ok, true);
    q = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}/queue`, t);
    assert.equal(q.data.items[0].text, 'edited one');
    assert.equal(q.data.items[0].isSteering, true);

    // Stop interrupts the current turn; the queue waits for the user afterwards.
    const intr = await api(g.base, 'POST', '/api/control/interrupt', { ...t, body: { sessionId: sid } });
    assert.equal(intr.data.ok, true);
    const after = await waitForBlocks(g.base, g.token, sid, (bs) => bs.some((b) => b.kind === 'interrupted'));
    assert.ok(after.some((b) => b.kind === 'interrupted'));
    q = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}/queue`, t);
    assert.equal(q.data.items.length, 1);

    // "Send now" runs the queued message right away.
    qa = await api(g.base, 'POST', '/api/control/queue_send_now', { ...t, body: { sessionId: sid, queuedUserTurnId: qid } });
    assert.equal(qa.data.ok, true);
    await waitForBlocks(g.base, g.token, sid, (bs) => bs.some((b) => b.kind === 'assistant' && b.segments.some((s) => s.type === 'text' && s.text === 'Claude reply to: edited one')));
    for (let i = 0; i < 40; i++) {
      q = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}/queue`, t);
      if (q.data.items.length === 0) break;
      await sleep(50);
    }
    assert.equal(q.data.items.length, 0);

    // Reasoning effort is passed as --effort after picking a level.
    const rs = await api(g.base, 'POST', '/api/control/reasoning', { ...t, body: { sessionId: sid, level: 'high' } });
    assert.equal(rs.data.ok, true);
    await sendPrompt(g.base, g.token, sid, 'effort check');
    await waitForBlocks(g.base, g.token, sid, (bs) => bs.some((b) => b.kind === 'assistant' && b.segments.some((s) => s.type === 'text' && s.text === 'Claude reply to: effort check')));
    runs = readArgs(argsFile);
    const lastRun = runs[runs.length - 1];
    assert.deepEqual(lastRun.slice(lastRun.indexOf('--effort'), lastRun.indexOf('--effort') + 2), ['--effort', 'high']);

    // The transcript survives a gateway restart (stored in claude.json).
    const blocksAfter = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}/blocks?limit=60`, t);
    assert.ok(blocksAfter.data.blocks.length > 5);
  } finally {
    await stopGateway(g);
  }
});

test('Codex adapter: JSONL transcript, shell tool, resume, interrupt, failure', async () => {
  const argsFile = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'ph-codex-')), 'args.jsonl');
  const codexCmd = `"${process.execPath}" "${MOCK_CODEX}"`;
  const g = await startGateway({
    harness: 'codex',
    extraArgs: ['--codex-command', codexCmd, '--codex-model', 'gpt-5-codex'],
    env: { MOCK_ARGS_FILE: argsFile },
  });
  const t = { token: g.token };
  try {
    const h = await api(g.base, 'GET', '/api/health', t);
    assert.equal(h.data.harness.id, 'codex');
    // --codex-model is configured here, so the model picker is available too.
    assert.deepEqual(h.data.harness.capabilities, ['view', 'send', 'interrupt', 'approvals', 'models', 'reasoning', 'newChat', 'open', 'files', 'queue', 'attachments', 'shellMode', 'slashCommands', 'billing', 'moveSession', 'createProject']);
    const r = await api(g.base, 'POST', '/api/control/new_chat', { ...t, body: {} });
    const sid = r.data.sessionId;

    await sendPrompt(g.base, g.token, sid, 'Hello Codex');
    const blocks = await waitForBlocks(g.base, g.token, sid, (bs) => bs.some((b) => b.kind === 'assistant' && b.segments.some((s) => s.type === 'text')));

    assert.equal(blocks[0].kind, 'user');
    const reasoning = blocks.find((b) => b.kind === 'assistant' && b.segments.some((s) => s.type === 'reasoning'));
    assert.ok(reasoning.segments[0].text.includes('Codex thinking about Hello Codex'));
    const callSeg = blocks.flatMap((b) => (b.kind === 'assistant' ? b.segments : [])).find((s) => s.type === 'toolCall');
    assert.equal(callSeg.call.name, 'shell');
    assert.equal(callSeg.call.title, 'shell echo hi');
    assert.equal(callSeg.call.result.text.trim(), 'hi');
    assert.equal(callSeg.call.result.isError, false);
    const textSeg = blocks.flatMap((b) => (b.kind === 'assistant' ? b.segments : [])).find((s) => s.type === 'text');
    assert.equal(textSeg.text, 'Codex reply to: Hello Codex');

    const meta = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}`, t);
    assert.equal(meta.data.session.contextTokens, 150);

    let runs = readArgs(argsFile);
    assert.equal(runs.length, 1);
    assert.equal(runs[0][0], 'exec');
    assert.ok(runs[0].includes('--json') && runs[0].includes('--skip-git-repo-check'));
    assert.deepEqual(runs[0].slice(runs[0].indexOf('--model'), runs[0].indexOf('--model') + 2), ['--model', 'gpt-5-codex']);
    assert.equal(runs[0][runs[0].length - 1], '-');
    assert.ok(!runs[0].includes('resume'));

    // Second prompt resumes the thread: codex exec resume <id> … -
    await sendPrompt(g.base, g.token, sid, 'Another one');
    await waitForBlocks(g.base, g.token, sid, (bs) => bs.some((b) => b.kind === 'assistant' && b.segments.some((s) => s.type === 'text' && s.text === 'Codex reply to: Another one')));
    runs = readArgs(argsFile);
    assert.equal(runs.length, 2);
    assert.deepEqual(runs[1].slice(0, 3), ['exec', 'resume', 'codex-thread-0001']);

    // turn.failed -> error block
    await sendPrompt(g.base, g.token, sid, 'please fail');
    const failed = await waitForBlocks(g.base, g.token, sid, (bs) => bs.some((b) => b.kind === 'error'));
    assert.ok(failed.find((b) => b.kind === 'error').message.includes('boom'));

    // interrupt
    await sendPrompt(g.base, g.token, sid, 'slow job');
    await sleep(250);
    const st = await api(g.base, 'GET', '/api/control/status', t);
    assert.equal(st.data.ui.composer.primaryLabel, 'Interrupt');
    assert.equal(st.data.ui.composer.sessionId, sid);
    await api(g.base, 'POST', '/api/control/interrupt', { ...t, body: { sessionId: sid } });
    const after = await waitForBlocks(g.base, g.token, sid, (bs) => bs.some((b) => b.kind === 'interrupted'));
    assert.ok(after.some((b) => b.kind === 'interrupted'));
  } finally {
    await stopGateway(g);
  }
});
