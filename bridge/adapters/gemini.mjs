/*
 * Google Gemini CLI and Qwen Code CLI adapters for PocketHarness.
 *
 * Gemini CLI:
 *   gemini --output-format stream-json [--model <name>]
 *          [--approval-mode default|auto_edit|yolo|plan] [--include-directories <dir>]
 *          [--resume <session-id>]
 * The prompt is written to stdin (piped stdin puts Gemini CLI into headless
 * mode; a prompt passed as an argument would hit the Windows command-line
 * limit and break on line breaks).
 * stdout is NDJSON (packages/core/src/output/types.ts):
 *   {type:'init', session_id, model}
 *   {type:'message', role:'user'|'assistant', content, delta?}
 *   {type:'tool_use', tool_name, tool_id, parameters}
 *   {type:'tool_result', tool_id, status:'success'|'error', output?, error?}
 *   {type:'error', severity:'warning'|'error', message}
 *   {type:'result', status:'success'|'error', error?, stats?:{total_tokens, input_tokens, output_tokens, duration_ms}}
 * Assistant text arrives as `delta:true` chunks followed by a final non-delta
 * message (or only the final one); the adapter accumulates deltas and emits
 * one block per message. `session_id` is passed back with `--resume`.
 *
 * Qwen Code CLI (`qwen`) is a Gemini CLI fork with a Claude-like stream-json;
 * it also runs headless from piped stdin:
 *   {type:'system', subtype:'init'|'session_start', session_id, model}
 *   {type:'assistant', message:{content:[{type:'text'|'thinking'|'tool_use'|'tool_result', …}]}}
 *   {type:'user', message:{content:[{type:'tool_result', tool_use_id, content, is_error}]}}
 *   {type:'result', subtype, is_error?, duration_ms?, usage?:{input_tokens, output_tokens}, session_id}
 * The Qwen parser also accepts Gemini-shaped events in case a fork emits them.
 *
 * Shell mode (off | manualReview | autoReview | allowAll) maps onto
 * --approval-mode: plan | default | auto_edit (Qwen: auto-edit) | yolo.
 * /compact and /rename are gateway-level (the CLIs' own /compress does not
 * run in their non-interactive mode).
 * Capabilities: view, send, interrupt, (models), newChat, open, files, queue,
 * attachments, shellMode, slashCommands, moveSession, createProject.
 */

import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createAgentCliAdapter, makeToolCall, makeToolResult, toolResultText, toolHint, collapseWs, truncate, imagesFromContent } from './agentcli.mjs';
import { newId } from './store.mjs';

// Per-run system settings with a BeforeTool gate hook that asks the phone.
// Passed through GEMINI_CLI_SYSTEM_SETTINGS_PATH, so the user's own settings
// and the project folder stay untouched.
export function writeGeminiApprovalSettings(dataDir) {
  const hookScript = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', 'approval-gate-hook.mjs');
  const command = `${JSON.stringify(process.execPath)} ${JSON.stringify(hookScript)}`;
  try {
    const dir = dataDir || os.tmpdir();
    fs.mkdirSync(dir, { recursive: true });
    const file = path.join(dir, 'gemini-approval-hooks.json');
    const settings = {
      hooks: {
        BeforeTool: [{ matcher: '.*', hooks: [{ type: 'command', command, timeout: 590 }] }],
      },
    };
    fs.writeFileSync(file, JSON.stringify(settings, null, 2) + '\n');
    return file;
  } catch {
    return '';
  }
}

// Per-run system settings with a PermissionRequest hook (the same script
// Claude Code uses) that asks the phone. Passed through
// QWEN_CODE_SYSTEM_SETTINGS_PATH.
export function writeQwenApprovalSettings(dataDir) {
  const hookScript = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', 'approval-hook.mjs');
  const command = `${JSON.stringify(process.execPath)} ${JSON.stringify(hookScript)}`;
  try {
    const dir = dataDir || os.tmpdir();
    fs.mkdirSync(dir, { recursive: true });
    const file = path.join(dir, 'qwen-approval-hooks.json');
    const settings = {
      hooks: {
        PermissionRequest: [{ hooks: [{ type: 'command', command, timeout: 590 }] }],
      },
    };
    fs.writeFileSync(file, JSON.stringify(settings, null, 2) + '\n');
    return file;
  } catch {
    return '';
  }
}

export const GEMINI_APPROVAL_MODES = ['default', 'auto_edit', 'yolo', 'plan'];
export const GEMINI_DEFAULT_APPROVAL_MODE = 'yolo';

// Bionic shell-approval policy -> Gemini/Qwen CLI --approval-mode.
export const GEMINI_SHELL_MODES = Object.freeze({ off: 'plan', manualReview: 'default', autoReview: 'auto_edit', allowAll: 'yolo' });
export const QWEN_SHELL_MODES = GEMINI_SHELL_MODES;

/** The Bionic shell mode matching a configured --approval-mode ('' = CLI default). */
export function geminiShellModeDefault(approvalMode) {
  if (!approvalMode) return 'manualReview'; // the CLI's own default is "default"
  for (const [mode, am] of Object.entries(GEMINI_SHELL_MODES)) {
    if (am === approvalMode) return mode;
  }
  return 'autoReview';
}

export function buildGeminiArgs({
  model = '', approvalMode = GEMINI_DEFAULT_APPROVAL_MODE, resumeId = '', includeDirs = [], extraArgs = [],
} = {}) {
  const args = ['--output-format', 'stream-json'];
  if (approvalMode) args.push('--approval-mode', approvalMode);
  if (model) args.push('--model', model);
  for (const d of includeDirs) if (d) args.push('--include-directories', d);
  if (resumeId) args.push('--resume', resumeId);
  for (const a of extraArgs) args.push(a);
  return args;
}

export function geminiOnEvent(ev, api) {
  const type = ev && ev.type;
  const scratch = api.scratch;
  if (type === 'init') {
    if (typeof ev.session_id === 'string' && ev.session_id) api.setResumeId(ev.session_id);
    return;
  }
  if (type === 'message') {
    if (ev.role && ev.role !== 'assistant') return;
    const content = typeof ev.content === 'string' ? ev.content : '';
    if (ev.delta) {
      scratch.geminiText = (scratch.geminiText || '') + content;
      return;
    }
    const text = content || scratch.geminiText || '';
    scratch.geminiText = '';
    if (text.trim()) {
      api.markText();
      api.append({ kind: 'assistant', id: newId(), segments: [{ type: 'text', text }], model: null, at: Date.now() });
    }
    return;
  }
  if (type === 'tool_use') {
    const callId = ev.tool_id || ev.id || null;
    const name = String(ev.tool_name || ev.name || 'tool');
    const params = ev.parameters && typeof ev.parameters === 'object' ? ev.parameters : {};
    const hint = toolHint(params);
    api.append({
      kind: 'assistant', id: newId(), model: null, at: Date.now(),
      segments: [{
        type: 'toolCall',
        call: makeToolCall({ id: callId, name, title: `${name}${hint ? ` ${collapseWs(hint)}` : ''}`, paramsText: JSON.stringify(params) }),
      }],
    });
    return;
  }
  if (type === 'tool_result') {
    const callId = ev.tool_id || ev.id || null;
    let text = ev.output == null ? '' : (typeof ev.output === 'string' ? ev.output : JSON.stringify(ev.output));
    const isError = ev.status === 'error' || !!ev.error;
    if (ev.error != null) {
      const em = typeof ev.error === 'string' ? ev.error : (ev.error.message || JSON.stringify(ev.error));
      if (em) text = text ? `${text}\n${em}` : em;
    }
    const images = api.storeImages(imagesFromContent(ev.output));
    const result = makeToolResult({ id: callId, text, isError, images });
    if (!api.attachResult(callId, result)) {
      const call = makeToolCall({ id: callId, name: 'tool', title: 'tool result' });
      call.result = result;
      api.append({ kind: 'toolResult', id: newId(), call, at: Date.now() });
    }
    return;
  }
  if (type === 'error') {
    if (ev.severity === 'warning') return;
    api.markError();
    api.append({ kind: 'error', id: newId(), message: String(ev.message || 'Gemini CLI error').slice(0, 2000), errorCode: 'gemini_error', at: Date.now() });
    return;
  }
  if (type === 'result') {
    const stats = ev.stats && typeof ev.stats === 'object' ? ev.stats : {};
    const ctx = Number(stats.total_tokens ?? ((Number(stats.input_tokens) || 0) + (Number(stats.output_tokens) || 0)));
    if (Number.isFinite(ctx) && ctx > 0) api.setContextTokens(ctx);
    if (scratch.geminiText && scratch.geminiText.trim()) {
      const pending = scratch.geminiText;
      scratch.geminiText = '';
      api.markText();
      api.append({ kind: 'assistant', id: newId(), segments: [{ type: 'text', text: pending }], model: null, at: Date.now() });
    }
    if (Number.isFinite(stats.duration_ms) && stats.duration_ms >= 0) {
      api.append({ kind: 'turnSummary', id: newId(), durationMs: Math.round(stats.duration_ms), at: Date.now() });
    }
    if (ev.status && ev.status !== 'success') {
      if (!scratch.geminiError) {
        scratch.geminiError = true;
        const raw = ev.error != null ? ev.error : `Gemini CLI finished with ${ev.status}`;
        const msg = typeof raw === 'string' ? raw : (raw.message || JSON.stringify(raw));
        api.markError();
        api.append({ kind: 'error', id: newId(), message: String(msg || 'Gemini CLI error').slice(0, 2000), errorCode: `gemini_${String(ev.status)}`, at: Date.now() });
      }
    }
    return;
  }
}

// ---- Qwen Code (Claude-like stream-json, tolerant of Gemini-shaped events) ---

function qwenBlockText(content) {
  if (typeof content === 'string') return content;
  if (Array.isArray(content)) return toolResultText(content);
  return toolResultText(content);
}

export function qwenOnEvent(ev, api) {
  const type = ev && ev.type;
  if (type === 'init' || type === 'message' || type === 'tool_use' || type === 'tool_result' || type === 'error') {
    geminiOnEvent(ev, api);
    return;
  }
  if (type === 'system' || type === 'system/session_start') {
    if (typeof ev.session_id === 'string' && ev.session_id) api.setResumeId(ev.session_id);
    if (ev.subtype === 'init' || ev.subtype === 'session_start' || !ev.subtype) {
      if (typeof ev.session_id === 'string' && ev.session_id) api.setResumeId(ev.session_id);
    }
    return;
  }
  if (type === 'assistant' || type === 'assistant_message' || type === 'message') {
    const content = (ev.message && Array.isArray(ev.message.content)) ? ev.message.content : (Array.isArray(ev.content) ? ev.content : null);
    if (!content) {
      const text = typeof ev.content === 'string' ? ev.content : (typeof ev.text === 'string' ? ev.text : '');
      if (text.trim()) { api.markText(); api.append({ kind: 'assistant', id: newId(), segments: [{ type: 'text', text }], model: null, at: Date.now() }); }
      return;
    }
    const segments = [];
    const results = [];
    for (const c of content) {
      if (!c || typeof c !== 'object') continue;
      if (c.type === 'thinking' || c.type === 'reasoning') {
        const t = typeof c.thinking === 'string' ? c.thinking : (typeof c.text === 'string' ? c.text : '');
        if (t.trim()) segments.push({ type: 'reasoning', text: t });
      } else if (c.type === 'text') {
        if (typeof c.text === 'string' && c.text.trim()) {
          segments.push({ type: 'text', text: c.text });
          api.markText();
        }
      } else if (c.type === 'tool_use') {
        const input = c.input && typeof c.input === 'object' ? c.input : {};
        const hint = toolHint(input);
        segments.push({
          type: 'toolCall',
          call: makeToolCall({
            id: c.id || null,
            name: c.name || 'tool',
            title: `${c.name || 'tool'}${hint ? ` ${collapseWs(hint)}` : ''}`,
            paramsText: JSON.stringify(input),
          }),
        });
      } else if (c.type === 'tool_result') {
        results.push(c);
      }
    }
    if (segments.length) {
      api.append({ kind: 'assistant', id: newId(), segments, model: (ev.message && ev.message.model) || null, at: Date.now() });
    }
    for (const c of results) {
      const callId = c.tool_use_id || c.tool_id || c.id || '';
      const images = api.storeImages(imagesFromContent(c.content));
      const result = makeToolResult({ id: callId, text: toolResultText(c.content), isError: !!c.is_error || c.status === 'error', images });
      if (!api.attachResult(callId, result)) {
        const call = makeToolCall({ id: callId, name: 'tool', title: 'tool result' });
        call.result = result;
        api.append({ kind: 'toolResult', id: newId(), call, at: Date.now() });
      }
    }
    return;
  }
  if (type === 'user') {
    const content = (ev.message && Array.isArray(ev.message.content)) ? ev.message.content : [];
    for (const c of content) {
      if (!c || c.type !== 'tool_result') continue;
      const callId = c.tool_use_id || c.tool_id || '';
      const images = api.storeImages(imagesFromContent(c.content));
      const result = makeToolResult({ id: callId, text: qwenBlockText(c.content), isError: !!c.is_error || c.status === 'error', images });
      if (!api.attachResult(callId, result)) {
        const call = makeToolCall({ id: callId, name: 'tool', title: 'tool result' });
        call.result = result;
        api.append({ kind: 'toolResult', id: newId(), call, at: Date.now() });
      }
    }
    return;
  }
  if (type === 'result') {
    if (typeof ev.session_id === 'string' && ev.session_id) api.setResumeId(ev.session_id);
    const u = ev.usage || {};
    if (Number.isFinite(u.input_tokens) || Number.isFinite(u.output_tokens)) {
      api.setContextTokens((Number(u.input_tokens) || 0) + (Number(u.output_tokens) || 0));
    } else if (Number.isFinite(u.total_tokens)) {
      api.setContextTokens(Number(u.total_tokens));
    }
    if (ev.is_error || (typeof ev.subtype === 'string' && ev.subtype !== 'success')) {
      if (!api.scratch.qwenError) {
        api.scratch.qwenError = true;
        let msg = '';
        if (Array.isArray(ev.errors) && ev.errors.length) msg = ev.errors.map((x) => (typeof x === 'string' ? x : JSON.stringify(x))).join('; ');
        if (!msg) msg = typeof ev.result === 'string' && ev.result.trim() ? ev.result.trim() : (ev.error && (ev.error.message || ev.error)) || `Qwen Code failed (${ev.subtype || 'error'})`;
        api.markError();
        api.append({ kind: 'error', id: newId(), message: truncate(String(msg), 2000), errorCode: `qwen_${ev.subtype || 'error'}`, at: Date.now() });
      }
    } else if (typeof ev.result === 'string' && ev.result.trim() && !api.hasText()) {
      api.markText();
      api.append({ kind: 'assistant', id: newId(), segments: [{ type: 'text', text: ev.result }], model: null, at: Date.now() });
    }
    if (Number.isFinite(ev.duration_ms) && ev.duration_ms >= 0) {
      api.append({ kind: 'turnSummary', id: newId(), durationMs: Math.round(ev.duration_ms), at: Date.now() });
    }
    if (Array.isArray(ev.permission_denials) && ev.permission_denials.length) {
      const names = ev.permission_denials.map((d) => (d && (d.tool_name || d.toolName || 'tool')) || 'tool').join(', ');
      api.append({ kind: 'error', id: newId(), message: `Qwen Code denied permission for: ${names}`, errorCode: 'qwen_permission_denied', at: Date.now() });
    }
    return;
  }
}

export function createGeminiAdapter({
  command = 'gemini', cwd = '', model = '', models = [], approvalMode = undefined,
  includeDirs = [], extraArgs = [], timeoutMs = 10 * 60 * 1000, dataDir, uploads = null, readHostFile = null, log = () => {},
  enableApprovals = false, approvalUrl = '', approvalToken = '',
} = {}) {
  const cmd = command || 'gemini';
  const settingsPath = enableApprovals && approvalUrl && approvalToken ? writeGeminiApprovalSettings(dataDir) : '';
  const approvalsOn = !!settingsPath;
  // An explicit --gemini-approval-mode keeps the old CLI-mode mapping; with
  // approvals on and no explicit flag the CLI runs in yolo and the BeforeTool
  // gate hook asks the phone per shell mode (off -> plan, the rest -> yolo).
  const explicitMode = approvalMode !== undefined && approvalMode !== '';
  const approval = explicitMode ? approvalMode : (approvalsOn ? '' : GEMINI_DEFAULT_APPROVAL_MODE);
  const gateOn = approvalsOn && !explicitMode;
  const shellDefault = approvalsOn ? 'manualReview' : geminiShellModeDefault(approval || 'default');
  return createAgentCliAdapter({
    id: 'gemini',
    name: 'Google Gemini CLI',
    description: 'Google Gemini CLI (gemini -p --output-format stream-json): answers, tool calls with results, model choice, shell approval modes, slash commands (/compact, /rename), conversation resume, projects, queue and attachments. Chats are stored locally by the gateway.',
    command: cmd,
    cwd,
    timeoutMs,
    dataDir,
    uploads,
    readHostFile,
    models: [...models],
    defaultModel: model || '',
    enableAttachments: true,
    enableQueue: true,
    shellModeDefault: shellDefault,
    slash: {
      compact: { style: 'gateway', keyword: '/compact', label: 'Compact', description: 'Summarize the conversation and continue in a fresh context' },
      rename: true,
    },
    promptVia: 'stdin',
    offlineHint: 'is the Gemini CLI installed and logged in? (npm i -g @google/gemini-cli; --gemini-command)',
    dataInfo: `Gemini CLI: ${cmd}${cwd ? ` · cwd ${cwd}` : ''} · approval mode: ${approval || 'default'}${approvalsOn ? ' · approvals: phone' : ''}`,
    buildArgs: ({ model: m, resumeId, shellMode }) => {
      let am;
      if (gateOn) am = shellMode === 'off' ? 'plan' : 'yolo';
      else am = GEMINI_SHELL_MODES[shellMode] || approval;
      return buildGeminiArgs({ model: m, approvalMode: am, resumeId, includeDirs, extraArgs });
    },
    extraEnv: approvalsOn
      ? (c) => ({
          GEMINI_CLI_SYSTEM_SETTINGS_PATH: settingsPath,
          POCKETHARNESS_APPROVAL_POLICY: gateOn ? ((c && c.shellMode) || shellDefault || 'manualReview') : 'allowAll',
        })
      : null,
    enableApprovals: approvalsOn, approvalUrl, approvalToken,
    onEvent: geminiOnEvent,
    log,
  });
}

export function buildQwenArgs({
  model = '', approvalMode = GEMINI_DEFAULT_APPROVAL_MODE, resumeId = '', extraArgs = [],
} = {}) {
  const args = ['--output-format', 'stream-json'];
  if (model) args.push('--model', model);
  if (approvalMode === 'yolo') args.push('--yolo');
  else if (approvalMode === 'auto_edit') args.push('--approval-mode', 'auto-edit'); // Qwen Code spells it with a hyphen
  else if (approvalMode) args.push('--approval-mode', approvalMode);
  if (resumeId) args.push('--resume', resumeId);
  for (const a of extraArgs) args.push(a);
  return args;
}

export function createQwenAdapter({
  command = 'qwen', cwd = '', model = '', models = [], approvalMode = undefined,
  extraArgs = [], timeoutMs = 10 * 60 * 1000, dataDir, uploads = null, readHostFile = null, log = () => {},
  enableApprovals = false, approvalUrl = '', approvalToken = '',
} = {}) {
  const cmd = command || 'qwen';
  const settingsPath = enableApprovals && approvalUrl && approvalToken ? writeQwenApprovalSettings(dataDir) : '';
  const approvalsOn = !!settingsPath;
  // With approvals on Qwen must not run in yolo: its default approval mode
  // asks, and the PermissionRequest hook answers for the phone.
  const approval = approvalMode === undefined || approvalMode === ''
    ? (approvalsOn ? 'default' : GEMINI_DEFAULT_APPROVAL_MODE)
    : approvalMode;
  const shellDefault = approvalsOn ? 'manualReview' : geminiShellModeDefault(approval);
  return createAgentCliAdapter({
    id: 'qwen',
    name: 'Qwen Code CLI',
    description: 'Qwen Code CLI (qwen --output-format stream-json): answers, reasoning, tool calls with results, model choice, shell approval modes, slash commands (/compact, /rename), conversation resume, projects, queue and attachments. Chats are stored locally by the gateway.',
    command: cmd,
    cwd,
    timeoutMs,
    dataDir,
    uploads,
    readHostFile,
    models: [...models],
    defaultModel: model || '',
    enableAttachments: true,
    enableQueue: true,
    shellModeDefault: shellDefault,
    slash: {
      compact: { style: 'gateway', keyword: '/compact', label: 'Compact', description: 'Summarize the conversation and continue in a fresh context' },
      rename: true,
    },
    promptVia: 'stdin',
    offlineHint: 'is the Qwen Code CLI installed and logged in? (npm i -g @qwen-code/qwen-code; --qwen-command)',
    dataInfo: `Qwen Code CLI: ${cmd}${cwd ? ` · cwd ${cwd}` : ''} · approval mode: ${approval || 'default'}${approvalsOn ? ' · approvals: phone' : ''}`,
    buildArgs: ({ model: m, resumeId, shellMode }) => buildQwenArgs({
      model: m, approvalMode: QWEN_SHELL_MODES[shellMode] || approval, resumeId, extraArgs,
    }),
    extraEnv: approvalsOn ? { QWEN_CODE_SYSTEM_SETTINGS_PATH: settingsPath } : null,
    enableApprovals: approvalsOn, approvalUrl, approvalToken,
    onEvent: qwenOnEvent,
    log,
  });
}
