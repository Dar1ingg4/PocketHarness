#!/usr/bin/env node
/*
 * PocketHarness approval hook (PermissionRequest).
 *
 * Claude Code (`hooks.PermissionRequest` in a per-run --settings file) and
 * Codex CLI (`PermissionRequest` hook passed with -c) run this script whenever
 * the agent asks for permission to use a tool. The hook forwards the request
 * to the local PocketHarness gateway, waits there until the user answers on
 * the phone (Allow / Deny) and prints the PermissionRequest decision JSON the
 * CLI expects.
 *
 * Environment (set by the gateway for the CLI process):
 *   POCKETHARNESS_SESSION_ID       gateway chat id
 *   POCKETHARNESS_APPROVAL_URL     http://127.0.0.1:<port>/api/internal/approval
 *   POCKETHARNESS_APPROVAL_TOKEN   per-run secret
 *   POCKETHARNESS_APPROVAL_TIMEOUT_MS  optional wait limit (default 570 s)
 *
 * Fail closed: missing settings, gateway errors, no answer in time -> deny.
 */
import http from 'node:http';
import https from 'node:https';

const HOOK_EVENT = 'PermissionRequest';
const interactiveOnly = new Set(['AskUserQuestion', 'ExitPlanMode']);

function emit(decision, code = 0) {
  const out = { hookSpecificOutput: { hookEventName: HOOK_EVENT, decision } };
  try { process.stdout.write(JSON.stringify(out) + '\n'); } catch {}
  process.exit(code);
}

const deny = (message) => emit({ behavior: 'deny', message });
const allow = () => emit({ behavior: 'allow' });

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
    try { u = new URL(url); } catch { reject(new Error('bad approval URL')); return; }
    const mod = u.protocol === 'https:' ? https : http;
    const payload = Buffer.from(JSON.stringify(body), 'utf8');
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

const raw = await readStdin();
let input = null;
try { input = JSON.parse(raw || '{}'); } catch { input = null; }
if (!input || typeof input !== 'object') deny('PocketHarness: could not read the permission request.');

const toolName = String(input.tool_name || 'tool');
if (interactiveOnly.has(toolName)) {
  deny('This prompt only works in an interactive terminal. PocketHarness remote approvals cover tool permissions; continue in plain text.');
}

const url = process.env.POCKETHARNESS_APPROVAL_URL || '';
const token = process.env.POCKETHARNESS_APPROVAL_TOKEN || '';
const sessionId = process.env.POCKETHARNESS_SESSION_ID || '';
if (!url || !token || !sessionId) deny('PocketHarness remote approvals are not configured for this run.');

const waitMs = Math.max(5000, Number(process.env.POCKETHARNESS_APPROVAL_TIMEOUT_MS) || 570000);

try {
  const r = await postJson(url, token, {
    sessionId,
    toolName,
    toolInput: input.tool_input === undefined ? null : input.tool_input,
    toolInputDescription: typeof input.tool_input === 'object' && input.tool_input && typeof input.tool_input.description === 'string'
      ? input.tool_input.description : '',
    cwd: typeof input.cwd === 'string' ? input.cwd : '',
    hookEventName: HOOK_EVENT,
    cliSessionId: typeof input.session_id === 'string' ? input.session_id : '',
    turnId: typeof input.turn_id === 'string' ? input.turn_id : '',
    model: typeof input.model === 'string' ? input.model : '',
  }, waitMs);
  const d = r && r.data && typeof r.data === 'object' ? r.data : {};
  if (d.behavior === 'allow') allow();
  deny(typeof d.message === 'string' && d.message ? d.message : 'Denied on the phone.');
} catch (e) {
  deny(`PocketHarness: no answer from the gateway (${(e && e.message) || e}). The action was not confirmed.`);
}
