/*
 * Harness adapter registry for PocketHarness.
 *
 * An adapter hides one agent harness behind a small common contract:
 *   id, name, description, capabilities[], offlineHint?, cdp?, dataInfo?
 *   healthExtra() -> extra fields for /api/health
 *   projects() -> { projects: [...] }
 *   sessions(projectId, { includeTransient }) -> { project, counts, sessions }
 *   session(projectId, sessionId) -> { project, session, headEntryId, totalEntries }
 *   blocks(projectId, sessionId, { head, before, limit }) -> BlocksPage
 *   file(projectId, key) -> { path, size, mime }            (capability "files")
 *   controlStatus() -> ControlStatus payload
 *   controlModels({ pid, sid }) -> ModelsResult payload    (capability "models")
 *   controlAction(action, body) -> ControlResult payload
 *   queue(projectId, sessionId) -> { items: [...] }        (capability "queue")
 *   evaluate(expression) -> JSON value                      (capability "eval")
 *   close()
 *
 * Capabilities: view, send, interrupt, approvals, models, reasoning,
 * newChat, open, files, eval, queue, attachments, shellMode, slashCommands,
 * billing, moveSession, createProject. The app hides actions the adapter
 * lacks. CLI harnesses cover everything except eval and billing: projects are
 * folders on the PC, chats move between them, /compact and /rename work
 * everywhere (Claude Code also runs its own headless commands), shell policy
 * maps onto each CLI's permission flags, and tool-result images are served
 * through files.
 */

import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { CdpClient } from '../cdp.mjs';
import { createControl } from '../control.mjs';
import { readHostFile } from '../hostfiles.mjs';
import { createBionicAdapter } from './bionic.mjs';
import { createClaudeAdapter } from './claude.mjs';
import { createCodexAdapter } from './codex.mjs';
import { createDeepSeekAdapter } from './deepseek.mjs';
import { createAntigravityAdapter } from './antigravity.mjs';
import { createGeminiAdapter, createQwenAdapter } from './gemini.mjs';
import { createOpenCodeAdapter } from './opencode.mjs';
import { createOpenAiAdapter } from './openai.mjs';
import { createCliAdapter } from './cli.mjs';

export const ADAPTERS = [
  {
    id: 'auto',
    name: 'Auto-detect',
    description: 'Picks the first harness available on this PC: an explicitly configured CLI command (--claude-command, --dsh-command, --agy-command …), then LM Studio Bionic (when its data folder exists), then the first CLI on PATH (claude, codex, dsh, agy, gemini, qwen, opencode), then an OpenAI-compatible server on 127.0.0.1:1234 or :11434.',
    capabilities: ['view', 'send', 'interrupt', 'approvals', 'models', 'reasoning', 'newChat', 'open', 'files', 'queue', 'attachments', 'shellMode', 'slashCommands', 'moveSession', 'createProject'],
    install: 'pass --harness auto (no adapter options needed; --claude-command, --dsh-command, --agy-command … still work for the detected CLI)',
  },
  {
    id: 'bionic',
    name: 'LM Studio Bionic',
    description: 'LM Studio Bionic sessions (SQLite, read-only) + UI control over CDP. The richest adapter: projects, sub-sessions, files, approvals, model picker, queue, slash commands, usage limits, moving chats between projects and creating projects.',
    capabilities: ['view', 'send', 'interrupt', 'approvals', 'models', 'reasoning', 'newChat', 'open', 'files', 'eval', 'queue', 'attachments', 'shellMode', 'slashCommands', 'billing', 'moveSession', 'createProject'],
    install: 'run Bionic with --remote-debugging-port=9222 (scripts/start-bionic-debug.cmd)',
  },
  {
    id: 'claude',
    name: 'Claude Code',
    description: 'Claude Code CLI in headless stream-json mode: reasoning, tools, model choice (sonnet/opus/haiku + custom), effort levels, shell approval modes (--permission-mode), headless slash commands (/compact, /init, /review, /context…), projects (folders), tool images, conversation resume, queue, attachments, remote approvals of tool permissions (PermissionRequest hook) and account usage limits (5-hour and weekly windows from the Claude login).',
    capabilities: ['view', 'send', 'interrupt', 'approvals', 'models', 'reasoning', 'newChat', 'open', 'files', 'queue', 'attachments', 'shellMode', 'slashCommands', 'billing', 'moveSession', 'createProject'],
    install: 'install and log in to Claude Code (claude CLI), then pass --claude-command if it is not on PATH; options: --claude-cwd, --claude-model, --claude-permission-mode, --claude-effort, --claude-models, --claude-extra-arg',
  },
  {
    id: 'codex',
    name: 'OpenAI Codex CLI',
    description: 'OpenAI Codex CLI in JSON mode (codex exec --json): shell commands, file edits, reasoning, effort levels, shell approval modes (--sandbox / -a), slash commands (/compact, /rename), projects (folders), conversation resume, queue, attachments, remote approvals of tool permissions (PermissionRequest hook) and account usage limits (5-hour and weekly windows from the ChatGPT login).',
    capabilities: ['view', 'send', 'interrupt', 'approvals', 'models', 'reasoning', 'newChat', 'open', 'files', 'queue', 'attachments', 'shellMode', 'slashCommands', 'billing', 'moveSession', 'createProject'],
    install: 'install and log in to the Codex CLI (codex), then pass --codex-command if it is not on PATH; options: --codex-cwd, --codex-model, --codex-models, --codex-reasoning-effort, --codex-extra-arg',
  },
  {
    id: 'deepseek',
    name: 'DeepSeek Harness',
    description: 'DeepSeek Harness CLI (dsh --profile headless --json): reasoning, answers, tool calls with results, model and effort choice (agent-default-model patch), shell approval modes (permission presets), remote approvals (approval/request plugin), slash commands (/compact, /rename), projects (folders), session resume, queue and attachments.',
    capabilities: ['view', 'send', 'interrupt', 'approvals', 'models', 'reasoning', 'newChat', 'open', 'files', 'queue', 'attachments', 'shellMode', 'slashCommands', 'moveSession', 'createProject'],
    install: 'npm i -g @deepseek-ai/dsh and sign in to dsh; options: --dsh-command, --dsh-cwd, --dsh-profile, --dsh-model, --dsh-models, --dsh-provider, --dsh-effort, --dsh-effort-levels, --dsh-permission-mode, --dsh-approval-policy, --dsh-add-dir, --dsh-extra-arg',
  },
  {
    id: 'antigravity',
    name: 'Google Antigravity CLI',
    description: 'Google Antigravity CLI (agy --output-format stream-json): reasoning, answers, tool calls, model picker (agy models) and effort levels, shell approval modes (--mode / --dangerously-skip-permissions), remote approvals (PreToolUse hook), slash commands (/compact, /rename), projects (folders), conversation resume, queue and attachments.',
    capabilities: ['view', 'send', 'interrupt', 'approvals', 'models', 'reasoning', 'newChat', 'open', 'files', 'queue', 'attachments', 'shellMode', 'slashCommands', 'moveSession', 'createProject'],
    install: 'install and sign in to the Antigravity CLI (agy); options: --agy-command, --agy-cwd, --agy-model, --agy-effort, --agy-mode, --agy-skip-permissions, --agy-arg-prompt, --agy-extra-arg',
  },
  {
    id: 'gemini',
    name: 'Google Gemini CLI',
    description: 'Google Gemini CLI (gemini -p --output-format stream-json): answers, tool calls with results, model choice, shell approval modes, remote approvals (BeforeTool gate hook), slash commands (/compact, /rename), projects (folders), conversation resume, queue and attachments.',
    capabilities: ['view', 'send', 'interrupt', 'approvals', 'models', 'newChat', 'open', 'files', 'queue', 'attachments', 'shellMode', 'slashCommands', 'moveSession', 'createProject'],
    install: 'npm i -g @google/gemini-cli and log in; options: --gemini-command, --gemini-cwd, --gemini-model, --gemini-models, --gemini-approval-mode, --gemini-extra-arg',
  },
  {
    id: 'qwen',
    name: 'Qwen Code CLI',
    description: 'Qwen Code CLI (qwen --output-format stream-json): reasoning, answers, tool calls with results, model choice, shell approval modes (--approval-mode), remote approvals (PermissionRequest hook), slash commands (/compact, /rename), projects (folders), conversation resume, queue and attachments.',
    capabilities: ['view', 'send', 'interrupt', 'approvals', 'models', 'newChat', 'open', 'files', 'queue', 'attachments', 'shellMode', 'slashCommands', 'moveSession', 'createProject'],
    install: 'npm i -g @qwen-code/qwen-code and log in; options: --qwen-command, --qwen-cwd, --qwen-model, --qwen-models, --qwen-approval-mode, --qwen-extra-arg',
  },
  {
    id: 'opencode',
    name: 'OpenCode CLI',
    description: 'OpenCode CLI (opencode run --format json): answers, reasoning (--thinking), tool calls, model picker (opencode models), remote approvals (permission.ask plugin), slash commands (/compact, /rename), projects (folders), session resume, queue and attachments.',
    capabilities: ['view', 'send', 'interrupt', 'approvals', 'models', 'newChat', 'open', 'files', 'queue', 'attachments', 'slashCommands', 'moveSession', 'createProject'],
    install: 'install and log in to OpenCode (opencode); options: --opencode-command, --opencode-cwd, --opencode-model, --opencode-agent, --opencode-thinking, --opencode-extra-arg',
  },
  {
    id: 'openai',
    name: 'OpenAI-compatible API',
    description: 'Any /v1/chat/completions server: LM Studio Server, Ollama, llama.cpp, vLLM, OpenAI, DeepSeek API. Vision images from attachments, queue while a reply is streaming. Chats are stored locally by the gateway.',
    capabilities: ['view', 'send', 'interrupt', 'models', 'reasoning', 'newChat', 'open', 'files', 'queue', 'attachments'],
    install: 'start a server, e.g. LM Studio Server on http://127.0.0.1:1234/v1; pass --openai-base and --openai-key; extras: --openai-extra-body, --openai-reasoning-levels',
  },
  {
    id: 'cli',
    name: 'Generic CLI command',
    description: 'Runs a command-line harness for every prompt (prompt on stdin, stdout is the answer). Works with ollama run, aider, crush, custom scripts… Slash commands (/compact, /rename), projects (folders), queue and attachments included.',
    capabilities: ['view', 'send', 'interrupt', 'newChat', 'open', 'files', 'queue', 'attachments', 'slashCommands', 'moveSession', 'createProject'],
    install: 'pass --cli-command "<command>" (and optionally --cli-cwd, --cli-timeout)',
  },
];

export function listAdapters() {
  return ADAPTERS.map((a) => ({ ...a, capabilities: [...a.capabilities] }));
}

// CLI harnesses checked by --harness auto, in priority order.
export const AUTO_CLI_HARNESSES = [
  { id: 'claude', bin: 'claude' },
  { id: 'codex', bin: 'codex' },
  { id: 'deepseek', bin: 'dsh' },
  { id: 'antigravity', bin: 'agy' },
  { id: 'gemini', bin: 'gemini' },
  { id: 'qwen', bin: 'qwen' },
  { id: 'opencode', bin: 'opencode' },
];

/** True when `bin` is found on PATH (where.exe on Windows, command -v elsewhere). */
export function commandOnPath(bin, env = process.env) {
  const name = String(bin || '').trim();
  if (!name) return false;
  const line = process.platform === 'win32' ? `where ${name}` : `command -v ${name}`;
  try {
    const r = spawnSync(line, { shell: true, encoding: 'utf8', timeout: 5000, windowsHide: true, env, stdio: ['ignore', 'pipe', 'ignore'] });
    return r.status === 0 && String(r.stdout || '').trim().length > 0;
  } catch {
    return false;
  }
}

/**
 * Finds a usable harness on this PC for `--harness auto`.
 * Returns { id, reason } or null when nothing was found.
 */
export async function detectHarness(opts = {}) {
  for (const c of AUTO_CLI_HARNESSES) {
    if (opts.commands && opts.commands[c.id]) return { id: c.id, reason: `configured with --${c.id === 'deepseek' ? 'dsh' : c.id === 'antigravity' ? 'agy' : c.id}-command` };
  }
  const bionicHome = opts.bionicHome || path.join(os.homedir(), '.lmstudio');
  const bionicDir = path.join(bionicHome, 'apps', 'bionic');
  try {
    if (fs.existsSync(bionicDir)) return { id: 'bionic', reason: `LM Studio Bionic data found in ${bionicDir}` };
  } catch {}
  const has = typeof opts.commandOnPath === 'function' ? opts.commandOnPath : (bin) => commandOnPath(bin, opts.env || process.env);
  for (const c of AUTO_CLI_HARNESSES) {
    if (has(c.bin)) return { id: c.id, reason: `${c.bin} found on PATH` };
  }
  if (opts.probeOpenAi !== false && typeof fetch === 'function') {
    for (const url of ['http://127.0.0.1:1234/v1', 'http://127.0.0.1:11434/v1']) {
      try {
        const r = await fetch(`${url}/models`, { signal: AbortSignal.timeout(1200) });
        if (r.ok) return { id: 'openai', reason: `an OpenAI-compatible server answered at ${url}` };
      } catch {}
    }
  }
  return null;
}

/** Normalises --openai-base: adds /v1 when only scheme://host[:port] was given. */
export function normalizeOpenAiBase(raw) {
  let s = String(raw || 'http://127.0.0.1:1234/v1').trim();
  if (!/^https?:\/\//i.test(s)) s = `http://${s}`;
  s = s.replace(/\/+$/, '');
  try {
    const u = new URL(s);
    if (!u.pathname || u.pathname === '/') return `${u.origin}/v1`;
  } catch {}
  return s;
}

function parseExtraBody(raw) {
  if (!raw) return null;
  if (typeof raw === 'object') return raw;
  try {
    const j = JSON.parse(String(raw));
    return j && typeof j === 'object' && !Array.isArray(j) ? j : null;
  } catch {
    return null;
  }
}

function parseList(v) {
  if (Array.isArray(v)) return v.map((x) => String(x).trim()).filter(Boolean);
  return String(v || '').split(',').map((x) => x.trim()).filter(Boolean);
}

export async function createAdapter(opts = {}) {
  const id = String(opts.id || 'bionic').toLowerCase().trim();
  if (id === 'auto') {
    const configured = {
      claude: !!opts.claudeCommand, codex: !!opts.codexCommand, deepseek: !!opts.dshCommand,
      antigravity: !!opts.agyCommand, gemini: !!opts.geminiCommand, qwen: !!opts.qwenCommand, opencode: !!opts.opencodeCommand,
    };
    const det = await detectHarness({ bionicHome: opts.bionicHome, commands: configured });
    if (!det) {
      throw new Error('auto-detect found no harness on this PC: no LM Studio Bionic data, none of claude/codex/dsh/agy/gemini/qwen/opencode on PATH, and no OpenAI-compatible server on 127.0.0.1:1234 or :11434. Pass --harness <id> explicitly.');
    }
    if (typeof opts.log === 'function') opts.log(`[auto] harness: ${det.id} — ${det.reason}`);
    return createAdapter({ ...opts, id: det.id });
  }
  const shared = {
    dataDir: opts.dataDir,
    log: opts.log || (() => {}),
    uploads: opts.uploads || null,
    readHostFile,
  };
  if (id === 'bionic') {
    const cdp = new CdpClient({ host: '127.0.0.1', port: opts.cdpPort || 9222 });
    const control = createControl(cdp);
    return createBionicAdapter({ bionicHome: opts.bionicHome, cdp, control, uploads: opts.uploads || null });
  }
  if (id === 'claude') {
    return createClaudeAdapter({
      ...shared,
      command: opts.claudeCommand || 'claude',
      cwd: opts.claudeCwd || '',
      model: opts.claudeModel || '',
      permissionMode: opts.claudePermissionMode || undefined,
      effort: opts.claudeEffort || '',
      models: Array.isArray(opts.claudeModels) && opts.claudeModels.length ? opts.claudeModels : null,
      extraArgs: Array.isArray(opts.claudeExtraArgs) ? opts.claudeExtraArgs : [],
      timeoutMs: opts.claudeTimeoutMs || 600000,
      enableApprovals: opts.claudeApprovals !== false && opts.approvals !== false,
      approvalUrl: opts.approvalUrl || '',
      approvalToken: opts.approvalToken || '',
    });
  }
  if (id === 'codex') {
    return createCodexAdapter({
      ...shared,
      command: opts.codexCommand || 'codex',
      cwd: opts.codexCwd || '',
      model: opts.codexModel || '',
      models: Array.isArray(opts.codexModels) ? opts.codexModels : [],
      effort: opts.codexReasoningEffort || '',
      effortFlag: typeof opts.codexEffortFlag === 'boolean' ? opts.codexEffortFlag : null,
      extraArgs: Array.isArray(opts.codexExtraArgs) ? opts.codexExtraArgs : [],
      timeoutMs: opts.codexTimeoutMs || 600000,
      enableApprovals: opts.codexApprovals !== false && opts.approvals !== false,
      approvalUrl: opts.approvalUrl || '',
      approvalToken: opts.approvalToken || '',
      approvalSupport: typeof opts.codexApprovalSupport === 'boolean' ? opts.codexApprovalSupport : null,
    });
  }
  if (id === 'deepseek') {
    const add = parseList(opts.dshAddDirs);
    return createDeepSeekAdapter({
      ...shared,
      command: opts.dshCommand || 'dsh',
      cwd: opts.dshCwd || '',
      profile: opts.dshProfile || 'headless',
      permissionMode: opts.dshPermissionMode || '',
      approvalPolicy: opts.dshApprovalPolicy || '',
      addDirs: add,
      extraArgs: Array.isArray(opts.dshExtraArgs) ? opts.dshExtraArgs : [],
      timeoutMs: opts.dshTimeoutMs || 600000,
      models: parseList(opts.dshModels),
      defaultModel: opts.dshModel || '',
      provider: opts.dshProvider || '',
      reasoningLevels: parseList(opts.dshEffortLevels),
      defaultReasoning: opts.dshEffort || '',
      enableApprovals: opts.dshApprovals !== false && opts.approvals !== false,
      approvalUrl: opts.approvalUrl || '',
      approvalToken: opts.approvalToken || '',
    });
  }
  if (id === 'antigravity') {
    return createAntigravityAdapter({
      ...shared,
      command: opts.agyCommand || 'agy',
      cwd: opts.agyCwd || '',
      model: opts.agyModel || '',
      models: parseList(opts.agyModels),
      effort: opts.agyEffort || '',
      mode: opts.agyMode || '',
      skipPermissions: !!opts.agySkipPermissions,
      addDirs: Array.isArray(opts.agyAddDirs) ? opts.agyAddDirs : [],
      extraArgs: Array.isArray(opts.agyExtraArgs) ? opts.agyExtraArgs : [],
      streamInput: opts.agyStreamInput !== false,
      timeoutMs: opts.agyTimeoutMs || 600000,
      enableApprovals: opts.agyApprovals !== false && opts.approvals !== false,
      approvalUrl: opts.approvalUrl || '',
      approvalToken: opts.approvalToken || '',
    });
  }
  if (id === 'gemini') {
    return createGeminiAdapter({
      ...shared,
      command: opts.geminiCommand || 'gemini',
      cwd: opts.geminiCwd || '',
      model: opts.geminiModel || '',
      models: parseList(opts.geminiModels),
      approvalMode: opts.geminiApprovalMode === undefined ? undefined : opts.geminiApprovalMode,
      includeDirs: Array.isArray(opts.geminiIncludeDirs) ? opts.geminiIncludeDirs : [],
      extraArgs: Array.isArray(opts.geminiExtraArgs) ? opts.geminiExtraArgs : [],
      timeoutMs: opts.geminiTimeoutMs || 600000,
      enableApprovals: opts.geminiApprovals !== false && opts.approvals !== false,
      approvalUrl: opts.approvalUrl || '',
      approvalToken: opts.approvalToken || '',
    });
  }
  if (id === 'qwen') {
    return createQwenAdapter({
      ...shared,
      command: opts.qwenCommand || 'qwen',
      cwd: opts.qwenCwd || '',
      model: opts.qwenModel || '',
      models: parseList(opts.qwenModels),
      approvalMode: opts.qwenApprovalMode === undefined ? undefined : opts.qwenApprovalMode,
      extraArgs: Array.isArray(opts.qwenExtraArgs) ? opts.qwenExtraArgs : [],
      timeoutMs: opts.qwenTimeoutMs || 600000,
      enableApprovals: opts.qwenApprovals !== false && opts.approvals !== false,
      approvalUrl: opts.approvalUrl || '',
      approvalToken: opts.approvalToken || '',
    });
  }
  if (id === 'opencode') {
    return createOpenCodeAdapter({
      ...shared,
      command: opts.opencodeCommand || 'opencode',
      cwd: opts.opencodeCwd || '',
      model: opts.opencodeModel || '',
      models: parseList(opts.opencodeModels),
      agent: opts.opencodeAgent || '',
      thinking: !!opts.opencodeThinking,
      extraArgs: Array.isArray(opts.opencodeExtraArgs) ? opts.opencodeExtraArgs : [],
      timeoutMs: opts.opencodeTimeoutMs || 600000,
      enableApprovals: opts.opencodeApprovals !== false && opts.approvals !== false,
      approvalUrl: opts.approvalUrl || '',
      approvalToken: opts.approvalToken || '',
    });
  }
  if (id === 'openai') {
    return createOpenAiAdapter({
      ...shared,
      baseUrl: normalizeOpenAiBase(opts.openaiBase),
      apiKey: opts.openaiKey || '',
      extraBody: parseExtraBody(opts.openaiExtraBody),
      reasoningLevels: parseList(opts.openaiReasoningLevels),
      defaultReasoning: opts.openaiReasoningEffort || '',
    });
  }
  if (id === 'cli') {
    return createCliAdapter({
      ...shared,
      command: opts.cliCommand || '',
      cwd: opts.cliCwd || '',
      timeoutMs: opts.cliTimeoutMs || 600000,
    });
  }
  throw new Error(`Unknown harness "${id}". Known harnesses: ${ADAPTERS.map((a) => a.id).join(', ')}`);
}
