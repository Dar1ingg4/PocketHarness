#!/usr/bin/env node
/*
 * Mock Google Antigravity CLI for tests: speaks `agy --input-format stream-json
 * --output-format stream-json` (and `agy -p <prompt>`) plus `agy models`.
 *
 * - `models`: prints a model list (one label + slug per line).
 * - Prompts are read from stdin as one JSON user event, or from `-p <prompt>`.
 * - Prompts: "slow ..." waits; "please fail" ends with an ERROR result;
 *   "delta only" streams text_delta ACTIVE events only; prompts carrying the
 *   attachment header reply with the attached file content; anything else:
 *   a tool step (run_command), an agent_response step (ACTIVE + DONE deltas)
 *   and a SUCCESS result.
 */
import fs from 'node:fs';

const argv = process.argv.slice(2);
if (argv[0] === 'models') {
  process.stdout.write('Available models:\n  Gemini 4 Neon (High)  gemini-4-neon-high\n  Gemini 4 Neon (Medium)  gemini-4-neon-medium\n');
  process.exit(0);
}
if (process.env.MOCK_ARGS_FILE) {
  try { fs.appendFileSync(process.env.MOCK_ARGS_FILE, JSON.stringify(argv) + '\n'); } catch {}
}

function readAttached(prompt) {
  if (!prompt.includes('Attached files saved on this PC')) return null;
  const m = prompt.match(/\): (.+)$/m);
  if (!m) return null;
  try { return fs.readFileSync(m[1].trim(), 'utf8'); } catch { return 'missing'; }
}

let raw = '';
process.stdin.setEncoding('utf8');
process.stdin.on('data', (c) => { raw += c; });
process.stdin.on('end', () => {
  let prompt = '';
  const trimmed = raw.trim();
  if (trimmed.startsWith('{')) {
    try {
      const j = JSON.parse(trimmed.split('\n')[0]);
      prompt = String((j.message && j.message.content) || '');
    } catch {}
  }
  if (!prompt) {
    const i = argv.findIndex((a) => a === '-p' || a === '--print' || a === '--prompt');
    if (i >= 0) prompt = argv[i + 1] || '';
  }
  prompt = prompt.trim();
  const emit = (o) => process.stdout.write(JSON.stringify(o) + '\n');
  const cid = 'agy-conv-0001';
  emit({ event: 'init', conversation_id: cid, init: { cwd: process.cwd(), tools: ['run_command', 'write_to_file'], permission_mode: 'request-review' } });
  emit({ event: 'step_update', step_update: { conversation_id: cid, step_index: 0, state: 'DONE', step_type: 'user_input' } });

  if (prompt.includes('slow')) {
    setTimeout(() => {}, 60000);
    return;
  }
  if (prompt.includes('please fail')) {
    emit({ event: 'result', result: { conversation_id: cid, status: 'ERROR', response: '', error: 'Mock Antigravity failure: boom', duration_seconds: 0.1, num_turns: 1, usage: { input_tokens: 5, output_tokens: 1, total_tokens: 6 } } });
    process.exit(1);
  }
  if (prompt.includes('delta only')) {
    emit({ event: 'step_update', step_update: { conversation_id: cid, step_index: 1, state: 'ACTIVE', step_type: 'agent_response', text_delta: 'Delta ' } });
    emit({ event: 'step_update', step_update: { conversation_id: cid, step_index: 1, state: 'ACTIVE', step_type: 'agent_response', text_delta: 'reply' } });
    emit({ event: 'result', result: { conversation_id: cid, status: 'SUCCESS', response: 'Delta reply', duration_seconds: 0.4, num_turns: 1, usage: { input_tokens: 20, output_tokens: 2, total_tokens: 22 } } });
    return;
  }
  const attached = readAttached(prompt);
  const answer = attached !== null ? `Agy attachment content: ${attached}` : `Agy reply to: ${prompt}`;
  if (attached === null) {
    emit({ event: 'step_update', step_update: { conversation_id: cid, step_index: 2, state: 'DONE', step_type: 'tool', tool_name: 'run_command', duration_seconds: 0.07, tool_info: { name: 'run_command', parameters: { CommandLine: 'echo hi' }, output: 'hi\r\n' } } });
  }
  emit({ event: 'step_update', step_update: { conversation_id: cid, step_index: 3, state: 'ACTIVE', step_type: 'agent_response', text_delta: answer.slice(0, 4) } });
  emit({ event: 'step_update', step_update: { conversation_id: cid, step_index: 3, state: 'DONE', step_type: 'agent_response', text_delta: answer.slice(4) + '\n', duration_seconds: 1.5, usage: { input_tokens: 300, output_tokens: 50, total_tokens: 350 } } });
  emit({ event: 'result', result: { conversation_id: cid, status: 'SUCCESS', response: `${answer}\n`, duration_seconds: 1.5, num_turns: 1, usage: { input_tokens: 300, output_tokens: 50, total_tokens: 350 } } });
});
