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
 *   api.storeImages(list)        save base64 images (from imagesFromContent) and return image refs
 *   api.setSlashCommands(names)  remember the harness' headless slash commands (e.g. Claude's init event)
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
 *   shellModeDefault   the shell-approval policy used when a chat has no own
 *                      choice (off | manualReview | autoReview | allowAll).
 *                      Presence enables the shellMode capability: buildArgs
 *                      receives `shellMode` and `shellModeExplicit` so the
 *                      adapter can map it onto its CLI flags.
 *   slash              enables the slashCommands capability:
 *                        { compact: { style: 'native' | 'gateway' | 'none',
 *                                     keyword, label, description, aliases },
 *                          rename: true,
 *                          native: [{ id, keyword, label, description, args }],
 *                          liveCatalog: { name: { label, description, aliases } },
 *                          liveFallback: [names] }
 *                      `native` compact sends the CLI its own compact command
 *                      (e.g. Claude's "/compact"); `gateway` compact asks the
 *                      harness to summarise the transcript, drops the CLI
 *                      session and feeds the summary into the next prompt —
 *                      that works for every CLI.
 *   promptVia          'stdin' (prompt written to stdin), 'arg' (buildArgs puts
 *                      it on the command line) or 'stdin-json' (one JSON user
 *                      event on stdin, e.g. `agy --input-format stream-json`).
 *
 * Projects: every adapter has "No Project" (the gateway's working folder) and
 * the user can create more projects — each one is a folder on the PC where
 * the harness runs. Chats can be moved between projects (moveSession,
 * createProject). Tool-result images are stored on the PC and served through
 * the files capability.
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
const MAX_MEDIA_BYTES = 8 * 1024 * 1024;
const MAX_MEDIA_IMAGES = 6;
const MEDIA_KEY_RE = /^[a-z2-7]{4,64}$/;
const B32 = 'abcdefghijklmnopqrstuvwxyz234567';
export const SHELL_MODES = Object.freeze(['off', 'manualReview', 'autoReview', 'allowAll']);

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
export function makeToolResult({ id, title, text, isError = false, fileChanged = null, images = [] }) {
  const full = String(text == null ? '' : text);
  return {
    id: id || null,
    title: title || null,
    isError: !!isError,
    text: full.slice(0, TOOL_TEXT_LIMIT),
    textChars: full.length,
    textTruncated: full.length > TOOL_TEXT_LIMIT,
    images: Array.isArray(images) ? images : [],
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

// ---- Slash commands ----------------------------------------------------------

/** Lowercase slug for matching slash commands ("Code Review" -> "code-review"). */
export function slashSlug(s) {
  return String(s == null ? '' : s).trim().toLowerCase().replace(/^\/+/, '').replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '');
}

/** Parses "/compact" or "/rename New name" typed into the composer. */
export function parseSlashText(text) {
  const m = /^\/([a-zA-Z][a-zA-Z0-9-]*)(?:\s+([\s\S]*))?$/.exec(String(text == null ? '' : text).trim());
  if (!m) return null;
  return { key: m[1].toLowerCase(), args: (m[2] || '').trim() };
}

function normalizeSlashName(v) {
  return String(v == null ? '' : v).trim().replace(/^\/+/, '').split(/\s+/)[0].toLowerCase();
}

function publicSlashCommand(c) {
  return {
    id: c.id,
    keyword: c.keyword,
    aliases: [...(c.aliases || [])],
    label: c.label,
    description: c.description || '',
    mode: c.mode || 'direct',
    args: c.args || '',
  };
}

// ---- Inline images (tool result screenshots, image reads…) -------------------

export function sniffImageMime(buf) {
  if (!buf || buf.length < 3) return '';
  if (buf.length >= 8 && buf[0] === 0x89 && buf[1] === 0x50 && buf[2] === 0x4e && buf[3] === 0x47) return 'image/png';
  if (buf[0] === 0xff && buf[1] === 0xd8 && buf[2] === 0xff) return 'image/jpeg';
  if (buf.length >= 6 && buf.subarray(0, 3).toString('latin1') === 'GIF') return 'image/gif';
  if (buf.length >= 12 && buf.subarray(0, 4).toString('latin1') === 'RIFF' && buf.subarray(8, 12).toString('latin1') === 'WEBP') return 'image/webp';
  return '';
}

const DATA_URL_RE = /^data:(image\/[a-z0-9.+-]+);base64,([A-Za-z0-9+/=\s]+)$/i;

function addInlineImage(dataB64, mime, out, seen) {
  if (out.length >= MAX_MEDIA_IMAGES) return;
  const data = String(dataB64 || '').replace(/\s+/g, '');
  if (data.length < 32 || data.length > MAX_MEDIA_BYTES * 2) return;
  let buf;
  try { buf = Buffer.from(data, 'base64'); } catch { return; }
  if (!buf.length) return;
  const actual = sniffImageMime(buf);
  if (!actual) return;
  const sha = crypto.createHash('sha256').update(buf).digest('hex');
  if (seen.has(sha)) return;
  seen.add(sha);
  const declared = String(mime || '').toLowerCase();
  out.push({ data, mime: declared.startsWith('image/') ? declared : actual });
}

/**
 * Pulls inline base64 images out of a tool result payload. Understands the
 * shapes harnesses use: Anthropic {type:'image', source:{type:'base64', …}},
 * Gemini {inlineData:{mimeType, data}}, OpenAI {image_url:{url:'data:…'}} and
 * plain data URLs. Returns [{ data, mime }] — pass it to api.storeImages().
 */
export function imagesFromContent(value, out = [], seen = new Set(), depth = 0) {
  if (value == null || depth > 8 || out.length >= MAX_MEDIA_IMAGES) return out;
  if (typeof value === 'string') {
    if (value.length > 64 && value.length < MAX_MEDIA_BYTES * 2 && value.startsWith('data:image/')) {
      const m = DATA_URL_RE.exec(value.trim());
      if (m) addInlineImage(m[2], m[1], out, seen);
    }
    return out;
  }
  if (Array.isArray(value)) {
    for (const v of value) {
      imagesFromContent(v, out, seen, depth + 1);
      if (out.length >= MAX_MEDIA_IMAGES) break;
    }
    return out;
  }
  if (typeof value !== 'object') return out;
  const src = value.source && typeof value.source === 'object' ? value.source : null;
  if (src && typeof src.data === 'string' && src.type !== 'url') {
    addInlineImage(src.data, src.media_type || src.mimeType || src.mime_type || '', out, seen);
  }
  const inline = value.inlineData || value.inline_data || null;
  if (inline && typeof inline === 'object' && typeof inline.data === 'string') {
    addInlineImage(inline.data, inline.mimeType || inline.mime_type || inline.mime || '', out, seen);
  }
  if (typeof value.data === 'string' && value.data.length > 64 && !src && !inline) {
    const mime = value.mimeType || value.mime_type || value.mime || '';
    if (mime.startsWith('image/') || value.type === 'image') addInlineImage(value.data, mime, out, seen);
  }
  const url = typeof value.url === 'string'
    ? value.url
    : (value.image_url && typeof value.image_url.url === 'string' ? value.image_url.url : '');
  if (url.startsWith('data:image/')) {
    const m = DATA_URL_RE.exec(url.trim());
    if (m) addInlineImage(m[2], m[1], out, seen);
  }
  for (const k of Object.keys(value)) {
    if (k === 'source' || k === 'inlineData' || k === 'inline_data' || k === 'data' || k === 'url' || k === 'image_url') continue;
    const v = value[k];
    if (v && typeof v === 'object') imagesFromContent(v, out, seen, depth + 1);
    if (out.length >= MAX_MEDIA_IMAGES) break;
  }
  return out;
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

function randomMediaKey() {
  const buf = crypto.randomBytes(20);
  let out = '', bits = 0, val = 0;
  for (const b of buf) {
    val = (val << 8) | b;
    bits += 8;
    while (bits >= 5) {
      out += B32[(val >>> (bits - 5)) & 31];
      bits -= 5;
    }
  }
  if (bits > 0) out += B32[(val << (5 - bits)) & 31];
  return out;
}

function samePath(a, b) {
  const na = path.resolve(String(a || ''));
  const nb = path.resolve(String(b || ''));
  return process.platform === 'win32' ? na.toLowerCase() === nb.toLowerCase() : na === nb;
}

/**
 * Creates a complete adapter around an agent CLI that prints JSON lines.
 * opts: { id, name, description, command, cwd, timeoutMs, dataDir, models,
 *         defaultModel, reasoningLevels, defaultReasoning, offlineHint,
 *         dataInfo, promptVia, plain, enableQueue, enableAttachments,
 *         uploads, readHostFile, modelsProvider, shellModeDefault, slash,
 *         buildArgs({session, model, reasoning, resumeId, prompt, attachments,
 *         shellMode, shellModeExplicit, cwd}), onEvent(ev, api), log }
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
    extraEnv = null,
    shellModeDefault = '', slash = null, billing = null,
  } = opts;
  const approvalsOn = !!enableApprovals && !!approvalUrl && !!approvalToken;
  const approvalEnv = approvalsOn ? { POCKETHARNESS_APPROVAL_URL: approvalUrl, POCKETHARNESS_APPROVAL_TOKEN: approvalToken } : {};
  const store = new JsonStore(`${dataDir}/${id}.json`, () => ({ version: 1, sessions: {}, projects: {} }));
  const busy = new Map(); // sid -> entry
  let lastActiveSid = '';
  let lastActiveProjectId = '';
  const baseCwd = cwd || process.cwd();
  const attRoot = path.join(dataDir || path.join(os.tmpdir(), 'pocketharness-adapters'), 'files');
  const mediaDir = path.join(dataDir || path.join(os.tmpdir(), 'pocketharness-adapters'), 'media', id);
  try { removeOldAttachments(attRoot); } catch {}
  const shellModeOn = SHELL_MODES.includes(shellModeDefault);
  const slashOn = !!slash && typeof slash === 'object';
  let liveSlashNames = null; // headless commands reported by the CLI itself (e.g. Claude init event)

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

  // ---- Projects: "No Project" + folders on the PC -----------------------------

  function sessionProject(s) {
    return (s && s.projectId) || PROJECT_ID;
  }

  function projectList(d) {
    const all = [{ id: PROJECT_ID, name: PROJECT_NAME, cwd: baseCwd, createdAt: null }];
    const extra = d && d.projects && typeof d.projects === 'object' ? d.projects : {};
    for (const p of Object.values(extra)) {
      if (p && typeof p === 'object' && p.id) all.push({ id: p.id, name: p.name || 'Project', cwd: p.cwd || baseCwd, createdAt: p.createdAt || null });
    }
    return all;
  }

  function findProject(d, pid) {
    if (!pid) return null;
    if (pid === PROJECT_ID) return { id: PROJECT_ID, name: PROJECT_NAME, cwd: baseCwd, createdAt: null };
    const p = d && d.projects && typeof d.projects === 'object' ? d.projects[pid] : null;
    return p ? { id: p.id, name: p.name || 'Project', cwd: p.cwd || baseCwd, createdAt: p.createdAt || null } : null;
  }

  function projectInfo(d, proj) {
    const sessions = Object.values(d.sessions).filter((s) => sessionProject(s) === proj.id);
    const last = sessions.reduce((m, s) => Math.max(m, s.updatedAt || 0), 0);
    return {
      id: proj.id,
      name: proj.name,
      projectType: 'regular',
      sessionCount: sessions.length,
      subSessionCount: 0,
      totalSessions: sessions.length,
      lastActivity: last || null,
      workingDirectory: proj.cwd || '',
    };
  }

  // ---- Image files (files capability) ------------------------------------------

  function fileUrl(pid, key) {
    return `/api/projects/${encodeURIComponent(pid)}/files/${key}`;
  }

  function storeImages(list) {
    const out = [];
    for (const im of Array.isArray(list) ? list : []) {
      if (!im || typeof im.data !== 'string' || out.length >= MAX_MEDIA_IMAGES) continue;
      let buf;
      try { buf = Buffer.from(im.data, 'base64'); } catch { continue; }
      if (!buf.length || buf.length > MAX_MEDIA_BYTES) continue;
      const sniffed = sniffImageMime(buf);
      if (!sniffed) continue;
      const mime = typeof im.mime === 'string' && im.mime.startsWith('image/') ? im.mime : sniffed;
      try {
        fs.mkdirSync(mediaDir, { recursive: true });
        const key = randomMediaKey();
        fs.writeFileSync(path.join(mediaDir, key), buf);
        out.push({ storeKey: key, url: null, name: im.name || null, mime, width: im.width || null, height: im.height || null });
      } catch (e) {
        log(`[${id}] could not store image: ${e.message}`);
      }
    }
    return out;
  }

  function decorateImage(pid, img) {
    return img && img.storeKey ? { ...img, url: fileUrl(pid, img.storeKey) } : img;
  }

  function needsUrl(images) {
    return Array.isArray(images) && images.some((im) => im && im.storeKey && !im.url);
  }

  // Stored blocks keep only the file key; the URL follows the chat's project
  // (moving a chat to another project changes the path, not the file).
  function decorateBlock(pid, b) {
    if (!b || typeof b !== 'object') return b;
    let out = null;
    if (needsUrl(b.images)) out = { ...b, images: b.images.map((im) => decorateImage(pid, im)) };
    if (b.kind === 'assistant' && Array.isArray(b.segments)) {
      let segs = null;
      for (let i = 0; i < b.segments.length; i++) {
        const seg = b.segments[i];
        if (seg && seg.type === 'toolCall' && seg.call && seg.call.result && needsUrl(seg.call.result.images)) {
          if (!segs) segs = b.segments.slice();
          segs[i] = { ...seg, call: { ...seg.call, result: { ...seg.call.result, images: seg.call.result.images.map((im) => decorateImage(pid, im)) } } };
        }
      }
      if (segs) out = { ...(out || b), segments: segs };
    }
    if (b.kind === 'toolResult' && b.call && b.call.result && needsUrl(b.call.result.images)) {
      out = { ...(out || b), call: { ...b.call, result: { ...b.call.result, images: b.call.result.images.map((im) => decorateImage(pid, im)) } } };
    }
    return out || b;
  }

  function decorateBlocks(pid, blocks) {
    return (blocks || []).map((b) => decorateBlock(pid, b));
  }

  // ---- Transcript digest (compaction, handoff after a move) --------------------

  function contextDigest(s, maxChars = 8000) {
    const parts = [];
    for (const b of s.blocks || []) {
      if (!b) continue;
      if (b.kind === 'user') {
        const t = String(b.text || '').trim();
        if (t) parts.push(`User: ${t}`);
      } else if (b.kind === 'assistant') {
        for (const seg of b.segments || []) {
          if (!seg) continue;
          if (seg.type === 'text' && seg.text && String(seg.text).trim()) parts.push(`Assistant: ${String(seg.text).trim()}`);
          else if (seg.type === 'toolCall' && seg.call && seg.call.title) parts.push(`[tool] ${seg.call.title}`);
        }
      } else if (b.kind === 'error' && b.message) {
        parts.push(`[error] ${b.message}`);
      }
    }
    if (!parts.length) return '';
    const out = [];
    let len = 0;
    for (let i = parts.length - 1; i >= 0; i--) {
      let p = parts[i];
      if (p.length > 1200) p = `${p.slice(0, 1200)}…`;
      if (len + p.length > maxChars && out.length) break;
      out.unshift(p);
      len += p.length + 1;
    }
    return out.join('\n');
  }

  function effectiveShellMode(s) {
    const m = s && s.shellMode;
    return SHELL_MODES.includes(m) ? m : (shellModeOn ? shellModeDefault : '');
  }

  function metaOf(s) {
    const last = s.blocks && s.blocks.length ? s.blocks[s.blocks.length - 1] : null;
    let preview = '';
    if (last) {
      if (last.kind === 'user') preview = titleFromText(last.text, 80);
      else if (last.kind === 'assistant') preview = titleFromText((last.segments || []).map((x) => x.text || (x.call && x.call.title) || '').join(' '), 80);
      else if (last.kind === 'error') preview = titleFromText(last.message, 80);
      else if (last.kind === 'slashCommand') preview = titleFromText(last.text, 80);
    }
    const entry = busy.get(s.id);
    const status = entry ? (entry.pending ? 'awaiting_approval' : 'working') : 'idle';
    const d = store.load();
    const meta = sessionMeta(s, { status, preview, queuedCount: Array.isArray(s.queue) ? s.queue.length : 0 });
    if (shellModeOn) meta.shellMode = effectiveShellMode(s);
    const proj = findProject(d, sessionProject(s));
    meta.workingDirectory = (proj && proj.cwd) || baseCwd;
    return meta;
  }

  // ---- Slash commands -----------------------------------------------------------

  function slashList() {
    if (!slashOn) return [];
    const out = [];
    const compact = slash.compact && typeof slash.compact === 'object' ? slash.compact : {};
    if (compact.style === 'native' || compact.style === 'gateway') {
      out.push({
        id: 'compact',
        keyword: compact.keyword || '/compact',
        aliases: Array.isArray(compact.aliases) ? [...compact.aliases] : [],
        label: compact.label || 'Compact',
        description: compact.description || (compact.style === 'native'
          ? 'Summarize the conversation to free up context'
          : 'Summarize the conversation and continue in a fresh context'),
        mode: 'direct',
        args: '',
      });
    }
    if (slash.rename !== false) {
      out.push({ id: 'rename', keyword: '/rename', aliases: [], label: 'Rename chat', description: 'Rename this chat', mode: 'dialog', args: 'new name' });
    }
    // Commands the harness runs itself (headless-capable), e.g. Claude Code's.
    const catalog = slash.liveCatalog && typeof slash.liveCatalog === 'object' ? slash.liveCatalog : null;
    if (catalog) {
      const names = Array.isArray(liveSlashNames)
        ? liveSlashNames
        : (Array.isArray(slash.liveFallback) ? slash.liveFallback : Object.keys(catalog));
      const seen = new Set(out.map((c) => c.id));
      for (const nm of names) {
        const meta = catalog[nm];
        if (!meta) continue;
        const cid = meta.id || slashSlug(nm);
        if (!cid || seen.has(cid)) continue;
        seen.add(cid);
        out.push({
          id: cid,
          keyword: `/${(meta.keyword || nm).replace(/^\/+/, '')}`,
          aliases: [...(meta.aliases || [])],
          label: meta.label || nm,
          description: meta.description || '',
          mode: meta.args ? 'dialog' : 'direct',
          args: meta.args || '',
        });
      }
    }
    for (const n of Array.isArray(slash.native) ? slash.native : []) {
      if (!n || !n.id || out.some((c) => c.id === n.id)) continue;
      out.push({
        id: n.id,
        keyword: n.keyword || `/${n.id}`,
        aliases: [...(n.aliases || [])],
        label: n.label || n.id,
        description: n.description || '',
        mode: n.args ? 'dialog' : 'direct',
        args: n.args || '',
      });
    }
    return out;
  }

  function findSlash(value) {
    const raw = String(value == null ? '' : value).trim();
    if (!raw) return null;
    const key = slashSlug(raw);
    const label = raw.replace(/^\/+/, '').replace(/\s+/g, ' ').trim().toLowerCase();
    for (const c of slashList()) {
      if (c.id === key || slashSlug(c.label) === key || c.label.toLowerCase() === label) return c;
      if (slashSlug(c.keyword) === key) return c;
      if ((c.aliases || []).some((a) => slashSlug(a) === key)) return c;
    }
    return null;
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
  function runPrompt(sid, item, entry) {
    const s = getSession(sid);
    const proj = findProject(store.load(), sessionProject(s));
    const cwd = (proj && proj.cwd) || baseCwd;
    entry.cwd = cwd;
    const attachments = item.attachments || [];
    let promptText = entry.kind === 'message' ? promptWithAttachments(item.text || '', attachments) : (item.text || '');

    // The CLI session id belongs to the folder it was created in: after the
    // chat was moved to a project with another folder, start fresh.
    // Compaction always runs in a clean CLI session: its input is the digest.
    let resumeId = entry.kind === 'compact' ? null : (s.cliSessionId || null);
    if (resumeId && s.resumeCwd && !samePath(s.resumeCwd, cwd)) {
      resumeId = null;
      entry.resumeDropped = true;
    }
    if (entry.kind === 'message' && !resumeId) {
      const summary = typeof s.compactSummary === 'string' ? s.compactSummary.trim() : '';
      if (summary) {
        promptText = `Summary of this conversation before the context was compacted:\n${summary}\n\nContinue the work from that summary. User's new message:\n${promptText}`;
        entry.usedSummary = true;
      } else if (s.handoffAfterMove) {
        const digest = contextDigest(s, 8000);
        if (digest) {
          promptText = `Earlier in this conversation (excerpt from the saved chat transcript; the chat was moved to another folder, so the harness starts a fresh session):\n${digest}\n\nUser's new message:\n${promptText}`;
          entry.usedSummary = true;
        }
      }
    }

    // cmd.exe truncates multi-line arguments on Windows, so argv prompts are flattened.
    const promptForArgs = promptVia === 'arg' && process.platform === 'win32'
      ? promptText.replace(/\r?\n/g, ' ')
      : promptText;
    const shellMode = effectiveShellMode(s);
    // Per-run environment contributed by the adapter (approval hook settings,
    // gate policy for the current shell mode, …).
    const dynEnv = typeof extraEnv === 'function'
      ? (extraEnv({ session: s, shellMode, shellModeExplicit: !!s.shellMode, model: s.model || defaultModel, reasoning: s.reasoning || defaultReasoning }) || {})
      : (extraEnv && typeof extraEnv === 'object' ? extraEnv : {});
    const args = buildArgs({
      session: s,
      model: s.model || defaultModel,
      reasoning: s.reasoning || defaultReasoning,
      resumeId,
      prompt: promptForArgs,
      attachments,
      shellMode,
      shellModeExplicit: !!s.shellMode,
      cwd,
    }) || [];
    const line = [command, ...args.map(shellQuote)].join(' ');
    const child = spawn(line, [], {
      shell: true,
      detached: process.platform !== 'win32',
      cwd,
      windowsHide: true,
      env: { ...process.env, POCKETHARNESS_SESSION_ID: sid, POCKETHARNESS_WORKDIR: cwd, ...approvalEnv, ...dynEnv },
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
      append: (block) => {
        if (entry.finished) return;
        if (entry.collect) { entry.collect.push(block); return; }
        appendBlock(sid, block);
      },
      attachResult: (callId, result) => {
        if (entry.finished || entry.collect) return false;
        return attachToolResult(sid, callId, result);
      },
      setResumeId: (rid) => {
        if (entry.finished || entry.kind === 'compact') return;
        if (!rid) return;
        if (s.cliSessionId !== rid || (s.resumeCwd && !samePath(s.resumeCwd, cwd))) {
          s.cliSessionId = rid;
          s.resumeCwd = cwd;
          patchSession(sid, (ss) => { ss.cliSessionId = rid; ss.resumeCwd = cwd; });
        }
      },
      setContextTokens: (n) => {
        if (entry.finished || entry.kind === 'compact') return;
        if (Number.isFinite(n) && n > 0) patchSession(sid, (ss) => { ss.contextTokens = n; });
      },
      storeImages: (list) => storeImages(list),
      setSlashCommands: (names) => {
        if (!Array.isArray(names)) return;
        const norm = names.map(normalizeSlashName).filter(Boolean);
        if (norm.length) liveSlashNames = norm;
      },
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
        if (entry.kind === 'compact') { failCompact(sid, `Could not start ${name}: ${e.message || e}`); return; }
        appendBlock(sid, { kind: 'error', id: newId(), message: `Could not start ${name}: ${e.message || e}`, errorCode: 'command_failed', at: Date.now() });
      });
    });
    child.on('close', (code, signal) => {
      finish(() => {
        if (entry.kind === 'compact') {
          if (entry.interrupted) {
            appendBlock(sid, { kind: 'interrupted', id: newId(), at: Date.now() });
          } else if (entry.timedOut) {
            failCompact(sid, `Compaction timed out (${name} did not answer in ${Math.round(timeoutMs / 1000)} s).`);
          } else if (code !== 0) {
            failCompact(sid, `Compaction failed: ${name} exited with code ${code}${stderr.trim() ? `:\n${stderr.trim().slice(-800)}` : ''}`);
          } else {
            if (plain && !(entry.collect && entry.collect.length)) {
              const text = String(entry.plainText || '').trim();
              if (text) entry.collect.push({ kind: 'assistant', id: newId(), segments: [{ type: 'text', text }] });
            }
            finishCompact(sid, entry);
          }
          return;
        }
        if (entry.interrupted) {
          appendBlock(sid, { kind: 'interrupted', id: newId(), at: Date.now() });
          return;
        }
        if (entry.timedOut) {
          appendBlock(sid, { kind: 'error', id: newId(), message: `${name} timed out after ${Math.round(timeoutMs / 1000)} s.`, errorCode: 'command_timeout', at: Date.now() });
          return;
        }
        if (code === 0) {
          if (entry.kind === 'message' && entry.usedSummary && !entry.sawError) {
            patchSession(sid, (ss) => { ss.compactSummary = null; ss.handoffAfterMove = false; });
          }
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

  // ---- Gateway-side compaction ---------------------------------------------------

  function failCompact(sid, message) {
    appendBlock(sid, { kind: 'error', id: newId(), message: String(message).slice(0, 2000), errorCode: 'slash_command_failed', at: Date.now() });
  }

  function finishCompact(sid, entry) {
    const s = store.load().sessions[sid];
    if (!s) return;
    const text = (entry.collect || [])
      .filter((b) => b && b.kind === 'assistant' && Array.isArray(b.segments))
      .flatMap((b) => b.segments.filter((x) => x && x.type === 'text').map((x) => String(x.text || '')))
      .join('\n')
      .trim();
    if (!text) {
      failCompact(sid, `Could not compact the context: ${name} returned no summary.`);
      return;
    }
    const summary = text.length > 40000 ? text.slice(0, 40000) : text;
    patchSession(sid, (ss) => {
      ss.compactSummary = summary;
      ss.compactedAt = Date.now();
      ss.cliSessionId = null;
      ss.resumeCwd = null;
      ss.handoffAfterMove = false;
      ss.contextTokens = null;
    });
  }

  function startGatewayCompact(sid, keyword) {
    if (!command) return false;
    const s = getSession(sid);
    const digest = contextDigest(s, 24000);
    appendBlock(sid, { kind: 'slashCommand', id: newId(), text: keyword || '/compact', at: Date.now() });
    if (!digest) {
      // Nothing to summarise: drop the harness session so the next message starts clean.
      patchSession(sid, (ss) => { ss.compactSummary = null; ss.cliSessionId = null; ss.resumeCwd = null; ss.handoffAfterMove = false; ss.contextTokens = null; });
      return true;
    }
    const entry = {
      child: null, timer: null, interrupted: false, timedOut: false, finished: false, closed: false,
      sawText: false, sawError: false, plainText: '', attachments: [], sendNowNext: null, pending: null,
      kind: 'compact', collect: [],
    };
    busy.set(sid, entry);
    lastActiveSid = sid;
    lastActiveProjectId = sessionProject(s);
    const prompt = 'Summarize the conversation below so that the work can continue in a fresh context. Keep the user\'s goals and decisions, important facts, file paths and names, what has already been done, what is still open and the next steps. Write only the summary.\n\n'
      + digest;
    runPrompt(sid, { text: prompt, attachments: [], kind: 'compact' }, entry);
    return true;
  }

  function runSlash(sid, cmd, args) {
    const argText = typeof args === 'string' ? args.trim() : '';
    const takesArgs = cmd.mode === 'dialog' && !!cmd.args;
    if (!sid) return { ok: false, error: 'sessionId_required' };
    if (takesArgs && !argText) return { ok: false, error: 'text_required' };
    if (!takesArgs && argText) return { ok: false, error: 'unexpected_arguments', command: cmd.id };
    if (argText.length > 200) return { ok: false, error: 'text_too_long' };
    getSession(sid);
    if (cmd.id === 'rename') {
      patchSession(sid, (ss) => { ss.title = argText; ss.explicitName = true; ss.updatedAt = Date.now(); });
      return { ok: true, slashCommand: cmd.id, label: cmd.label, keyword: cmd.keyword, ui: 'dialog', verified: true };
    }
    if (busy.has(sid)) return { ok: false, error: 'session_busy' };
    if (cmd.id === 'compact') {
      const compact = slash.compact && typeof slash.compact === 'object' ? slash.compact : {};
      if (compact.style === 'native') {
        const kw = compact.keyword || '/compact';
        startPrompt(sid, { id: newId(), kind: 'slash', text: kw, slashText: kw, attachments: [], createdAt: Date.now() });
        return { ok: true, slashCommand: cmd.id, label: cmd.label, keyword: cmd.keyword, ui: 'direct' };
      }
      if (!startGatewayCompact(sid, cmd.keyword)) return { ok: false, error: `${id}_not_configured` };
      return { ok: true, slashCommand: cmd.id, label: cmd.label, keyword: cmd.keyword, ui: 'direct' };
    }
    // Every other listed command is a harness-native slash command ("/init", "/review"…).
    if (!command) return { ok: false, error: `${id}_not_configured` };
    const lineText = argText ? `${cmd.keyword} ${argText}` : cmd.keyword;
    startPrompt(sid, { id: newId(), kind: 'slash', text: lineText, slashText: lineText, attachments: [], createdAt: Date.now() });
    return { ok: true, slashCommand: cmd.id, label: cmd.label, keyword: cmd.keyword, ui: 'direct' };
  }

  // ---- Turns & queue ----------------------------------------------------------
  function startPrompt(sid, item) {
    const kind = item.kind || 'message';
    const chips = (item.attachments || []).map((a) => ({ kind: 'attachment', name: a.name, size: a.size || 0 }));
    const s0 = store.load().sessions[sid];
    if (!s0) return;
    const firstUser = kind === 'message' && !(s0.blocks || []).some((b) => b.kind === 'user');
    store.update((d) => {
      const ss = d.sessions[sid];
      if (!ss) return;
      if (kind === 'message') {
        ss.blocks.push({ kind: 'user', id: newId(), text: item.text || '', chips, images: [], at: Date.now() });
        if (firstUser) {
          const titleText = item.text && item.text.trim() ? item.text : (chips[0] ? `[file] ${chips[0].name}` : 'New chat');
          ss.title = titleFromText(titleText);
          ss.explicitName = false;
        }
      } else {
        ss.blocks.push({ kind: 'slashCommand', id: newId(), text: item.slashText || item.text || '', at: Date.now() });
      }
      ss.updatedAt = Date.now();
    });
    const entry = {
      child: null, timer: null, interrupted: false, timedOut: false, finished: false, closed: false,
      sawText: false, sawError: false, plainText: '', attachments: item.attachments || [], sendNowNext: null, pending: null,
      kind, collect: null,
    };
    busy.set(sid, entry);
    lastActiveSid = sid;
    lastActiveProjectId = sessionProject(s0);
    runPrompt(sid, item, entry);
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

  function newSession(pid) {
    const now = Date.now();
    const sid = newId();
    store.update((d) => {
      d.sessions[sid] = {
        id: sid, title: 'New chat', createdAt: now, updatedAt: now,
        model: defaultModel || null, reasoning: null, blocks: [], cliSessionId: null, queue: [],
        projectId: pid || PROJECT_ID,
      };
    });
    return sid;
  }

  const capabilities = ['view', 'send', 'interrupt'];
  if (approvalsOn) capabilities.push('approvals');
  if (models.length > 0 || defaultModel) capabilities.push('models');
  if (reasoningLevels.length > 0) capabilities.push('reasoning');
  capabilities.push('newChat');
  capabilities.push('open');
  capabilities.push('files');
  if (enableQueue) capabilities.push('queue');
  if (enableAttachments) capabilities.push('attachments');
  if (shellModeOn) capabilities.push('shellMode');
  if (slashOn) capabilities.push('slashCommands');
  if (typeof billing === 'function') capabilities.push('billing');
  capabilities.push('moveSession', 'createProject');

  const adapter = {
    id,
    name,
    description,
    capabilities,
    offlineHint,
    dataInfo,

    async healthExtra() {
      return { projects: projectList(store.load()).length, [id]: { configured: !!command, cwd: baseCwd, models: [...models] } };
    },

    async projects() {
      const d = store.load();
      return { projects: projectList(d).map((p) => projectInfo(d, p)) };
    },

    async sessions(pid) {
      const d = store.load();
      const proj = findProject(d, pid);
      if (!proj) throw adapterError(404, 'not_found', 'Project not found');
      const sessions = Object.values(d.sessions)
        .filter((s) => sessionProject(s) === proj.id)
        .sort((a, b) => (b.updatedAt || 0) - (a.updatedAt || 0))
        .map(metaOf);
      return {
        project: { id: proj.id, name: proj.name, projectType: 'regular' },
        counts: { main: sessions.length, transient: 0 },
        sessions,
      };
    },

    async session(pid, sid) {
      const d = store.load();
      const proj = findProject(d, pid);
      if (!proj) throw adapterError(404, 'not_found', 'Project not found');
      const s = getSession(sid);
      if (sessionProject(s) !== proj.id) throw adapterError(404, 'not_found', 'Session not found');
      const last = s.blocks.length ? s.blocks[s.blocks.length - 1].id : null;
      return {
        project: { id: proj.id, name: proj.name, projectType: 'regular' },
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
      const d = store.load();
      const sessions = Object.values(d.sessions).sort((a, b) => (b.updatedAt || 0) - (a.updatedAt || 0));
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
        const proj = findProject(d, sessionProject(s)) || { id: PROJECT_ID, name: PROJECT_NAME };
        out.push({ projectId: proj.id, sessionId: s.id, title, projectName: proj.name, snippet: snippet || title, ts: s.updatedAt || 0 });
      }
      return { ok: true, supported: true, source: 'fulltext', results: out };
    },

    async blocks(pid, sid, { head = null, before = null, limit = 60 } = {}) {
      const d = store.load();
      const proj = findProject(d, pid);
      if (!proj) throw adapterError(404, 'not_found', 'Project not found');
      const s = getSession(sid);
      if (sessionProject(s) !== proj.id) throw adapterError(404, 'not_found', 'Session not found');
      const last = s.blocks.length ? s.blocks[s.blocks.length - 1].id : null;
      if (head && head === last && !before) {
        return { unchanged: true, headEntryId: last, session: metaOf(s) };
      }
      const page = sliceBlocks(s.blocks, { before, limit: Number(limit) || 60 });
      return {
        project: { id: proj.id, name: proj.name, projectType: 'regular' },
        session: metaOf(s),
        headEntryId: last,
        totalEntries: page.total,
        blocks: decorateBlocks(proj.id, page.blocks),
        nextOlder: page.nextOlder,
        generatedAt: Date.now(),
      };
    },

    file(pid, key) {
      if (typeof key !== 'string' || !MEDIA_KEY_RE.test(key)) throw adapterError(400, 'bad_request', 'Invalid file key');
      if (!findProject(store.load(), pid)) throw adapterError(404, 'not_found', 'Project not found');
      const p = path.join(mediaDir, key);
      let buf;
      try { buf = fs.readFileSync(p); } catch { throw adapterError(404, 'not_found', 'File not found'); }
      return { path: p, size: buf.length, mime: sniffImageMime(buf) || 'application/octet-stream' };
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
        if (sid) {
          const s = getSession(sid);
          lastActiveSid = sid;
          lastActiveProjectId = sessionProject(s);
        } else if (typeof body.projectId === 'string' && findProject(store.load(), body.projectId)) {
          lastActiveProjectId = body.projectId;
        }
        return { ok: true };
      }
      if (action === 'new_chat') {
        const d = store.load();
        let pid = typeof body.projectId === 'string' && findProject(d, body.projectId) ? body.projectId : '';
        if (!pid && lastActiveProjectId && findProject(d, lastActiveProjectId)) pid = lastActiveProjectId;
        if (!pid) pid = PROJECT_ID;
        const nid = newSession(pid);
        lastActiveSid = nid;
        lastActiveProjectId = pid;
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
      if (action === 'shell_mode') {
        if (!shellModeOn) return { ok: false, error: 'not_supported' };
        const mode = typeof body.mode === 'string' ? body.mode : '';
        if (!SHELL_MODES.includes(mode)) return { ok: false, error: 'bad_shell_mode' };
        if (!sid) return { ok: false, error: 'sessionId_required' };
        const s = getSession(sid);
        const prev = effectiveShellMode(s);
        patchSession(sid, (ss) => { ss.shellMode = mode; ss.updatedAt = Date.now(); });
        return { ok: true, mode, changed: prev !== mode, verified: true, shellMode: mode };
      }
      if (action === 'slash_command') {
        if (!slashOn) return { ok: false, error: 'not_supported' };
        const cmd = findSlash(body.command || body.keyword || body.id || body.label || '');
        if (!cmd) return { ok: false, error: 'unknown_slash_command', command: String(body.command || '') };
        return runSlash(sid, cmd, typeof body.text === 'string' ? body.text : '');
      }
      if (action === 'create_project') {
        const name = typeof body.name === 'string' ? body.name.trim() : '';
        const wdRaw = typeof body.workingDirectory === 'string' ? body.workingDirectory.trim() : '';
        if (!name) return { ok: false, error: 'name_required' };
        if (name.length > 120) return { ok: false, error: 'project_name_too_long' };
        if (wdRaw.length > 1000) return { ok: false, error: 'text_too_long' };
        let wd = baseCwd;
        if (wdRaw) {
          let resolved = '';
          try {
            resolved = path.resolve(wdRaw);
            if (!fs.statSync(resolved).isDirectory()) {
              return { ok: false, error: 'create_project_failed', detail: `Working directory is not a folder: ${resolved}` };
            }
          } catch {
            return { ok: false, error: 'create_project_failed', detail: `Working directory does not exist on the PC: ${wdRaw}` };
          }
          wd = resolved;
        }
        const pid = newId();
        const createdAt = Date.now();
        store.update((d) => {
          if (!d.projects || typeof d.projects !== 'object') d.projects = {};
          d.projects[pid] = { id: pid, name, cwd: wd, createdAt };
        });
        return {
          ok: true,
          project: { id: pid, name, projectType: 'regular', sessionCount: 0, subSessionCount: 0, totalSessions: 0, workingDirectory: wd },
        };
      }
      if (action === 'move_session') {
        const targetPid = typeof body.targetProjectId === 'string'
          ? body.targetProjectId
          : (typeof body.destinationProjectId === 'string' ? body.destinationProjectId : '');
        const pid = typeof body.projectId === 'string' ? body.projectId : '';
        if (!pid) return { ok: false, error: 'projectId_required' };
        if (!sid) return { ok: false, error: 'sessionId_required' };
        if (!targetPid) return { ok: false, error: 'targetProjectId_required' };
        if (pid === targetPid) return { ok: false, error: 'same_project' };
        const d = store.load();
        const src = findProject(d, pid);
        if (!src) return { ok: false, error: 'project_not_found' };
        const dst = findProject(d, targetPid);
        if (!dst) return { ok: false, error: 'destination_not_found' };
        const s = d.sessions[sid];
        if (!s || sessionProject(s) !== pid) return { ok: false, error: 'session_not_found' };
        if (busy.has(sid)) return { ok: false, error: 'session_busy' };
        const cwdChanged = !samePath(src.cwd, dst.cwd);
        store.update((dd) => {
          const ss = dd.sessions[sid];
          if (!ss) return;
          ss.projectId = targetPid;
          ss.updatedAt = Date.now();
          if (cwdChanged) {
            // The CLI session id belongs to the old working folder.
            ss.cliSessionId = null;
            ss.resumeCwd = null;
            ss.contextTokens = null;
            ss.handoffAfterMove = true;
          }
        });
        if (lastActiveSid === sid) lastActiveProjectId = targetPid;
        return { ok: true, moved: true, sessionId: sid, sourceProjectId: pid, targetProjectId: targetPid, sourceRetained: false, verified: true };
      }
      if (action === 'prompt') {
        const text = typeof body.text === 'string' ? body.text : '';
        const attList = Array.isArray(body.attachments) ? body.attachments : [];
        if (!text.trim() && !attList.length) return { ok: false, error: 'text_required' };
        if (!sid) return { ok: false, error: 'sessionId_required' };
        if (text.length > 200000) return { ok: false, error: 'text_too_long' };
        if (!command) return { ok: false, error: `${id}_not_configured` };
        getSession(sid);
        // "/compact" (and other listed commands) typed as a message run as commands.
        if (!attList.length && slashOn) {
          const parsed = parseSlashText(text);
          if (parsed) {
            const cmd = findSlash(parsed.key);
            if (cmd && (cmd.id === 'rename' ? true : !parsed.args)) return runSlash(sid, cmd, parsed.args);
          }
        }
        const resolved = resolveAttachments(attList, sid);
        if (resolved.error) {
          const out = { ok: false, error: resolved.error };
          if (resolved.id) out.id = resolved.id;
          if (resolved.path) out.path = resolved.path;
          return out;
        }
        if (uploads) for (const upId of resolved.used) { try { uploads.remove(upId); } catch {} }
        const item = { id: newId(), text, attachments: resolved.files, createdAt: Date.now(), isSteering: false, kind: 'message' };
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

  if (slashOn) {
    adapter.slashCommands = async () => ({
      ok: true,
      supported: true,
      source: slash.liveCatalog && Array.isArray(liveSlashNames) ? 'cli' : 'static',
      commands: slashList().map(publicSlashCommand),
    });
  }

  if (typeof billing === 'function') {
    adapter.billing = (opts = {}) => billing(opts);
  }
  if (enableQueue) {
    adapter.queue = (pid, sid) => {
      const d = store.load();
      const proj = findProject(d, pid);
      if (!proj) throw adapterError(404, 'not_found', 'Project not found');
      const s = getSession(sid);
      if (sessionProject(s) !== proj.id) throw adapterError(404, 'not_found', 'Session not found');
      return { ok: true, projectId: pid, sessionId: sid, items: queueItems(s) };
    };
  }

  return adapter;
}
