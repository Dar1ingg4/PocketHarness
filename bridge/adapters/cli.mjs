/*
 * Generic CLI adapter for PocketHarness (easy harness #2).
 *
 * Runs a command-line agent harness for every prompt: the prompt is written
 * to stdin (and passed in the POCKETHARNESS_PROMPT env var), stdout becomes
 * the assistant answer. Works with anything that reads a prompt from stdin
 * and prints an answer, e.g.:
 *
 *   --harness cli --cli-command "ollama run qwen2.5-coder"
 *   --harness cli --cli-command "my-agent --headless" --cli-cwd D:\repo
 *
 * Chats are stored locally by the gateway in ~/.pocketharness/adapters/cli.json
 * under "Chats" (No Project). Capabilities: view, send, interrupt, newChat.
 */

import { spawn } from 'node:child_process';
import { adapterError } from './errors.mjs';
import { JsonStore, newId, sessionMeta, titleFromText, sliceBlocks } from './store.mjs';

const PROJECT_ID = 'no-project';
const PROJECT_NAME = 'No Project';

export function createCliAdapter({ command = '', cwd = '', timeoutMs = 10 * 60 * 1000, dataDir, log = () => {} }) {
  const store = new JsonStore(`${dataDir}/cli.json`, () => ({ version: 1, sessions: {} }));
  const busy = new Map(); // sid -> { child, ctrl, timer }
  let lastActiveSid = '';
  const baseCwd = cwd || process.cwd();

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

  function killTree(entry) {
    const child = entry.child;
    if (!child || child.exitCode !== null) return;
    try {
      if (process.platform === 'win32') {
        spawn('taskkill', ['/pid', String(child.pid), '/T', '/F'], { stdio: 'ignore', windowsHide: true });
      } else {
        child.kill('SIGTERM');
      }
    } catch {}
  }

  function runCommand(sid, prompt, entry) {
    const child = spawn(command, {
      shell: true,
      cwd: baseCwd,
      windowsHide: true,
      env: {
        ...process.env,
        POCKETHARNESS_SESSION_ID: sid,
        POCKETHARNESS_PROMPT: prompt,
        POCKETHARNESS_WORKDIR: baseCwd,
      },
    });
    entry.child = child;
    let stdout = '';
    let stderr = '';
    let finished = false;
    const cap = 512 * 1024;
    child.stdout.on('data', (c) => { if (stdout.length < cap) stdout += c.toString('utf8'); });
    child.stderr.on('data', (c) => { if (stderr.length < cap) stderr += c.toString('utf8'); });

    const finish = (kind, payload) => {
      if (finished) return;
      finished = true;
      clearTimeout(entry.timer);
      if (busy.get(sid) === entry) busy.delete(sid);
      store.update((d) => {
        const s = d.sessions[sid];
        if (!s) return;
        if (kind === 'assistant') {
          const text = String(payload || '').trim() || '(no output)';
          s.blocks.push({ kind: 'assistant', id: newId(), segments: [{ type: 'text', text }], model: null, at: Date.now() });
        } else if (kind === 'interrupted') {
          s.blocks.push({ kind: 'interrupted', id: newId(), at: Date.now() });
        } else {
          s.blocks.push({ kind: 'error', id: newId(), message: payload.message, errorCode: payload.code, at: Date.now() });
        }
        s.updatedAt = Date.now();
      });
    };

    child.on('error', (e) => {
      finish('error', { code: 'command_failed', message: `Could not start the CLI command: ${e.message || e}` });
    });
    child.on('close', (code, signal) => {
      if (entry.interrupted) { finish('interrupted', null); return; }
      if (entry.timedOut) {
        finish('error', { code: 'command_timeout', message: `The CLI command timed out after ${Math.round(timeoutMs / 1000)} s.` });
        return;
      }
      const out = stdout.trim();
      const err = stderr.trim();
      if (code === 0) {
        finish('assistant', out);
      } else {
        const detail = (err || out || '').slice(-1200);
        finish('error', {
          code: 'command_failed',
          message: `CLI command exited with code ${code}${signal ? ` (${signal})` : ''}${detail ? `:\n${detail}` : ''}`,
        });
      }
    });

    // Deliver the prompt on stdin.
    try {
      child.stdin.write(prompt);
      child.stdin.end();
    } catch {}

    entry.timer = setTimeout(() => {
      entry.timedOut = true;
      killTree(entry);
    }, timeoutMs);
    if (entry.timer.unref) entry.timer.unref();
  }

  function newSession() {
    const now = Date.now();
    const id = newId();
    store.update((d) => {
      d.sessions[id] = { id, title: 'New chat', createdAt: now, updatedAt: now, model: null, blocks: [] };
    });
    return id;
  }

  return {
    id: 'cli',
    name: 'Generic CLI command',
    description: 'Runs a command-line harness per prompt (prompt on stdin, stdout is the answer).',
    capabilities: ['view', 'send', 'interrupt', 'newChat'],
    offlineHint: 'configure --cli-command on the gateway',
    dataInfo: `CLI command: ${command || '(not configured)'}${cwd ? ` · cwd ${cwd}` : ''}`,

    async healthExtra() {
      return { projects: 1, cli: { configured: !!command, cwd: baseCwd } };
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
      return {
        ok: true,
        available: !!command,
        connected: !!command,
        target: null,
        harness: 'cli',
        ui: {
          active: true,
          composer: {
            sessionId: lastActiveSid,
            primaryLabel: lastActiveSid && busy.has(lastActiveSid) ? 'Interrupt' : 'Send',
            editorText: '',
            model: '',
            reasoning: '',
          },
          pending: null,
          tabs: [],
        },
      };
    },

    async controlModels() {
      return {
        ok: true,
        models: [],
        reasoning: { current: '', levels: [] },
        composer: { sessionId: lastActiveSid, primaryLabel: '', editorText: '', model: '', reasoning: '' },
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
        return { ok: false, error: 'not_supported' };
      }
      if (action === 'reasoning') {
        return { ok: false, error: 'not_supported' };
      }
      if (action === 'prompt') {
        const text = typeof body.text === 'string' ? body.text : '';
        if (!text.trim()) return { ok: false, error: 'text_required' };
        if (!sid) return { ok: false, error: 'sessionId_required' };
        if (text.length > 200000) return { ok: false, error: 'text_too_long' };
        if (!command) return { ok: false, error: 'cli_not_configured' };
        const s = getSession(sid);
        if (busy.has(sid)) return { ok: false, error: 'session_busy' };
        const firstUser = !s.blocks.some((b) => b.kind === 'user');
        store.update((d) => {
          const ss = d.sessions[sid];
          ss.blocks.push({ kind: 'user', id: newId(), text, chips: [], images: [], at: Date.now() });
          ss.updatedAt = Date.now();
          if (firstUser) { ss.title = titleFromText(text); ss.explicitName = false; }
        });
        const entry = { child: null, timer: null, interrupted: false, timedOut: false };
        busy.set(sid, entry);
        lastActiveSid = sid;
        runCommand(sid, text, entry);
        return { ok: true };
      }
      if (action === 'interrupt') {
        const targets = sid ? [sid] : [...busy.keys()];
        let stopped = 0;
        for (const t of targets) {
          const e = busy.get(t);
          if (e) { e.interrupted = true; killTree(e); stopped++; }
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
      for (const e of busy.values()) { e.interrupted = true; killTree(e); }
      busy.clear();
    },
  };
}
