/*
 * Upload store for phone attachments.
 *
 * Files picked on the phone are uploaded to the gateway and kept in
 * ~/.pocketharness/uploads (the "user storage" the phone can browse). They
 * are handed to the harness adapter when a prompt is sent (ids only travel
 * in the prompt JSON body) and expire after a week unless removed by hand.
 *
 * Stored as two files per upload: <id>.bin (raw bytes) and <id>.json (meta).
 */

import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';

export const MAX_UPLOAD_BYTES = 25 * 1024 * 1024;
const MAX_AGE_MS = 7 * 24 * 60 * 60 * 1000;
const ID_RE = /^[a-f0-9]{24}$/;

export function sanitizeFileName(raw) {
  let s = String(raw == null ? '' : raw);
  s = s.replace(/[\u0000-\u001f\u007f]/g, '');
  s = s.replace(/[\\/:*?"<>|]/g, '_');
  s = s.replace(/\s+/g, ' ').trim();
  while (s.startsWith('.')) s = s.slice(1);
  if (!s) s = 'file';
  if (s.length > 120) {
    const dot = s.lastIndexOf('.');
    const ext = dot > 0 && s.length - dot <= 16 ? s.slice(dot) : '';
    s = s.slice(0, 120 - ext.length) + ext;
  }
  return s;
}

export function sanitizeMime(raw) {
  const s = String(raw == null ? '' : raw).split(';')[0].trim().toLowerCase();
  return /^[a-z0-9.+-]+\/[a-z0-9.+-]+$/.test(s) ? s : 'application/octet-stream';
}

export function createUploadStore(dir) {
  try {
    fs.mkdirSync(dir, { recursive: true });
  } catch {}

  const metaPath = (id) => path.join(dir, `${id}.json`);
  const dataPath = (id) => path.join(dir, `${id}.bin`);

  /** Deletes uploads older than maxAgeMs. Returns the number of removed files. */
  function cleanup(maxAgeMs = MAX_AGE_MS) {
    let removed = 0;
    let names = [];
    try {
      names = fs.readdirSync(dir);
    } catch {
      return 0;
    }
    const now = Date.now();
    for (const name of names) {
      if (!/^[a-f0-9]{24}\.(bin|json)$/.test(name)) continue;
      const p = path.join(dir, name);
      try {
        const st = fs.statSync(p);
        if (now - st.mtimeMs > maxAgeMs) {
          fs.unlinkSync(p);
          removed++;
        }
      } catch {}
    }
    return removed;
  }

  function save(buffer, name, mime) {
    const id = crypto.randomBytes(12).toString('hex');
    const meta = {
      id,
      name: sanitizeFileName(name),
      size: buffer.length,
      mime: sanitizeMime(mime),
      createdAt: Date.now(),
    };
    fs.writeFileSync(dataPath(id), buffer);
    fs.writeFileSync(metaPath(id), JSON.stringify(meta));
    return meta;
  }

  function get(id) {
    if (typeof id !== 'string' || !ID_RE.test(id)) return null;
    let meta;
    try {
      meta = JSON.parse(fs.readFileSync(metaPath(id), 'utf8'));
    } catch {
      return null;
    }
    const file = dataPath(id);
    try {
      const st = fs.statSync(file);
      if (!st.isFile()) return null;
      return { ...meta, path: file, size: st.size };
    } catch {
      return null;
    }
  }

  /** Metadata of every stored file, newest first (for the user-storage list). */
  function list() {
    let names = [];
    try {
      names = fs.readdirSync(dir);
    } catch {
      return [];
    }
    const out = [];
    for (const name of names) {
      if (!/^[a-f0-9]{24}\.json$/.test(name)) continue;
      const up = get(name.slice(0, 24));
      if (!up) continue;
      out.push({ id: up.id, name: up.name, size: up.size, mime: up.mime, createdAt: up.createdAt || 0 });
    }
    out.sort((a, b) => b.createdAt - a.createdAt);
    return out;
  }

  function remove(id) {
    if (typeof id !== 'string' || !ID_RE.test(id)) return false;
    let ok = false;
    for (const p of [dataPath(id), metaPath(id)]) {
      try {
        fs.unlinkSync(p);
        ok = true;
      } catch {}
    }
    return ok;
  }

  return { dir, save, get, list, remove, cleanup, maxBytes: MAX_UPLOAD_BYTES };
}
