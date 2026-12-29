// Tests for the live events channel (SSE): GET /api/events, POST /api/events/focus
// and the event hub (watcher-driven pushes, coalescing, revocation).
// Run with: node --test bridge/test/*.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { startMockOpenAi } from './mock-openai.mjs';
import { createEventHub, EVENTS_PROTOCOL, HEARTBEAT_MS } from '../events.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const BRIDGE = path.resolve(HERE, '..', 'bridge.mjs');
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

async function startGateway({ harness, extraArgs = [], env = {} }) {
  const port = await freePort();
  const home = env.POCKETHARNESS_HOME || fs.mkdtempSync(path.join(os.tmpdir(), 'pocketharness-events-'));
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
        const g = { child, base, home, port, log: () => out };
        g.token = await provisionDevice(base);
        g.device = (await api(base, 'GET', '/api/auth/me', { token: g.token })).data;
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
    token: null, body: { password: 'secret-1214', deviceName: 'Events test', platform: 'test', clientId: TEST_CLIENT_ID },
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

// Minimal SSE reader: collects parsed { event, data } frames.
async function openEvents(base, token) {
  const ctrl = new AbortController();
  const res = await fetch(base + '/api/events', {
    headers: { Authorization: `Bearer ${token}`, Accept: 'text/event-stream' },
    signal: ctrl.signal,
  });
  const events = [];
  const comments = [];
  let ended = false;
  const pump = (async () => {
    let buf = '';
    const dec = new TextDecoder();
    try {
      const reader = res.body.getReader();
      for (;;) {
        const { value, done } = await reader.read();
        if (done) break;
        buf += dec.decode(value, { stream: true });
        let i;
        while ((i = buf.indexOf('\n\n')) >= 0) {
          const frame = buf.slice(0, i);
          buf = buf.slice(i + 2);
          let ev = 'message';
          const data = [];
          for (const line of frame.split('\n')) {
            if (line.startsWith('event:')) ev = line.slice(6).trim();
            else if (line.startsWith('data:')) data.push(line.slice(5).trim());
            else if (line.startsWith(':')) comments.push(line);
          }
          if (data.length) {
            let j = null;
            try { j = JSON.parse(data.join('\n')); } catch {}
            events.push({ event: ev, data: j });
          }
        }
      }
    } catch {}
    ended = true;
  })();
  return { res, events, comments, pump, isEnded: () => ended, close: () => ctrl.abort() };
}

async function waitForEvent(conn, pred, timeoutMs = 8000) {
  const started = Date.now();
  while (Date.now() - started < timeoutMs) {
    const hit = conn.events.find(pred);
    if (hit) return hit;
    await sleep(30);
  }
  throw new Error(`event not received in ${timeoutMs}ms; got: ${JSON.stringify(conn.events.map((e) => e.event))}`);
}

test('SSE hub: hello, focus, watcher-driven session/queue updates, coalescing, revocation', async () => {
  assert.equal(EVENTS_PROTOCOL, 1);
  assert.ok(HEARTBEAT_MS >= 10000);

  const fake = {
    id: 'fake',
    capabilities: ['view', 'send', 'queue'],
    controlJson: { ok: true, available: true, connected: true, ui: { active: true, composer: { sessionId: 's1', primaryLabel: 'Send' }, pending: null, tabs: [] } },
    sessionJson: { project: { id: 'p1', name: 'P' }, session: { id: 's1', title: 'Chat' }, headEntryId: 'h1', totalEntries: 1 },
    queueJson: { ok: true, items: [] },
    watchCb: null,
    async controlStatus() { return this.controlJson; },
    async session(pid, sid) {
      if (pid !== 'p1' || sid !== 's1') { const e = new Error('not found'); e.status = 404; e.code = 'not_found'; throw e; }
      return this.sessionJson;
    },
    async queue() { return this.queueJson; },
    watch(cb) { this.watchCb = cb; return { close() { this.closed = true; } }; },
  };
  const auth = { authenticate: (t) => (t === 'tok' ? { id: 'dev_1', name: 'Unit phone', scopes: ['view'] } : null) };
  const hub = createEventHub({ getAdapter: () => fake, getAuth: () => auth, version: 'test' });

  const server = http.createServer(async (req, res) => {
    const url = new URL(req.url || '/', 'http://localhost');
    if (req.method === 'GET' && url.pathname === '/api/events') {
      hub.handleStream(req, res, { id: 'dev_1', name: 'Unit phone', scopes: ['view'] }, 'tok');
      return;
    }
    if (req.method === 'POST' && url.pathname === '/api/events/focus') {
      let body = '';
      for await (const c of req) body += c;
      hub.handleFocus(req, res, { id: 'dev_1', name: 'Unit phone', scopes: ['view'] }, JSON.parse(body || '{}'));
      return;
    }
    res.writeHead(404);
    res.end();
  });
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  const base = `http://127.0.0.1:${server.address().port}`;
  const conn = await openEvents(base, 'tok');
  try {
    assert.equal(conn.res.status, 200);
    assert.match(conn.res.headers.get('content-type') || '', /text\/event-stream/);
    const hello = await waitForEvent(conn, (e) => e.event === 'hello');
    assert.equal(hello.data.protocol, 1);
    assert.match(hello.data.streamId, /^s_[0-9a-f]{16}$/);
    assert.equal(hello.data.heartbeatMs, HEARTBEAT_MS);
    const streamId = hello.data.streamId;

    // The first tick pushes the composer status.
    const first = await waitForEvent(conn, (e) => e.event === 'control.status');
    assert.equal(first.data.ui.composer.sessionId, 's1');

    // A watcher must be installed lazily on the first stream.
    assert.equal(typeof fake.watchCb, 'function');

    // No session events before the stream focuses on a session.
    await sleep(1100);
    assert.ok(!conn.events.some((e) => e.event === 'session.updated' || e.event === 'queue'));

    // Focus on a session: session.updated + queue arrive (snapshot), sessions.changed after a watcher event.
    const f = await api(base, 'POST', '/api/events/focus', { token: 'tok', body: { streamId, projectId: 'p1', sessionId: 's1' } });
    assert.equal(f.status, 200);
    assert.equal(f.data.ok, true);
    assert.equal(f.data.focused, true);
    const snap = await waitForEvent(conn, (e) => e.event === 'session.updated');
    assert.equal(snap.data.sessionId, 's1');
    assert.equal(snap.data.headEntryId, 'h1');
    assert.equal(snap.data.totalEntries, 1);
    const q0 = await waitForEvent(conn, (e) => e.event === 'queue');
    assert.deepEqual(q0.data.queue.items, []);

    // Watcher: head moves -> session.updated; queue changes -> queue; sessions.changed is coalesced.
    const before = conn.events.length;
    fake.sessionJson = { ...fake.sessionJson, headEntryId: 'h2', totalEntries: 2 };
    fake.queueJson = { ok: true, items: [{ id: 'q1', text: 'later' }] };
    fake.watchCb({ projectId: 'p1' });
    fake.watchCb({ projectId: 'p1' });
    fake.watchCb({ projectId: 'p1' });
    const upd = await waitForEvent(conn, (e) => e.event === 'session.updated' && e.data.headEntryId === 'h2');
    assert.equal(upd.data.totalEntries, 2);
    const q1 = await waitForEvent(conn, (e) => e.event === 'queue' && e.data.queue.items.length === 1);
    assert.equal(q1.data.queue.items[0].id, 'q1');
    const sc = await waitForEvent(conn, (e) => e.event === 'sessions.changed');
    assert.equal(sc.data.projectId, 'p1');
    await sleep(250);
    const newEvents = conn.events.slice(before).map((e) => e.event);
    assert.equal(newEvents.filter((n) => n === 'sessions.changed').length, 1, 'watcher bursts are coalesced');
    assert.equal(newEvents.filter((n) => n === 'session.updated').length, 1, 'one session.updated per change');

    // Control status is only sent when it changes.
    const ctrBefore = conn.events.filter((e) => e.event === 'control.status').length;
    await sleep(1200);
    assert.equal(conn.events.filter((e) => e.event === 'control.status').length, ctrBefore);
    fake.controlJson = { ...fake.controlJson, ui: { ...fake.controlJson.ui, composer: { ...fake.controlJson.ui.composer, primaryLabel: 'Interrupt' } } };
    const c2 = await waitForEvent(conn, (e) => e.event === 'control.status' && e.data.ui.composer.primaryLabel === 'Interrupt');
    assert.ok(c2);

    // Focus with an unknown stream id -> 404 stream_not_found; clearing the focus stops session events.
    const bad = await api(base, 'POST', '/api/events/focus', { token: 'tok', body: { streamId: 's_0000000000000000', projectId: 'p1', sessionId: 's1' } });
    assert.equal(bad.status, 404);
    assert.equal(bad.data.error.code, 'stream_not_found');
    const clr = await api(base, 'POST', '/api/events/focus', { token: 'tok', body: { streamId, projectId: '', sessionId: '' } });
    assert.equal(clr.data.focused, false);
    await sleep(150);
    const afterClear = conn.events.length;
    fake.sessionJson = { ...fake.sessionJson, headEntryId: 'h3', totalEntries: 3 };
    fake.watchCb({ projectId: 'p1' });
    await sleep(1300);
    assert.ok(!conn.events.slice(afterClear).some((e) => e.event === 'session.updated'), 'no focused session -> no session.updated');

    // Revoking the device pushes device.revoked and ends the stream.
    hub.revokeDevice('dev_1');
    const rev = await waitForEvent(conn, (e) => e.event === 'device.revoked');
    assert.equal(rev.data.reason, 'revoked');
    const deadline = Date.now() + 3000;
    while (!conn.isEnded() && Date.now() < deadline) await sleep(30);
    assert.equal(conn.isEnded(), true, 'stream is closed after revoke');
    assert.equal(hub.stats().streams, 0);
  } finally {
    conn.close();
    hub.close();
    await new Promise((r) => server.close(r));
  }
});

test('SSE hub: adapters without a watcher announce sessions.changed from the session-list poll', async () => {
  const fake = {
    id: 'cli',
    capabilities: ['view', 'send'],
    items: [{ id: 's1', title: 'Chat', status: 'working', updatedAt: 1 }],
    async projects() { return { projects: [{ id: 'p1', name: 'Chats' }] }; },
    async sessions(pid) { return { project: { id: pid, name: 'Chats' }, counts: {}, sessions: this.items.map((x) => ({ ...x })) }; },
  };
  const auth = { authenticate: (t) => (t === 'tok' ? { id: 'dev_1', name: 'Unit phone', scopes: ['view'] } : null) };
  const hub = createEventHub({ getAdapter: () => fake, getAuth: () => auth, version: 'test' });
  const server = http.createServer((req, res) => {
    const url = new URL(req.url || '/', 'http://localhost');
    if (req.method === 'GET' && url.pathname === '/api/events') {
      hub.handleStream(req, res, { id: 'dev_1', name: 'Unit phone', scopes: ['view'] }, 'tok');
      return;
    }
    res.writeHead(404);
    res.end();
  });
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  const base = `http://127.0.0.1:${server.address().port}`;
  const conn = await openEvents(base, 'tok');
  try {
    await waitForEvent(conn, (e) => e.event === 'hello');
    // Baseline poll: no sessions.changed until something actually moves.
    await sleep(1300);
    assert.equal(conn.events.filter((e) => e.event === 'sessions.changed').length, 0);

    // The turn finishes: the poll notices the status change and announces it.
    fake.items = [{ id: 's1', title: 'Chat', status: 'idle', updatedAt: 2 }];
    const sc = await waitForEvent(conn, (e) => e.event === 'sessions.changed', 5000);
    assert.equal(sc.data.projectId, 'p1');

    // Nothing moves -> no repeated sessions.changed.
    await sleep(1400);
    assert.equal(conn.events.filter((e) => e.event === 'sessions.changed').length, 1);
  } finally {
    conn.close();
    hub.close();
    await new Promise((r) => server.close(r));
  }
});

test('Gateway: SSE endpoint auth, focus and live events with the OpenAI-compatible adapter', async () => {
  const mock = await startMockOpenAi();
  const g = await startGateway({ harness: 'openai', extraArgs: ['--openai-base', `http://127.0.0.1:${mock.port}/v1`] });
  let conn = null;
  try {
    // Health advertises the events protocol.
    const h = await api(g.base, 'GET', '/api/health', { token: g.token });
    assert.equal(h.data.events.protocol, 1);
    assert.equal(h.data.events.heartbeatMs, HEARTBEAT_MS);
    assert.equal(h.data.version, '2.6.0');

    // Auth is required; wrong methods are rejected.
    const noAuth = await fetch(g.base + '/api/events');
    assert.equal(noAuth.status, 401);
    assert.equal((await api(g.base, 'POST', '/api/events', { token: g.token })).status, 405);
    assert.equal((await api(g.base, 'GET', '/api/events/focus', { token: g.token })).status, 405);

    // A device without "view" cannot open the stream.
    const req = await api(g.base, 'POST', '/api/auth/request', {
      token: null, body: { password: 'secret-1214', deviceName: 'No view', platform: 'test', clientId: 'b'.repeat(32) },
    });
    const appr = await api(g.base, 'POST', '/api/admin/approve', {
      token: null, headers: { 'X-PocketHarness-Admin': '1' }, body: { id: req.data.requestId, scopes: ['send'], remember: false },
    });
    assert.equal(appr.status, 200);
    const noViewTok = (await api(g.base, 'POST', '/api/auth/poll', { token: null, body: req.data })).data.token;
    const denied = await fetch(g.base + '/api/events', { headers: { Authorization: `Bearer ${noViewTok}` } });
    assert.equal(denied.status, 403);
    const deniedBody = await denied.json();
    assert.equal(deniedBody.error.code, 'insufficient_scope');

    conn = await openEvents(g.base, g.token);
    assert.equal(conn.res.status, 200);
    const hello = await waitForEvent(conn, (e) => e.event === 'hello');
    assert.equal(hello.data.protocol, 1);
    assert.equal(hello.data.version, '2.6.0');
    const streamId = hello.data.streamId;

    // New chat -> the pulse broadcasts sessions.changed and the new composer status.
    const nc = await api(g.base, 'POST', '/api/control/new_chat', { token: g.token, body: {} });
    assert.equal(nc.data.ok, true);
    const sid = nc.data.sessionId;
    await waitForEvent(conn, (e) => e.event === 'sessions.changed');
    await waitForEvent(conn, (e) => e.event === 'control.status' && e.data.ui.composer.sessionId === sid);

    // Focus the new chat: snapshot arrives without waiting for a poll.
    const f = await api(g.base, 'POST', '/api/events/focus', { token: g.token, body: { streamId, projectId: 'no-project', sessionId: sid } });
    assert.equal(f.status, 200);
    await waitForEvent(conn, (e) => e.event === 'session.updated' && e.data.sessionId === sid);

    // Prompt -> a new head arrives over SSE; the composer goes busy -> idle.
    // "slow" makes the mock OpenAI server hold the completion for a few seconds.
    const p = await api(g.base, 'POST', '/api/control/prompt', { token: g.token, body: { sessionId: sid, text: 'slow job' } });
    assert.equal(p.data.ok, true);
    const upd = await waitForEvent(conn, (e) => e.event === 'session.updated' && e.data.sessionId === sid && e.data.totalEntries >= 1);
    assert.ok(upd.data.headEntryId);
    const busy = await waitForEvent(conn, (e) => e.event === 'control.status' && e.data.ui.composer.sessionId === sid && e.data.ui.composer.primaryLabel === 'Interrupt');
    assert.ok(busy);
    const intr = await api(g.base, 'POST', '/api/control/interrupt', { token: g.token, body: { sessionId: sid } });
    assert.equal(intr.data.ok, true);
    await waitForEvent(conn, (e) => e.event === 'control.status' && e.data.ui.composer.sessionId === sid && e.data.ui.composer.primaryLabel === 'Send');

    // Revoking the device from the admin API ends the stream with device.revoked.
    const rev = await api(g.base, 'POST', '/api/admin/revoke', { token: null, headers: { 'X-PocketHarness-Admin': '1' }, body: { id: g.device.deviceId } });
    assert.equal(rev.status, 200);
    const revoked = await waitForEvent(conn, (e) => e.event === 'device.revoked');
    assert.equal(revoked.data.reason, 'revoked');
    const deadline = Date.now() + 3000;
    while (!conn.isEnded() && Date.now() < deadline) await sleep(30);
    assert.equal(conn.isEnded(), true);
  } finally {
    if (conn) conn.close();
    await stopGateway(g);
    mock.server.close();
  }
});

test('SSE hub: disconnectDevice ends the streams quietly and onDeviceIdle fires once', async () => {
  const idle = [];
  const fake = {
    id: 'fake',
    capabilities: ['view'],
    async controlStatus() {
      return { ok: true, available: true, connected: true, ui: { active: true, composer: { sessionId: 's1', primaryLabel: 'Send' }, pending: null, tabs: [] } };
    },
  };
  const auth = { authenticate: (t) => (t === 'tok' ? { id: 'dev_9', name: 'Phone', scopes: ['view'] } : null) };
  const hub = createEventHub({
    getAdapter: () => fake,
    getAuth: () => auth,
    version: 'test',
    onDeviceIdle: (id) => idle.push(id),
  });
  const server = http.createServer((req, res) => {
    if (req.method === 'GET' && req.url === '/api/events') {
      hub.handleStream(req, res, { id: 'dev_9', name: 'Phone', scopes: ['view'] }, 'tok');
      return;
    }
    res.writeHead(404);
    res.end();
  });
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  const base = `http://127.0.0.1:${server.address().port}`;
  const conn = await openEvents(base, 'tok');
  try {
    await waitForEvent(conn, (e) => e.event === 'hello');
    assert.equal(hub.stats().streams, 1);
    assert.equal(hub.disconnectDevice('dev_9'), 1);
    const deadline = Date.now() + 3000;
    while (!conn.isEnded() && Date.now() < deadline) await sleep(30);
    assert.equal(conn.isEnded(), true, 'the stream ends on a normal disconnect');
    assert.ok(!conn.events.some((e) => e.event === 'device.revoked'), 'no revoke event on disconnect');
    assert.deepEqual(idle, ['dev_9'], 'the device goes idle once its last stream is gone');
    assert.equal(hub.stats().streams, 0);
    assert.equal(hub.disconnectDevice('dev_9'), 0, 'nothing left to end');
    assert.deepEqual(idle, ['dev_9'], 'idle is not reported twice');

    // If the app is killed or loses the network, the closed SSE also makes the
    // device idle without waiting for the 60 s activity timeout.
    const conn2 = await openEvents(base, 'tok');
    await waitForEvent(conn2, (e) => e.event === 'hello');
    conn2.close();
    const idleDeadline = Date.now() + 3000;
    while (idle.length < 2 && Date.now() < idleDeadline) await sleep(30);
    assert.deepEqual(idle, ['dev_9', 'dev_9'], 'a dropped SSE stream reports the device idle');
  } finally {
    conn.close();
    hub.close();
    await new Promise((r) => server.close(r));
  }
});

test('Gateway: phone Disconnect ends SSE quietly, keeps a remembered device and drops a session-only one', async () => {
  const mock = await startMockOpenAi();
  const g = await startGateway({ harness: 'openai', extraArgs: ['--openai-base', `http://127.0.0.1:${mock.port}/v1`] });
  const hdr = { 'X-PocketHarness-Admin': '1' };
  let conn = null;
  let conn2 = null;
  try {
    // Only POST is accepted.
    assert.equal((await api(g.base, 'GET', '/api/auth/disconnect', { token: g.token })).status, 405);
    assert.equal((await api(g.base, 'POST', '/api/auth/disconnect', { token: null })).status, 401);

    // Remembered device: open SSE, then tap Disconnect on the phone.
    conn = await openEvents(g.base, g.token);
    await waitForEvent(conn, (e) => e.event === 'hello');
    const off = await api(g.base, 'POST', '/api/auth/disconnect', { token: g.token });
    assert.equal(off.status, 200);
    assert.equal(off.data.ok, true);
    let deadline = Date.now() + 3000;
    while (!conn.isEnded() && Date.now() < deadline) await sleep(30);
    assert.equal(conn.isEnded(), true, 'SSE closes on a normal Disconnect');
    assert.ok(!conn.events.some((e) => e.event === 'device.revoked'), 'Disconnect is not a revocation');

    // Still remembered: the device key keeps working and silent login approves.
    assert.equal((await api(g.base, 'GET', '/api/auth/me', { token: g.token })).status, 200);
    const relogin = await api(g.base, 'POST', '/api/auth/login', { token: null, body: { clientId: TEST_CLIENT_ID, token: g.token } });
    assert.equal(relogin.data.status, 'approved');

    // The security log records the voluntary disconnect.
    const audit = await api(g.base, 'GET', '/api/admin/audit?limit=20', { token: null, headers: hdr });
    const disc = audit.data.events.find((e) => e.type === 'device.disconnected');
    assert.ok(disc, 'disconnect is recorded in the security log');
    assert.equal(disc.remembered, true);

    // Session-only device: Disconnect removes it for good (the phone forgets its key).
    const cid = 'f'.repeat(32);
    let r = await api(g.base, 'POST', '/api/auth/request', {
      token: null, body: { password: 'secret-1214', deviceName: 'Temporary phone', platform: 'test', clientId: cid },
    });
    assert.equal(r.status, 200);
    const reqData = r.data;
    r = await api(g.base, 'POST', '/api/admin/approve', { token: null, headers: hdr, body: { id: reqData.requestId, scopes: ['view', 'send'], remember: false } });
    assert.equal(r.status, 200);
    assert.equal(r.data.remembered, false);
    r = await api(g.base, 'POST', '/api/auth/poll', { token: null, body: { requestId: reqData.requestId, pollToken: reqData.pollToken } });
    assert.equal(r.status, 200);
    const tempToken = r.data.token;
    assert.ok(tempToken);

    conn2 = await openEvents(g.base, tempToken);
    await waitForEvent(conn2, (e) => e.event === 'hello');
    const off2 = await api(g.base, 'POST', '/api/auth/disconnect', { token: tempToken });
    assert.equal(off2.status, 200);
    deadline = Date.now() + 3000;
    while (!conn2.isEnded() && Date.now() < deadline) await sleep(30);
    assert.equal(conn2.isEnded(), true, 'session-only SSE closes on Disconnect');
    assert.equal((await api(g.base, 'GET', '/api/auth/me', { token: tempToken })).status, 401, 'session-only key is dropped');
    const audit2 = await api(g.base, 'GET', '/api/admin/audit?limit=20', { token: null, headers: hdr });
    const disc2 = audit2.data.events.find((e) => e.type === 'device.disconnected');
    assert.ok(disc2, 'second disconnect is recorded');
    assert.equal(disc2.remembered, false);
  } finally {
    if (conn) conn.close();
    if (conn2) conn2.close();
    await stopGateway(g);
    mock.server.close();
  }
});
