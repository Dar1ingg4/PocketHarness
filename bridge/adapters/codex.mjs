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
 * Capabilities: view, send, interrupt, (models), reasoning, newChat,
 * attachments, queue.
 */

import { spawnSync } from 'node:child_process';
import { createAgentCliAdapter, makeToolCall, makeToolResult, truncate, collapseWs } from './agentcli.mjs';
import { newId } from './store.mjs';

export const CODEX_REASONING_LEVELS = ['low', 'medium', 'high', 'xhigh', 'max'];

export function buildCodexArgs({ model = '', resumeId = '', effort = '', effortFlag = false, extraArgs = [] } = {}) {
  const args = ['exec'];
  if (resumeId) args.push('resume', resumeId);
  args.push('--json', '--skip-git-repo-check');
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
} = {}) {
  const cmd = command || 'codex';
  const useEffortFlag = effortFlag === null ? codexSupportsEffortFlag(cmd) : !!effortFlag;
  return createAgentCliAdapter({
    id: 'codex',
    name: 'OpenAI Codex CLI',
    description: 'OpenAI Codex CLI (codex exec --json): shell commands, file edits, reasoning, effort, conversation resume, queue and attachments. Chats are stored locally by the gateway.',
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
    offlineHint: 'is the Codex CLI installed and logged in? (--codex-command)',
    dataInfo: `Codex CLI: ${cmd}${cwd ? ` · cwd ${cwd}` : ''}${useEffortFlag ? ' · --effort' : ' · -c model_reasoning_effort'}`,
    buildArgs: ({ model: m, reasoning, resumeId }) => buildCodexArgs({ model: m, resumeId, effort: reasoning || '', effortFlag: useEffortFlag, extraArgs }),
    onEvent: codexOnEvent,
    log,
  });
}
