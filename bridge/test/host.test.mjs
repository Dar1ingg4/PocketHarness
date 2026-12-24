// Phone-as-host tests: WebSocket host channel, admin host API, scope checks,
// disconnect/revoke behaviour and the MCP stdio bridge (bridge/mcp.mjs).
// Run with: node --test bridge/test/*.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import crypto from 'node:crypto';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const BRIDGE = path.resolve(HERE, '..', 'bridge.mjs');
const MCP = path.resolve(HERE, '..', 'mcp.mjs');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const TEST_CLIENT = 'b1b2c3d4e5f60718293a4b5c6d7e8f90';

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

async function call(base, method, p, { body, token, admin = false } = {}) {
  const headers = {};
  if (admin) headers['X-PocketHarness-Admin'] = '1';
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body !== undefined) headers['Content-Type'] = 'application/json';
  const r = await fetch(base + p, { method, headers, body: body !== undefined ? JSON.stringify(body) : undefined });
  let data = null;
  try { data = await r.json(); } catch { /* ignore */ }
  return { status: r.status, data };
}

async function startGateway() {
  const port = await freePort();
  const home = fs.mkdtempSync(path.join(os.tmpdir(), 'pocketharness-host-'));
  const child = spawn(process.execPath, [BRIDGE, '--port', String(port), '--host', '127.0.0.1', '--harness', 'cli'], {
    env: { ...process.env, POCKETHARNESS_HOME: home },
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
        await call(base, 'POST', '/api/admin/password', { admin: true, body: { password: 'secret-1214' } });
        return { child, base, port, home, log: () => out };
      }
    } catch { /* not ready */ }
    if (child.exitCode !== null) throw new Error(`gateway exited early: ${out}`);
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
    try { g.child.kill(); } catch { /* ignore */ }
    setTimeout(() => { try { g.child.kill('SIGKILL'); } catch { /* ignore */ } fin(); }, 1500).unref();
  });
}

async function provisionDevice(g, { name, scopes, remember = true, want } = {}) {
  // A unique client id keeps remembered devices from replacing each other.
  const clientId = crypto.randomBytes(16).toString('hex');
  const r = await call(g.base, 'POST', '/api/auth/request', {
    body: { password: 'secret-1214', deviceName: name || 'Test phone', platform: 'android', clientId, want },
  });
  assert.equal(r.status, 200, JSON.stringify(r.data));
  const a = await call(g.base, 'POST', '/api/admin/approve', {
    admin: true, body: { id: r.data.requestId, scopes, remember },
  });
  assert.equal(a.status, 200, JSON.stringify(a.data));
  const p = await call(g.base, 'POST', '/api/auth/poll', { body: { requestId: r.data.requestId, pollToken: r.data.pollToken } });
  assert.equal(p.status, 200);
  assert.equal(p.data.status, 'approved');
  return { token: p.data.token, deviceId: p.data.deviceId, scopes: p.data.scopes };
}

// ---- tiny raw WebSocket client (masked frames, no dependencies) ------------

class RawWs {
  constructor(socket, head) {
    this.socket = socket;
    this.buf = head && head.length ? Buffer.from(head) : Buffer.alloc(0);
    this.inbox = [];
    this.waiters = [];
    this.closed = null;
    this.dead = false;
    socket.on('data', (d) => { this.buf = Buffer.concat([this.buf, d]); this._parse(); });
    socket.on('close', () => { this.dead = true; if (this.closed === null) this.closed = 1006; this._wake(); });
    socket.on('error', () => { this.dead = true; });
    if (this.buf.length) this._parse();
  }

  _wake() {
    for (const w of [...this.waiters]) w();
  }

  _parse() {
    for (;;) {
      if (this.buf.length < 2) return;
      const b0 = this.buf[0];
      const b1 = this.buf[1];
      const fin = (b0 & 0x80) !== 0;
      const opcode = b0 & 0x0f;
      let len = b1 & 0x7f;
      let off = 2;
      if (len === 126) {
        if (this.buf.length < 4) return;
        len = this.buf.readUInt16BE(2);
        off = 4;
      } else if (len === 127) {
        if (this.buf.length < 10) return;
        len = Number(this.buf.readBigUInt64BE(2));
        off = 10;
      }
      if (this.buf.length < off + len) return;
      const payload = this.buf.subarray(off, off + len);
      this.buf = this.buf.subarray(off + len);
      if (opcode === 0x8) {
        this.closed = payload.length >= 2 ? payload.readUInt16BE(0) : 1000;
        this._wake();
        continue;
      }
      if ((opcode === 0x1 || opcode === 0x2) && fin) {
        if (opcode === 0x1) this.inbox.push(payload.toString('utf8'));
        this._wake();
      }
      // ping/pong/continuation frames from the server are ignored by this client
    }
  }

  next(timeoutMs = 4000) {
    if (this.inbox.length) return Promise.resolve(JSON.parse(this.inbox.shift()));
    return new Promise((resolve, reject) => {
      const check = () => {
        if (!this.inbox.length) return;
        clearTimeout(t);
        this.waiters = this.waiters.filter((w) => w !== check);
        resolve(JSON.parse(this.inbox.shift()));
      };
      const t = setTimeout(() => {
        this.waiters = this.waiters.filter((w) => w !== check);
        reject(new Error('RawWs.next timeout'));
      }, timeoutMs);
      this.waiters.push(check);
    });
  }

  _frame(opcode, payload, fin = true) {
    const len = payload.length;
    const mask = crypto.randomBytes(4);
    let header;
    if (len < 126) {
      header = Buffer.alloc(2);
      header[1] = 0x80 | len;
    } else if (len < 65536) {
      header = Buffer.alloc(4);
      header[1] = 0x80 | 126;
      header.writeUInt16BE(len, 2);
    } else {
      header = Buffer.alloc(10);
      header[1] = 0x80 | 127;
      header.writeBigUInt64BE(BigInt(len), 2);
    }
    header[0] = (fin ? 0x80 : 0x00) | (opcode & 0x0f);
    const masked = Buffer.allocUnsafe(len);
    for (let i = 0; i < len; i++) masked[i] = payload[i] ^ mask[i & 3];
    return Buffer.concat([header, mask, masked]);
  }

  sendText(text, { fragment = false } = {}) {
    const payload = Buffer.from(text, 'utf8');
    if (!fragment || payload.length < 4) {
      this.socket.write(this._frame(0x1, payload));
      return;
    }
    const cut = Math.floor(payload.length / 2);
    this.socket.write(this._frame(0x1, payload.subarray(0, cut), false));
    this.socket.write(this._frame(0x0, payload.subarray(cut), true));
  }

  close(code = 1000) {
    try {
      const b = Buffer.alloc(2);
      b.writeUInt16BE(code, 0);
      this.socket.write(this._frame(0x8, b));
    } catch { /* ignore */ }
    try { this.socket.end(); } catch { /* ignore */ }
  }
}

function wsConnect(port, wsPath = '/api/host/ws', headers = {}) {
  return new Promise((resolve, reject) => {
    const key = crypto.randomBytes(16).toString('base64');
    const req = http.request({
      host: '127.0.0.1', port, path: wsPath,
      headers: {
        Connection: 'Upgrade', Upgrade: 'websocket',
        'Sec-WebSocket-Key': key, 'Sec-WebSocket-Version': '13',
        ...headers,
      },
    });
    req.on('upgrade', (res, socket, head) => {
      const expected = crypto.createHash('sha1').update(key + '258EAFA5-E914-47DA-95CA-C5AB0DC85B11').digest('base64');
      if (res.headers['sec-websocket-accept'] !== expected) {
        socket.destroy();
        reject(new Error('bad Sec-WebSocket-Accept'));
        return;
      }
      resolve(new RawWs(socket, head));
    });
    req.on('response', (res) => {
      let body = '';
      res.on('data', (c) => { body += c.toString(); });
      res.on('end', () => {
        const err = new Error(`upgrade rejected: ${res.statusCode} ${body}`);
        err.status = res.statusCode;
        err.body = body;
        reject(err);
      });
    });
    req.on('error', reject);
    req.end();
  });
}

// Runs a fake phone: responds to gateway commands with `respond(cmd)`.
function runMockHost(ws, { hello, respond }) {
  const seen = [];
  let stopped = false;
  const ready = (async () => {
    const welcome = await ws.next();
    assert.equal(welcome.type, 'welcome');
    assert.equal(welcome.protocol, 1);
    ws.sendText(JSON.stringify({
      type: 'hello',
      device: hello?.device || { model: 'Pixel 9', android: '15', name: 'Test phone' },
      capabilities: hello?.capabilities || ['screenshot', 'ui', 'input', 'shell', 'open_app'],
      permissions: hello?.permissions || { screen: true, accessibility: true },
    }));
  })();
  const pump = (async () => {
    while (!stopped && !ws.dead) {
      let msg;
      try { msg = await ws.next(8000); } catch { if (ws.dead) break; continue; }
      if (!msg || !msg.id) continue;
      seen.push(msg);
      const out = await respond(msg);
      if (out === undefined) continue; // dropped on purpose (timeout / hang)
      if (out.ok === false) {
        ws.sendText(JSON.stringify({ id: msg.id, ok: false, error: out.error }));
      } else {
        ws.sendText(JSON.stringify({ id: msg.id, ok: true, result: out.result === undefined ? { ok: true } : out.result }), { fragment: !!out.__fragmented });
      }
    }
  })();
  return { ready, pump, seen, stop() { stopped = true; try { ws.close(); } catch { /* ignore */ } } };
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

test('host mode: scope, handshake, commands, errors, timeout, disconnect', async (t) => {
  const g = await startGateway();
  t.after(() => stopGateway(g));

  // A host request announces want:"host" and the admin overview carries it.
  const req = await call(g.base, 'POST', '/api/auth/request', {
    body: { password: 'secret-1214', deviceName: 'Pixel host', platform: 'android', clientId: TEST_CLIENT, want: 'host' },
  });
  assert.equal(req.status, 200);
  const ov = await call(g.base, 'GET', '/api/admin/overview', { admin: true });
  const pending = ov.data.pending.find((p) => p.id === req.data.requestId);
  assert.equal(pending.want, 'host');
  const appr = await call(g.base, 'POST', '/api/admin/approve', { admin: true, body: { id: req.data.requestId, scopes: ['view', 'host'], remember: true } });
  assert.equal(appr.status, 200, JSON.stringify(appr.data));
  assert.deepEqual(appr.data.scopes, ['view', 'host']);
  const poll = await call(g.base, 'POST', '/api/auth/poll', { body: { requestId: req.data.requestId, pollToken: req.data.pollToken } });
  assert.equal(poll.data.status, 'approved');
  const hostToken = poll.data.token;
  const hostDeviceId = poll.data.deviceId;
  assert.match(hostToken, /^phd_/);

  // A plain user device (no "host" scope) must not be able to open the host channel.
  const viewer = await provisionDevice(g, { name: 'Viewer', scopes: ['view'], remember: false });

  // Handshake failures answer real HTTP statuses.
  await assert.rejects(() => wsConnect(g.port), (e) => e.status === 401);
  await assert.rejects(() => wsConnect(g.port, '/api/host/ws', { Authorization: `Bearer ${viewer.token}` }), (e) => e.status === 403);
  await assert.rejects(() => wsConnect(g.port, '/api/host/wrong', { Authorization: `Bearer ${hostToken}` }), (e) => e.status === 404);

  // No host connected yet: /api/admin/host and command answer cleanly.
  let st = await call(g.base, 'GET', '/api/admin/host', { admin: true });
  assert.equal(st.status, 200);
  assert.equal(st.data.connected, false);
  let cmd = await call(g.base, 'POST', '/api/admin/host/command', { admin: true, body: { method: 'status' } });
  assert.equal(cmd.status, 409);
  assert.equal(cmd.data.error.code, 'host_not_connected');

  // Connect the host.
  const ws = await wsConnect(g.port, '/api/host/ws', { Authorization: `Bearer ${hostToken}` });
  const mode = { dropShell: false };
  const mock = runMockHost(ws, {
    respond: async (m) => {
      switch (m.method) {
        case 'status': return { result: { screen: true, accessibility: true, width: 1080, height: 2400 } };
        case 'screenshot': return { result: { image: 'A'.repeat(70000), mime: 'image/jpeg', width: 1080, height: 2400 } };
        case 'ui_dump': return { __fragmented: true, result: { nodes: [{ text: 'Settings', bounds: [10, 20, 300, 120] }, { text: 'Wi-Fi', bounds: [10, 200, 300, 300] }], truncated: false } };
        case 'tap': return { result: { ok: true, tapped: [m.params.x, m.params.y] } };
        case 'shell':
          if (mode.dropShell) return undefined;
          return { ok: false, error: { code: 'command_failed', message: 'boom' } };
        default: return { result: { ok: true } };
      }
    },
  });
  await mock.ready;
  await sleep(80);

  st = await call(g.base, 'GET', '/api/admin/host', { admin: true });
  assert.equal(st.data.connected, true);
  assert.equal(st.data.device.id, hostDeviceId);
  assert.equal(st.data.device.name, 'Pixel host');
  assert.equal(st.data.device.model, 'Pixel 9');
  assert.equal(st.data.device.android, '15');
  assert.equal(st.data.permissions.screen, true);
  assert.equal(st.data.permissions.accessibility, true);
  assert.ok(st.data.capabilities.includes('screenshot'));

  // Plain request/response through the gateway.
  cmd = await call(g.base, 'POST', '/api/admin/host/command', { admin: true, body: { method: 'status' } });
  assert.equal(cmd.status, 200, JSON.stringify(cmd.data));
  assert.deepEqual(cmd.data.result, { screen: true, accessibility: true, width: 1080, height: 2400 });

  // 70 KB payload: exercises 64-bit frame lengths through ws.mjs.
  cmd = await call(g.base, 'POST', '/api/admin/host/command', { admin: true, body: { method: 'screenshot', params: { quality: 60 } } });
  assert.equal(cmd.status, 200, JSON.stringify(cmd.data).slice(0, 200));
  assert.equal(cmd.data.result.image.length, 70000);
  assert.equal(mock.seen.find((m) => m.method === 'screenshot').params.quality, 60);

  // Fragmented phone response.
  cmd = await call(g.base, 'POST', '/api/admin/host/command', { admin: true, body: { method: 'ui_dump', params: { limit: 10 } } });
  assert.equal(cmd.status, 200);
  assert.equal(cmd.data.result.nodes.length, 2);
  assert.equal(mock.seen.find((m) => m.method === 'ui_dump').params.limit, 10);

  // Phone-side error becomes a 502 with the phone's code.
  cmd = await call(g.base, 'POST', '/api/admin/host/command', { admin: true, body: { method: 'shell', params: { command: 'id' } } });
  assert.equal(cmd.status, 502);
  assert.equal(cmd.data.ok, false);
  assert.equal(cmd.data.error.code, 'command_failed');
  assert.equal(cmd.data.error.message, 'boom');

  // Unknown methods are rejected before touching the phone.
  const seenBefore = mock.seen.length;
  cmd = await call(g.base, 'POST', '/api/admin/host/command', { admin: true, body: { method: 'eval', params: {} } });
  assert.equal(cmd.status, 400);
  assert.equal(mock.seen.length, seenBefore);

  // Command timeout: 1 s, 504 host_timeout.
  mode.dropShell = true;
  const t0 = Date.now();
  cmd = await call(g.base, 'POST', '/api/admin/host/command', { admin: true, body: { method: 'shell', params: { command: 'sleep 99' }, timeoutMs: 1000 } });
  assert.equal(cmd.status, 504, JSON.stringify(cmd.data));
  assert.equal(cmd.data.error.code, 'host_timeout');
  assert.ok(Date.now() - t0 >= 900);

  // A pending command is settled when the PC disconnects the phone.
  const pendingCmd = call(g.base, 'POST', '/api/admin/host/command', { admin: true, body: { method: 'shell', params: { command: 'sleep 99' }, timeoutMs: 8000 } });
  await sleep(150);
  const disc = await call(g.base, 'POST', '/api/admin/host/disconnect', { admin: true, body: {} });
  assert.equal(disc.status, 200);
  assert.equal(disc.data.disconnected, 1);
  const pendingRes = await pendingCmd;
  assert.equal(pendingRes.status, 503);
  assert.equal(pendingRes.data.error.code, 'host_disconnected');
  await sleep(100);
  assert.equal(ws.closed, 4001);

  st = await call(g.base, 'GET', '/api/admin/host', { admin: true });
  assert.equal(st.data.connected, false);
  cmd = await call(g.base, 'POST', '/api/admin/host/command', { admin: true, body: { method: 'status' } });
  assert.equal(cmd.status, 409);

  // Reconnect, then revoke the device: the host socket closes for good.
  const ws2 = await wsConnect(g.port, '/api/host/ws', { Authorization: `Bearer ${hostToken}` });
  const mock2 = runMockHost(ws2, { respond: async () => ({ result: { ok: true } }) });
  await mock2.ready;
  await sleep(80);
  st = await call(g.base, 'GET', '/api/admin/host', { admin: true });
  assert.equal(st.data.connected, true);
  const rev = await call(g.base, 'POST', '/api/admin/revoke', { admin: true, body: { id: hostDeviceId } });
  assert.equal(rev.status, 200);
  await sleep(200);
  assert.ok(ws2.closed !== null, 'revoking the device must close its host WebSocket');
  await assert.rejects(() => wsConnect(g.port, '/api/host/ws', { Authorization: `Bearer ${hostToken}` }), (e) => e.status === 401);

  // A newer host connection replaces the older one (one active host at a time).
  const phoneA = await provisionDevice(g, { name: 'Phone A', scopes: ['host'] });
  const phoneB = await provisionDevice(g, { name: 'Phone B', scopes: ['host'] });
  const wsA = await wsConnect(g.port, '/api/host/ws', { Authorization: `Bearer ${phoneA.token}` });
  const mockA = runMockHost(wsA, { respond: async () => ({ result: { ok: true } }) });
  await mockA.ready;
  const wsB = await wsConnect(g.port, '/api/host/ws', { Authorization: `Bearer ${phoneB.token}` });
  const mockB = runMockHost(wsB, { hello: { device: { model: 'Phone B', android: '14' } }, respond: async () => ({ result: { ok: true } }) });
  await mockB.ready;
  await sleep(150);
  assert.equal(wsA.closed, 4000);
  st = await call(g.base, 'GET', '/api/admin/host', { admin: true });
  assert.equal(st.data.device.id, phoneB.deviceId);
  mockB.stop();
});

test('MCP server: initialize, tools/list, tools/call against a mock phone host', async (t) => {
  const g = await startGateway();
  t.after(() => stopGateway(g));
  const host = await provisionDevice(g, { name: 'Pixel host', scopes: ['host', 'view'], want: 'host' });

  // --- MCP client over stdio ---
  const child = spawn(process.execPath, [MCP, '--gateway', g.base], { stdio: ['pipe', 'pipe', 'pipe'] });
  t.after(() => { try { child.kill(); } catch { /* ignore */ } });
  let err = '';
  child.stderr.on('data', (c) => { err += c.toString(); });
  let buf = '';
  let nextId = 1;
  const waiters = new Map();
  child.stdout.on('data', (c) => {
    buf += c.toString();
    let i;
    while ((i = buf.indexOf('\n')) >= 0) {
      const line = buf.slice(0, i).trim();
      buf = buf.slice(i + 1);
      if (!line) continue;
      const msg = JSON.parse(line);
      const w = waiters.get(msg.id);
      if (w) { waiters.delete(msg.id); w(msg); }
    }
  });
  const rpc = (method, params) => new Promise((resolve, reject) => {
    const id = nextId++;
    const timer = setTimeout(() => reject(new Error(`MCP ${method} timeout; stderr: ${err}`)), 6000);
    waiters.set(id, (msg) => { clearTimeout(timer); resolve(msg); });
    child.stdin.write(JSON.stringify({ jsonrpc: '2.0', id, method, params }) + '\n');
  });
  const tool = async (name, args = {}) => {
    const r = await rpc('tools/call', { name, arguments: args });
    assert.ok(r.result, JSON.stringify(r));
    return r.result;
  };

  const init = await rpc('initialize', { protocolVersion: '2025-06-18', capabilities: {}, clientInfo: { name: 'test', version: '1' } });
  assert.equal(init.result.protocolVersion, '2025-06-18');
  assert.equal(init.result.serverInfo.name, 'pocketharness-phone');
  assert.ok(init.result.capabilities.tools);
  child.stdin.write(JSON.stringify({ jsonrpc: '2.0', method: 'notifications/initialized' }) + '\n');

  const list = await rpc('tools/list', {});
  const names = list.result.tools.map((x) => x.name);
  for (const expected of ['phone_status', 'phone_screenshot', 'phone_ui', 'phone_tap', 'phone_tap_text', 'phone_long_press', 'phone_swipe', 'phone_type', 'phone_key', 'phone_shell', 'phone_open_app']) {
    assert.ok(names.includes(expected), `missing tool ${expected}`);
  }
  for (const tl of list.result.tools) {
    assert.equal(tl.inputSchema.type, 'object');
    assert.ok(tl.description && tl.description.length > 10);
  }
  assert.ok((await rpc('ping', {})).result !== undefined);

  // No phone yet: phone_status explains it, commands return isError.
  let r = await tool('phone_status');
  assert.match(r.content[0].text, /No phone is connected as a host/);
  r = await tool('phone_tap', { x: 1, y: 2 });
  assert.equal(r.isError, true);
  assert.match(r.content[0].text, /host_not_connected/);

  // Connect a mock phone.
  const ws = await wsConnect(g.port, '/api/host/ws', { Authorization: `Bearer ${host.token}` });
  const fakeJpeg = Buffer.from('fake-jpeg-bytes').toString('base64');
  const mock = runMockHost(ws, {
    hello: { device: { model: 'Pixel 9', android: '15', name: 'Pixel host' }, permissions: { screen: true, accessibility: false } },
    respond: async (m) => {
      switch (m.method) {
        case 'screenshot': return { result: { image: fakeJpeg, mime: 'image/jpeg', width: 1080, height: 2400 } };
        case 'ui_dump': return { result: { nodes: [{ text: 'Settings', bounds: [0, 0, 100, 100] }, { text: 'Wi-Fi', bounds: [0, 100, 100, 200] }], truncated: false } };
        case 'tap': return { result: { ok: true, tapped: [m.params.x, m.params.y] } };
        case 'tap_text': return { result: { ok: true, text: m.params.text, index: m.params.index } };
        case 'shell': return { result: { exitCode: 0, stdout: 'hi\n', stderr: '', timedOut: false } };
        case 'open_app': return { result: { ok: true, package: m.params.package } };
        default: return { result: { ok: true } };
      }
    },
  });
  await mock.ready;
  await sleep(100);

  r = await tool('phone_status');
  const statusText = r.content[0].text;
  assert.match(statusText, /"connected": true/);
  assert.match(statusText, /"model": "Pixel 9"/);
  assert.match(statusText, /"screen": true/);
  assert.match(statusText, /"accessibility": false/);

  r = await tool('phone_screenshot', { quality: 55 });
  assert.equal(r.isError, undefined);
  assert.equal(r.content[0].type, 'image');
  assert.equal(r.content[0].mimeType, 'image/jpeg');
  assert.equal(r.content[0].data, fakeJpeg);
  assert.match(r.content[1].text, /1080x2400/);
  assert.equal(mock.seen.find((m) => m.method === 'screenshot').params.quality, 55);

  r = await tool('phone_ui', { limit: 5 });
  assert.match(r.content[0].text, /UI tree: 2 nodes/);
  assert.match(r.content[0].text, /Wi-Fi/);
  assert.equal(mock.seen.find((m) => m.method === 'ui_dump').params.limit, 5);

  r = await tool('phone_tap', { x: 120.4, y: 480.6 });
  assert.match(r.content[0].text, /Tapped \(120, 481\)/);
  assert.deepEqual(mock.seen.find((m) => m.method === 'tap').params, { x: 120, y: 481 });

  r = await tool('phone_tap_text', { text: 'Wi-Fi', index: 1 });
  assert.match(r.content[0].text, /Tapped "Wi-Fi"/);
  assert.deepEqual(mock.seen.find((m) => m.method === 'tap_text').params, { text: 'Wi-Fi', index: 1 });

  r = await tool('phone_shell', { command: 'echo hi' });
  assert.match(r.content[0].text, /exit code: 0/);
  assert.match(r.content[0].text, /stdout:\nhi/);
  assert.deepEqual(mock.seen.find((m) => m.method === 'shell').params, { command: 'echo hi', timeoutMs: 20000 });

  r = await tool('phone_open_app', { package: 'com.android.settings' });
  assert.match(r.content[0].text, /Opened com\.android\.settings/);

  // Argument validation is reported as a tool error, not a crash.
  r = await tool('phone_tap', { x: 5 });
  assert.equal(r.isError, true);
  assert.match(r.content[0].text, /Missing required argument "y"/);

  // Unknown tool is a JSON-RPC invalid-params error.
  const bad = await rpc('tools/call', { name: 'phone_nope', arguments: {} });
  assert.equal(bad.error.code, -32602);

  // --status prints the connected phone as JSON and exits 0.
  const statusOut = await new Promise((resolve, reject) => {
    const p = spawn(process.execPath, [MCP, '--gateway', g.base, '--status'], { stdio: ['ignore', 'pipe', 'pipe'] });
    let so = '';
    let se = '';
    p.stdout.on('data', (c) => { so += c.toString(); });
    p.stderr.on('data', (c) => { se += c.toString(); });
    p.on('exit', (code) => resolve({ code, so, se }));
    p.on('error', reject);
  });
  assert.equal(statusOut.code, 0, statusOut.se);
  const statusJson = JSON.parse(statusOut.so);
  assert.equal(statusJson.connected, true);
  assert.equal(statusJson.device.id, host.deviceId);

  mock.stop();
  child.stdin.end();
  await sleep(100);
});
