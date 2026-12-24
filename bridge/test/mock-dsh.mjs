#!/usr/bin/env node
/*
 * Mock DeepSeek Harness CLI for tests: speaks the `dsh --profile headless --json`
 * NDJSON event stream. Reads the task from stdin. Records argv in
 * $MOCK_ARGS_FILE when set.
 *
 * Prompts: "slow ..." waits for a signal; "please fail" ends with an error
 * final; prompts carrying the attachment header reply with the attached file
 * content; anything else: session, thinking, tool_call, tool_result, text,
 * step_end usage, turn_end, final.
 */
import fs from 'node:fs';

const argv = process.argv.slice(2);
if (process.env.MOCK_ARGS_FILE) {
  try { fs.appendFileSync(process.env.MOCK_ARGS_FILE, JSON.stringify(argv) + '\n'); } catch {}
}

function readAttached(prompt) {
  if (!prompt.includes('Attached files saved on this PC')) return null;
  const m = prompt.match(/\): (.+)$/m);
  if (!m) return null;
  try { return fs.readFileSync(m[1].trim(), 'utf8'); } catch { return 'missing'; }
}

let task = '';
process.stdin.setEncoding('utf8');
process.stdin.on('data', (c) => { task += c; });
process.stdin.on('end', () => {
  const emit = (o) => process.stdout.write(JSON.stringify(o) + '\n');
  const prompt = task.trim();
  const sid = 'dsh-session-0001';
  emit({ type: 'session', sessionId: sid, cwd: process.cwd() });
  emit({ type: 'status', phase: 'turn_start', turn: 1 });
  emit({ type: 'status', phase: 'step_start', turn: 1, step: 1 });

  if (prompt.includes('slow')) {
    setTimeout(() => {}, 60000);
    return;
  }
  if (prompt.includes('please fail')) {
    emit({ type: 'status', phase: 'turn_end', turn: 1, reason: { kind: 'error', message: 'Mock DSH failure: boom' } });
    emit({ type: 'final', sessionId: sid, reason: { kind: 'error', message: 'Mock DSH failure: boom' }, text: '' });
    process.exit(1);
  }

  const attached = readAttached(prompt);
  if (attached !== null) {
    const answer = `DSH attachment content: ${attached}`;
    emit({ type: 'text', text: answer });
    emit({ type: 'status', phase: 'step_end', turn: 1, step: 1, usage: { inputTokens: 50, outputTokens: 10 } });
    emit({ type: 'status', phase: 'turn_end', turn: 1, reason: { kind: 'completed' } });
    emit({ type: 'final', sessionId: sid, reason: { kind: 'completed' }, text: answer });
    return;
  }

  emit({ type: 'thinking', text: `DSH thinking about ${prompt}` });
  emit({ type: 'tool_call', callId: 'call_1', tool: 'bash', input: { command: 'echo hi' } });
  emit({ type: 'tool_result', callId: 'call_1', status: 'completed', result: 'hi\n' });
  emit({ type: 'text', text: `DSH reply to: ${prompt}` });
  emit({ type: 'status', phase: 'step_end', turn: 1, step: 1, usage: { inputTokens: 210, outputTokens: 40 } });
  emit({ type: 'status', phase: 'turn_end', turn: 1, reason: { kind: 'completed' } });
  emit({ type: 'final', sessionId: sid, reason: { kind: 'completed' }, text: `DSH reply to: ${prompt}` });
});
