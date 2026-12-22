// Tests for the overlay "Stop" flow (Remote control bar in the harness window):
//   - Stop disconnects the active device at once: its key and silent login are
//     refused, its SSE streams get device.revoked;
//   - a remembered device stays in access.json while on hold and the overlay
//     asks "Revoke access?";
//   - ✓ (revoke) removes the device from the remembered devices for good;
//   - ✕ (keep) releases the hold: the same key signs in silently again;
//   - a session device (not remembered) is revoked right away — no prompt;
//   - an unanswered prompt expires on its own and keeps the device remembered.
// The overlay JS is executed against a tiny fake DOM, so the page state machine
// (Stop -> Disconnecting… -> Revoke access? ✓/✕) is exercised end to end with
// the indicator loop and the real auth module.
// Run with: node --test bridge/test/
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import crypto from 'node:crypto';
import { createAuth } from '../auth.mjs';
import { createKickController } from '../kick.mjs';
import { createRemoteIndicator, indicatorExpression } from '../indicator.mjs';

const CLIENT_A = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const CLIENT_B = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
const T0 = 1800000000000;

function makeAuth() {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'pocketharness-kick-'));
  const file = path.join(dir, 'access.json');
  const master = crypto.randomBytes(32).toString('hex');
  const clock = { t: T0 };
  const logs = [];
  const auth = createAuth({ file, getMasterToken: () => master, log: (m) => logs.push(m), now: () => clock.t });
  auth.setPassword('secret-1214');
  return { auth, file, clock, logs };
}

function pair(auth, { name, clientId, remember }) {
  const req = auth.createRequest({ deviceName: name, platform: 'test', ip: '127.0.0.1', clientId });
  const ap = auth.approveRequest(req.requestId, { scopes: ['view', 'send'], remember });
  assert.equal(ap.ok, true);
  const polled = auth.pollRequest(req.requestId, req.pollToken);
  assert.equal(polled.status, 'approved');
  return { id: ap.deviceId, name, clientId, token: polled.token };
}

// Minimal DOM good enough for indicatorExpression: one host element with a
// shadow root whose innerHTML is scanned for <button id="..."> elements.
function makeDom() {
  const byId = new Map();
  let html = '';
  const buttons = new Map();
  const root = {
    get innerHTML() { return html; },
    set innerHTML(v) {
      html = String(v);
      buttons.clear();
      const re = /<button id="([^"]+)"/g;
      let m;
      while ((m = re.exec(html))) {
        const id = m[1];
        buttons.set(id, {
          listeners: [],
          addEventListener(type, fn) { if (type === 'click') this.listeners.push(fn); },
          click() { for (const fn of [...this.listeners]) fn(); },
        });
      }
    },
    getElementById(id) { return buttons.get(id) || null; },
  };
  function makeHost() {
    return {
      id: '',
      isConnected: false,
      style: { cssText: '' },
      attrs: {},
      shadowRoot: null,
      setAttribute(k, v) { this.attrs[k] = v; },
      attachShadow() { this.shadowRoot = root; return root; },
      remove() { this.isConnected = false; if (byId.get(this.id) === this) byId.delete(this.id); },
    };
  }
  const doc = {
    body: { appendChild(el) { el.isConnected = true; if (el.id) byId.set(el.id, el); } },
    documentElement: null,
    createElement() { return makeHost(); },
    getElementById(id) { const el = byId.get(id); return el && el.isConnected ? el : null; },
  };
  const win = {};
  const run = (expr) => new Function('window', 'document', 'return ' + expr)(win, doc);
  return {
    run,
    html: () => html,
    hostPresent: () => byId.has('pocketharness-indicator'),
    has: (id) => buttons.has(id),
    click(id) {
      const b = buttons.get(id);
      if (!b) throw new Error('no button #' + id + ' (html: ' + html.slice(0, 300) + ')');
      b.click();
    },
    state: () => win.__pocketHarnessIndicator,
  };
}

function makeRig({ ttlMs = 60000 } = {}) {
  const { auth, clock, logs, file } = makeAuth();
  const dom = makeDom();
  const revokedEvents = [];
  const events = { revokeDevice: (id) => revokedEvents.push(id) };
  const kick = createKickController({ auth, events, log: (m) => logs.push(m), ttlMs, now: () => clock.t });
  let active = [];
  const indicator = createRemoteIndicator({
    cdp: { evaluate: async (expr) => dom.run(expr) },
    getActiveDevices: () => active,
    getAsk: () => kick.ask(),
    onStop: () => {
      const list = active;
      active = [];
      return kick.stop(list);
    },
    onAnswer: (kind) => kick.answer(kind),
    log: (m) => logs.push(m),
    intervalMs: 60000,
  });
  return {
    auth, clock, logs, file, dom, kick, indicator, revokedEvents,
    setActive(list) { active = list; },
  };
}

test('Stop disconnects a remembered device at once; the cross keeps it remembered and it signs in again', async () => {
  const rig = makeRig();
  const { auth, dom, indicator, revokedEvents } = rig;
  const phone = pair(auth, { name: 'Phone A', clientId: CLIENT_A, remember: true });
  rig.setActive([{ id: phone.id, name: phone.name, scopes: ['view', 'send'], remembered: true }]);

  await indicator.tick(); // normal bar with the Stop button
  assert.ok(dom.hostPresent());
  assert.ok(dom.has('stop'));
  assert.match(dom.html(), /Remote control: Phone A/);

  dom.click('stop'); // the PC user presses Stop
  assert.match(dom.html(), /Disconnecting…/);
  assert.equal(dom.state().stopRequested, true);

  await indicator.tick(); // stop is processed: disconnected, held, "Revoke access?" prompt
  assert.match(dom.html(), /Revoke access\?/);
  assert.ok(dom.has('ok') && dom.has('no'));
  assert.equal(dom.state().stopping, false);
  assert.equal(revokedEvents.length, 1, 'the SSE stream gets device.revoked');
  assert.equal(revokedEvents[0], phone.id);
  assert.equal(auth.authenticate(phone.token), null, 'the key is refused right after Stop');
  assert.equal(auth.login({ clientId: CLIENT_A, token: phone.token }).status, 'password_required', 'no silent login while on hold');
  assert.equal(auth.isKicked(phone.id), true);
  assert.ok(auth.listDevices().some((d) => d.id === phone.id), 'the device is still remembered while the question is open');
  assert.deepEqual(rig.kick.ask().names, ['Phone A']);

  dom.click('no'); // cross: keep it remembered
  assert.equal(dom.state().answer, 'keep');
  await indicator.tick();
  assert.equal(rig.kick.ask(), null);
  assert.equal(dom.hostPresent(), false, 'the overlay disappears after the answer');
  assert.equal(auth.isKicked(phone.id), false);
  assert.ok(auth.authenticate(phone.token), 'the same key works again');
  assert.equal(auth.login({ clientId: CLIENT_A, token: phone.token }).status, 'approved');
  assert.ok(auth.listDevices().some((d) => d.id === phone.id), 'still remembered');
  assert.ok(rig.logs.some((m) => m.includes('Kept remembered')));
});

test('check mark on "Revoke access?" removes the remembered device for good', async () => {
  const rig = makeRig();
  const { auth, dom, indicator } = rig;
  const phone = pair(auth, { name: 'Phone A', clientId: CLIENT_A, remember: true });
  rig.setActive([{ id: phone.id, name: phone.name, scopes: ['view'], remembered: true }]);

  await indicator.tick();
  dom.click('stop');
  await indicator.tick();
  assert.match(dom.html(), /Revoke access\?/);

  dom.click('ok'); // revoke access
  assert.equal(dom.state().answer, 'revoke');
  await indicator.tick();
  assert.equal(dom.hostPresent(), false);
  assert.equal(rig.kick.ask(), null);
  assert.equal(auth.authenticate(phone.token), null);
  assert.equal(auth.login({ clientId: CLIENT_A, token: phone.token }).status, 'password_required');
  assert.equal(auth.listDevices().some((d) => d.id === phone.id), false, 'removed from the remembered devices');
  const stored = JSON.parse(fs.readFileSync(rig.file, 'utf8'));
  assert.equal(stored.devices.some((d) => d.id === phone.id), false);
  assert.ok(rig.logs.some((m) => m.includes('Revoke access confirmed')));
});

test('a session device (not remembered) is disconnected without any "Revoke access?" prompt', async () => {
  const rig = makeRig();
  const { auth, dom, indicator, revokedEvents } = rig;
  const guest = pair(auth, { name: 'Guest', clientId: CLIENT_B, remember: false });
  rig.setActive([{ id: guest.id, name: guest.name, scopes: ['view'], remembered: false }]);

  await indicator.tick();
  dom.click('stop');
  await indicator.tick();
  assert.equal(dom.hostPresent(), false, 'no prompt, the overlay is gone');
  assert.equal(dom.html().includes('Revoke access?'), false);
  assert.equal(rig.kick.ask(), null);
  assert.deepEqual(revokedEvents, [guest.id]);
  assert.equal(auth.authenticate(guest.token), null);
  assert.equal(auth.listDevices().some((d) => d.id === guest.id), false);
  assert.deepEqual(rig.kick.answer('keep'), { ok: false });
});

test('an unanswered "Revoke access?" expires on its own and keeps the device remembered', async () => {
  const rig = makeRig({ ttlMs: 60000 });
  const { auth, clock, dom, indicator } = rig;
  const phone = pair(auth, { name: 'Phone A', clientId: CLIENT_A, remember: true });
  rig.setActive([{ id: phone.id, name: phone.name, scopes: ['view'], remembered: true }]);

  await indicator.tick();
  dom.click('stop');
  await indicator.tick();
  assert.match(dom.html(), /Revoke access\?/);
  assert.equal(auth.authenticate(phone.token), null);

  clock.t += 60001; // nobody answered in the overlay
  await indicator.tick();
  assert.equal(dom.hostPresent(), false);
  assert.equal(rig.kick.ask(), null);
  assert.equal(auth.isKicked(phone.id), false);
  assert.ok(auth.authenticate(phone.token), 'the device is remembered and signs in again');
  assert.ok(auth.listDevices().some((d) => d.id === phone.id));
  assert.ok(rig.logs.some((m) => m.includes('timed out')));
});

test('indicatorExpression: the normal bar has Stop + collapse, the ask bar has check mark and cross', () => {
  const dom = makeDom();
  let res = dom.run(indicatorExpression([{ name: 'Phone A', scopes: ['view', 'send'], remembered: true }], null));
  assert.equal(res.present, true);
  assert.ok(dom.has('stop') && dom.has('mini'));
  assert.match(dom.html(), /Remote control: Phone A/);
  assert.match(dom.html(), /view · send/);

  dom.click('mini'); // collapse to the "!" square
  res = dom.run(indicatorExpression([{ name: 'Phone A', scopes: ['view', 'send'], remembered: true }], null));
  assert.equal(res.present, true);
  assert.equal(dom.state().collapsed, true);
  assert.ok(dom.has('sq'));

  res = dom.run(indicatorExpression([], { names: ['Phone A'] }));
  assert.equal(res.present, true);
  assert.ok(dom.has('ok') && dom.has('no'));
  assert.equal(dom.state().collapsed, false, 'the question forces the bar open');
  assert.match(dom.html(), /Revoke access\?/);

  dom.click('ok');
  res = dom.run(indicatorExpression([], { names: ['Phone A'] }));
  assert.equal(res.answer, 'revoke');
  assert.equal(res.present, false);
  assert.equal(dom.hostPresent(), false);
});
