/*
 * New harness adapters: DeepSeek Harness (dsh), Google Antigravity CLI (agy),
 * Gemini CLI, Qwen Code CLI and OpenCode CLI. Real gateway round-trips against
 * mock CLIs that speak the same NDJSON protocols as the real tools.
 */
import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { buildCodexArgs } from '../adapters/codex.mjs';
import { buildClaudeArgs } from '../adapters/claude.mjs';
import { parseModelList } from '../adapters/antigravity.mjs';
import { parseOpenCodeModels } from '../adapters/opencode.mjs';
import { buildDeepSeekArgs } from '../adapters/deepseek.mjs';
import { buildGeminiArgs, buildQwenArgs } from '../adapters/gemini.mjs';
import { buildOpenCodeArgs } from '../adapters/opencode.mjs';
import { detectHarness } from '../adapters/index.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const BRIDGE = path.resolve(HERE, '..', 'bridge.mjs');
const MOCK_DSH = path.join(HERE, 'mock-dsh.mjs');
const MOCK_AGY = path.join(HERE, 'mock-agy.mjs');
const MOCK_GEMINI = path.join(HERE, 'mock-gemini.mjs');
const MOCK_QWEN = path.join(HERE, 'mock-qwen.mjs');
const MOCK_OPENCODE = path.join(HERE, 'mock-opencode.mjs');
const TEST_CLIENT_ID = 'b1b2c3d4e5f60718293a4b5c6d7e8f90';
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

function mergeEnv(extra) {
  const out = { ...process.env };
  for (const [k, v] of Object.entries(extra)) {
    for (const ek of Object.keys(out)) if (ek.toLowerCase() === k.toLowerCase()) delete out[ek];
    out[k] = v;
  }
  return out;
}

async function startGateway({ harness, extraArgs = [], env = {} }) {
  const port = await freePort();
  const home = env.POCKETHARNESS_HOME || fs.mkdtempSync(path.join(os.tmpdir(), 'pocketharness-h-'));
  const args = [BRIDGE, '--port', String(port), '--host', '127.0.0.1', '--no-discovery', '--harness', harness, ...extraArgs];
  const child = spawn(process.execPath, args, {
    env: mergeEnv({ ...env, POCKETHARNESS_HOME: home, POCKETHARNESS_HOOKS_HOME: home }),
    stdio: ['ignore', 'pipe', 'pipe'],
  });
  let out = '';
  child.stdout.on('data', (c) => { out += c.toString(); });
  child.stderr.on('data', (c) => { out += c.toString(); });
  const base = `http://127.0.0.1:${port}`;
  const started = Date.now();
  while (Date.now() - started < 10000) {
    try {
      const r = await fetch(`${base}/api/auth/info`);
      if (r.ok) {
        const g = { child, base, home, port, log: () => out, token: null };
        g.token = await provisionDevice(base);
        return g;
      }
    } catch {}
    if (child.exitCode !== null) throw new Error(`gateway exited early (${child.exitCode}): ${out}`);
    await sleep(100);
  }
  child.kill();
  throw new Error(`gateway did not start: ${out}`);
}

// Approves a test device with every scope, including the two storages.
async function provisionDevice(base) {
  const hdr = { 'X-PocketHarness-Admin': '1' };
  let r = await api(base, 'POST', '/api/admin/password', { token: null, headers: hdr, body: { password: 'secret-1214' } });
  if (r.status !== 200) throw new Error('could not set password: ' + JSON.stringify(r));
  r = await api(base, 'POST', '/api/auth/request', {
    token: null, body: { password: 'secret-1214', deviceName: 'Harness runner', platform: 'test', clientId: TEST_CLIENT_ID },
  });
  if (r.status !== 200) throw new Error('could not request access: ' + JSON.stringify(r));
  const req = r.data;
  r = await api(base, 'POST', '/api/admin/approve', {
    token: null, headers: hdr, body: { id: req.requestId, scopes: ['view', 'send', 'models', 'admin', 'userFiles', 'hostFiles'], remember: true },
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
    last = await api(base, 'GET', `/api/projects/no-project/sessions/${sid}/blocks?limit=80`, { token });
    const blocks = (last.data && last.data.blocks) || [];
    if (pred(blocks)) return blocks;
    await sleep(70);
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

async function newChat(base, token) {
  const r = await api(base, 'POST', '/api/control/new_chat', { token, body: {} });
  assert.equal(r.data.ok, true);
  return r.data.sessionId;
}

function textSegments(blocks) {
  return blocks
    .filter((b) => b.kind === 'assistant')
    .flatMap((b) => b.segments || [])
    .filter((s) => s.type === 'text')
    .map((s) => s.text);
}

function toolSegments(blocks) {
  return blocks
    .filter((b) => b.kind === 'assistant')
    .flatMap((b) => b.segments || [])
    .filter((s) => s.type === 'toolCall')
    .map((s) => s.call);
}

test('argument builders and model-list parsers', () => {
  // Codex effort: new CLIs get --effort, older ones -c model_reasoning_effort.
  const oldCodex = buildCodexArgs({ model: 'gpt-5-codex', effort: 'high', effortFlag: false });
  assert.deepEqual(oldCodex.slice(oldCodex.indexOf('-c'), oldCodex.indexOf('-c') + 2), ['-c', 'model_reasoning_effort="high"']);
  const newCodex = buildCodexArgs({ effort: 'high', effortFlag: true });
  assert.deepEqual(newCodex.slice(newCodex.indexOf('--effort'), newCodex.indexOf('--effort') + 2), ['--effort', 'high']);
  assert.ok(!buildCodexArgs({}).includes('--effort'));

  const claude = buildClaudeArgs({ model: 'opus', effort: 'max', extraArgs: ['--add-dir', 'x'] });
  assert.deepEqual(claude.slice(claude.indexOf('--effort'), claude.indexOf('--effort') + 2), ['--effort', 'max']);
  assert.deepEqual(claude.slice(-2), ['--add-dir', 'x']);

  const dsh = buildDeepSeekArgs({ resumeId: 'session-1', permissionMode: 'workspace-write', approvalPolicy: 'never', addDirs: ['/repo'] });
  assert.deepEqual(dsh, ['--profile', 'headless', '--json', '--session-id', 'session-1', '--permission-mode', 'workspace-write', '--approval-policy', 'never', '--add-dir', '/repo', '-']);

  // Gemini, Qwen Code and OpenCode receive the prompt on stdin (no argv prompt).
  const gem = buildGeminiArgs({ model: 'gemini-x', approvalMode: 'auto_edit', resumeId: 'g1' });
  assert.deepEqual(gem, ['--output-format', 'stream-json', '--approval-mode', 'auto_edit', '--model', 'gemini-x', '--resume', 'g1']);

  const qwen = buildQwenArgs({ model: 'qwen-x', resumeId: 'q1' });
  assert.deepEqual(qwen, ['--output-format', 'stream-json', '--model', 'qwen-x', '--yolo', '--resume', 'q1']);

  const oc = buildOpenCodeArgs({ model: 'mock/model-b', resumeId: 'o1', thinking: true, attachments: [{ path: '/tmp/a.txt' }] });
  assert.deepEqual(oc, ['run', '--format', 'json', '-s', 'o1', '-m', 'mock/model-b', '--thinking', '-f', '/tmp/a.txt']);

  assert.deepEqual(parseModelList('Available models:\n  Gemini 4 Neon (High)  gemini-4-neon-high\n  Gemini 4 Neon (Medium)  gemini-4-neon-medium\n'), ['gemini-4-neon-high', 'gemini-4-neon-medium']);
  assert.deepEqual(parseModelList('[{"id":"gemini-4-neon-high"},{"slug":"gemini-4-hydrogen-medium"}]'), ['gemini-4-neon-high', 'gemini-4-hydrogen-medium']);
  assert.deepEqual(parseModelList('warning: not logged in\n'), []);
  assert.deepEqual(parseOpenCodeModels('mock/model-a\nmock/model-b\n'), ['mock/model-a', 'mock/model-b']);
  assert.deepEqual(parseOpenCodeModels('{"models":[{"providerID":"lmstudio","id":"qwen3"}]}'), ['lmstudio/qwen3']);
});

test('DeepSeek Harness adapter: NDJSON events, resume, queue, attachments, failure, interrupt', async () => {
  const argsFile = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'ph-dsh-')), 'args.jsonl');
  const hostDir = fs.mkdtempSync(path.join(os.tmpdir(), 'ph-dsh-host-'));
  fs.writeFileSync(path.join(hostDir, 'host.txt'), 'from host');
  const dshCmd = `"${process.execPath}" "${MOCK_DSH}"`;
  const g = await startGateway({
    harness: 'deepseek',
    extraArgs: ['--dsh-command', dshCmd, '--dsh-permission-mode', 'workspace-write', '--dsh-approval-policy', 'never', '--dsh-cwd', hostDir],
    env: { MOCK_ARGS_FILE: argsFile, POCKETHARNESS_HOST_ROOTS: hostDir },
  });
  const t = { token: g.token };
  try {
    const h = await api(g.base, 'GET', '/api/health', t);
    assert.equal(h.data.harness.id, 'deepseek');
    assert.deepEqual(h.data.harness.capabilities, ['view', 'send', 'interrupt', 'approvals', 'newChat', 'open', 'files', 'queue', 'attachments', 'shellMode', 'slashCommands', 'moveSession', 'createProject']);
    assert.equal(h.data.deepseek.configured, true);

    const sid = await newChat(g.base, g.token);
    const pr = await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'Hello DSH' } });
    assert.equal(pr.data.ok, true);
    const blocks = await waitForBlocks(g.base, g.token, sid, (bs) => bs.some((b) => b.kind === 'assistant' && b.segments.some((s) => s.type === 'text')));
    assert.equal(blocks[0].kind, 'user');
    assert.equal(blocks[0].text, 'Hello DSH');
    const reasoning = blocks.find((b) => b.kind === 'assistant' && b.segments.some((s) => s.type === 'reasoning'));
    assert.ok(reasoning.segments[0].text.includes('DSH thinking about Hello DSH'));
    const call = toolSegments(blocks)[0];
    assert.equal(call.name, 'bash');
    assert.equal(call.title, 'bash echo hi');
    assert.equal(call.result.text.trim(), 'hi');
    assert.equal(call.result.isError, false);
    assert.equal(textSegments(blocks)[0], 'DSH reply to: Hello DSH');
    let meta = null;
    for (let i = 0; i < 40; i++) {
      meta = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}`, t);
      if (meta.data.session.status === 'idle') break;
      await sleep(50);
    }
    assert.equal(meta.data.session.contextTokens, 250);

    // First run: headless profile, --json, stdin task, configured permission flags.
    let runs = readArgs(argsFile);
    assert.equal(runs.length, 1);
    // The per-run --patch overlay inserts the approval plugin (approvals are on in tests).
    assert.deepEqual(runs[0].slice(0, 3), ['--profile', 'headless', '--json']);
    assert.equal(runs[0][3], '--patch');
    assert.ok(runs[0][4].endsWith('.yml'));
    const patchText = fs.readFileSync(runs[0][4], 'utf8');
    assert.ok(patchText.includes('pocketharness-approval') && patchText.includes('dsh-approval.mjs'));
    assert.deepEqual(runs[0].slice(5), ['--permission-mode', 'workspace-write', '--approval-policy', 'never', '-']);

    // Second prompt resumes the dsh session.
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'Second one' } });
    await waitForBlocks(g.base, g.token, sid, (bs) => textSegments(bs).some((x) => x === 'DSH reply to: Second one'));
    runs = readArgs(argsFile);
    assert.equal(runs.length, 2);
    const si = runs[1].indexOf('--session-id');
    assert.ok(si >= 0);
    assert.deepEqual(runs[1].slice(si, si + 2), ['--session-id', 'dsh-session-0001']);

    // Failure final -> error block.
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'please fail' } });
    const failed = await waitForBlocks(g.base, g.token, sid, (bs) => bs.some((b) => b.kind === 'error'));
    const err = failed.find((b) => b.kind === 'error');
    assert.equal(err.errorCode, 'deepseek_error');
    assert.ok(err.message.includes('Mock DSH failure: boom'));

    // Attachments: a phone upload is copied for the agent and removed from the user storage.
    const up = await fetch(`${g.base}/api/uploads`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${g.token}`, 'Content-Type': 'text/plain', 'X-File-Name': 'note.txt' },
      body: 'attached hello',
    });
    assert.equal(up.status, 200);
    const upload = (await up.json()).upload;
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'check attachment', attachments: [{ id: upload.id, name: 'note.txt' }] } });
    const withAtt = await waitForBlocks(g.base, g.token, sid, (bs) => textSegments(bs).some((x) => x === 'DSH attachment content: attached hello'));
    const userBlock = withAtt.filter((b) => b.kind === 'user').pop();
    assert.deepEqual(userBlock.chips, [{ kind: 'attachment', name: 'note.txt', size: 14 }]);
    const files = await api(g.base, 'GET', '/api/user-files', t);
    assert.deepEqual(files.data.files, []);

    // Host storage attachment.
    const hostPath = path.join(fs.realpathSync(hostDir), 'host.txt');
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'check host file', attachments: [{ hostPath }] } });
    await waitForBlocks(g.base, g.token, sid, (bs) => textSegments(bs).some((x) => x === 'DSH attachment content: from host'));

    // Queue: a prompt sent while working is queued; edit / move / remove / send now.
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'slow job' } });
    await sleep(250);
    const q1 = await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'queued one' } });
    assert.equal(q1.data.ok, true);
    assert.equal(q1.data.queued, true);
    const q2 = await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'queued two' } });
    assert.equal(q2.data.queued, true);
    let q = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}/queue`, t);
    assert.deepEqual(q.data.items.map((x) => x.text), ['queued one', 'queued two']);
    let qa = await api(g.base, 'POST', '/api/control/queue_move', { ...t, body: { sessionId: sid, queuedUserTurnId: q2.data.queuedUserTurnId, toIndex: 0 } });
    assert.equal(qa.data.ok, true);
    q = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}/queue`, t);
    assert.deepEqual(q.data.items.map((x) => x.text), ['queued two', 'queued one']);
    qa = await api(g.base, 'POST', '/api/control/queue_edit', { ...t, body: { sessionId: sid, queuedUserTurnId: q1.data.queuedUserTurnId, text: 'queued edited' } });
    assert.equal(qa.data.ok, true);
    qa = await api(g.base, 'POST', '/api/control/queue_remove', { ...t, body: { sessionId: sid, queuedUserTurnId: q2.data.queuedUserTurnId } });
    assert.equal(qa.data.ok, true);
    q = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}/queue`, t);
    assert.deepEqual(q.data.items.map((x) => x.text), ['queued edited']);
    qa = await api(g.base, 'POST', '/api/control/queue_send_now', { ...t, body: { sessionId: sid, queuedUserTurnId: q1.data.queuedUserTurnId } });
    assert.equal(qa.data.ok, true);
    const afterSendNow = await waitForBlocks(g.base, g.token, sid, (bs) => bs.some((b) => b.kind === 'interrupted') && textSegments(bs).includes('DSH reply to: queued edited'));
    assert.ok(afterSendNow.some((b) => b.kind === 'interrupted'));
    for (let i = 0; i < 40; i++) {
      q = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}/queue`, t);
      if (q.data.items.length === 0) break;
      await sleep(50);
    }
    assert.equal(q.data.items.length, 0);

    // Interrupt while working leaves the queue alone.
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'slow again' } });
    await sleep(250);
    const st = await api(g.base, 'GET', '/api/control/status', t);
    assert.equal(st.data.ui.composer.primaryLabel, 'Interrupt');
    const intr = await api(g.base, 'POST', '/api/control/interrupt', { ...t, body: { sessionId: sid } });
    assert.equal(intr.data.ok, true);
    const afterIntr = await waitForBlocks(g.base, g.token, sid, (bs) => bs.filter((b) => b.kind === 'interrupted').length >= 2);
    assert.ok(afterIntr.filter((b) => b.kind === 'interrupted').length >= 2);
  } finally {
    await stopGateway(g);
  }
});

test('Antigravity CLI adapter: stream-json events, models probe, effort, conversation resume, failure, interrupt', async () => {
  const argsFile = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'ph-agy-')), 'args.jsonl');
  const agyCmd = `"${process.execPath}" "${MOCK_AGY}"`;
  const g = await startGateway({
    harness: 'antigravity',
    extraArgs: ['--agy-command', agyCmd],
    env: { MOCK_ARGS_FILE: argsFile },
  });
  const t = { token: g.token };
  try {
    const h = await api(g.base, 'GET', '/api/health', t);
    assert.equal(h.data.harness.id, 'antigravity');
    assert.deepEqual(h.data.harness.capabilities, ['view', 'send', 'interrupt', 'approvals', 'models', 'reasoning', 'newChat', 'open', 'files', 'queue', 'attachments', 'shellMode', 'slashCommands', 'moveSession', 'createProject']);

    // Models come from `agy models`.
    const models = await api(g.base, 'GET', '/api/control/models?projectId=no-project', t);
    assert.deepEqual(models.data.models.map((m) => m.name), ['gemini-4-neon-high', 'gemini-4-neon-medium']);
    assert.deepEqual(models.data.reasoning.levels, ['low', 'medium', 'high', 'xhigh', 'max']);

    const sid = await newChat(g.base, g.token);
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'Hello Agy' } });
    const blocks = await waitForBlocks(g.base, g.token, sid, (bs) => bs.some((b) => b.kind === 'turnSummary'));
    assert.equal(blocks[0].kind, 'user');
    const call = toolSegments(blocks)[0];
    assert.equal(call.name, 'run_command');
    assert.equal(call.title, 'run_command echo hi');
    assert.equal(call.result.text.trim(), 'hi');
    assert.equal(call.result.isError, false);
    // ACTIVE + DONE deltas are joined into one text block.
    assert.deepEqual(textSegments(blocks), ['Agy reply to: Hello Agy\n']);
    const summary = blocks.find((b) => b.kind === 'turnSummary');
    assert.equal(summary.durationMs, 1500);
    let meta = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}`, t);
    assert.equal(meta.data.session.contextTokens, 350);

    let runs = readArgs(argsFile);
    assert.equal(runs.length, 1);
    assert.deepEqual(runs[0], ['--input-format', 'stream-json', '--output-format', 'stream-json']);

    // Switch model + effort; the next prompt resumes the conversation.
    const setm = await api(g.base, 'POST', '/api/control/model', { ...t, body: { sessionId: sid, name: 'gemini-4-neon-high' } });
    assert.equal(setm.data.ok, true);
    const setr = await api(g.base, 'POST', '/api/control/reasoning', { ...t, body: { sessionId: sid, level: 'high' } });
    assert.equal(setr.data.ok, true);
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'Second question' } });
    await waitForBlocks(g.base, g.token, sid, (bs) => textSegments(bs).some((x) => x.startsWith('Agy reply to: Second question')));
    runs = readArgs(argsFile);
    assert.equal(runs.length, 2);
    const r2 = runs[1];
    assert.deepEqual(r2.slice(r2.indexOf('--conversation'), r2.indexOf('--conversation') + 2), ['--conversation', 'agy-conv-0001']);
    assert.deepEqual(r2.slice(r2.indexOf('--model'), r2.indexOf('--model') + 2), ['--model', 'gemini-4-neon-high']);
    assert.deepEqual(r2.slice(r2.indexOf('--effort'), r2.indexOf('--effort') + 2), ['--effort', 'high']);
    assert.ok(!r2.includes('-p'));

    // ACTIVE deltas only: the result response is shown once at the end.
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'delta only please' } });
    const deltaBlocks = await waitForBlocks(g.base, g.token, sid, (bs) => textSegments(bs).includes('Delta reply'));
    assert.equal(textSegments(deltaBlocks).filter((x) => x === 'Delta reply').length, 1);

    // ERROR result -> error block.
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'please fail' } });
    const failed = await waitForBlocks(g.base, g.token, sid, (bs) => bs.some((b) => b.kind === 'error'));
    const err = failed.find((b) => b.kind === 'error');
    assert.equal(err.errorCode, 'antigravity_error');
    assert.ok(err.message.includes('Mock Antigravity failure: boom'));

    // Interrupt while working.
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'slow job' } });
    await sleep(250);
    const st = await api(g.base, 'GET', '/api/control/status', t);
    assert.equal(st.data.ui.composer.primaryLabel, 'Interrupt');
    const intr = await api(g.base, 'POST', '/api/control/interrupt', { ...t, body: { sessionId: sid } });
    assert.equal(intr.data.ok, true);
    const after = await waitForBlocks(g.base, g.token, sid, (bs) => bs.some((b) => b.kind === 'interrupted'));
    assert.ok(after.some((b) => b.kind === 'interrupted'));
  } finally {
    await stopGateway(g);
  }
});

test('Gemini CLI and Qwen Code adapters: stream-json events, delta accumulation, resume, failure', async () => {
  const gemArgs = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'ph-gem-')), 'args.jsonl');
  const gemCmd = `"${process.execPath}" "${MOCK_GEMINI}"`;
  const g = await startGateway({
    harness: 'gemini',
    extraArgs: ['--gemini-command', gemCmd, '--gemini-model', 'gemini-test-model', '--gemini-models', 'gemini-test-model,gemini-other'],
    env: { MOCK_ARGS_FILE: gemArgs },
  });
  const t = { token: g.token };
  try {
    const h = await api(g.base, 'GET', '/api/health', t);
    assert.equal(h.data.harness.id, 'gemini');
    assert.deepEqual(h.data.harness.capabilities, ['view', 'send', 'interrupt', 'approvals', 'models', 'newChat', 'open', 'files', 'queue', 'attachments', 'shellMode', 'slashCommands', 'moveSession', 'createProject']);
    const models = await api(g.base, 'GET', '/api/control/models?projectId=no-project', t);
    assert.deepEqual(models.data.models.map((m) => m.name), ['gemini-test-model', 'gemini-other']);

    const sid = await newChat(g.base, g.token);
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'Hello Gemini' } });
    const blocks = await waitForBlocks(g.base, g.token, sid, (bs) => bs.some((b) => b.kind === 'turnSummary'));
    const call = toolSegments(blocks)[0];
    assert.equal(call.name, 'run_shell_command');
    assert.equal(call.title, 'run_shell_command echo hi');
    assert.equal(call.result.text.trim(), 'hi');
    // Deltas are not duplicated next to the final message.
    assert.deepEqual(textSegments(blocks), ['Gemini reply to: Hello Gemini']);
    assert.equal(blocks.find((b) => b.kind === 'turnSummary').durationMs, 2100);
    const meta = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}`, t);
    assert.equal(meta.data.session.contextTokens, 400);

    let runs = readArgs(gemArgs);
    assert.equal(runs.length, 1);
    assert.deepEqual(runs[0], ['--output-format', 'stream-json', '--approval-mode', 'yolo', '--model', 'gemini-test-model']);

    // Resume + delta-only answer.
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'delta only' } });
    const deltaBlocks = await waitForBlocks(g.base, g.token, sid, (bs) => textSegments(bs).includes('Gemini delta only text'));
    assert.equal(textSegments(deltaBlocks).filter((x) => x === 'Gemini delta only text').length, 1);
    runs = readArgs(gemArgs);
    assert.deepEqual(runs[1].slice(runs[1].indexOf('--resume'), runs[1].indexOf('--resume') + 2), ['--resume', 'gemini-session-0001']);

    // Error result.
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'please fail' } });
    const failed = await waitForBlocks(g.base, g.token, sid, (bs) => bs.some((b) => b.kind === 'error'));
    assert.ok(failed.find((b) => b.kind === 'error').message.includes('Mock Gemini failure: boom'));
  } finally {
    await stopGateway(g);
  }

  // ---- Qwen Code: Claude-like stream-json ----
  const qwenArgs = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'ph-qwen-')), 'args.jsonl');
  const qwenCmd = `"${process.execPath}" "${MOCK_QWEN}"`;
  const gq = await startGateway({
    harness: 'qwen',
    extraArgs: ['--qwen-command', qwenCmd, '--qwen-model', 'qwen-test'],
    env: { MOCK_ARGS_FILE: qwenArgs },
  });
  const tq = { token: gq.token };
  try {
    const h = await api(gq.base, 'GET', '/api/health', tq);
    assert.equal(h.data.harness.id, 'qwen');
    assert.deepEqual(h.data.harness.capabilities, ['view', 'send', 'interrupt', 'approvals', 'models', 'newChat', 'open', 'files', 'queue', 'attachments', 'shellMode', 'slashCommands', 'moveSession', 'createProject']);
    const sid = await newChat(gq.base, gq.token);
    await api(gq.base, 'POST', '/api/control/prompt', { ...tq, body: { sessionId: sid, text: 'Hello Qwen' } });
    const blocks = await waitForBlocks(gq.base, gq.token, sid, (bs) => bs.some((b) => b.kind === 'turnSummary'));
    const reasoning = blocks.find((b) => b.kind === 'assistant' && b.segments.some((s) => s.type === 'reasoning'));
    assert.ok(reasoning.segments[0].text.includes('Qwen thinking about Hello Qwen'));
    const call = toolSegments(blocks)[0];
    assert.equal(call.name, 'read_file');
    assert.equal(call.title, 'read_file README.md');
    assert.equal(call.result.text, '# readme');
    assert.deepEqual(textSegments(blocks), ['Qwen reply to: Hello Qwen']);
    assert.equal(blocks.find((b) => b.kind === 'turnSummary').durationMs, 777);
    const meta = await api(gq.base, 'GET', `/api/projects/no-project/sessions/${sid}`, tq);
    assert.equal(meta.data.session.contextTokens, 175);

    let runs = readArgs(qwenArgs);
    assert.equal(runs.length, 1);
    assert.deepEqual(runs[0], ['--output-format', 'stream-json', '--model', 'qwen-test', '--approval-mode', 'default']);

    await api(gq.base, 'POST', '/api/control/prompt', { ...tq, body: { sessionId: sid, text: 'Second Qwen' } });
    await waitForBlocks(gq.base, gq.token, sid, (bs) => textSegments(bs).includes('Qwen reply to: Second Qwen'));
    runs = readArgs(qwenArgs);
    assert.deepEqual(runs[1].slice(runs[1].indexOf('--resume'), runs[1].indexOf('--resume') + 2), ['--resume', 'qwen-session-0001']);

    await api(gq.base, 'POST', '/api/control/prompt', { ...tq, body: { sessionId: sid, text: 'please fail' } });
    const failed = await waitForBlocks(gq.base, gq.token, sid, (bs) => bs.some((b) => b.kind === 'error'));
    assert.ok(failed.find((b) => b.kind === 'error').message.includes('Mock Qwen failure: boom'));
  } finally {
    await stopGateway(gq);
  }
});

test('OpenCode adapter: JSONL events, models probe, session resume, attachments (-f), failure', async () => {
  const argsFile = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'ph-oc-')), 'args.jsonl');
  const ocCmd = `"${process.execPath}" "${MOCK_OPENCODE}"`;
  const g = await startGateway({
    harness: 'opencode',
    extraArgs: ['--opencode-command', ocCmd, '--opencode-model', 'mock/model-a'],
    env: { MOCK_ARGS_FILE: argsFile },
  });
  const t = { token: g.token };
  try {
    const h = await api(g.base, 'GET', '/api/health', t);
    assert.equal(h.data.harness.id, 'opencode');
    assert.deepEqual(h.data.harness.capabilities, ['view', 'send', 'interrupt', 'approvals', 'models', 'newChat', 'open', 'files', 'queue', 'attachments', 'slashCommands', 'moveSession', 'createProject']);
    const models = await api(g.base, 'GET', '/api/control/models?projectId=no-project', t);
    assert.deepEqual(models.data.models.map((m) => m.name), ['mock/model-a', 'mock/model-b']);

    const sid = await newChat(g.base, g.token);
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'Hello OpenCode' } });
    const blocks = await waitForBlocks(g.base, g.token, sid, (bs) => textSegments(bs).includes('OpenCode reply to: Hello OpenCode'));
    const reasoning = blocks.find((b) => b.kind === 'assistant' && b.segments.some((s) => s.type === 'reasoning'));
    assert.ok(reasoning.segments[0].text.includes('OpenCode thinking about Hello OpenCode'));
    const call = toolSegments(blocks)[0];
    assert.equal(call.name, 'read');
    assert.equal(call.title, 'read README.md');
    assert.equal(call.result.text, '# readme');
    let meta = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}`, t);
    assert.equal(meta.data.session.contextTokens, 230);

    let runs = readArgs(argsFile);
    assert.equal(runs.length, 1);
    assert.deepEqual(runs[0], ['run', '--format', 'json', '-m', 'mock/model-a']);

    // Switch model and resume the session.
    const setm = await api(g.base, 'POST', '/api/control/model', { ...t, body: { sessionId: sid, name: 'mock/model-b' } });
    assert.equal(setm.data.ok, true);
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'Second one' } });
    await waitForBlocks(g.base, g.token, sid, (bs) => textSegments(bs).includes('OpenCode reply to: Second one'));
    runs = readArgs(argsFile);
    assert.equal(runs.length, 2);
    assert.deepEqual(runs[1], ['run', '--format', 'json', '-s', 'opencode-session-0001', '-m', 'mock/model-b']);

    // Attachments are passed with -f.
    const up = await fetch(`${g.base}/api/uploads`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${g.token}`, 'Content-Type': 'text/plain', 'X-File-Name': 'note.txt' },
      body: 'opencode file',
    });
    assert.equal(up.status, 200);
    const upload = (await up.json()).upload;
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'check file', attachments: [{ id: upload.id }] } });
    await waitForBlocks(g.base, g.token, sid, (bs) => textSegments(bs).includes('OpenCode attachment content: opencode file'));
    runs = readArgs(argsFile);
    const last = runs[runs.length - 1];
    const fi = last.indexOf('-f');
    assert.ok(fi >= 0);
    assert.ok(last[fi + 1].endsWith('note.txt'));

    // Provider error -> error block.
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'please fail' } });
    const failed = await waitForBlocks(g.base, g.token, sid, (bs) => bs.some((b) => b.kind === 'error'));
    const err = failed.find((b) => b.kind === 'error');
    assert.equal(err.errorCode, 'opencode_error');
    assert.ok(err.message.includes('Mock OpenCode failure: boom'));
  } finally {
    await stopGateway(g);
  }
});

test('--harness auto: configured command → Bionic data → CLI on PATH → local OpenAI server', async () => {
  const emptyHome = fs.mkdtempSync(path.join(os.tmpdir(), 'ph-auto-bionic-'));
  const bionicHome = path.join(emptyHome, '.lmstudio');
  const noBins = () => false;

  // 1. An explicitly configured CLI command wins over everything else.
  let det = await detectHarness({ bionicHome, commandOnPath: noBins, commands: { deepseek: true }, probeOpenAi: false });
  assert.equal(det.id, 'deepseek');

  // 2. Bionic data folder is next.
  fs.mkdirSync(path.join(bionicHome, 'apps', 'bionic'), { recursive: true });
  det = await detectHarness({ bionicHome, commandOnPath: (bin) => bin === 'claude', probeOpenAi: false });
  assert.equal(det.id, 'bionic');

  // 3. Otherwise the first CLI on PATH, in priority order (claude → codex → dsh → agy → gemini → qwen → opencode).
  det = await detectHarness({ bionicHome: emptyHome, commandOnPath: (bin) => bin === 'agy' || bin === 'dsh', probeOpenAi: false });
  assert.equal(det.id, 'deepseek');
  det = await detectHarness({ bionicHome: emptyHome, commandOnPath: (bin) => bin === 'agy', probeOpenAi: false });
  assert.equal(det.id, 'antigravity');

  // 4. Nothing found -> null.
  det = await detectHarness({ bionicHome: emptyHome, commandOnPath: noBins, probeOpenAi: false });
  assert.equal(det, null);

  // 5. Gateway with `--harness auto` and a fake `dsh` on PATH picks the DeepSeek adapter.
  const binDir = fs.mkdtempSync(path.join(os.tmpdir(), 'ph-auto-bin-'));
  const fakeBin = path.join(binDir, process.platform === 'win32' ? 'dsh.cmd' : 'dsh');
  fs.writeFileSync(fakeBin, process.platform === 'win32' ? '@echo off\r\n' : '#!/bin/sh\nexit 0\n');
  if (process.platform !== 'win32') fs.chmodSync(fakeBin, 0o755);
  const basePath = process.env.PATH || process.env.Path || '';
  const g = await startGateway({
    harness: 'auto',
    extraArgs: ['--bionic-home', emptyHome],
    env: { PATH: `${binDir}${path.delimiter}${basePath}` },
  });
  try {
    const h = await api(g.base, 'GET', '/api/health', { token: g.token });
    assert.equal(h.data.harness.id, 'deepseek');
    assert.ok(h.data.harness.capabilities.includes('attachments'));
    assert.ok(g.log().includes('[auto] harness: deepseek'));
  } finally {
    await stopGateway(g);
  }

  // 6. An explicit adapter option makes auto pick that CLI even without PATH.
  const dshCmd = `"${process.execPath}" "${MOCK_DSH}"`;
  const g2 = await startGateway({
    harness: 'auto',
    extraArgs: ['--bionic-home', emptyHome, '--dsh-command', dshCmd],
  });
  try {
    const h = await api(g2.base, 'GET', '/api/health', { token: g2.token });
    assert.equal(h.data.harness.id, 'deepseek');
    assert.ok(g2.log().includes('[auto] harness: deepseek'));
  } finally {
    await stopGateway(g2);
  }

  // 7. Bionic data folder + auto -> the Bionic adapter.
  const g3 = await startGateway({
    harness: 'auto',
    extraArgs: ['--bionic-home', bionicHome],
  });
  try {
    const h = await api(g3.base, 'GET', '/api/health', { token: g3.token });
    assert.equal(h.data.harness.id, 'bionic');
    assert.ok(h.data.harness.capabilities.includes('moveSession'));
    assert.ok(h.data.harness.capabilities.includes('createProject'));
  } finally {
    await stopGateway(g3);
  }
});
