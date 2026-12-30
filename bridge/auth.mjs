/*
 * Device access for the PocketHarness gateway:
 *   - a remote-control password set on the PC (scrypt hash, never stored in plain text)
 *   - pending requests from remote devices that the PC user approves or denies
 *   - device tokens bound to a set of permission scopes
 *   - "remember this device" (persisted) vs. session-only devices (in memory)
 *
 * The master key (config.json on the PC) is never a login by itself: it is only
 * the root secret for remembered devices. Each remembered device gets its own
 * key derived from it: HMAC-SHA256(master, DEVICE_KEY_CONTEXT + deviceId), so
 * the key is different for every device and nothing secret (not even a hash of
 * the key) has to be stored in access.json. Rotating the master key therefore
 * invalidates every remembered device.
 *
 * State lives in ~/.pocketharness/access.json (devices + password hash).
 * Pending requests and session-only devices live in memory only.
 */

import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { PAIR_CODE_ALPHABET, formatPairCode } from './qr.mjs';

export const ALL_SCOPES = Object.freeze(['view', 'send', 'models', 'admin', 'userFiles', 'hostFiles', 'host']);
export const SCOPE_INFO = Object.freeze({
  view: 'View projects, sessions and transcripts',
  send: 'Send tasks, stop the agent and answer approvals',
  models: 'Change the model and reasoning level',
  admin: 'Administer devices, change shell-command policy and run debug actions',
  userFiles: 'Upload files from the phone and attach them from user storage',
  hostFiles: 'Browse and attach files from the PC (host storage)',
  host: 'Act as a host: let the PC agent control this phone (screen, taps, input, shell)',
});

export const REQUEST_TTL_MS = 5 * 60 * 1000;
export const SESSION_DEVICE_TTL_MS = 24 * 60 * 60 * 1000;
export const PAIR_CODE_TTL_MS = 5 * 60 * 1000;
const FAIL_WINDOW_MS = 10 * 60 * 1000;
const MAX_FAILS = 8;
const BLOCK_MS = 5 * 60 * 1000;
// Silent device-key logins (/api/auth/login): plenty for the app (it retries
// once per 2 s while the auto-reconnect setting is on), hostile to floods.
const LOGIN_WINDOW_MS = 5 * 60 * 1000;
const MAX_LOGIN_FAILS = 120;
const MAX_PAIR_FAILS = 10;
const MIN_PASSWORD_LEN = 6;
const MAX_PASSWORD_LEN = 200;
const LAST_SEEN_SAVE_INTERVAL_MS = 60 * 1000;
export const DEVICE_KEY_CONTEXT = 'pocketharness-device-key-v1:';

function deviceKeyFor(masterToken, deviceId) {
  return 'phd_' + crypto.createHmac('sha256', String(masterToken)).update(DEVICE_KEY_CONTEXT + String(deviceId)).digest('hex');
}

function cleanClientId(v) {
  const s = String(v == null ? '' : v).trim().toLowerCase();
  return /^[a-f0-9]{16,64}$/.test(s) ? s : '';
}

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
  if (!d || typeof d !== 'object' || typeof d.id !== 'string' || !Array.isArray(d.scopes)) return false;
  if (d.keyVersion === 2) return true; // remembered device: key derived from the master key
  return typeof d.tokenHash === 'string'; // session device or device remembered by an older version
}

export function createAuth({ file, getMasterToken, log = () => {}, now = () => Date.now() }) {
  const data = { version: 1, password: null, devices: [] };
  const pending = new Map(); // requestId -> request record
  const sessionDevices = []; // remembered=false devices, in memory only
  const kicks = new Map(); // deviceId -> untilMs: a temporary hold after "Stop" in the overlay
  const fails = new Map(); // ip -> { times: [ms], blockedUntil: ms } (remote-control password)
  const pairFails = new Map(); // ip -> { times: [ms], blockedUntil: ms } (pairing codes)
  const loginFails = new Map(); // ip -> { times: [ms], blockedUntil: ms } (silent device-key login)
  let pairCode = null; // { code, createdAt, expiresAt } - one active one-time pairing code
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

  // True while the device is on hold ("Stop" in the harness overlay): its
  // key and its silent login are refused, but its record is still there.
  function kickActive(id) {
    const until = kicks.get(id);
    if (until === undefined) return false;
    if (now() >= until) { kicks.delete(id); return false; }
    return true;
  }

  function sweep() {
    const t = now();
    for (const [id, until] of kicks) {
      if (t >= until) kicks.delete(id);
    }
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
      // Scopes are camelCase (userFiles, hostFiles): match case-insensitively, store the canonical id.
      const s = String(raw || '').trim().toLowerCase();
      const id = ALL_SCOPES.find((x) => x.toLowerCase() === s);
      if (id && !out.includes(id)) out.push(id);
    }
    // Keep the canonical order (view, send, models, admin, userFiles, hostFiles).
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

  // ---- one-time pairing codes (shown as a QR code on the PC) -----------------

  function pairCodeStatus() {
    if (pairCode && now() > pairCode.expiresAt) pairCode = null;
    if (!pairCode) return null;
    return { code: formatPairCode(pairCode.code), expiresAt: pairCode.expiresAt, createdAt: pairCode.createdAt };
  }

  // Creates a fresh one-time code (the previous one stops working right away).
  function createPairCode(ttlMs = PAIR_CODE_TTL_MS) {
    let code = '';
    for (let i = 0; i < 8; i++) code += PAIR_CODE_ALPHABET[crypto.randomInt(PAIR_CODE_ALPHABET.length)];
    const t = now();
    pairCode = { code, createdAt: t, expiresAt: t + Math.max(30 * 1000, Number(ttlMs) || PAIR_CODE_TTL_MS) };
    return pairCodeStatus();
  }

  function clearPairCode() {
    pairCode = null;
  }

  // Checks a pairing code typed or scanned on the phone. A valid code is
  // consumed on the spot (single use); wrong guesses are limited per IP.
  function usePairCode(ip, rawCode) {
    const t = now();
    const key = String(ip || 'unknown');
    const st = pairFails.get(key);
    if (st && st.blockedUntil > t) {
      return { ok: false, reason: 'too_many_attempts', retryAfter: Math.ceil((st.blockedUntil - t) / 1000) };
    }
    const status = pairCodeStatus();
    const given = String(rawCode == null ? '' : rawCode).toUpperCase().replace(/[^A-Z0-9]/g, '');
    const want = status ? status.code.replace('-', '') : '';
    if (!status || given.length !== want.length || !tokenEquals(given, want)) {
      let rec = pairFails.get(key);
      if (!rec) { rec = { times: [], blockedUntil: 0 }; pairFails.set(key, rec); }
      rec.times = rec.times.filter((x) => t - x < FAIL_WINDOW_MS);
      rec.times.push(t);
      if (rec.times.length >= MAX_PAIR_FAILS) {
        rec.blockedUntil = t + BLOCK_MS;
        emit(`[auth] too many wrong pairing codes from ${key}, blocked for ${Math.round(BLOCK_MS / 1000)}s`);
      }
      return { ok: false, reason: 'bad_pair_code' };
    }
    pairCode = null; // single use
    pairFails.delete(key);
    return { ok: true };
  }

  // ---- silent login limiter -------------------------------------------------

  function loginAllowed(ip) {
    const t = now();
    const st = loginFails.get(String(ip || 'unknown'));
    if (st && st.blockedUntil > t) return { ok: false, retryAfter: Math.ceil((st.blockedUntil - t) / 1000) };
    return { ok: true };
  }

  function noteLoginFailure(ip) {
    const t = now();
    const key = String(ip || 'unknown');
    let st = loginFails.get(key);
    if (!st) { st = { times: [], blockedUntil: 0 }; loginFails.set(key, st); }
    st.times = st.times.filter((x) => t - x < LOGIN_WINDOW_MS);
    st.times.push(t);
    if (st.times.length >= MAX_LOGIN_FAILS) {
      st.blockedUntil = t + BLOCK_MS;
      emit(`[auth] too many silent login attempts from ${key}, blocked for ${Math.round(BLOCK_MS / 1000)}s`);
      return true;
    }
    return false;
  }

  function noteLoginSuccess(ip) {
    loginFails.delete(String(ip || 'unknown'));
  }

  // ---- pending requests ---------------------------------------------------

  function createRequest({ deviceName, platform, ip, clientId, want }) {
    const t = now();
    const wantRole = want === 'host' ? 'host' : null;
    const id = crypto.randomBytes(12).toString('hex');
    const pollToken = crypto.randomBytes(24).toString('hex');
    const rec = {
      id,
      deviceName: cleanLabel(deviceName, 64, 'Remote device'),
      platform: cleanLabel(platform, 24, 'unknown'),
      ip: cleanLabel(ip, 48, ''),
      clientId: cleanClientId(clientId),
      pollTokenHash: sha256Hex(pollToken),
      createdAt: t,
      expiresAt: t + REQUEST_TTL_MS,
      status: 'pending',
      token: null,
      scopes: null,
      deviceId: null,
      remembered: false,
      want: wantRole,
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
    const remembered = !!remember;
    const device = {
      id: `dev_${crypto.randomBytes(6).toString('hex')}`,
      name: rec.deviceName,
      platform: rec.platform,
      scopes: sc,
      remembered,
      clientId: rec.clientId || null,
      createdAt: t,
      lastSeenAt: null,
      createdIp: rec.ip || '',
      lastSeenIp: rec.ip || '',
      expiresAt: remembered ? null : t + SESSION_DEVICE_TTL_MS,
    };
    let token;
    let replacedId = null;
    if (remembered) {
      const master = getMasterToken();
      if (!master) return { ok: false, error: 'master_unavailable' };
      token = deviceKeyFor(master, device.id);
      device.keyVersion = 2;
      // One remembered record per phone: replacing a stale record also replaces its key.
      if (device.clientId) {
        const old = data.devices.find((d) => d.clientId === device.clientId);
        if (old) {
          replacedId = old.id;
          data.devices = data.devices.filter((d) => d !== old);
        }
      }
      data.devices.push(device);
      persist();
    } else {
      token = `phd_${crypto.randomBytes(30).toString('hex')}`;
      device.tokenHash = sha256Hex(token);
      sessionDevices.push(device);
    }
    rec.status = 'approved';
    rec.token = token;
    rec.scopes = sc;
    rec.deviceId = device.id;
    rec.remembered = device.remembered;
    emit(`[auth] approved "${device.name}" — scopes: ${sc.join(', ')}; ${device.remembered ? 'remembered (own key derived from the master key)' : 'session only'}`);
    return {
      ok: true,
      deviceId: device.id,
      scopes: sc,
      remembered: device.remembered,
      deviceName: device.name,
      ...(replacedId ? { replacedId } : {}),
    };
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

  // Bearer authentication for API requests: device tokens only. The master key
  // itself is NOT accepted here — it never leaves the PC and only derives the
  // keys of remembered devices.
  function authenticate(tokenStr, ip = '') {
    if (typeof tokenStr !== 'string' || !tokenStr) return null;
    ensureLoaded();
    sweep();
    const master = getMasterToken();
    const t = now();
    const all = [...data.devices, ...sessionDevices];
    let found = null;
    for (const d of all) {
      if (d.keyVersion === 2) {
        if (master && tokenEquals(tokenStr, deviceKeyFor(master, d.id))) { found = d; break; }
      } else if (typeof d.tokenHash === 'string' && hexEquals(d.tokenHash, sha256Hex(tokenStr))) {
        found = d;
        break;
      }
    }
    if (!found) return null;
    if (kickActive(found.id)) return null; // disconnected from the PC: the stream/API stops at once
    if (found.expiresAt && t > found.expiresAt) return null;
    found.lastSeenAt = t;
    const ipClean = typeof ip === 'string' ? ip.slice(0, 48) : '';
    if (ipClean && found.lastSeenIp !== ipClean) {
      found.lastSeenIp = ipClean;
      if (found.remembered) {
        lastSeenSavedAt = t;
        try { persist(); } catch (e) { emit(`[auth] could not save lastSeenIp: ${e.message}`); }
      }
    }
    if (found.remembered && t - lastSeenSavedAt > LAST_SEEN_SAVE_INTERVAL_MS) {
      lastSeenSavedAt = t;
      try { persist(); } catch (e) { emit(`[auth] could not save lastSeen: ${e.message}`); }
    }
    return {
      kind: 'device',
      isMaster: false,
      id: found.id,
      name: found.name,
      platform: found.platform,
      scopes: [...found.scopes],
      remembered: !!found.remembered,
      expiresAt: found.expiresAt || null,
    };
  }

  // Silent sign-in tried by the app before it asks for the password:
  // the phone presents its client id and the device key it was given when the
  // PC remembered it. A remembered device (or a live session device) is let in
  // without a password; anything else gets status "password_required".
  // The answer never reveals whether a device exists.
  function login({ clientId, token } = {}, ip = '') {
    ensureLoaded();
    sweep();
    const cid = cleanClientId(clientId);
    if (typeof token !== 'string' || !token) return { ok: true, status: 'password_required' };
    const t = now();
    const master = getMasterToken();
    let match = null;
    let legacy = false;
    for (const d of data.devices) {
      if (d.keyVersion === 2) {
        if (master && tokenEquals(token, deviceKeyFor(master, d.id))) { match = d; break; }
      } else if (typeof d.tokenHash === 'string' && hexEquals(d.tokenHash, sha256Hex(token))) {
        match = d;
        legacy = true;
        break;
      }
    }
    if (!match) {
      for (const d of sessionDevices) {
        if (typeof d.tokenHash === 'string' && hexEquals(d.tokenHash, sha256Hex(token))) { match = d; break; }
      }
    }
    if (!match) return { ok: true, status: 'password_required' };
    if (kickActive(match.id)) return { ok: true, status: 'password_required' };
    if (match.expiresAt && t > match.expiresAt) return { ok: true, status: 'password_required' };
    // A device bound to a phone's client id is only let in for that phone.
    if (match.clientId && match.clientId !== cid) return { ok: true, status: 'password_required' };
    let outToken = token;
    let changed = false;
    if (!match.clientId && cid) {
      match.clientId = cid;
      changed = true;
    }
    if (match.remembered && legacy && master) {
      // Device remembered by an older version (random token): switch it to a
      // key derived from the master key and hand the new key to the phone.
      match.keyVersion = 2;
      delete match.tokenHash;
      outToken = deviceKeyFor(master, match.id);
      changed = true;
      emit(`[auth] device ${match.id} ("${match.name}") switched to a key derived from the master key`);
    }
    match.lastSeenAt = t;
    const ipClean = typeof ip === 'string' ? ip.slice(0, 48) : '';
    if (ipClean && match.lastSeenIp !== ipClean) {
      match.lastSeenIp = ipClean;
      changed = true;
    }
    if (match.remembered && (changed || t - lastSeenSavedAt > LAST_SEEN_SAVE_INTERVAL_MS)) {
      lastSeenSavedAt = t;
      try { persist(); } catch (e) { emit(`[auth] could not save: ${e.message}`); }
    }
    return {
      ok: true,
      status: 'approved',
      token: outToken,
      scopes: [...match.scopes],
      deviceId: match.id,
      deviceName: match.name,
      remembered: !!match.remembered,
    };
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
      createdIp: d.createdIp || '',
      lastSeenIp: d.lastSeenIp || '',
      expiresAt: d.expiresAt || null,
    };
  }

  function listDevices() {
    ensureLoaded();
    sweep();
    return [...data.devices, ...sessionDevices].map(publicDevice).sort((a, b) => (b.createdAt || 0) - (a.createdAt || 0));
  }

  // Temporary hold used by the overlay's Stop button: the device is cut off
  // immediately (key + silent login refused) while its record stays in
  // access.json. revokeDevice() removes it for good, unkickDevice() lets it in
  // again, and the hold expires on its own after ttlMs (default 60 s).
  function kickDevice(id, ttlMs = 60 * 1000) {
    ensureLoaded();
    sweep();
    const d = [...data.devices, ...sessionDevices].find((x) => x.id === id);
    if (!d) return false;
    const ms = Number(ttlMs) > 0 ? Number(ttlMs) : 60 * 1000;
    kicks.set(id, now() + ms);
    return true;
  }

  function unkickDevice(id) {
    return kicks.delete(id);
  }

  function isKicked(id) {
    return kickActive(id);
  }

  function revokeDevice(id) {
    ensureLoaded();
    sweep();
    kicks.delete(id);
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
        want: r.want || null,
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
    login,
    listDevices,
    revokeDevice,
    kickDevice,
    unkickDevice,
    isKicked,
    setDeviceScopes,
    overview,
    createPairCode,
    pairCodeStatus,
    clearPairCode,
    usePairCode,
    loginAllowed,
    noteLoginFailure,
    noteLoginSuccess,
  };
}
