#!/usr/bin/env node
/*
 * PocketHarness approval gate hook for CLIs that run a hook before every tool
 * (Gemini CLI `BeforeTool`, Google Antigravity CLI `PreToolUse`).
 *
 * Reads one JSON object on stdin ({tool_name, tool_input, ...}), decides, and
 * prints one JSON object on stdout:
 *   { "decision": "allow" }                       tool may run
 *   { "decision": "deny", "reason": "..." }       tool is blocked
 *
 * Policy (POCKETHARNESS_APPROVAL_POLICY, set by the gateway per run):
 *   allowAll      everything is allowed without asking
 *   autoReview    read-only and file-edit tools are allowed, the rest is asked
 *   manualReview  read-only tools are allowed, the rest is asked (default)
 *   off           read-only tools are allowed, the rest is denied
 *
 * The hook is passive when the POCKETHARNESS_APPROVAL_* environment is absent
 * (the Antigravity hook is installed globally, so it also runs in Antigravity
 * itself): it then prints `{}` and exits 0 without touching the tool.
 *
 * Fail closed: a gateway error or timeout denies the tool.
 */
import http from 'node:http';
import https from 'node:https';

const READ_ONLY = new Set([
  'read_file', 'read_many_files', 'read', 'view_file', 'view_content_chunk', 'view_file_outline',
  'list_directory', 'list_dir', 'ls', 'glob', 'grep_search', 'search_file_content', 'search_files',
  'find_by_name', 'grep', 'ripgrep', 'web_fetch', 'webfetch', 'web_search', 'google_web_search',
  'read_url_content', 'todo_read', 'todoread', 'notebookread', 'get_file_info', 'find_files',
]);
const EDIT_TOOLS = new Set([
  'write_file', 'edit_file', 'replace_file_content', 'multi_replace_file_content', 'write_to_file',
  'replace_in_file', 'edit', 'write', 'create_file', 'apply_patch', 'notebookedit', 'delete_file',
  'multi_edit', 'str_replace_editor', 'str_replace', 'remove_file', 'rename_file',
]);

function emit(obj, code = 0) {
  try { process.stdout.write(JSON.stringify(obj) + '\n'); } catch {}
  process.exit(code);
}
const allow = () => emit({ decision: 'allow' });
const deny = (reason) => emit({ decision: 'deny', reason: reason || 'Denied on the phone.' });

function readStdin() {
  return new Promise((resolve) => {
    let raw = '';
    let done = false;
    const finish = () => { if (!done) { done = true; resolve(raw); } };
    try {
      process.stdin.setEncoding('utf8');
      process.stdin.on('data', (c) => { raw += c; if (raw.length > 1048576) finish(); });
      process.stdin.on('end', finish);
      process.stdin.on('error', finish);
      setTimeout(finish, 4000).unref();
    } catch {
      finish();
    }
  });
}

function postJson(url, token, body, timeoutMs) {
  return new Promise((resolve, reject) => {
    let u;
    try { u = new URL(url); } catch (e) { reject(e); return; }
    const payload = Buffer.from(JSON.stringify(body), 'utf8');
    const mod = u.protocol === 'https:' ? https : http;
    const req = mod.request({
      hostname: u.hostname,
      port: u.port || (u.protocol === 'https:' ? 443 : 80),
      path: (u.pathname || '/') + (u.search || ''),
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Content-Length': payload.length,
        'x-ph-approval-token': token,
      },
    }, (res) => {
      let raw = '';
      res.setEncoding('utf8');
      res.on('data', (c) => { raw += c; });
      res.on('end', () => {
        try { resolve({ status: res.statusCode, data: JSON.parse(raw || '{}') }); }
        catch { reject(new Error(`bad gateway response (HTTP ${res.statusCode})`)); }
      });
    });
    req.setTimeout(timeoutMs, () => { try { req.destroy(new Error('timed out')); } catch {} });
    req.on('error', reject);
    req.end(payload);
  });
}

function toolDetail(input) {
  if (input == null) return '';
  if (typeof input === 'string') return input;
  if (typeof input !== 'object') return String(input);
  for (const k of ['command', 'CommandLine', 'commandLine', 'AbsolutePath', 'TargetFile', 'file_path', 'path', 'Path', 'url', 'Url', 'query', 'prompt', 'description']) {
    const v = input[k];
    if (typeof v === 'string' && v.trim()) return v.trim();
  }
  try { return JSON.stringify(input); } catch { return ''; }
}

const raw = await readStdin();
let input = null;
try { input = JSON.parse(raw || '{}'); } catch { input = null; }
if (!input || typeof input !== 'object') {
  // Nothing to decide on: stay out of the way.
  emit({});
}

const url = process.env.POCKETHARNESS_APPROVAL_URL || '';
const token = process.env.POCKETHARNESS_APPROVAL_TOKEN || '';
const sessionId = process.env.POCKETHARNESS_SESSION_ID || '';
if (!url || !token || !sessionId) emit({}); // passive: not a PocketHarness run

const policy = String(process.env.POCKETHARNESS_APPROVAL_POLICY || 'manualReview');
if (policy === 'allowAll') allow();

const toolName = String(input.tool_name || input.toolName || 'tool');
const toolKey = toolName.toLowerCase();
if (READ_ONLY.has(toolKey)) allow();
if (policy === 'autoReview' && EDIT_TOOLS.has(toolKey)) allow();
if (policy === 'off') deny('Shell approval is turned off for this chat.');

const waitMs = Math.max(5000, Number(process.env.POCKETHARNESS_APPROVAL_TIMEOUT_MS) || 570000);
const toolInput = input.tool_input === undefined ? null : input.tool_input;

try {
  const r = await postJson(url, token, {
    sessionId,
    toolName,
    toolInput,
    toolInputDescription: (toolInput && typeof toolInput === 'object' && typeof toolInput.description === 'string') ? toolInput.description : '',
    cwd: typeof input.cwd === 'string' ? input.cwd : '',
    hookEventName: String(input.hook_event_name || 'BeforeTool'),
    cliSessionId: typeof input.session_id === 'string' ? input.session_id : '',
  }, waitMs);
  const d = r && r.data && typeof r.data === 'object' ? r.data : {};
  if (d.behavior === 'allow') allow();
  deny(typeof d.message === 'string' && d.message ? d.message : 'Denied on the phone.');
} catch (e) {
  deny(`PocketHarness: no answer from the gateway (${(e && e.message) || e}). The action was not confirmed.`);
}
