/*
 * --demo mode: the built-in echo agent answers prompts and a new device is
 * approved on the spot with session-only, non-admin scopes (for quick tries
 * and Google Play review).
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
const CLIENT_ID = 'c1c2c3d4e5f60718293a4b5c6d7e8f92';
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

function freePort() {
  return new Promise((resolve, reject) => {
    const s = http.createServer();
    s.on('error', reject);
    s.listen(0, '127.0.0.1', () => { const p = s.address().port; s.close(() => resolve(p)); });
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

async function waitFor(fn, timeoutMs = 8000) {
  const started = Date.now();
  while (Date.now() - started < timeoutMs) {
    const v = await fn();
    if (v) return v;
    await sleep(60);
  }
  throw new Error('condition not met in time');
}

test('--demo: password login is approved at once without admin, echo agent answers', async () => {
  const port = await freePort();
  const home = fs.mkdtempSync(path.join(os.tmpdir(), 'pocketharness-demo-'));
  const child = spawn(process.execPath, [BRIDGE, '--port', String(port), '--host', '127.0.0.1', '--no-discovery', '--harness', 'cli', '--demo'], {
    env: { ...process.env, POCKETHARNESS_HOME: home }, stdio: ['ignore', 'pipe', 'pipe'],
  });
  const base = `http://127.0.0.1:${port}`;
  try {
    await waitFor(async () => {
      try { return (await fetch(`${base}/api/auth/info`)).ok; } catch { return false; }
    });
    const hdr = { 'X-PocketHarness-Admin': '1' };
    const pw = await api(base, 'POST', '/api/admin/password', { headers: hdr, body: { password: 'review-1214' } });
    assert.equal(pw.status, 200);

    // No admin approval step: the request is approved right away.
    const req = await api(base, 'POST', '/api/auth/request', { body: { password: 'review-1214', deviceName: 'Reviewer', platform: 'test', clientId: CLIENT_ID } });
    assert.equal(req.status, 200, JSON.stringify(req.data));
    const poll = await api(base, 'POST', '/api/auth/poll', { body: req.data });
    assert.equal(poll.status, 200);
    assert.equal(poll.data.status, 'approved', JSON.stringify(poll.data));
    assert.ok(poll.data.token, 'demo device got a token');
    assert.equal(poll.data.remembered, false);
    const scopes = poll.data.scopes || [];
    assert.ok(scopes.includes('view') && scopes.includes('send') && scopes.includes('models'), JSON.stringify(scopes));
    assert.ok(!scopes.includes('admin'), 'demo device must never get admin: ' + JSON.stringify(scopes));
    assert.ok(!scopes.includes('host'), 'demo device must never get host mode: ' + JSON.stringify(scopes));
    const token = poll.data.token;

    // Admin API stays closed for the demo device.
    assert.equal((await api(base, 'GET', '/api/admin/overview', { token })).status, 403);

    // The echo agent answers a prompt end to end.
    const chat = await api(base, 'POST', '/api/control/new_chat', { token, body: {} });
    const sid = chat.data.sessionId;
    assert.ok(sid, 'new chat id: ' + JSON.stringify(chat.data));
    const pr = await api(base, 'POST', '/api/control/prompt', { token, body: { sessionId: sid, text: 'Hello reviewer' } });
    assert.equal(pr.data.ok, true, JSON.stringify(pr.data));
    const blocks = await waitFor(async () => {
      const r = await api(base, 'GET', `/api/projects/no-project/sessions/${sid}/blocks?limit=60`, { token });
      const bs = (r.data && r.data.blocks) || [];
      const text = bs.filter((b) => b.kind === 'assistant').map((b) => (b.segments || []).map((s) => s.text || '').join(' ')).join(' ');
      return text.includes('PocketHarness demo agent') && text.includes('Hello reviewer') ? bs : null;
    });
    assert.ok(blocks.length > 0);
    await waitFor(async () => {
      const m = await api(base, 'GET', `/api/projects/no-project/sessions/${sid}`, { token });
      return m.data && m.data.session && m.data.session.status === 'idle';
    });
  } finally {
    await new Promise((resolve) => {
      if (child.exitCode !== null) return resolve();
      const fin = () => resolve();
      child.once('exit', fin);
      try { child.kill(); } catch { fin(); }
      setTimeout(() => { try { child.kill('SIGKILL'); } catch {} fin(); }, 1500).unref();
    });
  }
});
