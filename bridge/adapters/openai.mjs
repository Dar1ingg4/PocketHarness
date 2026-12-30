/*
 * OpenAI-compatible HTTP adapter for PocketHarness (easy harness #1).
 *
 * Talks to any `/v1/chat/completions` + `/v1/models` server: LM Studio Server
 * (local server on http://127.0.0.1:1234/v1), Ollama (/v1), llama.cpp server,
 * vLLM, OpenAI and friends. It is a plain chat harness: no tools/approvals,
 * no projects — chats are stored locally by the gateway in
 * ~/.pocketharness/adapters/openai.json and shown in the app under "Chats".
 *
 * Extras: --openai-extra-body JSON is merged into every chat request (e.g.
 * {"chat_template_kwargs":{"enable_thinking":false}} for LM Studio/llama.cpp),
 * and --openai-reasoning-levels low,medium,high enables the reasoning picker
 * (sent as `reasoning_effort`).
 *
 * Attachments: files uploaded from the phone or picked on the PC are sent the
 * way a chat API understands them — images as `image_url` data URLs (vision
 * models), small text files inline, other files as a name/mime note. The chat
 * keeps attachment chips and image previews (served by the gateway).
 *
 * Queue: a message sent while a reply is still streaming waits in the chat's
 * queue and runs right after the current turn (edit / reorder / remove /
 * send now from the app, same as the CLI harnesses).
 *
 * Capabilities: view, send, interrupt, models, (reasoning), newChat, open,
 * files, queue, attachments.
 */

import crypto from 'node:crypto';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { adapterError } from './errors.mjs';
import { JsonStore, newId, sessionMeta, titleFromText, sliceBlocks } from './store.mjs';
import { sniffImageMime } from './agentcli.mjs';

const PROJECT_ID = 'no-project';
const PROJECT_NAME = 'No Project';
const MAX_ATTACHMENTS = 8;
const MAX_ATTACHMENT_BYTES = 30 * 1024 * 1024;
const MAX_INLINE_TEXT_BYTES = 200 * 1024;
const MEDIA_KEY_RE = /^[a-f0-9]{16,64}$/;
const TEXT_MIME_RE = /^(text\/|application\/(json|xml|javascript|x-sh|yaml|x-yaml|toml|sql|csv|graphql)|image\/svg\+xml)/i;

export function createOpenAiAdapter({
  baseUrl, apiKey = '', dataDir, extraBody = null, reasoningLevels = [], defaultReasoning = '',
  uploads = null, readHostFile = null, log = () => {},
} = {}) {
  const base = String(baseUrl || '').replace(/\/+$/, '');
  const extra = extraBody && typeof extraBody === 'object' && !Array.isArray(extraBody) ? extraBody : null;
  const levels = Array.isArray(reasoningLevels) ? reasoningLevels.filter((x) => typeof x === 'string' && x) : [];
  const mediaDir = path.join(dataDir || path.join(os.tmpdir(), 'pocketharness-adapters'), 'openai-media');
  const store = new JsonStore(`${dataDir}/openai.json`, () => ({ version: 2, sessions: {}, settings: { model: '' } }));
  const busy = new Map(); // sid -> turn entry {ctrl, interrupted, sendNowNext}
  let lastActiveSid = '';
  let modelCache = { at: 0, ids: [] };
  let closed = false;

  function headers() {
    const h = { 'Content-Type': 'application/json', Accept: 'application/json' };
    if (apiKey) h.Authorization = `Bearer ${apiKey}`;
    return h;
  }

  function getSession(sid) {
    const d = store.load();
    const s = d.sessions[sid];
    if (!s) throw adapterError(404, 'not_found', 'Session not found');
    return s;
  }

  function metaOf(s) {
    const last = s.blocks && s.blocks.length ? s.blocks[s.blocks.length - 1] : null;
    let preview = '';
    if (last) {
      if (last.kind === 'user') preview = titleFromText(last.text, 80);
      else if (last.kind === 'assistant') preview = titleFromText((last.segments || []).map((x) => x.text || '').join(' '), 80);
      else if (last.kind === 'error') preview = titleFromText(last.message, 80);
    }
    return sessionMeta(s, { status: busy.has(s.id) ? 'working' : 'idle', preview });
  }

  // ---- Attachments -------------------------------------------------------------

  function resolveAttachments(list) {
    if (!list.length) return { files: [], used: [] };
    if (list.length > MAX_ATTACHMENTS) return { error: 'too_many_attachments' };
    const files = [];
    const used = [];
    let total = 0;
    for (const a of list) {
      const hostPath = a && typeof a === 'object' && typeof a.hostPath === 'string' ? a.hostPath : '';
      let name = 'file';
      let mime = 'application/octet-stream';
      let buf = null;
      if (hostPath) {
        if (!readHostFile) return { error: 'host_file_not_found', path: hostPath };
        let hf;
        try { hf = readHostFile(hostPath); } catch { hf = null; }
        if (!hf || !hf.ok) return { error: (hf && hf.error) || 'host_file_not_found', path: hostPath };
        name = hf.name || path.basename(hostPath);
        mime = hf.mime || mime;
        buf = hf.buffer;
      } else {
        const upId = typeof a === 'string' ? a : (a && typeof a.id === 'string' ? a.id : '');
        const up = uploads && upId ? uploads.get(upId) : null;
        if (!up) return { error: 'attachment_not_found', id: upId };
        try { buf = fs.readFileSync(up.path); } catch { return { error: 'attachment_missing', id: upId }; }
        name = up.name || 'file';
        mime = up.mime || mime;
        used.push(upId);
      }
      if (!Buffer.isBuffer(buf)) buf = Buffer.from(String(buf ?? ''), 'utf8');
      total += buf.length;
      if (total > MAX_ATTACHMENT_BYTES) return { error: 'attachments_too_large' };
      const sniffed = sniffImageMime(buf);
      if (sniffed) mime = sniffed;
      files.push({ name, mime, size: buf.length, buf });
    }
    return { files, used };
  }

  // Keeps the bytes the model will need in the media folder and returns the
  // small refs stored in the chat block (images are previewed in the app).
  function storeAttachments(files) {
    const out = [];
    for (const f of files) {
      const image = !!sniffImageMime(f.buf);
      const text = !image && TEXT_MIME_RE.test(f.mime || '') && f.size <= MAX_INLINE_TEXT_BYTES;
      let key = null;
      if (image || text) {
        try {
          fs.mkdirSync(mediaDir, { recursive: true });
          key = crypto.randomBytes(16).toString('hex');
          fs.writeFileSync(path.join(mediaDir, key), f.buf);
        } catch (e) {
          log(`[openai] could not store attachment: ${e.message}`);
          key = null;
        }
      }
      out.push({ kind: image ? 'image' : (text ? 'text' : 'file'), name: f.name, mime: f.mime, size: f.size, key });
    }
    return out;
  }

  function readMedia(key) {
    if (typeof key !== 'string' || !MEDIA_KEY_RE.test(key)) return null;
    try { return fs.readFileSync(path.join(mediaDir, key)); } catch { return null; }
  }

  function userMessageContent(b) {
    const parts = [];
    const text = b.text || '';
    if (text) parts.push({ type: 'text', text });
    let hasImage = false;
    for (const f of Array.isArray(b.files) ? b.files : []) {
      if (!f || typeof f !== 'object') continue;
      if (f.kind === 'image') {
        const buf = readMedia(f.key);
        if (buf) {
          parts.push({ type: 'image_url', image_url: { url: `data:${f.mime || 'image/png'};base64,${buf.toString('base64')}` } });
          hasImage = true;
          continue;
        }
      }
      if (f.kind === 'text') {
        const buf = readMedia(f.key);
        if (buf) {
          parts.push({ type: 'text', text: `\n\n--- Attached file: ${f.name} (${f.mime}) ---\n${buf.toString('utf8')}` });
          continue;
        }
      }
      parts.push({ type: 'text', text: `\n\n[Attached file: ${f.name} (${f.mime || 'file'}, ${f.size || 0} bytes) — the content is not sent to a plain chat API]` });
    }
    if (!parts.length) return '';
    if (!hasImage) return parts.map((p) => p.text).join('');
    return parts;
  }

  function decorateBlocks(blocks) {
    return (blocks || []).map((b) => {
      if (!b || typeof b !== 'object') return b;
      const imgs = Array.isArray(b.images) ? b.images : null;
      if (!imgs || !imgs.some((im) => im && im.storeKey && !im.url)) return b;
      return { ...b, images: imgs.map((im) => (im && im.storeKey && !im.url ? { ...im, url: `/api/projects/${PROJECT_ID}/files/${im.storeKey}` } : im)) };
    });
  }

  // ---- Chat completion + queue -------------------------------------------------

  async function listModels() {
    if (Date.now() - modelCache.at < 15000 && modelCache.ids.length) return modelCache.ids;
    let res;
    try {
      res = await fetch(`${base}/models`, { headers: headers(), signal: AbortSignal.timeout(8000) });
    } catch (e) {
      throw adapterError(502, 'harness_unavailable', `OpenAI-compatible server is not reachable (${e.message || e})`);
    }
    if (!res.ok) throw adapterError(502, 'harness_unavailable', `Model list failed: HTTP ${res.status}`);
    let j = null;
    try { j = await res.json(); } catch {}
    const arr = (j && (j.data || j.models)) || [];
    const ids = arr.map((m) => (m && (m.id || m.name || m.model)) || '').filter(Boolean);
    modelCache = { at: Date.now(), ids };
    return ids;
  }

  function queueList(s) {
    return Array.isArray(s.queue) ? s.queue : [];
  }

  function queueItems(s) {
    return queueList(s).map((q) => ({
      id: q.id,
      type: 'userMessage',
      text: q.text || '',
      createdAt: q.createdAt || 0,
      isSteering: !!q.isSteering,
      attachments: Array.isArray(q.files) ? q.files.length : 0,
    }));
  }

  function pumpQueue(sid) {
    if (closed) return;
    const s = store.load().sessions[sid];
    if (!s) return;
    const q = queueList(s);
    if (!q.length) return;
    const item = q[0];
    store.update((d) => {
      const ss = d.sessions[sid];
      if (ss) ss.queue = queueList(ss).filter((x) => x.id !== item.id);
    });
    startTurn(sid, item);
  }

  function startTurn(sid, item) {
    const s0 = store.load().sessions[sid];
    if (!s0) return null;
    const files = Array.isArray(item.files) ? item.files : [];
    const chips = files.map((f) => ({ kind: 'attachment', name: f.name, size: f.size || 0 }));
    const images = files.filter((f) => f.kind === 'image' && f.key).map((f) => ({ storeKey: f.key, url: null, name: f.name, mime: f.mime }));
    const firstUser = !(s0.blocks || []).some((b) => b.kind === 'user');
    store.update((d) => {
      const ss = d.sessions[sid];
      if (!ss) return;
      ss.blocks.push({ kind: 'user', id: newId(), text: item.text || '', chips, images, files, at: Date.now() });
      ss.updatedAt = Date.now();
      if (firstUser) {
        const titleText = item.text && item.text.trim() ? item.text : (chips[0] ? `[file] ${chips[0].name}` : 'New chat');
        ss.title = titleFromText(titleText);
        ss.explicitName = false;
      }
    });
    const entry = { ctrl: new AbortController(), interrupted: false, sendNowNext: null };
    busy.set(sid, entry);
    lastActiveSid = sid;
    void runCompletion(sid, entry);
    return entry;
  }

  async function runCompletion(sid, entry) {
    const ctrl = entry.ctrl;
    const d = store.load();
    const s = d.sessions[sid];
    if (!s) {
      if (busy.get(sid) === entry) busy.delete(sid);
      return;
    }
    const model = s.model || d.settings.model || '';
    const messages = [];
    for (const b of s.blocks) {
      if (b.kind === 'user') messages.push({ role: 'user', content: userMessageContent(b) });
      else if (b.kind === 'assistant') {
        const text = (b.segments || []).filter((x) => x.type === 'text').map((x) => x.text || '').join('\n');
        if (text) messages.push({ role: 'assistant', content: text });
      }
    }
    const payload = { messages, stream: false };
    if (model) payload.model = model;
    const effort = s.reasoning || defaultReasoning || '';
    if (effort) payload.reasoning_effort = effort;
    if (extra) for (const [k, v] of Object.entries(extra)) { if (!(k in payload)) payload[k] = v; }
    const guard = setTimeout(() => { try { ctrl.abort(); } catch {} }, 15 * 60 * 1000);
    try {
      const res = await fetch(`${base}/chat/completions`, {
        method: 'POST',
        headers: headers(),
        body: JSON.stringify(payload),
        signal: ctrl.signal,
      });
      if (!res.ok) {
        const text = await res.text().catch(() => '');
        let msg = text.slice(0, 400);
        try {
          const j = JSON.parse(text);
          msg = (j.error && (j.error.message || j.error)) || msg;
        } catch {}
        const code = res.status === 401 || res.status === 403 ? 'no_api_key' : 'harness_unavailable';
        throw Object.assign(new Error(`HTTP ${res.status}: ${msg || res.statusText}`), { code });
      }
      const j = await res.json();
      const msg = (j.choices && j.choices[0] && j.choices[0].message) || {};
      let text = '';
      if (typeof msg.content === 'string') text = msg.content;
      else if (Array.isArray(msg.content)) text = msg.content.map((p) => (p && typeof p.text === 'string' ? p.text : '')).join('');
      const reasoning = msg.reasoning_content || msg.reasoning || '';
      const segments = [];
      if (reasoning) segments.push({ type: 'reasoning', text: String(reasoning) });
      if (text) segments.push({ type: 'text', text: String(text) });
      if (msg.tool_calls && Array.isArray(msg.tool_calls)) {
        for (const tc of msg.tool_calls) {
          const fn = (tc && tc.function) || {};
          segments.push({
            type: 'text',
            text: `\n\n**Tool call requested by the model:** \`${fn.name || 'tool'}\`\n\n\`\`\`json\n${fn.arguments || '{}'}\n\`\`\``,
          });
        }
      }
      if (!segments.length) segments.push({ type: 'text', text: '(empty response)' });
      store.update((dd) => {
        const ss = dd.sessions[sid];
        if (!ss) return;
        ss.blocks.push({ kind: 'assistant', id: newId(), segments, model: model || null, at: Date.now() });
        ss.updatedAt = Date.now();
        if (j.usage && Number.isFinite(j.usage.total_tokens)) ss.contextTokens = j.usage.total_tokens;
      });
    } catch (e) {
      const aborted = ctrl.signal.aborted;
      store.update((dd) => {
        const ss = dd.sessions[sid];
        if (!ss || closed) return;
        if (aborted) {
          ss.blocks.push({ kind: 'interrupted', id: newId(), at: Date.now() });
        } else {
          ss.blocks.push({
            kind: 'error',
            id: newId(),
            message: `OpenAI-compatible server error: ${e.message || e}`,
            errorCode: e.code || 'harness_unavailable',
            at: Date.now(),
          });
        }
        ss.updatedAt = Date.now();
      });
    } finally {
      clearTimeout(guard);
    }
    if (busy.get(sid) === entry) busy.delete(sid);
    if (closed) return;
    if (entry.interrupted) {
      // Stop / send-now aborted the turn: send-now starts the picked item,
      // a plain Stop leaves the rest of the queue waiting for the user.
      if (entry.sendNowNext) startTurn(sid, entry.sendNowNext);
      return;
    }
    pumpQueue(sid);
  }

  function newSession() {
    const now = Date.now();
    const id = newId();
    const model = store.load().settings.model || '';
    store.update((d) => {
      d.sessions[id] = { id, title: 'New chat', createdAt: now, updatedAt: now, model, reasoning: null, blocks: [], queue: [] };
    });
    return id;
  }

  return {
    id: 'openai',
    name: 'OpenAI-compatible API',
    description: 'LM Studio Server, Ollama, llama.cpp, OpenAI — any /v1/chat/completions server. Vision images from attachments, queue while a reply is streaming. Chats are stored locally.',
    capabilities: ['view', 'send', 'interrupt', 'models', ...(levels.length ? ['reasoning'] : []), 'newChat', 'open', 'files', 'queue', 'attachments'],
    offlineHint: 'is the OpenAI-compatible server running? (--openai-base)',
    dataInfo: `Server: ${base}`,

    async healthExtra() {
      let reachable = false;
      try {
        const r = await fetch(`${base}/models`, { headers: headers(), signal: AbortSignal.timeout(1500) });
        reachable = r.ok;
      } catch {}
      return { projects: 1, server: { baseUrl: base, reachable } };
    },

    async projects() {
      const sessions = Object.values(store.load().sessions);
      const last = sessions.reduce((m, s) => Math.max(m, s.updatedAt || 0), 0);
      return {
        projects: [{
          id: PROJECT_ID,
          name: PROJECT_NAME,
          projectType: 'regular',
          sessionCount: sessions.length,
          subSessionCount: 0,
          totalSessions: sessions.length,
          lastActivity: last || null,
        }],
      };
    },

    async sessions(pid) {
      if (pid !== PROJECT_ID) throw adapterError(404, 'not_found', 'Project not found');
      const sessions = Object.values(store.load().sessions)
        .sort((a, b) => (b.updatedAt || 0) - (a.updatedAt || 0))
        .map(metaOf);
      return {
        project: { id: PROJECT_ID, name: PROJECT_NAME, projectType: 'regular' },
        counts: { main: sessions.length, transient: 0 },
        sessions,
      };
    },

    async session(pid, sid) {
      if (pid !== PROJECT_ID) throw adapterError(404, 'not_found', 'Project not found');
      const s = getSession(sid);
      const last = s.blocks.length ? s.blocks[s.blocks.length - 1].id : null;
      return {
        project: { id: PROJECT_ID, name: PROJECT_NAME, projectType: 'regular' },
        session: metaOf(s),
        headEntryId: last,
        totalEntries: s.blocks.length,
      };
    },

    async blocks(pid, sid, { head = null, before = null, limit = 60 } = {}) {
      if (pid !== PROJECT_ID) throw adapterError(404, 'not_found', 'Project not found');
      const s = getSession(sid);
      const last = s.blocks.length ? s.blocks[s.blocks.length - 1].id : null;
      if (head && head === last && !before) {
        return { unchanged: true, headEntryId: last, session: metaOf(s) };
      }
      const page = sliceBlocks(s.blocks, { before, limit });
      return {
        project: { id: PROJECT_ID, name: PROJECT_NAME, projectType: 'regular' },
        session: metaOf(s),
        headEntryId: last,
        totalEntries: page.total,
        blocks: decorateBlocks(page.blocks),
        nextOlder: page.nextOlder,
        generatedAt: Date.now(),
      };
    },

    async queue(pid, sid) {
      if (pid !== PROJECT_ID) throw adapterError(404, 'not_found', 'Project not found');
      const s = getSession(sid);
      return { ok: true, projectId: pid, sessionId: sid, items: queueItems(s) };
    },

    file(pid, key) {
      if (pid !== PROJECT_ID) throw adapterError(404, 'not_found', 'Project not found');
      if (typeof key !== 'string' || !MEDIA_KEY_RE.test(key)) throw adapterError(400, 'bad_request', 'Invalid file key');
      const p = path.join(mediaDir, key);
      let size;
      try { size = fs.statSync(p).size; } catch { throw adapterError(404, 'not_found', 'File not found'); }
      let mime = 'application/octet-stream';
      try { mime = sniffImageMime(fs.readFileSync(p)) || 'application/octet-stream'; } catch {}
      return { path: p, size, mime };
    },

    async controlStatus() {
      const d = store.load();
      const model = (lastActiveSid && d.sessions[lastActiveSid] && d.sessions[lastActiveSid].model) || d.settings.model || '';
      return {
        ok: true,
        available: true,
        connected: true,
        target: null,
        harness: 'openai',
        ui: {
          active: !!lastActiveSid || Object.keys(d.sessions).length === 0,
          composer: {
            sessionId: lastActiveSid,
            primaryLabel: lastActiveSid && busy.has(lastActiveSid) ? 'Interrupt' : 'Send',
            editorText: '',
            model,
            reasoning: (lastActiveSid && d.sessions[lastActiveSid] && d.sessions[lastActiveSid].reasoning) || defaultReasoning || '',
          },
          pending: null,
          tabs: [],
        },
      };
    },

    async controlModels({ pid = '', sid = '' } = {}) {
      let ids;
      try {
        ids = await listModels();
      } catch (e) {
        return { ok: false, error: e.code || 'harness_unavailable' };
      }
      const d = store.load();
      const current = (sid && d.sessions[sid] && d.sessions[sid].model) || d.settings.model || '';
      const rCur = (sid && d.sessions[sid] && d.sessions[sid].reasoning) || defaultReasoning || '';
      return {
        ok: true,
        models: ids.map((id) => ({ name: id, selected: id === current })),
        reasoning: { current: rCur, levels: [...levels] },
        composer: { sessionId: sid || lastActiveSid, primaryLabel: '', editorText: '', model: current, reasoning: rCur },
      };
    },

    async controlAction(action, body = {}) {
      const sid = typeof body.sessionId === 'string' ? body.sessionId : '';
      if (action === 'open') {
        if (sid) { getSession(sid); lastActiveSid = sid; }
        return { ok: true };
      }
      if (action === 'new_chat') {
        const id = newSession();
        lastActiveSid = id;
        return { ok: true, sessionId: id };
      }
      if (action === 'model') {
        const name = typeof body.name === 'string' ? body.name : '';
        if (!name) return { ok: false, error: 'name_required' };
        store.update((d) => {
          d.settings.model = name;
          if (sid && d.sessions[sid]) { d.sessions[sid].model = name; d.sessions[sid].updatedAt = Date.now(); }
        });
        return { ok: true, model: name };
      }
      if (action === 'reasoning') {
        if (!levels.length) return { ok: false, error: 'not_supported' };
        const level = typeof body.level === 'string' ? body.level.trim() : '';
        if (level && !levels.includes(level)) return { ok: false, error: 'bad_reasoning_level' };
        if (!sid) return { ok: false, error: 'sessionId_required' };
        getSession(sid);
        store.update((d) => { if (d.sessions[sid]) { d.sessions[sid].reasoning = level || null; d.sessions[sid].updatedAt = Date.now(); } });
        return { ok: true, reasoning: level };
      }
      if (action === 'prompt') {
        const text = typeof body.text === 'string' ? body.text : '';
        const attList = Array.isArray(body.attachments) ? body.attachments : [];
        if (!text.trim() && !attList.length) return { ok: false, error: 'text_required' };
        if (!sid) return { ok: false, error: 'sessionId_required' };
        if (text.length > 200000) return { ok: false, error: 'text_too_long' };
        getSession(sid);
        const resolved = resolveAttachments(attList);
        if (resolved.error) {
          const out = { ok: false, error: resolved.error };
          if (resolved.id) out.id = resolved.id;
          if (resolved.path) out.path = resolved.path;
          return out;
        }
        if (uploads) for (const upId of resolved.used) { try { uploads.remove(upId); } catch {} }
        const item = { id: newId(), text, files: storeAttachments(resolved.files), createdAt: Date.now(), isSteering: false };
        if (busy.has(sid)) {
          store.update((d) => {
            const ss = d.sessions[sid];
            if (!ss) return;
            if (!Array.isArray(ss.queue)) ss.queue = [];
            ss.queue.push(item);
          });
          return { ok: true, queued: true, queuedUserTurnId: item.id };
        }
        startTurn(sid, item);
        return { ok: true };
      }
      if (action === 'interrupt') {
        const targets = sid ? [sid] : [...busy.keys()];
        let stopped = 0;
        for (const t of targets) {
          const e = busy.get(t);
          if (e) { e.interrupted = true; try { e.ctrl.abort(); } catch {} stopped++; }
        }
        if (!stopped) return { ok: false, error: 'not_working' };
        return { ok: true };
      }
      if (action === 'queue_remove' || action === 'queue_edit' || action === 'queue_steer' || action === 'queue_move' || action === 'queue_send_now') {
        const qid = typeof body.queuedUserTurnId === 'string' ? body.queuedUserTurnId : '';
        if (!sid) return { ok: false, error: 'sessionId_required' };
        if (!qid) return { ok: false, error: 'queuedUserTurnId_required' };
        const s = getSession(sid);
        const queue = queueList(s);
        const idx = queue.findIndex((q) => q.id === qid);
        if (idx < 0) return { ok: false, error: 'queue_item_gone' };
        if (action === 'queue_edit') {
          const nextText = typeof body.text === 'string' ? body.text.trim() : '';
          if (!nextText) return { ok: false, error: 'queue_item_empty' };
          store.update((d) => {
            const it = queueList(d.sessions[sid]).find((q) => q.id === qid);
            if (it) it.text = nextText;
          });
          return { ok: true };
        }
        if (action === 'queue_steer') {
          const steering = !!body.steering;
          store.update((d) => {
            const it = queueList(d.sessions[sid]).find((q) => q.id === qid);
            if (it) it.isSteering = steering;
          });
          return { ok: true, steering };
        }
        if (action === 'queue_move') {
          const to = Number(body.toIndex);
          if (!Number.isFinite(to)) return { ok: false, error: 'toIndex_required' };
          const target = Math.max(0, Math.min(queue.length - 1, Math.trunc(to)));
          store.update((d) => {
            const ss = d.sessions[sid];
            const q = queueList(ss);
            const from = q.findIndex((x) => x.id === qid);
            if (from < 0) return;
            const [it] = q.splice(from, 1);
            q.splice(target, 0, it);
            ss.queue = q;
          });
          return { ok: true };
        }
        if (action === 'queue_remove') {
          store.update((d) => {
            const ss = d.sessions[sid];
            ss.queue = queueList(ss).filter((q) => q.id !== qid);
          });
          return { ok: true };
        }
        // queue_send_now: interrupt the current turn and send this item right away.
        const item = queue[idx];
        store.update((d) => {
          const ss = d.sessions[sid];
          ss.queue = queueList(ss).filter((q) => q.id !== qid);
        });
        const cur = busy.get(sid);
        if (cur) {
          cur.sendNowNext = item;
          cur.interrupted = true;
          try { cur.ctrl.abort(); } catch {}
        } else {
          startTurn(sid, item);
        }
        return { ok: true };
      }
      if (action === 'answer') {
        return { ok: false, error: 'not_supported' };
      }
      return { ok: false, error: 'unknown_action' };
    },

    async evaluate() {
      throw adapterError(400, 'not_supported', 'eval is only available for the Bionic adapter');
    },

    close() {
      closed = true;
      for (const e of busy.values()) { e.interrupted = true; try { e.ctrl.abort(); } catch {} }
      busy.clear();
    },
  };
}
