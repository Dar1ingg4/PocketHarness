/*
 * CLI harnesses at Bionic parity: projects (folders on the PC), moving chats,
 * shell approval modes, slash commands (/compact, /rename, Claude's headless
 * commands) and tool-result images served through the files capability.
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
const MOCK_CLI = path.join(HERE, 'mock-cli.mjs');
const PNG_1X1_B64 = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';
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
  let r = await api(base, 'POST', '/api/admin/password', { token: null, headers: hdr, body: { password: 'secret-1214' } });
  if (r.status !== 200) throw new Error('could not set password: ' + JSON.stringify(r));
  r = await api(base, 'POST', '/api/auth/request', {
    token: null, body: { password: 'secret-1214', deviceName: 'Parity runner', platform: 'test', clientId: TEST_CLIENT_ID },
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

async function startGateway({ harness, extraArgs = [], env = {} }) {
  const port = await freePort();
  const home = env.POCKETHARNESS_HOME || fs.mkdtempSync(path.join(os.tmpdir(), 'pocketharness-parity-'));
  const args = [BRIDGE, '--port', String(port), '--host', '127.0.0.1', '--no-discovery', '--harness', harness, ...extraArgs];
  const child = spawn(process.execPath, args, {
    env: mergeEnv({ ...env, POCKETHARNESS_HOME: home }),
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

function readJsonLines(file) {
  try {
    return fs.readFileSync(file, 'utf8').split('\n').filter(Boolean).map((l) => JSON.parse(l));
  } catch {
    return [];
  }
}

async function getBlocks(base, token, pid, sid) {
  const r = await api(base, 'GET', `/api/projects/${pid}/sessions/${sid}/blocks?limit=120`, { token });
  return r.data && r.data.blocks ? r.data.blocks : [];
}

async function waitForBlocks(base, token, pid, sid, pred, timeoutMs = 8000) {
  const started = Date.now();
  let last = null;
  while (Date.now() - started < timeoutMs) {
    last = await getBlocks(base, token, pid, sid);
    if (pred(last)) return last;
    await sleep(70);
  }
  throw new Error(`blocks condition not met; last: ${JSON.stringify(last)}`);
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

async function newChat(base, token, projectId) {
  const body = projectId ? { projectId } : {};
  const r = await api(base, 'POST', '/api/control/new_chat', { token, body });
  assert.equal(r.data.ok, true, JSON.stringify(r.data));
  return r.data.sessionId;
}

async function waitIdle(base, token, pid, sid, timeoutMs = 8000) {
  const started = Date.now();
  while (Date.now() - started < timeoutMs) {
    const r = await api(base, 'GET', `/api/projects/${pid}/sessions/${sid}`, { token });
    if (r.data && r.data.session && r.data.session.status === 'idle') return r.data.session;
    await sleep(60);
  }
  throw new Error('session did not become idle');
}

function samePath(a, b) {
  const na = path.resolve(String(a || ''));
  const nb = path.resolve(String(b || ''));
  return process.platform === 'win32' ? na.toLowerCase() === nb.toLowerCase() : na === nb;
}

test('Claude Code: projects, shell modes, headless slash commands, images (files)', async () => {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'ph-parity-claude-'));
  const argsFile = path.join(tmp, 'args.jsonl');
  const cwdFile = path.join(tmp, 'cwd.jsonl');
  const workDir = fs.mkdtempSync(path.join(os.tmpdir(), 'ph-parity-work-'));
  const claudeCmd = `"${process.execPath}" "${MOCK_CLAUDE}"`;
  const g = await startGateway({
    harness: 'claude',
    extraArgs: ['--claude-command', claudeCmd],
    env: { MOCK_ARGS_FILE: argsFile, MOCK_CWD_FILE: cwdFile },
  });
  const t = { token: g.token };
  try {
    const h = await api(g.base, 'GET', '/api/health', t);
    for (const cap of ['open', 'files', 'shellMode', 'slashCommands', 'moveSession', 'createProject']) {
      assert.ok(h.data.harness.capabilities.includes(cap), cap);
    }

    // ---- slash commands: static fallback before the first run ----
    let sc = await api(g.base, 'GET', '/api/control/slash-commands?projectId=no-project&sessionId=x', t);
    assert.equal(sc.data.supported, true);
    assert.equal(sc.data.source, 'static');
    const ids = sc.data.commands.map((c) => c.id);
    assert.deepEqual(ids.slice(0, 2), ['compact', 'rename']);
    assert.ok(ids.includes('code-review'));
    assert.equal(sc.data.commands.find((c) => c.id === 'compact').keyword, '/compact');
    assert.equal(sc.data.commands.find((c) => c.id === 'rename').mode, 'dialog');

    const sid = await newChat(g.base, g.token);
    let meta = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}`, t);
    assert.equal(meta.data.session.shellMode, 'autoReview'); // acceptEdits -> autoReview
    assert.ok(meta.data.session.workingDirectory);

    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'Hello parity' } });
    await waitForBlocks(g.base, g.token, 'no-project', sid, (bs) => bs.some((b) => b.kind === 'turnSummary'));
    await waitIdle(g.base, g.token, 'no-project', sid);

    // The init event lists Claude's headless commands: the catalogue follows it.
    sc = await api(g.base, 'GET', '/api/control/slash-commands?projectId=no-project&sessionId=' + sid, t);
    assert.equal(sc.data.source, 'cli');
    const cr = sc.data.commands.find((c) => c.id === 'code-review');
    assert.ok(cr && cr.aliases.includes('/review'));
    assert.ok(!sc.data.commands.some((c) => c.id === 'resume'), 'unknown commands are not offered');
    assert.ok(sc.data.commands.find((c) => c.id === 'usage').aliases.includes('/cost'));

    // ---- rename ----
    let r = await api(g.base, 'POST', '/api/control/slash_command', { ...t, body: { projectId: 'no-project', sessionId: sid, command: 'rename' } });
    assert.equal(r.data.ok, false);
    assert.equal(r.data.error, 'text_required');
    r = await api(g.base, 'POST', '/api/control/slash_command', { ...t, body: { projectId: 'no-project', sessionId: sid, command: 'rename', text: 'Parity chat' } });
    assert.equal(r.data.ok, true);
    assert.equal(r.data.verified, true);
    assert.equal(r.data.ui, 'dialog');
    meta = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}`, t);
    assert.equal(meta.data.session.title, 'Parity chat');
    assert.equal(meta.data.session.explicitName, true);

    // ---- native slash commands run through the CLI with the same session ----
    r = await api(g.base, 'POST', '/api/control/slash_command', { ...t, body: { projectId: 'no-project', sessionId: sid, command: 'context' } });
    assert.equal(r.data.ok, true);
    assert.equal(r.data.ui, 'direct');
    let blocks = await waitForBlocks(g.base, g.token, 'no-project', sid, (bs) => textSegments(bs).includes('Claude reply to: /context'));
    await waitIdle(g.base, g.token, 'no-project', sid);
    assert.ok(blocks.some((b) => b.kind === 'slashCommand' && b.text === '/context'));
    assert.ok(!blocks.some((b) => b.kind === 'user' && b.text === '/context'), 'slash commands are not user messages');
    let runs = readJsonLines(argsFile);
    let run = runs[runs.length - 1];
    assert.deepEqual(run.slice(run.indexOf('--resume'), run.indexOf('--resume') + 2), ['--resume', 'claude-session-0001']);

    r = await api(g.base, 'POST', '/api/control/slash_command', { ...t, body: { projectId: 'no-project', sessionId: sid, command: 'compact' } });
    assert.equal(r.data.ok, true);
    blocks = await waitForBlocks(g.base, g.token, 'no-project', sid, (bs) => textSegments(bs).includes('Claude reply to: /compact'));
    await waitIdle(g.base, g.token, 'no-project', sid);
    assert.ok(blocks.some((b) => b.kind === 'slashCommand' && b.text === '/compact'));

    r = await api(g.base, 'POST', '/api/control/slash_command', { ...t, body: { projectId: 'no-project', sessionId: sid, command: 'nope' } });
    assert.equal(r.data.ok, false);
    assert.equal(r.data.error, 'unknown_slash_command');
    r = await api(g.base, 'POST', '/api/control/slash_command', { ...t, body: { projectId: 'no-project', sessionId: sid, command: 'context', text: 'extra' } });
    assert.equal(r.data.ok, false);
    assert.equal(r.data.error, 'unexpected_arguments');

    // Typing "/usage" as a message runs the command too (API clients that do not use the command list).
    r = await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { projectId: 'no-project', sessionId: sid, text: '/usage' } });
    assert.equal(r.data.ok, true);
    assert.equal(r.data.slashCommand, 'usage');
    blocks = await waitForBlocks(g.base, g.token, 'no-project', sid, (bs) => textSegments(bs).includes('Claude reply to: /usage'));
    await waitIdle(g.base, g.token, 'no-project', sid);
    assert.ok(blocks.some((b) => b.kind === 'slashCommand' && b.text === '/usage'));
    assert.ok(!blocks.some((b) => b.kind === 'user' && b.text === '/usage'));

    // ---- shell modes map onto --permission-mode ----
    const lastArgs = () => {
      const all = readJsonLines(argsFile);
      return all[all.length - 1];
    };
    const permMode = (args) => {
      const i = args.indexOf('--permission-mode');
      return i >= 0 ? args[i + 1] : null;
    };
    r = await api(g.base, 'POST', '/api/control/shell_mode', { ...t, body: { projectId: 'no-project', sessionId: sid, mode: 'bogus' } });
    assert.equal(r.data.error, 'bad_shell_mode');
    r = await api(g.base, 'POST', '/api/control/shell_mode', { ...t, body: { projectId: 'no-project', sessionId: sid, mode: 'manualReview' } });
    assert.equal(r.data.ok, true);
    assert.equal(r.data.shellMode, 'manualReview');
    assert.equal(r.data.changed, true);
    assert.equal(r.data.verified, true);
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'Manual review run' } });
    await waitForBlocks(g.base, g.token, 'no-project', sid, (bs) => textSegments(bs).includes('Claude reply to: Manual review run'));
    await waitIdle(g.base, g.token, 'no-project', sid);
    assert.equal(permMode(lastArgs()), 'default');
    meta = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}`, t);
    assert.equal(meta.data.session.shellMode, 'manualReview');

    r = await api(g.base, 'POST', '/api/control/shell_mode', { ...t, body: { projectId: 'no-project', sessionId: sid, mode: 'allowAll' } });
    assert.equal(r.data.ok, true);
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'Allow all run' } });
    await waitForBlocks(g.base, g.token, 'no-project', sid, (bs) => textSegments(bs).includes('Claude reply to: Allow all run'));
    await waitIdle(g.base, g.token, 'no-project', sid);
    assert.equal(permMode(lastArgs()), 'bypassPermissions');

    r = await api(g.base, 'POST', '/api/control/shell_mode', { ...t, body: { projectId: 'no-project', sessionId: sid, mode: 'off' } });
    assert.equal(r.data.ok, true);
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'Off run' } });
    await waitForBlocks(g.base, g.token, 'no-project', sid, (bs) => textSegments(bs).includes('Claude reply to: Off run'));
    await waitIdle(g.base, g.token, 'no-project', sid);
    assert.equal(permMode(lastArgs()), 'plan');

    // ---- projects: create, validate, sessions per project, working folder ----
    r = await api(g.base, 'POST', '/api/control/create_project', { ...t, body: { name: '   ' } });
    assert.equal(r.data.error, 'name_required');
    r = await api(g.base, 'POST', '/api/control/create_project', { ...t, body: { name: 'x'.repeat(121) } });
    assert.equal(r.data.error, 'project_name_too_long');
    r = await api(g.base, 'POST', '/api/control/create_project', { ...t, body: { name: 'Missing', workingDirectory: path.join(tmp, 'no-such-folder') } });
    assert.equal(r.data.ok, false);
    assert.equal(r.data.error, 'create_project_failed');
    assert.ok(r.data.detail.includes('does not exist'));
    r = await api(g.base, 'POST', '/api/control/create_project', { ...t, body: { name: 'A file', workingDirectory: argsFile } });
    assert.equal(r.data.error, 'create_project_failed');
    assert.ok(r.data.detail.includes('not a folder'));

    const docs = await api(g.base, 'POST', '/api/control/create_project', { ...t, body: { name: 'Docs' } });
    assert.equal(docs.data.ok, true);
    assert.equal(docs.data.project.name, 'Docs');
    assert.equal(docs.data.project.sessionCount, 0);
    const work = await api(g.base, 'POST', '/api/control/create_project', { ...t, body: { name: 'Work', workingDirectory: `  ${workDir}  ` } });
    assert.equal(work.data.ok, true);
    assert.ok(samePath(work.data.project.workingDirectory, workDir), work.data.project.workingDirectory);
    const workId = work.data.project.id;

    let projects = await api(g.base, 'GET', '/api/projects', t);
    assert.deepEqual(projects.data.projects.map((p) => p.name), ['No Project', 'Docs', 'Work']);
    assert.equal(projects.data.projects[0].sessionCount, 1);

    // A new chat in a project starts the CLI in that project's folder.
    const sid2 = await newChat(g.base, g.token, workId);
    let ss = await api(g.base, 'GET', `/api/projects/${workId}/sessions`, t);
    assert.deepEqual(ss.data.sessions.map((s) => s.id), [sid2]);
    assert.equal((await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid2}`, t)).status, 404);
    assert.equal((await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid2}/blocks`, t)).status, 404);

    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid2, text: 'Where am I' } });
    await waitForBlocks(g.base, g.token, workId, sid2, (bs) => textSegments(bs).includes('Claude reply to: Where am I'));
    await waitIdle(g.base, g.token, workId, sid2);
    let cwds = readJsonLines(cwdFile);
    assert.ok(samePath(cwds[cwds.length - 1], workDir), `cwd ${cwds[cwds.length - 1]} != ${workDir}`);
    assert.ok(!readJsonLines(argsFile).pop().includes('--resume'), 'a fresh chat has no resume id');

    // ---- move_session: same session id, new project; the CLI session restarts with a transcript handoff ----
    r = await api(g.base, 'POST', '/api/control/move_session', { ...t, body: { projectId: 'no-project', sessionId: sid, targetProjectId: workId } });
    assert.equal(r.data.ok, true);
    assert.equal(r.data.moved, true);
    assert.equal(r.data.sessionId, sid);
    assert.equal(r.data.sourceRetained, false);
    assert.equal(r.data.verified, true);
    ss = await api(g.base, 'GET', '/api/projects/no-project/sessions', t);
    assert.ok(!ss.data.sessions.some((s) => s.id === sid));
    ss = await api(g.base, 'GET', `/api/projects/${workId}/sessions`, t);
    assert.ok(ss.data.sessions.some((s) => s.id === sid));
    assert.ok((await getBlocks(g.base, g.token, workId, sid)).length > 3);

    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'After move' } });
    const afterMove = await waitForBlocks(g.base, g.token, workId, sid, (bs) => textSegments(bs).some((x) => x.includes('Claude reply to:') && x.includes('After move')));
    await waitIdle(g.base, g.token, workId, sid);
    const reply = textSegments(afterMove).find((x) => x.includes('After move'));
    assert.ok(reply.includes('Earlier in this conversation'), 'transcript handoff is prepended');
    assert.ok(reply.includes('Hello parity'), 'the handoff carries the old conversation');
    assert.ok(!readJsonLines(argsFile).pop().includes('--resume'), 'the old CLI session belonged to the old folder');
    cwds = readJsonLines(cwdFile);
    assert.ok(samePath(cwds[cwds.length - 1], workDir));

    // The next message resumes the new CLI session and does not repeat the handoff.
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'Again' } });
    await waitForBlocks(g.base, g.token, workId, sid, (bs) => textSegments(bs).includes('Claude reply to: Again'));
    await waitIdle(g.base, g.token, workId, sid);
    const againArgs = readJsonLines(argsFile).pop();
    assert.deepEqual(againArgs.slice(againArgs.indexOf('--resume'), againArgs.indexOf('--resume') + 2), ['--resume', 'claude-session-0001']);

    // A command while the harness is working is refused, not queued.
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'slow job' } });
    await sleep(200);
    r = await api(g.base, 'POST', '/api/control/slash_command', { ...t, body: { projectId: workId, sessionId: sid, command: 'context' } });
    assert.equal(r.data.ok, false);
    assert.equal(r.data.error, 'session_busy');
    assert.equal((await api(g.base, 'POST', '/api/control/interrupt', { ...t, body: { sessionId: sid } })).data.ok, true);
    await waitForBlocks(g.base, g.token, workId, sid, (bs) => bs.some((b) => b.kind === 'interrupted'));
    await waitIdle(g.base, g.token, workId, sid);

    // move_session validation
    r = await api(g.base, 'POST', '/api/control/move_session', { ...t, body: { projectId: workId, sessionId: sid, targetProjectId: workId } });
    assert.equal(r.data.error, 'same_project');
    r = await api(g.base, 'POST', '/api/control/move_session', { ...t, body: { projectId: workId, sessionId: sid, targetProjectId: 'missing' } });
    assert.equal(r.data.error, 'destination_not_found');
    r = await api(g.base, 'POST', '/api/control/move_session', { ...t, body: { projectId: 'missing', sessionId: sid, targetProjectId: docs.data.project.id } });
    assert.equal(r.data.error, 'project_not_found');
    r = await api(g.base, 'POST', '/api/control/move_session', { ...t, body: { projectId: 'no-project', sessionId: sid, targetProjectId: docs.data.project.id } });
    assert.equal(r.data.error, 'session_not_found');
    r = await api(g.base, 'POST', '/api/control/move_session', { ...t, body: { sessionId: sid, targetProjectId: docs.data.project.id } });
    assert.equal(r.data.error, 'projectId_required');

    // open: focuses the chat and remembers its project for the next new chat
    r = await api(g.base, 'POST', '/api/control/open', { ...t, body: { projectId: workId, sessionId: sid } });
    assert.equal(r.data.ok, true);
    const sid3 = await newChat(g.base, g.token); // no projectId -> current project (Work)
    ss = await api(g.base, 'GET', `/api/projects/${workId}/sessions`, t);
    assert.ok(ss.data.sessions.some((s) => s.id === sid3));

    // ---- images in tool results are served through /api/projects/:pid/files/:key ----
    const sid4 = await newChat(g.base, g.token, 'no-project');
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid4, text: 'show image' } });
    const imgBlocks = await waitForBlocks(g.base, g.token, 'no-project', sid4, (bs) => textSegments(bs).includes('Image shown'));
    // move_session below rejects a session whose CLI process has not exited yet.
    await waitIdle(g.base, g.token, 'no-project', sid4);
    const readCall = toolSegments(imgBlocks).find((c) => c.name === 'Read');
    assert.ok(readCall && readCall.result);
    assert.equal(readCall.result.text.trim(), 'screenshot taken\n[image]');
    assert.equal(readCall.result.images.length, 1);
    const img = readCall.result.images[0];
    assert.equal(img.mime, 'image/png');
    assert.match(img.storeKey, /^[a-z2-7]{4,64}$/);
    assert.equal(img.url, `/api/projects/no-project/files/${img.storeKey}`);
    const fr = await fetch(`${g.base}${img.url}`, { headers: { Authorization: `Bearer ${g.token}` } });
    assert.equal(fr.status, 200);
    assert.equal(fr.headers.get('content-type'), 'image/png');
    const bytes = Buffer.from(await fr.arrayBuffer());
    assert.ok(bytes.equals(Buffer.from(PNG_1X1_B64, 'base64')));

    // The image URL follows the chat to its new project (Docs shares the gateway folder).
    r = await api(g.base, 'POST', '/api/control/move_session', { ...t, body: { projectId: 'no-project', sessionId: sid4, targetProjectId: docs.data.project.id } });
    assert.equal(r.data.ok, true);
    const movedBlocks = await getBlocks(g.base, g.token, docs.data.project.id, sid4);
    const movedImg = toolSegments(movedBlocks).find((c) => c.name === 'Read').result.images[0];
    assert.equal(movedImg.url, `/api/projects/${docs.data.project.id}/files/${movedImg.storeKey}`);
    const fr2 = await fetch(`${g.base}${movedImg.url}`, { headers: { Authorization: `Bearer ${g.token}` } });
    assert.equal(fr2.status, 200);
    assert.equal((await fetch(`${g.base}/api/projects/no-project/files/aaaa`, { headers: { Authorization: `Bearer ${g.token}` } })).status, 404);
    assert.equal((await fetch(`${g.base}/api/projects/no-project/files/NOPE`, { headers: { Authorization: `Bearer ${g.token}` } })).status, 400);
  } finally {
    await stopGateway(g);
  }
});

test('Codex: shell modes map onto --sandbox/-a, gateway /compact summarises and starts a fresh CLI session', async () => {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'ph-parity-codex-'));
  const argsFile = path.join(tmp, 'args.jsonl');
  const codexCmd = `"${process.execPath}" "${MOCK_CODEX}"`;
  const g = await startGateway({
    harness: 'codex',
    extraArgs: ['--codex-command', codexCmd, '--codex-model', 'gpt-5-codex'],
    env: { MOCK_ARGS_FILE: argsFile },
  });
  const t = { token: g.token };
  try {
    const sid = await newChat(g.base, g.token);
    const lastArgs = () => readJsonLines(argsFile).pop();
    const pair = (args, flag) => {
      const i = args.indexOf(flag);
      return i >= 0 ? args.slice(i, i + 2) : null;
    };

    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'First' } });
    await waitForBlocks(g.base, g.token, 'no-project', sid, (bs) => textSegments(bs).includes('Codex reply to: First'));
    await waitIdle(g.base, g.token, 'no-project', sid);
    let meta = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}`, t);
    assert.equal(meta.data.session.shellMode, 'autoReview');
    assert.equal(meta.data.session.contextTokens, 150);

    // off -> read-only sandbox
    let r = await api(g.base, 'POST', '/api/control/shell_mode', { ...t, body: { projectId: 'no-project', sessionId: sid, mode: 'off' } });
    assert.equal(r.data.ok, true);
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'Mode off' } });
    await waitForBlocks(g.base, g.token, 'no-project', sid, (bs) => textSegments(bs).includes('Codex reply to: Mode off'));
    await waitIdle(g.base, g.token, 'no-project', sid);
    assert.deepEqual(pair(lastArgs(), '--sandbox'), ['--sandbox', 'read-only']);

    // allowAll -> danger-full-access + never ask (the hook's on-request default does not apply)
    r = await api(g.base, 'POST', '/api/control/shell_mode', { ...t, body: { projectId: 'no-project', sessionId: sid, mode: 'allowAll' } });
    assert.equal(r.data.ok, true);
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'Mode all' } });
    await waitForBlocks(g.base, g.token, 'no-project', sid, (bs) => textSegments(bs).includes('Codex reply to: Mode all'));
    await waitIdle(g.base, g.token, 'no-project', sid);
    let args = lastArgs();
    assert.deepEqual(pair(args, '--sandbox'), ['--sandbox', 'danger-full-access']);
    assert.deepEqual(pair(args, '-a'), ['-a', 'never']);
    assert.equal(args.filter((x) => x === '-a').length, 1);

    // manualReview -> workspace-write + ask on request
    r = await api(g.base, 'POST', '/api/control/shell_mode', { ...t, body: { projectId: 'no-project', sessionId: sid, mode: 'manualReview' } });
    assert.equal(r.data.ok, true);
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'Mode manual' } });
    await waitForBlocks(g.base, g.token, 'no-project', sid, (bs) => textSegments(bs).includes('Codex reply to: Mode manual'));
    await waitIdle(g.base, g.token, 'no-project', sid);
    args = lastArgs();
    assert.deepEqual(pair(args, '--sandbox'), ['--sandbox', 'workspace-write']);
    assert.deepEqual(pair(args, '-a'), ['-a', 'on-request']);

    // ---- gateway /compact ----
    r = await api(g.base, 'POST', '/api/control/slash_command', { ...t, body: { projectId: 'no-project', sessionId: sid, command: 'compact' } });
    assert.equal(r.data.ok, true);
    assert.equal(r.data.slashCommand, 'compact');
    assert.equal(r.data.ui, 'direct');
    let compactBlocks = null;
    for (let i = 0; i < 100; i++) {
      meta = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}`, t);
      compactBlocks = await getBlocks(g.base, g.token, 'no-project', sid);
      if (meta.data.session.status === 'idle' && meta.data.session.contextTokens == null && compactBlocks.some((b) => b.kind === 'slashCommand')) break;
      await sleep(60);
    }
    assert.ok(compactBlocks.some((b) => b.kind === 'slashCommand' && b.text === '/compact'));
    assert.equal(meta.data.session.contextTokens, null);
    // the summarisation run started without a resume id
    assert.ok(!lastArgs().includes('resume'));
    // the summary itself is not appended to the transcript as a normal answer
    assert.ok(!textSegments(compactBlocks).some((x) => x.includes('Summarize the conversation below')));

    // the next message carries the summary and starts a fresh CLI session
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'After compact' } });
    const after = await waitForBlocks(g.base, g.token, 'no-project', sid, (bs) => textSegments(bs).some((x) => x.includes('Codex reply to:') && x.includes('After compact')));
    const reply = textSegments(after).find((x) => x.includes('After compact'));
    assert.ok(reply.includes('Summary of this conversation before the context was compacted'));
    assert.ok(reply.includes('Codex reply to: Summarize the conversation'));
    assert.ok(!lastArgs().includes('resume'));
    const userBlock = after.filter((b) => b.kind === 'user').pop();
    assert.equal(userBlock.text, 'After compact');
    await waitIdle(g.base, g.token, 'no-project', sid);

    // ... and then the new CLI session is resumed normally, without the summary again
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'Third' } });
    await waitForBlocks(g.base, g.token, 'no-project', sid, (bs) => textSegments(bs).includes('Codex reply to: Third'));
    await waitIdle(g.base, g.token, 'no-project', sid);
    const thirdArgs = lastArgs();
    assert.deepEqual(thirdArgs.slice(0, 3), ['exec', 'resume', 'codex-thread-0001']);

    // /rename typed as a plain message runs as the command
    r = await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: '/rename Renamed by send' } });
    assert.equal(r.data.ok, true);
    assert.equal(r.data.slashCommand, 'rename');
    meta = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}`, t);
    assert.equal(meta.data.session.title, 'Renamed by send');
  } finally {
    await stopGateway(g);
  }
});

test('Generic CLI: gateway /compact and projects work with any command', async () => {
  const workDir = fs.mkdtempSync(path.join(os.tmpdir(), 'ph-parity-cli-work-'));
  const cliCmd = `"${process.execPath}" "${MOCK_CLI}"`;
  const g = await startGateway({ harness: 'cli', extraArgs: ['--cli-command', cliCmd] });
  const t = { token: g.token };
  try {
    const h = await api(g.base, 'GET', '/api/health', t);
    assert.ok(h.data.harness.capabilities.includes('slashCommands'));
    assert.ok(h.data.harness.capabilities.includes('moveSession'));

    const sc = await api(g.base, 'GET', '/api/control/slash-commands?projectId=no-project&sessionId=x', t);
    assert.deepEqual(sc.data.commands.map((c) => c.id), ['compact', 'rename']);
    assert.equal(sc.data.commands[0].keyword, '/compact');

    const sid = await newChat(g.base, g.token);
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'Hello CLI' } });
    await waitForBlocks(g.base, g.token, 'no-project', sid, (bs) => textSegments(bs).includes('CLI reply to: Hello CLI'));
    await waitIdle(g.base, g.token, 'no-project', sid);

    const r = await api(g.base, 'POST', '/api/control/slash_command', { ...t, body: { projectId: 'no-project', sessionId: sid, command: 'compact' } });
    assert.equal(r.data.ok, true);
    let blocks = null;
    for (let i = 0; i < 100; i++) {
      blocks = await getBlocks(g.base, g.token, 'no-project', sid);
      if (blocks.some((b) => b.kind === 'slashCommand' && b.text === '/compact')) {
        const meta = await api(g.base, 'GET', `/api/projects/no-project/sessions/${sid}`, t);
        if (meta.data.session.status === 'idle') break;
      }
      await sleep(60);
    }
    assert.ok(blocks.some((b) => b.kind === 'slashCommand' && b.text === '/compact'));
    assert.ok(!textSegments(blocks).some((x) => x.includes('Summarize the conversation below')));

    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'Next' } });
    const after = await waitForBlocks(g.base, g.token, 'no-project', sid, (bs) => textSegments(bs).some((x) => x.includes('CLI reply to:') && x.includes('Next')));
    const reply = textSegments(after).find((x) => x.includes('Next'));
    assert.ok(reply.includes('Summary of this conversation before the context was compacted'));
    assert.ok(reply.includes('CLI reply to: Summarize the conversation'));
    assert.equal(after.filter((b) => b.kind === 'user').pop().text, 'Next');
    await waitIdle(g.base, g.token, 'no-project', sid);

    // projects: create a folder project and move the chat there
    const proj = await api(g.base, 'POST', '/api/control/create_project', { ...t, body: { name: 'Tmp', workingDirectory: workDir } });
    assert.equal(proj.data.ok, true);
    const pid = proj.data.project.id;
    const mv = await api(g.base, 'POST', '/api/control/move_session', { ...t, body: { projectId: 'no-project', sessionId: sid, targetProjectId: pid } });
    assert.equal(mv.data.ok, true);
    const moved = await api(g.base, 'GET', `/api/projects/${pid}/sessions/${sid}`, t);
    assert.equal(moved.status, 200);
    assert.ok(samePath(moved.data.session.workingDirectory, workDir));
    await api(g.base, 'POST', '/api/control/prompt', { ...t, body: { sessionId: sid, text: 'In project' } });
    const inProj = await waitForBlocks(g.base, g.token, pid, sid, (bs) => textSegments(bs).some((x) => x.includes('CLI reply to:') && x.includes('In project')));
    assert.ok(textSegments(inProj).find((x) => x.includes('In project')).includes('Earlier in this conversation'));
  } finally {
    await stopGateway(g);
  }
});
