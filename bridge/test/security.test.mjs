/*
 * v2.0.0: QR pairing, one-time pairing codes, security headers, audit log,
 * silent-login rate limit, master key rotation and LAN discovery.
 */
import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import dgram from 'node:dgram';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn, spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

import { qrMatrix, qrSvg, pairUri, formatPairCode, PAIR_CODE_ALPHABET } from '../qr.mjs';
import { createAuditLog } from '../audit.mjs';
import { isDiscoveryProbe, buildDiscoveryAnswer, createDiscoveryResponder, DISCOVERY_PROBE_JSON, DISCOVERY_PROBE_TEXT } from '../discovery.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const BRIDGE = path.resolve(HERE, '..', 'bridge.mjs');
const MOCK_CLI = path.join(HERE, 'mock-cli.mjs');
const ADMIN = { 'X-PocketHarness-Admin': '1' };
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

function freeUdpPort() {
  return new Promise((resolve, reject) => {
    const s = dgram.createSocket('udp4');
    s.on('error', reject);
    s.bind(0, '127.0.0.1', () => {
      const p = s.address().port;
      s.close(() => resolve(p));
    });
  });
}

test('QR: matrix, SVG and pairing URI', () => {
  const uri = pairUri({ host: '192.168.1.3', port: 8787, name: 'My PC', code: 'ABCD-EFGH', tls: false });
  assert.equal(uri, 'pocketharness://pair?v=1&host=192.168.1.3&port=8787&name=My%20PC&code=ABCD-EFGH&tls=0');
  assert.ok(pairUri({ host: 'h', port: 1, tls: true }).endsWith('&tls=1'));
  assert.equal(formatPairCode('abcd efgh'), 'ABCD-EFGH');
  assert.ok(!PAIR_CODE_ALPHABET.includes('0') && !PAIR_CODE_ALPHABET.includes('O') && !PAIR_CODE_ALPHABET.includes('1'));

  const m = qrMatrix(uri);
  assert.ok(m.length >= 21 && m.length % 4 === 1, 'QR size is 4*version+17');
  assert.ok(m.every((row) => row.length === m.length));
  // Finder pattern corners: dark 7x7 ring with a dark 3x3 centre.
  for (const [r, c] of [[0, 0], [0, m.length - 7], [m.length - 7, 0]]) {
    assert.equal(m[r][c], true);
    assert.equal(m[r + 1][c + 1], false);
    assert.equal(m[r + 3][c + 3], true);
  }
  const svg = qrSvg(uri, { size: 300 });
  assert.ok(svg.startsWith('<svg ') && svg.endsWith('</svg>'));
  assert.ok(svg.includes('width="300"') && svg.includes('<path d="M') && svg.includes('shape-rendering="crispEdges"'));
  assert.notDeepEqual(qrMatrix(uri), qrMatrix(uri + 'x'));
});

test('Audit log: append, ring, file reload', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'ph-audit-'));
  const file = path.join(dir, 'audit.jsonl');
  const a = createAuditLog({ file });
  a.add('login.approved', { deviceId: 'dev_1', name: 'Phone', ip: '10.0.0.5' });
  a.add('request.created', { requestId: 'r1', via: 'pair_code' });
  a.add('device.revoked', { deviceId: 'dev_1' });
  assert.equal(a.list(50).length, 3);
  assert.equal(a.list(50)[0].type, 'device.revoked', 'newest first');
  assert.equal(a.list(2).length, 2);
  assert.ok(a.list(50)[1].t >= a.list(50)[2].t);

  const raw = fs.readFileSync(file, 'utf8').trim().split('\n');
  assert.equal(raw.length, 3);
  assert.equal(JSON.parse(raw[0]).type, 'login.approved');

  const b = createAuditLog({ file });
  b.loadRecent();
  assert.equal(b.list(10).length, 3);
  assert.equal(b.list(10)[0].type, 'device.revoked');

  const small = createAuditLog({ file: path.join(dir, 'ring.jsonl'), maxMemory: 2 });
  for (let i = 0; i < 5; i++) small.add('evt', { i });
  assert.deepEqual(small.list(10).map((e) => e.i), [4, 3]);
});

test('Discovery: probe parsing, answer builder, UDP responder', async () => {
  assert.equal(isDiscoveryProbe(Buffer.from(DISCOVERY_PROBE_TEXT)), true);
  assert.equal(isDiscoveryProbe(Buffer.from(DISCOVERY_PROBE_JSON)), true);
  assert.equal(isDiscoveryProbe(Buffer.from('hello')), false);
  assert.equal(isDiscoveryProbe(Buffer.from(JSON.stringify({ app: 'other', discover: 1 }))), false);

  const ans = buildDiscoveryAnswer({
    name: 'PC', port: 8787, version: '2.0.0', harness: 'claude', tls: false,
    addresses: [{ kind: 'wifi', address: '192.168.1.3' }, { kind: 'tailscale', address: '100.64.0.10' }, { kind: 'other', address: '1.2.3.4' }, { kind: 'wifi' }],
  });
  assert.equal(ans.app, 'pocketharness');
  assert.equal(ans.discovery, 1);
  assert.deepEqual(ans.addresses, [{ kind: 'wifi', address: '192.168.1.3' }, { kind: 'tailscale', address: '100.64.0.10' }]);

  const port = await freeUdpPort();
  const responder = createDiscoveryResponder({
    port,
    getInfo: () => ({ app: 'pocketharness', discovery: 1, v: 1, name: 'Test PC', port, version: '2.0.0', harness: 'cli', tls: false, addresses: [{ kind: 'wifi', address: '127.0.0.1' }] }),
  });
  assert.equal(await responder.start(), true);
  const client = dgram.createSocket('udp4');
  try {
    const reply = await new Promise((resolve, reject) => {
      const timer = setTimeout(() => reject(new Error('no discovery reply')), 2500);
      client.on('message', (msg) => { clearTimeout(timer); resolve(JSON.parse(msg.toString('utf8'))); });
      client.send(Buffer.from(DISCOVERY_PROBE_JSON), port, '127.0.0.1');
    });
    assert.equal(reply.app, 'pocketharness');
    assert.equal(reply.name, 'Test PC');
    assert.equal(reply.port, port);
    assert.equal(reply.harness, 'cli');
    assert.deepEqual(reply.addresses, [{ kind: 'wifi', address: '127.0.0.1' }]);

    // A foreign datagram gets no answer.
    const silence = await new Promise((resolve) => {
      const onMsg = () => resolve('reply');
      client.once('message', onMsg);
      client.send(Buffer.from('not a probe'), port, '127.0.0.1');
      setTimeout(() => { client.removeListener('message', onMsg); resolve('silence'); }, 400);
    });
    assert.equal(silence, 'silence');
  } finally {
    client.close();
    responder.close();
  }
});

async function api(base, method, p, { body, token, headers = {} } = {}) {
  const h = { ...headers };
  if (token) h.Authorization = `Bearer ${token}`;
  if (body !== undefined) h['Content-Type'] = 'application/json';
  const r = await fetch(base + p, { method, headers: h, body: body !== undefined ? JSON.stringify(body) : undefined });
  let j = null;
  try { j = await r.json(); } catch {}
  return { status: r.status, data: j, headers: r.headers };
}

test('Gateway 2.0.0: /pair, one-time code, security headers, audit, master rotation, login limiter, discovery', async () => {
  const port = await freePort();
  const home = fs.mkdtempSync(path.join(os.tmpdir(), 'ph-sec-'));
  const cliCmd = `"${process.execPath}" "${MOCK_CLI}"`;
  const base = `http://127.0.0.1:${port}`;
  let child = null;
  let out = '';
  const stop = () => new Promise((resolve) => {
    if (!child || child.exitCode !== null) return resolve();
    const c = child;
    let done = false;
    const fin = () => { if (!done) { done = true; resolve(); } };
    c.once('exit', fin);
    try { c.kill(); } catch {}
    setTimeout(() => { try { c.kill('SIGKILL'); } catch {} fin(); }, 1500).unref();
  });
  const start = async () => {
    child = spawn(process.execPath, [BRIDGE, '--port', String(port), '--host', '127.0.0.1', '--harness', 'cli', '--cli-command', cliCmd], {
      env: { ...process.env, POCKETHARNESS_HOME: home },
      stdio: ['ignore', 'pipe', 'pipe'],
    });
    out = '';
    child.stdout.on('data', (c) => { out += c.toString(); });
    child.stderr.on('data', (c) => { out += c.toString(); });
    const started = Date.now();
    let up = false;
    while (Date.now() - started < 8000 && !up) {
      try { up = (await fetch(`${base}/api/auth/info`)).ok; } catch {}
      if (!up) await sleep(100);
    }
    assert.ok(up, 'gateway did not start: ' + out);
    await sleep(150);
  };
  try {
    await start();

    // Banner mentions the pairing page and discovery.
    assert.ok(out.includes('/pair'), 'banner should mention /pair');
    assert.ok(out.includes('LAN discovery:      on'), 'banner should mention LAN discovery');

    // Security headers on pages and API.
    const adminPage = await fetch(`${base}/admin`);
    assert.equal(adminPage.status, 200);
    assert.equal(adminPage.headers.get('x-frame-options'), 'DENY');
    assert.equal(adminPage.headers.get('x-content-type-options'), 'nosniff');
    assert.equal(adminPage.headers.get('referrer-policy'), 'no-referrer');
    assert.ok(adminPage.headers.get('content-security-policy').includes("frame-ancestors 'none'"));
    const info = await fetch(`${base}/api/auth/info`);
    assert.equal(info.headers.get('x-content-type-options'), 'nosniff');
    assert.equal(info.headers.get('x-frame-options'), 'DENY');
    const adminHtml = await adminPage.text();
    assert.ok(adminHtml.includes('Security log') && adminHtml.includes('href="/pair"'));
    const connHtml = await (await fetch(`${base}/connections`)).text();
    assert.ok(connHtml.includes('href="/pair"'));

    const pairPage = await fetch(`${base}/pair`);
    assert.equal(pairPage.status, 200);
    assert.ok((await pairPage.text()).includes('Pair your phone'));

    // Pairing payload: one-time code + QR for the reachable address.
    const pair = await api(base, 'GET', '/api/admin/pair', { headers: ADMIN });
    assert.equal(pair.status, 200);
    assert.match(pair.data.code.code, /^[A-Z0-9]{4}-[A-Z0-9]{4}$/);
    assert.ok(pair.data.code.expiresAt > Date.now() && pair.data.code.ttlMs === 5 * 60 * 1000);
    assert.equal(pair.data.addresses.length, 1);
    const a = pair.data.addresses[0];
    assert.equal(a.kind, 'wifi');
    assert.equal(a.hostPort, `127.0.0.1:${port}`);
    assert.equal(a.appAddress, `127.0.0.1:${port}`);
    assert.ok(a.uri.startsWith(`pocketharness://pair?v=1&host=127.0.0.1&port=${port}&`));
    assert.ok(a.uri.includes(`code=${pair.data.code.code}`));
    assert.ok(a.qrSvg.startsWith('<svg '));
    const pair2 = await api(base, 'GET', '/api/admin/pair', { headers: ADMIN });
    assert.equal(pair2.data.code.code, pair.data.code.code, 'GET without refresh keeps the same code');

    const pairNoAuth = await api(base, 'GET', '/api/admin/pair', { token: null });
    assert.equal(pairNoAuth.status, 401);

    // Wrong code -> 401 bad_pair_code; the good code creates a request once.
    const wrong = await api(base, 'POST', '/api/auth/request', { body: { password: '', pairCode: 'ZZZZ-ZZZZ', deviceName: 'Phone', platform: 'android', clientId: TEST_CLIENT_ID } });
    assert.equal(wrong.status, 401);
    assert.equal(wrong.data.error.code, 'bad_pair_code');
    const req1 = await api(base, 'POST', '/api/auth/request', { body: { password: '', pairCode: pair.data.code.code, deviceName: 'Phone', platform: 'android', clientId: TEST_CLIENT_ID } });
    assert.equal(req1.status, 200);
    assert.equal(req1.data.ok, true);
    const reuse = await api(base, 'POST', '/api/auth/request', { body: { password: '', pairCode: pair.data.code.code, deviceName: 'Phone', platform: 'android', clientId: TEST_CLIENT_ID } });
    assert.equal(reuse.status, 401, 'a pairing code works only once');
    assert.equal(reuse.data.error.code, 'bad_pair_code');

    // Fresh code via POST /api/admin/pair-code, then approve + poll + silent login.
    const fresh = await api(base, 'POST', '/api/admin/pair-code', { headers: ADMIN, body: {} });
    assert.equal(fresh.status, 200);
    assert.notEqual(fresh.data.code.code, pair.data.code.code);
    const req2 = await api(base, 'POST', '/api/auth/request', { body: { pairCode: fresh.data.code.code, deviceName: 'Phone 2', platform: 'android', clientId: TEST_CLIENT_ID } });
    assert.equal(req2.status, 200);
    const appr = await api(base, 'POST', '/api/admin/approve', { headers: ADMIN, body: { id: req2.data.requestId, scopes: ['view', 'send'], remember: true } });
    assert.equal(appr.status, 200);
    const polled = await api(base, 'POST', '/api/auth/poll', { body: req2.data });
    assert.equal(polled.status, 200);
    assert.equal(polled.data.status, 'approved');
    const deviceToken = polled.data.token;
    assert.ok(deviceToken && deviceToken.startsWith('phd_'));
    const login = await api(base, 'POST', '/api/auth/login', { body: { clientId: TEST_CLIENT_ID, token: deviceToken } });
    assert.equal(login.data.status, 'approved');
    assert.equal(login.data.deviceId, appr.data.deviceId);

    // Audit API records the whole story (admin only), newest first.
    const audit = await api(base, 'GET', '/api/admin/audit?limit=50', { headers: ADMIN });
    assert.equal(audit.status, 200);
    const types = audit.data.events.map((e) => e.type);
    for (const want of ['pair_code.rejected', 'request.created', 'request.approved', 'login.approved']) {
      assert.ok(types.includes(want), `audit should include ${want}: ${types.join(', ')}`);
    }
    const created = audit.data.events.find((e) => e.type === 'request.created');
    assert.equal(created.via, 'pair_code');
    assert.ok(!JSON.stringify(audit.data.events).includes('phd_'), 'audit must not contain device keys');
    assert.ok(!JSON.stringify(audit.data.events).includes(fresh.data.code.code), 'audit must not contain pairing codes');
    const auditNoAuth = await api(base, 'GET', '/api/admin/audit', { token: null });
    assert.equal(auditNoAuth.status, 401);

    // Master key rotation via CLI invalidates remembered devices.
    const cfgFile = path.join(home, 'config.json');
    const tokenBefore = JSON.parse(fs.readFileSync(cfgFile, 'utf8')).token;
    const rot = spawnSync(process.execPath, [BRIDGE, '--rotate-master-key'], { env: { ...process.env, POCKETHARNESS_HOME: home }, encoding: 'utf8' });
    assert.equal(rot.status, 0, rot.stderr);
    assert.ok(rot.stdout.includes('Master key rotated'));
    const tokenAfter = JSON.parse(fs.readFileSync(cfgFile, 'utf8')).token;
    assert.notEqual(tokenAfter, tokenBefore);
    // The running gateway keeps the old master in memory: restart it to apply the new key.
    await stop();
    await start();
    const relog = await api(base, 'POST', '/api/auth/login', { body: { clientId: TEST_CLIENT_ID, token: deviceToken } });
    assert.equal(relog.status, 200);
    assert.equal(relog.data.status, 'password_required', 'a device key derived from the old master key no longer signs in');
    assert.ok(!JSON.stringify(relog.data).includes(deviceToken));
    const listed = spawnSync(process.execPath, [BRIDGE, '--list-audit', '3'], { env: { ...process.env, POCKETHARNESS_HOME: home }, encoding: 'utf8' });
    assert.equal(listed.status, 0, listed.stderr);
    const lines = listed.stdout.trim().split('\n');
    assert.equal(lines.length, 3);
    assert.ok(lines[0].includes('master.rotated'), 'newest audit line is the rotation');

    // --tls-cert without --tls-key must fail cleanly.
    const badTls = spawnSync(process.execPath, [BRIDGE, '--tls-cert', 'x.pem'], { env: { ...process.env, POCKETHARNESS_HOME: home }, encoding: 'utf8' });
    assert.notEqual(badTls.status, 0);
    assert.ok(badTls.stderr.includes('--tls-key'));

    // Discovery: UDP probe on the same port number gets the gateway answer.
    const probeReply = await new Promise((resolve, reject) => {
      const sock = dgram.createSocket('udp4');
      const timer = setTimeout(() => { sock.close(); reject(new Error('no UDP discovery answer from the gateway')); }, 3000);
      sock.on('message', (msg) => { clearTimeout(timer); sock.close(); resolve(JSON.parse(msg.toString('utf8'))); });
      sock.on('error', (e) => { clearTimeout(timer); reject(e); });
      sock.send(Buffer.from(DISCOVERY_PROBE_JSON), port, '127.0.0.1');
    });
    assert.equal(probeReply.app, 'pocketharness');
    assert.equal(probeReply.port, port);
    assert.equal(probeReply.version, '2.2.1');
    assert.equal(probeReply.harness, 'cli');
    assert.deepEqual(probeReply.addresses, [{ kind: 'wifi', address: '127.0.0.1' }]);

    // Silent login limiter: a flood of failed device-key logins ends in 429.
    let limitedAt = -1;
    let limitedRetry = '';
    for (let i = 0; i < 140; i++) {
      const r = await api(base, 'POST', '/api/auth/login', { body: { clientId: TEST_CLIENT_ID, token: 'phd_not_a_real_key_' + i } });
      if (r.status === 429) { limitedAt = i; limitedRetry = r.headers.get('retry-after') || ''; break; }
      assert.equal(r.status, 200);
      assert.equal(r.data.status, 'password_required');
    }
    assert.ok(limitedAt >= 119 && limitedAt <= 121, `expected the limiter to kick in after 120 failures, got ${limitedAt}`);
    assert.ok(Number(limitedRetry) > 0, '429 carries Retry-After');
    const audit2 = await api(base, 'GET', '/api/admin/audit?limit=5', { headers: ADMIN });
    assert.ok(audit2.data.events.some((e) => e.type === 'login.rate_limited'));
  } finally {
    await stop();
  }
});
