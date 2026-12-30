#!/usr/bin/env node
/*
 * PocketHarness gateway v2.7.0
 *
 * A tiny zero-dependency HTTP(S) gateway between the PocketHarness Android app
 * and an AI agent harness running on this PC.
 *
 * It handles everything that does not depend on the harness:
 *   - access control: remote-control password, pending access requests,
 *     per-device permission scopes (view/send/models/admin), "remember this
 *     device" with per-device keys derived from the PC-only master key, rate
 *     limiting, the local admin page;
 *   - the HTTP API the phone talks to (/api/auth/*, /api/admin/*, /api/projects,
 *     /api/projects/:pid/sessions/:sid/blocks, /api/control/*, ...);
 *   - the "Remote control" overlay inside the harness window (via CDP) with
 *     the Stop button that disconnects active remote devices.
 *
 * The harness itself lives behind a pluggable adapter (see adapters/):
 *   bionic      - LM Studio Bionic (SQLite + CDP; projects, approvals, models)
 *   claude      - Claude Code CLI (stream-json; tools, models, effort, resume)
 *   codex       - OpenAI Codex CLI (codex exec --json; tools, effort, resume)
 *   deepseek    - DeepSeek Harness CLI (dsh --profile headless --json)
 *   antigravity - Google Antigravity CLI (agy --output-format stream-json)
 *   gemini      - Google Gemini CLI (gemini -p --output-format stream-json)
 *   qwen        - Qwen Code CLI (qwen --output-format stream-json)
 *   opencode    - OpenCode CLI (opencode run --format json)
 *   openai      - any OpenAI-compatible /v1/chat/completions server
 *   cli         - a generic command-line harness (prompt on stdin, stdout is the answer)
 *   auto        - picks the first harness available on this PC
 *
 * Usage:
 *   node bridge.mjs [--port 8787] [--host 0.0.0.0] [--harness bionic|claude|codex|deepseek|antigravity|gemini|qwen|opencode|openai|cli|auto]
 *   node bridge.mjs --list-harnesses
 *   node bridge.mjs --set-password [password]
 *   node bridge.mjs --clear-password
 *   node bridge.mjs --list-devices
 *   node bridge.mjs --revoke-device <id>
 *   node bridge.mjs --list-audit [n]
 *   node bridge.mjs --rotate-master-key
 *
 * Access:
 *   - remote devices: the app asks the gateway to sign in using the device key
 *     it received when the PC remembered it; a remembered device gets in with
 *     no password. New devices enter the remote-control password set on this
 *     PC (--set-password or the admin page http://127.0.0.1:8787/admin), the
 *     PC user approves the request, picks permission scopes and whether to
 *     remember the device.
 *   - the master key (generated on first start, ~/.pocketharness/config.json)
 *     is never a login: it never leaves the PC and is only the root secret for
 *     the keys of remembered devices (HMAC-SHA256, one key per device).
 */

import http from 'node:http';
import https from 'node:https';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import zlib from 'node:zlib';
import crypto from 'node:crypto';
import { spawn } from 'node:child_process';
import readline from 'node:readline';
import { fileURLToPath } from 'node:url';
import { createAuth, ALL_SCOPES, PAIR_CODE_TTL_MS } from './auth.mjs';
import { createRemoteIndicator, REMOTE_ACTIVE_MS } from './indicator.mjs';
import { createKickController } from './kick.mjs';
import { createAdapter, listAdapters } from './adapters/index.mjs';
import { createUploadStore, MAX_UPLOAD_BYTES } from './uploads.mjs';
import { listHostDir, previewHostFile, hostFileForStream } from './hostfiles.mjs';
import { createEventHub, EVENTS_PROTOCOL, HEARTBEAT_MS } from './events.mjs';
import { createNetManager, buildNetStatus, probeSystem, detectInterfaces, invalidateProbe, isTailscaleAddress } from './net.mjs';
import { createAuditLog, formatAuditEvent } from './audit.mjs';
import { createDiscoveryResponder, buildDiscoveryAnswer } from './discovery.mjs';
import { pairUri, qrSvg, formatPairCode } from './qr.mjs';
import { createScheduler } from './scheduler.mjs';
import { acceptUpgrade, rejectUpgrade } from './ws.mjs';
import { createHostRegistry, HOST_METHODS } from './host.mjs';
import { collectSessionBlocks, renderExportMarkdown, buildExportJson, exportFileName } from './export.mjs';

const VERSION = '2.7.0';
const SECURITY_HEADERS = {
  'X-Content-Type-Options': 'nosniff',
  'X-Frame-Options': 'DENY',
  'Referrer-Policy': 'no-referrer',
  'Permissions-Policy': 'camera=(), microphone=(), geolocation=()',
};
const PAGE_CSP = "default-src 'self'; style-src 'self' 'unsafe-inline'; script-src 'self' 'unsafe-inline'; img-src 'self' data:; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'";
const DEFAULT_PORT = 8787;
const APP_NAME = 'pocketharness-gateway';
const CONFIG_DIR_NAME = '.pocketharness';
const LEGACY_CONFIG_DIR_NAME = '.bionic-remote';

// ---------------------------------------------------------------------------
// CLI & config
// ---------------------------------------------------------------------------

function parseArgs(argv) {
  const out = {
    port: null, host: null, bionicHome: null, cdpPort: null,
    harness: null, openaiBase: null, openaiKey: null, openaiExtraBody: null,
    openaiReasoningLevels: null, openaiReasoningEffort: null,
    cliCommand: null, cliCwd: null, cliTimeout: null,
    claudeCommand: null, claudeCwd: null, claudeModel: null, claudePermissionMode: null, claudeTimeout: null,
    noClaudeApprovals: false, noCodexApprovals: false, demo: false,
    noGeminiApprovals: false, noQwenApprovals: false, noAgyApprovals: false, noOpencodeApprovals: false, noDshApprovals: false,
    claudeEffort: null, claudeModels: null, claudeExtraArgs: [],
    codexCommand: null, codexCwd: null, codexModel: null, codexTimeout: null,
    codexModels: null, codexReasoningEffort: null, codexExtraArgs: [],
    dshCommand: null, dshCwd: null, dshProfile: null, dshPermissionMode: null, dshApprovalPolicy: null, dshTimeout: null, dshAddDirs: [], dshExtraArgs: [],
    dshModel: null, dshModels: null, dshProvider: null, dshEffort: null, dshEffortLevels: null,
    agyCommand: null, agyCwd: null, agyModel: null, agyModels: null, agyEffort: null, agyMode: null, agyTimeout: null, agyAddDirs: [], agyExtraArgs: [],
    agySkipPermissions: false, agyArgPrompt: false,
    geminiCommand: null, geminiCwd: null, geminiModel: null, geminiModels: null, geminiApprovalMode: null, geminiTimeout: null, geminiExtraArgs: [],
    qwenCommand: null, qwenCwd: null, qwenModel: null, qwenModels: null, qwenApprovalMode: null, qwenTimeout: null, qwenExtraArgs: [],
    opencodeCommand: null, opencodeCwd: null, opencodeModel: null, opencodeModels: null, opencodeAgent: null, opencodeTimeout: null, opencodeExtraArgs: [],
    opencodeThinking: false,
    noDiscovery: false, tlsCert: null, tlsKey: null, rotateMasterKey: false, listAudit: null,
    help: false, listHarnesses: false, removedFlag: null,
    setPassword: undefined, clearPassword: false, listDevices: false, revokeDevice: null,
  };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--port') out.port = Number(argv[++i]);
    else if (a === '--host') out.host = argv[++i];
    else if (a === '--bionic-home') out.bionicHome = argv[++i];
    else if (a === '--cdp-port') out.cdpPort = Number(argv[++i]);
    else if (a === '--harness') out.harness = argv[++i];
    else if (a === '--openai-base') out.openaiBase = argv[++i];
    else if (a === '--openai-key') out.openaiKey = argv[++i];
    else if (a === '--cli-command') out.cliCommand = argv[++i];
    else if (a === '--cli-cwd') out.cliCwd = argv[++i];
    else if (a === '--cli-timeout') out.cliTimeout = Number(argv[++i]);
    else if (a === '--claude-command') out.claudeCommand = argv[++i];
    else if (a === '--claude-cwd') out.claudeCwd = argv[++i];
    else if (a === '--claude-model') out.claudeModel = argv[++i];
    else if (a === '--claude-permission-mode') out.claudePermissionMode = argv[++i];
    else if (a === '--claude-timeout') out.claudeTimeout = Number(argv[++i]);
    else if (a === '--codex-command') out.codexCommand = argv[++i];
    else if (a === '--codex-cwd') out.codexCwd = argv[++i];
    else if (a === '--codex-model') out.codexModel = argv[++i];
    else if (a === '--codex-timeout') out.codexTimeout = Number(argv[++i]);
    else if (a === '--codex-models') out.codexModels = argv[++i];
    else if (a === '--codex-reasoning-effort') out.codexReasoningEffort = argv[++i];
    else if (a === '--codex-extra-arg') out.codexExtraArgs.push(argv[++i]);
    else if (a === '--claude-effort') out.claudeEffort = argv[++i];
    else if (a === '--claude-models') out.claudeModels = argv[++i];
    else if (a === '--claude-extra-arg') out.claudeExtraArgs.push(argv[++i]);
    else if (a === '--no-claude-approvals') out.noClaudeApprovals = true;
    else if (a === '--no-codex-approvals') out.noCodexApprovals = true;
    else if (a === '--no-gemini-approvals') out.noGeminiApprovals = true;
    else if (a === '--no-qwen-approvals') out.noQwenApprovals = true;
    else if (a === '--no-agy-approvals') out.noAgyApprovals = true;
    else if (a === '--no-opencode-approvals') out.noOpencodeApprovals = true;
    else if (a === '--no-dsh-approvals') out.noDshApprovals = true;
    else if (a === '--demo') out.demo = true;
    else if (a === '--dsh-command') out.dshCommand = argv[++i];
    else if (a === '--dsh-model') out.dshModel = argv[++i];
    else if (a === '--dsh-models') out.dshModels = argv[++i];
    else if (a === '--dsh-provider') out.dshProvider = argv[++i];
    else if (a === '--dsh-effort') out.dshEffort = argv[++i];
    else if (a === '--dsh-effort-levels') out.dshEffortLevels = argv[++i];
    else if (a === '--dsh-cwd') out.dshCwd = argv[++i];
    else if (a === '--dsh-profile') out.dshProfile = argv[++i];
    else if (a === '--dsh-permission-mode') out.dshPermissionMode = argv[++i];
    else if (a === '--dsh-approval-policy') out.dshApprovalPolicy = argv[++i];
    else if (a === '--dsh-add-dir') out.dshAddDirs.push(argv[++i]);
    else if (a === '--dsh-extra-arg') out.dshExtraArgs.push(argv[++i]);
    else if (a === '--dsh-timeout') out.dshTimeout = Number(argv[++i]);
    else if (a === '--agy-command') out.agyCommand = argv[++i];
    else if (a === '--agy-cwd') out.agyCwd = argv[++i];
    else if (a === '--agy-model') out.agyModel = argv[++i];
    else if (a === '--agy-models') out.agyModels = argv[++i];
    else if (a === '--agy-effort') out.agyEffort = argv[++i];
    else if (a === '--agy-mode') out.agyMode = argv[++i];
    else if (a === '--agy-add-dir') out.agyAddDirs.push(argv[++i]);
    else if (a === '--agy-extra-arg') out.agyExtraArgs.push(argv[++i]);
    else if (a === '--agy-timeout') out.agyTimeout = Number(argv[++i]);
    else if (a === '--agy-skip-permissions') out.agySkipPermissions = true;
    else if (a === '--agy-arg-prompt') out.agyArgPrompt = true;
    else if (a === '--gemini-command') out.geminiCommand = argv[++i];
    else if (a === '--gemini-cwd') out.geminiCwd = argv[++i];
    else if (a === '--gemini-model') out.geminiModel = argv[++i];
    else if (a === '--gemini-models') out.geminiModels = argv[++i];
    else if (a === '--gemini-approval-mode') out.geminiApprovalMode = argv[++i];
    else if (a === '--gemini-extra-arg') out.geminiExtraArgs.push(argv[++i]);
    else if (a === '--gemini-timeout') out.geminiTimeout = Number(argv[++i]);
    else if (a === '--qwen-command') out.qwenCommand = argv[++i];
    else if (a === '--qwen-cwd') out.qwenCwd = argv[++i];
    else if (a === '--qwen-model') out.qwenModel = argv[++i];
    else if (a === '--qwen-models') out.qwenModels = argv[++i];
    else if (a === '--qwen-approval-mode') out.qwenApprovalMode = argv[++i];
    else if (a === '--qwen-extra-arg') out.qwenExtraArgs.push(argv[++i]);
    else if (a === '--qwen-timeout') out.qwenTimeout = Number(argv[++i]);
    else if (a === '--opencode-command') out.opencodeCommand = argv[++i];
    else if (a === '--opencode-cwd') out.opencodeCwd = argv[++i];
    else if (a === '--opencode-model') out.opencodeModel = argv[++i];
    else if (a === '--opencode-models') out.opencodeModels = argv[++i];
    else if (a === '--opencode-agent') out.opencodeAgent = argv[++i];
    else if (a === '--opencode-extra-arg') out.opencodeExtraArgs.push(argv[++i]);
    else if (a === '--opencode-timeout') out.opencodeTimeout = Number(argv[++i]);
    else if (a === '--opencode-thinking') out.opencodeThinking = true;
    else if (a === '--openai-extra-body') out.openaiExtraBody = argv[++i];
    else if (a === '--openai-reasoning-levels') out.openaiReasoningLevels = argv[++i];
    else if (a === '--openai-reasoning-effort') out.openaiReasoningEffort = argv[++i];
    else if (a === '--no-discovery') out.noDiscovery = true;
    else if (a === '--tls-cert') out.tlsCert = argv[++i];
    else if (a === '--tls-key') out.tlsKey = argv[++i];
    else if (a === '--rotate-master-key') out.rotateMasterKey = true;
    else if (a === '--list-audit') {
      const next = argv[i + 1];
      if (next !== undefined && !next.startsWith('--')) { out.listAudit = Number(next) || 20; i++; }
      else out.listAudit = 20;
    }
    else if (a === '--list-harnesses') out.listHarnesses = true;
    else if (a === '--token' || a === '--print-token') out.removedFlag = a;
    else if (a === '--set-password') {
      const next = argv[i + 1];
      if (next !== undefined && !next.startsWith('--')) { out.setPassword = next; i++; }
      else out.setPassword = '';
    }
    else if (a === '--clear-password') out.clearPassword = true;
    else if (a === '--list-devices') out.listDevices = true;
    else if (a === '--revoke-device') out.revokeDevice = argv[++i] || '';
    else if (a === '-h' || a === '--help') out.help = true;
  }
  return out;
}

function usage() {
  return `PocketHarness gateway v${VERSION}

Usage:
  node bridge.mjs [options]

Options:
  --port <n>           Port to listen on (default ${DEFAULT_PORT}, env BRIDGE_PORT)
  --host <addr>        Fixed single bind (default: 127.0.0.1 plus separate Tailscale and Wi-Fi
                       listeners switched in the Connections window), env BRIDGE_HOST
  --harness <id>       Harness adapter: bionic | claude | codex | deepseek | antigravity | gemini |
                       qwen | opencode | openai | cli | auto (default bionic, env POCKETHARNESS_HARNESS).
                       'auto' probes this PC: explicitly configured CLI command → Bionic data →
                       first CLI on PATH (claude, codex, dsh, agy, gemini, qwen, opencode) →
                       local OpenAI-compatible server.
  --list-harnesses     Print the available harness adapters and exit
  --demo               Quick-try / store-review mode: the built-in echo agent (bridge/demo-agent.mjs)
                       answers prompts and new devices are approved instantly (view, send, models,
                       files; never admin, never remembered). Set the password first.
  --set-password [pw]  Set the remote-control password (asked on stdin when omitted)
  --clear-password     Remove the remote-control password
  --list-devices       Print approved remote devices and exit
  --revoke-device <id> Revoke a remote device and exit
  --list-audit [n]     Print the last n security audit events (default 20) and exit
  --rotate-master-key  Replace the master key (every remembered device must be approved again)
  --no-discovery       Do not answer LAN host-discovery probes (UDP <port>)
  --tls-cert <file>    Serve HTTPS with this certificate (PEM; use with --tls-key)
  --tls-key <file>     Private key (PEM) for --tls-cert
                       Self-signed certs: the app asks once to trust the fingerprint shown at startup (TOFU)
  -h, --help           Show this help

Bionic adapter options:
  --bionic-home <dir>  LM Studio data dir (default ~/.lmstudio, env BIONIC_HOME)
  --cdp-port <n>       Bionic remote-debugging port (default 9222, env BIONIC_CDP_PORT)

OpenAI-compatible adapter options (LM Studio Server, Ollama, llama.cpp, OpenAI, DeepSeek API, ...):
  --openai-base <url>  Server base URL (default http://127.0.0.1:1234/v1, env OPENAI_BASE_URL)
  --openai-key <key>   API key (env OPENAI_API_KEY)
  --openai-extra-body <json>        JSON merged into every chat request (e.g. chat_template_kwargs)
  --openai-reasoning-levels <list>  Enable the reasoning picker, e.g. low,medium,high (sent as reasoning_effort)
  --openai-reasoning-effort <level> Default reasoning_effort for new chats

Claude Code adapter options (--harness claude):
  --claude-command <cmd>         Claude Code CLI command (default: claude, env POCKETHARNESS_CLAUDE_COMMAND)
  --claude-cwd <dir>             Working directory (env POCKETHARNESS_CLAUDE_CWD)
  --claude-model <name>          Default model: sonnet | opus | haiku | full name
  --claude-models <list>         Comma-separated models shown in the app picker (default: sonnet,opus,haiku)
  --claude-permission-mode <m>   default | acceptEdits | plan | bypassPermissions (default: acceptEdits)
  --claude-effort <level>        low | medium | high | xhigh | max (default: the CLI default)
  --claude-extra-arg <arg>       Extra argument passed to the CLI (repeatable)
  --claude-timeout <sec>         Timeout per prompt in seconds (default 600)
  --no-claude-approvals          Do not route Claude Code tool permission prompts to the phone

Codex CLI adapter options (--harness codex):
  --codex-command <cmd>          Codex CLI command (default: codex, env POCKETHARNESS_CODEX_COMMAND)
  --codex-cwd <dir>              Working directory (env POCKETHARNESS_CODEX_CWD)
  --codex-model <name>           Model passed as --model (default: the CLI default)
  --codex-models <list>          Comma-separated models shown in the app picker (default: none)
  --codex-reasoning-effort <l>   low | medium | high | xhigh | max (--effort or -c model_reasoning_effort)
  --codex-extra-arg <arg>        Extra argument passed to the CLI (repeatable)
  --codex-timeout <sec>          Timeout per prompt in seconds (default 600)
  --no-codex-approvals           Do not route Codex CLI approval requests to the phone

DeepSeek Harness adapter options (--harness deepseek):
  --dsh-command <cmd>            dsh command (default: dsh; npm i -g @deepseek-ai/dsh)
  --dsh-cwd <dir>                Working directory (also fixes which sessions can be resumed)
  --dsh-profile <name>           dsh profile (default: headless)
  --dsh-permission-mode <preset> Passed as --permission-mode (configured dsh preset)
  --dsh-approval-policy <p>      ask | never
  --dsh-model <name>             Default model: provider/model (e.g. deepseek-official/deepseek-chat) or a bare model id
  --dsh-models <list>            Comma-separated models shown in the app picker (provider/model)
  --dsh-provider <name>          Provider route for bare model ids (default: deepseek-official)
  --dsh-effort <level>           Default reasoning effort passed to the model (e.g. low | medium | high)
  --dsh-effort-levels <list>     Comma-separated effort levels shown in the app picker
  --dsh-add-dir <path>           Extra writable directory (repeatable, absolute path)
  --dsh-extra-arg <arg>          Extra argument passed to dsh (repeatable)
  --dsh-timeout <sec>            Timeout per prompt in seconds (default 600)
  --no-dsh-approvals             Do not route DeepSeek Harness approval requests to the phone

Antigravity CLI adapter options (--harness antigravity):
  --agy-command <cmd>            agy command (default: agy)
  --agy-cwd <dir>                Working directory
  --agy-model <slug>             Default model (see 'agy models')
  --agy-models <list>            Comma-separated models added to the picker (agy models is probed too)
  --agy-effort <level>           low | medium | high | xhigh | max
  --agy-mode <mode>              accept-edits | auto | plan
  --agy-skip-permissions         Pass --dangerously-skip-permissions (approve all tools)
  --agy-add-dir <path>           Add a directory to the workspace (repeatable)
  --agy-arg-prompt               Use 'agy -p <prompt>' instead of stream-json stdin prompts
  --agy-extra-arg <arg>          Extra argument passed to agy (repeatable)
  --agy-timeout <sec>            Timeout per prompt in seconds (default 600)
  --no-agy-approvals             Do not register the PreToolUse approval hook for Antigravity

Gemini CLI adapter options (--harness gemini):
  --gemini-command <cmd>         gemini command (default: gemini)
  --gemini-cwd <dir>             Working directory
  --gemini-model <name>          Default model
  --gemini-models <list>         Comma-separated models shown in the app picker
  --gemini-approval-mode <m>     default | auto_edit | yolo | plan (default: yolo)
  --gemini-extra-arg <arg>       Extra argument passed to gemini (repeatable)
  --gemini-timeout <sec>         Timeout per prompt in seconds (default 600)
  --no-gemini-approvals          Do not route Gemini tool permissions to the phone

  With approvals on (the default) Gemini runs in yolo and a BeforeTool gate
  hook asks the phone per shell mode: off -> plan, the rest ask (autoReview
  allows file edits, allowAll skips asking).

Qwen Code adapter options (--harness qwen):
  --qwen-command <cmd>           qwen command (default: qwen)
  --qwen-cwd <dir>               Working directory
  --qwen-model <name>            Default model
  --qwen-models <list>           Comma-separated models shown in the app picker
  --qwen-approval-mode <m>       yolo | default | auto_edit | plan (default: default with approvals, else yolo)
  --no-qwen-approvals            Do not route Qwen Code PermissionRequest hooks to the phone
  --qwen-extra-arg <arg>         Extra argument passed to qwen (repeatable)
  --qwen-timeout <sec>           Timeout per prompt in seconds (default 600)

OpenCode adapter options (--harness opencode):
  --opencode-command <cmd>       opencode command (default: opencode)
  --opencode-cwd <dir>           Working directory
  --opencode-model <prov/model>  Default model (opencode models is probed for the picker)
  --opencode-models <list>       Comma-separated models added to the picker
  --opencode-agent <name>        Agent passed as --agent
  --opencode-thinking            Show reasoning (--thinking)
  --opencode-extra-arg <arg>     Extra argument passed to opencode (repeatable)
  --opencode-timeout <sec>       Timeout per prompt in seconds (default 600)

Generic CLI adapter options:
  --cli-command <cmd>  Command to run per prompt (prompt on stdin, stdout = answer; env POCKETHARNESS_CLI_COMMAND)
  --cli-cwd <dir>      Working directory for the command (env POCKETHARNESS_CLI_CWD)
  --cli-timeout <sec>  Timeout per prompt in seconds (default 600, env POCKETHARNESS_CLI_TIMEOUT)

The master key is generated on first start and stored in ~/.pocketharness/config.json.
It never leaves this PC and is only the root secret for the keys of remembered
devices. Remote devices, the password hash and their permission scopes live in
~/.pocketharness/access.json. The admin page for approving requests is at
http://127.0.0.1:8787/admin (local browser on this PC only). Tailscale and Wi-Fi
listeners are switched in the Connections window: http://127.0.0.1:8787/connections
(bridge/connections.cmd), their settings live in ~/.pocketharness/config.json.
Phone pairing QR: http://127.0.0.1:8787/pair (one-time code, 5 minutes).
Security events are appended to ~/.pocketharness/audit.jsonl (--list-audit).
`;
}

function configPaths() {
  const dir = process.env.POCKETHARNESS_HOME || path.join(os.homedir(), CONFIG_DIR_NAME);
  return { dir, file: path.join(dir, 'config.json'), accessFile: path.join(dir, 'access.json') };
}

// Seamless upgrade from the pre-rename gateway: reuse its master token and
// approved devices when the new config dir is still empty.
function migrateLegacyConfig() {
  try {
    if (process.env.POCKETHARNESS_HOME) return; // explicit config dir: never mix with legacy
    const legacy = path.join(os.homedir(), LEGACY_CONFIG_DIR_NAME);
    const cur = configPaths();
    if (fs.existsSync(cur.file) || !fs.existsSync(legacy)) return;
    fs.mkdirSync(cur.dir, { recursive: true });
    for (const name of ['config.json', 'access.json']) {
      const from = path.join(legacy, name);
      const to = path.join(cur.dir, name);
      if (!fs.existsSync(to) && fs.existsSync(from)) fs.copyFileSync(from, to);
    }
  } catch {}
}

function loadOrCreateConfig() {
  migrateLegacyConfig();
  const { dir, file } = configPaths();
  let cfg = null;
  try { cfg = JSON.parse(fs.readFileSync(file, 'utf8')); } catch {}
  if (cfg && typeof cfg.token === 'string' && cfg.token.length >= 16) {
    // Remember when this master key first appeared, so the app can suggest a rotation.
    if (!cfg.masterKeyCreatedAt) {
      cfg.masterKeyCreatedAt = typeof cfg.masterKeyRotatedAt === 'string' && cfg.masterKeyRotatedAt
        ? cfg.masterKeyRotatedAt : new Date().toISOString();
      try { fs.writeFileSync(file, JSON.stringify(cfg, null, 2) + '\n', { mode: 0o600 }); } catch {}
    }
    return { token: cfg.token, file, data: cfg };
  }
  const token = crypto.randomBytes(24).toString('hex');
  const nowIso = new Date().toISOString();
  const data = cfg && typeof cfg === 'object' && !Array.isArray(cfg)
    ? { ...cfg, token, masterKeyCreatedAt: nowIso }
    : { token, masterKeyCreatedAt: nowIso };
  try {
    fs.mkdirSync(dir, { recursive: true });
    fs.writeFileSync(file, JSON.stringify(data, null, 2) + '\n', { mode: 0o600 });
  } catch (e) {
    console.error(`warning: could not write ${file}: ${e.message}`);
  }
  return { token, file, data };
}

// Reads config.json, applies mutate(data) and writes it back, keeping every
// other field (the master key in particular) untouched.
function updateConfigData(file, mutate) {
  if (!file) return false;
  let data = {};
  try { data = JSON.parse(fs.readFileSync(file, 'utf8')) || {}; } catch {}
  if (typeof data !== 'object' || Array.isArray(data)) data = {};
  mutate(data);
  try {
    fs.writeFileSync(file, JSON.stringify(data, null, 2) + '\n', { mode: 0o600 });
    return true;
  } catch (e) {
    console.error(`warning: could not write ${file}: ${e.message}`);
    return false;
  }
}

// ---------------------------------------------------------------------------
// Global gateway state
// ---------------------------------------------------------------------------

const state = {
  adapter: null,
  auth: null,
  indicator: null,
  kick: null, // controller for "Stop" in the overlay: disconnect now, then ask "Revoke access?" for remembered devices
  remoteActivity: new Map(), // deviceId -> { id, name, scopes, remembered, firstAt, lastAt }
  token: '',
  port: DEFAULT_PORT,
  adminHtml: '',
  connectionsHtml: '',
  net: null, // listener manager: loopback + Tailscale/Wi-Fi listeners (net.mjs)
  netEnabled: { wifi: true, tailscale: true },
  configFile: '',
  legacyHost: null, // set when the gateway was started with an explicit --host
  uploads: null,
  events: null,
  audit: null, // security audit log (audit.mjs)
  pairHtml: '',
  discovery: null, // UDP LAN discovery responder (discovery.mjs)
  discoveryEnabled: false,
  tls: false, // listeners speak HTTPS
  scheduler: null, // delayed sends (scheduler.mjs)
  host: null, // phone-as-host registry (host.mjs)
  approvalToken: '', // per-run secret for /api/internal/approval (CLI PermissionRequest hooks)
  masterKey: { createdAt: null, rotatedAt: null },
  demo: false, // --demo: built-in echo agent + instant approval (never admin)
};

// Scopes granted automatically in --demo mode (no admin, never remembered).
const DEMO_SCOPES = ['view', 'send', 'models', 'userFiles', 'hostFiles'];

const ADMIN_HTML_FILE = path.join(path.dirname(fileURLToPath(import.meta.url)), 'admin.html');
const CONNECTIONS_HTML_FILE = path.join(path.dirname(fileURLToPath(import.meta.url)), 'connections.html');
const PAIR_HTML_FILE = path.join(path.dirname(fileURLToPath(import.meta.url)), 'pair.html');
const LOOPBACK_ADDRS = new Set(['127.0.0.1', '::1', '::ffff:127.0.0.1']);
const ADMIN_HEADER = 'x-pocketharness-admin';



// ---------------------------------------------------------------------------
// Request handler
// ---------------------------------------------------------------------------

function sendAdapterError(req, res, e) {
  if (e && typeof e.status === 'number' && e.code) {
    sendError(req, res, e.status, e.code, e.message);
    return;
  }
  console.error('adapter error:', e);
  if (!res.headersSent) sendError(req, res, 500, 'internal_error', (e && e.message) || 'Internal error');
  else { try { res.destroy(); } catch {} }
}

const ACTION_CAPABILITY = {
  open: 'open',
  prompt: 'send',
  interrupt: 'interrupt',
  model: 'models',
  reasoning: 'reasoning',
  new_chat: 'newChat',
  answer: 'approvals',
  queue_remove: 'queue',
  queue_edit: 'queue',
  queue_steer: 'queue',
  queue_send_now: 'queue',
  queue_move: 'queue',
  shell_mode: 'shellMode',
  slash_command: 'slashCommands',
  move_session: 'moveSession',
  create_project: 'createProject',
};

// Which file-storage permissions a prompt's attachments require.
function attachmentScopeKinds(list) {
  const out = new Set();
  for (const a of list) {
    const isHost = a && typeof a === 'object' && typeof a.hostPath === 'string' && a.hostPath.length > 0;
    out.add(isHost ? 'hostFiles' : 'userFiles');
  }
  return out;
}

// Permission scope needed for each control action (default: send).
function scopeForAction(action) {
  if (action === 'model' || action === 'reasoning') return 'models';
  // Changing the shell-command approval policy is a security-sensitive setting.
  if (action === 'shell_mode') return 'admin';
  // move_session and create_project are chat-management actions: "send" covers them.
  return 'send';
}

async function handle(req, res) {
  const started = Date.now();
  const url = new URL(req.url || '/', 'http://localhost');
  let segments;
  try {
    segments = url.pathname.split('/').filter(Boolean).map((s) => decodeURIComponent(s));
  } catch {
    sendError(req, res, 400, 'bad_request', 'Malformed URL');
    return;
  }
  const method = req.method || 'GET';

  res.on('finish', () => {
    console.log(`[${new Date().toLocaleTimeString('en-GB', { hour12: false })}] ${method} ${url.pathname}${url.search} -> ${res.statusCode} (${Date.now() - started}ms)`);
  });

  // ---- Admin page (local browser on the PC only) ---------------------------
  if (segments.length === 0 || (segments.length === 1 && segments[0] === 'admin')) {
    if (method !== 'GET' && method !== 'HEAD') { sendError(req, res, 405, 'method_not_allowed', 'Use GET'); return; }
    if (!isLoopback(req)) {
      sendPlain(req, res, 403, 'The access admin page is available only in a browser on the PC that runs the gateway.');
      return;
    }
    try {
      serveAdminPage(req, res);
    } catch (e) {
      sendPlain(req, res, 500, `Could not load admin.html: ${e.message}`);
    }
    return;
  }

  // ---- Connections window (local PC only): Tailscale / Wi-Fi switches -------
  if (segments.length === 1 && segments[0] === 'connections') {
    if (method !== 'GET' && method !== 'HEAD') { sendError(req, res, 405, 'method_not_allowed', 'Use GET'); return; }
    if (!isLoopback(req)) {
      sendPlain(req, res, 403, 'The Connections window is available only on the PC that runs the gateway.');
      return;
    }
    try {
      serveConnectionsPage(req, res);
    } catch (e) {
      sendPlain(req, res, 500, `Could not load connections.html: ${e.message}`);
    }
    return;
  }

  // ---- Pair page (local PC only): QR code + one-time code for the phone ----
  if (segments.length === 1 && segments[0] === 'pair') {
    if (method !== 'GET' && method !== 'HEAD') { sendError(req, res, 405, 'method_not_allowed', 'Use GET'); return; }
    if (!isLoopback(req)) {
      sendPlain(req, res, 403, 'The pairing page is available only on the PC that runs the gateway.');
      return;
    }
    try {
      servePairPage(req, res);
    } catch (e) {
      sendPlain(req, res, 500, `Could not load pair.html: ${e.message}`);
    }
    return;
  }

  if (segments[0] !== 'api') {
    sendError(req, res, 404, 'not_found', 'Not found');
    return;
  }
  if (method !== 'GET' && method !== 'HEAD' && method !== 'POST') {
    sendError(req, res, 405, 'method_not_allowed', 'Only GET and POST are supported');
    return;
  }

  try {
    // ---- Public auth endpoints (no bearer token) ---------------------------
    if (segments.length === 3 && segments[1] === 'auth' &&
        ['info', 'request', 'poll', 'login'].includes(segments[2])) {
      await handlePublicAuth(req, res, method, segments[2]);
      return;
    }

    // ---- Approval hook endpoint (loopback only, per-run token) -------------
    // Claude Code / Codex CLI PermissionRequest hooks call this while the CLI
    // waits for a decision. The request stays open until the phone answers
    // (POST /api/control/answer) or the turn ends.
    if (segments.length === 3 && segments[1] === 'internal' && segments[2] === 'approval') {
      if (method !== 'POST') { sendError(req, res, 405, 'method_not_allowed', 'Use POST'); return; }
      if (!isLoopback(req)) { sendError(req, res, 403, 'forbidden', 'Loopback only'); return; }
      const given = String(req.headers['x-ph-approval-token'] || '');
      const expected = state.approvalToken || '';
      let tokenOk = false;
      try {
        const a = Buffer.from(given);
        const b = Buffer.from(expected);
        tokenOk = !!expected && a.length === b.length && crypto.timingSafeEqual(a, b);
      } catch { tokenOk = false; }
      if (!tokenOk) { sendError(req, res, 403, 'forbidden', 'Bad approval token'); return; }
      let body = null;
      try { body = await readJsonBody(req); } catch (e) { sendError(req, res, 400, 'bad_request', e.message); return; }
      const approvalAdapter = state.adapter;
      if (!approvalAdapter || typeof approvalAdapter.requestApproval !== 'function') {
        sendJson(req, res, 200, { behavior: 'deny', message: 'This harness does not support remote approvals.' });
        return;
      }
      const aSid = body && typeof body.sessionId === 'string' ? body.sessionId : '';
      let decision = null;
      try {
        decision = await approvalAdapter.requestApproval(aSid, {
          toolName: body && typeof body.toolName === 'string' ? body.toolName : '',
          toolInput: body ? body.toolInput : null,
          toolInputDescription: body && typeof body.toolInputDescription === 'string' ? body.toolInputDescription : '',
          cwd: body && typeof body.cwd === 'string' ? body.cwd : '',
          hookEventName: body && typeof body.hookEventName === 'string' ? body.hookEventName : '',
          cliSessionId: body && typeof body.cliSessionId === 'string' ? body.cliSessionId : '',
        });
      } catch (e) {
        decision = { behavior: 'deny', message: `Approval error: ${(e && e.message) || e}` };
      }
      if (res.writableEnded || res.destroyed) return;
      if (decision && decision.behavior === 'allow') sendJson(req, res, 200, { behavior: 'allow' });
      else sendJson(req, res, 200, { behavior: 'deny', message: (decision && decision.message) || 'Denied.' });
      return;
    }

    // ---- Admin API: loopback admin page, master token, or a device with "admin"
    if (segments.length >= 3 && segments[1] === 'admin') {
      const adminPrincipal = authenticateReq(req);
      if (!isAdminAllowed(req, adminPrincipal)) {
        if (!adminPrincipal) sendError(req, res, 401, 'unauthorized', 'Missing or invalid bearer token (the device may have been revoked)');
        else sendError(req, res, 403, 'forbidden', 'Admin access is required');
        return;
      }
      await handleAdmin(req, res, method, segments);
      return;
    }

    // ---- Everything below needs a bearer token -----------------------------
    const principal = authenticateReq(req);
    if (!principal) {
      sendError(req, res, 401, 'unauthorized', 'Missing or invalid bearer token (the device may have been revoked)');
      return;
    }
    const adapter = state.adapter;

    // /api/auth/me — who is calling and what this device is allowed to do
    if (segments.length === 3 && segments[1] === 'auth' && segments[2] === 'me') {
      if (method !== 'GET' && method !== 'HEAD') { sendError(req, res, 405, 'method_not_allowed', 'Use GET'); return; }
      sendJson(req, res, 200, { ok: true, ...principalPayload(principal) });
      return;
    }

    // POST /api/auth/revoke-self — a device revokes itself ("Disconnect & revoke
    // access" on the phone). Its key stops working immediately.
    if (segments.length === 3 && segments[1] === 'auth' && segments[2] === 'revoke-self') {
      if (method !== 'POST') { sendError(req, res, 405, 'method_not_allowed', 'Use POST'); return; }
      const ok = !!principal.id && state.auth.revokeDevice(principal.id);
      if (principal.id) {
        state.remoteActivity.delete(principal.id);
        if (state.events) state.events.revokeDevice(principal.id);
        if (state.host) state.host.disconnectDevice(principal.id);
        refreshRemoteIndicator();
      }
      if (ok) {
        console.log(`[auth] device ${principal.id} ("${principal.name}") revoked its own access from the phone`);
        if (state.audit) state.audit.add('device.revoked_self', { deviceId: principal.id, name: principal.name });
      }
      sendJson(req, res, 200, { ok });
      return;
    }

    // POST /api/auth/disconnect — the phone's own "Disconnect" (the device
    // stays remembered, so it can sign in again without a password). The PC
    // stops counting it as an active remote device right away, so the
    // "Remote control" overlay disappears promptly. A session-only device is
    // dropped for good because the phone forgets its key on disconnect.
    if (segments.length === 3 && segments[1] === 'auth' && segments[2] === 'disconnect') {
      if (method !== 'POST') { sendError(req, res, 405, 'method_not_allowed', 'Use POST'); return; }
      const id = principal.id || '';
      const sessionOnly = !!id && !principal.remembered;
      if (id) {
        state.remoteActivity.delete(id);
        if (state.events) state.events.disconnectDevice(id);
        if (state.host) state.host.disconnectDevice(id);
        if (sessionOnly) state.auth.revokeDevice(id);
        refreshRemoteIndicator();
        console.log(`[auth] device ${id} ("${principal.name}") disconnected from the phone${sessionOnly ? ' (session device removed)' : ' (still remembered)'}`);
        if (state.audit) state.audit.add('device.disconnected', { deviceId: id, name: principal.name, remembered: !sessionOnly });
      }
      sendJson(req, res, 200, { ok: true });
      return;
    }

    // ---- Live events (SSE): one long-lived stream instead of polling ----------
    // GET /api/events — text/event-stream with hello / control.status /
    // session.updated / queue / sessions.changed / device.revoked events.
    if (segments.length === 2 && segments[1] === 'events') {
      if (method !== 'GET') { sendError(req, res, 405, 'method_not_allowed', 'Use GET'); return; }
      if (!hasScope(principal, 'view')) { denyScope(req, res, 'view'); return; }
      if (!state.events) { sendError(req, res, 503, 'events_unavailable', 'Live events are not available'); return; }
      state.events.handleStream(req, res, principal, bearerFromReq(req));
      return;
    }

    // POST /api/events/focus — { streamId, projectId, sessionId }: which session
    // the stream is watching ('' clears the focus).
    if (segments.length === 3 && segments[1] === 'events' && segments[2] === 'focus') {
      if (method !== 'POST') { sendError(req, res, 405, 'method_not_allowed', 'Use POST'); return; }
      if (!hasScope(principal, 'view')) { denyScope(req, res, 'view'); return; }
      if (!state.events) { sendError(req, res, 503, 'events_unavailable', 'Live events are not available'); return; }
      let body;
      try {
        body = await readJsonBody(req);
      } catch (e) {
        sendError(req, res, 400, 'bad_request', e.message);
        return;
      }
      state.events.handleFocus(req, res, principal, body || {});
      return;
    }

    // /api/harness — which adapter is behind this gateway
    if (segments.length === 2 && segments[1] === 'harness') {
      if (method !== 'GET' && method !== 'HEAD') { sendError(req, res, 405, 'method_not_allowed', 'Use GET'); return; }
      sendJson(req, res, 200, {
        ok: true,
        id: adapter.id,
        name: adapter.name,
        description: adapter.description || '',
        capabilities: adapter.capabilities,
        offlineHint: adapter.offlineHint || '',
      });
      return;
    }

    // POST /api/uploads — upload to the user's storage (raw bytes, name in X-File-Name).
    // Needs its own "userFiles" permission: "send" alone cannot push files.
    if (segments.length === 2 && segments[1] === 'uploads') {
      if (method !== 'POST') { sendError(req, res, 405, 'method_not_allowed', 'Use POST'); return; }
      if (!hasScope(principal, 'userFiles')) { denyScope(req, res, 'userFiles'); return; }
      if (!adapter.capabilities.includes('attachments')) {
        sendError(req, res, 400, 'not_supported', 'This harness does not support attachments');
        return;
      }
      if (!state.uploads) { sendError(req, res, 503, 'uploads_unavailable', 'Upload storage is not ready'); return; }
      let rawName = String(req.headers['x-file-name'] || '');
      try { rawName = decodeURIComponent(rawName); } catch {}
      if (!rawName) rawName = 'file';
      const mime = String(req.headers['content-type'] || 'application/octet-stream');
      let buf;
      try {
        buf = await readRawBody(req, MAX_UPLOAD_BYTES);
      } catch (e) {
        sendError(req, res, 413, 'too_large', e.message || 'Upload too large');
        return;
      }
      if (!buf.length) { sendError(req, res, 400, 'bad_request', 'Empty upload'); return; }
      try {
        const meta = state.uploads.save(buf, rawName, mime);
        state.uploads.cleanup();
        sendJson(req, res, 200, { ok: true, upload: { id: meta.id, name: meta.name, size: meta.size, mime: meta.mime } });
      } catch (e) {
        sendError(req, res, 500, 'upload_failed', e.message || 'Could not store the upload');
      }
      return;
    }

    // ---- User storage: files uploaded from the phone -------------------------
    // GET /api/user-files — files kept in the user's storage on the PC
    if (segments.length === 2 && segments[1] === 'user-files') {
      if (method === 'POST') { sendError(req, res, 405, 'method_not_allowed', 'Use GET'); return; }
      if (!hasScope(principal, 'userFiles')) { denyScope(req, res, 'userFiles'); return; }
      if (!state.uploads) { sendError(req, res, 503, 'uploads_unavailable', 'Upload storage is not ready'); return; }
      try { state.uploads.cleanup(); } catch {}
      sendJson(req, res, 200, { ok: true, files: state.uploads.list() });
      return;
    }

    // POST /api/user-files/remove — delete a file from the user's storage
    if (segments.length === 3 && segments[1] === 'user-files' && segments[2] === 'remove') {
      if (method !== 'POST') { sendError(req, res, 405, 'method_not_allowed', 'Use POST'); return; }
      if (!hasScope(principal, 'userFiles')) { denyScope(req, res, 'userFiles'); return; }
      let body;
      try {
        body = await readJsonBody(req);
      } catch (e) {
        sendError(req, res, 400, 'bad_request', e.message);
        return;
      }
      const id = body && typeof body.id === 'string' ? body.id : '';
      if (!id) { sendError(req, res, 400, 'bad_request', 'Expected JSON body {"id": "..."}'); return; }
      const ok = state.uploads ? state.uploads.remove(id) : false;
      if (!ok) { sendError(req, res, 404, 'not_found', 'File not found'); return; }
      sendJson(req, res, 200, { ok: true });
      return;
    }

    // ---- Host storage: folders and files on the PC --------------------------
    // GET /api/host-files?path= — lists a folder (no path: the home folder)
    if (segments.length === 2 && segments[1] === 'host-files') {
      if (method === 'POST') { sendError(req, res, 405, 'method_not_allowed', 'Use GET'); return; }
      if (!hasScope(principal, 'hostFiles')) { denyScope(req, res, 'hostFiles'); return; }
      const r = listHostDir(url.searchParams.get('path') || '');
      if (!r.ok) { sendError(req, res, r.status || 400, r.error, r.message || r.error); return; }
      sendJson(req, res, 200, r);
      return;
    }

    // GET /api/host-files/read?path=&base= — one host file for the file tab:
    // a text preview (up to 128 KB), or its kind/size/type for images and
    // binary files. `base` resolves relative paths (the chat working folder).
    if (segments.length === 3 && segments[1] === 'host-files' && segments[2] === 'read') {
      if (method === 'POST') { sendError(req, res, 405, 'method_not_allowed', 'Use GET'); return; }
      if (!hasScope(principal, 'hostFiles')) { denyScope(req, res, 'hostFiles'); return; }
      const r = previewHostFile(url.searchParams.get('path') || '', url.searchParams.get('base') || '');
      if (!r.ok) { sendError(req, res, r.status || 400, r.error, r.message || r.error); return; }
      sendJson(req, res, 200, r);
      return;
    }

    // GET /api/host-files/raw?path=&base= — the bytes of one host file inside
    // the shared roots (images in the file tab).
    if (segments.length === 3 && segments[1] === 'host-files' && segments[2] === 'raw') {
      if (method === 'POST') { sendError(req, res, 405, 'method_not_allowed', 'Use GET'); return; }
      if (!hasScope(principal, 'hostFiles')) { denyScope(req, res, 'hostFiles'); return; }
      const f = hostFileForStream(url.searchParams.get('path') || '', url.searchParams.get('base') || '');
      if (!f.ok) { sendError(req, res, f.status || 400, f.error, f.message || f.error); return; }
      res.writeHead(200, {
        'Content-Type': f.mime,
        'Content-Length': f.size,
        'Cache-Control': 'no-store',
        'X-Content-Type-Options': 'nosniff',
      });
      if (req.method === 'HEAD') { res.end(); return; }
      fs.createReadStream(f.path).on('error', () => { try { res.destroy(); } catch {} }).pipe(res);
      return;
    }

    // ---- Remote control -----------------------------------------------------
    if (segments.length === 3 && segments[1] === 'control') {
      const action = segments[2];

      // GET /api/control/status — control interface reachability + composer state
      if (action === 'status') {
        if (!hasScope(principal, 'view')) { denyScope(req, res, 'view'); return; }
        if (method === 'POST') { sendError(req, res, 405, 'method_not_allowed', 'Use GET'); return; }
        try {
          sendJson(req, res, 200, await adapter.controlStatus());
        } catch (e) { sendAdapterError(req, res, e); }
        return;
      }

      // GET /api/control/models — model list + reasoning levels
      if (action === 'models') {
        if (!hasScope(principal, 'models')) { denyScope(req, res, 'models'); return; }
        if (method === 'POST') { sendError(req, res, 405, 'method_not_allowed', 'Use GET'); return; }
        if (!adapter.capabilities.includes('models')) { sendJson(req, res, 200, { ok: false, error: 'not_supported' }); return; }
        try {
          const sid = url.searchParams.get('sessionId') || '';
          const pid = url.searchParams.get('projectId') || '';
          sendJson(req, res, 200, await adapter.controlModels({ pid, sid }));
        } catch (e) {
          if (e && typeof e.status === 'number' && e.code) sendAdapterError(req, res, e);
          else sendJson(req, res, 502, { ok: false, error: e.message || String(e) });
        }
        return;
      }

      // GET /api/control/slash-commands — built-in slash commands of the harness
      // (Bionic reads them live from its "/" suggestions menu).
      if (action === 'slash-commands') {
        if (!hasScope(principal, 'send')) { denyScope(req, res, 'send'); return; }
        if (method === 'POST') { sendError(req, res, 405, 'method_not_allowed', 'Use GET'); return; }
        if (!adapter.capabilities.includes('slashCommands') || typeof adapter.slashCommands !== 'function') {
          sendJson(req, res, 200, { ok: true, supported: false, commands: [] });
          return;
        }
        try {
          const pid = url.searchParams.get('projectId') || '';
          const sid = url.searchParams.get('sessionId') || '';
          sendJson(req, res, 200, await adapter.slashCommands({ pid, sid }));
        } catch (e) {
          if (e && typeof e.status === 'number' && e.code) sendAdapterError(req, res, e);
          else sendJson(req, res, 200, { ok: false, error: e.message || String(e) });
        }
        return;
      }

      // GET /api/control/billing — plan and usage limits of the harness account
      if (action === 'billing') {
        if (!hasScope(principal, 'view')) { denyScope(req, res, 'view'); return; }
        if (method === 'POST') { sendError(req, res, 405, 'method_not_allowed', 'Use GET'); return; }
        if (!adapter.capabilities.includes('billing') || typeof adapter.billing !== 'function') {
          sendJson(req, res, 200, { ok: true, supported: false, available: false, limits: [] });
          return;
        }
        try {
          const fresh = url.searchParams.get('fresh') === '1' || url.searchParams.get('fresh') === 'true';
          sendJson(req, res, 200, await adapter.billing({ fresh }));
        } catch (e) {
          if (e && typeof e.status === 'number' && e.code) sendAdapterError(req, res, e);
          else sendJson(req, res, 502, { ok: false, error: e.message || String(e) });
        }
        return;
      }

      // POST /api/control/eval — run JS in the harness renderer (Bionic debug helper)
      if (action === 'eval') {
        if (!hasScope(principal, 'admin')) { denyScope(req, res, 'admin'); return; }
        if (method !== 'POST') { sendError(req, res, 405, 'method_not_allowed', 'Use POST'); return; }
        if (!adapter.capabilities.includes('eval')) { sendJson(req, res, 200, { ok: false, error: 'not_supported' }); return; }
        let body;
        try {
          body = await readJsonBody(req);
        } catch (e) {
          sendError(req, res, 400, 'bad_request', e.message);
          return;
        }
        if (!body || typeof body.expression !== 'string' || !body.expression.trim()) {
          sendError(req, res, 400, 'bad_request', 'Expected JSON body {"expression": "..."}');
          return;
        }
        try {
          const value = await adapter.evaluate(body.expression);
          sendJson(req, res, 200, { ok: true, value: value === undefined ? null : value });
        } catch (e) {
          if (e && typeof e.status === 'number' && e.code) sendAdapterError(req, res, e);
          else sendJson(req, res, 502, { ok: false, error: e.message || String(e) });
        }
        return;
      }

      // Delayed sends: the job lives on the PC and runs even when the phone is offline.
      if (action === 'scheduled') {
        if (!hasScope(principal, 'view')) { denyScope(req, res, 'view'); return; }
        if (method === 'POST') { sendError(req, res, 405, 'method_not_allowed', 'Use GET'); return; }
        const items = state.scheduler ? state.scheduler.list({
          deviceId: principal.isMaster ? 'master' : principal.id,
          projectId: url.searchParams.get('projectId') || '',
          sessionId: url.searchParams.get('sessionId') || '',
        }) : [];
        sendJson(req, res, 200, { ok: true, items });
        return;
      }
      if (action === 'schedule' || action === 'schedule_cancel') {
        if (!hasScope(principal, 'send')) { denyScope(req, res, 'send'); return; }
        if (method !== 'POST') { sendError(req, res, 405, 'method_not_allowed', 'Use POST'); return; }
        if (!state.scheduler) { sendJson(req, res, 200, { ok: false, error: 'scheduler_unavailable' }); return; }
        let body;
        try { body = await readJsonBody(req); } catch (e) { sendError(req, res, 400, 'bad_request', e.message); return; }
        const deviceId = principal.isMaster ? 'master' : (principal.id || 'master');
        if (action === 'schedule_cancel') {
          sendJson(req, res, 200, state.scheduler.cancel(body && body.id, deviceId));
          return;
        }
        if (body && Array.isArray(body.attachments)) {
          for (const scope of attachmentScopeKinds(body.attachments)) {
            if (!hasScope(principal, scope)) { denyScope(req, res, scope); return; }
          }
        }
        const out = state.scheduler.add({
          projectId: body && body.projectId,
          sessionId: body && body.sessionId,
          text: body && body.text,
          attachments: body && body.attachments,
          sendAt: body && body.sendAt,
          deviceId,
          deviceName: principal.name || '',
        });
        sendJson(req, res, 200, out);
        return;
      }

      // POST /api/control/{open,prompt,interrupt,model,reasoning,new_chat,answer,...}
      const POST_ACTIONS = new Set(Object.keys(ACTION_CAPABILITY));
      if (POST_ACTIONS.has(action)) {
        const need = scopeForAction(action);
        if (!hasScope(principal, need)) { denyScope(req, res, need); return; }
        if (method !== 'POST') { sendError(req, res, 405, 'method_not_allowed', 'Use POST'); return; }
        const cap = ACTION_CAPABILITY[action];
        if (cap && !adapter.capabilities.includes(cap)) { sendJson(req, res, 200, { ok: false, error: 'not_supported' }); return; }
        let body;
        try {
          body = await readJsonBody(req);
        } catch (e) {
          sendError(req, res, 400, 'bad_request', e.message);
          return;
        }
        // Attachments from the user's storage ({id} / plain ids) need "userFiles";
        // files attached from the host's storage ({hostPath}) need "hostFiles".
        if (action === 'prompt' && body && Array.isArray(body.attachments)) {
          for (const scope of attachmentScopeKinds(body.attachments)) {
            if (!hasScope(principal, scope)) { denyScope(req, res, scope); return; }
          }
        }
        try {
          const out = await adapter.controlAction(action, body || {});
          if (state.events) state.events.pulse();
          sendJson(req, res, 200, out);
        } catch (e) {
          if (e && typeof e.status === 'number' && e.code) sendAdapterError(req, res, e);
          else sendJson(req, res, 502, { ok: false, error: e.message || String(e) });
        }
        return;
      }

      sendError(req, res, 404, 'not_found', 'Unknown control action');
      return;
    }

    if (method === 'POST') {
      sendError(req, res, 405, 'method_not_allowed', 'Use GET');
      return;
    }

    if (!hasScope(principal, 'view')) { denyScope(req, res, 'view'); return; }

    // GET /api/health
    if (segments.length === 2 && segments[1] === 'health') {
      let extra = {};
      try { extra = (await adapter.healthExtra()) || {}; } catch (e) { extra = {}; }
      sendJson(req, res, 200, {
        ok: true,
        app: APP_NAME,
        version: VERSION,
        hostname: os.hostname(),
        platform: process.platform,
        serverTime: Date.now(),
        events: { protocol: EVENTS_PROTOCOL, heartbeatMs: HEARTBEAT_MS },
        ...extra,
        harness: {
          id: adapter.id,
          name: adapter.name,
          capabilities: adapter.capabilities,
          offlineHint: adapter.offlineHint || '',
        },
        adapters: listAdapters(),
      });
      return;
    }

    // GET /api/search?q= — full-text search across chats (adapter-provided,
    // metadata-only fallback for harnesses without a text index).
    if (segments.length === 2 && segments[1] === 'search') {
      if (method === 'POST') { sendError(req, res, 405, 'method_not_allowed', 'Use GET'); return; }
      if (!hasScope(principal, 'view')) { denyScope(req, res, 'view'); return; }
      const q = String(url.searchParams.get('q') || '').trim().slice(0, 200);
      if (q.length < 2) { sendJson(req, res, 200, { ok: true, supported: true, results: [] }); return; }
      const limit = Math.max(1, Math.min(60, Number(url.searchParams.get('limit')) || 40));
      try {
        if (typeof adapter.search === 'function') {
          sendJson(req, res, 200, await adapter.search(q, { limit }));
          return;
        }
        const needle = q.toLowerCase();
        const pr = await adapter.projects();
        const results = [];
        for (const p of (pr && pr.projects) || []) {
          if (results.length >= limit) break;
          let ss;
          try { ss = await adapter.sessions(p.id, { includeTransient: false }); } catch { continue; }
          for (const s of (ss && ss.sessions) || []) {
            const title = String(s.title || '');
            const preview = String(s.preview || '');
            if (!title.toLowerCase().includes(needle) && !preview.toLowerCase().includes(needle)) continue;
            results.push({ projectId: p.id, sessionId: s.id, title, projectName: p.name || '', snippet: preview, ts: s.updatedAt || 0 });
            if (results.length >= limit) break;
          }
        }
        sendJson(req, res, 200, { ok: true, supported: true, source: 'titles', results });
      } catch (e) { sendAdapterError(req, res, e); }
      return;
    }

    // GET /api/projects
    if (segments.length === 2 && segments[1] === 'projects') {
      try { sendJson(req, res, 200, await adapter.projects()); } catch (e) { sendAdapterError(req, res, e); }
      return;
    }

    // GET /api/projects/:pid/sessions
    if (segments.length === 4 && segments[1] === 'projects' && segments[3] === 'sessions') {
      const includeTransient = ['1', 'true', 'yes'].includes(String(url.searchParams.get('includeTransient') || '').toLowerCase());
      try {
        sendJson(req, res, 200, await adapter.sessions(segments[2], { includeTransient }));
      } catch (e) { sendAdapterError(req, res, e); }
      return;
    }

    // GET /api/projects/:pid/sessions/:sid/queue — queued follow-up turns
    if (segments.length === 6 && segments[1] === 'projects' && segments[3] === 'sessions' && segments[5] === 'queue') {
      if (!adapter.capabilities.includes('queue') || typeof adapter.queue !== 'function') {
        sendJson(req, res, 200, { ok: true, supported: false, items: [] });
        return;
      }
      try {
        sendJson(req, res, 200, await adapter.queue(segments[2], segments[4]));
      } catch (e) { sendAdapterError(req, res, e); }
      return;
    }

    // GET /api/projects/:pid/sessions/:sid/export?format=md|json — whole chat
    if (segments.length === 6 && segments[1] === 'projects' && segments[3] === 'sessions' && segments[5] === 'export') {
      try {
        const format = String(url.searchParams.get('format') || 'md').toLowerCase() === 'json' ? 'json' : 'md';
        const pid = segments[2];
        const sid = segments[4];
        const collected = await collectSessionBlocks(adapter, pid, sid);
        let session = collected.session;
        if (!session && typeof adapter.session === 'function') {
          try { session = await adapter.session(pid, sid); } catch {}
        }
        let projectName = '';
        try {
          const all = await adapter.projects();
          const list = Array.isArray(all) ? all : (all && Array.isArray(all.projects) ? all.projects : []);
          const p = list.find((x) => x && x.id === pid);
          if (p) projectName = String(p.name || '');
        } catch {}
        const meta = {
          title: (session && session.title) || '',
          hostname: os.hostname(),
          harness: adapter.name || adapter.id || '',
          projectId: pid,
          projectName,
          sessionId: sid,
          exportedAt: new Date().toISOString(),
        };
        const filename = exportFileName(meta.title, sid, format);
        if (format === 'json') {
          sendTextFile(req, res, 200, JSON.stringify(buildExportJson(collected.blocks, meta), null, 2), 'application/json; charset=utf-8', filename);
        } else {
          sendTextFile(req, res, 200, renderExportMarkdown(collected.blocks, meta), 'text/markdown; charset=utf-8', filename);
        }
      } catch (e) { sendAdapterError(req, res, e); }
      return;
    }

    // GET /api/projects/:pid/sessions/:sid/blocks
    if (segments.length === 6 && segments[1] === 'projects' && segments[3] === 'sessions' && segments[5] === 'blocks') {
      try {
        sendJson(req, res, 200, await adapter.blocks(segments[2], segments[4], {
          head: url.searchParams.get('head'),
          before: url.searchParams.get('before'),
          limit: url.searchParams.get('limit'),
        }));
      } catch (e) { sendAdapterError(req, res, e); }
      return;
    }

    // GET /api/projects/:pid/sessions/:sid  (metadata only)
    if (segments.length === 5 && segments[1] === 'projects' && segments[3] === 'sessions') {
      try {
        sendJson(req, res, 200, await adapter.session(segments[2], segments[4]));
      } catch (e) { sendAdapterError(req, res, e); }
      return;
    }

    // GET /api/projects/:pid/files/:storeKey
    if (segments.length === 5 && segments[1] === 'projects' && segments[3] === 'files') {
      if (!adapter.capabilities.includes('files')) { sendError(req, res, 404, 'not_found', 'This harness has no files'); return; }
      let f;
      try {
        f = await adapter.file(segments[2], segments[4]);
      } catch (e) { sendAdapterError(req, res, e); return; }
      res.writeHead(200, {
        'Content-Type': f.mime,
        'Content-Length': f.size,
        'Cache-Control': 'private, max-age=3600',
        'X-Content-Type-Options': 'nosniff',
      });
      if (req.method === 'HEAD') { res.end(); return; }
      fs.createReadStream(f.path).on('error', () => { try { res.destroy(); } catch {} }).pipe(res);
      return;
    }

    sendError(req, res, 404, 'not_found', 'Not found');
  } catch (e) {
    console.error('handler error:', e);
    if (!res.headersSent) sendError(req, res, 500, 'internal_error', e.message || 'Internal error');
    else { try { res.destroy(); } catch {} }
  }
}

// ---------------------------------------------------------------------------
// Startup
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// HTTP helpers
// ---------------------------------------------------------------------------

function sendJson(req, res, status, obj) {
  const body = Buffer.from(JSON.stringify(obj));
  const headers = {
    'Content-Type': 'application/json; charset=utf-8',
    'Cache-Control': 'no-store',
    ...SECURITY_HEADERS,
  };
  const ae = String(req.headers['accept-encoding'] || '');
  if (body.length > 1024 && ae.includes('gzip')) {
    const gz = zlib.gzipSync(body, { level: 5 });
    headers['Content-Encoding'] = 'gzip';
    headers['Vary'] = 'Accept-Encoding';
    res.writeHead(status, headers);
    res.end(gz);
  } else {
    res.writeHead(status, headers);
    res.end(body);
  }
}

function sendError(req, res, status, code, message) {
  sendJson(req, res, status, { error: { code, message } });
}

/// Sends a text document as a download (chat export).
function sendTextFile(req, res, status, text, contentType, filename) {
  const body = Buffer.from(String(text), 'utf8');
  const headers = {
    'Content-Type': contentType,
    'Content-Disposition': `attachment; filename="${filename}"`,
    'Cache-Control': 'no-store',
    ...SECURITY_HEADERS,
  };
  const ae = String(req.headers['accept-encoding'] || '');
  if (body.length > 1024 && ae.includes('gzip')) {
    const gz = zlib.gzipSync(body, { level: 5 });
    headers['Content-Encoding'] = 'gzip';
    headers['Vary'] = 'Accept-Encoding';
    res.writeHead(status, headers);
    res.end(gz);
  } else {
    res.writeHead(status, headers);
    res.end(body);
  }
}

function bearerFromReq(req) {
  const h = req.headers['authorization'];
  if (typeof h !== 'string') return null;
  const m = /^Bearer\s+(.+)$/i.exec(h.trim());
  return m ? m[1].trim() : null;
}

function noteRemoteActivity(p) {
  if (!p || !p.id) return;
  const prev = state.remoteActivity.get(p.id);
  const t = Date.now();
  state.remoteActivity.set(p.id, {
    id: p.id,
    name: p.name,
    scopes: p.scopes,
    remembered: !!p.remembered,
    firstAt: prev ? prev.firstAt : t,
    lastAt: t,
  });
}

// Repaint the "Remote control" overlay now instead of waiting for its next
// 2 s tick (used when a phone disconnects or revokes itself).
function refreshRemoteIndicator() {
  if (!state.indicator) return;
  try {
    Promise.resolve(state.indicator.tick()).catch(() => {});
  } catch {}
}

// Devices that talked to the bridge during the last REMOTE_ACTIVE_MS — they
// drive the "Remote control" overlay in the Bionic window.
function getActiveRemoteDevices() {
  const t = Date.now();
  const out = [];
  for (const [id, a] of state.remoteActivity) {
    if (t - a.lastAt <= REMOTE_ACTIVE_MS) out.push({ id: a.id, name: a.name, scopes: a.scopes, remembered: !!a.remembered });
    else state.remoteActivity.delete(id);
  }
  return out;
}

function authenticateReq(req) {
  const bearer = bearerFromReq(req);
  if (!bearer || !state.auth) return null;
  const p = state.auth.authenticate(bearer, clientIp(req));
  if (p) noteRemoteActivity(p);
  return p;
}

// Called when the PC user presses ■ Stop in a device cell of the overlay inside
// Bionic: those remote devices (all of them when [ids] is not given) are
// disconnected right away. A remembered device is put on a short hold and the
// overlay then asks "Revoke access?" (✓ removes it from the remembered
// devices, ✕ keeps it); session devices are revoked for good and never ask.
// See kick.mjs.
function stopActiveRemoteDevices(ids = null) {
  const all = getActiveRemoteDevices();
  const active = Array.isArray(ids) && ids.length ? all.filter((d) => ids.includes(d.id)) : all;
  for (const d of active) state.remoteActivity.delete(d.id);
  if (!state.kick) return { disconnected: 0, held: 0, revoked: 0 };
  return state.kick.stop(active);
}

// "Revoke access" on a device cell in the overlay: disconnect those devices
// and remove them from the remembered devices for good (no question asked).
function revokeActiveRemoteDevices(ids) {
  const all = getActiveRemoteDevices();
  const wanted = Array.isArray(ids) ? ids : [];
  const active = wanted.length ? all.filter((d) => wanted.includes(d.id)) : all;
  for (const d of active) state.remoteActivity.delete(d.id);
  if (!state.kick) return { revoked: 0 };
  return state.kick.revoke(active);
}

function isLoopback(req) {
  return LOOPBACK_ADDRS.has(req.socket && req.socket.remoteAddress ? req.socket.remoteAddress : '');
}

function clientIp(req) {
  const a = req.socket && req.socket.remoteAddress ? req.socket.remoteAddress : '';
  return a.replace(/^::ffff:/, '');
}

// Admin API: a device with the "admin" scope, or the local admin page
// (loopback + a custom header that cross-origin pages cannot send).
function isAdminAllowed(req, principal) {
  if (principal && (principal.scopes || []).includes('admin')) return true;
  const h = req.headers[ADMIN_HEADER];
  return isLoopback(req) && (h === '1' || (Array.isArray(h) && h.includes('1')));
}

function hasScope(principal, scope) {
  return !!(principal && (principal.scopes || []).includes(scope));
}

function denyScope(req, res, scope) {
  sendError(req, res, 403, 'insufficient_scope', `This device is not allowed to do that (needs the "${scope}" permission)`);
  return true;
}

function principalPayload(p) {
  return {
    deviceId: p.id || null,
    name: p.name,
    platform: p.platform || null,
    scopes: p.scopes,
    isMaster: !!p.isMaster,
    remembered: !!p.remembered,
    expiresAt: p.expiresAt || null,
  };
}

function sendPlain(req, res, status, text) {
  const body = Buffer.from(String(text), 'utf8');
  res.writeHead(status, {
    'Content-Type': 'text/plain; charset=utf-8',
    'Content-Length': body.length,
    'Cache-Control': 'no-store',
    ...SECURITY_HEADERS,
  });
  res.end(req.method === 'HEAD' ? undefined : body);
}

function sendPage(req, res, html) {
  const body = Buffer.from(html, 'utf8');
  res.writeHead(200, {
    'Content-Type': 'text/html; charset=utf-8',
    'Content-Length': body.length,
    'Cache-Control': 'no-store',
    ...SECURITY_HEADERS,
    'Content-Security-Policy': PAGE_CSP,
  });
  res.end(req.method === 'HEAD' ? undefined : body);
}

function serveAdminPage(req, res) {
  if (!state.adminHtml) state.adminHtml = fs.readFileSync(ADMIN_HTML_FILE, 'utf8');
  sendPage(req, res, state.adminHtml);
}

function serveConnectionsPage(req, res) {
  if (!state.connectionsHtml) state.connectionsHtml = fs.readFileSync(CONNECTIONS_HTML_FILE, 'utf8');
  sendPage(req, res, state.connectionsHtml);
}

function servePairPage(req, res) {
  if (!state.pairHtml) state.pairHtml = fs.readFileSync(PAIR_HTML_FILE, 'utf8');
  sendPage(req, res, state.pairHtml);
}

// WebSocket upgrade for host mode: GET /api/host/ws with a device token that
// has the "host" scope. Every listener (loopback, Tailscale, Wi-Fi) forwards
// its upgrades here.
function handleUpgrade(req, socket, head) {
  let pathname = '';
  try { pathname = new URL(req.url || '/', 'http://localhost').pathname; } catch { /* ignore */ }
  if (pathname !== '/api/host/ws') {
    rejectUpgrade(socket, 404, 'Not found');
    return;
  }
  const token = bearerFromReq(req);
  const principal = token && state.auth ? state.auth.authenticate(token, clientIp(req)) : null;
  if (!principal) {
    rejectUpgrade(socket, 401, 'Missing or invalid bearer token');
    return;
  }
  if (!hasScope(principal, 'host')) {
    rejectUpgrade(socket, 403, 'This device is not allowed to act as a host (needs the "host" permission)');
    return;
  }
  if (!state.host) {
    rejectUpgrade(socket, 503, 'Host mode is not available');
    return;
  }
  const conn = acceptUpgrade(req, socket, head);
  if (!conn) return;
  noteRemoteActivity(principal);
  if (state.audit) state.audit.add('host.connected', { deviceId: principal.id, name: principal.name });
  state.host.attach(conn, principal);
  refreshRemoteIndicator();
}

// ---------------------------------------------------------------------------
// Request handler
// ---------------------------------------------------------------------------

function readRawBody(req, limit) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let size = 0;
    let done = false;
    req.on('data', (c) => {
      if (done) return;
      size += c.length;
      if (size > limit) {
        done = true;
        reject(new Error('Request body too large'));
        req.destroy();
        return;
      }
      chunks.push(c);
    });
    req.on('end', () => {
      if (!done) resolve(Buffer.concat(chunks));
    });
    req.on('error', (e) => {
      if (!done) { done = true; reject(e); }
    });
  });
}

function readJsonBody(req, limit = 1024 * 1024) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let size = 0;
    req.on('data', (c) => {
      size += c.length;
      if (size > limit) {
        reject(new Error('Request body too large'));
        req.destroy();
        return;
      }
      chunks.push(c);
    });
    req.on('end', () => {
      try {
        const text = Buffer.concat(chunks).toString('utf8');
        resolve(text.trim() ? JSON.parse(text) : {});
      } catch {
        reject(new Error('Invalid JSON body'));
      }
    });
    req.on('error', reject);
  });
}

// ---------------------------------------------------------------------------
// Access management: public auth endpoints + admin API
// ---------------------------------------------------------------------------

// Stable, non-secret identifier of this PC. It lets the phone recognise the
// same gateway behind two addresses (Tailscale and Wi-Fi) and reuse the
// device key it was given when the PC remembered it. Derived from the master
// key with a dedicated context, so rotating the master key changes it too.
function gatewayHostId() {
  if (!state.token) return '';
  return 'phh_' + crypto.createHmac('sha256', String(state.token)).update('pocketharness-host-id-v1').digest('hex').slice(0, 32);
}

function authInfoPayload() {
  return {
    ok: true,
    app: APP_NAME,
    version: VERSION,
    hostname: os.hostname(),
    hostId: gatewayHostId(),
    passwordSet: state.auth ? state.auth.passwordSet() : false,
    passwordUpdatedAt: state.auth ? state.auth.passwordUpdatedAt() : null,
  };
}

// /api/auth/info, /api/auth/request, /api/auth/poll, /api/auth/login — no bearer token needed.
async function handlePublicAuth(req, res, method, action) {
  if (action === 'info') {
    if (method !== 'GET' && method !== 'HEAD') { sendError(req, res, 405, 'method_not_allowed', 'Use GET'); return; }
    sendJson(req, res, 200, authInfoPayload());
    return;
  }
  if (method !== 'POST') { sendError(req, res, 405, 'method_not_allowed', 'Use POST'); return; }
  let body;
  try {
    body = await readJsonBody(req);
  } catch (e) {
    sendError(req, res, 400, 'bad_request', e.message);
    return;
  }
  if (action === 'login') {
    // Silent sign-in for a device the PC already remembers (or a live session
    // device): the phone sends its client id + device key and gets the token
    // back, or status "password_required" so the app asks for the password.
    const ip = clientIp(req);
    const allow = state.auth.loginAllowed(ip);
    if (!allow.ok) {
      res.setHeader('Retry-After', String(allow.retryAfter || 300));
      if (state.audit) state.audit.add('login.rate_limited', { ip });
      sendError(req, res, 429, 'too_many_attempts', 'Too many sign-in attempts. Try again later.');
      return;
    }
    const r = state.auth.login({ clientId: body.clientId, token: body.token }, ip);
    if (r.status === 'approved') {
      state.auth.noteLoginSuccess(ip);
      if (state.audit) state.audit.add('login.approved', { deviceId: r.deviceId, name: r.deviceName, ip });
      console.log(`[auth] ${r.deviceId} ("${r.deviceName}") signed in with its device key — no password needed`);
    } else if (body.token) {
      // A stale/unknown device key counts as a failed attempt (no token = a
      // fresh phone just asking, that is not a failure).
      if (state.auth.noteLoginFailure(ip) && state.audit) state.audit.add('login.rate_limited', { ip });
    }
    sendJson(req, res, 200, r);
    return;
  }
  if (action === 'request') {
    const ip = clientIp(req);
    const pairCode = typeof body.pairCode === 'string' ? body.pairCode.trim() : '';
    let v;
    if (pairCode) {
      // Scanned from the QR code on the PC: one-time code instead of the password.
      v = state.auth.usePairCode(ip, pairCode);
      if (!v.ok) {
        if (v.reason === 'too_many_attempts') {
          res.setHeader('Retry-After', String(v.retryAfter || 300));
          if (state.audit) state.audit.add('pair_code.rate_limited', { ip });
          sendError(req, res, 429, 'too_many_attempts', 'Too many wrong pairing codes. Try again later.');
          return;
        }
        if (state.audit) state.audit.add('pair_code.rejected', { ip });
        sendError(req, res, 401, 'bad_pair_code', 'The pairing code is wrong or expired. Show a fresh QR code on the PC.');
        return;
      }
    } else {
      v = state.auth.attemptPassword(ip, body.password);
      if (!v.ok) {
        if (v.reason === 'password_not_set') {
          sendError(req, res, 409, 'password_not_set', 'No remote-control password is set on the PC yet');
          return;
        }
        if (v.reason === 'too_many_attempts') {
          res.setHeader('Retry-After', String(v.retryAfter || 300));
          if (state.audit) state.audit.add('password.rate_limited', { ip });
          sendError(req, res, 429, 'too_many_attempts', 'Too many wrong password attempts. Try again later.');
          return;
        }
        if (state.audit) state.audit.add('password.rejected', { ip });
        console.log(`[auth] wrong password from ${ip}`);
        sendError(req, res, 401, 'bad_password', 'Wrong password');
        return;
      }
    }
    const out = state.auth.createRequest({ deviceName: body.deviceName, platform: body.platform, ip, clientId: body.clientId, want: body.want });
    if (state.audit) state.audit.add('request.created', { requestId: out.requestId, deviceName: body.deviceName || 'Remote device', platform: body.platform || '', ip, via: pairCode ? 'pair_code' : 'password', want: body.want === 'host' ? 'host' : undefined });
    if (state.demo) {
      // --demo: approve on the spot so a reviewer / someone trying the app can
      // get in right away. Session-only token, limited scopes, no admin.
      const approved = state.auth.approveRequest(out.requestId, { scopes: DEMO_SCOPES, remember: false });
      if (approved.ok) {
        if (state.audit) state.audit.add('request.approved', { deviceId: approved.deviceId, name: approved.deviceName, scopes: approved.scopes, remembered: false, via: 'demo' });
        console.log(`[demo] auto-approved "${body.deviceName || 'Remote device'}" from ${ip} (session only, no admin)`);
      }
    } else {
      console.log(`[auth] approve the request from "${body.deviceName || 'Remote device'}" at http://127.0.0.1:${state.port}/admin`);
    }
    sendJson(req, res, 200, { ok: true, ...out });
    return;
  }
  if (action === 'poll') {
    sendJson(req, res, 200, state.auth.pollRequest(body.requestId, body.pollToken));
    return;
  }
  sendError(req, res, 404, 'not_found', 'Unknown auth action');
}

// /api/admin/* — master token, a device with the "admin" scope, or the local admin page.
async function handleAdmin(req, res, method, segments) {
  const action = segments[2];
  if (action === 'overview') {
    if (method !== 'GET' && method !== 'HEAD') { sendError(req, res, 405, 'method_not_allowed', 'Use GET'); return; }
    sendJson(req, res, 200, { ok: true, version: VERSION, hostname: os.hostname(), masterKey: state.masterKey, ...state.auth.overview() });
    return;
  }
  // GET /api/admin/net — live Tailscale / Wi-Fi listeners, addresses and conditions
  if (action === 'net' && !segments[3] && (method === 'GET' || method === 'HEAD')) {
    sendJson(req, res, 200, await netStatusPayload());
    return;
  }
  // GET /api/admin/audit — security audit log, newest first
  if (action === 'audit' && !segments[3] && (method === 'GET' || method === 'HEAD')) {
    const q = new URL(req.url || '/', 'http://localhost').searchParams;
    sendJson(req, res, 200, { ok: true, events: state.audit ? state.audit.list(Number(q.get('limit')) || 50) : [] });
    return;
  }
  // GET /api/admin/pair — pairing QR codes + the one-time code for the phone
  if (action === 'pair' && !segments[3] && (method === 'GET' || method === 'HEAD')) {
    const q = new URL(req.url || '/', 'http://localhost').searchParams;
    sendJson(req, res, 200, pairPayload(q.get('refresh') === '1'));
    return;
  }
  // Phone as host: the local MCP server (bridge/mcp.mjs) commands the phone
  // through these loopback-only endpoints. A remote device must never drive
  // another device's screen, even with the admin scope.
  if (action === 'host') {
    if (!isLoopback(req)) {
      sendError(req, res, 403, 'local_only', 'Host mode endpoints are available only on the PC that runs the gateway');
      return;
    }
    if (!segments[3]) {
      if (method !== 'GET' && method !== 'HEAD') { sendError(req, res, 405, 'method_not_allowed', 'Use GET'); return; }
      const st = state.host ? state.host.status() : { connected: false, device: null, info: null, permissions: null, capabilities: [], connectedAt: null, lastSeen: null, pending: 0 };
      sendJson(req, res, 200, { ok: true, version: VERSION, hostname: os.hostname(), ...st });
      return;
    }
    if (method !== 'POST') { sendError(req, res, 405, 'method_not_allowed', 'Use POST'); return; }
    let hbody;
    try {
      hbody = await readJsonBody(req);
    } catch (e) {
      sendError(req, res, 400, 'bad_request', e.message);
      return;
    }
    if (segments[3] === 'command' && !segments[4]) {
      const hostMethod = String(hbody.method || '');
      if (!HOST_METHODS.includes(hostMethod)) {
        sendError(req, res, 400, 'bad_request', `Unknown host method: ${hostMethod || '(none)'}`);
        return;
      }
      const params = hbody.params && typeof hbody.params === 'object' && !Array.isArray(hbody.params) ? hbody.params : {};
      const timeoutMs = Number(hbody.timeoutMs) > 0 ? Number(hbody.timeoutMs) : undefined;
      if (!state.host) {
        sendError(req, res, 409, 'host_not_connected', 'No phone is connected as a host');
        return;
      }
      const out = await state.host.command(hostMethod, params, { timeoutMs });
      if (out && out.ok) {
        sendJson(req, res, 200, { ok: true, result: out.result === undefined ? null : out.result });
        return;
      }
      const err = (out && out.error) || { code: 'host_error', message: 'The phone reported an error' };
      const status = err.code === 'host_not_connected' ? 409
        : err.code === 'host_timeout' ? 504
        : err.code === 'host_disconnected' ? 503
        : err.code === 'bad_request' ? 400 : 502;
      sendJson(req, res, status, { ok: false, error: { code: err.code || 'host_error', message: err.message || 'The phone reported an error' } });
      return;
    }
    if (segments[3] === 'disconnect' && !segments[4]) {
      const n = state.host ? state.host.disconnectDevice(hbody.deviceId ? String(hbody.deviceId) : null) : 0;
      sendJson(req, res, 200, { ok: true, disconnected: n });
      return;
    }
    sendError(req, res, 404, 'not_found', 'Unknown host action');
    return;
  }
  if (method !== 'POST') { sendError(req, res, 405, 'method_not_allowed', 'Use POST'); return; }
  let body;
  try {
    body = await readJsonBody(req);
  } catch (e) {
    sendError(req, res, 400, 'bad_request', e.message);
    return;
  }

  // POST /api/admin/pair-code — new one-time pairing code (the old one stops working)
  if (action === 'pair-code') {
    sendJson(req, res, 200, pairPayload(true));
    return;
  }

  // POST /api/admin/net {variant, enabled} — turn a listener on/off; POST /api/admin/net/firewall — add the firewall rule
  if (action === 'net') {
    if (segments[3] === 'firewall') {
      const r = await openFirewallRule(state.port);
      invalidateProbe();
      if (!r.ok) { sendError(req, res, 400, 'firewall_unavailable', r.error || 'Cannot change the firewall on this system'); return; }
      console.log(`[net] asked Windows to allow incoming TCP ${state.port} on Private networks (administrator prompt on the PC)`);
      sendJson(req, res, 200, { ok: true, started: true });
      return;
    }
    if (!state.net) {
      sendError(req, res, 409, 'legacy_bind', 'The gateway was started with --host; restart it without --host to switch connections here');
      return;
    }
    const variant = String(body.variant || '');
    if (variant !== 'wifi' && variant !== 'tailscale') {
      sendError(req, res, 400, 'bad_variant', 'variant must be wifi or tailscale');
      return;
    }
    const on = body.enabled === true;
    state.netEnabled[variant] = on;
    updateConfigData(state.configFile, (d) => {
      if (!d.listen || typeof d.listen !== 'object' || Array.isArray(d.listen)) d.listen = {};
      d.listen[variant] = on;
    });
    await state.net.setEnabled(variant, on);
    console.log(`[net] ${variant} listener ${on ? 'enabled' : 'disabled'} in the Connections window`);
    sendJson(req, res, 200, await netStatusPayload());
    return;
  }

  if (action === 'password') {
    if (segments[3] === 'clear') {
      state.auth.clearPassword();
      if (state.audit) state.audit.add('password.cleared', { via: 'admin' });
      sendJson(req, res, 200, { ok: true, passwordSet: false });
      return;
    }
    const r = state.auth.setPassword(body.password);
    if (!r.ok) {
      const msg = r.error === 'password_too_short'
        ? `Password must be at least ${r.min} characters`
        : r.error === 'password_too_long' ? `Password must be at most ${r.max} characters` : 'Password is required';
      sendError(req, res, 400, r.error, msg);
      return;
    }
    if (state.audit) state.audit.add('password.set', { via: 'admin' });
    sendJson(req, res, 200, { ok: true, passwordSet: true });
    return;
  }

  if (action === 'approve') {
    const r = state.auth.approveRequest(body.id, { scopes: body.scopes, remember: body.remember !== false });
    if (!r.ok) {
      const status = r.error === 'unknown_request' ? 404 : 400;
      const msg = r.error === 'scopes_required' ? 'Pick at least one permission'
        : r.error === 'master_unavailable' ? 'Master key is not available on this gateway'
          : 'Request is no longer pending';
      sendError(req, res, status, r.error, msg);
      return;
    }
    if (r.replacedId) state.remoteActivity.delete(r.replacedId);
    if (state.audit) state.audit.add('request.approved', { deviceId: r.deviceId, name: r.deviceName, scopes: r.scopes, remembered: r.remembered, replacedId: r.replacedId || null });
    sendJson(req, res, 200, r);
    return;
  }

  if (action === 'deny') {
    const r = state.auth.denyRequest(body.id);
    if (!r.ok) { sendError(req, res, r.error === 'unknown_request' ? 404 : 400, r.error, 'Request is no longer pending'); return; }
    if (state.audit) state.audit.add('request.denied', { requestId: String(body.id || '') });
    sendJson(req, res, 200, { ok: true });
    return;
  }

  if (action === 'revoke') {
    const id = String(body.id || '');
    const ok = state.auth.revokeDevice(id);
    if (!ok) { sendError(req, res, 404, 'unknown_device', 'Device not found'); return; }
    state.remoteActivity.delete(id); // drop it from the Bionic overlay right away
    if (state.events) state.events.revokeDevice(id);
    if (state.host) state.host.disconnectDevice(id);
    refreshRemoteIndicator();
    if (state.audit) state.audit.add('device.revoked', { deviceId: id, via: 'admin' });
    sendJson(req, res, 200, { ok: true });
    return;
  }

  if (action === 'scopes') {
    const id = String(body.id || '');
    const r = state.auth.setDeviceScopes(id, body.scopes);
    if (!r.ok) {
      sendError(req, res, r.error === 'unknown_device' ? 404 : 400, r.error, r.error === 'scopes_required' ? 'Pick at least one permission' : 'Device not found');
      return;
    }
    const act = state.remoteActivity.get(id);
    if (act) act.scopes = r.scopes;
    if (state.audit) state.audit.add('device.scopes', { deviceId: id, scopes: r.scopes });
    sendJson(req, res, 200, r);
    return;
  }

  sendError(req, res, 404, 'not_found', 'Unknown admin action');
}

function interfaceUrls(port, host) {
  const out = [];
  if (host !== '0.0.0.0' && host !== '::') {
    out.push({ label: 'bind', url: `http://${host}:${port}` });
    return out;
  }
  const ifaces = os.networkInterfaces();
  for (const name of Object.keys(ifaces)) {
    for (const addr of ifaces[name] || []) {
      if (addr.family !== 'IPv4' || addr.internal) continue;
      let label = 'LAN';
      if (addr.address.startsWith('100.')) label = 'Tailscale';
      else if (addr.address.startsWith('192.168.') || addr.address.startsWith('10.') || /^172\.(1[6-9]|2\d|3[01])\./.test(addr.address)) label = 'LAN';
      else label = `net ${name}`;
      out.push({ label, url: `http://${addr.address}:${port}` });
    }
  }
  return out;
}

// Addresses a phone can reach right now (managed listeners or a fixed --host).
function pairAddressOptions() {
  const list = [];
  if (state.legacyHost) {
    if (state.legacyHost !== '0.0.0.0' && state.legacyHost !== '::') {
      list.push({ kind: isTailscaleAddress(state.legacyHost) ? 'tailscale' : 'wifi', address: state.legacyHost });
    } else {
      for (const u of interfaceUrls(state.port, state.legacyHost)) {
        try {
          const h = new URL(u.url).hostname;
          list.push({ kind: isTailscaleAddress(h) ? 'tailscale' : 'wifi', address: h });
        } catch {}
      }
    }
  } else if (state.net) {
    const rt = state.net.runtime();
    for (const v of ['wifi', 'tailscale']) {
      const r = rt[v];
      if (r && r.bound && r.address) list.push({ kind: v, address: r.address });
    }
  }
  return list.map((a) => ({
    ...a,
    label: a.kind === 'tailscale' ? 'Tailscale' : 'Wi-Fi',
    scheme: state.tls ? 'https' : 'http',
  }));
}

// Payload for /api/admin/pair and pair.html: the one-time code and, for every
// reachable address, the pairing URI + its QR code as SVG.
function pairPayload(refresh = false) {
  let code = state.auth ? state.auth.pairCodeStatus() : null;
  if (!code || refresh) code = state.auth ? state.auth.createPairCode(PAIR_CODE_TTL_MS) : null;
  const addresses = pairAddressOptions().map((a) => {
    const uri = pairUri({ host: a.address, port: state.port, name: os.hostname(), code: code ? code.code : '', tls: state.tls });
    return {
      kind: a.kind,
      label: a.label,
      address: a.address,
      port: state.port,
      scheme: a.scheme,
      hostPort: `${a.address}:${state.port}`,
      appAddress: state.tls ? `${a.scheme}://${a.address}:${state.port}` : `${a.address}:${state.port}`,
      uri,
      qrSvg: qrSvg(uri, { size: 300, label: 'PocketHarness pairing QR' }),
    };
  });
  return {
    ok: true,
    version: VERSION,
    hostname: os.hostname(),
    port: state.port,
    tls: !!state.tls,
    code: code ? { code: formatPairCode(code.code), expiresAt: code.expiresAt, ttlMs: PAIR_CODE_TTL_MS } : null,
    addresses,
    serverTime: Date.now(),
  };
}

// Live status for the Connections window: Tailscale / Wi-Fi listeners, their
// addresses and the numbered checklist of conditions for each variant.
async function netStatusPayload() {
  const detected = detectInterfaces();
  const probe = await probeSystem(state.port);
  return buildNetStatus({
    version: VERSION,
    hostname: os.hostname(),
    port: state.port,
    enabled: state.netEnabled,
    detected,
    probe,
    runtime: state.net ? state.net.runtime() : {},
    legacyHost: state.legacyHost,
  });
}

// "Allow…" in the Connections window: adds an inbound Windows Firewall rule
// for the gateway port on Private networks. Windows shows the UAC prompt on
// this PC; the page refreshes its conditions a few seconds later.
function openFirewallRule(port) {
  return new Promise((resolve) => {
    if (process.platform !== 'win32') { resolve({ ok: false, error: 'Windows Firewall is only available on Windows' }); return; }
    let scriptFile = '';
    try {
      const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'pocketharness-fw-'));
      scriptFile = path.join(dir, 'allow.ps1');
      const script = [
        `$rule = Get-NetFirewallRule -DisplayName 'PocketHarness gateway (TCP ${port})' -ErrorAction SilentlyContinue`,
        '$rule | Remove-NetFirewallRule -ErrorAction SilentlyContinue',
        `New-NetFirewallRule -DisplayName 'PocketHarness gateway (TCP ${port})' -Direction Inbound -Action Allow -Protocol TCP -LocalPort ${port} -Profile Private -RemoteAddress LocalSubnet | Out-Null`,
      ].join("\r\n") + "\r\n";
      fs.writeFileSync(scriptFile, script, 'utf8');
    } catch (e) {
      resolve({ ok: false, error: e.message });
      return;
    }
    const inner = `Start-Process -FilePath powershell.exe -Verb RunAs -WindowStyle Hidden -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File','${scriptFile.replace(/'/g, "''")}'`;
    let child;
    try {
      child = spawn('powershell.exe', ['-NoProfile', '-NonInteractive', '-Command', inner], { windowsHide: true, stdio: 'ignore' });
    } catch (e) {
      resolve({ ok: false, error: e.message });
      return;
    }
    child.on('error', (e) => resolve({ ok: false, error: e.message }));
    child.on('exit', (code) => {
      if (code === 0) resolve({ ok: true });
      else resolve({ ok: false, error: 'The administrator prompt was cancelled or access was denied' });
    });
  });
}

function askLine(question) {
  return new Promise((resolve) => {
    const rl = readline.createInterface({ input: process.stdin, output: process.stdout });
    rl.question(question, (answer) => { rl.close(); resolve(answer); });
  });
}

function formatDeviceLine(d) {
  const scopes = (d.scopes || []).join(', ');
  const seen = d.lastSeenAt ? new Date(d.lastSeenAt).toISOString().replace('T', ' ').slice(0, 19) : 'never';
  const kind = d.remembered ? 'remembered' : 'session';
  return `${d.id}  ${d.name} (${d.platform})  [${scopes}]  ${kind}  last seen: ${seen}`;
}

function printHarnesses() {
  const lines = [`PocketHarness gateway v${VERSION} — harness adapters:`, ''];
  for (const a of listAdapters()) {
    lines.push(`  ${a.id.padEnd(7)} ${a.name}`);
    lines.push(`          ${a.description}`);
    lines.push(`          capabilities: ${a.capabilities.join(', ')}`);
    lines.push(`          how to use: ${a.install}`);
    lines.push('');
  }
  lines.push('Pick one with: node bridge.mjs --harness <id> [adapter options]');
  return lines.join('\n');
}

async function main() {
  const args = parseArgs(process.argv.slice(2));
  if (args.help) { console.log(usage()); return; }
  if (args.listHarnesses) { console.log(printHarnesses()); return; }
  if (args.removedFlag) {
    console.error(`${args.removedFlag} was removed: the master key is no longer shown or accepted as a login.\n` +
      'It stays in ~/.pocketharness/config.json and only derives the keys of remembered devices.');
    process.exitCode = 1;
    return;
  }

  const cfg = loadOrCreateConfig();

  state.token = cfg.token;
  state.configFile = cfg.file;
  state.masterKey = {
    createdAt: typeof cfg.data.masterKeyCreatedAt === 'string' && cfg.data.masterKeyCreatedAt ? (Date.parse(cfg.data.masterKeyCreatedAt) || null) : null,
    rotatedAt: typeof cfg.data.masterKeyRotatedAt === 'string' && cfg.data.masterKeyRotatedAt ? (Date.parse(cfg.data.masterKeyRotatedAt) || null) : null,
  };
  state.audit = createAuditLog({ file: path.join(configPaths().dir, 'audit.jsonl'), log: (m) => console.log(m) });
  state.audit.loadRecent();
  state.discoveryEnabled = !args.noDiscovery && cfg.data.discovery !== false;
  const cfgListen = cfg.data && cfg.data.listen && typeof cfg.data.listen === 'object' ? cfg.data.listen : {};
  state.netEnabled = { wifi: cfgListen.wifi !== false, tailscale: cfgListen.tailscale !== false };
  state.auth = createAuth({
    file: configPaths().accessFile,
    getMasterToken: () => state.token,
    log: (m) => console.log(m),
  });

  // ---- CLI: access management ------------------------------------------------
  if (args.listAudit !== null) {
    const ev = state.audit.list(args.listAudit || 20);
    if (ev.length === 0) { console.log('No security audit events yet.'); return; }
    for (const e of ev) console.log(formatAuditEvent(e));
    return;
  }
  if (args.rotateMasterKey) {
    const newToken = crypto.randomBytes(24).toString('hex');
    const nowIso = new Date().toISOString();
    const ok = updateConfigData(cfg.file, (d) => { d.token = newToken; d.masterKeyRotatedAt = nowIso; d.masterKeyCreatedAt = nowIso; });
    if (!ok) { console.error('Could not write config.json'); process.exitCode = 1; return; }
    state.audit.add('master.rotated', { via: 'cli' });
    console.log('Master key rotated. Restart the gateway if it is running: every remembered device must now enter the password and be approved again.');
    return;
  }
  if (args.setPassword !== undefined) {
    let pw = args.setPassword;
    if (!pw) pw = await askLine('New remote-control password: ');
    const r = state.auth.setPassword(pw);
    if (!r.ok) {
      console.error(r.error === 'password_too_short'
        ? `Password must be at least ${r.min} characters`
        : r.error === 'password_too_long' ? `Password must be at most ${r.max} characters` : 'Password is required');
      process.exitCode = 1;
      return;
    }
    state.audit.add('password.set', { via: 'cli' });
    console.log(`Remote-control password saved to ${configPaths().accessFile}`);
    console.log('Start the gateway, open http://127.0.0.1:<port>/admin on this PC and approve the request from your phone.');
    return;
  }
  if (args.clearPassword) {
    state.auth.clearPassword();
    state.audit.add('password.cleared', { via: 'cli' });
    console.log('Remote-control password removed.');
    return;
  }
  if (args.listDevices) {
    const devices = state.auth.listDevices();
    if (devices.length === 0) { console.log('No approved remote devices.'); return; }
    for (const d of devices) console.log(formatDeviceLine(d));
    return;
  }
  if (args.revokeDevice !== null) {
    if (!args.revokeDevice) { console.error('Usage: node bridge.mjs --revoke-device <device-id>'); process.exitCode = 1; return; }
    const ok = state.auth.revokeDevice(args.revokeDevice);
    if (!ok) { console.error(`Device not found: ${args.revokeDevice}`); process.exitCode = 1; return; }
    state.audit.add('device.revoked', { deviceId: args.revokeDevice, via: 'cli' });
    console.log(`Revoked ${args.revokeDevice}`);
    return;
  }

  // ---- Harness adapter ---------------------------------------------------------
  const uploads = createUploadStore(path.join(configPaths().dir, 'uploads'));
  try { uploads.cleanup(); } catch {}
  state.uploads = uploads;
  // Remote approvals: the CLI's PermissionRequest hook posts to this loopback
  // endpoint with a per-run token; the gateway waits for the phone's answer.
  state.approvalToken = crypto.randomBytes(24).toString('hex');
  const approvalPort = args.port || Number(process.env.BRIDGE_PORT) || DEFAULT_PORT;
  const approvalUrl = `http://127.0.0.1:${approvalPort}/api/internal/approval`;
  if (args.demo) {
    // Demo / store-review mode: the built-in echo agent answers prompts and
    // handlePublicAuth approves new devices on the spot (never admin, never remembered).
    args.harness = 'cli';
    const demoAgent = path.join(path.dirname(fileURLToPath(import.meta.url)), 'demo-agent.mjs');
    args.cliCommand = `node "${demoAgent}"`;
    state.demo = true;
    console.log('[demo] demo mode: built-in echo agent; new devices are approved automatically (view, send, models, files; no admin, not remembered)');
  }
  const harnessId = args.harness || process.env.POCKETHARNESS_HARNESS || 'bionic';
  let adapter;
  try {
    adapter = await createAdapter({
      uploads,
      id: harnessId,
      log: (m) => console.log(m),
      approvalUrl,
      approvalToken: state.approvalToken,
      claudeApprovals: !args.noClaudeApprovals && process.env.POCKETHARNESS_CLAUDE_APPROVALS !== '0',
      codexApprovals: !args.noCodexApprovals && process.env.POCKETHARNESS_CODEX_APPROVALS !== '0',
      geminiApprovals: !args.noGeminiApprovals && process.env.POCKETHARNESS_GEMINI_APPROVALS !== '0',
      qwenApprovals: !args.noQwenApprovals && process.env.POCKETHARNESS_QWEN_APPROVALS !== '0',
      agyApprovals: !args.noAgyApprovals && process.env.POCKETHARNESS_AGY_APPROVALS !== '0',
      opencodeApprovals: !args.noOpencodeApprovals && process.env.POCKETHARNESS_OPENCODE_APPROVALS !== '0',
      dshApprovals: !args.noDshApprovals && process.env.POCKETHARNESS_DSH_APPROVALS !== '0',
      bionicHome: args.bionicHome || process.env.BIONIC_HOME || path.join(os.homedir(), '.lmstudio'),
      cdpPort: args.cdpPort || Number(process.env.BIONIC_CDP_PORT) || 9222,
      openaiBase: args.openaiBase || process.env.OPENAI_BASE_URL || 'http://127.0.0.1:1234/v1',
      openaiKey: args.openaiKey || process.env.OPENAI_API_KEY || '',
      openaiExtraBody: args.openaiExtraBody || process.env.POCKETHARNESS_OPENAI_EXTRA_BODY || null,
      openaiReasoningLevels: args.openaiReasoningLevels || process.env.POCKETHARNESS_OPENAI_REASONING_LEVELS || '',
      openaiReasoningEffort: args.openaiReasoningEffort || process.env.POCKETHARNESS_OPENAI_REASONING_EFFORT || '',
      cliCommand: args.cliCommand || process.env.POCKETHARNESS_CLI_COMMAND || '',
      cliCwd: args.cliCwd || process.env.POCKETHARNESS_CLI_CWD || '',
      cliTimeoutMs: (args.cliTimeout || Number(process.env.POCKETHARNESS_CLI_TIMEOUT) || 600) * 1000,
      claudeCommand: args.claudeCommand || process.env.POCKETHARNESS_CLAUDE_COMMAND || '',
      claudeCwd: args.claudeCwd || process.env.POCKETHARNESS_CLAUDE_CWD || '',
      claudeModel: args.claudeModel || process.env.POCKETHARNESS_CLAUDE_MODEL || '',
      claudePermissionMode: args.claudePermissionMode || process.env.POCKETHARNESS_CLAUDE_PERMISSION_MODE || '',
      claudeEffort: args.claudeEffort || process.env.POCKETHARNESS_CLAUDE_EFFORT || '',
      claudeModels: args.claudeModels || process.env.POCKETHARNESS_CLAUDE_MODELS || '',
      claudeExtraArgs: args.claudeExtraArgs,
      claudeTimeoutMs: (args.claudeTimeout || Number(process.env.POCKETHARNESS_CLAUDE_TIMEOUT) || 600) * 1000,
      codexCommand: args.codexCommand || process.env.POCKETHARNESS_CODEX_COMMAND || '',
      codexCwd: args.codexCwd || process.env.POCKETHARNESS_CODEX_CWD || '',
      codexModel: args.codexModel || process.env.POCKETHARNESS_CODEX_MODEL || '',
      codexModels: args.codexModels || process.env.POCKETHARNESS_CODEX_MODELS || '',
      codexReasoningEffort: args.codexReasoningEffort || process.env.POCKETHARNESS_CODEX_REASONING_EFFORT || '',
      codexExtraArgs: args.codexExtraArgs,
      codexTimeoutMs: (args.codexTimeout || Number(process.env.POCKETHARNESS_CODEX_TIMEOUT) || 600) * 1000,
      dshCommand: args.dshCommand || process.env.POCKETHARNESS_DSH_COMMAND || '',
      dshCwd: args.dshCwd || process.env.POCKETHARNESS_DSH_CWD || '',
      dshProfile: args.dshProfile || process.env.POCKETHARNESS_DSH_PROFILE || '',
      dshPermissionMode: args.dshPermissionMode || process.env.POCKETHARNESS_DSH_PERMISSION_MODE || '',
      dshApprovalPolicy: args.dshApprovalPolicy || process.env.POCKETHARNESS_DSH_APPROVAL_POLICY || '',
      dshModel: args.dshModel || process.env.POCKETHARNESS_DSH_MODEL || '',
      dshModels: args.dshModels || process.env.POCKETHARNESS_DSH_MODELS || '',
      dshProvider: args.dshProvider || process.env.POCKETHARNESS_DSH_PROVIDER || '',
      dshEffort: args.dshEffort || process.env.POCKETHARNESS_DSH_EFFORT || '',
      dshEffortLevels: args.dshEffortLevels || process.env.POCKETHARNESS_DSH_EFFORT_LEVELS || '',
      dshAddDirs: args.dshAddDirs,
      dshExtraArgs: args.dshExtraArgs,
      dshTimeoutMs: (args.dshTimeout || Number(process.env.POCKETHARNESS_DSH_TIMEOUT) || 600) * 1000,
      agyCommand: args.agyCommand || process.env.POCKETHARNESS_AGY_COMMAND || '',
      agyCwd: args.agyCwd || process.env.POCKETHARNESS_AGY_CWD || '',
      agyModel: args.agyModel || process.env.POCKETHARNESS_AGY_MODEL || '',
      agyModels: args.agyModels || process.env.POCKETHARNESS_AGY_MODELS || '',
      agyEffort: args.agyEffort || process.env.POCKETHARNESS_AGY_EFFORT || '',
      agyMode: args.agyMode || process.env.POCKETHARNESS_AGY_MODE || '',
      agySkipPermissions: args.agySkipPermissions || process.env.POCKETHARNESS_AGY_SKIP_PERMISSIONS === '1',
      agyAddDirs: args.agyAddDirs,
      agyExtraArgs: args.agyExtraArgs,
      agyStreamInput: !args.agyArgPrompt && process.env.POCKETHARNESS_AGY_ARG_PROMPT !== '1',
      agyTimeoutMs: (args.agyTimeout || Number(process.env.POCKETHARNESS_AGY_TIMEOUT) || 600) * 1000,
      geminiCommand: args.geminiCommand || process.env.POCKETHARNESS_GEMINI_COMMAND || '',
      geminiCwd: args.geminiCwd || process.env.POCKETHARNESS_GEMINI_CWD || '',
      geminiModel: args.geminiModel || process.env.POCKETHARNESS_GEMINI_MODEL || '',
      geminiModels: args.geminiModels || process.env.POCKETHARNESS_GEMINI_MODELS || '',
      geminiApprovalMode: args.geminiApprovalMode !== null ? args.geminiApprovalMode : (process.env.POCKETHARNESS_GEMINI_APPROVAL_MODE || undefined),
      geminiExtraArgs: args.geminiExtraArgs,
      geminiTimeoutMs: (args.geminiTimeout || Number(process.env.POCKETHARNESS_GEMINI_TIMEOUT) || 600) * 1000,
      qwenCommand: args.qwenCommand || process.env.POCKETHARNESS_QWEN_COMMAND || '',
      qwenCwd: args.qwenCwd || process.env.POCKETHARNESS_QWEN_CWD || '',
      qwenModel: args.qwenModel || process.env.POCKETHARNESS_QWEN_MODEL || '',
      qwenModels: args.qwenModels || process.env.POCKETHARNESS_QWEN_MODELS || '',
      qwenApprovalMode: args.qwenApprovalMode !== null ? args.qwenApprovalMode : (process.env.POCKETHARNESS_QWEN_APPROVAL_MODE || undefined),
      qwenExtraArgs: args.qwenExtraArgs,
      qwenTimeoutMs: (args.qwenTimeout || Number(process.env.POCKETHARNESS_QWEN_TIMEOUT) || 600) * 1000,
      opencodeCommand: args.opencodeCommand || process.env.POCKETHARNESS_OPENCODE_COMMAND || '',
      opencodeCwd: args.opencodeCwd || process.env.POCKETHARNESS_OPENCODE_CWD || '',
      opencodeModel: args.opencodeModel || process.env.POCKETHARNESS_OPENCODE_MODEL || '',
      opencodeModels: args.opencodeModels || process.env.POCKETHARNESS_OPENCODE_MODELS || '',
      opencodeAgent: args.opencodeAgent || process.env.POCKETHARNESS_OPENCODE_AGENT || '',
      opencodeThinking: args.opencodeThinking || process.env.POCKETHARNESS_OPENCODE_THINKING === '1',
      opencodeExtraArgs: args.opencodeExtraArgs,
      opencodeTimeoutMs: (args.opencodeTimeout || Number(process.env.POCKETHARNESS_OPENCODE_TIMEOUT) || 600) * 1000,
      dataDir: path.join(configPaths().dir, 'adapters'),
      log: (m) => console.log(m),
    });
  } catch (e) {
    console.error(`harness adapter error: ${e.message}`);
    process.exitCode = 1;
    return;
  }
  state.adapter = adapter;

  // ---- Live events (SSE) ---------------------------------------------------------
  // Delayed sends (the phone's "Send later"): runs on the PC, survives app restarts.
  state.scheduler = createScheduler({
    file: path.join(configPaths().dir, 'scheduled.json'),
    log: (m) => console.log(m),
    run: async (job) => {
      const adapterNow = state.adapter;
      if (!adapterNow) return { ok: false, error: 'adapter_unavailable' };
      const out = await adapterNow.controlAction('prompt', {
        projectId: job.projectId,
        sessionId: job.sessionId,
        text: job.text,
        attachments: job.attachments || [],
      });
      if (out && out.ok && state.events) state.events.pulse();
      return out || { ok: false, error: 'send_failed' };
    },
  });
  state.scheduler.start();

  state.events = createEventHub({
    getAdapter: () => state.adapter,
    getAuth: () => state.auth,
    version: VERSION,
    log: (m) => console.log(m),
    touch: (p) => noteRemoteActivity(p),
    // When a phone's last SSE stream closes (app closed, network gone), stop
    // treating it as active at once instead of waiting for the 60 s timeout.
    onDeviceIdle: (deviceId) => {
      if (state.remoteActivity.delete(deviceId)) refreshRemoteIndicator();
    },
  });

  // ---- Server ------------------------------------------------------------------
  const port = args.port || Number(process.env.BRIDGE_PORT) || DEFAULT_PORT;
  const bindHost = args.host || process.env.BRIDGE_HOST || '';
  state.port = port;
  state.legacyHost = bindHost || null;

  // Optional HTTPS: --tls-cert + --tls-key (PEM). Without them the gateway speaks HTTP.
  let tlsOptions = null;
  let tlsFingerprint = '';
  if (args.tlsCert || args.tlsKey) {
    if (!args.tlsCert || !args.tlsKey) {
      console.error('--tls-cert and --tls-key must be passed together');
      process.exitCode = 1;
      return;
    }
    try {
      tlsOptions = { cert: fs.readFileSync(args.tlsCert), key: fs.readFileSync(args.tlsKey), minVersion: 'TLSv1.2' };
      state.tls = true;
      // Shown on startup so the user can compare it with the phone's TOFU prompt.
      try { tlsFingerprint = new crypto.X509Certificate(tlsOptions.cert).fingerprint256; } catch {}
    } catch (e) {
      console.error(`Could not read the TLS certificate/key: ${e.message}`);
      process.exitCode = 1;
      return;
    }
  }
  const createServer = tlsOptions ? (h) => https.createServer(tlsOptions, h) : (h) => http.createServer(h);
  const scheme = state.tls ? 'https' : 'http';

  // Phone as host: the phone keeps an outgoing WebSocket to /api/host/ws.
  state.host = createHostRegistry({
    version: VERSION,
    hostname: os.hostname(),
    log: (m) => console.log(m),
    onActivity: (entry) => {
      if (!entry || !entry.deviceId) return;
      noteRemoteActivity({
        id: entry.deviceId,
        name: entry.name,
        scopes: entry.scopes,
        remembered: true,
      });
    },
    onDisconnect: (entry) => {
      if (entry && entry.deviceId) state.remoteActivity.delete(entry.deviceId);
      refreshRemoteIndicator();
      if (entry && state.audit) state.audit.add('host.disconnected', { deviceId: entry.deviceId, name: entry.name });
    },
  });

  state.kick = createKickController({
    auth: state.auth,
    events: state.events,
    hosts: state.host,
    log: (m) => console.log(m),
  });

  if (adapter.cdp) {
    state.indicator = createRemoteIndicator({
      cdp: adapter.cdp,
      getActiveDevices: getActiveRemoteDevices,
      getAsk: () => (state.kick ? state.kick.ask() : null),
      onStop: (ids) => {
        const r = stopActiveRemoteDevices(ids);
        if (state.audit) state.audit.add('overlay.stop', { disconnected: r.disconnected, held: r.held, revoked: r.revoked });
        return r;
      },
      onRevoke: (ids) => {
        const r = revokeActiveRemoteDevices(ids);
        if (state.audit) state.audit.add('overlay.revoke', { revoked: r.revoked });
        return r;
      },
      onAnswer: (kind) => {
        const r = state.kick ? state.kick.answer(kind) : null;
        if (state.audit) {
          state.audit.add(kind === 'revoke' ? 'overlay.revoke_confirmed' : 'overlay.keep_device', { ok: !!(r && r.ok), count: r && r.count });
        }
        return r;
      },
      log: (m) => console.log(m),
    });
  }

  const printBanner = async (legacyHost) => {
    let extra = {};
    try { extra = (await adapter.healthExtra()) || {}; } catch {}
    console.log(`PocketHarness gateway v${VERSION}`);
    console.log(`Harness:     ${adapter.name} [${adapter.id}] — ${adapter.capabilities.join(', ')}`);
    if (adapter.dataInfo) console.log(adapter.dataInfo);
    if (Number.isFinite(extra.projects)) console.log(`Collections: ${extra.projects}`);
    console.log('');
    console.log(`Remote-control password: ${state.auth.passwordSet() ? 'set' : 'not set (node bridge.mjs --set-password)'}`);
    if (tlsFingerprint) console.log(`TLS certificate SHA-256: ${tlsFingerprint}  (compare it with the phone's "Trust this certificate?" prompt)`);
    console.log(`Access admin page:  ${scheme}://127.0.0.1:${port}/admin`);
    console.log(`Connections window: ${scheme}://127.0.0.1:${port}/connections  (open bridge\\connections.cmd)`);
    console.log(`Phone pairing QR:   ${scheme}://127.0.0.1:${port}/pair  (one-time code, 5 minutes)`);
    if (process.platform === 'win32') {
      console.log('Tray icon:          bridge\\tray.cmd  (Windows: status, Tailscale / Wi-Fi switches, pairing requests)');
    }
    console.log(`LAN discovery:      ${state.discoveryEnabled ? `on (UDP ${port})` : 'off'}`);
    if (legacyHost) {
      console.log(`Listening on ${scheme}://${legacyHost}:${port} (fixed bind: Tailscale / Wi-Fi switching is off)`);
      for (const u of interfaceUrls(port, legacyHost)) console.log(`  ${u.label}: ${u.url.replace(/^http:/, scheme + ':')}`);
    } else {
      console.log(`Local: ${scheme}://127.0.0.1:${port}`);
      const rt = state.net.runtime();
      for (const v of ['tailscale', 'wifi']) {
        const label = v === 'tailscale' ? 'Tailscale' : 'Wi-Fi';
        const r = rt[v];
        let line;
        if (!state.netEnabled[v]) line = 'turned off in the Connections window';
        else if (r.bound) line = `${scheme}://${r.address}:${port}`;
        else if (r.error) line = `not listening (${r.error})`;
        else line = v === 'tailscale' ? 'not connected (start Tailscale)' : 'no Wi-Fi/LAN address';
        console.log(`  ${(label + ':').padEnd(11)}${line}`);
      }
    }
    console.log('');
    console.log(`Host mode:   phone -> PC over WebSocket /api/host/ws; PC agent uses MCP: node bridge/mcp.mjs`);
    console.log('Phone: scan the QR at the Phone pairing QR address, or enter IP:port and tap Connect.');
    console.log('A remembered device signs in without a password; a new device needs the password or the QR code, then');
    console.log('approve it in the admin page.');
    if (state.indicator) state.indicator.start();
  };

  let server = null;
  if (bindHost) {
    // Explicit --host / BRIDGE_HOST: fixed single bind, the old behaviour.
    server = createServer(handle);
    server.on('upgrade', handleUpgrade);
    server.on('error', (e) => {
      console.error(`server error: ${e.message}`);
      process.exitCode = 1;
    });
    server.listen(port, bindHost, () => { printBanner(bindHost); });
  } else {
    // Default: loopback always on + separate Tailscale and Wi-Fi listeners (net.mjs).
    state.net = createNetManager({
      port,
      handler: handle,
      enabled: state.netEnabled,
      createServer,
      onUpgrade: handleUpgrade,
      scheme,
      log: (m) => console.log(m),
    });
    const ok = await state.net.start();
    if (!ok) { process.exitCode = 1; return; }
    await printBanner(null);
  }

  // LAN discovery: answer UDP probes on the same port number as the HTTP listener.
  if (state.discoveryEnabled) {
    state.discovery = createDiscoveryResponder({
      port,
      log: (m) => console.log(m),
      getInfo: () => buildDiscoveryAnswer({
        name: os.hostname(),
        port,
        version: VERSION,
        harness: adapter.id,
        tls: state.tls,
        addresses: pairAddressOptions().filter((a) => a.kind === 'wifi' || a.kind === 'tailscale'),
      }),
    });
    await state.discovery.start();
  }

  const shutdown = () => {
    try { if (state.host) state.host.close(); } catch {}
    try { if (state.scheduler) state.scheduler.stop(); } catch {}
    try { if (state.indicator) state.indicator.stop(); } catch {}
    try { if (state.discovery) state.discovery.close(); } catch {}
    try { if (state.events) state.events.close(); } catch {}
    try { if (adapter && adapter.close) adapter.close(); } catch {}
    const done = () => process.exit(0);
    state.discovery = null;
    if (state.net) state.net.close().then(done, done);
    else if (server) server.close(done);
    else done();
    setTimeout(done, 800).unref();
  };
  process.on('SIGINT', shutdown);
  process.on('SIGTERM', shutdown);
}

main().catch((e) => { console.error(e); process.exitCode = 1; });
