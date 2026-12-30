/*
 * Security page data: where each device was approved from, when it was last
 * seen and from which address, and the age of the master key.
 */
import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn, spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const BRIDGE = path.resolve(HERE, '..', 'bridge.mjs');
const ADMIN = { 'X-PocketHarness-Admin': '1' };
const TEST_CLIENT_ID = 'e1e2c3d4e5f60718293a4b5c6d7e8f94';
const tmp = (prefix) => fs.mkdtempSync(path.join(os.tmpdir(), prefix));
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

async function startGateway(home) {
  const port = await freePort();
  const child = spawn(process.execPath, [BRIDGE, '--port', String(port), '--host', '127.0.0.1', '--no-discovery', '--harness', 'cli'], {
    env: { ...process.env, POCKETHARNESS_HOME: home, POCKETHARNESS_HOOKS_HOME: tmp('ph-hooks-') },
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
      if (r.ok) return { child, base, home, port, log: () => out };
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

test('device info: created / last seen IP and the master key age are reported to the admin overview', async () => {
  const home = tmp('ph-devinfo-');
  let g = await startGateway(home);
  try {
    // A brand-new config.json records when the master key was created.
    const cfg = JSON.parse(fs.readFileSync(path.join(home, 'config.json'), 'utf8'));
    assert.equal(typeof cfg.masterKeyCreatedAt, 'string');
    assert.ok(!Number.isNaN(Date.parse(cfg.masterKeyCreatedAt)));

    let ov = await api(g.base, 'GET', '/api/admin/overview', { headers: ADMIN });
    assert.equal(ov.status, 200);
    assert.equal(typeof ov.data.masterKey.createdAt, 'number');
    assert.equal(ov.data.masterKey.rotatedAt, null);

    await api(g.base, 'POST', '/api/admin/password', { headers: ADMIN, body: { password: 'secret-1214' } });
    const rr = await api(g.base, 'POST', '/api/auth/request', {
      body: { password: 'secret-1214', deviceName: 'Pixel', platform: 'android', clientId: TEST_CLIENT_ID },
    });
    assert.equal(rr.status, 200);
    await api(g.base, 'POST', '/api/admin/approve', {
      headers: ADMIN,
      body: { id: rr.data.requestId, scopes: ['view', 'send'], remember: true },
    });
    const poll = await api(g.base, 'POST', '/api/auth/poll', { body: rr.data });
    const token = poll.data.token;
    assert.ok(token);

    // The approving address is recorded as the device's origin.
    ov = await api(g.base, 'GET', '/api/admin/overview', { headers: ADMIN });
    let dev = ov.data.devices.find((d) => d.name === 'Pixel');
    assert.ok(dev);
    assert.equal(dev.createdIp, '127.0.0.1');
    assert.equal(dev.lastSeenIp, '127.0.0.1');
    assert.equal(typeof dev.createdAt, 'number');

    // Using the device token updates lastSeenAt / lastSeenIp.
    const before = dev.lastSeenAt || 0;
    await sleep(15);
    await api(g.base, 'GET', '/api/auth/me', { token });
    ov = await api(g.base, 'GET', '/api/admin/overview', { headers: ADMIN });
    dev = ov.data.devices.find((d) => d.name === 'Pixel');
    assert.ok(dev.lastSeenAt > before, 'lastSeenAt advanced');
    assert.equal(dev.lastSeenIp, '127.0.0.1');

    // Rotating the master key through the CLI stamps both timestamps.
    await stopGateway(g);
    const rot = spawnSync(process.execPath, [BRIDGE, '--rotate-master-key'], {
      env: { ...process.env, POCKETHARNESS_HOME: home },
      encoding: 'utf8',
    });
    assert.equal(rot.status, 0, rot.stderr + rot.stdout);
    const cfg2 = JSON.parse(fs.readFileSync(path.join(home, 'config.json'), 'utf8'));
    assert.ok(cfg2.masterKeyRotatedAt && cfg2.masterKeyCreatedAt);
    assert.equal(cfg2.masterKeyCreatedAt, cfg2.masterKeyRotatedAt);

    g = await startGateway(home);
    ov = await api(g.base, 'GET', '/api/admin/overview', { headers: ADMIN });
    assert.equal(typeof ov.data.masterKey.rotatedAt, 'number');
    assert.equal(ov.data.masterKey.createdAt, ov.data.masterKey.rotatedAt);
  } finally {
    await stopGateway(g);
  }
});
