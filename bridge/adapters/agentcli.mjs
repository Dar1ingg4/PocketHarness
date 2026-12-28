/*
 * Shared base for JSON-lines CLI agent adapters (Claude Code, Codex CLI,
 * DeepSeek Harness, Antigravity, Gemini CLI, Qwen Code, OpenCode, generic CLI).
 *
 * The harness CLI is started once per prompt, its stdout is parsed line by
 * line as JSON events (or, in `plain` mode, kept as raw text), and an
 * adapter-specific onEvent(ev, api) callback turns those events into
 * PocketHarness transcript blocks:
 *   api.append(block)            append a block (user / assistant / toolResult / error / interrupted / turnSummary)
 *   api.attachResult(callId, r)  attach a tool result to the toolCall segment with that id
 *   api.setResumeId(id)          remember the harness session id for the next resume
 *   api.setContextTokens(n)      update the context-size hint of the session
 *   api.markText()               mark that a visible assistant text was emitted
 *   api.markError()              mark that an error block was emitted
 *   api.hasText()                true when assistant text was already emitted in this turn
 *   api.scratch                  plain object shared between the events of one turn
 *
 * Optional features, enabled by the adapter:
 *   enableQueue        messages sent while a turn is running are queued on the
 *                      gateway (queue capability) and run after the turn ends;
 *                      the app can list, edit, delete, reorder, steer and
 *                      "send now" them.
 *   enableAttachments  phone uploads ({id}) and host files ({hostPath}) are
 *                      copied to a temp folder with readable names and listed
 *                      in the prompt so the agent can open them (attachments
 *                      capability).
 *   reasoningLevels    selectable reasoning levels (reasoning capability).
 *   promptVia          'stdin' (prompt written to stdin), 'arg' (buildArgs puts
 *                      it on the command line) or 'stdin-json' (one JSON user
 *                      event on stdin, e.g. `agy --input-format stream-json`).
 *
 * Chats are stored in ~/.pocketharness/adapters/<id>.json. The prompt is sent
 * on stdin by default so long prompts never hit the Windows command-line limit.
 */

import { spawn } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import crypto from 'node:crypto';
import { adapterError } from './errors.mjs';
import { JsonStore, newId, sessionMeta, titleFromText, sliceBlocks } from './store.mjs';

const PROJECT_ID = 'no-project';
const PROJECT_NAME = 'No Project';
const MAX_ATTACHMENTS = 8;
const MAX_ATTACHMENT_BYTES = 30 * 1024 * 1024;
const ATTACHMENT_MAX_AGE_MS = 7 * 24 * 60 * 60 * 1000;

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

/** Picks a human-readable hint (command, path, query…) out of tool parameters. */
export function toolHint(input) {
  if (!input || typeof input !== 'object') return typeof input === 'string' ? input : '';
  const keys = ['command', 'CommandLine', 'cmd', 'path', 'file_path', 'filePath', 'TargetFile', 'target_file', 'AbsolutePath', 'pattern', 'query', 'url', 'Uri', 'description', 'prompt', 'task', 'name'];
  for (const k of keys) {
    const v = input[k];
    if (typeof v === 'string' && v.trim()) return v;
  }
  for (const v of Object.values(input)) {
    if (typeof v === 'string' && v.trim()) return v;
  }
  return '';
}

export function valueToText(v) {
  if (v == null) return '';
  if (typeof v === 'string') return v;
  try { return JSON.stringify(v, null, 2); } catch { return String(v); }
}

function safeFileName(raw, fallback = 'file') {
  let s = String(raw == null ? '' : raw).replace(/[\u0000-\u001f\u007f]/g, '').replace(/[\\/:*?"<>|]/g, '_').trim();
  s = s.replace(/^\.+/, '').replace(/[. ]+$/, '');
  if (!s) s = fallback;
  if (s.length > 100) {
    const ext = path.extname(s).slice(0, 20);
    s = s.slice(0, 100 - ext.length) + ext;
  }
  return s;
}

function removeOldAttachments(root) {
  try {
    const now = Date.now();
    const walk = (dir, depth) => {
      let names = [];
      try { names = fs.readdirSync(dir); } catch { return; }
      for (const name of names) {
        const p = path.join(dir, name);
        let st;
        try { st = fs.statSync(p); } catch { continue; }
        if (st.isDirectory() && depth < 2) { walk(p, depth + 1); continue; }
        if (st.isFile() && now - st.mtimeMs > ATTACHMENT_MAX_AGE_MS) {
          try { fs.unlinkSync(p); } catch {}
        }
      }
    };
    walk(root, 0);
  } catch {}
}

/**
 * Creates a complete adapter around an agent CLI that prints JSON lines.
 * opts: { id, name, description, command, cwd, timeoutMs, dataDir, models,
 *         defaultModel, reasoningLevels, defaultReasoning, offlineHint,
 *         dataInfo, promptVia, plain, enableQueue, enableAttachments,
 *         uploads, readHostFile, modelsProvider, buildArgs({session, model,
 *         reasoning, resumeId, prompt, attachments}), onEvent(ev, api), log }
 */
export function createAgentCliAdapter(opts) {
  const {
    id, name, description, command = '', cwd = '', timeoutMs = 10 * 60 * 1000, dataDir,
    models = [], defaultModel = '', reasoningLevels = [], defaultReasoning = '',
    offlineHint = '', dataInfo = '', buildArgs, onEvent, log = () => {},
    promptVia = 'stdin', plain = false,
    enableQueue = false, enableAttachments = false, uploads = null, readHostFile = null,
    modelsProvider = null,
    enableApprovals = false, approvalUrl = '', approvalToken = '',
  } = opts;
  const approvalsOn = !!enableApprovals && !!approvalUrl && !!approvalToken;
  const approvalEnv = approvalsOn ? { POCKETHARNESS_APPROVAL_URL: approvalUrl, POCKETHARNESS_APPROVAL_TOKEN: approvalToken } : {};
  const store = new JsonStore(`${dataDir}/${id}.json`, () => ({ version: 1, sessions: {} }));
  const busy = new Map(); // sid -> entry
  let lastActiveSid = '';
  const baseCwd = cwd || process.cwd();
  const attRoot = path.join(dataDir || path.join(os.tmpdir(), 'pocketharness-adapters'), 'files');
  try { removeOldAttachments(attRoot); } catch {}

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
    const entry = busy.get(s.id);
    const status = entry ? (entry.pending ? 'awaiting_approval' : 'working') : 'idle';
    return sessionMeta(s, { status, preview, queuedCount: Array.isArray(s.queue) ? s.queue.length : 0 });
  }

  // ---- Remote approvals (the CLI's PermissionRequest hook asks the phone) ----
  function toolInputText(input) {
    if (input == null) return '';
    if (typeof input === 'string') return input;
    if (typeof input !== 'object') return String(input);
    if (typeof input.command === 'string' && input.command.trim()) return input.command;
    if (typeof input.file_path === 'string' && input.file_path.trim()) return input.file_path;
    if (typeof input.path === 'string' && input.path.trim()) return input.path;
    if (typeof input.url === 'string' && input.url.trim()) return input.url;
    if (typeof input.description === 'string' && input.description.trim()) return input.description;
    try { return JSON.stringify(input); } catch { return ''; }
  }

  function approvalCardFor(info) {
    const tool = String((info && info.toolName) || 'tool');
    let detail = toolInputText(info && info.toolInput).trim();
    const desc = String((info && info.toolInputDescription) || '').trim();
    if (desc && !detail.includes(desc)) detail = detail ? `${desc} — ${detail}` : desc;
    if (detail.length > 1600) detail = detail.slice(0, 1600) + '…';
    return {
      title: `Allow ${tool}?`,
      description: `${name} · permission request`,
      question: detail || `The agent wants to use ${tool}.`,
      choices: ['Allow', 'Deny'],
    };
  }

  function settlePending(entry, behavior, message) {
    const p = entry && entry.pending;
    if (!p || p.settled) return false;
    p.settled = true;
    entry.pending = null;
    try {
      p.resolve(behavior === 'allow' ? { behavior: 'allow' } : { behavior: 'deny', message: message || 'Denied on the phone.' });
    } catch {}
    return true;
  }

  // Called by the gateway when the CLI's approval hook asks for a decision.
  // Settles when the phone answers (controlAction "answer"), the turn is
  // stopped or the CLI process ends.
  function requestApproval(sid, info) {
    if (!approvalsOn) return Promise.resolve({ behavior: 'deny', message: 'Remote approvals are off for this harness.' });
    const entry = busy.get(sid);
    if (!entry || entry.finished) return Promise.resolve({ behavior: 'deny', message: 'No active turn for this chat.' });
    if (entry.pending) return Promise.resolve({ behavior: 'deny', message: 'Another approval is already waiting in this chat.' });
    lastActiveSid = sid;
    return new Promise((resolve) => {
      entry.pending = { id: newId(), createdAt: Date.now(), info: info || {}, settled: false, resolve };
      // Waiting for a person must not eat the CLI's turn timeout.
      if (entry.timer && typeof entry.timer.refresh === 'function') entry.timer.refresh();
    });
  }

  // ---- Attachments: phone uploads and PC host files -------------------------
  function resolveAttachments(list, sid) {
    if (!list.length) return { files: [], used: [] };
    if (!enableAttachments) return { error: 'not_supported' };
    if (list.length > MAX_ATTACHMENTS) return { error: 'too_many_attachments' };
    const dir = path.join(attRoot, sid);
    const files = [];
    const used = [];
    let total = 0;
    for (const a of list) {
      const hostPath = a && typeof a === 'object' && typeof a.hostPath === 'string' ? a.hostPath : '';
      let displayName = '';
      let mime = 'application/octet-stream';
      let buf = null;
      if (hostPath) {
        if (!readHostFile) return { error: 'host_file_not_found', path: hostPath };
        let hf;
        try { hf = readHostFile(hostPath); } catch { hf = null; }
        if (!hf || !hf.ok) return { error: (hf && hf.error) || 'host_file_not_found', path: hostPath };
        displayName = hf.name || path.basename(hostPath);
        mime = hf.mime || mime;
        buf = hf.buffer;
      } else {
        const upId = typeof a === 'string' ? a : (a && typeof a.id === 'string' ? a.id : '');
        const up = uploads && upId ? uploads.get(upId) : null;
        if (!up) return { error: 'attachment_not_found', id: upId };
        try { buf = fs.readFileSync(up.path); } catch { return { error: 'attachment_missing', id: upId }; }
        displayName = up.name || 'file';
        mime = up.mime || mime;
        used.push(upId);
      }
      if (!Buffer.isBuffer(buf)) buf = Buffer.from(String(buf ?? ''), 'utf8');
      total += buf.length;
      if (total > MAX_ATTACHMENT_BYTES) return { error: 'attachments_too_large' };
      const safe = safeFileName(displayName);
      try {
        fs.mkdirSync(dir, { recursive: true });
        const dest = path.join(dir, `${Date.now().toString(36)}-${crypto.randomBytes(3).toString('hex')}-${safe}`);
        fs.writeFileSync(dest, buf);
        files.push({ name: safe, path: dest, size: buf.length, mime });
      } catch (e) {
        log(`[${id}] could not store attachment: ${e.message}`);
        return { error: 'attachment_write_failed' };
      }
    }
    return { files, used };
  }

  function promptWithAttachments(text, files) {
    if (!files || !files.length) return text;
    const lines = files.map((f) => `- ${f.name} (${f.mime}, ${f.size} bytes): ${f.path}`);
    const header = 'Attached files saved on this PC (open them if you need their contents):';
    const list = `${header}\n${lines.join('\n')}`;
    return text && text.trim() ? `${text}\n\n${list}` : `${list}\n\nPlease look at the attached files.`;
  }

  // ---- One CLI process per turn ---------------------------------------------
  function runPrompt(sid, text, entry) {
    const s = getSession(sid);
    const attachments = entry.attachments || [];
    const promptText = promptWithAttachments(text, attachments);
    // cmd.exe truncates multi-line arguments on Windows, so argv prompts are flattened.
    const promptForArgs = promptVia === 'arg' && process.platform === 'win32'
      ? promptText.replace(/\r?\n/g, ' ')
      : promptText;
    const args = buildArgs({
      session: s,
      model: s.model || defaultModel,
      reasoning: s.reasoning || defaultReasoning,
      resumeId: s.cliSessionId || null,
      prompt: promptForArgs,
      attachments,
    }) || [];
    const line = [command, ...args.map(shellQuote)].join(' ');
    const child = spawn(line, [], {
      shell: true,
      detached: process.platform !== 'win32',
      cwd: baseCwd,
      windowsHide: true,
      env: { ...process.env, POCKETHARNESS_SESSION_ID: sid, POCKETHARNESS_WORKDIR: baseCwd, ...approvalEnv },
    });
    entry.child = child;

    const finish = (fn) => {
      if (entry.finished) return;
      entry.finished = true;
      clearTimeout(entry.timer);
      if (busy.get(sid) === entry) busy.delete(sid);
      settlePending(entry, 'deny', 'The turn ended.');
      try { fn(); } catch (e) { log(`[${id}] finish error: ${e.message}`); }
      if (!entry.closed) {
        entry.closed = true;
        try { afterTurn(sid, entry); } catch (e) { log(`[${id}] queue error: ${e.message}`); }
      }
    };

    const api = {
      session: s,
      scratch: {},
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
    if (plain) {
      readLines(child.stdout, (l) => {
        if (entry.finished) return;
        entry.plainText = entry.plainText ? `${entry.plainText}\n${l}` : l;
      });
    } else {
      readLines(child.stdout, (l) => {
        const ev = parseJsonLine(l);
        if (!ev) return;
        try { onEvent(ev, api); } catch (e) { log(`[${id}] event error: ${e.message}`); }
      });
    }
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
          if (plain) {
            const text = String(entry.plainText || '').trim();
            appendBlock(sid, { kind: 'assistant', id: newId(), segments: [{ type: 'text', text: text || '(no output)' }], model: null, at: Date.now() });
          } else if (!entry.sawText && !entry.sawError) {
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
      if (promptVia === 'stdin-json') {
        child.stdin.write(`${JSON.stringify({ event: 'user', message: { content: promptText } })}\n`);
        child.stdin.end();
      } else if (promptVia === 'arg') {
        // The prompt is part of the command line built by buildArgs.
        child.stdin.end();
      } else {
        child.stdin.write(promptText);
        child.stdin.end();
      }
    } catch { /* the process may have exited already */ }

    entry.timer = setTimeout(() => {
      entry.timedOut = true;
      killProcessTree(child);
    }, timeoutMs);
    if (entry.timer.unref) entry.timer.unref();
  }

  // ---- Turns & queue ----------------------------------------------------------
  function startPrompt(sid, item) {
    const chips = (item.attachments || []).map((a) => ({ kind: 'attachment', name: a.name, size: a.size || 0 }));
    const firstUser = !(store.load().sessions[sid]?.blocks || []).some((b) => b.kind === 'user');
    store.update((d) => {
      const ss = d.sessions[sid];
      if (!ss) return;
      ss.blocks.push({ kind: 'user', id: newId(), text: item.text || '', chips, images: [], at: Date.now() });
      ss.updatedAt = Date.now();
      if (firstUser) {
        const titleText = item.text && item.text.trim() ? item.text : (chips[0] ? `[file] ${chips[0].name}` : 'New chat');
        ss.title = titleFromText(titleText);
        ss.explicitName = false;
      }
    });
    const entry = {
      child: null, timer: null, interrupted: false, timedOut: false, finished: false, closed: false,
      sawText: false, sawError: false, plainText: '', attachments: item.attachments || [], sendNowNext: null, pending: null,
    };
    busy.set(sid, entry);
    lastActiveSid = sid;
    runPrompt(sid, item.text || '', entry);
  }

  function pumpQueue(sid) {
    if (!enableQueue || busy.has(sid)) return;
    const s = store.load().sessions[sid];
    if (!s || !Array.isArray(s.queue) || !s.queue.length) return;
    const next = s.queue[0];
    store.update((d) => {
      const ss = d.sessions[sid];
      if (ss && Array.isArray(ss.queue)) ss.queue.shift();
      if (ss) ss.updatedAt = Date.now();
    });
    startPrompt(sid, next);
  }

  function afterTurn(sid, entry) {
    if (!store.load().sessions[sid]) return;
    if (entry.sendNowNext) { startPrompt(sid, entry.sendNowNext); return; }
    // After a user Stop or a timeout the rest of the queue waits for the user.
    if (entry.interrupted || entry.timedOut) return;
    pumpQueue(sid);
  }

  function queueItems(s) {
    return (Array.isArray(s.queue) ? s.queue : []).map((q) => ({
      id: q.id,
      type: 'userMessage',
      text: q.text || '',
      createdAt: q.createdAt || 0,
      isSteering: !!q.isSteering,
      attachments: Array.isArray(q.attachments) ? q.attachments.length : 0,
    }));
  }

  function newSession() {
    const now = Date.now();
    const sid = newId();
    store.update((d) => {
      d.sessions[sid] = {
        id: sid, title: 'New chat', createdAt: now, updatedAt: now,
        model: defaultModel || null, reasoning: null, blocks: [], cliSessionId: null, queue: [],
      };
    });
    return sid;
  }

  const capabilities = ['view', 'send', 'interrupt'];
  if (models.length > 0 || defaultModel) capabilities.push('models');
  if (reasoningLevels.length > 0) capabilities.push('reasoning');
  capabilities.push('newChat');
  if (enableAttachments) capabilities.push('attachments');
  if (enableQueue) capabilities.push('queue');
  if (approvalsOn) capabilities.push('approvals');

  const adapter = {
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
            reasoning: (active && active.reasoning) || defaultReasoning || '',
          },
          pending: (() => {
            const pendingEntry = lastActiveSid ? busy.get(lastActiveSid) : null;
            return pendingEntry && pendingEntry.pending ? approvalCardFor(pendingEntry.pending.info) : null;
          })(),
          tabs: [],
        },
      };
    },

    async controlModels({ sid = '' } = {}) {
      let list = [...models];
      if (modelsProvider) {
        try {
          const fresh = await modelsProvider();
          if (Array.isArray(fresh) && fresh.length) list = [...new Set([...list, ...fresh])];
        } catch {}
      }
      const d = store.load();
      const active = sid && d.sessions[sid] ? d.sessions[sid] : null;
      const current = (active && active.model) || defaultModel || '';
      if (current && !list.includes(current)) list.unshift(current);
      const reasoningCurrent = (active && active.reasoning) || defaultReasoning || '';
      return {
        ok: true,
        models: list.map((m) => ({ name: m, selected: m === current })),
        reasoning: { current: reasoningCurrent, levels: [...reasoningLevels] },
        composer: { sessionId: sid || lastActiveSid, primaryLabel: '', editorText: '', model: current, reasoning: reasoningCurrent },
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
        if (!models.length && !defaultModel) return { ok: false, error: 'not_supported' };
        const name = typeof body.name === 'string' ? body.name.trim() : '';
        if (!name) return { ok: false, error: 'name_required' };
        if (!sid) return { ok: false, error: 'sessionId_required' };
        getSession(sid);
        patchSession(sid, (s) => { s.model = name; s.updatedAt = Date.now(); });
        return { ok: true, model: name };
      }
      if (action === 'reasoning') {
        if (!reasoningLevels.length) return { ok: false, error: 'not_supported' };
        const level = typeof body.level === 'string' ? body.level.trim() : '';
        if (level && !reasoningLevels.includes(level)) return { ok: false, error: 'bad_reasoning_level' };
        if (!sid) return { ok: false, error: 'sessionId_required' };
        getSession(sid);
        patchSession(sid, (s) => { s.reasoning = level || null; s.updatedAt = Date.now(); });
        return { ok: true, reasoning: level };
      }
      if (action === 'prompt') {
        const text = typeof body.text === 'string' ? body.text : '';
        const attList = Array.isArray(body.attachments) ? body.attachments : [];
        if (!text.trim() && !attList.length) return { ok: false, error: 'text_required' };
        if (!sid) return { ok: false, error: 'sessionId_required' };
        if (text.length > 200000) return { ok: false, error: 'text_too_long' };
        if (!command) return { ok: false, error: `${id}_not_configured` };
        getSession(sid);
        const resolved = resolveAttachments(attList, sid);
        if (resolved.error) {
          const out = { ok: false, error: resolved.error };
          if (resolved.id) out.id = resolved.id;
          if (resolved.path) out.path = resolved.path;
          return out;
        }
        if (uploads) for (const upId of resolved.used) { try { uploads.remove(upId); } catch {} }
        const item = { id: newId(), text, attachments: resolved.files, createdAt: Date.now(), isSteering: false };
        if (busy.has(sid)) {
          if (!enableQueue) return { ok: false, error: 'session_busy' };
          store.update((d) => {
            const ss = d.sessions[sid];
            if (!Array.isArray(ss.queue)) ss.queue = [];
            ss.queue.push(item);
          });
          return { ok: true, queued: true, queuedUserTurnId: item.id };
        }
        startPrompt(sid, item);
        return { ok: true };
      }
      if (action === 'interrupt') {
        const targets = sid ? [sid] : [...busy.keys()];
        let stopped = 0;
        for (const t of targets) {
          const e = busy.get(t);
          if (e) { e.interrupted = true; settlePending(e, 'deny', 'Stopped on the PC.'); killProcessTree(e.child); stopped++; }
        }
        if (!stopped) return { ok: false, error: 'not_working' };
        return { ok: true };
      }
      if (enableQueue && (action === 'queue_remove' || action === 'queue_edit' || action === 'queue_steer' || action === 'queue_move' || action === 'queue_send_now')) {
        const qid = typeof body.queuedUserTurnId === 'string' ? body.queuedUserTurnId : '';
        if (!sid) return { ok: false, error: 'sessionId_required' };
        if (!qid) return { ok: false, error: 'queuedUserTurnId_required' };
        const s = getSession(sid);
        const queue = Array.isArray(s.queue) ? s.queue : [];
        const idx = queue.findIndex((q) => q.id === qid);
        if (action === 'queue_send_now' && !command) return { ok: false, error: `${id}_not_configured` };
        if (idx < 0) return { ok: false, error: 'queue_item_gone' };
        if (action === 'queue_edit') {
          const nextText = typeof body.text === 'string' ? body.text.trim() : '';
          if (!nextText) return { ok: false, error: 'queue_item_empty' };
          store.update((d) => {
            const ss = d.sessions[sid];
            const it = (ss.queue || []).find((q) => q.id === qid);
            if (it) it.text = nextText;
          });
          return { ok: true };
        }
        if (action === 'queue_steer') {
          const steering = !!body.steering;
          store.update((d) => {
            const ss = d.sessions[sid];
            const it = (ss.queue || []).find((q) => q.id === qid);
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
            const q = ss.queue || [];
            const from = q.findIndex((x) => x.id === qid);
            if (from < 0) return;
            const [it] = q.splice(from, 1);
            q.splice(target, 0, it);
          });
          return { ok: true };
        }
        if (action === 'queue_remove') {
          store.update((d) => {
            const ss = d.sessions[sid];
            ss.queue = (ss.queue || []).filter((q) => q.id !== qid);
          });
          return { ok: true };
        }
        // queue_send_now: interrupt the current turn and send this item right away.
        if (!command) return { ok: false, error: `${id}_not_configured` };
        const item = queue[idx];
        store.update((d) => {
          const ss = d.sessions[sid];
          ss.queue = (ss.queue || []).filter((q) => q.id !== qid);
        });
        const cur = busy.get(sid);
        if (cur) {
          cur.sendNowNext = item;
          cur.interrupted = true;
          settlePending(cur, 'deny', 'Stopped on the PC.');
          killProcessTree(cur.child);
        } else {
          startPrompt(sid, item);
        }
        return { ok: true };
      }
      if (action === 'answer') {
        if (!approvalsOn) return { ok: false, error: 'not_supported' };
        if (!sid) return { ok: false, error: 'sessionId_required' };
        const e = busy.get(sid);
        if (!e || !e.pending) return { ok: false, error: 'no_pending_approval' };
        const label = String(body.label || '').trim().toLowerCase();
        if (label.startsWith('allow')) { settlePending(e, 'allow'); return { ok: true }; }
        if (label.startsWith('deny')) { settlePending(e, 'deny', 'Denied on the phone.'); return { ok: true }; }
        return { ok: false, error: 'bad_answer' };
      }
      return { ok: false, error: 'unknown_action' };
    },

    async evaluate() {
      throw adapterError(400, 'not_supported', 'eval is only available for the Bionic adapter');
    },

    close() {
      for (const e of busy.values()) { e.interrupted = true; settlePending(e, 'deny', 'The gateway is closing.'); killProcessTree(e.child); }
      busy.clear();
    },
  };

  if (approvalsOn) adapter.requestApproval = requestApproval;

  if (enableQueue) {
    adapter.queue = (pid, sid) => {
      if (pid !== PROJECT_ID) throw adapterError(404, 'not_found', 'Project not found');
      const s = getSession(sid);
      return { ok: true, projectId: pid, sessionId: sid, items: queueItems(s) };
    };
  }

  return adapter;
}
