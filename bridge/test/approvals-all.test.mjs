/*
 * Remote approvals across the remaining CLI harnesses: the gate hook used by
 * Gemini CLI and Antigravity, the PermissionRequest settings for Qwen Code,
 * the DeepSeek Harness plugin and the OpenCode plugin. Also covers the
 * DeepSeek model/shell overlays (per-run --patch YAML).
 */
import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn, spawnSync } from 'node:child_process';
import { fileURLToPath, pathToFileURL } from 'node:url';
import {
  buildDeepSeekPatch, deepseekShellModeDefault, DEEPSEEK_SHELL_MODES,
} from '../adapters/deepseek.mjs';
import { writeGeminiApprovalSettings, writeQwenApprovalSettings } from '../adapters/gemini.mjs';
import { ensureAgyApprovalHook } from '../adapters/antigravity.mjs';
import { installOpenCodeApprovalPlugin } from '../adapters/opencode.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const BRIDGE_DIR = path.resolve(HERE, '..');
const GATE_HOOK = path.join(BRIDGE_DIR, 'approval-gate-hook.mjs');
const MOCK_GEMINI = path.join(HERE, 'mock-gemini.mjs');
const TEST_CLIENT_ID = 'c1c2c3d4e5f60718293a4b5c6d7e8f92';
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const tmp = (prefix) => fs.mkdtempSync(path.join(os.tmpdir(), prefix));

function withEnv(vars, fn) {
  const saved = {};
  for (const k of Object.keys(vars)) {
    saved[k] = process.env[k];
    if (vars[k] === undefined) delete process.env[k];
    else process.env[k] = vars[k];
  }
  const restore = () => {
    for (const k of Object.keys(saved)) {
      if (saved[k] === undefined) delete process.env[k];
      else process.env[k] = saved[k];
    }
  };
  try {
    const r = fn();
    if (r && typeof r.then === 'function') return r.finally(restore);
    restore();
    return r;
  } catch (e) {
    restore();
    throw e;
  }
}

// Local stand-in for POST /api/internal/approval.
function startApprovalServer(respond = () => ({ behavior: 'allow' })) {
  const requests = [];
  const server = http.createServer((req, res) => {
    let raw = '';
    req.setEncoding('utf8');
    req.on('data', (c) => { raw += c; });
    req.on('end', () => {
      let body = null;
      try { body = JSON.parse(raw || '{}'); } catch {}
      requests.push({ url: req.url, token: req.headers['x-ph-approval-token'], body });
      const out = respond(body, requests.length);
      if (out === 'hang') return; // never answer
      const payload = JSON.stringify(out || {});
      res.writeHead(200, { 'Content-Type': 'application/json' });
      res.end(payload);
    });
  });
  return new Promise((resolve) => {
    server.listen(0, '127.0.0.1', () => {
      const port = server.address().port;
      resolve({
        url: `http://127.0.0.1:${port}/api/internal/approval`,
        token: 'gate-token-1',
        requests,
        close: () => new Promise((r) => server.close(() => r())),
      });
    });
  });
}

function runGateHook(env, input) {
  return new Promise((resolve) => {
    const child = spawn(process.execPath, [GATE_HOOK], { env: { ...process.env, ...env }, stdio: ['pipe', 'pipe', 'pipe'] });
    let out = '';
    let err = '';
    child.stdout.on('data', (c) => { out += c.toString(); });
    child.stderr.on('data', (c) => { err += c.toString(); });
    child.on('exit', (code) => {
      let decision = null;
      try { decision = JSON.parse(out.trim().split('\n').pop() || '{}'); } catch {}
      resolve({ code, out: out.trim(), err, decision });
    });
    child.stdin.end(JSON.stringify(input));
  });
}

test('DeepSeek patch YAML: approval plugin insert and agent-default-model override', () => {
  assert.equal(buildDeepSeekPatch({}), '');
  const pluginOnly = buildDeepSeekPatch({ pluginPath: 'C:\\ph\\dsh-approval.mjs' });
  assert.ok(pluginOnly.startsWith('- insert:\n'));
  assert.ok(pluginOnly.includes('- id: pocketharness-approval'));
  assert.ok(pluginOnly.includes('dsh-approval.mjs'));
  assert.ok(!pluginOnly.includes('agent-default-model'));

  const modelOnly = buildDeepSeekPatch({ model: 'deepseek/deepseek-chat', reasoning: 'high' });
  assert.ok(!modelOnly.includes('- insert:'));
  assert.deepEqual(modelOnly.split('\n').filter(Boolean), [
    '- id: agent-default-model',
    '  config:',
    '    provider: "deepseek"',
    '    model: "deepseek-chat"',
    '    reasoningEffort: "high"',
  ]);

  const plain = buildDeepSeekPatch({ provider: 'lmstudio', model: 'qwen3-coder', reasoning: '' });
  assert.ok(plain.includes('provider: "lmstudio"'));
  assert.ok(plain.includes('model: "qwen3-coder"'));
  assert.ok(!plain.includes('reasoningEffort'));

  const both = buildDeepSeekPatch({ pluginPath: '/p/dsh-approval.mjs', model: 'm1' });
  assert.ok(both.includes('- insert:') && both.includes('- id: agent-default-model'));
  assert.ok(both.includes('provider: "deepseek-official"'));
});

test('DeepSeek shell mode mapping', () => {
  assert.equal(deepseekShellModeDefault('read-only', 'ask'), 'off');
  assert.equal(deepseekShellModeDefault('danger-full-access', 'never'), 'allowAll');
  assert.equal(deepseekShellModeDefault('workspace-write', 'never'), 'off');
  assert.equal(deepseekShellModeDefault('workspace-write', 'ask'), 'manualReview');
  assert.equal(deepseekShellModeDefault('', ''), 'manualReview');
  assert.equal(DEEPSEEK_SHELL_MODES.off.permissionMode, 'read-only');
  assert.equal(DEEPSEEK_SHELL_MODES.allowAll.approvalPolicy, 'never');
});

test('Gemini and Qwen approval settings files point at the hook scripts', () => {
  const dir = tmp('ph-approval-settings-');
  const gpath = writeGeminiApprovalSettings(dir);
  assert.ok(gpath && fs.existsSync(gpath));
  const g = JSON.parse(fs.readFileSync(gpath, 'utf8'));
  assert.equal(g.hooks.BeforeTool[0].matcher, '.*');
  assert.equal(g.hooks.BeforeTool[0].hooks[0].type, 'command');
  assert.ok(g.hooks.BeforeTool[0].hooks[0].command.includes('approval-gate-hook.mjs'));

  const qpath = writeQwenApprovalSettings(dir);
  assert.ok(qpath && fs.existsSync(qpath));
  const q = JSON.parse(fs.readFileSync(qpath, 'utf8'));
  assert.equal(q.hooks.PermissionRequest[0].hooks[0].type, 'command');
  assert.ok(q.hooks.PermissionRequest[0].hooks[0].command.includes('approval-hook.mjs'));
});

test('Antigravity hook installer merges into existing hooks.json without dropping user hooks', () => {
  const home = tmp('ph-agy-hooks-');
  withEnv({ POCKETHARNESS_HOOKS_HOME: home }, () => {
    const dir = path.join(home, '.gemini', 'config');
    fs.mkdirSync(dir, { recursive: true });
    fs.writeFileSync(path.join(dir, 'hooks.json'), JSON.stringify({ 'my-own': { PreToolUse: [] } }));
    assert.equal(ensureAgyApprovalHook(), true);
    const doc = JSON.parse(fs.readFileSync(path.join(dir, 'hooks.json'), 'utf8'));
    assert.ok(doc['my-own'], 'user hooks kept');
    const h = doc['pocketharness-approval'];
    assert.ok(h && Array.isArray(h.PreToolUse));
    assert.equal(h.PreToolUse[0].matcher, '.*');
    assert.ok(h.PreToolUse[0].hooks[0].command.includes('approval-gate-hook.mjs'));
    // Idempotent.
    const before = fs.readFileSync(path.join(dir, 'hooks.json'), 'utf8');
    assert.equal(ensureAgyApprovalHook(), true);
    assert.equal(fs.readFileSync(path.join(dir, 'hooks.json'), 'utf8'), before);
  });
});

test('OpenCode plugin installer writes pocketharness-approval.js into the config dir', () => {
  const home = tmp('ph-oc-hooks-');
  withEnv({ POCKETHARNESS_HOOKS_HOME: home, OPENCODE_CONFIG_DIR: undefined }, () => {
    assert.equal(installOpenCodeApprovalPlugin(), true);
    const dest = path.join(home, '.config', 'opencode', 'plugin', 'pocketharness-approval.js');
    assert.ok(fs.existsSync(dest));
    const text = fs.readFileSync(dest, 'utf8');
    assert.ok(text.includes('permission.ask'));
    assert.equal(text, fs.readFileSync(path.join(BRIDGE_DIR, 'plugins', 'opencode-approval.js'), 'utf8'));
  });
});

test('gate hook: passive without env, policy decisions, phone round-trip and fail-closed', async () => {
  const input = { tool_name: 'run_shell_command', tool_input: { command: 'rm -rf build' }, cwd: '/work' };

  // Passive (no POCKETHARNESS_APPROVAL_*): prints {} and never blocks.
  const passive = await runGateHook({ POCKETHARNESS_APPROVAL_URL: '', POCKETHARNESS_APPROVAL_TOKEN: '', POCKETHARNESS_SESSION_ID: '' }, input);
  assert.equal(passive.code, 0);
  assert.deepEqual(passive.decision, {});

  const srv = await startApprovalServer((body, n) => (body && body.toolInput && body.toolInput.command === 'deny me' ? { behavior: 'deny', message: 'Nope from the phone.' } : { behavior: 'allow' }));
  const env = {
    POCKETHARNESS_APPROVAL_URL: srv.url,
    POCKETHARNESS_APPROVAL_TOKEN: srv.token,
    POCKETHARNESS_SESSION_ID: 'sid-gate',
    POCKETHARNESS_APPROVAL_TIMEOUT_MS: '8000',
  };
  try {
    // allowAll: never asks.
    const a = await runGateHook({ ...env, POCKETHARNESS_APPROVAL_POLICY: 'allowAll' }, input);
    assert.deepEqual(a.decision, { decision: 'allow' });
    assert.equal(srv.requests.length, 0);

    // Read-only tools are allowed without asking in every policy except off.
    const ro = await runGateHook({ ...env, POCKETHARNESS_APPROVAL_POLICY: 'manualReview' }, { tool_name: 'read_file', tool_input: { path: 'a.txt' } });
    assert.deepEqual(ro.decision, { decision: 'allow' });
    assert.equal(srv.requests.length, 0);

    // autoReview lets file edits through without asking.
    const edit = await runGateHook({ ...env, POCKETHARNESS_APPROVAL_POLICY: 'autoReview' }, { tool_name: 'write_file', tool_input: { path: 'a.txt' } });
    assert.deepEqual(edit.decision, { decision: 'allow' });
    assert.equal(srv.requests.length, 0);

    // manualReview asks the gateway for a shell command.
    const ask = await runGateHook({ ...env, POCKETHARNESS_APPROVAL_POLICY: 'manualReview' }, input);
    assert.deepEqual(ask.decision, { decision: 'allow' });
    assert.equal(srv.requests.length, 1);
    const req = srv.requests[0];
    assert.equal(req.token, srv.token);
    assert.equal(req.body.sessionId, 'sid-gate');
    assert.equal(req.body.toolName, 'run_shell_command');
    assert.equal(req.body.toolInput.command, 'rm -rf build');
    assert.equal(req.body.cwd, '/work');

    // Deny on the phone reaches the CLI.
    const denied = await runGateHook({ ...env, POCKETHARNESS_APPROVAL_POLICY: 'autoReview' }, { tool_name: 'run_shell_command', tool_input: { command: 'deny me' } });
    assert.equal(denied.decision.decision, 'deny');
    assert.equal(denied.decision.reason, 'Nope from the phone.');

    // off: editing/shell denied without asking.
    const off = await runGateHook({ ...env, POCKETHARNESS_APPROVAL_POLICY: 'off' }, input);
    assert.equal(off.decision.decision, 'deny');
    assert.equal(srv.requests.length, 2);

    // Unreachable gateway: fail closed.
    const dead = await runGateHook({ ...env, POCKETHARNESS_APPROVAL_URL: 'http://127.0.0.1:1/api/internal/approval', POCKETHARNESS_APPROVAL_POLICY: 'manualReview' }, input);
    assert.equal(dead.decision.decision, 'deny');
    assert.ok(String(dead.decision.reason).includes('no answer from the gateway'), dead.decision.reason);
  } finally {
    await srv.close();
  }
});

test('DeepSeek Harness approval plugin answers approval/request through the gateway', async () => {
  const srv = await startApprovalServer((body) => (body.toolInputDescription === 'deny' ? { behavior: 'deny', message: 'No.' } : { behavior: 'allow' }));
  const mod = await import(pathToFileURL(path.join(BRIDGE_DIR, 'plugins', 'dsh-approval.mjs')).href + `?t=${Date.now()}`);
  assert.equal(mod.name, 'pocketharness-approval');
  assert.equal(typeof mod.apply, 'function');
  let handler = null;
  mod.apply({ on: (ev, fn) => { assert.equal(ev, 'approval/request'); handler = fn; } });
  assert.equal(typeof handler, 'function');
  try {
    // Without the gateway env the listener delegates to the next answerer.
    const nextVal = await withEnv({
      POCKETHARNESS_APPROVAL_URL: undefined, POCKETHARNESS_APPROVAL_TOKEN: undefined, POCKETHARNESS_SESSION_ID: undefined,
    }, () => handler({ toolName: 'bash' }, async () => 'next-answerer'));
    assert.equal(nextVal, 'next-answerer');
    assert.equal(srv.requests.length, 0);

    const env = {
      POCKETHARNESS_APPROVAL_URL: srv.url,
      POCKETHARNESS_APPROVAL_TOKEN: srv.token,
      POCKETHARNESS_SESSION_ID: 'sid-dsh',
      POCKETHARNESS_WORKDIR: '/work',
    };
    const allowed = await withEnv(env, () => handler({ toolName: 'bash', reason: 'run tests' }, async () => 'next'));
    assert.equal(allowed, 'allowed-once');
    assert.equal(srv.requests[0].body.sessionId, 'sid-dsh');
    assert.equal(srv.requests[0].body.toolName, 'bash');
    assert.equal(srv.requests[0].body.toolInputDescription, 'run tests');

    const rejected = await withEnv(env, () => handler({ toolName: 'bash', reason: 'deny' }, async () => 'next'));
    assert.equal(rejected, 'rejected');
  } finally {
    await srv.close();
  }
});

test('OpenCode approval plugin flips permission.ask output to allow/deny', async () => {
  const dir = tmp('ph-oc-plugin-');
  const src = path.join(BRIDGE_DIR, 'plugins', 'opencode-approval.js');
  const p1 = path.join(dir, 'active.mjs');
  fs.copyFileSync(src, p1);
  const srv = await startApprovalServer((body) => (body.toolInput && body.toolInput.pattern === 'rm -rf *' ? { behavior: 'deny', message: 'No.' } : { behavior: 'allow' }));
  try {
    const env = {
      POCKETHARNESS_APPROVAL_URL: srv.url,
      POCKETHARNESS_APPROVAL_TOKEN: srv.token,
      POCKETHARNESS_SESSION_ID: 'sid-oc',
      POCKETHARNESS_WORKDIR: '/work',
    };
    const hooks = await withEnv(env, async () => {
      const mod = await import(pathToFileURL(p1).href + `?t=${Date.now()}`);
      assert.equal(mod.default.id, 'pocketharness-approval');
      return mod.default.server();
    });
    const out1 = { status: 'ask' };
    await hooks['permission.ask']({ title: 'bash', type: 'bash', sessionID: 'cli-1', metadata: { command: 'ls' } }, out1);
    assert.equal(out1.status, 'allow');
    assert.equal(srv.requests[0].body.sessionId, 'sid-oc');
    assert.equal(srv.requests[0].body.toolName, 'bash');
    assert.equal(srv.requests[0].body.toolInput.command, 'ls');
    assert.equal(srv.requests[0].body.cliSessionId, 'cli-1');

    const out2 = { status: 'ask' };
    await hooks['permission.ask']({ title: 'bash', type: 'bash', pattern: 'rm -rf *', metadata: {} }, out2);
    assert.equal(out2.status, 'deny');

    // Gateway down: deny.
    const down = await withEnv({ ...env, POCKETHARNESS_APPROVAL_URL: 'http://127.0.0.1:1/api/internal/approval' }, async () => {
      const mod = await import(pathToFileURL(p1).href + `?t=${Date.now()}-down`);
      return mod.default.server();
    });
    const out3 = { status: 'ask' };
    await down['permission.ask']({ title: 'bash', type: 'bash', metadata: {} }, out3);
    assert.equal(out3.status, 'deny');

    // Passive without env: leaves the permission untouched.
    const p2 = path.join(dir, 'passive.mjs');
    fs.copyFileSync(src, p2);
    const passive = await withEnv({
      POCKETHARNESS_APPROVAL_URL: undefined, POCKETHARNESS_APPROVAL_TOKEN: undefined, POCKETHARNESS_SESSION_ID: undefined,
    }, async () => {
      const mod = await import(pathToFileURL(p2).href + `?t=${Date.now()}`);
      return mod.default.server();
    });
    const out4 = { status: 'ask' };
    await passive['permission.ask']({ title: 'bash', type: 'bash', metadata: {} }, out4);
    assert.equal(out4.status, 'ask');
  } finally {
    await srv.close();
  }
});

// ---- Gateway integration: Gemini CLI gate hook --------------------------------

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
  const home = env.POCKETHARNESS_HOME || tmp('pocketharness-approvals-all-');
  const args = [path.join(BRIDGE_DIR, 'bridge.mjs'), '--port', String(port), '--host', '127.0.0.1', '--no-discovery', '--harness', harness, ...extraArgs];
  const child = spawn(process.execPath, args, {
    env: { ...process.env, POCKETHARNESS_HOME: home, POCKETHARNESS_HOOKS_HOME: tmp('ph-hooks-home-'), ...env },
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

function assistantText(blocks) {
  return blocks.filter((b) => b.kind === 'assistant').map((b) => (b.segments || []).map((s) => s.text || '').join(' ')).join(' ');
}

async function waitBlocks(base, token, sid, pred, timeoutMs = 10000) {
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

test('Gemini CLI: the BeforeTool gate hook asks the phone and Allow reaches the CLI', async () => {
  const gemCmd = `"${process.execPath}" "${MOCK_GEMINI}"`;
  const g = await startGateway({ harness: 'gemini', extraArgs: ['--gemini-command', gemCmd] });
  const t = { token: g.token };
  try {
    const h = await api(g.base, 'GET', '/api/health', t);
    assert.ok(h.data.harness.capabilities.includes('approvals'), 'approvals capability');
    const r = await api(g.base, 'POST', '/api/control/new_chat', { ...t, body: {} });
    const sid = r.data.sessionId;
    const meta0 = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}`, t);
    assert.equal(meta0.data.session.shellMode, 'manualReview');
    const p = await api(g.base, 'POST', '/api/control/prompt', { token: g.token, body: { sessionId: sid, text: 'needs approval' } });
    assert.equal(p.data.ok, true, JSON.stringify(p.data));

    const started = Date.now();
    let st = null;
    while (Date.now() - started < 8000) {
      st = await api(g.base, 'GET', '/api/control/status', t);
      if (st.data && st.data.ui && st.data.ui.pending) break;
      await sleep(50);
    }
    assert.ok(st.data.ui.pending, 'pending approval appeared');
    assert.equal(st.data.ui.pending.title, 'Allow run_shell_command?');
    assert.ok(st.data.ui.pending.question.includes('rm -rf build'), st.data.ui.pending.question);
    assert.deepEqual(st.data.ui.pending.choices, ['Allow', 'Deny']);

    const ans = await api(g.base, 'POST', '/api/control/answer', { ...t, body: { sessionId: sid, label: 'Allow' } });
    assert.equal(ans.data.ok, true);
    const blocks = await waitBlocks(g.base, g.token, sid, (bs) => bs.some((b) => b.kind === 'turnSummary'));
    assert.ok(assistantText(blocks).includes('"decision":"allow"'), assistantText(blocks));
  } finally {
    await stopGateway(g);
  }
});

test('DeepSeek Harness: model and effort picked in the app reach the per-run patch', async () => {
  const argsFile = path.join(tmp('ph-dsh-model-'), 'args.jsonl');
  const dshCmd = `"${process.execPath}" "${path.join(HERE, 'mock-dsh.mjs')}"`;
  const g = await startGateway({
    harness: 'deepseek',
    extraArgs: [
      '--dsh-command', dshCmd,
      '--dsh-models', 'deepseek-official/deepseek-v3.2,deepseek-official/deepseek-r1',
      '--dsh-model', 'deepseek-official/deepseek-v3.2',
      '--dsh-effort-levels', 'low,high',
      '--dsh-effort', 'high',
    ],
    env: { MOCK_ARGS_FILE: argsFile },
  });
  const t = { token: g.token };
  const readArgs = () => {
    try {
      return fs.readFileSync(argsFile, 'utf8').split('\n').filter(Boolean).map((l) => JSON.parse(l));
    } catch { return []; }
  };
  const patchOf = (run) => fs.readFileSync(run[run.indexOf('--patch') + 1], 'utf8');
  try {
    const h = await api(g.base, 'GET', '/api/health', t);
    assert.ok(h.data.harness.capabilities.includes('models'));
    assert.ok(h.data.harness.capabilities.includes('reasoning'));
    const m = await api(g.base, 'GET', '/api/control/models', t);
    assert.deepEqual(m.data.models.map((x) => x.name), ['deepseek-official/deepseek-v3.2', 'deepseek-official/deepseek-r1']);
    assert.equal(m.data.models[0].selected, true);
    assert.deepEqual(m.data.reasoning.levels, ['low', 'high']);
    assert.equal(m.data.reasoning.current, 'high');

    const nr = await api(g.base, 'POST', '/api/control/new_chat', { ...t, body: {} });
    const sid = nr.data.sessionId;
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'First' } });
    await waitBlocks(g.base, g.token, sid, (bs) => assistantText(bs).includes('DSH reply to: First'));
    for (let i = 0; i < 60; i++) {
      const meta = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}`, t);
      if (meta.data.session.status === 'idle') break;
      await sleep(50);
    }
    let runs = readArgs();
    assert.ok(runs.length >= 1);
    let patch = patchOf(runs[runs.length - 1]);
    assert.ok(patch.includes('- id: agent-default-model'), patch);
    assert.ok(patch.includes('provider: "deepseek-official"'), patch);
    assert.ok(patch.includes('model: "deepseek-v3.2"'), patch);
    assert.ok(patch.includes('reasoningEffort: "high"'), patch);

    const sm = await api(g.base, 'POST', '/api/control/model', { ...t, body: { sessionId: sid, name: 'deepseek-official/deepseek-r1' } });
    assert.equal(sm.data.ok, true);
    const sr = await api(g.base, 'POST', '/api/control/reasoning', { ...t, body: { sessionId: sid, level: 'low' } });
    assert.equal(sr.data.ok, true);

    const before = runs.length;
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'Second' } });
    await waitBlocks(g.base, g.token, sid, (bs) => assistantText(bs).includes('DSH reply to: Second'));
    for (let i = 0; i < 60; i++) {
      const meta = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}`, t);
      if (meta.data.session.status === 'idle') break;
      await sleep(50);
    }
    runs = readArgs();
    assert.ok(runs.length > before);
    patch = patchOf(runs[runs.length - 1]);
    assert.ok(patch.includes('model: "deepseek-r1"'), patch);
    assert.ok(patch.includes('reasoningEffort: "low"'), patch);
  } finally {
    await stopGateway(g);
  }
});
