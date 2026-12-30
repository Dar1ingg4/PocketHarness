// Session export: Markdown / JSON rendering and the gateway export endpoint.
// Run with: node --test bridge/test/
import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { startMockOpenAi } from './mock-openai.mjs';
import {
  renderExportMarkdown,
  renderFileChanges,
  buildExportJson,
  collectSessionBlocks,
  exportFileName,
} from '../export.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const BRIDGE = path.resolve(HERE, '..', 'bridge.mjs');
const TEST_CLIENT_ID = 'a1b2c3d4e5f60718293a4b5c6d7e8f90';
const defaultTokens = new Map();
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

async function startGateway({ harness, extraArgs = [], env = {} }) {
  const port = await freePort();
  const home = env.POCKETHARNESS_HOME || fs.mkdtempSync(path.join(os.tmpdir(), 'pocketharness-export-'));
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
        const g = { child, base, home, port, log: () => out, token: await provisionDevice(base) };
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
    token: null, headers: hdr, body: { id: req.requestId, scopes: ['view', 'send', 'models'], remember: true },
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

test('renderExportMarkdown renders user, assistant text, reasoning, tools, diffs and errors', () => {
  const blocks = [
    { id: 'u1', kind: 'user', text: 'Fix the tests', chips: [{ kind: 'path', path: 'lib/app.dart' }], images: [{ name: 'shot.png' }] },
    {
      id: 'a1',
      kind: 'assistant',
      segments: [
        { type: 'reasoning', text: 'Let me look at the failing test.' },
        { type: 'toolCall', call: { id: 'c1', name: 'shell_command', title: 'Run tests', paramsText: '{"command":"flutter test"}' } },
        { type: 'text', text: 'I fixed **it**.' },
      ],
    },
    {
      id: 't1',
      kind: 'toolResult',
      call: {
        id: 'c1',
        name: 'edit_file_tool',
        title: 'Edit file',
        result: {
          text: 'Edited lib/app.dart',
          fileChanged: { path: 'lib/app.dart', added: 2, removed: 1, changes: [{ from: 'old line', to: 'new line 1\nnew line 2', fromLine: 10, toLine: 10 }] },
        },
      },
    },
    { id: 'ts1', kind: 'turnSummary', durationMs: 12345 },
    { id: 'e1', kind: 'elicitation', title: 'Allow?', question: 'Run rm -rf?', status: 'answered', answers: [{ answer: 'Allow' }] },
    { id: 'er1', kind: 'error', text: 'boom' },
    { id: 'in1', kind: 'interrupted' },
    { id: 'sc1', kind: 'slashCommand', command: 'compact' },
  ];
  const md = renderExportMarkdown(blocks, {
    title: 'My chat',
    hostname: 'PC-1',
    harness: 'Bionic',
    projectName: 'No Project',
    sessionId: 'sess-1234',
    exportedAt: '2026-01-01T00:00:00.000Z',
  });
  assert.ok(md.startsWith('# My chat\n'), md);
  assert.ok(md.includes('- **PC:** PC-1'));
  assert.ok(md.includes('- **Harness:** Bionic'));
  assert.ok(md.includes('- **Session:** `sess-1234`'));
  assert.ok(md.includes('## User\n\nFix the tests'));
  assert.ok(md.includes('- Attachment (path): `lib/app.dart`'));
  assert.ok(md.includes('- Image: shot.png'));
  assert.ok(md.includes('<summary>Reasoning</summary>'));
  assert.ok(md.includes('Let me look at the failing test.'));
  assert.ok(md.includes('🔧 **Run tests** (`shell_command`)'));
  assert.ok(md.includes('```json\n{"command":"flutter test"}\n```'));
  assert.ok(md.includes('## Assistant\n\nI fixed **it**.'));
  assert.ok(md.includes('**Changed file:** `lib/app.dart` (+2 / -1)'));
  assert.ok(md.includes('```diff\n-old line\n+new line 1\n+new line 2\n```'));
  assert.ok(md.includes('_Worked for 12.3s_'));
  assert.ok(md.includes('Run rm -rf?'));
  assert.ok(md.includes('> **Answer:** Allow'));
  assert.ok(md.includes('> **Error:** boom'));
  assert.ok(md.includes('> _Interrupted_'));
  assert.ok(md.includes('> `/compact`'));
});

test('renderFileChanges handles empty and truncated changes', () => {
  assert.equal(renderFileChanges(null), '');
  assert.equal(renderFileChanges({ path: 'a', changes: [] }), '');
  const t = renderFileChanges({ path: 'a', added: 1, removed: 0, changes: [{ from: '', to: 'x' }], changesTruncated: true });
  assert.ok(t.includes('+x'));
  assert.ok(t.includes('more changes are shown on the PC'));
});

test('buildExportJson wraps blocks with metadata; exportFileName is ASCII-safe', () => {
  const j = buildExportJson([{ id: 'b1', kind: 'user', text: 'hi' }], {
    title: 'Привет мир!',
    hostname: 'PC',
    harness: 'Codex',
    projectId: 'p1',
    projectName: 'Proj',
    sessionId: 'abcdef123456',
    exportedAt: '2026-01-01T00:00:00.000Z',
  });
  assert.equal(j.ok, true);
  assert.equal(j.format, 'pocketharness-export');
  assert.equal(j.version, 1);
  assert.equal(j.count, 1);
  assert.equal(j.project.id, 'p1');
  assert.equal(j.session.id, 'abcdef123456');
  assert.equal(j.blocks[0].text, 'hi');
  assert.match(exportFileName('Привет мир!', 'abcdef123456', 'md'), /^[a-z0-9-]+-abcdef12\.md$/);
  assert.equal(exportFileName('', 'sid', 'json'), 'chat-sid.json');
});

test('collectSessionBlocks walks nextOlder pages, de-duplicates and stops on a stuck cursor', async () => {
  const p1 = [
    { id: 'b1', kind: 'user', text: 'one' },
    { id: 'b2', kind: 'assistant', segments: [{ type: 'text', text: 'two' }] },
  ];
  const p2 = [{ id: 'b0', kind: 'user', text: 'zero' }];
  const calls = [];
  const adapter = {
    async blocks(pid, sid, opts) {
      calls.push(opts.before || null);
      if (!opts.before) return { session: { id: sid, title: 'T' }, blocks: p1, nextOlder: 'b1' };
      if (opts.before === 'b1') return { blocks: p2, nextOlder: null };
      return { blocks: [] };
    },
  };
  const res = await collectSessionBlocks(adapter, 'p', 's');
  assert.deepEqual(calls, [null, 'b1']);
  assert.deepEqual(res.blocks.map((b) => b.id), ['b0', 'b1', 'b2']);
  assert.equal(res.session.title, 'T');

  // An adapter that ignores `before` must not loop forever.
  let n = 0;
  const stuck = {
    async blocks() {
      n++;
      return { blocks: [{ id: 'x', kind: 'user', text: 'x' }], nextOlder: 'cursor' };
    },
  };
  const res2 = await collectSessionBlocks(stuck, 'p', 's');
  assert.equal(res2.blocks.length, 1);
  assert.equal(n, 2);
});

test('gateway export endpoint: Markdown and JSON for a real session', async () => {
  const mock = await startMockOpenAi();
  const g = await startGateway({
    harness: 'openai',
    extraArgs: ['--openai-base', `http://127.0.0.1:${mock.port}/v1`],
  });
  try {
    const nc = await api(g.base, 'POST', '/api/control/new_chat', { body: {} });
    const sid = nc.data.sessionId;
    const pr = await api(g.base, 'POST', '/api/control/prompt', { body: { sessionId: sid, text: 'hello export' } });
    assert.equal(pr.data.ok, true, JSON.stringify(pr.data));
    await waitForBlocks(g.base, sid, (bs) => bs.some((b) => b.kind === 'assistant'));

    // Markdown
    const mdRes = await fetch(`${g.base}/api/projects/no-project/sessions/${sid}/export?format=md`, {
      headers: { Authorization: `Bearer ${g.token}` },
    });
    assert.equal(mdRes.status, 200);
    assert.match(mdRes.headers.get('content-type') || '', /text\/markdown/);
    assert.match(mdRes.headers.get('content-disposition') || '', /attachment; filename=".+\.md"/);
    const md = await mdRes.text();
    assert.ok(md.includes('## User\n\nhello export'), md);
    assert.ok(md.includes('## Assistant\n\nMock reply to: hello export'), md);
    assert.ok(md.includes('<summary>Reasoning</summary>'));
    assert.ok(md.includes('Mock reasoning trace'));
    assert.ok(md.includes('- **Harness:**'));

    // JSON
    const jsRes = await fetch(`${g.base}/api/projects/no-project/sessions/${sid}/export?format=json`, {
      headers: { Authorization: `Bearer ${g.token}` },
    });
    assert.equal(jsRes.status, 200);
    assert.match(jsRes.headers.get('content-type') || '', /application\/json/);
    const bundle = await jsRes.json();
    assert.equal(bundle.format, 'pocketharness-export');
    assert.equal(bundle.session.id, sid);
    assert.equal(bundle.project.id, 'no-project');
    assert.ok(bundle.blocks.some((b) => b.kind === 'user' && b.text === 'hello export'));
    assert.ok(bundle.blocks.some((b) => b.kind === 'assistant'));

    // Unknown session → 404 error JSON
    const missing = await api(g.base, 'GET', `/api/projects/no-project/sessions/does-not-exist/export`);
    assert.equal(missing.status, 404);

    // No token → 401
    const anon = await fetch(`${g.base}/api/projects/no-project/sessions/${sid}/export`, { headers: {} });
    assert.equal(anon.status, 401);
  } finally {
    await stopGateway(g);
    mock.server.close();
  }
});
