/*
 * Shared base for JSON-lines CLI agent adapters (Claude Code, Codex CLI, …).
 *
 * The harness CLI is started once per prompt, its stdout is parsed line by
 * line as JSON events, and an adapter-specific onEvent(ev, api) callback turns
 * those events into PocketHarness transcript blocks:
 *   api.append(block)            append a block (user / assistant / toolResult / error / interrupted / turnSummary)
 *   api.attachResult(callId, r)  attach a tool result to the toolCall segment with that id
 *   api.setResumeId(id)          remember the harness session id for the next --resume
 *   api.setContextTokens(n)      update the context-size hint of the session
 *   api.markText()               mark that a visible assistant text was emitted
 *   api.markError()              mark that an error block was emitted
 *
 * Chats are stored in ~/.pocketharness/adapters/<id>.json. The prompt is sent
 * on stdin so long prompts never hit the Windows command-line limit.
 */

import { spawn } from 'node:child_process';
import { adapterError } from './errors.mjs';
import { JsonStore, newId, sessionMeta, titleFromText, sliceBlocks } from './store.mjs';

const PROJECT_ID = 'no-project';
const PROJECT_NAME = 'No Project';

function blockPlainText(b) {
  if (!b || typeof b !== 'object') return '';
  if (typeof b.text === 'string') return b.text;
  if (typeof b.message === 'string') return b.message;
  if (Array.isArray(b.segments)) return b.segments.map((s) => (s && typeof s.text === 'string' ? s.text : '')).join('\n');
  if (b.call && typeof b.call === 'object') return [b.call.title, b.call.paramsText, b.call.result && b.call.result.text].filter((x) => typeof x === 'string').join('\n');
  return '';
}
const OUTPUT_CAP = 512 * 1024;
export const TOOL_TEXT_LIMIT = 4000;

export function shellQuote(a) {
  const s = String(a);
  if (s === '') return '""';
  return /[\s"&|<>^()%]/.test(s) ? `"${s.replace(/"/g, '\\"')}"` : s;
}

export function killProcessTree(child) {
  if (!child || child.exitCode !== null) return;
  try {
    if (process.platform === 'win32') {
      spawn('taskkill', ['/pid', String(child.pid), '/T', '/F'], { stdio: 'ignore', windowsHide: true });
    } else {
      // The harness runs through a shell, so killing only the shell leaves the
      // real CLI process alive. It is started as its own process group
      // (detached: true), so a negative pid reaches the whole tree.
      const signalTree = (sig) => {
        try { process.kill(-child.pid, sig); } catch { try { child.kill(sig); } catch {} }
      };
      signalTree('SIGTERM');
      const t = setTimeout(() => signalTree('SIGKILL'), 1500);
      if (t.unref) t.unref();
    }
  } catch {}
}

/** Calls onLine for every non-empty line of a stream (handles split chunks). */
export function readLines(stream, onLine) {
  let buf = '';
  stream.setEncoding('utf8');
  stream.on('data', (chunk) => {
    buf += chunk;
    if (buf.length > OUTPUT_CAP) buf = buf.slice(-OUTPUT_CAP);
    let i;
    while ((i = buf.indexOf('\n')) >= 0) {
      const line = buf.slice(0, i).trim();
      buf = buf.slice(i + 1);
      if (line) {
        try { onLine(line); } catch { /* ignore a bad line */ }
      }
    }
  });
  stream.on('end', () => {
    const line = buf.trim();
    if (line) {
      try { onLine(line); } catch { /* ignore */ }
    }
  });
}

export function parseJsonLine(line) {
  const s = String(line || '').trim();
  if (!s.startsWith('{')) return null;
  try {
    const j = JSON.parse(s);
    return j && typeof j === 'object' ? j : null;
  } catch {
    return null;
  }
}

export function collapseWs(s) {
  return String(s == null ? '' : s).replace(/\s+/g, ' ').trim();
}

export function truncate(s, n) {
  const t = String(s == null ? '' : s);
  return t.length > n ? `${t.slice(0, n - 1)}…` : t;
}

/** Tool call object compatible with the app's ToolCallTile. */
export function makeToolCall({ id, name, title, paramsText }) {
  const nm = String(name || 'tool');
  return {
    id: id || null,
    name: nm,
    title: truncate(collapseWs(title || nm) || nm, 120),
    paramsText: truncate(paramsText == null ? '' : String(paramsText), 4000),
    result: null,
  };
}

/** Tool result object attached to a call (call.result). */
export function makeToolResult({ id, title, text, isError = false, fileChanged = null }) {
  const full = String(text == null ? '' : text);
  return {
    id: id || null,
    title: title || null,
    isError: !!isError,
    text: full.slice(0, TOOL_TEXT_LIMIT),
    textChars: full.length,
    textTruncated: full.length > TOOL_TEXT_LIMIT,
    images: [],
    fileChanged: fileChanged || null,
  };
}

/** Normalises a tool_result content field (string or array of blocks) to text. */
export function toolResultText(content) {
  if (typeof content === 'string') return content;
  if (Array.isArray(content)) {
    return content
      .map((p) => {
        if (typeof p === 'string') return p;
        if (!p || typeof p !== 'object') return '';
        if (p.type === 'text' && typeof p.text === 'string') return p.text;
        if (p.type === 'image') return '[image]';
        return '';
      })
      .filter(Boolean)
      .join('\n');
  }
  if (content == null) return '';
  try { return JSON.stringify(content); } catch { return String(content); }
}

/**
 * Creates a complete adapter around an agent CLI that prints JSON lines.
 * opts: { id, name, description, command, cwd, timeoutMs, dataDir, models,
 *         defaultModel, offlineHint, dataInfo, buildArgs({session, model, resumeId}),
 *         onEvent(ev, api), log }
 */
export function createAgentCliAdapter(opts) {
  const {
    id, name, description, command = '', cwd = '', timeoutMs = 10 * 60 * 1000, dataDir,
    models = [], defaultModel = '', offlineHint = '', dataInfo = '', buildArgs, onEvent, log = () => {},
  } = opts;
  const store = new JsonStore(`${dataDir}/${id}.json`, () => ({ version: 1, sessions: {} }));
  const busy = new Map(); // sid -> entry
  let lastActiveSid = '';
  const baseCwd = cwd || process.cwd();

  function getSession(sid) {
    const d = store.load();
    const s = d.sessions[sid];
    if (!s) throw adapterError(404, 'not_found', 'Session not found');
    return s;
  }

  function patchSession(sid, fn) {
    store.update((d) => {
      const s = d.sessions[sid];
      if (s) fn(s);
    });
  }

  function appendBlock(sid, block) {
    store.update((d) => {
      const s = d.sessions[sid];
      if (!s) return;
      s.blocks.push(block);
      s.updatedAt = Date.now();
    });
  }

  // Finds the newest toolCall segment with this id that has no result yet.
  function attachToolResult(sid, callId, result) {
    if (!callId) return false;
    let done = false;
    store.update((d) => {
      const s = d.sessions[sid];
      if (!s) return;
      for (let i = s.blocks.length - 1; i >= 0; i--) {
        const b = s.blocks[i];
        if (b.kind !== 'assistant' || !Array.isArray(b.segments)) continue;
        for (let j = b.segments.length - 1; j >= 0; j--) {
          const seg = b.segments[j];
          if (seg && seg.type === 'toolCall' && seg.call && seg.call.id === callId && !seg.call.result) {
            seg.call.result = result;
            done = true;
            break;
          }
        }
        if (done) break;
      }
      if (done) s.updatedAt = Date.now();
    });
    return done;
  }

  function metaOf(s) {
    const last = s.blocks && s.blocks.length ? s.blocks[s.blocks.length - 1] : null;
    let preview = '';
    if (last) {
      if (last.kind === 'user') preview = titleFromText(last.text, 80);
      else if (last.kind === 'assistant') preview = titleFromText((last.segments || []).map((x) => x.text || (x.call && x.call.title) || '').join(' '), 80);
      else if (last.kind === 'error') preview = titleFromText(last.message, 80);
    }
    return sessionMeta(s, { status: busy.has(s.id) ? 'working' : 'idle', preview });
  }

  function runPrompt(sid, text, entry) {
    const s = getSession(sid);
    const args = buildArgs({ session: s, model: s.model || defaultModel, resumeId: s.cliSessionId || null });
    const line = [command, ...args.map(shellQuote)].join(' ');
    const child = spawn(line, [], {
      shell: true,
      detached: process.platform !== 'win32',
      cwd: baseCwd,
      windowsHide: true,
      env: { ...process.env, POCKETHARNESS_SESSION_ID: sid, POCKETHARNESS_WORKDIR: baseCwd },
    });
    entry.child = child;

    const finish = (fn) => {
      if (entry.finished) return;
      entry.finished = true;
      clearTimeout(entry.timer);
      if (busy.get(sid) === entry) busy.delete(sid);
      try { fn(); } catch (e) { log(`[${id}] finish error: ${e.message}`); }
    };

    const api = {
      session: s,
      append: (block) => { if (!entry.finished) appendBlock(sid, block); },
      attachResult: (callId, result) => (entry.finished ? false : attachToolResult(sid, callId, result)),
      setResumeId: (rid) => {
        if (entry.finished) return;
        if (rid && s.cliSessionId !== rid) { s.cliSessionId = rid; patchSession(sid, (ss) => { ss.cliSessionId = rid; }); }
      },
      setContextTokens: (n) => { if (Number.isFinite(n) && n > 0) patchSession(sid, (ss) => { ss.contextTokens = n; }); },
      markText: () => { entry.sawText = true; },
      markError: () => { entry.sawError = true; },
      hasText: () => !!entry.sawText,
    };

    let stderr = '';
    readLines(child.stdout, (l) => {
      const ev = parseJsonLine(l);
      if (!ev) return;
      try { onEvent(ev, api); } catch (e) { log(`[${id}] event error: ${e.message}`); }
    });
    readLines(child.stderr, (l) => { if (stderr.length < 4000) stderr += l + '\n'; });

    child.on('error', (e) => {
      finish(() => {
        appendBlock(sid, { kind: 'error', id: newId(), message: `Could not start ${name}: ${e.message || e}`, errorCode: 'command_failed', at: Date.now() });
      });
    });
    child.on('close', (code, signal) => {
      finish(() => {
        if (entry.interrupted) {
          appendBlock(sid, { kind: 'interrupted', id: newId(), at: Date.now() });
          return;
        }
        if (entry.timedOut) {
          appendBlock(sid, { kind: 'error', id: newId(), message: `${name} timed out after ${Math.round(timeoutMs / 1000)} s.`, errorCode: 'command_timeout', at: Date.now() });
          return;
        }
        if (code === 0) {
          if (!entry.sawText && !entry.sawError) {
            appendBlock(sid, { kind: 'assistant', id: newId(), segments: [{ type: 'text', text: '(no output)' }], model: null, at: Date.now() });
          }
          return;
        }
        if (!entry.sawError) {
          const detail = stderr.trim().slice(-1200);
          appendBlock(sid, {
            kind: 'error',
            id: newId(),
            message: `${name} exited with code ${code}${signal ? ` (${signal})` : ''}${detail ? `:\n${detail}` : ''}`,
            errorCode: 'command_failed',
            at: Date.now(),
          });
        }
      });
    });

    try {
      child.stdin.write(text);
      child.stdin.end();
    } catch { /* the process may have exited already */ }

    entry.timer = setTimeout(() => {
      entry.timedOut = true;
      killProcessTree(child);
    }, timeoutMs);
    if (entry.timer.unref) entry.timer.unref();
  }

  function newSession() {
    const now = Date.now();
    const sid = newId();
    store.update((d) => {
      d.sessions[sid] = { id: sid, title: 'New chat', createdAt: now, updatedAt: now, model: defaultModel || null, blocks: [], cliSessionId: null };
    });
    return sid;
  }

  const capabilities = ['view', 'send', 'interrupt', 'models', 'newChat'].filter((c) => c !== 'models' || models.length > 0);

  return {
    id,
    name,
    description,
    capabilities,
    offlineHint,
    dataInfo,

    async healthExtra() {
      return { projects: 1, [id]: { configured: !!command, cwd: baseCwd, models: [...models] } };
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

    search(q, { limit = 40 } = {}) {
      const needle = String(q || '').trim().toLowerCase();
      if (!needle) return { ok: true, supported: true, source: 'fulltext', results: [] };
      const cap = Math.max(1, Math.min(60, Number(limit) || 40));
      const out = [];
      const sessions = Object.values(store.load().sessions).sort((a, b) => (b.updatedAt || 0) - (a.updatedAt || 0));
      for (const s of sessions) {
        if (out.length >= cap) break;
        const title = String(s.title || '');
        let snippet = '';
        for (const b of s.blocks || []) {
          const text = blockPlainText(b);
          const i = text.toLowerCase().indexOf(needle);
          if (i < 0) continue;
          const a = Math.max(0, i - 70);
          const e = Math.min(text.length, i + needle.length + 110);
          snippet = (a > 0 ? '…' : '') + text.slice(a, e).replace(/\s+/g, ' ').trim() + (e < text.length ? '…' : '');
          break;
        }
        if (!snippet && !title.toLowerCase().includes(needle)) continue;
        out.push({ projectId: PROJECT_ID, sessionId: s.id, title, projectName: PROJECT_NAME, snippet: snippet || title, ts: s.updatedAt || 0 });
      }
      return { ok: true, supported: true, source: 'fulltext', results: out };
    },

    async blocks(pid, sid, { head = null, before = null, limit = 60 } = {}) {
      if (pid !== PROJECT_ID) throw adapterError(404, 'not_found', 'Project not found');
      const s = getSession(sid);
      const last = s.blocks.length ? s.blocks[s.blocks.length - 1].id : null;
      if (head && head === last && !before) {
        return { unchanged: true, headEntryId: last, session: metaOf(s) };
      }
      const page = sliceBlocks(s.blocks, { before, limit: Number(limit) || 60 });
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
      const sessions = store.load().sessions;
      const active = lastActiveSid && sessions[lastActiveSid] ? sessions[lastActiveSid] : null;
      return {
        ok: true,
        available: !!command,
        connected: !!command,
        target: null,
        harness: id,
        ui: {
          active: true,
          composer: {
            sessionId: lastActiveSid,
            primaryLabel: lastActiveSid && busy.has(lastActiveSid) ? 'Interrupt' : 'Send',
            editorText: '',
            model: (active && active.model) || defaultModel || '',
            reasoning: '',
          },
          pending: null,
          tabs: [],
        },
      };
    },

    async controlModels({ sid = '' } = {}) {
      const d = store.load();
      const current = (sid && d.sessions[sid] && d.sessions[sid].model) || defaultModel || '';
      const list = [...models];
      if (current && !list.includes(current)) list.unshift(current);
      return {
        ok: true,
        models: list.map((m) => ({ name: m, selected: m === current })),
        reasoning: { current: '', levels: [] },
        composer: { sessionId: sid || lastActiveSid, primaryLabel: '', editorText: '', model: current, reasoning: '' },
      };
    },

    async controlAction(action, body = {}) {
      const sid = typeof body.sessionId === 'string' ? body.sessionId : '';
      if (action === 'open') {
        if (sid) { getSession(sid); lastActiveSid = sid; }
        return { ok: true };
      }
      if (action === 'new_chat') {
        const nid = newSession();
        lastActiveSid = nid;
        return { ok: true, sessionId: nid };
      }
      if (action === 'model') {
        if (!models.length) return { ok: false, error: 'not_supported' };
        const name = typeof body.name === 'string' ? body.name.trim() : '';
        if (!name) return { ok: false, error: 'name_required' };
        if (!sid) return { ok: false, error: 'sessionId_required' };
        getSession(sid);
        patchSession(sid, (s) => { s.model = name; s.updatedAt = Date.now(); });
        return { ok: true, model: name };
      }
      if (action === 'reasoning') {
        return { ok: false, error: 'not_supported' };
      }
      if (action === 'prompt') {
        const text = typeof body.text === 'string' ? body.text : '';
        if (!text.trim()) return { ok: false, error: 'text_required' };
        if (!sid) return { ok: false, error: 'sessionId_required' };
        if (text.length > 200000) return { ok: false, error: 'text_too_long' };
        const s = getSession(sid);
        if (busy.has(sid)) return { ok: false, error: 'session_busy' };
        if (!command) return { ok: false, error: `${id}_not_configured` };
        const firstUser = !s.blocks.some((b) => b.kind === 'user');
        store.update((d) => {
          const ss = d.sessions[sid];
          ss.blocks.push({ kind: 'user', id: newId(), text, chips: [], images: [], at: Date.now() });
          ss.updatedAt = Date.now();
          if (firstUser) { ss.title = titleFromText(text); ss.explicitName = false; }
        });
        const entry = { child: null, timer: null, interrupted: false, timedOut: false, finished: false, sawText: false, sawError: false };
        busy.set(sid, entry);
        lastActiveSid = sid;
        runPrompt(sid, text, entry);
        return { ok: true };
      }
      if (action === 'interrupt') {
        const targets = sid ? [sid] : [...busy.keys()];
        let stopped = 0;
        for (const t of targets) {
          const e = busy.get(t);
          if (e) { e.interrupted = true; killProcessTree(e.child); stopped++; }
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
      for (const e of busy.values()) { e.interrupted = true; killProcessTree(e.child); }
      busy.clear();
    },
  };
}
