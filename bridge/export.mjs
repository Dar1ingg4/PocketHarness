// Session export: Markdown for reading/sharing, JSON for backup/analysis.
//
// Both formats work on the same raw block stream the app renders (`adapter.blocks`),
// so every harness adapter gets export for free.

function str(v) {
  return v == null ? '' : String(v);
}

function obj(v) {
  return v && typeof v === 'object' && !Array.isArray(v) ? v : {};
}

function arr(v) {
  return Array.isArray(v) ? v : [];
}

function fence(text, lang = '') {
  const body = String(text == null ? '' : text).replace(/\r\n/g, '\n').replace(/\n+$/, '');
  let ticks = '```';
  while (body.includes(ticks)) ticks += '`';
  return `${ticks}${lang}\n${body}\n${ticks}`;
}

function details(summary, body) {
  const inner = String(body || '').trim();
  if (!inner) return summary;
  return `<details><summary>${summary}</summary>\n\n${inner}\n\n</details>`;
}

function guessLang(text) {
  const t = String(text || '').trim();
  if (!t) return '';
  if (t.startsWith('{') || t.startsWith('[')) return 'json';
  return '';
}

/** Unified-diff-ish text for a `fileChanged` object (from/to line runs). */
export function renderFileChanges(fc) {
  const f = obj(fc);
  const changes = arr(f.changes).map(obj);
  if (changes.length === 0) return '';
  const out = [];
  for (const c of changes) {
    const from = str(c.from);
    const to = str(c.to);
    if (from) {
      for (const line of from.replace(/\n+$/, '').split('\n')) out.push(`-${line}`);
    }
    if (to) {
      for (const line of to.replace(/\n+$/, '').split('\n')) out.push(`+${line}`);
    }
    out.push('');
  }
  if (f.changesTruncated === true) out.push('... more changes are shown on the PC');
  return out.join('\n').trim();
}

function renderCallSummary(call) {
  const c = obj(call);
  const name = str(c.name) || 'tool';
  const title = str(c.title) || name;
  return title === name ? `🔧 **${name}**` : `🔧 **${title}** (\`${name}\`)`;
}

function renderToolCall(call) {
  const c = obj(call);
  const params = str(c.paramsText).trim();
  if (!params) return `- ${renderCallSummary(c)}`;
  return `- ${renderCallSummary(c)}\n\n${details('Parameters', fence(params, guessLang(params)))}`;
}

function renderToolResult(block) {
  const call = obj(block.call);
  const result = obj(call.result);
  const summary = `↳ ${renderCallSummary(call)} — result`;
  const parts = [];
  const text = str(result.text).trim();
  if (text) parts.push(fence(text));
  const fc = result.fileChanged ? obj(result.fileChanged) : null;
  if (fc) {
    const path = str(fc.path);
    const added = Number(fc.added) || 0;
    const removed = Number(fc.removed) || 0;
    const head = `**Changed file:** \`${path || 'file'}\` (+${added} / -${removed})`;
    const diff = renderFileChanges(fc);
    parts.push(diff ? `${head}\n\n${fence(diff, 'diff')}` : head);
  }
  for (const im of arr(result.images)) {
    const name = str(obj(im).name) || str(obj(im).storeKey) || str(obj(im).url);
    if (name) parts.push(`- Image: ${name}`);
  }
  if (result.isError === true) parts.unshift('**Error result**');
  if (parts.length === 0) return `- ${summary}`;
  return `- ${details(summary, parts.join('\n\n'))}`;
}

function renderElicitation(b) {
  const out = [];
  const title = str(b.title).trim();
  const question = str(b.question).trim();
  if (title) out.push(`### ${title}`);
  if (question) {
    out.push(question);
    out.push('');
  }
  for (const st of arr(b.steps).map(obj)) {
    const t = str(st.title).trim();
    const q = str(st.question).trim();
    if (t || q) out.push(`- ${[t, q].filter(Boolean).join(': ')}`);
  }
  for (const a of arr(b.answers).map(obj)) {
    const ans = str(a.answer) || str(a.text);
    if (ans) out.push(`> **Answer:** ${ans}`);
  }
  const status = str(b.status);
  if (status) out.push(`> Status: ${status}`);
  return out.join('\n');
}

/**
 * Renders the raw session blocks as Markdown.
 * meta: { title, hostname, harness, projectId, projectName, sessionId, exportedAt }
 */
export function renderExportMarkdown(blocks, meta = {}) {
  const m = obj(meta);
  const out = [];
  const title = str(m.title) || 'Chat';
  out.push(`# ${title}`);
  out.push('');
  const info = [];
  if (m.hostname) info.push(`- **PC:** ${m.hostname}`);
  if (m.harness) info.push(`- **Harness:** ${m.harness}`);
  if (m.projectName) info.push(`- **Project:** ${m.projectName}`);
  if (m.sessionId) info.push(`- **Session:** \`${m.sessionId}\``);
  if (m.exportedAt) info.push(`- **Exported:** ${m.exportedAt}`);
  if (info.length) {
    out.push(...info);
    out.push('');
  }
  out.push('---');
  out.push('');

  for (const raw of arr(blocks)) {
    const b = obj(raw);
    const kind = str(b.kind);
    switch (kind) {
      case 'user': {
        out.push('## User');
        out.push('');
        const text = str(b.text).trim();
        if (text) {
          out.push(text);
          out.push('');
        }
        for (const c of arr(b.chips).map(obj)) {
          const label = str(c.path) || str(c.name) || str(c.kind) || 'attachment';
          const k = str(c.kind) || 'file';
          out.push(`- Attachment (${k}): \`${label}\``);
        }
        for (const im of arr(b.images).map(obj)) {
          const name = str(im.name) || str(im.storeKey) || str(im.url);
          if (name) out.push(`- Image: ${name}`);
        }
        if (arr(b.chips).length || arr(b.images).length) out.push('');
        break;
      }
      case 'assistant': {
        let header = false;
        for (const seg of arr(b.segments).map(obj)) {
          const type = str(seg.type);
          if (type === 'text') {
            const text = str(seg.text).trim();
            if (!text) continue;
            if (!header) {
              out.push('## Assistant');
              out.push('');
              header = true;
            }
            out.push(text);
            out.push('');
          } else if (type === 'reasoning') {
            const text = str(seg.text).trim();
            if (!text) continue;
            out.push(details('Reasoning', text));
            out.push('');
          } else if (type === 'toolCall') {
            out.push(renderToolCall(seg.call));
            out.push('');
          }
        }
        break;
      }
      case 'toolResult':
        out.push(renderToolResult(b));
        out.push('');
        break;
      case 'turnSummary': {
        const ms = Number(b.durationMs);
        if (Number.isFinite(ms) && ms > 0) {
          const s = ms >= 60000 ? `${Math.floor(ms / 60000)}m ${Math.round((ms % 60000) / 1000)}s` : `${(ms / 1000).toFixed(1)}s`;
          out.push(`_Worked for ${s}_`);
          out.push('');
        }
        break;
      }
      case 'subSessionRef': {
        const t = str(b.title) || str(b.sessionId) || 'sub-session';
        out.push(`- Sub-agent: ${t}`);
        break;
      }
      case 'elicitation': {
        const block = renderElicitation(b);
        if (block) {
          out.push(block);
          out.push('');
        }
        break;
      }
      case 'error': {
        const text = str(b.text) || str(b.message) || str(b.title) || 'Error';
        out.push(`> **Error:** ${text.replace(/\n/g, '\n> ')}`);
        out.push('');
        break;
      }
      case 'interrupted': {
        out.push('> _Interrupted_');
        out.push('');
        break;
      }
      case 'slashCommand': {
        const cmd = str(b.command) || str(b.text) || str(b.name);
        const args = str(b.args);
        if (cmd) {
          out.push(`> \`/${cmd.replace(/^\//, '')}${args ? ' ' + args : ''}\``);
          out.push('');
        }
        break;
      }
      default:
        break;
    }
  }
  return `${out.join('\n').replace(/\n{3,}/g, '\n\n').trim()}\n`;
}

/** JSON bundle for backup / analysis. */
export function buildExportJson(blocks, meta = {}) {
  const m = obj(meta);
  return {
    ok: true,
    format: 'pocketharness-export',
    version: 1,
    exportedAt: str(m.exportedAt) || new Date().toISOString(),
    host: { hostname: str(m.hostname), harness: str(m.harness) },
    project: { id: str(m.projectId), name: str(m.projectName) },
    session: { id: str(m.sessionId), title: str(m.title) },
    count: arr(blocks).length,
    blocks: arr(blocks),
  };
}

/**
 * Walks `adapter.blocks` backwards to collect the whole session in
 * chronological order. Bounded (maxPages) so a misbehaving adapter that
 * ignores the cursor cannot loop forever.
 */
export async function collectSessionBlocks(adapter, projectId, sessionId, { limit = 200, maxPages = 200 } = {}) {
  const pages = [];
  const seen = new Set();
  let before = null;
  let session = null;
  for (let i = 0; i < maxPages; i++) {
    const page = await adapter.blocks(projectId, sessionId, { before, limit });
    if (!session && page && page.session) session = page.session;
    const list = arr(page && page.blocks).map(obj);
    const fresh = [];
    for (const b of list) {
      const id = str(b.id);
      if (id && seen.has(id)) continue;
      if (id) seen.add(id);
      fresh.push(b);
    }
    if (fresh.length) pages.push(fresh);
    const next = str(page && page.nextOlder);
    if (!next || next === str(before) || fresh.length === 0) break;
    before = next;
  }
  const blocks = [];
  for (let i = pages.length - 1; i >= 0; i--) blocks.push(...pages[i]);
  return { session, blocks };
}

/** `chat-<slug>-<sid8>.md` — safe ASCII file name for the Content-Disposition header. */
export function exportFileName(title, sessionId, format = 'md') {
  const slug = str(title)
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '')
    .slice(0, 40);
  const sid = str(sessionId).replace(/[^a-zA-Z0-9]/g, '').slice(0, 8) || 'session';
  const ext = format === 'json' ? 'json' : 'md';
  return `${slug || 'chat'}-${sid}.${ext}`;
}
