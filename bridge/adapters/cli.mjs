/*
 * Generic CLI adapter for PocketHarness (easy harness #2).
 *
 * Runs a command-line agent harness for every prompt: the prompt is written
 * to stdin (and passed in the POCKETHARNESS_PROMPT env var), stdout becomes
 * the assistant answer. Works with anything that reads a prompt from stdin
 * and prints an answer, e.g.:
 *
 *   --harness cli --cli-command "ollama run qwen2.5-coder"
 *   --harness cli --cli-command "my-agent --headless" --cli-cwd D:\repo
 *
 * Plain stdout text is collected into one assistant message (no JSON events).
 * Built on the shared agent CLI runner, so the queue (messages sent while a
 * turn runs) and attachments (uploaded / host files copied to a temp folder
 * and listed in the prompt) work the same way as for the other CLI harnesses.
 *
 * Chats are stored locally by the gateway in ~/.pocketharness/adapters/cli.json
 * under "Chats" (No Project). /compact (the command summarises the transcript
 * and starts a fresh run) and /rename are gateway-level slash commands;
 * projects are folders where the command runs.
 * Capabilities: view, send, interrupt, newChat, open, files, queue,
 * attachments, slashCommands, moveSession, createProject.
 */

import { createAgentCliAdapter, shellQuote } from './agentcli.mjs';

export function createCliAdapter({ command = '', cwd = '', timeoutMs = 10 * 60 * 1000, dataDir, uploads = null, readHostFile = null, log = () => {} } = {}) {
  const cmdLine = String(command || '').trim();
  return createAgentCliAdapter({
    id: 'cli',
    name: 'Generic CLI command',
    description: 'Runs a command-line harness per prompt (prompt on stdin, stdout is the answer). Slash commands (/compact, /rename), projects, queue and attachments included.',
    command: cmdLine,
    cwd,
    timeoutMs,
    dataDir,
    uploads,
    readHostFile,
    plain: true,
    promptVia: 'stdin',
    enableAttachments: true,
    enableQueue: true,
    slash: {
      compact: { style: 'gateway', keyword: '/compact', label: 'Compact', description: 'Summarize the conversation and continue in a fresh context' },
      rename: true,
    },
    models: [],
    offlineHint: 'configure --cli-command on the gateway',
    dataInfo: `CLI command: ${cmdLine || '(not configured)'}${cwd ? ` · cwd ${cwd}` : ''}`,
    buildArgs: () => [],
    onEvent: () => {},
    log,
  });
}

// Kept for callers that want to check how the command line is quoted.
export { shellQuote };
