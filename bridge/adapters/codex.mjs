/*
 * OpenAI Codex CLI adapter for PocketHarness.
 *
 * Drives the Codex CLI in JSON mode:
 *   codex exec [resume <thread-id>] --json --skip-git-repo-check
 *         [--model <name>] [--effort <level> | -c model_reasoning_effort=<level>] -
 * The prompt is written to stdin ("-"). stdout is a stream of JSON lines:
 *   thread.started {thread_id}
 *   turn.started
 *   item.started / item.updated / item.completed { item: { id, type, … } }
 *     types: reasoning, agent_message, command_execution, file_change,
 *            mcp_tool_call, error
 *   turn.completed { usage: { input_tokens, output_tokens, … } }
 *   turn.failed { error: { message } }
 *
 * The thread id from thread.started is stored per chat and passed back with
 * `codex exec resume <id>` on the next prompt, so the conversation continues.
 * Reasoning effort: newer Codex builds accept `codex exec --effort <level>`
 * (detected once via `codex exec --help`); older ones get
 * `-c model_reasoning_effort=<level>`.
 *
 * Shell mode (off | manualReview | autoReview | allowAll) maps onto Codex
 * exec flags: --sandbox read-only | workspace-write, --sandbox
 * danger-full-access and -a on-request | never. autoReview keeps the CLI's
 * own default (no sandbox/approval flags unless the phone approval hook is
 * active). /compact is done by the gateway (summarise + fresh session).
 * Capabilities: view, send, interrupt, approvals, models, reasoning, newChat,
 * open, files, queue, attachments, shellMode, slashCommands, moveSession,
 * createProject.
 */

import { spawnSync } from 'node:child_process';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createAgentCliAdapter, makeToolCall, makeToolResult, truncate, collapseWs } from './agentcli.mjs';
import { newId } from './store.mjs';
import { codexUsage } from '../usage.mjs';

export const CODEX_REASONING_LEVELS = ['low', 'medium', 'high', 'xhigh', 'max'];

// Bionic shell-approval policy -> Codex exec sandbox / approval flags.
export const CODEX_SHELL_MODES = Object.freeze({
  off: { sandbox: 'read-only' },
  manualReview: { sandbox: 'workspace-write', approval: 'on-request' },
  autoReview: {},
  allowAll: { sandbox: 'danger-full-access', approval: 'never' },
});
export const CODEX_DEFAULT_SHELL_MODE = 'autoReview';

export function buildCodexArgs({ model = '', resumeId = '', effort = '', effortFlag = false, extraArgs = [], hooksOverride = '', sandbox = '', approval = '' } = {}) {
  const args = ['exec'];
  if (resumeId) args.push('resume', resumeId);
  args.push('--json', '--skip-git-repo-check');
  if (hooksOverride) {
    // Codex parses -c values as TOML. The override is a TOML inline array
    // built without double quotes (see codexApprovalHookOverride), so it
    // survives cmd.exe / sh argument splitting unchanged.
    args.push('-c', `hooks.PermissionRequest=${hooksOverride}`);
    args.push('--dangerously-bypass-hook-trust');
  }
  // With the phone approval hook active Codex must be allowed to ask first.
  const approvalMode = approval || (hooksOverride ? 'on-request' : '');
  if (approvalMode) args.push('-a', approvalMode);
  if (sandbox) args.push('--sandbox', sandbox);
  if (effort) {
    if (effortFlag) args.push('--effort', effort);
    else args.push('-c', `model_reasoning_effort="${effort}"`);
  }
  if (model) args.push('--model', model);
  for (const a of extraArgs) args.push(a);
  args.push('-');
  return args;
}

/** True when `codex exec --help` lists the --effort flag (Codex CLI >= 0.17x). */
export function codexSupportsEffortFlag(command) {
  if (!command) return false;
  try {
    const r = spawnSync(`${command} exec --help`, { shell: true, encoding: 'utf8', timeout: 6000, windowsHide: true, env: process.env });
    const out = `${r.stdout || ''}\n${r.stderr || ''}`;
    return /--effort[\s<]/.test(out);
  } catch {
    return false;
  }
}


// Paths without spaces or cmd.exe metacharacters can sit in a TOML literal
// string unquoted. Files under e.g. Program Files get their 8.3 short path.
function plainPath(p) {
  return !!p && /^[A-Za-z0-9_.:/\\~+@-]+$/.test(p);
}

function shortPathOf(p) {
  try {
    const q = String.fromCharCode(34);
    const line = 'for %I in (' + q + p + q + ') do @echo %~sI';
    const r = spawnSync(line, { shell: true, encoding: 'utf8', timeout: 5000, windowsHide: true });
    const out = String(r.stdout || '').split(String.fromCharCode(10)).map((x) => x.trim()).find(Boolean) || '';
    return out && plainPath(out) ? out : '';
  } catch { return ''; }
}

/**
 * hooks.PermissionRequest override for `codex -c`, as TOML with single-quoted
 * literal strings only (shellQuote doubles every `"` on POSIX, so a JSON or
 * basic-string value would be mangled by the shell). Returns '' when a
 * quote-safe hook command cannot be built (approvals stay off for this run).
 */
export function codexApprovalHookOverride() {
  const script = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', 'approval-hook.mjs');
  const timeout = 590;
  if (process.platform === 'win32') {
    let exe = process.execPath;
    let sc = script;
    if (!plainPath(exe)) exe = shortPathOf(exe);
    if (!plainPath(sc)) sc = shortPathOf(sc);
    if (!plainPath(exe) || !plainPath(sc)) return '';
    return "[{hooks=[{type='command',command='" + exe + ' ' + sc + "',timeout=" + timeout + '}]}]';
  }
  // POSIX: paths may contain spaces, so they are double-quoted inside the TOML
  // literal string. The whole -c value is then wrapped once by shellQuote; the
  // only double quotes inside are these path quotes, which "\"" restores.
  const quote = String.fromCharCode(39);
  const dollar = String.fromCharCode(36);
  const tick = String.fromCharCode(96);
  const unsafe = (p) => p.includes(quote) || p.includes(dollar) || p.includes(tick) || p.includes('\n');
  if (unsafe(process.execPath) || unsafe(script)) return '';
  const dq = String.fromCharCode(34);
  const command = dq + process.execPath + dq + ' ' + dq + script + dq;
  return "[{hooks=[{type='command',command='" + command + "',timeout=" + timeout + '}]}]';
}

/** True when `codex exec --help` knows hook-trust bypass and approval policy (hooks era Codex CLI). */
export function codexSupportsApprovalHooks(command) {
  if (!command) return false;
  try {
    const r = spawnSync(`${command} exec --help`, { shell: true, encoding: 'utf8', timeout: 6000, windowsHide: true, env: process.env });
    const out = `${r.stdout || ''}
${r.stderr || ''}`;
    return /--dangerously-bypass-hook-trust/.test(out) && /--ask-for-approval/.test(out);
  } catch {
    return false;
  }
}

function itemText(item) {
  if (typeof item.text === 'string') return item.text;
  if (typeof item.message === 'string') return item.message;
  if (Array.isArray(item.content)) {
    return item.content
      .map((p) => (typeof p === 'string' ? p : p && typeof p === 'object' && typeof p.text === 'string' ? p.text : ''))
      .filter(Boolean)
      .join('\n');
  }
  return '';
}

function commandCall(item) {
  const cmd = String(item.command || '');
  return makeToolCall({
    id: item.id || null,
    name: 'shell',
    title: `shell ${collapseWs(cmd)}`,
    paramsText: JSON.stringify({ command: cmd }),
  });
}

export function codexOnEvent(ev, api) {
  const type = ev && ev.type;
  if (type === 'thread.started') {
    if (typeof ev.thread_id === 'string' && ev.thread_id) api.setResumeId(ev.thread_id);
    return;
  }
  if (type === 'item.started' || type === 'item.updated' || type === 'item.completed') {
    const item = ev.item;
    if (!item || typeof item !== 'object') return;
    const completed = type === 'item.completed';
    const itype = item.type;
    const id = item.id || null;

    if (itype === 'reasoning') {
      if (!completed) return;
      const text = itemText(item);
      if (text.trim()) api.append({ kind: 'assistant', id: newId(), segments: [{ type: 'reasoning', text }], model: null, at: Date.now() });
      return;
    }
    if (itype === 'agent_message') {
      if (!completed) return;
      const text = itemText(item);
      if (text.trim()) {
        api.markText();
        api.append({ kind: 'assistant', id: newId(), segments: [{ type: 'text', text }], model: null, at: Date.now() });
      }
      return;
    }
    if (itype === 'command_execution') {
      if (type === 'item.started') {
        api.append({ kind: 'assistant', id: newId(), segments: [{ type: 'toolCall', call: commandCall(item) }], model: null, at: Date.now() });
        return;
      }
      if (completed) {
        const out = typeof item.aggregated_output === 'string' ? item.aggregated_output : '';
        const failed = (typeof item.exit_code === 'number' && item.exit_code !== 0) || item.status === 'failed';
        const result = makeToolResult({ id, text: out || (failed ? `exit code ${item.exit_code}` : ''), isError: failed });
        if (!api.attachResult(id, result)) {
          const call = commandCall(item);
          call.result = result;
          api.append({ kind: 'toolResult', id: newId(), call, at: Date.now() });
        }
      }
      return;
    }
    if (itype === 'file_change') {
      if (!completed) return;
      const changes = Array.isArray(item.changes) ? item.changes : [];
      const paths = changes.map((c) => (c && (c.path || c.file_path)) || '').filter(Boolean);
      const callId = id || `fc_${newId()}`;
      const call = makeToolCall({
        id: callId,
        name: 'edit files',
        title: `edit ${paths.join(', ') || 'files'}`,
        paramsText: JSON.stringify(changes),
      });
      call.result = makeToolResult({
        id: callId,
        text: changes.map((c) => `${(c && c.kind) || 'update'} ${(c && (c.path || c.file_path)) || ''}`).join('\n'),
        isError: item.status === 'failed',
      });
      api.append({ kind: 'assistant', id: newId(), segments: [{ type: 'toolCall', call }], model: null, at: Date.now() });
      return;
    }
    if (itype === 'mcp_tool_call') {
      const callId = id || `mcp_${newId()}`;
      const nm = `${item.server || 'mcp'}.${item.tool || 'tool'}`;
      if (type === 'item.started') {
        api.append({
          kind: 'assistant',
          id: newId(),
          segments: [{ type: 'toolCall', call: makeToolCall({ id: callId, name: nm, title: nm, paramsText: JSON.stringify(item.arguments || {}) }) }],
          model: null,
          at: Date.now(),
        });
      } else if (completed) {
        let text = '';
        if (item.result != null) text = typeof item.result === 'string' ? item.result : JSON.stringify(item.result);
        const result = makeToolResult({ id: callId, text, isError: item.status === 'failed' });
        if (!api.attachResult(callId, result)) {
          const call = makeToolCall({ id: callId, name: nm, title: nm, paramsText: JSON.stringify(item.arguments || {}) });
          call.result = result;
          api.append({ kind: 'toolResult', id: newId(), call, at: Date.now() });
        }
      }
      return;
    }
    if (itype === 'error') {
      if (!completed) return;
      api.markError();
      api.append({ kind: 'error', id: newId(), message: String(itemText(item) || 'Codex error').slice(0, 2000), errorCode: 'codex_error', at: Date.now() });
      return;
    }
    return;
  }
  if (type === 'turn.completed') {
    const u = ev.usage || {};
    if (Number.isFinite(u.input_tokens) || Number.isFinite(u.output_tokens)) {
      api.setContextTokens((Number(u.input_tokens) || 0) + (Number(u.output_tokens) || 0));
    }
    return;
  }
  if (type === 'turn.failed' || type === 'error') {
    const raw = (ev.error && (ev.error.message || ev.error)) || ev.message || 'Codex turn failed';
    const msg = typeof raw === 'string' ? raw : JSON.stringify(raw);
    api.markError();
    api.append({ kind: 'error', id: newId(), message: truncate(msg, 2000), errorCode: 'codex_failed', at: Date.now() });
  }
}

export function createCodexAdapter({
  command = 'codex', cwd = '', model = '', models = [], effort = '', effortFlag = null, extraArgs = [],
  timeoutMs = 10 * 60 * 1000, dataDir, uploads = null, readHostFile = null, log = () => {},
  enableApprovals = false, approvalUrl = '', approvalToken = '', approvalSupport = null,
} = {}) {
  const cmd = command || 'codex';
  const useEffortFlag = effortFlag === null ? codexSupportsEffortFlag(cmd) : !!effortFlag;
  const wantsApprovals = !!(enableApprovals && approvalUrl && approvalToken);
  const hooksSupported = wantsApprovals ? (approvalSupport === null ? codexSupportsApprovalHooks(cmd) : !!approvalSupport) : false;
  const approvalsOn = wantsApprovals && hooksSupported;
  const hooksOverride = approvalsOn ? codexApprovalHookOverride() : '';
  if (approvalsOn && !hooksOverride) log('[codex] could not build a quote-free hook command; remote approvals stay off');
  if (wantsApprovals && !hooksSupported) log('[codex] this Codex CLI has no PermissionRequest hooks; remote approvals stay off');
  return createAgentCliAdapter({
    id: 'codex',
    name: 'OpenAI Codex CLI',
    description: 'OpenAI Codex CLI (codex exec --json): shell commands, file edits, reasoning, effort, shell approval modes, slash commands (/compact, /rename), conversation resume, projects, queue, attachments and remote approvals. Chats are stored locally by the gateway.',
    command: cmd,
    cwd,
    timeoutMs,
    dataDir,
    uploads,
    readHostFile,
    models: [...models],
    defaultModel: model || '',
    reasoningLevels: CODEX_REASONING_LEVELS,
    defaultReasoning: effort || '',
    enableAttachments: true,
    enableQueue: true,
    shellModeDefault: CODEX_DEFAULT_SHELL_MODE,
    slash: {
      compact: { style: 'gateway', keyword: '/compact', label: 'Compact', description: 'Summarize the conversation and continue in a fresh context' },
      rename: true,
    },
    offlineHint: 'is the Codex CLI installed and logged in? (--codex-command)',
    dataInfo: `Codex CLI: ${cmd}${cwd ? ` · cwd ${cwd}` : ''}${useEffortFlag ? ' · --effort' : ' · -c model_reasoning_effort'}${approvalsOn ? ' · approvals: phone' : ''}`,
    buildArgs: ({ model: m, reasoning, resumeId, shellMode }) => {
      const sm = CODEX_SHELL_MODES[shellMode] || {};
      return buildCodexArgs({
        model: m, resumeId, effort: reasoning || '', effortFlag: useEffortFlag, extraArgs, hooksOverride,
        sandbox: sm.sandbox || '', approval: sm.approval || (hooksOverride ? 'on-request' : ''),
      });
    },
    enableApprovals: approvalsOn && !!hooksOverride, approvalUrl, approvalToken,
    billing: (opts = {}) => codexUsage({ fresh: !!opts.fresh }),
    onEvent: codexOnEvent,
    log,
  });
}
