/*
 * DeepSeek Harness (dsh) adapter for PocketHarness.
 *
 * Drives the official DeepSeek Harness CLI in its one-shot headless profile:
 *   dsh --profile headless --json [--session-id <id>]
 *       [--permission-mode <preset>] [--approval-policy ask|never]
 *       [--add-dir <abs path>]... [extra args...] -
 * The task text is written to stdin (`-` reads the task from stdin). stdout is
 * a newline-delimited JSON event stream (packages/bundle/headless json-stream):
 *   session      {sessionId, cwd}                 first line
 *   status       {phase: turn_start|step_start|step_end|turn_end, usage?, reason?}
 *   thinking     {text}                           committed reasoning block
 *   text         {text}                           committed assistant text block
 *   tool_call    {callId, tool, input}            once per call
 *   tool_result  {callId, status: completed|error, result, error?}
 *   final        {sessionId, reason, text}        last line (lossless answer)
 *   error        {message}                        runner failure outside a turn
 * Exit code 0 only when final.reason.kind === 'completed'; anything else is 1.
 *
 * The session id from the opening `session` event is stored per chat and
 * passed back as `--session-id <id>` on the next prompt (the cwd must match,
 * so the adapter runs in one fixed working directory).
 *
 * Models are configured in dsh itself (Settings → Models, $DSH_HOME); the
 * headless profile has no model flag.
 * /compact (gateway summarisation) and /rename are offered as slash commands;
 * projects are folders on the PC where dsh runs.
 * Capabilities: view, send, interrupt, newChat, open, files, queue,
 * attachments, slashCommands, moveSession, createProject.
 */

import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { createAgentCliAdapter, makeToolCall, makeToolResult, valueToText, toolHint, collapseWs, imagesFromContent } from './agentcli.mjs';
import { newId } from './store.mjs';

export const DEEPSEEK_APPROVAL_POLICIES = ['ask', 'never'];

// Bionic shell-approval policy -> dsh permission preset + approval policy.
// The presets ship with dsh itself (dsh-permission-presets): read-only,
// workspace-write, danger-full-access.
export const DEEPSEEK_SHELL_MODES = Object.freeze({
  off: { permissionMode: 'read-only', approvalPolicy: 'ask' },
  manualReview: { permissionMode: 'workspace-write', approvalPolicy: 'ask' },
  autoReview: { permissionMode: 'workspace-write', approvalPolicy: 'ask' },
  allowAll: { permissionMode: 'danger-full-access', approvalPolicy: 'never' },
});

/** The Bionic shell mode matching the configured --dsh-permission-mode / --dsh-approval-policy. */
export function deepseekShellModeDefault(permissionMode, approvalPolicy) {
  if (permissionMode === 'read-only') return 'off';
  if (permissionMode === 'danger-full-access') return 'allowAll';
  if (approvalPolicy === 'never') return 'off';
  return 'manualReview';
}

export function buildDeepSeekArgs({
  profile = 'headless', resumeId = '', permissionMode = '', approvalPolicy = '', addDirs = [], extraArgs = [], patchFiles = [],
} = {}) {
  const args = ['--profile', profile || 'headless', '--json'];
  for (const pf of patchFiles) if (pf) args.push('--patch', pf);
  if (resumeId) args.push('--session-id', resumeId);
  if (permissionMode) args.push('--permission-mode', permissionMode);
  if (approvalPolicy) args.push('--approval-policy', approvalPolicy);
  for (const d of addDirs) if (d) args.push('--add-dir', d);
  for (const a of extraArgs) args.push(a);
  args.push('-');
  return args;
}

// Absolute path of the Cordis plugin that answers `approval/request` for dsh.
export function dshApprovalPluginPath() {
  return path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', 'plugins', 'dsh-approval.mjs');
}

/**
 * Builds a per-run `--patch` overlay: insert the approval plugin and, when a
 * model was picked in the app, override the headless profile's default model
 * (`agent-default-model`: provider, model, reasoningEffort). A patch replaces
 * the targeted row's whole config, so all three fields are written together.
 */
export function buildDeepSeekPatch({ pluginPath = '', provider = '', model = '', reasoning = '' } = {}) {
  const q = (v) => JSON.stringify(String(v));
  const lines = [];
  if (pluginPath) {
    lines.push('- insert:');
    lines.push('    - id: pocketharness-approval');
    lines.push(`      name: ${q(pluginPath)}`);
  }
  if (model) {
    const i = model.indexOf('/');
    const prov = i > 0 ? model.slice(0, i) : (provider || 'deepseek-official');
    const m = i > 0 ? model.slice(i + 1) : model;
    lines.push('- id: agent-default-model');
    lines.push('  config:');
    lines.push(`    provider: ${q(prov)}`);
    lines.push(`    model: ${q(m)}`);
    if (reasoning) lines.push(`    reasoningEffort: ${q(reasoning)}`);
  }
  return lines.length ? lines.join('\n') + '\n' : '';
}

export function deepseekOnEvent(ev, api) {
  const type = ev && ev.type;
  if (type === 'session') {
    if (typeof ev.sessionId === 'string' && ev.sessionId) api.setResumeId(ev.sessionId);
    return;
  }
  if (type === 'thinking') {
    const text = typeof ev.text === 'string' ? ev.text : '';
    if (text.trim()) api.append({ kind: 'assistant', id: newId(), segments: [{ type: 'reasoning', text }], model: null, at: Date.now() });
    return;
  }
  if (type === 'text') {
    const text = typeof ev.text === 'string' ? ev.text : '';
    if (text.trim()) {
      api.markText();
      api.append({ kind: 'assistant', id: newId(), segments: [{ type: 'text', text }], model: null, at: Date.now() });
    }
    return;
  }
  if (type === 'tool_call') {
    const name = String(ev.tool || ev.name || 'tool');
    const input = ev.input;
    const hint = toolHint(input);
    api.append({
      kind: 'assistant',
      id: newId(),
      segments: [{
        type: 'toolCall',
        call: makeToolCall({
          id: ev.callId || null,
          name,
          title: `${name}${hint ? ` ${collapseWs(hint)}` : ''}`,
          paramsText: typeof input === 'string' ? input : valueToText(input ?? {}),
        }),
      }],
      model: null,
      at: Date.now(),
    });
    return;
  }
  if (type === 'tool_result') {
    const callId = ev.callId || null;
    let text = valueToText(ev.result);
    if (ev.error != null) {
      const em = typeof ev.error === 'string' ? ev.error : (ev.error.message || valueToText(ev.error));
      if (em) text = text ? `${text}\n${em}` : em;
    }
    const isError = ev.status === 'error' || !!ev.error;
    const images = api.storeImages(imagesFromContent(ev.result));
    const result = makeToolResult({ id: callId, text, isError, images });
    if (!api.attachResult(callId, result)) {
      const call = makeToolCall({ id: callId, name: 'tool', title: 'tool result' });
      call.result = result;
      api.append({ kind: 'toolResult', id: newId(), call, at: Date.now() });
    }
    return;
  }
  if (type === 'status') {
    if (ev.phase === 'step_end' && ev.usage && typeof ev.usage === 'object') {
      const u = ev.usage;
      const ctx = (Number(u.inputTokens ?? u.input_tokens) || 0) + (Number(u.outputTokens ?? u.output_tokens) || 0);
      if (ctx > 0) api.setContextTokens(ctx);
    }
    return;
  }
  if (type === 'final') {
    if (typeof ev.sessionId === 'string' && ev.sessionId) api.setResumeId(ev.sessionId);
    const text = typeof ev.text === 'string' ? ev.text : '';
    const reason = ev.reason;
    const kind = reason && typeof reason === 'object' ? String(reason.kind || '') : (typeof reason === 'string' ? reason : '');
    if (kind && kind !== 'completed') {
      let detail = '';
      if (reason && typeof reason === 'object') {
        const d = reason.message || reason.error || reason.detail || reason.reason || '';
        detail = typeof d === 'string' ? d : valueToText(d);
      }
      api.markError();
      api.append({
        kind: 'error',
        id: newId(),
        message: `DeepSeek Harness stopped: ${kind}${detail ? ` — ${detail}` : ''}${text.trim() && !api.hasText() ? `\n${text.trim()}` : ''}`.slice(0, 2000),
        errorCode: `deepseek_${kind}`,
        at: Date.now(),
      });
      return;
    }
    // The final event carries the lossless answer; skip it when text events already showed it.
    if (text.trim() && !api.hasText()) {
      api.markText();
      api.append({ kind: 'assistant', id: newId(), segments: [{ type: 'text', text }], model: null, at: Date.now() });
    }
    return;
  }
  if (type === 'error') {
    api.markError();
    api.append({
      kind: 'error',
      id: newId(),
      message: String(ev.message || ev.error || 'DeepSeek Harness error').slice(0, 2000),
      errorCode: 'deepseek_error',
      at: Date.now(),
    });
  }
}

export function createDeepSeekAdapter({
  command = 'dsh', cwd = '', profile = 'headless', permissionMode = '', approvalPolicy = '',
  addDirs = [], extraArgs = [], timeoutMs = 10 * 60 * 1000, dataDir, uploads = null, readHostFile = null, log = () => {},
  enableApprovals = false, approvalUrl = '', approvalToken = '',
  models = [], defaultModel = '', provider = '', reasoningLevels = [], defaultReasoning = '',
} = {}) {
  const cmd = command || 'dsh';
  const prof = profile || 'headless';
  const pluginPath = dshApprovalPluginPath();
  let approvalsOn = false;
  if (enableApprovals && approvalUrl && approvalToken) {
    try { approvalsOn = fs.existsSync(pluginPath); } catch { approvalsOn = false; }
  }
  const patchDir = path.join(dataDir || path.join(os.tmpdir(), 'pocketharness-adapters'), 'dsh-patches');
  const shellDefault = approvalsOn ? 'manualReview' : deepseekShellModeDefault(permissionMode, approvalPolicy);

  function writeRunPatch({ provider: pv, model, reasoning }) {
    const yaml = buildDeepSeekPatch({ pluginPath: approvalsOn ? pluginPath : '', provider: pv, model, reasoning });
    if (!yaml) return '';
    try {
      fs.mkdirSync(patchDir, { recursive: true });
      // Keep only the newest files: every turn writes one small overlay.
      try {
        for (const f of fs.readdirSync(patchDir)) {
          const full = path.join(patchDir, f);
          try { if (Date.now() - fs.statSync(full).mtimeMs > 6 * 3600 * 1000) fs.unlinkSync(full); } catch {}
        }
      } catch {}
      const file = path.join(patchDir, `dsh-run-${process.pid}-${Date.now().toString(36)}-${crypto.randomBytes(3).toString('hex')}.yml`);
      fs.writeFileSync(file, yaml);
      return file;
    } catch (e) {
      try { log(`[deepseek] could not write the run patch: ${e.message}`); } catch {}
      return '';
    }
  }

  return createAgentCliAdapter({
    id: 'deepseek',
    name: 'DeepSeek Harness',
    description: 'DeepSeek Harness CLI (dsh --profile headless --json): reasoning, answers, tool calls with results, model and effort choice (agent-default-model patch), shell approval modes (permission presets), remote approvals (approval/request plugin), slash commands (/compact, /rename), session resume, projects, queue and attachments. Chats are stored locally by the gateway.',
    command: cmd,
    cwd,
    timeoutMs,
    dataDir,
    uploads,
    readHostFile,
    models: [...models],
    defaultModel: defaultModel || '',
    reasoningLevels: [...reasoningLevels],
    defaultReasoning: defaultReasoning || '',
    enableAttachments: true,
    enableQueue: true,
    shellModeDefault: shellDefault,
    slash: {
      compact: { style: 'gateway', keyword: '/compact', label: 'Compact', description: 'Summarize the conversation and continue in a fresh context' },
      rename: true,
    },
    offlineHint: 'is the DeepSeek Harness CLI installed and signed in? (npm i -g @deepseek-ai/dsh; --dsh-command)',
    dataInfo: `DeepSeek Harness: ${cmd} · profile ${prof}${cwd ? ` · cwd ${cwd}` : ''}${permissionMode ? ` · permission mode ${permissionMode}` : ''}${approvalPolicy ? ` · approval ${approvalPolicy}` : ''}${approvalsOn ? ' · approvals: phone' : ''}`,
    enableApprovals: approvalsOn, approvalUrl, approvalToken,
    buildArgs: ({ model: m, reasoning, resumeId, shellMode, shellModeExplicit }) => {
      let pm = permissionMode;
      let ap = approvalPolicy;
      if (shellModeExplicit && DEEPSEEK_SHELL_MODES[shellMode]) {
        pm = DEEPSEEK_SHELL_MODES[shellMode].permissionMode;
        ap = DEEPSEEK_SHELL_MODES[shellMode].approvalPolicy;
      } else if (approvalsOn && !approvalPolicy) {
        // The base profile decides `never` from $DSH_PERMISSION_MODE, so with
        // phone approvals the gateway states `ask` explicitly.
        ap = 'ask';
      }
      const patch = writeRunPatch({ provider, model: m || '', reasoning: reasoning || '' });
      return buildDeepSeekArgs({ profile: prof, resumeId, permissionMode: pm, approvalPolicy: ap, addDirs, extraArgs, patchFiles: patch ? [patch] : [] });
    },
    onEvent: deepseekOnEvent,
    log,
  });
}
