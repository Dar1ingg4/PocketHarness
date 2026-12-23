/*
 * Delayed sends for PocketHarness.
 *
 * The phone can schedule a prompt for later ("Send later"). The job lives on
 * the PC, not in the app: it survives closing the app and runs even when the
 * phone is offline. Every job is persisted in ~/.pocketharness/scheduled.json
 * and executed once its sendAt time is reached.
 */

import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';

export const MAX_SCHEDULE_AHEAD_MS = 30 * 24 * 60 * 60 * 1000;
const MAX_PENDING = 100;
const MAX_TEXT = 200000;
const MAX_ATTEMPTS = 3;
const RETRY_DELAY_MS = 60 * 1000;

function cleanId(v) {
  return typeof v === 'string' ? v.trim() : '';
}

export function createScheduler({ file, run, log = () => {}, now = () => Date.now(), tickMs = 1500 }) {
  let items = [];
  const busy = new Set();
  let timer = null;

  function load() {
    try {
      const j = JSON.parse(fs.readFileSync(file, 'utf8'));
      items = Array.isArray(j && j.items) ? j.items.filter((x) => x && typeof x.id === 'string') : [];
    } catch {
      items = [];
    }
  }

  function save() {
    try {
      fs.mkdirSync(path.dirname(file), { recursive: true });
      const tmp = `${file}.tmp`;
      fs.writeFileSync(tmp, JSON.stringify({ version: 1, items }, null, 2) + '\n', { mode: 0o600 });
      fs.renameSync(tmp, file);
    } catch (e) {
      log(`[scheduler] could not save ${file}: ${e.message}`);
    }
  }

  function add({ projectId, sessionId, text, attachments, sendAt, deviceId, deviceName } = {}) {
    const pid = cleanId(projectId);
    const sid = cleanId(sessionId);
    const body = typeof text === 'string' ? text : '';
    const att = Array.isArray(attachments) ? attachments.slice(0, 8) : [];
    const t = now();
    const at = Number(sendAt);
    if (!pid || !sid) return { ok: false, error: 'projectId_and_sessionId_required' };
    if (!body.trim() && att.length === 0) return { ok: false, error: 'text_required' };
    if (body.length > MAX_TEXT) return { ok: false, error: 'text_too_long' };
    if (!Number.isFinite(at)) return { ok: false, error: 'sendAt_required' };
    if (at < t - 5000) return { ok: false, error: 'sendAt_in_past' };
    if (at > t + MAX_SCHEDULE_AHEAD_MS) return { ok: false, error: 'sendAt_too_far' };
    if (items.length >= MAX_PENDING) return { ok: false, error: 'too_many_scheduled' };
    const item = {
      id: `sch_${crypto.randomBytes(9).toString('hex')}`,
      projectId: pid,
      sessionId: sid,
      text: body,
      attachments: att,
      sendAt: Math.round(at),
      createdAt: t,
      deviceId: cleanId(deviceId) || 'master',
      deviceName: typeof deviceName === 'string' ? deviceName : '',
      attempts: 0,
      lastError: '',
      retryAt: 0,
    };
    items.push(item);
    save();
    log(`[scheduler] scheduled ${item.id} for session ${sid} at ${new Date(item.sendAt).toISOString()}`);
    return { ok: true, id: item.id, sendAt: item.sendAt };
  }

  function list({ deviceId, projectId, sessionId } = {}) {
    const t = now();
    return items
      .filter((x) => {
        if (deviceId && deviceId !== 'master' && x.deviceId !== deviceId) return false;
        if (projectId && x.projectId !== projectId) return false;
        if (sessionId && x.sessionId !== sessionId) return false;
        return true;
      })
      .map((x) => ({
        id: x.id,
        projectId: x.projectId,
        sessionId: x.sessionId,
        text: x.text,
        attachments: (x.attachments || []).length,
        sendAt: x.sendAt,
        createdAt: x.createdAt,
        overdue: t >= x.sendAt,
        lastError: x.lastError || '',
      }))
      .sort((a, b) => a.sendAt - b.sendAt);
  }

  function cancel(id, deviceId) {
    const key = cleanId(id);
    const idx = items.findIndex((x) => x.id === key);
    if (idx < 0) return { ok: false, error: 'not_found' };
    if (deviceId && deviceId !== 'master' && items[idx].deviceId !== deviceId) return { ok: false, error: 'not_found' };
    items.splice(idx, 1);
    save();
    return { ok: true, removed: true };
  }

  async function tick() {
    if (typeof run !== 'function') return;
    const t = now();
    const due = items.filter((x) => !busy.has(x.id) && x.sendAt <= t && (!x.retryAt || x.retryAt <= t));
    for (const item of due) {
      if (busy.has(item.id)) continue;
      busy.add(item.id);
      let res;
      try {
        res = await run({
          projectId: item.projectId,
          sessionId: item.sessionId,
          text: item.text,
          attachments: item.attachments || [],
        });
      } catch (e) {
        res = { ok: false, error: e && e.message ? e.message : String(e) };
      } finally {
        busy.delete(item.id);
      }
      const cur = items.find((x) => x.id === item.id);
      if (!cur) continue; // cancelled while running
      if (res && res.ok) {
        items = items.filter((x) => x.id !== item.id);
        log(`[scheduler] sent ${item.id} to session ${item.sessionId}`);
      } else {
        cur.attempts = (cur.attempts || 0) + 1;
        cur.lastError = res && res.error ? String(res.error) : 'send_failed';
        if (cur.attempts >= MAX_ATTEMPTS) {
          items = items.filter((x) => x.id !== item.id);
          log(`[scheduler] dropped ${item.id} after ${cur.attempts} attempts: ${cur.lastError}`);
        } else {
          cur.retryAt = now() + RETRY_DELAY_MS;
          log(`[scheduler] ${item.id} failed (${cur.lastError}); retry ${cur.attempts + 1}/${MAX_ATTEMPTS} in ${RETRY_DELAY_MS / 1000}s`);
        }
      }
      save();
    }
  }

  function start() {
    if (timer) return;
    load();
    timer = setInterval(() => { tick().catch((e) => log(`[scheduler] tick: ${e.message}`)); }, Math.max(250, tickMs));
    if (timer.unref) timer.unref();
    // Run overdue jobs soon after a restart without blocking startup.
    const kick = setTimeout(() => { tick().catch(() => {}); }, 300);
    if (kick.unref) kick.unref();
  }

  function stop() {
    if (timer) clearInterval(timer);
    timer = null;
  }

  load();
  return { add, list, cancel, tick, start, stop, listAll: () => items.slice() };
}
