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
 * Capabilities: view, send, interrupt, models, (reasoning), newChat.
 */

import { adapterError } from './errors.mjs';
import { JsonStore, newId, sessionMeta, titleFromText, sliceBlocks } from './store.mjs';

const PROJECT_ID = 'no-project';
const PROJECT_NAME = 'No Project';

export function createOpenAiAdapter({ baseUrl, apiKey = '', dataDir, extraBody = null, reasoningLevels = [], defaultReasoning = '', log = () => {} }) {
  const base = String(baseUrl || '').replace(/\/+$/, '');
  const extra = extraBody && typeof extraBody === 'object' && !Array.isArray(extraBody) ? extraBody : null;
  const levels = Array.isArray(reasoningLevels) ? reasoningLevels.filter((x) => typeof x === 'string' && x) : [];
  const store = new JsonStore(`${dataDir}/openai.json`, () => ({ version: 1, sessions: {}, settings: { model: '' } }));
  const busy = new Map(); // sid -> AbortController
  let lastActiveSid = '';
  let modelCache = { at: 0, ids: [] };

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

  async function runCompletion(sid, ctrl) {
    const d = store.load();
    const s = d.sessions[sid];
    if (!s) { busy.delete(sid); return; }
    const model = s.model || d.settings.model || '';
    const messages = [];
    for (const b of s.blocks) {
      if (b.kind === 'user') messages.push({ role: 'user', content: b.text || '' });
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
        if (!ss) return;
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
      if (busy.get(sid) === ctrl) busy.delete(sid);
    }
  }

  function newSession() {
    const now = Date.now();
    const id = newId();
    const model = store.load().settings.model || '';
    store.update((d) => {
      d.sessions[id] = { id, title: 'New chat', createdAt: now, updatedAt: now, model, reasoning: null, blocks: [] };
    });
    return id;
  }

  return {
    id: 'openai',
    name: 'OpenAI-compatible API',
    description: 'LM Studio Server, Ollama, llama.cpp, OpenAI — any /v1/chat/completions server. Chats are stored locally.',
    capabilities: ['view', 'send', 'interrupt', 'models', ...(levels.length ? ['reasoning'] : []), 'newChat'],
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
        blocks: page.blocks,
        nextOlder: page.nextOlder,
        generatedAt: Date.now(),
      };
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
        if (!text.trim()) return { ok: false, error: 'text_required' };
        if (!sid) return { ok: false, error: 'sessionId_required' };
        if (text.length > 200000) return { ok: false, error: 'text_too_long' };
        const s = getSession(sid);
        if (busy.has(sid)) return { ok: false, error: 'session_busy' };
        const firstUser = !s.blocks.some((b) => b.kind === 'user');
        store.update((d) => {
          const ss = d.sessions[sid];
          ss.blocks.push({ kind: 'user', id: newId(), text, chips: [], images: [], at: Date.now() });
          ss.updatedAt = Date.now();
          if (firstUser) { ss.title = titleFromText(text); ss.explicitName = false; }
        });
        const ctrl = new AbortController();
        busy.set(sid, ctrl);
        lastActiveSid = sid;
        void runCompletion(sid, ctrl);
        return { ok: true };
      }
      if (action === 'interrupt') {
        const targets = sid ? [sid] : [...busy.keys()];
        let stopped = 0;
        for (const t of targets) {
          const c = busy.get(t);
          if (c) { try { c.abort(); } catch {} stopped++; }
        }
        if (!stopped) return { ok: false, error: 'not_working' };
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
      for (const c of busy.values()) { try { c.abort(); } catch {} }
      busy.clear();
    },
  };
}
