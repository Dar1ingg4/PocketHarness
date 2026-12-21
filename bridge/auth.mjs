/*
 * Device access for the PocketHarness gateway:
 *   - a remote-control password set on the PC (scrypt hash, never stored in plain text)
 *   - pending requests from remote devices that the PC user approves or denies
 *   - device tokens bound to a set of permission scopes
 *   - "remember this device" (persisted) vs. session-only devices (in memory)
 *
 * State lives in ~/.pocketharness/access.json (devices + password hash).
 * Pending requests and session-only devices live in memory only.
 */

import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';

export const ALL_SCOPES = Object.freeze(['view', 'send', 'models', 'admin']);
export const SCOPE_INFO = Object.freeze({
  view: 'View projects, sessions and transcripts',
  send: 'Send tasks, stop the agent and answer approvals',
  models: 'Change the model and reasoning level',
  admin: 'Administer devices, change shell-command policy and run debug actions',
});

export const REQUEST_TTL_MS = 5 * 60 * 1000;
export const SESSION_DEVICE_TTL_MS = 24 * 60 * 60 * 1000;
const FAIL_WINDOW_MS = 10 * 60 * 1000;
const MAX_FAILS = 8;
const BLOCK_MS = 5 * 60 * 1000;
const MIN_PASSWORD_LEN = 6;
const MAX_PASSWORD_LEN = 200;
const LAST_SEEN_SAVE_INTERVAL_MS = 60 * 1000;

function sha256Hex(s) {
  return crypto.createHash('sha256').update(String(s)).digest('hex');
}

function tokenEquals(a, b) {
  const ha = crypto.createHash('sha256').update(String(a)).digest();
  const hb = crypto.createHash('sha256').update(String(b)).digest();
  return crypto.timingSafeEqual(ha, hb);
}

function hexEquals(a, b) {
  if (typeof a !== 'string' || typeof b !== 'string' || a.length !== b.length) return false;
  try {
    return crypto.timingSafeEqual(Buffer.from(a, 'hex'), Buffer.from(b, 'hex'));
  } catch {
    return false;
  }
}

function cleanLabel(v, max, fallback) {
  const s = String(v == null ? '' : v).replace(/[\u0000-\u001f\u007f]/g, ' ').replace(/\s+/g, ' ').trim();
  return (s || fallback).slice(0, max);
}

function isDevice(d) {
  return !!d && typeof d === 'object' && typeof d.id === 'string' && typeof d.tokenHash === 'string' && Array.isArray(d.scopes);
}

export function createAuth({ file, getMasterToken, log = () => {}, now = () => Date.now() }) {
  const data = { version: 1, password: null, devices: [] };
  const pending = new Map(); // requestId -> request record
  const sessionDevices = []; // remembered=false devices, in memory only
  const fails = new Map(); // ip -> { times: [ms], blockedUntil: ms }
  let mtimeMs = null;
  let lastSeenSavedAt = 0;

  function emit(msg) {
    try { log(msg); } catch { /* ignore */ }
  }

  function ensureLoaded() {
    let st = null;
    try { st = fs.statSync(file); } catch { return; }
    if (mtimeMs !== null && st.mtimeMs === mtimeMs) return;
    try {
      const j = JSON.parse(fs.readFileSync(file, 'utf8'));
      data.password = j && j.password && typeof j.password.hash === 'string' && typeof j.password.salt === 'string'
        ? j.password
        : null;
      data.devices = Array.isArray(j && j.devices) ? j.devices.filter(isDevice) : [];
      mtimeMs = st.mtimeMs;
    } catch (e) {
      emit(`[auth] could not read ${file}: ${e.message}`);
    }
  }

  function persist() {
    const dir = path.dirname(file);
    const tmp = `${file}.tmp`;
    fs.mkdirSync(dir, { recursive: true });
    fs.writeFileSync(tmp, JSON.stringify(data, null, 2) + '\n', { mode: 0o600 });
    fs.renameSync(tmp, file);
    try { mtimeMs = fs.statSync(file).mtimeMs; } catch { mtimeMs = null; }
  }

  function sweep() {
    const t = now();
    for (const [id, r] of pending) {
      if (r.status === 'pending' && t > r.expiresAt) r.status = 'expired';
      if (t > r.expiresAt + 10 * 60 * 1000) pending.delete(id);
    }
    for (let i = sessionDevices.length - 1; i >= 0; i--) {
      const d = sessionDevices[i];
      if (d.expiresAt && t > d.expiresAt) sessionDevices.splice(i, 1);
    }
  }

  function normalizeScopes(input) {
    let list = input;
    if (typeof input === 'string') list = input.split(/[\s,]+/);
    if (!Array.isArray(list)) return [];
    const out = [];
    for (const raw of list) {
      const s = String(raw || '').trim().toLowerCase();
      if (ALL_SCOPES.includes(s) && !out.includes(s)) out.push(s);
    }
    // Keep a stable order: view, send, models, admin.
    return ALL_SCOPES.filter((s) => out.includes(s));
  }

  // ---- password ----------------------------------------------------------

  function hashPassword(password, saltHex) {
    const salt = saltHex ? Buffer.from(saltHex, 'hex') : crypto.randomBytes(16);
    const hash = crypto.scryptSync(String(password).normalize('NFKC'), salt, 32);
    return { alg: 'scrypt', salt: salt.toString('hex'), hash: hash.toString('hex') };
  }

  function validatePassword(password) {
    if (typeof password !== 'string') return { ok: false, error: 'password_required' };
    if (password.length < MIN_PASSWORD_LEN) return { ok: false, error: 'password_too_short', min: MIN_PASSWORD_LEN };
    if (password.length > MAX_PASSWORD_LEN) return { ok: false, error: 'password_too_long', max: MAX_PASSWORD_LEN };
    return { ok: true };
  }

  function setPassword(password) {
    ensureLoaded();
    const v = validatePassword(password);
    if (!v.ok) return v;
    const h = hashPassword(password);
    data.password = { ...h, updatedAt: now() };
    persist();
    emit('[auth] remote-control password updated');
    return { ok: true };
  }

  function clearPassword() {
    ensureLoaded();
    data.password = null;
    persist();
    emit('[auth] remote-control password removed');
    return { ok: true };
  }

  function passwordSet() {
    ensureLoaded();
    return !!(data.password && data.password.hash);
  }

  function passwordUpdatedAt() {
    ensureLoaded();
    return data.password ? data.password.updatedAt || null : null;
  }

  function verifyPassword(password) {
    ensureLoaded();
    const p = data.password;
    if (!p || !p.hash || !p.salt) return { ok: false, reason: 'password_not_set' };
    const expected = Buffer.from(p.hash, 'hex');
    const actual = crypto.scryptSync(String(password == null ? '' : password).normalize('NFKC'), Buffer.from(p.salt, 'hex'), expected.length);
    return crypto.timingSafeEqual(actual, expected) ? { ok: true } : { ok: false, reason: 'bad_password' };
  }

  // Checks the password with a per-IP failure limiter.
  function attemptPassword(ip, password) {
    const t = now();
    const key = String(ip || 'unknown');
    let st = fails.get(key);
    if (st && st.blockedUntil > t) {
      return { ok: false, reason: 'too_many_attempts', retryAfter: Math.ceil((st.blockedUntil - t) / 1000) };
    }
    const v = verifyPassword(password);
    if (v.ok) {
      fails.delete(key);
      return { ok: true };
    }
    if (v.reason === 'password_not_set') return v;
    if (!st) { st = { times: [], blockedUntil: 0 }; fails.set(key, st); }
    st.times = st.times.filter((x) => t - x < FAIL_WINDOW_MS);
    st.times.push(t);
    if (st.times.length >= MAX_FAILS) {
      st.blockedUntil = t + BLOCK_MS;
      emit(`[auth] too many password attempts from ${key}, blocked for ${Math.round(BLOCK_MS / 1000)}s`);
    }
    return v;
  }

  // ---- pending requests ---------------------------------------------------

  function createRequest({ deviceName, platform, ip }) {
    const t = now();
    const id = crypto.randomBytes(12).toString('hex');
    const pollToken = crypto.randomBytes(24).toString('hex');
    const rec = {
      id,
      deviceName: cleanLabel(deviceName, 64, 'Remote device'),
      platform: cleanLabel(platform, 24, 'unknown'),
      ip: cleanLabel(ip, 48, ''),
      pollTokenHash: sha256Hex(pollToken),
      createdAt: t,
      expiresAt: t + REQUEST_TTL_MS,
      status: 'pending',
      token: null,
      scopes: null,
      deviceId: null,
      remembered: false,
    };
    pending.set(id, rec);
    emit(`[auth] control request ${id} from "${rec.deviceName}" (${rec.platform}, ${rec.ip})`);
    return { requestId: id, pollToken, expiresAt: rec.expiresAt };
  }

  function pollRequest(id, pollToken) {
    ensureLoaded();
    sweep();
    const rec = pending.get(String(id || ''));
    if (!rec || !hexEquals(rec.pollTokenHash, sha256Hex(String(pollToken || '')))) {
      return { ok: false, status: 'unknown' };
    }
    if (rec.status === 'pending') {
      return { ok: true, status: 'pending', expiresAt: rec.expiresAt };
    }
    if (rec.status === 'denied') {
      pending.delete(rec.id);
      return { ok: false, status: 'denied' };
    }
    if (rec.status === 'expired') {
      pending.delete(rec.id);
      return { ok: false, status: 'expired' };
    }
    if (rec.status === 'approved') {
      const out = {
        ok: true,
        status: 'approved',
        token: rec.token,
        scopes: rec.scopes,
        deviceId: rec.deviceId,
        remembered: rec.remembered,
      };
      pending.delete(rec.id);
      return out;
    }
    pending.delete(rec.id);
    return { ok: false, status: 'unknown' };
  }

  function approveRequest(id, { scopes, remember } = {}) {
    ensureLoaded();
    sweep();
    const rec = pending.get(String(id || ''));
    if (!rec) return { ok: false, error: 'unknown_request' };
    if (rec.status !== 'pending') return { ok: false, error: 'request_not_pending', status: rec.status };
    const sc = normalizeScopes(scopes);
    if (sc.length === 0) return { ok: false, error: 'scopes_required' };

    const t = now();
    const token = `phd_${crypto.randomBytes(30).toString('hex')}`;
    const device = {
      id: `dev_${crypto.randomBytes(6).toString('hex')}`,
      name: rec.deviceName,
      platform: rec.platform,
      scopes: sc,
      remembered: !!remember,
      createdAt: t,
      lastSeenAt: null,
      expiresAt: remember ? null : t + SESSION_DEVICE_TTL_MS,
      tokenHash: sha256Hex(token),
    };
    if (device.remembered) {
      data.devices.push(device);
      persist();
    } else {
      sessionDevices.push(device);
    }
    rec.status = 'approved';
    rec.token = token;
    rec.scopes = sc;
    rec.deviceId = device.id;
    rec.remembered = device.remembered;
    emit(`[auth] approved "${device.name}" — scopes: ${sc.join(', ')}; ${device.remembered ? 'remembered' : 'session only'}`);
    return { ok: true, deviceId: device.id, scopes: sc, remembered: device.remembered, deviceName: device.name };
  }

  function denyRequest(id) {
    ensureLoaded();
    sweep();
    const rec = pending.get(String(id || ''));
    if (!rec) return { ok: false, error: 'unknown_request' };
    if (rec.status !== 'pending') return { ok: false, error: 'request_not_pending', status: rec.status };
    rec.status = 'denied';
    emit(`[auth] denied request from "${rec.deviceName}"`);
    return { ok: true };
  }

  // ---- device tokens ------------------------------------------------------

  function authenticate(tokenStr) {
    if (typeof tokenStr !== 'string' || !tokenStr) return null;
    const master = getMasterToken();
    if (master && tokenEquals(tokenStr, master)) {
      return { kind: 'master', isMaster: true, id: null, name: 'PC admin', platform: 'desktop', scopes: [...ALL_SCOPES], remembered: true, expiresAt: null };
    }
    ensureLoaded();
    sweep();
    const h = sha256Hex(tokenStr);
    const t = now();
    const all = [...data.devices, ...sessionDevices];
    for (const d of all) {
      if (!hexEquals(d.tokenHash, h)) continue;
      if (d.expiresAt && t > d.expiresAt) return null;
      d.lastSeenAt = t;
      if (d.remembered && t - lastSeenSavedAt > LAST_SEEN_SAVE_INTERVAL_MS) {
        lastSeenSavedAt = t;
        try { persist(); } catch (e) { emit(`[auth] could not save lastSeen: ${e.message}`); }
      }
      return {
        kind: 'device',
        isMaster: false,
        id: d.id,
        name: d.name,
        platform: d.platform,
        scopes: [...d.scopes],
        remembered: !!d.remembered,
        expiresAt: d.expiresAt || null,
      };
    }
    return null;
  }

  function publicDevice(d) {
    return {
      id: d.id,
      name: d.name,
      platform: d.platform,
      scopes: [...d.scopes],
      remembered: !!d.remembered,
      createdAt: d.createdAt || null,
      lastSeenAt: d.lastSeenAt || null,
      expiresAt: d.expiresAt || null,
    };
  }

  function listDevices() {
    ensureLoaded();
    sweep();
    return [...data.devices, ...sessionDevices].map(publicDevice).sort((a, b) => (b.createdAt || 0) - (a.createdAt || 0));
  }

  function revokeDevice(id) {
    ensureLoaded();
    sweep();
    let removed = false;
    const before = data.devices.length;
    data.devices = data.devices.filter((d) => d.id !== id);
    if (data.devices.length !== before) { persist(); removed = true; }
    for (let i = sessionDevices.length - 1; i >= 0; i--) {
      if (sessionDevices[i].id === id) { sessionDevices.splice(i, 1); removed = true; }
    }
    if (removed) emit(`[auth] revoked device ${id}`);
    return removed;
  }

  function setDeviceScopes(id, scopes) {
    ensureLoaded();
    sweep();
    const sc = normalizeScopes(scopes);
    if (sc.length === 0) return { ok: false, error: 'scopes_required' };
    const all = [...data.devices, ...sessionDevices];
    const d = all.find((x) => x.id === id);
    if (!d) return { ok: false, error: 'unknown_device' };
    d.scopes = sc;
    if (d.remembered) persist();
    emit(`[auth] scopes of "${d.name}" changed to: ${sc.join(', ')}`);
    return { ok: true, scopes: sc };
  }

  function overview() {
    ensureLoaded();
    sweep();
    const t = now();
    const pendingList = [...pending.values()]
      .filter((r) => r.status === 'pending' || r.status === 'approved' || r.status === 'expired')
      .map((r) => ({
        id: r.id,
        deviceName: r.deviceName,
        platform: r.platform,
        ip: r.ip,
        createdAt: r.createdAt,
        expiresAt: r.expiresAt,
        status: r.status,
      }))
      .sort((a, b) => b.createdAt - a.createdAt);
    return {
      passwordSet: passwordSet(),
      passwordUpdatedAt: passwordUpdatedAt(),
      scopes: ALL_SCOPES.map((s) => ({ id: s, label: SCOPE_INFO[s] })),
      pending: pendingList,
      devices: listDevices(),
      serverTime: t,
    };
  }

  return {
    ensureLoaded,
    sweep,
    normalizeScopes,
    setPassword,
    clearPassword,
    passwordSet,
    passwordUpdatedAt,
    verifyPassword,
    attemptPassword,
    createRequest,
    pollRequest,
    approveRequest,
    denyRequest,
    authenticate,
    listDevices,
    revokeDevice,
    setDeviceScopes,
    overview,
  };
}
