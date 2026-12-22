// Tests for the passwordless login of remembered devices:
//   - the master key is never a login and never printed; it only derives one
//     key per remembered device (HMAC-SHA256);
//   - POST /api/auth/login lets a remembered device in without a password
//     (client id + its own device key), anything else gets "password_required";
//   - POST /api/auth/revoke-self lets a phone disconnect and revoke itself;
//   - devices remembered by older versions (random token hash) are migrated to
//     a master-derived key on their first login; rotating the master key
//     invalidates every remembered device.
// Run with: node --test bridge/test/
import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import crypto from 'node:crypto';
import { spawn, spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const BRIDGE = path.resolve(HERE, '..', 'bridge.mjs');
const ADMIN = { 'X-PocketHarness-Admin': '1' };
const PASSWORD = 'secret-1214';
const CLIENT_A = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const CLIENT_B = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
const sha256Hex = (s) => crypto.createHash('sha256').update(String(s)).digest('hex');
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

async function startGateway(home) {
  const port = await freePort();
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

async function api(base, method, p, { body, token, headers = {} } = {}) {
  const h = { ...headers };
  if (token) h.Authorization = `Bearer ${token}`;
  if (body !== undefined) h['Content-Type'] = 'application/json';
  const r = await fetch(base + p, { method, headers: h, body: body !== undefined ? JSON.stringify(body) : undefined });
  let j = null;
  try { j = await r.json(); } catch {}
  return { status: r.status, data: j };
}

async function pairDevice(base, clientId, remember) {
  let r = await api(base, 'POST', '/api/auth/request', {
    body: { password: PASSWORD, deviceName: `Phone ${clientId.slice(0, 4)}`, platform: 'android', clientId },
  });
  assert.equal(r.status, 200, JSON.stringify(r.data));
  const req = r.data;
  r = await api(base, 'POST', '/api/admin/approve', {
    headers: ADMIN, body: { id: req.requestId, scopes: ['view', 'send'], remember },
  });
  assert.equal(r.status, 200, JSON.stringify(r.data));
  r = await api(base, 'POST', '/api/auth/poll', { body: req });
  assert.equal(r.data.status, 'approved');
  return { token: r.data.token, deviceId: r.data.deviceId, requestId: req.requestId, pollToken: req.pollToken };
}

test('Remembered devices sign in without a password; the master key is never a login', async () => {
  const home = fs.mkdtempSync(path.join(os.tmpdir(), 'pocketharness-login-'));
  const g = await startGateway(home);
  try {
    // 1. The master key from config.json is not a bearer token.
    const master = JSON.parse(fs.readFileSync(path.join(home, 'config.json'), 'utf8')).token;
    assert.ok(master && master.length >= 32);
    assert.equal((await api(g.base, 'GET', '/api/projects', { token: master })).status, 401);
    assert.equal((await api(g.base, 'GET', '/api/auth/me', { token: master })).status, 401);
    assert.equal((await api(g.base, 'GET', '/api/admin/overview', { token: master })).status, 401);
    assert.ok(!g.log().includes(master), 'master key must not be printed by the gateway');

    // 2. The old --print-token / --token flags are gone: they fail with a clear message.
    for (const flag of ['--print-token', '--token']) {
      const sp = spawnSync(process.execPath, [BRIDGE, flag], {
        env: { ...process.env, POCKETHARNESS_HOME: home }, encoding: 'utf8', timeout: 4000,
      });
      assert.notEqual(sp.status, 0, flag);
      assert.ok(!String(sp.stdout).includes(master), `${flag} must not print the master key`);
      assert.match(String(sp.stderr), /master key/i, flag);
    }

    // 3. Set the password, pair a remembered device and a session-only device.
    let r = await api(g.base, 'POST', '/api/admin/password', { headers: ADMIN, body: { password: PASSWORD } });
    assert.equal(r.status, 200);
    const a = await pairDevice(g.base, CLIENT_A, true);
    const b = await pairDevice(g.base, CLIENT_B, true);
    const s = await pairDevice(g.base, 'cccccccccccccccccccccccccccccccc', false);
    assert.match(a.token, /^phd_[0-9a-f]{64}$/);
    assert.notEqual(a.token, b.token, 'every remembered device gets its own key');

    // 4. Remembered devices are stored without any secret: no token, no token hash.
    const raw = fs.readFileSync(path.join(home, 'access.json'), 'utf8');
    assert.ok(!raw.includes(a.token) && !raw.includes(b.token));
    const stored = JSON.parse(raw);
    const devA = stored.devices.find((d) => d.id === a.deviceId);
    assert.equal(devA.remembered, true);
    assert.equal(devA.keyVersion, 2);
    assert.equal(devA.clientId, CLIENT_A);
    assert.equal(devA.tokenHash, undefined);

    // 5. Passwordless login: clientId + device key -> approved; everything else -> password_required.
    r = await api(g.base, 'POST', '/api/auth/login', { body: { clientId: CLIENT_A, token: a.token } });
    assert.equal(r.status, 200);
    assert.equal(r.data.status, 'approved');
    assert.equal(r.data.token, a.token);
    assert.deepEqual(r.data.scopes, ['view', 'send']);
    assert.equal(r.data.deviceId, a.deviceId);
    assert.equal(r.data.remembered, true);

    for (const body of [
      {},
      { clientId: CLIENT_A },
      { clientId: CLIENT_A, token: 'phd_' + '0'.repeat(64) },
      { clientId: CLIENT_B, token: a.token }, // another phone cannot use device A's key
      { token: a.token }, // a bound device needs its phone's client id
      { clientId: CLIENT_A, token: master }, // the master key is not a device key
    ]) {
      r = await api(g.base, 'POST', '/api/auth/login', { body });
      assert.equal(r.status, 200);
      assert.equal(r.data.status, 'password_required', JSON.stringify(body));
      assert.equal(r.data.token, undefined);
    }

    // 6. The device key works as a bearer token (scopes enforced, still not master).
    r = await api(g.base, 'GET', '/api/auth/me', { token: a.token });
    assert.equal(r.status, 200);
    assert.equal(r.data.isMaster, false);
    assert.equal(r.data.deviceId, a.deviceId);
    assert.equal((await api(g.base, 'GET', '/api/projects', { token: a.token })).status, 200);
    assert.equal((await api(g.base, 'GET', '/api/admin/overview', { token: a.token })).status, 403);

    // 7. A live session device also signs in via login, with the same client id.
    r = await api(g.base, 'POST', '/api/auth/login', { body: { clientId: 'cccccccccccccccccccccccccccccccc', token: s.token } });
    assert.equal(r.data.status, 'approved');
    assert.equal(r.data.remembered, false);
    r = await api(g.base, 'POST', '/api/auth/login', { body: { clientId: CLIENT_A, token: s.token } });
    assert.equal(r.data.status, 'password_required');

    // 8. Revoke-self: the phone disconnects and revokes itself; its key dies at once.
    r = await api(g.base, 'POST', '/api/auth/revoke-self', { token: b.token });
    assert.equal(r.status, 200);
    assert.equal(r.data.ok, true);
    assert.equal((await api(g.base, 'GET', '/api/auth/me', { token: b.token })).status, 401);
    r = await api(g.base, 'POST', '/api/auth/login', { body: { clientId: CLIENT_B, token: b.token } });
    assert.equal(r.data.status, 'password_required');
    assert.equal((await api(g.base, 'GET', '/api/auth/me', { token: a.token })).status, 200, 'other devices stay');

    // 9. Re-pairing the same phone replaces its old record (no duplicate devices).
    r = await api(g.base, 'GET', '/api/admin/overview', { headers: ADMIN });
    const before = r.data.devices.filter((d) => d.name === 'Phone aaaa').length;
    const a2 = await pairDevice(g.base, CLIENT_A, true);
    assert.notEqual(a2.deviceId, a.deviceId);
    assert.notEqual(a2.token, a.token, 'the replaced record gets a new device id and key');
    assert.equal((await api(g.base, 'GET', '/api/auth/me', { token: a.token })).status, 401);
    r = await api(g.base, 'GET', '/api/admin/overview', { headers: ADMIN });
    assert.equal(r.data.devices.filter((d) => d.name === 'Phone aaaa').length, before);
  } finally {
    await stopGateway(g);
  }
});

test('Devices remembered by an older version are moved to a derived key; rotating the master key revokes them', async () => {
  const home = fs.mkdtempSync(path.join(os.tmpdir(), 'pocketharness-migrate-'));
  // A remembered device in the old format: random token, only its SHA-256 stored.
  const legacyToken = 'phd_' + crypto.randomBytes(30).toString('hex');
  fs.writeFileSync(path.join(home, 'access.json'), JSON.stringify({
    version: 1,
    password: null,
    devices: [{
      id: 'dev_legacy0001', name: 'Old Phone', platform: 'android', scopes: ['view', 'admin'],
      remembered: true, createdAt: Date.now() - 86400000, lastSeenAt: null, expiresAt: null,
      tokenHash: sha256Hex(legacyToken),
    }],
  }, null, 2));
  let g = await startGateway(home);
  try {
    const master1 = JSON.parse(fs.readFileSync(path.join(home, 'config.json'), 'utf8')).token;

    // The old token still authenticates as a bearer...
    assert.equal((await api(g.base, 'GET', '/api/auth/me', { token: legacyToken })).status, 200);

    // ...and the first login upgrades the device to a key derived from the master key.
    let r = await api(g.base, 'POST', '/api/auth/login', { body: { clientId: CLIENT_A, token: legacyToken } });
    assert.equal(r.data.status, 'approved');
    const newToken = r.data.token;
    assert.match(newToken, /^phd_[0-9a-f]{64}$/);
    assert.notEqual(newToken, legacyToken);
    assert.equal((await api(g.base, 'GET', '/api/auth/me', { token: newToken })).status, 200);
    assert.equal((await api(g.base, 'GET', '/api/auth/me', { token: legacyToken })).status, 401, 'old token is retired');
    const stored = JSON.parse(fs.readFileSync(path.join(home, 'access.json'), 'utf8')).devices[0];
    assert.equal(stored.keyVersion, 2);
    assert.equal(stored.clientId, CLIENT_A);
    assert.equal(stored.tokenHash, undefined);
    assert.ok(!fs.readFileSync(path.join(home, 'access.json'), 'utf8').includes(newToken));

    // The derived key really is HMAC-SHA256(master, context + device id).
    const expected = 'phd_' + crypto.createHmac('sha256', master1).update('pocketharness-device-key-v1:' + stored.id).digest('hex');
    assert.equal(newToken, expected);

    // Rotating the master key (new config.json) invalidates every remembered device.
    await stopGateway(g);
    fs.writeFileSync(path.join(home, 'config.json'), JSON.stringify({ token: crypto.randomBytes(24).toString('hex') }, null, 2));
    g = await startGateway(home);
    assert.equal((await api(g.base, 'GET', '/api/auth/me', { token: newToken })).status, 401);
    r = await api(g.base, 'POST', '/api/auth/login', { body: { clientId: CLIENT_A, token: newToken } });
    assert.equal(r.data.status, 'password_required');
  } finally {
    await stopGateway(g);
  }
});
