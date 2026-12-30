/*
 * OpenCode CLI (opencode) adapter for PocketHarness.
 *
 * Drives `opencode run --format json`:
 *   opencode run --format json [-s <session-id>] [-m <provider/model>]
 *            [--agent <name>] [--thinking] [extra args...] [-f <file>]...
 * The prompt is written to stdin (`opencode run` without a message reads the
 * piped stdin as the message), so long or multi-line prompts are safe on every
 * OS.
 * stdout is NDJSON; every line is one event envelope:
 *   {type, timestamp, sessionID, part?} (or {type, error})
 *   step_start  — a step began
 *   text        {part:{type:'text', text, time?}}           completed text part
 *   reasoning   {part:{type:'reasoning', text}}             only with --thinking
 *   tool_use    {part:{tool, state:{status:'completed'|'error', input, output?, error?, title?}}}
 *               (emitted once the tool finishes)
 *   step_finish {part:{reason, tokens:{input, output, reasoning, cache:{read,write}}, cost}}
 *   error       {error:{name, data?:{message}, ...}}
 * The sessionID on each event is stored per chat and passed back with
 * `-s <id>` so the next prompt continues the conversation. Attachments are
 * passed with `-f <path>` (and also listed in the prompt text).
 * Models come from `opencode models` (probed once, refreshed lazily).
 * /compact (gateway summarisation) and /rename are offered as slash commands;
 * projects are folders on the PC where opencode runs.
 * Capabilities: view, send, interrupt, models, newChat, open, files, queue,
 * attachments, slashCommands, moveSession, createProject.
 */

import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createAgentCliAdapter, makeToolCall, makeToolResult, valueToText, toolHint, collapseWs, imagesFromContent } from './agentcli.mjs';
import { newId } from './store.mjs';

// Installs the global OpenCode plugin that answers `permission.ask` through
// the gateway. OpenCode scans <config>/plugin/*.{js,ts} at startup; the file
// is passive unless the gateway's POCKETHARNESS_APPROVAL_* env is present.
export function installOpenCodeApprovalPlugin(log = () => {}) {
  try {
    const src = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', 'plugins', 'opencode-approval.js');
    const content = fs.readFileSync(src, 'utf8');
    const configDir = process.env.OPENCODE_CONFIG_DIR || path.join(process.env.POCKETHARNESS_HOOKS_HOME || os.homedir(), '.config', 'opencode');
    const dir = path.join(configDir, 'plugin');
    fs.mkdirSync(dir, { recursive: true });
    const dest = path.join(dir, 'pocketharness-approval.js');
    try {
      if (fs.readFileSync(dest, 'utf8') === content) return true;
    } catch {}
    fs.writeFileSync(dest, content);
    return true;
  } catch (e) {
    try { log(`[opencode] could not install the approval plugin: ${e.message}`); } catch {}
    return false;
  }
}

export function buildOpenCodeArgs({
  model = '', resumeId = '', agent = '', thinking = false, extraArgs = [], attachments = [],
} = {}) {
  const args = ['run', '--format', 'json'];
  if (resumeId) args.push('-s', resumeId);
  if (model) args.push('-m', model);
  if (agent) args.push('--agent', agent);
  if (thinking) args.push('--thinking');
  for (const a of extraArgs) args.push(a);
  for (const f of attachments) if (f && f.path) args.push('-f', f.path);
  return args;
}

export function parseOpenCodeModels(text) {
  const out = [];
  const push = (v) => {
    const m = typeof v === 'string' ? v.trim() : '';
    if (m && /^[\w.\-]+\/[\w.\-/]+$/.test(m) && !out.includes(m)) out.push(m);
  };
  for (const raw of String(text || '').split(/\r?\n/)) {
    const line = raw.trim();
    if (!line) continue;
    if (line.startsWith('{') || line.startsWith('[')) {
      try {
        const j = JSON.parse(line);
        const arr = Array.isArray(j) ? j : (Array.isArray(j.models) ? j.models : []);
        for (const x of arr) {
          if (typeof x === 'string') push(x);
          else if (x && typeof x === 'object') {
            const pid = x.providerID || x.provider || (x.provider && x.provider.id) || '';
            const id = x.id || x.modelID || x.name || '';
            push(pid && id && !String(id).includes('/') ? `${pid}/${id}` : id);
          }
        }
        continue;
      } catch {}
    }
    const token = line.split(/\s+/).map((t) => t.replace(/[(),;:]/g, '')).find((t) => /^[\w.\-]+\/[\w.\-/]+$/.test(t));
    if (token) push(token);
  }
  return out;
}

export function probeOpenCodeModels(command, timeoutMs = 4000) {
  const cmd = String(command || '').trim();
  if (!cmd) return [];
  try {
    const r = spawnSync(`${cmd} models`, { shell: true, encoding: 'utf8', timeout: timeoutMs, windowsHide: true, env: process.env });
    if (r && r.status === 0 && r.stdout) return parseOpenCodeModels(r.stdout);
  } catch {}
  return [];
}

export function opencodeOnEvent(ev, api) {
  if (!ev || typeof ev !== 'object') return;
  const scratch = api.scratch;
  if (typeof ev.sessionID === 'string' && ev.sessionID) api.setResumeId(ev.sessionID);
  const part = ev.part && typeof ev.part === 'object' ? ev.part : null;
  if (part && typeof part.sessionID === 'string' && part.sessionID) api.setResumeId(part.sessionID);
  const type = ev.type;
  if (type === 'text') {
    const text = typeof (part && part.text) === 'string' ? part.text : (typeof ev.text === 'string' ? ev.text : '');
    if (text.trim()) {
      api.markText();
      api.append({ kind: 'assistant', id: newId(), segments: [{ type: 'text', text }], model: null, at: Date.now() });
    }
    return;
  }
  if (type === 'reasoning') {
    const text = typeof (part && part.text) === 'string' ? part.text : (typeof ev.text === 'string' ? ev.text : '');
    if (text.trim()) api.append({ kind: 'assistant', id: newId(), segments: [{ type: 'reasoning', text }], model: null, at: Date.now() });
    return;
  }
  if (type === 'tool_use') {
    const p = part || {};
    const st = p.state && typeof p.state === 'object' ? p.state : {};
    const name = String(p.tool || p.name || 'tool');
    const input = st.input && typeof st.input === 'object' ? st.input : (st.input != null ? { input: st.input } : {});
    const hint = (typeof st.title === 'string' && st.title.trim()) || toolHint(input);
    const callId = p.callID || p.id || null;
    const out = st.output == null ? '' : valueToText(st.output);
    let errText = '';
    if (st.error != null) errText = typeof st.error === 'string' ? st.error : (st.error.message || (st.error.data && (st.error.data.message || st.error.data.error)) || valueToText(st.error));
    const call = makeToolCall({ id: callId, name, title: `${name}${hint ? ` ${collapseWs(hint)}` : ''}`, paramsText: JSON.stringify(input) });
    const images = api.storeImages(imagesFromContent(st.attachments ? [st.output, st.attachments] : st.output));
    call.result = makeToolResult({ id: callId, text: [out, errText].filter((x) => x && String(x).trim()).join('\n'), isError: st.status === 'error' || st.error != null, images });
    api.append({ kind: 'assistant', id: newId(), segments: [{ type: 'toolCall', call }], model: null, at: Date.now() });
    return;
  }
  if (type === 'step_finish') {
    const tokens = (part && part.tokens && typeof part.tokens === 'object') ? part.tokens : null;
    if (tokens) {
      const ctx = (Number(tokens.input) || 0) + (Number(tokens.output) || 0);
      if (ctx > 0) api.setContextTokens(ctx);
    }
    return;
  }
  if (type === 'error') {
    if (scratch.opencodeError) return;
    scratch.opencodeError = true;
    const err = ev.error || (part && part.error) || {};
    let msg = '';
    if (typeof err === 'string') msg = err;
    else if (err && typeof err === 'object') {
      msg = (err.data && (err.data.message || err.data.error)) || err.message || err.name || valueToText(err);
      if (err.data && err.data.message && err.name) msg = `${err.name}: ${err.data.message}`;
    }
    api.markError();
    api.append({ kind: 'error', id: newId(), message: String(msg || 'OpenCode error').slice(0, 2000), errorCode: 'opencode_error', at: Date.now() });
  }
}

export function createOpenCodeAdapter({
  command = 'opencode', cwd = '', model = '', models = [], agent = '', thinking = false,
  extraArgs = [], timeoutMs = 10 * 60 * 1000, dataDir, uploads = null, readHostFile = null, log = () => {},
  enableApprovals = false, approvalUrl = '', approvalToken = '',
} = {}) {
  const cmd = command || 'opencode';
  const approvalsOn = enableApprovals && approvalUrl && approvalToken ? installOpenCodeApprovalPlugin(log) : false;
  const modelList = [];
  const add = (m) => { const v = String(m || '').trim(); if (v && !modelList.includes(v)) modelList.push(v); };
  for (const m of models) add(m);
  if (model) add(model);
  for (const m of probeOpenCodeModels(cmd)) add(m);
  const refresh = async () => {
    for (const m of probeOpenCodeModels(cmd)) add(m);
    return [...modelList];
  };
  return createAgentCliAdapter({
    id: 'opencode',
    name: 'OpenCode CLI',
    description: 'OpenCode CLI (opencode run --format json): answers, reasoning, tool calls, model choice, slash commands (/compact, /rename), session resume, projects, queue and attachments. Chats are stored locally by the gateway.',
    command: cmd,
    cwd,
    timeoutMs,
    dataDir,
    uploads,
    readHostFile,
    models: modelList,
    defaultModel: model || '',
    enableAttachments: true,
    enableQueue: true,
    slash: {
      compact: { style: 'gateway', keyword: '/compact', label: 'Compact', description: 'Summarize the conversation and continue in a fresh context' },
      rename: true,
    },
    promptVia: 'stdin',
    modelsProvider: refresh,
    offlineHint: 'is the OpenCode CLI installed and logged in? (opencode; --opencode-command)',
    dataInfo: `OpenCode CLI: ${cmd}${cwd ? ` · cwd ${cwd}` : ''}${agent ? ` · agent ${agent}` : ''}${thinking ? ' · thinking' : ''}${approvalsOn ? ' · approvals: phone' : ''}`,
    enableApprovals: approvalsOn, approvalUrl, approvalToken,
    buildArgs: ({ model: m, resumeId, attachments }) => buildOpenCodeArgs({
      model: m, resumeId, agent, thinking, extraArgs, attachments,
    }),
    onEvent: opencodeOnEvent,
    log,
  });
}
