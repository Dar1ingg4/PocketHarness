/*
 * Google Antigravity CLI (agy) adapter for PocketHarness.
 *
 * Drives the Antigravity CLI in headless mode, streaming prompts over stdin:
 *   agy --input-format stream-json --output-format stream-json
 *       [--conversation <id>] [--model <slug>] [--effort <level>]
 *       [--mode accept-edits|auto|plan] [--dangerously-skip-permissions]
 *       [--add-dir <path>]... [extra args...]
 * The prompt is written to stdin as one JSON line:
 *   {"event":"user","message":{"content":"<prompt>"}}
 * (closing stdin lets the turn finish and the process exit). With
 * `--agy-arg-prompt` the adapter uses `agy -p "<prompt>"` instead.
 *
 * stdout is NDJSON (docs: antigravity.google/docs/cli/headless):
 *   {"event":"init","conversation_id":"…","init":{cwd,tools,permission_mode,model?}}
 *   {"event":"step_update","step_update":{conversation_id,step_index,state:"ACTIVE"|"DONE",
 *        step_type:"user_input"|"agent_response"|"tool"|"checkpoint",
 *        text_delta?, tool_name?, tool_info?:{name,parameters,output?,error?},
 *        duration_seconds?, usage?:{input_tokens,output_tokens,thinking_tokens,
 *        cache_read_tokens,total_tokens}}}
 *   {"event":"result","result":{conversation_id,status:"SUCCESS"|"ERROR"|"CANCELED"|…,
 *        response,error?,duration_seconds,num_turns,usage}}
 *
 * The conversation id from `init`/`result` is stored per chat and passed back
 * with `--conversation <id>` so the next prompt continues the conversation.
 * Models come from `agy models` (probed once, refreshed lazily) and effort
 * levels from `--effort` (low|medium|high|xhigh|max, model-dependent).
 * Shell mode (off | manualReview | autoReview | allowAll) maps onto
 * --mode plan | accept-edits | auto, and allowAll adds
 * --dangerously-skip-permissions. /compact is done by the gateway.
 * Capabilities: view, send, interrupt, models, reasoning, newChat, open, files,
 * queue, attachments, shellMode, slashCommands, moveSession, createProject.
 */

import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createAgentCliAdapter, makeToolCall, makeToolResult, valueToText, toolHint, collapseWs, imagesFromContent } from './agentcli.mjs';
import { newId } from './store.mjs';

// Antigravity has no per-run settings overlay: its CLI reads lifecycle hooks
// from .agents/hooks.json (project) and ~/.gemini/config/hooks.json (global).
// The gateway registers one named global hook (merged into an existing file,
// never replacing the user's own hooks). The hook is passive outside
// PocketHarness runs, so Antigravity used on its own behaves as before.
export function ensureAgyApprovalHook(log = () => {}) {
  const hookScript = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', 'approval-gate-hook.mjs');
  const command = `${JSON.stringify(process.execPath)} ${JSON.stringify(hookScript)}`;
  try {
    const dir = path.join(process.env.POCKETHARNESS_HOOKS_HOME || os.homedir(), '.gemini', 'config');
    fs.mkdirSync(dir, { recursive: true });
    const file = path.join(dir, 'hooks.json');
    let doc = {};
    try {
      const raw = fs.readFileSync(file, 'utf8');
      const j = JSON.parse(raw);
      if (j && typeof j === 'object' && !Array.isArray(j)) doc = j;
    } catch {}
    const want = { PreToolUse: [{ matcher: '.*', hooks: [{ type: 'command', command, timeout: 590 }] }] };
    if (JSON.stringify(doc['pocketharness-approval']) === JSON.stringify(want)) return true;
    doc['pocketharness-approval'] = want;
    fs.writeFileSync(file, JSON.stringify(doc, null, 2) + '\n');
    return true;
  } catch (e) {
    try { log(`[antigravity] could not install the approval hook: ${e.message}`); } catch {}
    return false;
  }
}

export const AGY_EFFORT_LEVELS = ['low', 'medium', 'high', 'xhigh', 'max'];
export const AGY_MODES = ['accept-edits', 'auto', 'plan'];

// Bionic shell-approval policy -> Antigravity CLI --mode / --dangerously-skip-permissions.
export const AGY_SHELL_MODES = Object.freeze({
  off: { mode: 'plan' },
  manualReview: { mode: 'accept-edits' },
  autoReview: { mode: 'auto' },
  allowAll: { mode: 'auto', skipPermissions: true },
});

/** The Bionic shell mode that matches the configured --agy-mode / skip flag. */
export function antigravityShellModeDefault(mode, skipPermissions) {
  if (skipPermissions) return 'allowAll';
  if (mode === 'plan') return 'off';
  if (mode === 'accept-edits') return 'manualReview';
  return 'autoReview';
}

export function buildAntigravityArgs({
  model = '', effort = '', mode = '', resumeId = '', skipPermissions = false,
  addDirs = [], extraArgs = [], streamInput = true, prompt = '',
} = {}) {
  const args = [];
  if (streamInput) args.push('--input-format', 'stream-json');
  args.push('--output-format', 'stream-json');
  if (resumeId) args.push('--conversation', resumeId);
  if (model) args.push('--model', model);
  if (effort) args.push('--effort', effort);
  if (mode) args.push('--mode', mode);
  if (skipPermissions) args.push('--dangerously-skip-permissions');
  for (const d of addDirs) if (d) args.push('--add-dir', d);
  for (const a of extraArgs) args.push(a);
  if (!streamInput) args.push('-p', prompt);
  return args;
}

/** Parses `agy models` output: plain lines, bullets, JSON arrays or NDJSON. */
export function parseModelList(text) {
  const s = String(text || '').trim();
  if (!s) return [];
  const out = [];
  const push = (v) => {
    const m = typeof v === 'string' ? v.trim() : '';
    if (m && /^[A-Za-z0-9][A-Za-z0-9._\-\/:]*$/.test(m) && !out.includes(m)) out.push(m);
  };
  const fromJson = (j) => {
    if (!j) return false;
    const arr = Array.isArray(j) ? j : (Array.isArray(j.models) ? j.models : null);
    if (!arr) return false;
    for (const x of arr) {
      if (typeof x === 'string') push(x);
      else if (x && typeof x === 'object') push(x.id || x.slug || x.model || x.name || '');
    }
    return true;
  };
  try { if (fromJson(JSON.parse(s))) return out; } catch {}
  for (const raw of s.split(/\r?\n/)) {
    const line = raw.trim();
    if (!line) continue;
    if (line.startsWith('{') || line.startsWith('[')) {
      try { if (fromJson(JSON.parse(line))) continue; } catch {}
      continue;
    }
    if (/^(warning|error|note)\b/i.test(line) || /\b(not logged|sign in|login)\b/i.test(line)) continue;
    const cleaned = line.replace(/^[-*•>\s]+/, '').replace(/\s+/g, ' ').trim();
    if (!cleaned) continue;
    // Prefer a slug-looking token (gemini-4-neon-high, model/variant) over labels.
    const tokens = cleaned.split(' ').map((t) => t.replace(/^[("'`]+|[)"'`,;:]+$/g, '')).filter(Boolean);
    const slug = tokens.find((t) => /^[A-Za-z0-9][A-Za-z0-9._\-\/]*$/.test(t) && /[-_\/0-9]/.test(t) && /[a-zA-Z]/.test(t));
    if (slug) push(slug);
  }
  return out;
}

export function probeAgyModels(command, timeoutMs = 4000) {
  const cmd = String(command || '').trim();
  if (!cmd) return [];
  try {
    const r = spawnSync(`${cmd} models`, { shell: true, encoding: 'utf8', timeout: timeoutMs, windowsHide: true, env: process.env });
    if (r && r.status === 0 && r.stdout) return parseModelList(r.stdout);
  } catch {}
  return [];
}

function setAgyUsage(api, usage) {
  const u = usage && typeof usage === 'object' ? usage : null;
  if (!u) return;
  const total = Number(u.total_tokens ?? ((Number(u.input_tokens) || 0) + (Number(u.output_tokens) || 0)));
  if (Number.isFinite(total) && total > 0) api.setContextTokens(total);
}

export function antigravityOnEvent(ev, api) {
  const type = ev && ev.event;
  const scratch = api.scratch;
  if (type === 'init') {
    const cid = ev.conversation_id || (ev.init && ev.init.conversation_id);
    if (typeof cid === 'string' && cid) api.setResumeId(cid);
    return;
  }
  if (type === 'step_update') {
    const s = ev.step_update && typeof ev.step_update === 'object' ? ev.step_update : {};
    if (typeof s.conversation_id === 'string' && s.conversation_id) api.setResumeId(s.conversation_id);
    const stepType = String(s.step_type || '');
    const state = String(s.state || '').toUpperCase();
    const idx = String(s.step_index ?? '');
    if (stepType === 'agent_response') {
      const acc = scratch.agySteps || (scratch.agySteps = {});
      const delta = typeof s.text_delta === 'string' ? s.text_delta : '';
      acc[idx] = (acc[idx] || '') + delta;
      if (state === 'DONE') {
        const text = acc[idx] || '';
        delete acc[idx];
        if (text.trim()) {
          api.markText();
          api.append({ kind: 'assistant', id: newId(), segments: [{ type: 'text', text }], model: null, at: Date.now() });
        }
      }
      if (state === 'DONE' && s.usage) setAgyUsage(api, s.usage);
      return;
    }
    if (stepType === 'tool') {
      const info = s.tool_info && typeof s.tool_info === 'object' ? s.tool_info : {};
      const name = String(info.name || s.tool_name || 'tool');
      const params = info.parameters && typeof info.parameters === 'object' ? info.parameters : {};
      const callId = `agy-${idx || newId()}`;
      const calls = scratch.agyCalls || (scratch.agyCalls = {});
      const hint = toolHint(params);
      const title = `${name}${hint ? ` ${collapseWs(hint)}` : ''}`;
      if (!calls[callId]) {
        calls[callId] = true;
        api.append({
          kind: 'assistant', id: newId(), model: null, at: Date.now(),
          segments: [{ type: 'toolCall', call: makeToolCall({ id: callId, name, title, paramsText: JSON.stringify(params) }) }],
        });
      }
      if (state === 'DONE') {
        const errText = info.error != null
          ? (typeof info.error === 'string' ? info.error : (info.error.message || valueToText(info.error)))
          : '';
        const out = info.output == null ? '' : valueToText(info.output);
        const text = [out, errText].filter((x) => x && String(x).trim()).join('\n');
        const isError = !!info.error || !!s.error;
        const images = api.storeImages(imagesFromContent(info.output));
        const result = makeToolResult({ id: callId, text, isError, images });
        if (!api.attachResult(callId, result)) {
          const call = makeToolCall({ id: callId, name, title, paramsText: JSON.stringify(params) });
          call.result = result;
          api.append({ kind: 'assistant', id: newId(), model: null, at: Date.now(), segments: [{ type: 'toolCall', call }] });
        }
      }
      if (state === 'DONE' && s.usage) setAgyUsage(api, s.usage);
      return;
    }
    if (state === 'DONE' && s.usage) setAgyUsage(api, s.usage);
    return;
  }
  if (type === 'result') {
    const r = ev.result && typeof ev.result === 'object' ? ev.result : {};
    if (typeof r.conversation_id === 'string' && r.conversation_id) api.setResumeId(r.conversation_id);
    if (r.usage) setAgyUsage(api, r.usage);
    const status = String(r.status || (r.error ? 'ERROR' : 'SUCCESS')).toUpperCase();
    if (status !== 'SUCCESS') {
      if (!scratch.agyError) {
        scratch.agyError = true;
        const raw = r.error != null ? r.error : `Antigravity finished with ${status}`;
        const msg = typeof raw === 'string' ? raw : (raw.message || valueToText(raw));
        api.markError();
        api.append({ kind: 'error', id: newId(), message: String(msg || 'Antigravity error').slice(0, 2000), errorCode: `antigravity_${status.toLowerCase()}`, at: Date.now() });
      }
      return;
    }
    const response = typeof r.response === 'string' ? r.response : '';
    if (response.trim() && !api.hasText()) {
      api.markText();
      api.append({ kind: 'assistant', id: newId(), segments: [{ type: 'text', text: response }], model: null, at: Date.now() });
    }
    if (Number.isFinite(r.duration_seconds) && r.duration_seconds >= 0) {
      api.append({ kind: 'turnSummary', id: newId(), durationMs: Math.round(r.duration_seconds * 1000), at: Date.now() });
    }
    return;
  }
}

export function createAntigravityAdapter({
  command = 'agy', cwd = '', model = '', models = [], effort = '', mode = '', skipPermissions = false,
  addDirs = [], extraArgs = [], streamInput = true, timeoutMs = 10 * 60 * 1000, dataDir,
  uploads = null, readHostFile = null, log = () => {},
  enableApprovals = false, approvalUrl = '', approvalToken = '',
} = {}) {
  const cmd = command || 'agy';
  const approvalsOn = enableApprovals && approvalUrl && approvalToken ? ensureAgyApprovalHook(log) : false;
  const modelList = [];
  const add = (m) => { const v = String(m || '').trim(); if (v && !modelList.includes(v)) modelList.push(v); };
  for (const m of models) add(m);
  if (model) add(model);
  for (const m of probeAgyModels(cmd)) add(m);
  const refresh = async () => {
    for (const m of probeAgyModels(cmd)) add(m);
    return [...modelList];
  };
  return createAgentCliAdapter({
    id: 'antigravity',
    name: 'Google Antigravity CLI',
    description: 'Google Antigravity CLI (agy --output-format stream-json): reasoning, answers, tool calls, model and effort choice, shell approval modes, slash commands (/compact, /rename), conversation resume, projects, queue and attachments. Chats are stored locally by the gateway.',
    command: cmd,
    cwd,
    timeoutMs,
    dataDir,
    uploads,
    readHostFile,
    models: modelList,
    defaultModel: model || '',
    reasoningLevels: AGY_EFFORT_LEVELS,
    defaultReasoning: effort || '',
    enableAttachments: true,
    enableQueue: true,
    shellModeDefault: antigravityShellModeDefault(mode, skipPermissions),
    slash: {
      compact: { style: 'gateway', keyword: '/compact', label: 'Compact', description: 'Summarize the conversation and continue in a fresh context' },
      rename: true,
    },
    promptVia: streamInput ? 'stdin-json' : 'arg',
    modelsProvider: refresh,
    offlineHint: 'is the Antigravity CLI installed and signed in? (agy; --agy-command)',
    dataInfo: `Antigravity CLI: ${cmd}${cwd ? ` · cwd ${cwd}` : ''}${mode ? ` · mode ${mode}` : ''}${skipPermissions ? ' · skip permissions' : ''}${approvalsOn ? ' · approvals: phone' : ''}`,
    extraEnv: approvalsOn ? (c) => ({ POCKETHARNESS_APPROVAL_POLICY: (c && c.shellMode) || 'autoReview' }) : null,
    enableApprovals: approvalsOn, approvalUrl, approvalToken,
    buildArgs: ({ model: m, reasoning, resumeId, prompt, shellMode, shellModeExplicit }) => {
      let md = mode;
      let skip = skipPermissions;
      if (shellModeExplicit) {
        const sm = AGY_SHELL_MODES[shellMode];
        if (sm) { md = sm.mode || ''; skip = !!sm.skipPermissions; }
      }
      return buildAntigravityArgs({
        model: m, effort: reasoning || '', mode: md, resumeId, skipPermissions: skip, addDirs, extraArgs, streamInput, prompt,
      });
    },
    onEvent: antigravityOnEvent,
    log,
  });
}
