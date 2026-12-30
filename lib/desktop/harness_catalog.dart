// Desktop catalogue of agent harnesses: what each one is, how to check that
// it is installed, and how to open it in debug mode from the desktop app.
// The ids match bridge/adapters/index.mjs so the gateway accepts every one.

enum HarnessKind { bionic, openai, cli, genericCli }

class DesktopHarness {
  const DesktopHarness({
    required this.id,
    required this.name,
    required this.description,
    required this.install,
    required this.capabilities,
    required this.kind,
    this.bin = '',
    this.debugCommand = '',
    this.debugEnv = const {},
    this.debugHint = '',
  });

  final String id;
  final String name;
  final String description;
  final String install;
  final List<String> capabilities;
  final HarnessKind kind;

  /// Executable checked on PATH (CLI harnesses).
  final String bin;

  /// Command line shown on the card and run in the debug terminal.
  final String debugCommand;
  final Map<String, String> debugEnv;
  final String debugHint;

  bool get canLaunchDebug => debugCommand.isNotEmpty;
}

const String kAutoHarnessDescription =
    'Picks the first harness available on this PC: LM Studio Bionic when its data folder exists, then the first CLI on PATH (claude, codex, dsh, agy, gemini, qwen, opencode), then an OpenAI-compatible server on 127.0.0.1:1234. CLI harnesses get projects, chat moves, shell policy and slash commands, so the phone looks the same whichever one is picked.';

const List<DesktopHarness> kDesktopHarnesses = [
  DesktopHarness(
    id: 'bionic',
    name: 'LM Studio Bionic',
    description: 'LM Studio Bionic sessions and UI control over CDP. The richest adapter: projects, files, approvals, model picker, queue, slash commands and usage limits.',
    install: 'Run Bionic with --remote-debugging-port=9222 (the debug button below does it for you).',
    capabilities: ['view', 'send', 'interrupt', 'approvals', 'models', 'reasoning', 'newChat', 'open', 'files', 'queue', 'attachments', 'shellMode', 'slashCommands', 'billing', 'moveSession', 'createProject'],
    kind: HarnessKind.bionic,
    debugCommand: 'Bionic.exe --remote-debugging-port=9222',
    debugHint: 'Starts Bionic with the DevTools (CDP) port so the phone can send tasks and switch models.',
  ),
  DesktopHarness(
    id: 'claude',
    name: 'Claude Code',
    description: 'Claude Code CLI in headless stream-json mode: reasoning, tools, model choice, effort levels, shell approval modes (--permission-mode), headless slash commands (/compact, /init, /review, /context…), projects (folders), tool images, conversation resume, queue, attachments, remote approvals of tool permissions and account usage limits.',
    install: 'Install and log in to Claude Code (claude CLI). Extra options: --claude-cwd, --claude-model, --claude-permission-mode, --claude-effort, --claude-models.',
    capabilities: ['view', 'send', 'interrupt', 'approvals', 'models', 'reasoning', 'newChat', 'open', 'files', 'queue', 'attachments', 'shellMode', 'slashCommands', 'billing', 'moveSession', 'createProject'],
    kind: HarnessKind.cli,
    bin: 'claude',
    debugCommand: 'claude --debug',
    debugHint: 'Opens a terminal running Claude Code with debug logging.',
  ),
  DesktopHarness(
    id: 'codex',
    name: 'OpenAI Codex CLI',
    description: 'OpenAI Codex CLI in JSON mode (codex exec --json): shell commands, file edits, reasoning, effort levels, shell approval modes (--sandbox / -a), slash commands (/compact, /rename), projects (folders), conversation resume, queue, attachments, remote approvals of tool permissions and account usage limits.',
    install: 'Install and log in to the Codex CLI (codex). Extra options: --codex-cwd, --codex-model, --codex-models, --codex-reasoning-effort.',
    capabilities: ['view', 'send', 'interrupt', 'approvals', 'models', 'reasoning', 'newChat', 'open', 'files', 'queue', 'attachments', 'shellMode', 'slashCommands', 'billing', 'moveSession', 'createProject'],
    kind: HarnessKind.cli,
    bin: 'codex',
    debugCommand: 'RUST_LOG=debug codex',
    debugEnv: {'RUST_LOG': 'debug'},
    debugHint: 'Opens a terminal running Codex with RUST_LOG=debug.',
  ),
  DesktopHarness(
    id: 'deepseek',
    name: 'DeepSeek Harness',
    description: 'DeepSeek Harness CLI (dsh --profile headless --json): reasoning, answers, tool calls with results, model and effort choice, shell approval modes, remote approvals, slash commands (/compact, /rename), projects (folders), session resume, queue and attachments.',
    install: 'npm i -g @deepseek-ai/dsh and sign in to dsh. Extra options: --dsh-cwd, --dsh-profile, --dsh-model, --dsh-models, --dsh-provider, --dsh-effort, --dsh-effort-levels, --dsh-permission-mode, --dsh-approval-policy.',
    capabilities: ['view', 'send', 'interrupt', 'approvals', 'models', 'reasoning', 'newChat', 'open', 'files', 'queue', 'attachments', 'shellMode', 'slashCommands', 'moveSession', 'createProject'],
    kind: HarnessKind.cli,
    bin: 'dsh',
    debugCommand: 'dsh',
    debugHint: 'Opens the DeepSeek Harness CLI in a terminal. It has no separate debug flag.',
  ),
  DesktopHarness(
    id: 'antigravity',
    name: 'Google Antigravity CLI',
    description: 'Google Antigravity CLI (agy --output-format stream-json): reasoning, answers, tool calls, model picker (agy models) and effort levels, shell approval modes (--mode / --dangerously-skip-permissions), remote approvals (PreToolUse hook), slash commands (/compact, /rename), projects (folders), conversation resume, queue and attachments.',
    install: 'Install and sign in to the Antigravity CLI (agy). Extra options: --agy-cwd, --agy-model, --agy-effort, --agy-mode, --agy-skip-permissions.',
    capabilities: ['view', 'send', 'interrupt', 'approvals', 'models', 'reasoning', 'newChat', 'open', 'files', 'queue', 'attachments', 'shellMode', 'slashCommands', 'moveSession', 'createProject'],
    kind: HarnessKind.cli,
    bin: 'agy',
    debugCommand: 'agy',
    debugHint: 'Opens the Antigravity CLI in a terminal. Use --log-file <path> in the extra args to keep its log.',
  ),
  DesktopHarness(
    id: 'gemini',
    name: 'Google Gemini CLI',
    description: 'Google Gemini CLI (gemini -p --output-format stream-json): answers, tool calls with results, model choice, shell approval modes (--approval-mode), remote approvals (BeforeTool gate hook), slash commands (/compact, /rename), projects (folders), conversation resume, queue and attachments.',
    install: 'npm i -g @google/gemini-cli and log in. Extra options: --gemini-cwd, --gemini-model, --gemini-models, --gemini-approval-mode.',
    capabilities: ['view', 'send', 'interrupt', 'approvals', 'models', 'newChat', 'open', 'files', 'queue', 'attachments', 'shellMode', 'slashCommands', 'moveSession', 'createProject'],
    kind: HarnessKind.cli,
    bin: 'gemini',
    debugCommand: 'gemini --debug',
    debugHint: 'Opens a terminal running Gemini CLI in debug mode.',
  ),
  DesktopHarness(
    id: 'qwen',
    name: 'Qwen Code CLI',
    description: 'Qwen Code CLI (qwen --output-format stream-json): reasoning, answers, tool calls with results, model choice, shell approval modes (--approval-mode), remote approvals (PermissionRequest hook), slash commands (/compact, /rename), projects (folders), conversation resume, queue and attachments.',
    install: 'npm i -g @qwen-code/qwen-code and log in. Extra options: --qwen-cwd, --qwen-model, --qwen-models, --qwen-approval-mode.',
    capabilities: ['view', 'send', 'interrupt', 'approvals', 'models', 'newChat', 'open', 'files', 'queue', 'attachments', 'shellMode', 'slashCommands', 'moveSession', 'createProject'],
    kind: HarnessKind.cli,
    bin: 'qwen',
    debugCommand: 'qwen --debug',
    debugHint: 'Opens a terminal running Qwen Code in debug mode.',
  ),
  DesktopHarness(
    id: 'opencode',
    name: 'OpenCode CLI',
    description: 'OpenCode CLI (opencode run --format json): answers, reasoning (--thinking), tool calls, model picker (opencode models), remote approvals (permission.ask plugin), slash commands (/compact, /rename), projects (folders), session resume, queue and attachments.',
    install: 'Install and log in to OpenCode (opencode). Extra options: --opencode-cwd, --opencode-model, --opencode-agent, --opencode-thinking.',
    capabilities: ['view', 'send', 'interrupt', 'approvals', 'models', 'newChat', 'open', 'files', 'queue', 'attachments', 'slashCommands', 'moveSession', 'createProject'],
    kind: HarnessKind.cli,
    bin: 'opencode',
    debugCommand: 'opencode --print-logs --log-level DEBUG',
    debugHint: 'Opens a terminal running OpenCode with debug logs printed to stderr.',
  ),
  DesktopHarness(
    id: 'openai',
    name: 'OpenAI-compatible API',
    description: 'Any /v1/chat/completions server: LM Studio Server, Ollama, llama.cpp, vLLM, OpenAI, DeepSeek API. Vision images from attachments, queue while a reply is streaming. Chats are stored locally by the gateway.',
    install: 'Start a server, for example LM Studio Server on http://127.0.0.1:1234/v1; extra options: --openai-base, --openai-key.',
    capabilities: ['view', 'send', 'interrupt', 'models', 'reasoning', 'newChat', 'open', 'files', 'queue', 'attachments'],
    kind: HarnessKind.openai,
    debugCommand: 'lms server start',
    debugHint: 'Starts the local LM Studio server on 127.0.0.1:1234 (needs lms on PATH).',
  ),
  DesktopHarness(
    id: 'cli',
    name: 'Generic CLI command',
    description: 'Runs a command-line harness for every prompt (prompt on stdin, stdout is the answer). Works with ollama run, aider, crush, custom scripts. Slash commands (/compact, /rename), projects (folders), queue and attachments included.',
    install: 'Add --cli-command "<command>" (and optionally --cli-cwd, --cli-timeout) to the gateway extra args.',
    capabilities: ['view', 'send', 'interrupt', 'newChat', 'open', 'files', 'queue', 'attachments', 'slashCommands', 'moveSession', 'createProject'],
    kind: HarnessKind.genericCli,
  ),
];

DesktopHarness? desktopHarnessById(String id) {
  for (final h in kDesktopHarnesses) {
    if (h.id == id) return h;
  }
  return null;
}

/// Splits a gateway extra-args string the way a shell would for simple cases:
/// whitespace separates arguments, single or double quotes keep spaces.
List<String> splitArgs(String raw) {
  final out = <String>[];
  final buf = StringBuffer();
  var quote = '';
  var has = false;
  for (final rune in raw.runes) {
    final ch = String.fromCharCode(rune);
    if (quote.isNotEmpty) {
      if (ch == quote) {
        quote = '';
      } else {
        buf.write(ch);
      }
      continue;
    }
    if (ch == '"' || ch == "'") {
      quote = ch;
      has = true;
      continue;
    }
    if (ch.trim().isEmpty) {
      if (has || buf.isNotEmpty) {
        out.add(buf.toString());
        buf.clear();
        has = false;
      }
      continue;
    }
    buf.write(ch);
  }
  if (has || buf.isNotEmpty) out.add(buf.toString());
  return out;
}

/// Argument list for `node bridge.mjs` given the user's gateway settings.
List<String> buildGatewayArgs({
  required int port,
  required String harness,
  String extraArgs = '',
  int cdpPort = 9222,
}) {
  final args = <String>['bridge.mjs', '--port', '$port', '--harness', harness];
  final extra = splitArgs(extraArgs);
  final hasCdp = extra.any((a) => a == '--cdp-port' || a.startsWith('--cdp-port='));
  if (harness == 'bionic' && !hasCdp) {
    args.addAll(['--cdp-port', '$cdpPort']);
  }
  args.addAll(extra);
  return args;
}
