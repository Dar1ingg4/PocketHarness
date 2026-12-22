/*
 * Security audit log for the PocketHarness gateway.
 *
 * Every security-relevant event (sign-ins, password checks, pairing codes,
 * approvals, revocations, scope changes, Stop/Revoke in the overlay, master
 * key rotation) is appended as one JSON line to ~/.pocketharness/audit.jsonl.
 * The in-memory ring (last MAX_MEMORY events) serves GET /api/admin/audit and
 * the "Security log" panel of the admin page. The file is capped: when it
 * grows past MAX_FILE_BYTES it is rewritten with the newest lines.
 *
 * Secrets (device keys, passwords, poll tokens, pairing codes) are never
 * written here — only what happened, from where and to which device.
 */

import fs from 'node:fs';
import path from 'node:path';

export const MAX_MEMORY = 200;
export const MAX_FILE_BYTES = 512 * 1024;
const KEEP_LINES = 1000;

function clean(v, max = 200) {
  const s = String(v == null ? '' : v).replace(/[\u0000-\u001f\u007f]/g, ' ').trim();
  return s.length > max ? s.slice(0, max - 1) + '…' : s;
}

export function createAuditLog({ file, maxMemory = MAX_MEMORY, maxFileBytes = MAX_FILE_BYTES, now = () => Date.now(), log = () => {} }) {
  const events = [];
  let fileLines = null; // cached line count of the file (to rotate without re-reading everything)

  function readFileLines() {
    try {
      const raw = fs.readFileSync(file, 'utf8');
      return raw ? raw.split('\n').filter(Boolean) : [];
    } catch {
      return [];
    }
  }

  function loadRecent() {
    const lines = readFileLines().slice(-maxMemory);
    events.length = 0;
    for (const line of lines) {
      try {
        const e = JSON.parse(line);
        if (e && typeof e === 'object') events.push(e);
      } catch { /* skip a torn line */ }
    }
    fileLines = lines.length;
  }

  function trimFile() {
    try {
      const st = fs.statSync(file);
      if (st.size <= maxFileBytes) return;
      const lines = readFileLines().slice(-KEEP_LINES);
      const tmp = `${file}.tmp`;
      fs.writeFileSync(tmp, lines.join('\n') + '\n', { mode: 0o600 });
      fs.renameSync(tmp, file);
      fileLines = lines.length;
    } catch (e) {
      try { log(`[audit] could not trim ${file}: ${e.message}`); } catch {}
    }
  }

  /** Appends one event: add('login.approved', { deviceId, name, ip }). */
  function add(type, data = {}) {
    const e = { t: now(), type: String(type), ...data };
    events.push(e);
    if (events.length > maxMemory) events.splice(0, events.length - maxMemory);
    try {
      fs.mkdirSync(path.dirname(file), { recursive: true });
      if (fileLines === null) {
        try { fileLines = readFileLines().length; } catch { fileLines = 0; }
      }
      fs.appendFileSync(file, JSON.stringify(e) + '\n', { mode: 0o600 });
      fileLines++;
      if (fileLines > KEEP_LINES + 200 || fileLines % 100 === 0) trimFile();
    } catch (err) {
      try { log(`[audit] could not write ${file}: ${err.message}`); } catch {}
    }
    return e;
  }

  /** Newest first. */
  function list(limit = 50) {
    const n = Math.max(1, Math.min(Number(limit) || 50, maxMemory));
    return events.slice(-n).reverse();
  }

  return { add, list, loadRecent, file };
}

/** One-line human text for a CLI listing / logs. */
export function formatAuditEvent(e) {
  const when = new Date(e.t || 0).toISOString().replace('T', ' ').slice(0, 19);
  const skip = new Set(['t', 'type']);
  const extra = Object.keys(e)
    .filter((k) => !skip.has(k) && e[k] !== undefined && e[k] !== null && e[k] !== '')
    .map((k) => `${k}=${clean(typeof e[k] === 'object' ? JSON.stringify(e[k]) : e[k], 120)}`)
    .join(' ');
  return `${when}  ${String(e.type).padEnd(22)} ${extra}`;
}
