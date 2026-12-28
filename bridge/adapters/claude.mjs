/*
 * Claude Code adapter for PocketHarness.
 *
 * Drives the Claude Code CLI in headless mode:
 *   claude -p --output-format stream-json --verbose
 *          [--permission-mode <mode>] [--model <name>] [--resume <session-id>]
 * The prompt is written to stdin. stdout is a stream of JSON events:
 *   system/init, assistant (thinking / text / tool_use), user (tool_result),
 *   result (final text, duration_ms, usage, is_error).
 *
 * The CLI keeps the conversation; the adapter stores the Claude session id
 * (from init/result) and passes --resume <id> on the next prompt.
 * Optional: --effort <low|medium|high|max> (reasoning levels), extra args.
 * Capabilities: view, send, interrupt, models, reasoning, newChat,
 * attachments, queue.
 */

import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createAgentCliAdapter, makeToolCall, makeToolResult, toolResultText, truncate, collapseWs } from './agentcli.mjs';
import { newId } from './store.mjs';

export const CLAUDE_MODELS = ['sonnet', 'opus', 'haiku'];
export const CLAUDE_PERMISSION_MODES = ['default', 'acceptEdits', 'plan', 'bypassPermissions'];
export const CLAUDE_DEFAULT_PERMISSION_MODE = 'acceptEdits';
export const CLAUDE_REASONING_LEVELS = ['low', 'medium', 'high', 'xhigh', 'max'];

export function buildClaudeArgs({ model = '', permissionMode = CLAUDE_DEFAULT_PERMISSION_MODE, resumeId = '', effort = '', extraArgs = [], settingsPath = '' } = {}) {
  const args = ['-p', '--output-format', 'stream-json', '--verbose'];
  if (settingsPath) args.push('--settings', settingsPath);
  if (permissionMode) args.push('--permission-mode', permissionMode);
  if (model) args.push('--model', model);
  if (effort) args.push('--effort', effort);
  if (resumeId) args.push('--resume', resumeId);
  for (const a of extraArgs) args.push(a);
  return args;
}

function textFromContent(content) {
  if (typeof content === 'string') return content;
  if (Array.isArray(content)) {
    return content
      .map((p) => (p && typeof p === 'object' && p.type === 'text' && typeof p.text === 'string' ? p.text : typeof p === 'string' ? p : ''))
      .filter(Boolean)
      .join('\n');
  }
  return '';
}

export function claudeOnEvent(ev, api) {
  const type = ev && ev.type;
  if (type === 'system') {
    if (typeof ev.session_id === 'string' && ev.session_id) api.setResumeId(ev.session_id);
    return;
  }
  if (type === 'assistant' && ev.message && Array.isArray(ev.message.content)) {
    const segments = [];
    for (const c of ev.message.content) {
      if (!c || typeof c !== 'object') continue;
      if (c.type === 'thinking' && typeof c.thinking === 'string' && c.thinking.trim()) {
        segments.push({ type: 'reasoning', text: c.thinking });
      } else if (c.type === 'text' && typeof c.text === 'string' && c.text.trim()) {
        segments.push({ type: 'text', text: c.text });
        api.markText();
      } else if (c.type === 'tool_use') {
        const input = c.input && typeof c.input === 'object' ? c.input : {};
        const hint = input.command || input.file_path || input.path || input.pattern || input.description || input.query || input.prompt || '';
        segments.push({
          type: 'toolCall',
          call: makeToolCall({
            id: c.id || null,
            name: c.name || 'tool',
            title: `${c.name || 'tool'}${hint ? ` ${collapseWs(hint)}` : ''}`,
            paramsText: JSON.stringify(input),
          }),
        });
      }
    }
    if (segments.length) {
      api.append({ kind: 'assistant', id: newId(), segments, model: ev.message.model || null, at: Date.now() });
    }
    return;
  }
  if (type === 'user' && ev.message && Array.isArray(ev.message.content)) {
    for (const c of ev.message.content) {
      if (!c || c.type !== 'tool_result') continue;
      const callId = c.tool_use_id || '';
      const text = toolResultText(c.content);
      const isError = !!c.is_error;
      const result = makeToolResult({ id: callId, text, isError });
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
    }
    if (ev.is_error || (typeof ev.subtype === 'string' && ev.subtype !== 'success')) {
      let msg = '';
      if (Array.isArray(ev.errors) && ev.errors.length) msg = ev.errors.map((x) => (typeof x === 'string' ? x : JSON.stringify(x))).join('; ');
      if (!msg) msg = typeof ev.result === 'string' && ev.result.trim() ? ev.result.trim() : `Claude Code failed (${ev.subtype || 'error'})`;
      api.markError();
      api.append({ kind: 'error', id: newId(), message: msg.slice(0, 2000), errorCode: `claude_${ev.subtype || 'error'}`, at: Date.now() });
    } else if (typeof ev.result === 'string' && ev.result.trim() && !api.hasText()) {
      // Some versions only put the final answer into the result event.
      api.markText();
      api.append({ kind: 'assistant', id: newId(), segments: [{ type: 'text', text: ev.result }], model: null, at: Date.now() });
    }
    if (typeof ev.duration_ms === 'number' && ev.duration_ms >= 0) {
      api.append({ kind: 'turnSummary', id: newId(), durationMs: Math.round(ev.duration_ms), at: Date.now() });
    }
    return;
  }
}


// Per-run settings file with a PermissionRequest hook that asks the phone.
// Passed with --settings, so the user's own ~/.claude/settings.json is untouched
// (Claude Code merges hook lists from all settings sources).
export function writeClaudeApprovalSettings(dataDir) {
  const hookScript = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', 'approval-hook.mjs');
  const q = (p) => `"${p}"`;
  const command = `${q(process.execPath)} ${q(hookScript)}`;
  try {
    const dir = dataDir || os.tmpdir();
    fs.mkdirSync(dir, { recursive: true });
    const file = path.join(dir, 'claude-approval-hooks.json');
    const settings = {
      hooks: {
        PermissionRequest: [
          { hooks: [{ type: 'command', command, timeout: 590 }] },
        ],
      },
    };
    fs.writeFileSync(file, JSON.stringify(settings, null, 2) + '\n');
    return file;
  } catch {
    return '';
  }
}

export function createClaudeAdapter({
  command = 'claude', cwd = '', model = '', permissionMode = CLAUDE_DEFAULT_PERMISSION_MODE,
  effort = '', models = null, extraArgs = [],
  timeoutMs = 10 * 60 * 1000, dataDir, uploads = null, readHostFile = null, log = () => {},
  enableApprovals = false, approvalUrl = '', approvalToken = '',
} = {}) {
  const settingsPath = enableApprovals && approvalUrl && approvalToken ? writeClaudeApprovalSettings(dataDir) : '';
  const approvalsOn = !!settingsPath;
  const mode = permissionMode || CLAUDE_DEFAULT_PERMISSION_MODE;
  const modelList = Array.isArray(models) && models.length ? models : CLAUDE_MODELS;
  return createAgentCliAdapter({
    id: 'claude',
    name: 'Claude Code',
    description: 'Claude Code CLI (claude -p --output-format stream-json): tools, model choice, reasoning effort, conversation resume, queue and attachments. Chats are stored locally by the gateway.',
    command: command || 'claude',
    cwd,
    timeoutMs,
    dataDir,
    uploads,
    readHostFile,
    models: modelList,
    defaultModel: model || '',
    reasoningLevels: CLAUDE_REASONING_LEVELS,
    defaultReasoning: effort || '',
    enableAttachments: true,
    enableQueue: true,
    offlineHint: 'is the Claude Code CLI installed and logged in? (--claude-command)',
    dataInfo: `Claude Code CLI: ${command || 'claude'}${cwd ? ` · cwd ${cwd}` : ''} · permission mode: ${mode}${approvalsOn ? ' · approvals: phone' : ''}`,
    buildArgs: ({ model: m, reasoning, resumeId }) => buildClaudeArgs({ model: m, permissionMode: mode, resumeId, effort: reasoning || '', extraArgs, settingsPath }),
    enableApprovals: approvalsOn, approvalUrl, approvalToken,
    onEvent: claudeOnEvent,
    log,
  });
}
