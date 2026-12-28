/*
 * LM Studio Bionic adapter for PocketHarness.
 *
 * Exposes Bionic to the gateway: projects, sessions and transcripts from the
 * local SQLite stores (opened read-only — nothing is ever written into
 * Bionic's directories) and UI control through Bionic's local CDP port
 * (composer, model picker, approvals, new chat).
 *
 * This is the "rich" reference adapter: projects + sub-sessions + files +
 * approvals + model/reasoning picker.
 */

import fs from 'node:fs';
import path from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { adapterError } from './errors.mjs';
import { readHostFile } from '../hostfiles.mjs';

const TOOL_RESULT_TEXT_LIMIT = 12000;
const PARAMS_TEXT_LIMIT = 20000;
const PAGE_DEFAULT = 60;
const PAGE_MAX = 200;
const PAGE_HARD_RAW_CAP = 20000;
const STATUS_WALK_LIMIT = 400;
const WORKING_RECENCY_MS = 15 * 60 * 1000;

// ---------------------------------------------------------------------------
// Adapter state + caches
// ---------------------------------------------------------------------------

const state = {
  bionicHome: '',
  projectsRoot: '',
  cdp: null,
  control: null,
  uploads: null,
};

const SHELL_MODES = ['off', 'manualReview', 'autoReview', 'allowAll'];
const MAX_PROMPT_ATTACHMENTS = 8;
const MAX_PROMPT_ATTACHMENT_BYTES = 30 * 1024 * 1024;

// Built-in slash commands of Bionic 1.2.5 (the "/" menu in the composer).
// `keyword` is what the phone user types; the command itself runs through
// Bionic's own suggestions menu (the label is matched against a live option).
//   direct   — runs immediately (Compact, Archive, Fork)
//   dialog   — opens a dialog (Rename Session); works from the phone with text
//   card     — opens a wizard card in the composer on the PC (Code Review)
//   template — inserts a command chip into the composer on the PC (skills)
export const SLASH_COMMANDS = Object.freeze([
  { id: 'compact', keyword: '/compact', aliases: [], label: 'Compact', description: 'Summarize and replace older context', mode: 'direct' },
  { id: 'archive', keyword: '/archive', aliases: [], label: 'Archive', description: 'Archive this chat', mode: 'direct' },
  { id: 'fork', keyword: '/fork', aliases: [], label: 'Fork', description: 'Open a latest-point fork in the right split', mode: 'direct' },
  { id: 'code-review', keyword: '/review', aliases: ['/code-review'], label: 'Code Review', description: 'Review code changes', mode: 'card' },
  { id: 'rename', keyword: '/rename', aliases: [], label: 'Rename Session', description: 'Rename this session', mode: 'dialog', args: 'new name' },
  { id: 'create-skill', keyword: '/create-skill', aliases: [], label: 'Create Skill', description: 'Create reusable guidance to perform certain tasks', mode: 'template' },
  { id: 'install-skill', keyword: '/install-skill', aliases: [], label: 'Install Skill', description: 'Install a skill from a file, a folder, or a URL', mode: 'template' },
]);

export function slashSlug(s) {
  return String(s == null ? '' : s).trim().toLowerCase().replace(/^\/+/, '').replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '');
}

/** Parses "/compact" or "/rename New name" typed into the composer. */
export function parseSlashText(text) {
  const m = /^\/([a-zA-Z][a-zA-Z0-9-]*)(?:\s+([\s\S]*))?$/.exec(String(text == null ? '' : text).trim());
  if (!m) return null;
  return { key: m[1].toLowerCase(), args: (m[2] || '').trim() };
}

/** Finds a built-in slash command by id, keyword ("/compact"), alias or label ("Compact"). */
export function findSlashCommand(value) {
  const raw = String(value == null ? '' : value).trim();
  if (!raw) return null;
  const key = slashSlug(raw);
  const label = raw.replace(/^\/+/, '').replace(/\s+/g, ' ').trim().toLowerCase();
  for (const c of SLASH_COMMANDS) {
    if (c.id === key || slashSlug(c.label) === key || c.label.toLowerCase() === label) return c;
    if (slashSlug(c.keyword) === key) return c;
    if ((c.aliases || []).some((a) => slashSlug(a) === key)) return c;
  }
  return null;
}

function publicSlashCommand(c) {
  return { id: c.id, keyword: c.keyword, aliases: [...(c.aliases || [])], label: c.label, description: c.description, mode: c.mode, args: c.args || '' };
}
const projectCache = new Map(); // projectId -> { id, dir, db, project, stmts }
const inspectCache = new Map(); // `${pid}:${sid}` -> { updatedAt, head, info }
const totalEntriesCache = new Map(); // `${pid}:${sid}:${head}` -> { at, count }

// ---------------------------------------------------------------------------
// Small helpers
// ---------------------------------------------------------------------------

function safeJson(s) {
  try { return JSON.parse(s); } catch { return null; }
}

function collapseWs(s) {
  return String(s == null ? '' : s).replace(/\s+/g, ' ').trim();
}

function truncate(s, max) {
  if (s == null) return '';
  s = String(s);
  return s.length > max ? s.slice(0, max) : s;
}

function escapeRe(s) {
  return String(s).replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

function formatBytes(n) {
  if (n == null || !Number.isFinite(n)) return '';
  if (n < 1024) return `${n} B`;
  if (n < 1024 * 1024) return `${(n / 1024).toFixed(1)} KB`;
  return `${(n / 1024 / 1024).toFixed(1)} MB`;
}

// ---------------------------------------------------------------------------
// File store: base64 sha256 -> base32 store key -> path <key[0..2]>/<key[2..]>
// ---------------------------------------------------------------------------

const B32 = 'abcdefghijklmnopqrstuvwxyz234567';

function storeKeyFromSha(shaB64) {
  if (typeof shaB64 !== 'string' || !shaB64) return null;
  let buf;
  try { buf = Buffer.from(shaB64, 'base64'); } catch { return null; }
  if (buf.length !== 32) return null;
  let out = '', bits = 0, val = 0;
  for (const b of buf) {
    val = ((val << 8) | b);
    bits += 8;
    while (bits >= 5) {
      out += B32[(val >>> (bits - 5)) & 31];
      bits -= 5;
    }
  }
  if (bits > 0) out += B32[(val << (5 - bits)) & 31];
  return out;
}

function fileUrl(pid, key) {
  return key ? `/api/projects/${encodeURIComponent(pid)}/files/${key}` : null;
}

// ---------------------------------------------------------------------------
// Billing / usage limits
// ---------------------------------------------------------------------------

function microString(v) {
  if (typeof v === 'string' && /^-?\d+$/.test(v)) return v;
  if (typeof v === 'number' && Number.isFinite(v)) return String(Math.round(v));
  return null;
}

/**
 * Normalises the cloud account cache Bionic keeps in
 * <bionicHome>/apps/bionic/.internal/cloud-account.json into the small
 * payload the phone needs: the plan and the usage limit windows. Account
 * identifiers and anything secret are dropped.
 */
export function billingPayload(raw) {
  const p = raw && typeof raw === 'object' ? raw.payload : null;
  if (!p || typeof p !== 'object') return { ok: true, supported: true, available: false, limits: [] };
  const labels = new Map();
  for (const m of Array.isArray(p.models) ? p.models : []) {
    if (m && typeof m === 'object' && typeof m.modelIdentifier === 'string' && typeof m.label === 'string') {
      labels.set(m.modelIdentifier, m.label);
    }
  }
  const windowOf = (w) => {
    if (!w || typeof w !== 'object') return null;
    const bp = Number(w.remainingBasisPoints);
    return {
      limitMicrocredits: microString(w.limitMicrocredits),
      remainingMicrocredits: microString(w.remainingMicrocredits),
      remainingBasisPoints: Number.isFinite(bp) ? Math.max(0, Math.min(10000, Math.round(bp))) : 0,
      resetsAtIso: typeof w.resetsAtIso === 'string' ? w.resetsAtIso : null,
      canFundNextRequest: w.canFundNextRequest !== false,
    };
  };
  const limits = [];
  for (const l of Array.isArray(p.limits) ? p.limits : []) {
    if (!l || typeof l !== 'object') continue;
    const weekly = windowOf(l.weekly);
    const fiveHour = windowOf(l.fiveHour);
    if (!weekly && !fiveHour) continue;
    const mid = typeof l.modelIdentifier === 'string' ? l.modelIdentifier : null;
    limits.push({
      category: typeof l.category === 'string' ? l.category : null,
      modelIdentifier: mid,
      modelLabel: mid ? (labels.get(mid) || mid) : null,
      ...(weekly ? { weekly } : {}),
      ...(fiveHour ? { fiveHour } : {}),
    });
  }
  const plan = p.plan && typeof p.plan === 'object' && typeof p.plan.name === 'string'
    ? { name: p.plan.name, monthlyPriceMicrodollars: microString(p.plan.monthlyPriceMicrodollars) }
    : null;
  const ctx = raw.billingContext && typeof raw.billingContext === 'object' ? raw.billingContext : null;
  const account = ctx
    ? {
        type: ctx.type === 'organization' ? 'organization' : 'personal',
        organization: typeof ctx.organizationUserName === 'string' ? ctx.organizationUserName : null,
      }
    : null;
  return {
    ok: true,
    supported: true,
    available: true,
    generatedAtIso: typeof p.generatedAtIso === 'string' ? p.generatedAtIso : null,
    account,
    plan,
    limits,
  };
}

// ---------------------------------------------------------------------------
// Bionic entry -> human text helpers
// ---------------------------------------------------------------------------

// Formats Bionic's preview descriptor tokens (the same token format LM Studio's
// UI uses to render sentences like "Read 57 lines in capture.gd").
function argText(name, values, partValues) {
  const pv = partValues ? partValues[name] : null;
  if (pv && typeof pv === 'object') {
    if (typeof pv.text === 'string') return pv.text;
    if (pv.value != null) return String(pv.value);
  }
  const v = values ? values[name] : null;
  if (v == null) return '';
  if (typeof v === 'object') return v.text != null ? String(v.text) : JSON.stringify(v);
  return String(v);
}

// Token types used by the descriptor (react-intl-ish):
//   0 literal text, 1 argument, 6 plural, 7 plural value, 8 highlighted tag
function fmtTokens(tokens, values = {}, partValues = {}, pluralValue = null) {
  let out = '';
  for (const t of tokens || []) {
    if (t == null) continue;
    switch (t.type) {
      case 0: out += t.value == null ? '' : String(t.value); break;
      case 1: out += argText(t.value, values, partValues); break;
      case 6: {
        const n = values ? values[t.value] : null;
        const opt = n === 1 ? (t.options && (t.options.one || t.options.other)) : (t.options && t.options.other);
        out += fmtTokens(opt ? opt.value : [], values, partValues, n);
        break;
      }
      case 7: out += pluralValue == null ? '' : String(pluralValue); break;
      case 8: out += fmtTokens(t.children, values, partValues, pluralValue); break;
      default: break;
    }
  }
  return out;
}

// Plain token arrays (elicitation titles / slash-command display):
// [{type:'text',text:'...'}, {type:'path',text:'...'}, ...]
function tokensPlain(tokens) {
  if (!Array.isArray(tokens)) return '';
  let out = '';
  for (const t of tokens) {
    if (t == null) continue;
    if (typeof t === 'string') { out += t; continue; }
    switch (t.type) {
      case 'text':
      case 'path':
      case 'code':
      case 'highlighted':
        if (Array.isArray(t.children)) out += tokensPlain(t.children);
        out += (t.text != null ? String(t.text) : (t.value != null ? String(t.value) : ''));
        break;
      default:
        out += (t.text != null ? String(t.text) : (t.value != null ? String(t.value) : ''));
        break;
    }
  }
  return collapseWs(out);
}

// Handles every text shape Bionic uses in entries: a localizableMessage
// ({descriptor, values?} + partValues), a plain token array, or a string.
function prettyText(v) {
  if (v == null) return '';
  if (typeof v === 'string') return collapseWs(v);
  if (Array.isArray(v)) return tokensPlain(v);
  if (v.localizableMessage) {
    const lm = v.localizableMessage;
    if (lm.descriptor && Array.isArray(lm.descriptor.defaultMessage)) {
      const s = collapseWs(fmtTokens(lm.descriptor.defaultMessage, lm.values || {}, v.partValues || {}));
      if (s) return s;
    }
  }
  if (v.descriptor && Array.isArray(v.descriptor.defaultMessage)) {
    const s = collapseWs(fmtTokens(v.descriptor.defaultMessage, v.values || {}, v.partValues || {}));
    if (s) return s;
  }
  if (typeof v.text === 'string' && v.text.trim()) return collapseWs(v.text);
  return '';
}

function titleFromPreview(preview) {
  if (!preview || typeof preview !== 'object') return null;
  const s = prettyText(preview);
  return s || null;
}

// Parses XML-ish blocks that Bionic injects into user text parts and turns
// them into compact "chips" instead of raw tags (same idea as the desktop UI).
function tag(inner, name) {
  const re = new RegExp(`<${escapeRe(name)}>([\\s\\S]*?)<\\/${escapeRe(name)}>`);
  const m = re.exec(inner || '');
  return m ? m[1].trim() : null;
}

const ENV_RE = /<environment>[\s\S]*?<\/environment>/g;
const FILE_PATH_RE = /<file-path>([\s\S]*?)<\/file-path>/g;
const USER_ATTACH_RE = /<user-attachment>([\s\S]*?)<\/user-attachment>/g;
const SKILL_RE = /<skill>([\s\S]*?)<\/skill>/g;
const SKILL_CONTENT_RE = /<content>[\s\S]*?<\/content>/g;

function parseUserText(text) {
  if (!text) return { text: '', chips: [] };
  let rest = String(text).replace(ENV_RE, '');
  const chips = [];
  rest = rest.replace(FILE_PATH_RE, (_, inner) => {
    const p = tag(inner, 'path');
    if (p) chips.push({ kind: 'path', path: p, entryType: tag(inner, 'kind') || 'file' });
    return '';
  });
  rest = rest.replace(USER_ATTACH_RE, (_, inner) => {
    const name = tag(inner, 'name');
    const sz = Number(tag(inner, 'size-bytes'));
    chips.push({
      kind: 'attachment',
      name: name || 'file',
      size: Number.isFinite(sz) ? sz : null,
      path: tag(inner, 'path'),
      identifier: tag(inner, 'identifier'),
    });
    return '';
  });
  rest = rest.replace(SKILL_RE, (_, inner) => {
    const naked = inner.replace(SKILL_CONTENT_RE, '');
    chips.push({
      kind: 'skill',
      name: tag(naked, 'name'),
      description: tag(naked, 'description'),
      path: tag(naked, 'path'),
    });
    return '';
  });
  rest = rest.replace(/[ \t]+\n/g, '\n').replace(/\n{3,}/g, '\n\n').trim();
  return { text: rest, chips };
}

function stripMarkdown(md) {
  return collapseWs(String(md || '')
    .replace(/```[\s\S]*?```/g, ' ')
    .replace(/`([^`]*)`/g, '$1')
    .replace(/!\[[^\]]*\]\([^)]*\)/g, ' ')
    .replace(/\[([^\]]*)\]\([^)]*\)/g, '$1')
    .replace(/[*_#>~|]+/g, ' '));
}

function imageObj(pid, part) {
  const key = storeKeyFromSha(part.fileSha256Base64);
  return {
    storeKey: key,
    url: fileUrl(pid, key),
    name: part.fileName || null,
    mime: part.mimeType || null,
    width: part.widthPx || null,
    height: part.heightPx || null,
  };
}

function fallbackToolTitle(part) {
  const params = part.parameters || {};
  const first = params.path || params.file_path || params.command || params.pattern || params.query || params.url || params.objective || params.mcp_name || '';
  const name = String(part.name || 'tool').replace(/_/g, ' ');
  const s = collapseWs(`${name}${first ? ' ' + String(first) : ''}`);
  return s.length > 120 ? s.slice(0, 117) + '…' : s;
}

function toolCallObj(part) {
  return {
    id: part.uniqueToolCallId || null,
    name: part.name || null,
    title: titleFromPreview(part.details && part.details.previewContent) || fallbackToolTitle(part),
    paramsText: truncate(part.parametersText || (part.parameters ? JSON.stringify(part.parameters) : ''), PARAMS_TEXT_LIMIT),
    result: null,
  };
}

function toolResultObj(pid, part) {
  const details = part.details || {};
  const texts = [];
  const images = [];
  for (const r of part.result || []) {
    if (!r) continue;
    if (r.type === 'text') texts.push(r.text == null ? '' : String(r.text));
    else if (r.type === 'image') images.push(imageObj(pid, r));
  }
  let text = texts.join('\n');
  const textChars = text.length;
  let textTruncated = false;
  if (text.length > TOOL_RESULT_TEXT_LIMIT) {
    text = text.slice(0, TOOL_RESULT_TEXT_LIMIT);
    textTruncated = true;
  }
  let fileChanged = null;
  const pa = details.presentAs;
  if (pa && pa.type === 'fileChanged') {
    // Bionic keeps the actual edit as from/to snippets per change; pass a
    // bounded copy so the phone can draw a real +/- diff instead of just counts.
    const changes = [];
    for (const c of (Array.isArray(pa.changes) ? pa.changes : []).slice(0, 24)) {
      const from = c && c.from && typeof c.from.text === 'string' ? c.from.text : '';
      const to = c && c.to && typeof c.to.text === 'string' ? c.to.text : '';
      if (!from && !to) continue;
      changes.push({
        from: from.slice(0, 12000),
        to: to.slice(0, 12000),
        fromTruncated: from.length > 12000,
        toTruncated: to.length > 12000,
        fromLine: c.from && Number.isFinite(c.from.lineOffset) ? c.from.lineOffset : null,
        toLine: c.to && Number.isFinite(c.to.lineOffset) ? c.to.lineOffset : null,
      });
    }
    fileChanged = {
      path: pa.filePath || null,
      added: pa.added == null ? null : pa.added,
      removed: pa.removed == null ? null : pa.removed,
      changes,
      changesTruncated: Array.isArray(pa.changes) && pa.changes.length > changes.length,
    };
  }
  return {
    id: part.uniqueToolCallId || null,
    title: titleFromPreview(details.previewContent) || null,
    isError: !!details.isError,
    text,
    textChars,
    textTruncated,
    images,
    fileChanged,
  };
}

function userBlock(pid, ej) {
  if (ej.hidden) return null;
  const parts = (ej.message && ej.message.parts) || [];
  const chips = [];
  const images = [];
  const textParts = [];
  for (const p of parts) {
    if (!p) continue;
    if (p.type === 'text') {
      const pu = parseUserText(p.text || '');
      if (pu.text) textParts.push(pu.text);
      for (const c of pu.chips) chips.push(c);
    } else if (p.type === 'fileAttachment') {
      const key = storeKeyFromSha(p.fileSha256Base64);
      chips.push({
        kind: 'attachment',
        name: p.fileName || 'file',
        size: p.fileSizeBytes == null ? null : p.fileSizeBytes,
        storeKey: key,
        url: fileUrl(pid, key),
      });
    } else if (p.type === 'pathReference') {
      chips.push({ kind: 'path', path: p.path || '', entryType: p.initialKind || 'file' });
    } else if (p.type === 'resource') {
      chips.push({ kind: 'resource', name: p.name || '', description: p.description || '', moduleIdentifier: p.moduleIdentifier || '' });
    } else if (p.type === 'image') {
      images.push(imageObj(pid, p));
    }
  }
  const text = textParts.join('\n').trim();
  if (!text && chips.length === 0 && images.length === 0) return null;
  return {
    kind: 'user',
    id: ej.id,
    ts: ej.createdTimestamp || null,
    text,
    chips,
    images,
  };
}

function assistantBlock(pid, ej) {
  if (ej.hidden) return null;
  const parts = (ej.message && ej.message.parts) || [];
  const segments = [];
  for (const p of parts) {
    if (!p) continue;
    if (p.type === 'reasoning') {
      if (p.text) segments.push({ type: 'reasoning', text: p.text });
    } else if (p.type === 'text') {
      if (p.text) segments.push({ type: 'text', text: p.text });
    } else if (p.type === 'toolCallRequest') {
      segments.push({ type: 'toolCall', call: toolCallObj(p) });
    }
  }
  if (segments.length === 0) return null;
  return { kind: 'assistant', id: ej.id, ts: ej.createdTimestamp || null, segments };
}

function elicitationBlock(ej) {
  const steps = (ej.steps || []).map((st) => ({
    question: prettyText(st.question),
    choices: (st.choices || []).map((c) => ({ value: c.value, label: prettyText(c.label) || String(c.value) })),
  }));
  return {
    kind: 'elicitation',
    id: ej.id,
    ts: ej.createdTimestamp || null,
    requestId: ej.requestId || null,
    title: prettyText(ej.title),
    description: prettyText(ej.description),
    steps,
    answers: null,
  };
}

function applyAnswers(block, answers) {
  if (!Array.isArray(answers)) return;
  const out = [];
  for (const a of answers) {
    if (!a) continue;
    let label = a.value == null ? '' : String(a.value);
    for (const st of block.steps || []) {
      for (const ch of st.choices || []) {
        if (ch.value === a.value) label = ch.label || label;
      }
    }
    out.push({ value: a.value, label });
  }
  block.answers = out;
}

// ---------------------------------------------------------------------------
// Project DB access
// ---------------------------------------------------------------------------

function listProjectIds() {
  let ents = [];
  try { ents = fs.readdirSync(state.projectsRoot, { withFileTypes: true }); } catch { return []; }
  return ents
    .filter((e) => e.isDirectory())
    .map((e) => e.name)
    .filter((n) => /^[0-9a-f-]{8,64}$/i.test(n))
    // Partial deletes and leftover folders have no project.json: skip them so
    // Bionic's leftovers never show up as fake projects in the phone list.
    .filter((n) => { try { return fs.existsSync(path.join(state.projectsRoot, n, 'project.json')); } catch { return false; } });
}

function openProject(pid) {
  if (typeof pid !== 'string' || !/^[0-9a-f-]{8,64}$/i.test(pid)) return null;
  const cached = projectCache.get(pid);
  if (cached) return cached;
  const dir = path.join(state.projectsRoot, pid);
  const dbPath = path.join(dir, '.internal', 'ng-sessions.sqlite');
  if (!fs.existsSync(dbPath)) return null;
  let db;
  try {
    db = new DatabaseSync(dbPath, { readOnly: true });
    db.exec('PRAGMA busy_timeout = 3000');
  } catch (e) {
    console.error(`failed to open ${dbPath}: ${e.message}`);
    return null;
  }
  let projectJson = { name: pid, projectType: 'regular' };
  try { projectJson = JSON.parse(fs.readFileSync(path.join(dir, 'project.json'), 'utf8')); } catch {}
  const proj = { id: pid, dir, db, project: projectJson, stmts: new Map() };
  projectCache.set(pid, proj);
  return proj;
}

function stmt(proj, sql) {
  let s = proj.stmts.get(sql);
  if (!s) {
    s = proj.db.prepare(sql);
    proj.stmts.set(sql, s);
  }
  return s;
}

function deleteProjectFromCache(pid) {
  const cached = projectCache.get(pid);
  if (cached) {
    try { cached.db.close(); } catch {}
    projectCache.delete(pid);
  }
}

// ---------------------------------------------------------------------------
// Session metadata
// ---------------------------------------------------------------------------

function parseModel(sj) {
  const ms = (sj && sj.modelSpecifier) || {};
  let raw = '';
  if (ms.type === 'cloudInference') raw = ms.model || '';
  else if (ms.type === 'indexed') raw = ms.indexedModelIdentifier || '';
  else if (ms.model) raw = ms.model;
  else if (ms.identifier) raw = ms.identifier;
  const display = raw ? String(raw).split('/').pop() : '';
  return { model: raw || null, modelDisplay: display || null };
}

// Shell command approval mode of a session (Bionic default: autoReview).
function draftShellMode(sj) {
  const m = sj && sj.sessionConfig && sj.sessionConfig.shellMode;
  return SHELL_MODES.includes(m) ? m : 'autoReview';
}

// Plain text of a TipTap/ProseMirror draft document (queued turns, drafts).
function draftText(draft) {
  if (!draft || typeof draft !== 'object') return '';
  const inline = (node) => {
    if (!node || typeof node !== 'object') return '';
    if (node.type === 'text') return String(node.text == null ? '' : node.text);
    if (node.type === 'hardBreak') return '\n';
    if (Array.isArray(node.content)) return node.content.map(inline).join('');
    return '';
  };
  const blocks = Array.isArray(draft.content) ? draft.content : [];
  return blocks
    .map((b) => inline(b).replace(/[ \t]+$/gm, ''))
    .join('\n')
    .replace(/\n{3,}/g, '\n\n')
    .trim();
}

// Number of non-text inline attachments (files, images) inside a draft.
function draftAttachmentCount(draft) {
  let n = 0;
  const walk = (node) => {
    if (!node || typeof node !== 'object') return;
    if (typeof node.type === 'string' && /Attachment|Image/.test(node.type)) n++;
    if (Array.isArray(node.content)) node.content.forEach(walk);
  };
  walk(draft);
  return n;
}

function baseSessionMeta(row) {
  const sj = safeJson(row.session_json) || {};
  const model = parseModel(sj);
  return {
    id: row.session_id,
    title: row.session_name || row.suggested_session_name || null,
    explicitName: !!row.session_name,
    updatedAt: row.updated_timestamp,
    isTransient: !!row.is_transient,
    isTemporary: !!row.is_temporary,
    parentSessionId: row.parent_session_id || null,
    companionSessionAs: row.companion_session_as || null,
    hasUnread: !!row.has_unread,
    queuedCount: Array.isArray(sj.queuedUserTurns) ? sj.queuedUserTurns.length : 0,
    shellMode: draftShellMode(sj),
    model: model.model,
    modelDisplay: model.modelDisplay,
    reasoning: (sj.inferenceConfig && sj.inferenceConfig.reasoningLevel) || null,
    contextTokens: (sj.contextEstimation && sj.contextEstimation.total) || null,
    workingDirectory: (sj.sessionParams && sj.sessionParams.working_directory) || null,
    programId: sj.programId || null,
  };
}

// Walks the newest entries of the session to figure out: status, short preview,
// first visible user text (for sessions without a name).
function inspectChain(proj, session) {
  const res = { status: 'idle', preview: null, firstUserText: null, headType: null };
  if (!session.committed_head_entry_id) return res;
  const getStmt = stmt(proj, 'SELECT id, previous_id, entry_json FROM chat_entries WHERE id = ?');
  let cursor = session.committed_head_entry_id;
  const seen = new Set();
  const responses = new Set();
  let pendingElicit = false;
  let i = 0;
  while (cursor && !seen.has(cursor) && i < STATUS_WALK_LIMIT) {
    seen.add(cursor);
    i++;
    const row = getStmt.get(cursor);
    if (!row) break;
    const ej = safeJson(row.entry_json);
    if (ej) {
      if (i === 1) res.headType = ej.type + (ej.message && ej.message.role ? '/' + ej.message.role : '');
      if (ej.type === 'elicitationResponse') {
        if (ej.requestId) responses.add(ej.requestId);
      } else if (ej.type === 'elicitationRequest') {
        if (!ej.requestId || !responses.has(ej.requestId)) pendingElicit = true;
      } else if (ej.type === 'message' && ej.message) {
        if (ej.message.role === 'user') {
          if (!res.firstUserText && !ej.hidden) {
            const b = userBlock(proj.id, ej);
            if (b && b.text) res.firstUserText = collapseWs(b.text);
          }
          // Reached the start of the current turn; older entries cannot change
          // the status/preview and are not needed for the title fallback.
          break;
        }
        if (ej.message.role === 'assistant' && !res.preview && !ej.hidden) {
          for (const p of ej.message.parts || []) {
            if (p && p.type === 'text' && p.text && p.text.trim()) {
              const s = stripMarkdown(p.text);
              if (s) { res.preview = s.length > 160 ? s.slice(0, 157) + '…' : s; break; }
            }
          }
        }
      }
    }
    cursor = row.previous_id;
  }
  if (pendingElicit) {
    res.status = 'awaiting_approval';
  } else {
    const ht = res.headType || '';
    const terminal = ht === 'forkPoint' || ht === 'interrupted' || ht === 'error' || ht.startsWith('turnSummary');
    const recent = Date.now() - session.updated_timestamp < WORKING_RECENCY_MS;
    res.status = !terminal && recent ? 'working' : 'idle';
  }
  return res;
}

function enrichSession(proj, row) {
  // Fields from session_json (model, reasoning, queued turns, ...) are read
  // fresh every time: Bionic can change them (e.g. model switch) without
  // bumping updated_timestamp. Only the chain walk is cached, keyed by
  // head + updated timestamp.
  const meta = baseSessionMeta(row);
  const cacheKey = `${proj.id}:${row.session_id}`;
  const cached = inspectCache.get(cacheKey);
  let info = cached && cached.updatedAt === row.updated_timestamp && cached.head === row.committed_head_entry_id ? cached.info : null;
  if (!info) {
    info = inspectChain(proj, row);
    inspectCache.set(cacheKey, { updatedAt: row.updated_timestamp, head: row.committed_head_entry_id, info });
    if (inspectCache.size > 500) {
      const first = inspectCache.keys().next().value;
      inspectCache.delete(first);
    }
  }
  meta.status = info.status;
  meta.headType = info.headType;
  meta.preview = info.preview;
  if (!meta.title) {
    const ft = info.firstUserText ? (info.firstUserText.length > 60 ? info.firstUserText.slice(0, 57) + '…' : info.firstUserText) : null;
    meta.title = ft || 'New chat';
  }
  return meta;
}

function listSessionRows(proj, includeTransient) {
  const sql = includeTransient
    ? 'SELECT session_id, session_name, suggested_session_name, committed_head_entry_id, session_json, updated_timestamp, is_transient, is_temporary, parent_session_id, companion_session_as, has_unread FROM sessions ORDER BY updated_timestamp DESC'
    : 'SELECT session_id, session_name, suggested_session_name, committed_head_entry_id, session_json, updated_timestamp, is_transient, is_temporary, parent_session_id, companion_session_as, has_unread FROM sessions WHERE is_transient = 0 ORDER BY updated_timestamp DESC';
  return stmt(proj, sql).all();
}

function sessionsPayload(proj, includeTransient) {
  const rows = listSessionRows(proj, true);
  const children = new Map();
  for (const r of rows) {
    if (r.parent_session_id) children.set(r.parent_session_id, (children.get(r.parent_session_id) || 0) + 1);
  }
  const all = rows.map((r) => {
    const m = enrichSession(proj, r);
    m.childrenCount = children.get(r.session_id) || 0;
    return m;
  });
  const sessions = includeTransient ? all : all.filter((s) => !s.isTransient);
  return {
    project: { id: proj.id, name: proj.project.name || proj.id, projectType: proj.project.projectType || 'regular' },
    counts: {
      main: all.filter((s) => !s.isTransient).length,
      transient: all.filter((s) => s.isTransient).length,
    },
    sessions,
  };
}

function projectsPayload() {
  const ids = listProjectIds();
  const out = [];
  for (const pid of ids) {
    const proj = openProject(pid);
    if (!proj) continue;
    let counts = { main: 0, transient: 0, lastActivity: 0 };
    try {
      const row = stmt(proj, 'SELECT COUNT(*) AS total, SUM(CASE WHEN is_transient = 0 THEN 1 ELSE 0 END) AS mainCount, MAX(updated_timestamp) AS lastActivity FROM sessions').get();
      counts = { main: Number(row.mainCount || 0), transient: Number(row.total || 0) - Number(row.mainCount || 0), lastActivity: Number(row.lastActivity || 0) };
    } catch (e) {
      console.error(`project ${pid}: ${e.message}`);
      continue;
    }
    out.push({
      id: pid,
      name: proj.project.name || pid,
      projectType: proj.project.projectType || 'regular',
      sessionCount: counts.main,
      subSessionCount: counts.transient,
      totalSessions: counts.main + counts.transient,
      lastActivity: counts.lastActivity || null,
    });
  }
  out.sort((a, b) => (b.lastActivity || 0) - (a.lastActivity || 0));
  return { projects: out };
}

// ---------------------------------------------------------------------------
// Transcript pages
// ---------------------------------------------------------------------------

function sessionTotalEntries(proj, sid, head) {
  if (!head) return 0;
  const key = `${proj.id}:${sid}:${head}`;
  const cached = totalEntriesCache.get(key);
  if (cached) return cached.count;
  let count = 0;
  try {
    const row = stmt(proj,
      'WITH RECURSIVE chain(id, previous_id, depth) AS (' +
      ' SELECT id, previous_id, 0 FROM chat_entries WHERE id = ?' +
      ' UNION ALL' +
      ' SELECT c.id, c.previous_id, ch.depth + 1 FROM chat_entries c JOIN chain ch ON c.id = ch.previous_id WHERE ch.depth < 200000' +
      ') SELECT COUNT(*) AS c FROM chain'
    ).get(head);
    count = Number(row && row.c) || 0;
  } catch (e) {
    console.error(`totalEntries ${sid}: ${e.message}`);
  }
  totalEntriesCache.set(key, { at: Date.now(), count });
  if (totalEntriesCache.size > 300) {
    const first = totalEntriesCache.keys().next().value;
    totalEntriesCache.delete(first);
  }
  return count;
}

// Returns up to `limit` visible blocks, walking backwards from `before`
// (inclusive) or from the session head. Blocks are returned oldest -> newest.
// `nextOlder` is the entry id to pass as ?before= for the next older page.
function blocksPage(proj, session, { before, limit }) {
  const pid = proj.id;
  const getStmt = stmt(proj, 'SELECT id, previous_id, entry_json FROM chat_entries WHERE id = ?');
  const collected = []; // newest -> oldest
  const placeholders = new Map(); // uniqueToolCallId -> placeholder block
  const responses = new Map(); // requestId -> answers
  let cursor = before || session.committed_head_entry_id;
  const seen = new Set();
  let raw = 0;
  let visible = 0;
  let lastWasUser = false;

  while (cursor && !seen.has(cursor) && raw < PAGE_HARD_RAW_CAP) {
    seen.add(cursor);
    raw++;
    const row = getStmt.get(cursor);
    if (!row) { cursor = null; break; }
    const ej = safeJson(row.entry_json);
    if (ej) {
      const t = ej.type;
      if (t === 'message' && ej.message) {
        const role = ej.message.role;
        if (role === 'user') {
          const b = userBlock(pid, ej);
          if (b) { collected.push(b); visible++; lastWasUser = true; } else { lastWasUser = false; }
        } else if (role === 'assistant') {
          const b = assistantBlock(pid, ej);
          if (b) {
            for (const seg of b.segments) {
              if (seg.type === 'toolCall' && seg.call.id) {
                const ph = placeholders.get(seg.call.id);
                if (ph && !ph.consumed) {
                  seg.call.result = ph.call;
                  ph.consumed = true;
                }
              }
            }
            collected.push(b);
            visible++;
          }
          lastWasUser = false;
        } else if (role === 'tool') {
          for (const part of ej.message.parts || []) {
            if (part && part.type === 'toolCallResult') {
              const call = toolResultObj(pid, part);
              const ph = { kind: 'toolResult', id: ej.id, ts: ej.createdTimestamp || null, call, consumed: false, _placeholder: true };
              collected.push(ph);
              if (call.id) placeholders.set(call.id, ph);
              visible++;
            }
          }
          lastWasUser = false;
        } else {
          lastWasUser = false;
        }
      } else if (t === 'elicitationRequest') {
        const block = elicitationBlock(ej);
        if (block.requestId && responses.has(block.requestId)) applyAnswers(block, responses.get(block.requestId));
        collected.push(block);
        visible++;
        lastWasUser = false;
      } else if (t === 'elicitationResponse') {
        if (ej.requestId) responses.set(ej.requestId, ej.answers || []);
      } else if (t === 'error') {
        collected.push({ kind: 'error', id: ej.id, message: ej.message || 'Error', critical: !!ej.critical, errorCode: ej.errorCode || null });
        visible++;
        lastWasUser = false;
      } else if (t === 'interrupted') {
        collected.push({ kind: 'interrupted', id: ej.id });
        visible++;
        lastWasUser = false;
      } else if (t === 'slashCommand') {
        collected.push({ kind: 'slashCommand', id: ej.id, text: tokensPlain(ej.display) || ej.slashCommandId || '' });
        visible++;
        lastWasUser = false;
      } else if (t === 'subSessionReference') {
        collected.push({
          kind: 'subSessionRef',
          id: ej.id,
          ts: ej.createdTimestamp || null,
          sessionId: ej.sessionId || null,
          title: ej.doneTitle || ej.workingTitle || 'Sub-session',
          workingTitle: ej.workingTitle || null,
          doneTitle: ej.doneTitle || null,
        });
        visible++;
        lastWasUser = false;
      } else if (t === 'turnSummary') {
        collected.push({ kind: 'turnSummary', id: ej.id, durationMs: ej.durationMs == null ? null : ej.durationMs });
        // not counted towards the page limit
      }
      // skipped entry types: stateChange, forkPoint, redirect, fileReference,
      // fileAttachment, resourceHold, companionSessionSyncPoint,
      // subSessionReferenceCutoff
    }
    cursor = row.previous_id;
    if (visible >= limit && lastWasUser) break;
    if (visible >= limit * 2) break;
  }

  const blocks = [];
  for (let i = collected.length - 1; i >= 0; i--) {
    const b = collected[i];
    if (b.kind === 'toolResult' && b._placeholder) {
      if (b.consumed) continue;
      blocks.push({ kind: 'toolResult', id: b.id, ts: b.ts, call: b.call });
    } else {
      blocks.push(b);
    }
  }
  return { blocks, nextOlder: cursor || null };
}

function sessionPayload(proj, sessionRow, { before, limit }) {
  const meta = enrichSession(proj, sessionRow);
  const headId = sessionRow.committed_head_entry_id || null;
  const page = blocksPage(proj, sessionRow, { before, limit });
  return {
    project: { id: proj.id, name: proj.project.name || proj.id, projectType: proj.project.projectType || 'regular' },
    session: meta,
    headEntryId: headId,
    totalEntries: sessionTotalEntries(proj, sessionRow.session_id, headId),
    blocks: page.blocks,
    nextOlder: page.nextOlder,
    generatedAt: Date.now(),
  };
}

// ---------------------------------------------------------------------------
// Remote control actions (CDP)
// ---------------------------------------------------------------------------

// Make sure the given session is the active composer in Bionic (no-op when already active).
async function ensureControlSession(control, pid, sid) {
  const st = await control.status();
  if (st && st.composer && st.composer.sessionId === sid) return { ok: true, alreadyActive: true };
  return await control.open(pid || '', sid);
}

// ---- Send queue (queued follow-up turns, stored by Bionic in session_json) ----

function openSessionRow(pid, sid) {
  const proj = openProject(pid);
  if (!proj) throw adapterError(404, 'not_found', 'Project not found');
  if (typeof sid !== 'string' || !/^[0-9a-f-]{8,64}$/i.test(sid)) throw adapterError(400, 'bad_request', 'Invalid session id');
  const row = stmt(proj, `SELECT ${SESSION_COLUMNS} FROM sessions WHERE session_id = ?`).get(sid);
  if (!row) throw adapterError(404, 'not_found', 'Session not found');
  return { proj, row };
}

function queueItemsFromRow(row) {
  const sj = safeJson(row.session_json) || {};
  const list = Array.isArray(sj.queuedUserTurns) ? sj.queuedUserTurns : [];
  const out = [];
  for (const q of list) {
    if (!q || typeof q !== 'object') continue;
    const id = String(q.queuedUserTurnId || '');
    if (!id) continue;
    const type = String(q.type || 'unknown');
    out.push({
      id,
      type,
      text: type === 'userMessage' ? draftText(q.draft) : '',
      createdAt: typeof q.createdTimestamp === 'number' ? q.createdTimestamp : null,
      scheduledForTimestamp: typeof q.scheduledForTimestamp === 'number' ? q.scheduledForTimestamp : null,
      isSteering: !!q.isSteering,
      attachments: draftAttachmentCount(q.draft),
    });
  }
  return out;
}

function readQueue(pid, sid) {
  try {
    const { row } = openSessionRow(pid, sid);
    return queueItemsFromRow(row);
  } catch {
    return [];
  }
}

function readShellMode(pid, sid) {
  try {
    const { row } = openSessionRow(pid, sid);
    return draftShellMode(safeJson(row.session_json) || {});
  } catch {
    return null;
  }
}

async function waitUntil(fn, timeoutMs = 3000, stepMs = 120) {
  const end = Date.now() + timeoutMs;
  for (;;) {
    const v = await fn();
    if (v) return v;
    if (Date.now() >= end) return null;
    await new Promise((r) => setTimeout(r, stepMs));
  }
}

// Position of the queued item among items with the same text (Bionic renders
// items by text, so duplicates are told apart by their order).
function queueOccurrence(items, index) {
  const it = items[index];
  let n = 0;
  for (let i = 0; i < index; i++) {
    if (items[i].text === it.text && items[i].attachments === it.attachments) n++;
  }
  return n;
}

// Reorders the unscheduled part of a queue: moves the item with id `qid` to
// `toIndex` (0-based) and returns the new array. Pure so it can be unit-tested.
export function reorderQueueItems(items, qid, toIndex) {
  const list = Array.isArray(items) ? items.slice() : [];
  const normal = list.filter((x) => !x.scheduledForTimestamp);
  const from = normal.findIndex((x) => x.id === qid);
  if (from < 0) return { ok: false, error: 'queue_item_gone' };
  const target = Math.max(0, Math.min(normal.length - 1, Number(toIndex) | 0));
  if (target === from) return { ok: true, changed: false, items: list, normal };
  const order = normal.slice();
  const [moved] = order.splice(from, 1);
  order.splice(target, 0, moved);
  return { ok: true, changed: true, items: list, normal, order, from, target };
}

// Turns prompt attachments into { name, mime, b64 } for the composer.
//   { id }                — a file from the user's storage (uploaded from the
//                           phone); removed from the store once the prompt is sent
//   { hostPath, name? }   — a file from the host's storage (on the PC's disk);
//                           read on every send and never removed
function resolvePromptAttachments(items) {
  const list = Array.isArray(items) ? items : [];
  if (list.length > MAX_PROMPT_ATTACHMENTS) return { error: 'too_many_attachments' };
  const files = [];
  let total = 0;
  const used = [];
  for (const a of list) {
    const hostPath = a && typeof a === 'object' && typeof a.hostPath === 'string' ? a.hostPath : '';
    if (hostPath) {
      const hf = readHostFile(hostPath);
      if (!hf.ok) return { error: hf.error, path: hostPath };
      total += hf.buffer.length;
      if (total > MAX_PROMPT_ATTACHMENT_BYTES) return { error: 'attachments_too_large' };
      files.push({ name: hf.name || 'file', mime: hf.mime || 'application/octet-stream', b64: hf.buffer.toString('base64') });
      continue;
    }
    const id = typeof a === 'string' ? a : (a && typeof a.id === 'string' ? a.id : '');
    const up = state.uploads && id ? state.uploads.get(id) : null;
    if (!up) return { error: 'attachment_not_found', id };
    let buf;
    try { buf = fs.readFileSync(up.path); } catch { return { error: 'attachment_missing', id }; }
    total += buf.length;
    if (total > MAX_PROMPT_ATTACHMENT_BYTES) return { error: 'attachments_too_large' };
    files.push({ name: up.name || 'file', mime: up.mime || 'application/octet-stream', b64: buf.toString('base64') });
    used.push(id);
  }
  return { files, used };
}

async function runControlAction(action, body) {
  const control = state.control;
  if (!control) return { ok: false, error: 'control_unavailable' };
  const pid = typeof body.projectId === 'string' ? body.projectId : '';
  const sid = typeof body.sessionId === 'string' ? body.sessionId : '';
  const pause = (ms) => new Promise((r) => setTimeout(r, ms));

  // Bionic can switch its active tab on its own (a working session may reclaim
  // focus when new entries arrive), so re-check right before acting.
  const ensureOpen = async () => {
    if (!sid) return { ok: false, error: 'sessionId_required' };
    const st = await control.status();
    if (st && st.composer && st.composer.sessionId === sid) return { ok: true };
    return await control.open(pid, sid);
  };

  if (action === 'open') {
    return await control.open(pid, sid);
  }

  // Runs a built-in Bionic slash command through its "/" suggestions menu.
  // Rename Session also fills the dialog; the other direct commands run on
  // the option click itself. Card/template commands open their UI on the PC.
  const runSlash = async (command, args) => {
    if (!command) return { ok: false, error: 'unknown_slash_command' };
    if (!sid) return { ok: false, error: 'sessionId_required' };
    const argText = typeof args === 'string' ? args.trim() : '';
    if (command.id === 'rename' && !argText) return { ok: false, error: 'text_required' };
    if (command.id !== 'rename' && argText) return { ok: false, error: 'unexpected_arguments', command: command.id };
    if (command.id === 'rename' && argText.length > 200) return { ok: false, error: 'text_too_long' };
    const eo = await ensureOpen();
    if (!eo.ok) return eo;
    const query = String(command.label || '').split(/\s+/)[0].toLowerCase();
    const r = await control.slashCommand(sid, command.label, query);
    if (!r.ok) return r;
    if (command.id === 'rename') {
      const fr = await control.fillRenameDialog(argText);
      if (!fr.ok) return fr;
      const verified = await waitUntil(() => {
        try { const { row } = openSessionRow(pid, sid); return row && row.session_name === argText ? true : null; } catch { return null; }
      }, 3000);
      return { ok: true, slashCommand: command.id, label: command.label, keyword: command.keyword, ui: 'dialog', closed: !!fr.closed, verified: !!verified };
    }
    return { ok: true, slashCommand: command.id, label: command.label, keyword: command.keyword, ui: r.ui, cleared: !!r.editorCleared };
  };

  if (action === 'slash_command') {
    const cmd = findSlashCommand(body.command || body.keyword || body.id || body.label || '');
    if (!cmd) return { ok: false, error: 'unknown_slash_command', command: String(body.command || '') };
    return await runSlash(cmd, typeof body.text === 'string' ? body.text : '');
  }

  if (action === 'prompt') {
    const text = typeof body.text === 'string' ? body.text : '';
    const attIds = Array.isArray(body.attachments) ? body.attachments : [];
    if (!text.trim() && attIds.length === 0) return { ok: false, error: 'text_required' };
    if (!sid) return { ok: false, error: 'sessionId_required' };
    if (text.length > 200000) return { ok: false, error: 'text_too_long' };
    // "/compact" and other built-in commands typed in the composer must run
    // as commands (via Bionic's "/" menu), not as a plain message to the model.
    if (!attIds.length) {
      const slash = parseSlashText(text);
      const cmd = slash ? findSlashCommand(slash.key) : null;
      if (cmd && (cmd.id === 'rename' ? true : !slash.args)) {
        return await runSlash(cmd, slash.args);
      }
    }
    const resolved = resolvePromptAttachments(attIds);
    if (resolved.error) return { ok: false, error: resolved.error, id: resolved.id, path: resolved.path };
    let last = null;
    for (let attempt = 0; attempt < 3; attempt++) {
      const eo = await ensureOpen();
      if (!eo.ok) return eo;
      const r = await control.prompt(sid, text, resolved.files);
      if (r.ok) {
        if (state.uploads) for (const id of resolved.used) state.uploads.remove(id);
        return r;
      }
      last = r;
      if (r.error !== 'wrong_active_session' && r.error !== 'active_changed_before_send' && r.error !== 'send_button_not_ready') return r;
      await pause(250);
    }
    return last || { ok: false, error: 'prompt_failed' };
  }

  if (action === 'interrupt') {
    if (sid) {
      const eo = await ensureOpen();
      if (!eo.ok) return eo;
    }
    return await control.interrupt();
  }

  if (action === 'model') {
    const name = typeof body.name === 'string' ? body.name : '';
    if (!name) return { ok: false, error: 'name_required' };
    if (sid) { const eo = await ensureOpen(); if (!eo.ok) return eo; }
    return await control.setModel(sid, name);
  }

  if (action === 'reasoning') {
    const level = typeof body.level === 'string' ? body.level : '';
    if (!level) return { ok: false, error: 'level_required' };
    if (sid) { const eo = await ensureOpen(); if (!eo.ok) return eo; }
    return await control.setReasoning(sid, level);
  }

  if (action === 'new_chat') {
    return await control.newChat();
  }

  // ---- Project management ----------------------------------------------------
  // Both go through Bionic's own host RPCs (the desktop UI uses the same ones):
  // moveSessionToProject copies the chat to the target project under a NEW
  // session id and removes the original, and createProject also opens the new
  // project in its own Bionic window on the PC.
  if (action === 'move_session') {
    const targetPid = typeof body.targetProjectId === 'string'
      ? body.targetProjectId
      : (typeof body.destinationProjectId === 'string' ? body.destinationProjectId : '');
    if (!pid) return { ok: false, error: 'projectId_required' };
    if (!sid) return { ok: false, error: 'sessionId_required' };
    if (!targetPid) return { ok: false, error: 'targetProjectId_required' };
    if (pid === targetPid) return { ok: false, error: 'same_project' };
    const src = openProject(pid);
    if (!src) return { ok: false, error: 'project_not_found' };
    if (!openProject(targetPid)) return { ok: false, error: 'destination_not_found' };
    try {
      const row = stmt(src, 'SELECT session_id FROM sessions WHERE session_id = ?').get(sid);
      if (!row) return { ok: false, error: 'session_not_found' };
    } catch { /* let Bionic report the real problem */ }
    const r = await control.moveSessionToProject(pid, sid, targetPid);
    if (!r || !r.ok) {
      const out = { ok: false, error: (r && r.error) || 'move_failed' };
      if (r && r.message) out.detail = r.message;
      return out;
    }
    const movedId = (r.result && r.result.sessionId) || sid;
    const retained = !!(r.result && r.result.sourceRetained);
    // Bionic returns after the copy; make sure the destination can already be
    // read by the gateway before telling the phone the move succeeded.
    const inDest = await waitUntil(() => {
      try {
        const proj = openProject(targetPid);
        return proj && stmt(proj, 'SELECT session_id FROM sessions WHERE session_id = ?').get(movedId);
      } catch { return null; }
    }, 8000);
    if (!inDest) {
      return { ok: false, error: 'move_failed', detail: 'the chat did not appear in the destination project' };
    }
    let sourceStillHas = retained;
    if (!retained) {
      const gone = await waitUntil(() => {
        try {
          const proj = openProject(pid);
          if (!proj) return true;
          return stmt(proj, 'SELECT session_id FROM sessions WHERE session_id = ?').get(sid) ? null : true;
        } catch { return true; }
      }, 5000);
      sourceStillHas = !gone;
    }
    return {
      ok: true,
      moved: true,
      sessionId: movedId,
      sourceProjectId: pid,
      targetProjectId: targetPid,
      sourceRetained: sourceStillHas,
      verified: true,
    };
  }

  if (action === 'create_project') {
    const name = typeof body.name === 'string' ? body.name.trim() : '';
    const wd = typeof body.workingDirectory === 'string' ? body.workingDirectory.trim() : '';
    if (!name) return { ok: false, error: 'name_required' };
    if (name.length > 120) return { ok: false, error: 'project_name_too_long' };
    if (wd.length > 1000) return { ok: false, error: 'text_too_long' };
    const r = await control.createProject(name, wd);
    if (!r || !r.ok) {
      const out = { ok: false, error: (r && r.error) || 'create_project_failed' };
      if (r && r.message) out.detail = r.message;
      return out;
    }
    const newPid = r.project && r.project.id;
    if (!newPid) return { ok: false, error: 'create_project_failed' };
    // Wait for Bionic to write the new project's folder (project.json + DB) so
    // the very next projects() call on the phone already lists it.
    const created = await waitUntil(() => {
      try {
        if (!fs.existsSync(path.join(state.projectsRoot, newPid, 'project.json'))) return null;
        return openProject(newPid) || null;
      } catch { return null; }
    }, 8000);
    if (!created) return { ok: false, error: 'create_project_failed', detail: 'the project folder did not appear on disk' };
    const proj = created;
    return {
      ok: true,
      project: {
        id: newPid,
        name: proj.project.name || (r.project && r.project.name) || name,
        projectType: proj.project.projectType || 'regular',
        sessionCount: 0,
        subSessionCount: 0,
        totalSessions: 0,
        shortIdentifier: (r.project && r.project.shortIdentifier) || '',
      },
    };
  }

  if (action === 'answer') {
    if (!sid) return { ok: false, error: 'sessionId_required' };
    const eo = await ensureOpen();
    if (!eo.ok) return eo;
    return await control.answer(sid, body.label, body.freeForm);
  }

  // ---- Send queue actions ----------------------------------------------------
  if (action === 'queue_move') {
    if (!sid) return { ok: false, error: 'sessionId_required' };
    const qid = typeof body.queuedUserTurnId === 'string' ? body.queuedUserTurnId : '';
    if (!qid) return { ok: false, error: 'queuedUserTurnId_required' };
    const items = readQueue(pid, sid);
    const plan = reorderQueueItems(items, qid, body.toIndex);
    if (!plan.ok) return plan;
    if (!plan.changed) return { ok: true, moved: false, index: plan.from };
    const normal = plan.normal;
    const order = plan.order;
    // Find the first position that actually changes: only that suffix has to
    // be removed and re-added through Bionic's own queue UI.
    let k = 0;
    while (k < normal.length && normal[k].id === order[k].id) k++;
    if (normal.slice(k).some((x) => x.attachments > 0)) return { ok: false, error: 'queue_move_attachments' };
    const eo = await ensureOpen();
    if (!eo.ok) return eo;
    const st = await control.status();
    const label = (st && st.composer && st.composer.primaryLabel) || '';
    if (!/queue/i.test(label)) return { ok: false, error: 'session_not_queueing', label };
    // Remove the changed suffix from the end so earlier occurrences stay stable.
    for (let i = normal.length - 1; i >= k; i--) {
      const cur = readQueue(pid, sid);
      const idx = cur.findIndex((x) => x.id === normal[i].id);
      if (idx < 0) continue;
      const r = await control.queueRemove(sid, cur[idx].text, queueOccurrence(cur, idx));
      if (!r.ok) return r;
      await waitUntil(() => !readQueue(pid, sid).some((x) => x.id === normal[i].id), 2500);
    }
    // Re-add the suffix in the wanted order; Bionic appends each queued turn.
    for (let i = k; i < order.length; i++) {
      const r = await control.prompt(sid, order[i].text);
      if (!r.ok || !r.queued) return { ok: false, error: 'queue_move_readd_failed', detail: r };
      const want = i - k + 1;
      await waitUntil(() => (readQueue(pid, sid).filter((x) => !x.scheduledForTimestamp).length >= (normal.length - (normal.length - k)) + want ? true : null), 2500);
      await pause(120);
    }
    const after = readQueue(pid, sid).filter((x) => !x.scheduledForTimestamp);
    const verified = after.length === order.length && after.every((x, i) => x.text === order[i].text);
    return { ok: true, moved: true, index: plan.target, verified };
  }

  if (action === 'queue_remove' || action === 'queue_edit' || action === 'queue_steer' || action === 'queue_send_now') {
    if (!sid) return { ok: false, error: 'sessionId_required' };
    const qid = typeof body.queuedUserTurnId === 'string' ? body.queuedUserTurnId : '';
    if (!qid) return { ok: false, error: 'queuedUserTurnId_required' };
    const items = readQueue(pid, sid);
    const idx = items.findIndex((x) => x.id === qid);
    if (idx < 0) return { ok: false, error: 'queue_item_gone' };
    const item = items[idx];
    const occ = queueOccurrence(items, idx);
    if (item.attachments > 0 && (action === 'queue_edit' || action === 'queue_send_now')) {
      return { ok: false, error: 'queue_item_has_attachments' };
    }

    if (action === 'queue_remove') {
      const eo = await ensureOpen();
      if (!eo.ok) return eo;
      const r = await control.queueRemove(sid, item.text, occ);
      if (!r.ok) return r;
      const verified = await waitUntil(() => !readQueue(pid, sid).some((x) => x.id === qid), 2500);
      return { ok: true, removed: true, verified: !!verified };
    }

    if (action === 'queue_steer') {
      const steering = body.steering === true;
      const eo = await ensureOpen();
      if (!eo.ok) return eo;
      const r = await control.queueSteer(sid, item.text, occ, steering);
      if (!r.ok) return r;
      const verified = await waitUntil(() => {
        const cur = readQueue(pid, sid).find((x) => x.id === qid);
        return cur && cur.isSteering === steering ? true : null;
      }, 2500);
      return { ok: true, steering, verified: !!verified };
    }

    if (action === 'queue_edit') {
      const newText = typeof body.text === 'string' ? body.text.trim() : '';
      if (!newText) return { ok: false, error: 'text_required' };
      if (newText.length > 200000) return { ok: false, error: 'text_too_long' };
      const eo = await ensureOpen();
      if (!eo.ok) return eo;
      const r = await control.queueEdit(sid, item.text, occ, newText);
      if (!r.ok) return r;
      const verified = await waitUntil(() => {
        const cur = readQueue(pid, sid).find((x) => x.id === qid);
        return cur && cur.text.trim() === newText ? true : null;
      }, 2500);
      return { ok: true, text: newText, verified: !!verified };
    }

    // queue_send_now: make this queued message the next turn. Bionic submits a
    // prompt immediately when the session is idle (even with a non-empty queue)
    // and drains the queue only after that turn, so the reliable order is:
    // interrupt a running turn -> submit the text as a prompt -> drop the stale
    // copy from the queue. Removing the head of the queue first is not safe:
    // after a queued item was edited, Bionic starts the edited item by itself
    // as soon as the head disappears.
    if (!item.text.trim()) return { ok: false, error: 'queue_item_empty' };
    const eo0 = await ensureOpen();
    if (!eo0.ok) return eo0;
    const st = await control.status();
    const label = st && st.composer ? st.composer.primaryLabel : '';
    if (label === 'Interrupt') {
      const ir = await control.interrupt();
      if (!ir.ok) return ir;
      const idle = await waitUntil(async () => {
        const s = await control.status();
        return s && s.composer && s.composer.primaryLabel === 'Send' ? true : null;
      }, 6000);
      if (!idle) return { ok: false, error: 'interrupt_timeout' };
    }
    // The queue may have drained on its own while the turn was finishing.
    const before = readQueue(pid, sid);
    const still = before.find((x) => x.id === qid);
    if (!still) return { ok: false, error: 'queue_item_gone' };
    let r = null;
    for (let attempt = 0; attempt < 3; attempt++) {
      const eo = await ensureOpen();
      if (!eo.ok) return eo;
      r = await control.prompt(sid, still.text, []);
      if (r.ok) break;
      if (r.error !== 'wrong_active_session' && r.error !== 'active_changed_before_send' && r.error !== 'send_button_not_ready') return r;
      await pause(250);
    }
    if (!r || !r.ok) return r || { ok: false, error: 'prompt_failed' };
    if (r.queued) {
      // The session became busy right before the click, so the text was
      // appended to the queue. Drop that fresh copy (the last one with this
      // text) to avoid a duplicate and report that nothing was sent now.
      const all = readQueue(pid, sid);
      const dups = all.filter((x) => x.id !== qid && x.text.trim() === still.text.trim());
      const dup = dups.length ? dups[dups.length - 1] : null;
      if (dup) {
        const di = all.findIndex((x) => x.id === dup.id);
        if (di >= 0) await control.queueRemove(sid, dup.text, queueOccurrence(all, di));
      }
      return { ok: false, error: 'session_became_busy', text: still.text };
    }
    // The prompt is running now; remove the original queue entry so it is not
    // delivered a second time, and confirm against the database.
    let removed = false;
    for (let attempt = 0; attempt < 2 && !removed; attempt++) {
      const cur = readQueue(pid, sid);
      const idx = cur.findIndex((x) => x.id === qid);
      if (idx < 0) { removed = true; break; }
      const rr = await control.queueRemove(sid, cur[idx].text, queueOccurrence(cur, idx));
      if (rr && rr.ok) removed = !!await waitUntil(() => !readQueue(pid, sid).some((x) => x.id === qid), 2500);
    }
    return { ok: true, sentNow: true, text: still.text, action: r.action, removed, warning: removed ? undefined : 'queue_copy_remains' };
  }

  // ---- Shell command approval mode ---------------------------------------------
  if (action === 'shell_mode') {
    const mode = typeof body.mode === 'string' ? body.mode : '';
    if (!SHELL_MODES.includes(mode)) return { ok: false, error: 'bad_shell_mode' };
    if (!sid) return { ok: false, error: 'sessionId_required' };
    const eo = await ensureOpen();
    if (!eo.ok) return eo;
    const r = await control.shellMode(sid, mode);
    if (!r.ok) return r;
    const verified = await waitUntil(() => (readShellMode(pid, sid) === mode ? mode : null), 3000);
    return { ok: true, mode, changed: !!r.changed, verified: !!verified, shellMode: readShellMode(pid, sid) };
  }

  return { ok: false, error: 'unknown_action' };
}

// ---------------------------------------------------------------------------
// File store (images / attachments from messages)
// ---------------------------------------------------------------------------

function sniffMime(buf) {
  if (buf.length >= 8 && buf[0] === 0x89 && buf[1] === 0x50 && buf[2] === 0x4e && buf[3] === 0x47) return 'image/png';
  if (buf.length >= 3 && buf[0] === 0xff && buf[1] === 0xd8 && buf[2] === 0xff) return 'image/jpeg';
  if (buf.length >= 6 && buf.subarray(0, 3).toString('latin1') === 'GIF') return 'image/gif';
  if (buf.length >= 12 && buf.subarray(0, 4).toString('latin1') === 'RIFF' && buf.subarray(8, 12).toString('latin1') === 'WEBP') return 'image/webp';
  return 'application/octet-stream';
}

function resolveFile(pid, key) {
  if (typeof key !== 'string' || !/^[a-z2-7]{4,64}$/.test(key)) throw adapterError(400, 'bad_request', 'Invalid file key');
  const proj = openProject(pid);
  if (!proj) throw adapterError(404, 'not_found', 'Project not found');
  const p = path.join(proj.dir, '.internal', 'files', key.slice(0, 2), key.slice(2));
  let fd;
  try {
    fd = fs.openSync(p, 'r');
  } catch {
    throw adapterError(404, 'not_found', 'File not found');
  }
  let stat;
  try { stat = fs.fstatSync(fd); } catch { try { fs.closeSync(fd); } catch {} throw adapterError(404, 'not_found', 'File not found'); }
  if (!stat.isFile()) { try { fs.closeSync(fd); } catch {} throw adapterError(404, 'not_found', 'File not found'); }
  const head = Buffer.alloc(16);
  let n = 0;
  try { n = fs.readSync(fd, head, 0, 16, 0); } catch {}
  try { fs.closeSync(fd); } catch {}
  return { path: p, size: stat.size, mime: sniffMime(head.subarray(0, n)) };
}

const SESSION_COLUMNS = 'session_id, session_name, suggested_session_name, committed_head_entry_id, session_json, updated_timestamp, is_transient, is_temporary, parent_session_id, companion_session_as, has_unread';

// Watches the projects' SQLite files (ng-sessions.sqlite and its -wal/-shm
// companions). Any change calls onChange({ projectId }) so the SSE hub can
// push live updates instead of the phone polling.
function startProjectWatch(projectsRoot, onChange) {
  const watchers = new Map(); // dir -> FSWatcher
  let closed = false;
  const addFor = (pid) => {
    const dir = path.join(projectsRoot, pid, '.internal');
    if (watchers.has(dir)) return;
    try {
      const w = fs.watch(dir, (evt, name) => {
        if (closed) return;
        const n = String(name || '');
        if (n && !n.startsWith('ng-sessions')) return;
        onChange({ projectId: pid });
      });
      w.on('error', () => { try { w.close(); } catch {} watchers.delete(dir); });
      watchers.set(dir, w);
    } catch {}
  };
  const scan = () => {
    let entries = [];
    try { entries = fs.readdirSync(projectsRoot, { withFileTypes: true }); } catch { return; }
    for (const ent of entries) {
      if (ent && ent.isDirectory()) addFor(ent.name);
    }
  };
  scan();
  let rootWatcher = null;
  try {
    rootWatcher = fs.watch(projectsRoot, () => {
      if (closed) return;
      scan();
      onChange({ projectId: '' });
    });
  } catch {}
  const timer = setInterval(scan, 30000);
  if (timer.unref) timer.unref();
  return {
    close() {
      closed = true;
      clearInterval(timer);
      try { if (rootWatcher) rootWatcher.close(); } catch {}
      for (const w of watchers.values()) { try { w.close(); } catch {} }
      watchers.clear();
    },
  };
}

// Finds a readable snippet around `needle` inside a raw entry JSON.
function snippetFromEntryJson(raw, needle) {
  const lower = String(needle || '').toLowerCase();
  if (!lower) return '';
  let found = '';
  const walk = (v) => {
    if (found || v == null) return;
    if (typeof v === 'string') {
      const i = v.toLowerCase().indexOf(lower);
      if (i >= 0) {
        const s = Math.max(0, i - 70);
        const e = Math.min(v.length, i + needle.length + 110);
        found = (s > 0 ? '…' : '') + v.slice(s, e).replace(/\s+/g, ' ').trim() + (e < v.length ? '…' : '');
      }
      return;
    }
    if (Array.isArray(v)) { for (const x of v) { walk(x); if (found) return; } return; }
    if (typeof v === 'object') { for (const k of Object.keys(v)) { walk(v[k]); if (found) return; } }
  };
  try { walk(JSON.parse(raw)); } catch {}
  if (found) return found;
  try {
    const s = String(raw || '');
    const i = s.toLowerCase().indexOf(lower);
    if (i >= 0) return s.slice(Math.max(0, i - 60), i + needle.length + 100).replace(/\\n/g, ' ').replace(/[{}\[\]"]+/g, ' ').replace(/\s+/g, ' ').trim();
  } catch {}
  return '';
}

// ---------------------------------------------------------------------------
// Adapter factory
// ---------------------------------------------------------------------------

export function createBionicAdapter({ bionicHome, cdp = null, control = null, uploads = null }) {
  state.bionicHome = bionicHome;
  state.projectsRoot = path.join(bionicHome, 'apps', 'bionic', 'projects');
  state.cdp = cdp;
  state.control = control;
  state.uploads = uploads;

  let slashCache = null;
  let billingRefresh = null;

  // Bionic only refreshes its cloud-account cache (plan + usage limits) when
  // the Billing tab of the settings is opened. The cache file itself can be
  // hours old, so when the phone asks for limits and the snapshot is stale we
  // open that tab through CDP for a second (Bionic fetches fresh numbers and
  // rewrites the file) and return to the route the user was on.
  const BILLING_TTL_MS = 60 * 1000;
  const BILLING_REFRESH_TIMEOUT_MS = 6000;
  const billingFile = () => path.join(state.bionicHome, 'apps', 'bionic', '.internal', 'cloud-account.json');
  const readBillingCache = () => {
    try {
      const raw = JSON.parse(fs.readFileSync(billingFile(), 'utf8'));
      const gen = raw && raw.payload && typeof raw.payload.generatedAtIso === 'string' ? raw.payload.generatedAtIso : '';
      return { raw, gen };
    } catch {
      return { raw: null, gen: '' };
    }
  };
  const billingIsFresh = (gen) => {
    const t = Date.parse(gen || '');
    return Number.isFinite(t) && Date.now() - t < BILLING_TTL_MS;
  };
  const refreshBillingViaUi = async (beforeGen) => {
    if (!cdp) return;
    const st = await cdp.status();
    if (!st.available || !st.target) return;
    const prev = await cdp.evaluate('location.hash', { timeoutMs: 4000 });
    if (typeof prev !== 'string') return;
    // The Billing tab fetches on open; if it is already open, don't reopen it.
    if (prev.startsWith('#/settings/cloud')) return;
    let navigated = false;
    try {
      await cdp.evaluate("location.hash = '#/settings/cloud'", { timeoutMs: 4000 });
      navigated = true;
      const deadline = Date.now() + BILLING_REFRESH_TIMEOUT_MS;
      while (Date.now() < deadline) {
        await new Promise((r) => setTimeout(r, 180));
        const cur = readBillingCache();
        if (cur.gen && cur.gen !== beforeGen) return;
      }
    } finally {
      if (navigated) {
        try { await cdp.evaluate(`location.hash = ${JSON.stringify(prev)}`, { timeoutMs: 4000 }); } catch {}
      }
    }
  };

  return {
    id: 'bionic',
    name: 'LM Studio Bionic',
    description: 'LM Studio Bionic sessions (SQLite, read-only) + UI control over CDP',
    capabilities: ['view', 'send', 'interrupt', 'approvals', 'models', 'reasoning', 'newChat', 'open', 'files', 'eval', 'queue', 'attachments', 'shellMode', 'slashCommands', 'billing', 'moveSession', 'createProject'],
    offlineHint: 'start Bionic with scripts/start-bionic-debug.cmd (CDP port 9222)',
    cdp,
    dataInfo: `Bionic data: ${bionicHome}`,

    async healthExtra() {
      return { projects: listProjectIds().length };
    },

    projects() {
      return projectsPayload();
    },

    sessions(pid, { includeTransient = false } = {}) {
      const proj = openProject(pid);
      if (!proj) throw adapterError(404, 'not_found', 'Project not found');
      return sessionsPayload(proj, includeTransient);
    },

    session(pid, sid) {
      const proj = openProject(pid);
      if (!proj) throw adapterError(404, 'not_found', 'Project not found');
      const row = stmt(proj, `SELECT ${SESSION_COLUMNS} FROM sessions WHERE session_id = ?`).get(sid);
      if (!row) throw adapterError(404, 'not_found', 'Session not found');
      return {
        project: { id: proj.id, name: proj.project.name || proj.id, projectType: proj.project.projectType || 'regular' },
        session: enrichSession(proj, row),
        headEntryId: row.committed_head_entry_id || null,
        totalEntries: sessionTotalEntries(proj, sid, row.committed_head_entry_id),
      };
    },

    blocks(pid, sid, { head = null, before = null, limit = null } = {}) {
      const proj = openProject(pid);
      if (!proj) throw adapterError(404, 'not_found', 'Project not found');
      if (!/^[0-9a-f-]{8,64}$/i.test(sid)) throw adapterError(400, 'bad_request', 'Invalid session id');
      const row = stmt(proj, `SELECT ${SESSION_COLUMNS} FROM sessions WHERE session_id = ?`).get(sid);
      if (!row) throw adapterError(404, 'not_found', 'Session not found');

      if (head && row.committed_head_entry_id && head === row.committed_head_entry_id && !before) {
        return { unchanged: true, headEntryId: row.committed_head_entry_id, session: enrichSession(proj, row) };
      }

      let lim = Number(limit || PAGE_DEFAULT);
      if (!Number.isFinite(lim)) lim = PAGE_DEFAULT;
      lim = Math.max(1, Math.min(PAGE_MAX, Math.floor(lim)));
      let bef = before || null;
      if (bef && !/^[0-9a-f-]{8,64}$/i.test(bef)) bef = null;

      return sessionPayload(proj, row, { before: bef, limit: lim });
    },

    file(pid, key) {
      return resolveFile(pid, key);
    },

    // Plan and usage limits from the cloud account cache Bionic writes.
    // `fresh` forces a refresh even when the cached snapshot is still young.
    async billing({ fresh = false } = {}) {
      let cur = readBillingCache();
      if (fresh || !billingIsFresh(cur.gen)) {
        if (!billingRefresh) {
          const beforeGen = cur.gen;
          billingRefresh = (async () => {
            try { await refreshBillingViaUi(beforeGen); } catch { /* fall back to the cached file */ }
          })().finally(() => { billingRefresh = null; });
        }
        await billingRefresh;
        cur = readBillingCache();
      }
      if (!cur.raw) return { ok: true, supported: true, available: false, limits: [] };
      return billingPayload(cur.raw);
    },

    async controlStatus() {
      const st = cdp ? await cdp.status() : { available: false, connected: false, target: null };
      let ui = null;
      if (st.available && control) {
        try { ui = await control.status(); } catch (e) { ui = { active: false, error: e.message || String(e) }; }
      }
      return { ok: true, cdpPort: cdp ? cdp.port : null, ...st, ui };
    },

    async controlModels({ pid = '', sid = '' } = {}) {
      if (!cdp || !control) return { ok: false, error: 'control_unavailable' };
      if (sid) {
        const eo = await ensureControlSession(control, pid, sid);
        if (!eo.ok) return eo;
      }
      return await control.models();
    },

    async controlAction(action, body) {
      return await runControlAction(action, body);
    },

    // Built-in slash commands: read live from Bionic's "/" menu (cached 2 min),
    // falling back to the static list of Bionic 1.2.5 when the UI is busy.
    async slashCommands({ pid = '', sid = '' } = {}) {
      const now = Date.now();
      if (slashCache && now - slashCache.at < 120000) return slashCache.value;
      let live = null;
      if (cdp && control) {
        try {
          if (sid) {
            const eo = await ensureControlSession(control, pid, sid);
            if (eo.ok) live = await control.slashCommands();
          } else {
            live = await control.slashCommands();
          }
        } catch { live = null; }
      }
      if (live && live.ok && Array.isArray(live.options) && live.options.length) {
        const seen = new Set();
        const commands = [];
        for (const o of live.options) {
          const meta = findSlashCommand(o.label);
          const id = meta ? meta.id : slashSlug(o.label);
          if (!id || seen.has(id)) continue;
          seen.add(id);
          commands.push({
            id,
            keyword: meta ? meta.keyword : '/' + id,
            aliases: meta ? [...(meta.aliases || [])] : [],
            label: o.label,
            description: o.description || (meta ? meta.description : ''),
            mode: meta ? meta.mode : 'direct',
            args: meta && meta.args ? meta.args : '',
          });
        }
        if (commands.length) {
          const value = { ok: true, supported: true, source: 'ui', commands };
          slashCache = { at: now, value };
          return value;
        }
      }
      return { ok: true, supported: true, source: 'static', commands: SLASH_COMMANDS.map(publicSlashCommand) };
    },

    queue(pid, sid) {
      const { row } = openSessionRow(pid, sid);
      return { ok: true, projectId: pid, sessionId: sid, items: queueItemsFromRow(row) };
    },

    search(q, { limit = 40 } = {}) {
      const needle = String(q || '').trim();
      if (!needle) return { ok: true, supported: true, source: 'fulltext', results: [] };
      const lower = needle.toLowerCase();
      const like = '%' + needle.replace(/[\\%_]/g, '\\$&') + '%';
      const cap = Math.max(1, Math.min(60, Number(limit) || 40));
      const results = [];
      const perSession = `WITH RECURSIVE chain(id) AS (
        SELECT committed_head_entry_id FROM sessions WHERE session_id = ?
        UNION ALL
        SELECT c.previous_id FROM chat_entries c JOIN chain ch ON c.id = ch.id WHERE c.previous_id IS NOT NULL
      ) SELECT c.id AS id, c.entry_json AS entry_json FROM chat_entries c JOIN chain ch ON c.id = ch.id
        WHERE c.entry_json LIKE ? ESCAPE '\\' ORDER BY c.rowid DESC LIMIT 1`;
      for (const pid of listProjectIds()) {
        if (results.length >= cap) break;
        const proj = openProject(pid);
        if (!proj) continue;
        let rows = [];
        try { rows = stmt(proj, `SELECT ${SESSION_COLUMNS} FROM sessions WHERE is_transient = 0 ORDER BY updated_timestamp DESC`).all(); } catch { continue; }
        for (const row of rows) {
          if (results.length >= cap) break;
          let meta;
          try { meta = enrichSession(proj, row); } catch { continue; }
          let hit = null;
          try { hit = stmt(proj, perSession).get(row.session_id, like); } catch {}
          const title = String(meta.title || '');
          const preview = String(meta.preview || '');
          const metaHit = title.toLowerCase().includes(lower) || preview.toLowerCase().includes(lower);
          if (!hit && !metaHit) continue;
          let snippet = preview;
          if (hit) snippet = snippetFromEntryJson(hit.entry_json, needle) || preview || title;
          results.push({
            projectId: pid,
            sessionId: row.session_id,
            title,
            projectName: proj.project.name || pid,
            snippet,
            ts: Number(row.updated_timestamp) || 0,
          });
        }
      }
      return { ok: true, supported: true, source: 'fulltext', results };
    },

    async evaluate(expression) {
      if (!cdp) throw adapterError(502, 'control_unavailable', 'Bionic CDP is not available');
      const value = await cdp.evaluate(expression);
      return value === undefined ? null : value;
    },

    // Live change feed for the SSE hub: fs.watch on every project's SQLite
    // files. Returns { close() } or null when the projects folder is missing.
    watch(onChange) {
      try {
        if (!fs.existsSync(state.projectsRoot)) return null;
      } catch { return null; }
      return startProjectWatch(state.projectsRoot, onChange);
    },

    close() {
      for (const p of projectCache.values()) { try { p.db.close(); } catch {} }
      projectCache.clear();
      inspectCache.clear();
      totalEntriesCache.clear();
    },
  };
}
