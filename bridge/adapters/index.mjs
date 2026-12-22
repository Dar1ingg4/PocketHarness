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
 * newChat, open, files, eval, queue, attachments, shellMode, slashCommands.
 * The app hides actions the adapter lacks.
 */

import { CdpClient } from '../cdp.mjs';
import { createControl } from '../control.mjs';
import { createBionicAdapter } from './bionic.mjs';
import { createClaudeAdapter } from './claude.mjs';
import { createCodexAdapter } from './codex.mjs';
import { createOpenAiAdapter } from './openai.mjs';
import { createCliAdapter } from './cli.mjs';

export const ADAPTERS = [
  {
    id: 'bionic',
    name: 'LM Studio Bionic',
    description: 'LM Studio Bionic sessions (SQLite, read-only) + UI control over CDP. The richest adapter: projects, sub-sessions, files, approvals, model picker.',
    capabilities: ['view', 'send', 'interrupt', 'approvals', 'models', 'reasoning', 'newChat', 'open', 'files', 'eval', 'queue', 'attachments', 'shellMode', 'slashCommands'],
    install: 'run Bionic with --remote-debugging-port=9222 (scripts/start-bionic-debug.cmd)',
  },
  {
    id: 'claude',
    name: 'Claude Code',
    description: 'Claude Code CLI in headless stream-json mode: tools, model choice (sonnet/opus/haiku) and conversation resume. Chats are stored locally by the gateway.',
    capabilities: ['view', 'send', 'interrupt', 'models', 'newChat'],
    install: 'install and log in to Claude Code (claude CLI), then pass --claude-command if it is not on PATH; options: --claude-cwd, --claude-model, --claude-permission-mode',
  },
  {
    id: 'codex',
    name: 'OpenAI Codex CLI',
    description: 'OpenAI Codex CLI in JSON mode (codex exec --json): shell commands, file edits, reasoning and conversation resume. Chats are stored locally by the gateway.',
    capabilities: ['view', 'send', 'interrupt', 'newChat'],
    install: 'install and log in to the Codex CLI (codex), then pass --codex-command if it is not on PATH; options: --codex-cwd, --codex-model',
  },
  {
    id: 'openai',
    name: 'OpenAI-compatible API',
    description: 'Any /v1/chat/completions server: LM Studio Server, Ollama, llama.cpp, vLLM, OpenAI. Chats are stored locally by the gateway.',
    capabilities: ['view', 'send', 'interrupt', 'models', 'newChat'],
    install: 'start a server, e.g. LM Studio Server on http://127.0.0.1:1234/v1; pass --openai-base and --openai-key',
  },
  {
    id: 'cli',
    name: 'Generic CLI command',
    description: 'Runs a command-line harness for every prompt (prompt on stdin, stdout is the answer). Works with ollama run, aider, custom scripts…',
    capabilities: ['view', 'send', 'interrupt', 'newChat'],
    install: 'pass --cli-command "<command>" (and optionally --cli-cwd, --cli-timeout)',
  },
];

export function listAdapters() {
  return ADAPTERS.map((a) => ({ ...a, capabilities: [...a.capabilities] }));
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

export async function createAdapter(opts = {}) {
  const id = String(opts.id || 'bionic').toLowerCase().trim();
  if (id === 'bionic') {
    const cdp = new CdpClient({ host: '127.0.0.1', port: opts.cdpPort || 9222 });
    const control = createControl(cdp);
    return createBionicAdapter({ bionicHome: opts.bionicHome, cdp, control, uploads: opts.uploads || null });
  }
  if (id === 'claude') {
    return createClaudeAdapter({
      command: opts.claudeCommand || 'claude',
      cwd: opts.claudeCwd || '',
      model: opts.claudeModel || '',
      permissionMode: opts.claudePermissionMode || undefined,
      timeoutMs: opts.claudeTimeoutMs || 600000,
      dataDir: opts.dataDir,
      log: opts.log,
    });
  }
  if (id === 'codex') {
    return createCodexAdapter({
      command: opts.codexCommand || 'codex',
      cwd: opts.codexCwd || '',
      model: opts.codexModel || '',
      timeoutMs: opts.codexTimeoutMs || 600000,
      dataDir: opts.dataDir,
      log: opts.log,
    });
  }
  if (id === 'openai') {
    return createOpenAiAdapter({
      baseUrl: normalizeOpenAiBase(opts.openaiBase),
      apiKey: opts.openaiKey || '',
      dataDir: opts.dataDir,
      log: opts.log,
    });
  }
  if (id === 'cli') {
    return createCliAdapter({
      command: opts.cliCommand || '',
      cwd: opts.cliCwd || '',
      timeoutMs: opts.cliTimeoutMs || 600000,
      dataDir: opts.dataDir,
      log: opts.log,
    });
  }
  throw new Error(`Unknown harness "${id}". Known harnesses: ${ADAPTERS.map((a) => a.id).join(', ')}`);
}
