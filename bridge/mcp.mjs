#!/usr/bin/env node
/*
 * PocketHarness phone-as-host MCP server (stdio, zero dependencies).
 *
 * Exposes the phone that is connected to the PocketHarness gateway in host
 * mode as MCP tools, so any harness agent on the PC (Bionic, Claude Code,
 * Codex, Gemini CLI, Qwen Code, OpenCode, Agy/DeepSeek…) can look at the
 * phone screen, read its UI tree, tap, swipe, type, press keys, run shell
 * commands inside the PocketHarness app sandbox and open apps.
 *
 *   node bridge/mcp.mjs [--gateway http://127.0.0.1:8787] [--port 8787] [--status]
 *
 * The script talks only to the local gateway (/api/admin/host/* on loopback
 * with the admin header); stdout is reserved for JSON-RPC messages.
 */

import process from 'node:process';

const SERVER_NAME = 'pocketharness-phone';
const SERVER_VERSION = '1.0.0';
const DEFAULT_GATEWAY = 'http://127.0.0.1:8787';
const ADMIN_HEADER = 'X-PocketHarness-Admin';

// ---------------------------------------------------------------------------
// CLI
// ---------------------------------------------------------------------------

function parseArgs(argv) {
  const out = { gateway: '', port: 0, host: '', status: false, help: false };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--status') out.status = true;
    else if (a === '--help' || a === '-h') out.help = true;
    else if (a === '--gateway') { out.gateway = String(argv[++i] || ''); }
    else if (a.startsWith('--gateway=')) out.gateway = a.slice('--gateway='.length);
    else if (a === '--port') { out.port = Number(argv[++i]) || 0; }
    else if (a.startsWith('--port=')) out.port = Number(a.slice('--port='.length)) || 0;
    else if (a === '--host') { out.host = String(argv[++i] || ''); }
    else if (a.startsWith('--host=')) out.host = a.slice('--host='.length);
  }
  return out;
}

const ARGS = parseArgs(process.argv.slice(2));

const USAGE = `PocketHarness phone-as-host MCP server (stdio)

Usage:
  node bridge/mcp.mjs [options]

Options:
  --gateway <url>   Gateway base URL (default: $POCKETHARNESS_GATEWAY or http://127.0.0.1:8787)
  --port <n>        Gateway port on 127.0.0.1 (shorthand for --gateway http://127.0.0.1:<n>)
  --host <name>     Gateway host with --port (default: 127.0.0.1)
  --status          Print the connected phone as JSON and exit
  --help            Show this help

MCP client configuration (stdio):
  command: node
  args:    ["<path-to-PocketHarness>/bridge/mcp.mjs"]

The phone must be connected in host mode (PocketHarness -> "Use this phone from my PC").`;

function gatewayBase() {
  if (ARGS.gateway) return ARGS.gateway.replace(/\/+$/, '');
  if (ARGS.port) return `http://${ARGS.host || '127.0.0.1'}:${ARGS.port}`;
  if (process.env.POCKETHARNESS_GATEWAY) return String(process.env.POCKETHARNESS_GATEWAY).replace(/\/+$/, '');
  if (process.env.POCKETHARNESS_PORT) return `http://${ARGS.host || process.env.POCKETHARNESS_HOST || '127.0.0.1'}:${Number(process.env.POCKETHARNESS_PORT) || 8787}`;
  return DEFAULT_GATEWAY;
}

// ---------------------------------------------------------------------------
// Gateway client (loopback admin API)
// ---------------------------------------------------------------------------

class GatewayError extends Error {
  constructor(code, message, status = 0) {
    super(message || code);
    this.name = 'GatewayError';
    this.code = code || 'gateway_error';
    this.status = status;
  }
}

async function gateway(method, path, body, { timeoutMs = 30000 } = {}) {
  const base = gatewayBase();
  const url = `${base}${path}`;
  const init = {
    method,
    headers: { [ADMIN_HEADER]: '1', Accept: 'application/json' },
    signal: AbortSignal.timeout(Math.max(1000, timeoutMs)),
  };
  if (body !== undefined) {
    init.headers['Content-Type'] = 'application/json';
    init.body = JSON.stringify(body);
  }
  let res;
  try {
    res = await fetch(url, init);
  } catch (e) {
    const reason = e && e.name === 'TimeoutError' ? 'the request timed out' : (e && e.message) || 'network error';
    throw new GatewayError('gateway_unreachable',
      `Cannot reach the PocketHarness gateway at ${base} (${reason}). Is it running on the PC? Start it with bridge\\start-bridge.cmd or set --gateway.`);
  }
  let json = null;
  try { json = await res.json(); } catch { /* not JSON */ }
  if (!res.ok || !json || json.ok === false) {
    const err = (json && json.error) || {};
    throw new GatewayError(err.code || `http_${res.status}`, err.message || `Gateway answered ${res.status}`, res.status);
  }
  return json;
}

async function hostStatus() {
  return gateway('GET', '/api/admin/host', undefined, { timeoutMs: 10000 });
}

async function hostCommand(method, params = {}, { timeoutMs } = {}) {
  const body = { method, params };
  if (Number.isFinite(Number(timeoutMs)) && Number(timeoutMs) > 0) body.timeoutMs = Math.round(Number(timeoutMs));
  // The gateway answers after the phone replies (or times out), so wait a bit
  // longer than the command timeout itself.
  const wait = Math.min(150000, (Number(timeoutMs) > 0 ? Number(timeoutMs) : 30000) + 15000);
  const out = await gateway('POST', '/api/admin/host/command', body, { timeoutMs: wait });
  return out.result;
}

// ---------------------------------------------------------------------------
// Tool definitions
// ---------------------------------------------------------------------------

const NUMBER = { type: 'number' };
const INTEGER = { type: 'integer' };

const TOOLS = [
  {
    name: 'phone_status',
    description: 'Check whether a phone is connected to PocketHarness in host mode and what it allows (screen capture, accessibility, shell). Call this first.',
    inputSchema: { type: 'object', properties: {}, additionalProperties: false },
  },
  {
    name: 'phone_screenshot',
    description: 'Take a JPEG screenshot of the phone screen. The returned width/height are the screen pixels used by phone_tap, phone_swipe and phone_ui bounds.',
    inputSchema: {
      type: 'object',
      properties: {
        quality: { type: 'integer', minimum: 40, maximum: 90, description: 'JPEG quality (default 70).' },
      },
      additionalProperties: false,
    },
  },
  {
    name: 'phone_ui',
    description: 'Dump the accessibility tree of the screen the phone is showing: text, content descriptions, resource ids, classes, bounds [left, top, right, bottom] in screen pixels, and flags (clickable, editable, focused, scrollable). Read it before tapping by text.',
    inputSchema: {
      type: 'object',
      properties: {
        limit: { type: 'integer', minimum: 1, maximum: 400, description: 'Maximum number of nodes (default 200).' },
      },
      additionalProperties: false,
    },
  },
  {
    name: 'phone_tap',
    description: 'Tap the phone screen at pixel coordinates (x, y), in the same coordinate space as phone_screenshot / phone_ui bounds.',
    inputSchema: {
      type: 'object',
      properties: { x: NUMBER, y: NUMBER },
      required: ['x', 'y'],
      additionalProperties: false,
    },
  },
  {
    name: 'phone_tap_text',
    description: 'Find a visible UI element whose text or content description contains the given string and tap it (clicks the element or taps its centre). Use index to pick the n-th match (0-based, default 0).',
    inputSchema: {
      type: 'object',
      properties: {
        text: { type: 'string', minLength: 1, description: 'Visible text or content description to look for.' },
        index: { type: 'integer', minimum: 0, description: 'Which match to tap (default 0).' },
      },
      required: ['text'],
      additionalProperties: false,
    },
  },
  {
    name: 'phone_long_press',
    description: 'Long-press the phone screen at pixel coordinates (x, y).',
    inputSchema: {
      type: 'object',
      properties: {
        x: NUMBER, y: NUMBER,
        durationMs: { type: 'integer', minimum: 200, maximum: 5000, description: 'Press duration in milliseconds (default 600).' },
      },
      required: ['x', 'y'],
      additionalProperties: false,
    },
  },
  {
    name: 'phone_swipe',
    description: 'Swipe on the phone screen from (x1, y1) to (x2, y2) in screen pixels.',
    inputSchema: {
      type: 'object',
      properties: {
        x1: NUMBER, y1: NUMBER, x2: NUMBER, y2: NUMBER,
        durationMs: { type: 'integer', minimum: 50, maximum: 5000, description: 'Gesture duration in milliseconds (default 300).' },
      },
      required: ['x1', 'y1', 'x2', 'y2'],
      additionalProperties: false,
    },
  },
  {
    name: 'phone_type',
    description: 'Type text into the currently focused text field on the phone (replaces its contents). Tap the field first.',
    inputSchema: {
      type: 'object',
      properties: { text: { type: 'string', description: 'Text to enter.' } },
      required: ['text'],
      additionalProperties: false,
    },
  },
  {
    name: 'phone_key',
    description: 'Press a system key on the phone.',
    inputSchema: {
      type: 'object',
      properties: {
        key: { type: 'string', enum: ['back', 'home', 'recents', 'notifications', 'quick_settings'], description: 'Which key to press.' },
      },
      required: ['key'],
      additionalProperties: false,
    },
  },
  {
    name: 'phone_shell',
    description: 'Run a shell command on the phone inside the PocketHarness app sandbox (app-uid sh, not root). Returns exit code, stdout and stderr.',
    inputSchema: {
      type: 'object',
      properties: {
        command: { type: 'string', minLength: 1, description: 'Shell command to run on the phone.' },
        timeoutMs: { type: 'integer', minimum: 1000, maximum: 110000, description: 'Command timeout in milliseconds (default 20000).' },
      },
      required: ['command'],
      additionalProperties: false,
    },
  },
  {
    name: 'phone_open_app',
    description: 'Open an installed Android app by its package name (e.g. com.android.settings).',
    inputSchema: {
      type: 'object',
      properties: { package: { type: 'string', minLength: 1, description: 'Android package name.' } },
      required: ['package'],
      additionalProperties: false,
    },
  },
];

const TOOL_NAMES = new Set(TOOLS.map((t) => t.name));

function textResult(text, isError = false) {
  return { content: [{ type: 'text', text: String(text) }], ...(isError ? { isError: true } : {}) };
}

function num(args, name, { required = true, min = -1e9, max = 1e9, fallback = undefined } = {}) {
  const v = args ? args[name] : undefined;
  if (v === undefined || v === null) {
    if (required) throw new Error(`Missing required argument "${name}"`);
    return fallback;
  }
  const n = Number(v);
  if (!Number.isFinite(n)) throw new Error(`Argument "${name}" must be a number`);
  return Math.min(max, Math.max(min, n));
}

function str(args, name, { required = true, max = 100000, fallback = undefined } = {}) {
  const v = args ? args[name] : undefined;
  if (v === undefined || v === null) {
    if (required) throw new Error(`Missing required argument "${name}"`);
    return fallback;
  }
  const s = String(v);
  if (required && !s.length) throw new Error(`Argument "${name}" must not be empty`);
  return s.slice(0, max);
}

function pretty(v) {
  try { return JSON.stringify(v, null, 2); } catch { return String(v); }
}

// ---------------------------------------------------------------------------
// Tool implementations
// ---------------------------------------------------------------------------

async function runTool(name, rawArgs) {
  const args = rawArgs && typeof rawArgs === 'object' && !Array.isArray(rawArgs) ? rawArgs : {};
  switch (name) {
    case 'phone_status': {
      const st = await hostStatus();
      if (!st.connected) {
        return textResult(
          'No phone is connected as a host.\n' +
          'Open PocketHarness on the phone, choose "Use this phone from my PC" (host role) and keep the app open.\n\n' +
          pretty({ connected: false, device: null }),
        );
      }
      return textResult(pretty({
        connected: true,
        device: st.device,
        permissions: st.permissions,
        capabilities: st.capabilities,
        connectedAt: st.connectedAt,
        lastSeen: st.lastSeen,
        gateway: { version: st.version, hostname: st.hostname },
      }));
    }
    case 'phone_screenshot': {
      const quality = Math.round(num(args, 'quality', { required: false, min: 40, max: 90, fallback: 70 }));
      const r = await hostCommand('screenshot', { quality }, { timeoutMs: 30000 });
      const img = r && typeof r.image === 'string' ? r.image : '';
      if (!img) throw new Error('The phone returned no image data');
      const mime = (r && r.mime) || 'image/jpeg';
      const w = r && r.width ? r.width : 0;
      const h = r && r.height ? r.height : 0;
      return {
        content: [
          { type: 'image', data: img, mimeType: mime },
          { type: 'text', text: `Phone screenshot ${w}x${h} px (${mime}). Tap/swipe coordinates use this pixel space.` },
        ],
      };
    }
    case 'phone_ui': {
      const limit = Math.round(num(args, 'limit', { required: false, min: 1, max: 400, fallback: 200 }));
      const r = await hostCommand('ui_dump', { limit }, { timeoutMs: 20000 });
      const nodes = r && Array.isArray(r.nodes) ? r.nodes : [];
      const head = `UI tree: ${nodes.length} node${nodes.length === 1 ? '' : 's'}${r && r.truncated ? ' (truncated)' : ''}. bounds = [left, top, right, bottom] in screen pixels.`;
      return textResult(`${head}\n${pretty(r)}`);
    }
    case 'phone_tap': {
      const x = Math.round(num(args, 'x'));
      const y = Math.round(num(args, 'y'));
      const r = await hostCommand('tap', { x, y });
      return textResult(`Tapped (${x}, ${y}).\n${pretty(r)}`);
    }
    case 'phone_tap_text': {
      const text = str(args, 'text', { max: 200 });
      const index = Math.round(num(args, 'index', { required: false, min: 0, max: 1000, fallback: 0 }));
      const r = await hostCommand('tap_text', { text, index });
      return textResult(`Tapped "${text}".\n${pretty(r)}`);
    }
    case 'phone_long_press': {
      const x = Math.round(num(args, 'x'));
      const y = Math.round(num(args, 'y'));
      const durationMs = Math.round(num(args, 'durationMs', { required: false, min: 200, max: 5000, fallback: 600 }));
      const r = await hostCommand('long_press', { x, y, durationMs });
      return textResult(`Long-pressed (${x}, ${y}) for ${durationMs} ms.\n${pretty(r)}`);
    }
    case 'phone_swipe': {
      const x1 = Math.round(num(args, 'x1'));
      const y1 = Math.round(num(args, 'y1'));
      const x2 = Math.round(num(args, 'x2'));
      const y2 = Math.round(num(args, 'y2'));
      const durationMs = Math.round(num(args, 'durationMs', { required: false, min: 50, max: 5000, fallback: 300 }));
      const r = await hostCommand('swipe', { x1, y1, x2, y2, durationMs });
      return textResult(`Swiped (${x1}, ${y1}) → (${x2}, ${y2}) in ${durationMs} ms.\n${pretty(r)}`);
    }
    case 'phone_type': {
      const text = str(args, 'text', { max: 5000 });
      const r = await hostCommand('type', { text });
      return textResult(`Typed ${text.length} character${text.length === 1 ? '' : 's'}.\n${pretty(r)}`);
    }
    case 'phone_key': {
      const key = str(args, 'key', { max: 40 }).toLowerCase();
      if (!['back', 'home', 'recents', 'notifications', 'quick_settings'].includes(key)) {
        throw new Error('key must be one of: back, home, recents, notifications, quick_settings');
      }
      const r = await hostCommand('key', { key });
      return textResult(`Pressed ${key}.\n${pretty(r)}`);
    }
    case 'phone_shell': {
      const command = str(args, 'command', { max: 8000 });
      const timeoutMs = Math.round(num(args, 'timeoutMs', { required: false, min: 1000, max: 110000, fallback: 20000 }));
      const r = await hostCommand('shell', { command, timeoutMs }, { timeoutMs: timeoutMs + 5000 });
      const exit = r && r.exitCode !== undefined ? r.exitCode : null;
      const out = r && typeof r.stdout === 'string' ? r.stdout : '';
      const err = r && typeof r.stderr === 'string' ? r.stderr : '';
      const parts = [`exit code: ${exit === null ? 'unknown' : exit}${r && r.timedOut ? ' (timed out)' : ''}`];
      if (out) parts.push(`stdout:\n${out}`);
      if (err) parts.push(`stderr:\n${err}`);
      return textResult(parts.join('\n'));
    }
    case 'phone_open_app': {
      const pkg = str(args, 'package', { max: 200 });
      const r = await hostCommand('open_app', { package: pkg });
      return textResult(`Opened ${pkg}.\n${pretty(r)}`);
    }
    default:
      throw new Error(`Unknown tool: ${name}`);
  }
}

// ---------------------------------------------------------------------------
// JSON-RPC over stdio
// ---------------------------------------------------------------------------

function send(msg) {
  try { process.stdout.write(JSON.stringify(msg) + '\n'); } catch { /* stdout closed */ }
}

function sendResult(id, result) {
  send({ jsonrpc: '2.0', id, result });
}

function sendError(id, code, message) {
  send({ jsonrpc: '2.0', id: id === undefined ? null : id, error: { code, message } });
}

async function handleMessage(msg) {
  if (!msg || typeof msg !== 'object' || msg.jsonrpc !== '2.0') return;
  const hasId = Object.prototype.hasOwnProperty.call(msg, 'id') && msg.id !== undefined && msg.id !== null;
  const method = typeof msg.method === 'string' ? msg.method : '';
  const params = msg.params && typeof msg.params === 'object' ? msg.params : {};

  if (!method) return; // a response to something we never sent: ignore
  if (!hasId) {
    // Notification (notifications/initialized, notifications/cancelled, …):
    // nothing to answer.
    return;
  }

  try {
    if (method === 'initialize') {
      const protocolVersion = typeof params.protocolVersion === 'string' && params.protocolVersion
        ? params.protocolVersion
        : '2024-11-05';
      sendResult(msg.id, {
        protocolVersion,
        capabilities: { tools: { listChanged: false } },
        serverInfo: { name: SERVER_NAME, version: SERVER_VERSION },
        instructions:
          'Tools for the phone connected to PocketHarness in host mode. Call phone_status first, then phone_screenshot or phone_ui to see the screen. ' +
          'Coordinates are screen pixels (the same space as phone_screenshot size and phone_ui bounds).',
      });
      return;
    }
    if (method === 'ping') {
      sendResult(msg.id, {});
      return;
    }
    if (method === 'tools/list') {
      sendResult(msg.id, { tools: TOOLS });
      return;
    }
    if (method === 'tools/call') {
      const name = typeof params.name === 'string' ? params.name : '';
      if (!TOOL_NAMES.has(name)) {
        sendError(msg.id, -32602, `Unknown tool: ${name || '(none)'}`);
        return;
      }
      try {
        const result = await runTool(name, params.arguments);
        sendResult(msg.id, result);
      } catch (e) {
        const message = e instanceof GatewayError
          ? `${e.code}: ${e.message}`
          : (e && e.message) ? e.message : String(e);
        sendResult(msg.id, { content: [{ type: 'text', text: message }], isError: true });
      }
      return;
    }
    sendError(msg.id, -32601, `Method not found: ${method}`);
  } catch (e) {
    sendError(msg.id, -32603, (e && e.message) || 'Internal error');
  }
}

async function main() {
  if (ARGS.help) {
    process.stderr.write(USAGE + '\n');
    return;
  }
  if (ARGS.status) {
    try {
      const st = await hostStatus();
      process.stdout.write(JSON.stringify(st, null, 2) + '\n');
    } catch (e) {
      process.stderr.write(((e && e.message) || String(e)) + '\n');
      process.exitCode = 1;
    }
    return;
  }

  let buffer = '';
  let inflight = 0;
  process.stdin.setEncoding('utf8');
  process.stdin.on('data', (chunk) => {
    buffer += chunk;
    let idx;
    while ((idx = buffer.indexOf('\n')) >= 0) {
      const line = buffer.slice(0, idx).replace(/\r$/, '').trim();
      buffer = buffer.slice(idx + 1);
      if (!line) continue;
      let msg;
      try { msg = JSON.parse(line); } catch { continue; }
      // Keep the process alive until an in-flight tool call has answered its
      // request (the harness may close stdin right after sending a call).
      inflight++;
      const done = () => { inflight--; if (inflight === 0) process.exitCode = 0; };
      handleMessage(msg).then(done, done);
    }
  });
  process.stdin.resume();
}

main().catch((e) => {
  process.stderr.write(`pocketharness-phone MCP fatal: ${(e && e.stack) || e}\n`);
  process.exitCode = 1;
});
