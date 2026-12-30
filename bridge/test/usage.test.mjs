/*
 * Usage limits for the subscription CLI harnesses (Claude Code, Codex CLI):
 * response parsers, credential reading, caching and the gateway route
 * GET /api/control/billing.
 */
import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import {
  claudeUsage, claudeUsagePayload, codexUsage, codexUsagePayload, clearUsageCache,
} from '../usage.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const BRIDGE = path.resolve(HERE, '..', 'bridge.mjs');
const TEST_CLIENT_ID = 'd1d2c3d4e5f60718293a4b5c6d7e8f93';
const tmp = (prefix) => fs.mkdtempSync(path.join(os.tmpdir(), prefix));
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

test('claudeUsagePayload: 5-hour and weekly windows, model-specific limits, plan name', () => {
  const raw = {
    five_hour: { utilization: 25, resets_at: '2026-12-30T12:00:00.000Z' },
    seven_day: { utilization: 40, resets_at: '2027-01-05T00:00:00.000Z' },
    seven_day_opus: { utilization: 60, resets_at: '2027-01-05T00:00:00.000Z' },
    seven_day_sonnet: null,
  };
  const out = claudeUsagePayload(raw, { subscriptionType: 'max', now: 1000 });
  assert.equal(out.ok, true);
  assert.equal(out.supported, true);
  assert.equal(out.available, true);
  assert.equal(out.generatedAtIso, new Date(1000).toISOString());
  assert.deepEqual(out.account, { type: 'personal', organization: null });
  assert.deepEqual(out.plan, { name: 'Claude Max', monthlyPriceMicrodollars: null });
  assert.equal(out.limits.length, 2);
  const base = out.limits[0];
  assert.equal(base.category, 'base');
  assert.equal(base.modelIdentifier, null);
  assert.equal(base.fiveHour.remainingBasisPoints, 7500);
  assert.equal(base.fiveHour.resetsAtIso, '2026-12-30T12:00:00.000Z');
  assert.equal(base.fiveHour.canFundNextRequest, true);
  assert.equal(base.weekly.remainingBasisPoints, 6000);
  assert.equal(base.weekly.resetsAtIso, '2027-01-05T00:00:00.000Z');
  const opus = out.limits[1];
  assert.equal(opus.modelIdentifier, 'opus');
  assert.equal(opus.modelLabel, 'Claude Opus');
  assert.equal(opus.weekly.remainingBasisPoints, 4000);
  assert.equal(opus.fiveHour, undefined);

  // fully used is clamped to zero and cannot fund the next request
  const empty = claudeUsagePayload({ five_hour: { utilization: 100, resets_at: '' } }, { now: 1 });
  assert.equal(empty.limits[0].fiveHour.remainingBasisPoints, 0);
  assert.equal(empty.limits[0].fiveHour.canFundNextRequest, false);
  assert.equal(empty.limits[0].fiveHour.resetsAtIso, null);
  assert.equal(empty.plan, null);

  assert.equal(claudeUsagePayload(null).available, false);
  assert.equal(claudeUsagePayload({}).available, false);
  assert.equal(claudeUsagePayload({ error: { type: 'rate_limit_error' } }).available, false);
});

test('codexUsagePayload: primary 5-hour and secondary weekly windows, plan', () => {
  const p1 = 1798621616;
  const p2 = 1799226416;
  const raw = {
    plan_type: 'plus',
    rate_limit: {
      allowed: true,
      primary_window: { used_percent: 10, reset_at: p1, limit_window_seconds: 18000 },
      secondary_window: { used_percent: 50, reset_at: p2, limit_window_seconds: 604800 },
    },
    credits: { has_credits: false, unlimited: false, balance: null },
  };
  const out = codexUsagePayload(raw, { now: 5000 });
  assert.equal(out.available, true);
  assert.equal(out.generatedAtIso, new Date(5000).toISOString());
  assert.deepEqual(out.plan, { name: 'ChatGPT Plus', monthlyPriceMicrodollars: '20000000' });
  assert.equal(out.limits.length, 1);
  const l = out.limits[0];
  assert.equal(l.fiveHour.remainingBasisPoints, 9000);
  assert.equal(l.fiveHour.resetsAtIso, new Date(p1 * 1000).toISOString());
  assert.equal(l.weekly.remainingBasisPoints, 5000);
  assert.equal(l.weekly.resetsAtIso, new Date(p2 * 1000).toISOString());

  // plan fallback from the auth field, pro price
  const pro = codexUsagePayload({ rate_limit: { secondary_window: { used_percent: 0, reset_at: p2, limit_window_seconds: 604800 } } }, { planType: 'pro' });
  assert.equal(pro.plan.name, 'ChatGPT Pro');
  assert.equal(pro.plan.monthlyPriceMicrodollars, '200000000');
  assert.equal(pro.limits[0].fiveHour, undefined);
  assert.equal(pro.limits[0].weekly.remainingBasisPoints, 10000);

  assert.equal(codexUsagePayload(null).available, false);
  assert.equal(codexUsagePayload({}).available, false);
  assert.equal(codexUsagePayload({ plan_type: 'plus' }).available, false);
});

test('claudeUsage: reads ~/.claude/.credentials.json, sends the OAuth headers and caches', async () => {
  clearUsageCache();
  const dir = tmp('ph-claude-home-');
  fs.writeFileSync(path.join(dir, '.credentials.json'), JSON.stringify({
    claudeAiOauth: { accessToken: 'sk-ant-oat-secret-token', subscriptionType: 'pro', refreshToken: 'r' },
  }));
  const calls = [];
  const fetchImpl = async (url, init) => {
    calls.push({ url, headers: init.headers });
    return {
      ok: true,
      async json() {
        return {
          five_hour: { utilization: 5, resets_at: '2026-12-30T12:00:00.000Z' },
          seven_day: { utilization: 30, resets_at: '2027-01-05T00:00:00.000Z' },
        };
      },
    };
  };
  const env = { CLAUDE_CONFIG_DIR: dir, POCKETHARNESS_CLAUDE_USAGE_URL: 'http://usage.test/claude' };
  const out = await claudeUsage({ env, home: tmp('ph-home-'), fetchImpl, now: () => 1234 });
  assert.equal(out.available, true);
  assert.equal(out.plan.name, 'Claude Pro');
  assert.equal(calls.length, 1);
  assert.equal(calls[0].url, 'http://usage.test/claude');
  assert.equal(calls[0].headers.Authorization, 'Bearer sk-ant-oat-secret-token');
  assert.equal(calls[0].headers['anthropic-beta'], 'oauth-2025-04-20');
  assert.ok(!JSON.stringify(out).includes('secret-token'), 'token must not leak');

  // cached: no second request without fresh
  await claudeUsage({ env, home: tmp('ph-home-'), fetchImpl, now: () => 1234 });
  assert.equal(calls.length, 1);
  await claudeUsage({ fresh: true, env, home: tmp('ph-home-'), fetchImpl, now: () => 1234 });
  assert.equal(calls.length, 2);

  // no credentials -> unavailable, no request
  clearUsageCache();
  let called = 0;
  const none = await claudeUsage({
    env: { CLAUDE_CONFIG_DIR: tmp('ph-empty-') },
    home: tmp('ph-home-'),
    fetchImpl: async () => { called++; return { ok: false }; },
  });
  assert.equal(none.available, false);
  assert.equal(called, 0);

  // HTTP error -> unavailable
  clearUsageCache();
  const bad = await claudeUsage({ env, home: tmp('ph-home-'), fetchImpl: async () => ({ ok: false, status: 401 }) });
  assert.equal(bad.available, false);
});

test('codexUsage: reads $CODEX_HOME/auth.json and sends the ChatGPT account headers', async () => {
  clearUsageCache();
  const dir = tmp('ph-codex-home-');
  fs.writeFileSync(path.join(dir, 'auth.json'), JSON.stringify({
    OPENAI_API_KEY: null,
    tokens: { access_token: 'codex-secret-access', account_id: 'acct-123', refresh_token: 'r', id_token: 'i' },
  }));
  const calls = [];
  const fetchImpl = async (url, init) => {
    calls.push({ url, headers: init.headers });
    return {
      ok: true,
      async json() {
        return {
          plan_type: 'plus',
          rate_limit: {
            primary_window: { used_percent: 20, reset_at: 1798621616, limit_window_seconds: 18000 },
            secondary_window: { used_percent: 70, reset_at: 1799226416, limit_window_seconds: 604800 },
          },
        };
      },
    };
  };
  const env = { CODEX_HOME: dir, POCKETHARNESS_CODEX_USAGE_URL: 'http://usage.test/codex' };
  const out = await codexUsage({ env, home: tmp('ph-home-'), fetchImpl, now: () => 777 });
  assert.equal(out.available, true);
  assert.equal(out.plan.name, 'ChatGPT Plus');
  assert.equal(calls.length, 1);
  assert.equal(calls[0].url, 'http://usage.test/codex');
  assert.equal(calls[0].headers.Authorization, 'Bearer codex-secret-access');
  assert.equal(calls[0].headers['chatgpt-account-id'], 'acct-123');
  assert.ok(!JSON.stringify(out).includes('codex-secret-access'));
  assert.equal(out.limits[0].fiveHour.remainingBasisPoints, 8000);
  assert.equal(out.limits[0].weekly.remainingBasisPoints, 3000);

  clearUsageCache();
  const none = await codexUsage({ env: { CODEX_HOME: tmp('ph-empty-') }, home: tmp('ph-home-'), fetchImpl });
  assert.equal(none.available, false);
});

// ---- Gateway: /api/control/billing on claude and codex -------------------------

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
  const ap = await api(base, 'POST', '/api/admin/approve', { headers: hdr, body: { id: r.data.requestId, scopes: ['view', 'send', 'models', 'admin'], remember: true } });
  if (ap.status !== 200) throw new Error('could not approve: ' + JSON.stringify(ap));
  const poll = await api(base, 'POST', '/api/auth/poll', { body: r.data });
  if (poll.status !== 200 || !poll.data.token) throw new Error('could not get the device token: ' + JSON.stringify(poll));
  return poll.data.token;
}

async function startGateway({ harness, extraArgs = [], env = {} }) {
  const port = await freePort();
  const home = env.POCKETHARNESS_HOME || tmp('ph-usage-gw-');
  const args = [BRIDGE, '--port', String(port), '--host', '127.0.0.1', '--no-discovery', '--harness', harness, ...extraArgs];
  const child = spawn(process.execPath, args, {
    env: { ...process.env, POCKETHARNESS_HOME: home, POCKETHARNESS_HOOKS_HOME: tmp('ph-hooks-'), ...env },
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

function startUsageServer(handler) {
  const requests = [];
  const server = http.createServer((req, res) => {
    requests.push({ url: req.url, headers: req.headers });
    const out = handler(req, requests.length);
    const payload = JSON.stringify(out.body || {});
    res.writeHead(out.status || 200, { 'Content-Type': 'application/json' });
    res.end(payload);
  });
  return new Promise((resolve) => {
    server.listen(0, '127.0.0.1', () => {
      const port = server.address().port;
      resolve({ port, requests, close: () => new Promise((r) => server.close(() => r())) });
    });
  });
}

test('Gateway /api/control/billing: Claude Code usage limits through the gateway', async () => {
  const usage = await startUsageServer(() => ({
    body: {
      five_hour: { utilization: 12.5, resets_at: '2026-12-30T16:00:00.000Z' },
      seven_day: { utilization: 42, resets_at: '2027-01-05T00:00:00.000Z' },
    },
  }));
  const claudeDir = tmp('ph-claude-gw-');
  fs.writeFileSync(path.join(claudeDir, '.credentials.json'), JSON.stringify({
    claudeAiOauth: { accessToken: 'gw-claude-token', subscriptionType: 'max' },
  }));
  const claudeCmd = `"${process.execPath}" "${path.join(HERE, 'mock-claude.mjs')}"`;
  const g = await startGateway({
    harness: 'claude',
    extraArgs: ['--claude-command', claudeCmd],
    env: {
      CLAUDE_CONFIG_DIR: claudeDir,
      POCKETHARNESS_CLAUDE_USAGE_URL: `http://127.0.0.1:${usage.port}/api/oauth/usage`,
    },
  });
  try {
    const h = await api(g.base, 'GET', '/api/health', { token: g.token });
    assert.ok(h.data.harness.capabilities.includes('billing'), 'claude advertises billing');
    assert.ok(h.data.adapters.find((a) => a.id === 'claude').capabilities.includes('billing'));

    const b = await api(g.base, 'GET', '/api/control/billing', { token: g.token });
    assert.equal(b.status, 200);
    assert.equal(b.data.ok, true);
    assert.equal(b.data.supported, true);
    assert.equal(b.data.available, true);
    assert.equal(b.data.plan.name, 'Claude Max');
    assert.equal(b.data.limits.length, 1);
    assert.equal(b.data.limits[0].fiveHour.remainingBasisPoints, 8750);
    assert.equal(b.data.limits[0].weekly.remainingBasisPoints, 5800);
    assert.ok(!JSON.stringify(b.data).includes('gw-claude-token'));
    assert.equal(usage.requests.length, 1);
    assert.equal(usage.requests[0].headers.authorization, 'Bearer gw-claude-token');

    // cached snapshot
    await api(g.base, 'GET', '/api/control/billing', { token: g.token });
    assert.equal(usage.requests.length, 1);
    // fresh=1 forces a new upstream call
    await api(g.base, 'GET', '/api/control/billing?fresh=1', { token: g.token });
    assert.equal(usage.requests.length, 2);
  } finally {
    await stopGateway(g);
    await usage.close();
  }
});

test('Gateway /api/control/billing: Codex CLI usage limits through the gateway', async () => {
  const usage = await startUsageServer(() => ({
    body: {
      plan_type: 'pro',
      rate_limit: {
        primary_window: { used_percent: 35, reset_at: 1798621616, limit_window_seconds: 18000 },
        secondary_window: { used_percent: 80, reset_at: 1799226416, limit_window_seconds: 604800 },
      },
    },
  }));
  const codexDir = tmp('ph-codex-gw-');
  fs.writeFileSync(path.join(codexDir, 'auth.json'), JSON.stringify({
    tokens: { access_token: 'gw-codex-token', account_id: 'acct-gw', refresh_token: 'r' },
  }));
  const codexCmd = `"${process.execPath}" "${path.join(HERE, 'mock-codex.mjs')}"`;
  const g = await startGateway({
    harness: 'codex',
    extraArgs: ['--codex-command', codexCmd],
    env: {
      CODEX_HOME: codexDir,
      POCKETHARNESS_CODEX_USAGE_URL: `http://127.0.0.1:${usage.port}/backend-api/wham/usage`,
    },
  });
  try {
    const h = await api(g.base, 'GET', '/api/health', { token: g.token });
    assert.ok(h.data.harness.capabilities.includes('billing'), 'codex advertises billing');
    const b = await api(g.base, 'GET', '/api/control/billing', { token: g.token });
    assert.equal(b.data.available, true);
    assert.equal(b.data.plan.name, 'ChatGPT Pro');
    assert.equal(b.data.limits[0].fiveHour.remainingBasisPoints, 6500);
    assert.equal(b.data.limits[0].weekly.remainingBasisPoints, 2000);
    assert.equal(usage.requests.length, 1);
    assert.equal(usage.requests[0].headers['chatgpt-account-id'], 'acct-gw');
    assert.ok(!JSON.stringify(b.data).includes('gw-codex-token'));
  } finally {
    await stopGateway(g);
    await usage.close();
  }
});
