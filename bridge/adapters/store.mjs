/*
 * Tiny JSON file store shared by the lightweight adapters (OpenAI-compatible
 * HTTP, CLI). Sessions live on the PC in ~/.pocketharness/adapters/<id>.json.
 */

import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';

export function newId() {
  try {
    return crypto.randomUUID();
  } catch {
    return crypto.randomBytes(16).toString('hex');
  }
}

export class JsonStore {
  constructor(file, makeDefault) {
    this.file = file;
    this.makeDefault = makeDefault;
    this.data = null;
    this.mtimeMs = 0;
  }

  load() {
    if (this.data) return this.data;
    try {
      const st = fs.statSync(this.file);
      const parsed = JSON.parse(fs.readFileSync(this.file, 'utf8'));
      this.data = parsed && typeof parsed === 'object' ? parsed : this.makeDefault();
      this.mtimeMs = st.mtimeMs;
    } catch {
      this.data = this.makeDefault();
    }
    return this.data;
  }

  save() {
    if (!this.data) return;
    try {
      fs.mkdirSync(path.dirname(this.file), { recursive: true });
      const tmp = `${this.file}.${process.pid}.tmp`;
      fs.writeFileSync(tmp, JSON.stringify(this.data, null, 2) + '\n');
      fs.renameSync(tmp, this.file);
      try {
        this.mtimeMs = fs.statSync(this.file).mtimeMs;
      } catch {}
    } catch (e) {
      console.error(`[store] could not write ${this.file}: ${e.message}`);
    }
  }

  update(fn) {
    const d = this.load();
    const out = fn(d);
    this.save();
    return out;
  }
}

/** Small helper to build a SessionMeta-shaped object. */
export function sessionMeta(s, { status = 'idle', preview = '', childrenCount = 0, queuedCount = 0 } = {}) {
  return {
    id: s.id,
    title: s.title || 'New chat',
    explicitName: !!s.explicitName,
    updatedAt: s.updatedAt || s.createdAt || Date.now(),
    isTransient: false,
    isTemporary: false,
    parentSessionId: null,
    companionSessionAs: null,
    hasUnread: false,
    queuedCount: queuedCount || 0,
    status,
    childrenCount,
    model: s.model || null,
    modelDisplay: s.model || null,
    reasoning: s.reasoning || null,
    contextTokens: s.contextTokens ?? null,
    workingDirectory: s.cwd || null,
    preview,
    headType: null,
  };
}

/** Derives a short chat title from the first user message. */
export function titleFromText(text, max = 60) {
  const t = String(text || '').replace(/\s+/g, ' ').trim();
  if (!t) return 'New chat';
  return t.length > max ? `${t.slice(0, max - 1)}…` : t;
}

/** Returns the last `limit` blocks (oldest first) and a nextOlder cursor. */
export function sliceBlocks(blocks, { before = null, limit = 60 } = {}) {
  let end = blocks.length;
  if (before) {
    const i = blocks.findIndex((b) => b.id === before);
    if (i >= 0) end = i;
  }
  const start = Math.max(0, end - Math.max(1, limit));
  return {
    blocks: blocks.slice(start, end),
    nextOlder: start > 0 ? blocks[start].id : null,
    total: blocks.length,
  };
}
