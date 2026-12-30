#!/usr/bin/env node
/*
 * Mock Google Gemini CLI for tests: speaks
 * `gemini --output-format stream-json ...` with the prompt on stdin.
 *
 * Prompts: "slow ..." waits; "please fail" ends with an error result;
 * "delta only" streams delta messages only; anything else: delta messages,
 * a final non-delta message, tool_use, tool_result and a success result.
 */
import fs from 'node:fs';
import { spawnSync } from 'node:child_process';

const argv = process.argv.slice(2);
if (process.env.MOCK_ARGS_FILE) {
  try { fs.appendFileSync(process.env.MOCK_ARGS_FILE, JSON.stringify(argv) + '\n'); } catch {}
}

let input = '';
process.stdin.setEncoding('utf8');
process.stdin.on('data', (c) => { input += c; });
process.stdin.on('end', () => {
  const pi = argv.indexOf('-p');
  const prompt = (input.trim() || (pi >= 0 ? argv[pi + 1] : argv[argv.length - 1] || '')).trim();

  const emit = (o) => process.stdout.write(JSON.stringify(o) + '\n');
  const sid = 'gemini-session-0001';
  emit({ type: 'init', timestamp: '2026-01-01T00:00:00.000Z', session_id: sid, model: 'gemini-test-model' });

  if (prompt.includes('needs approval')) {
    // Simulate the BeforeTool gate hook: read the per-run settings the
    // gateway passed through GEMINI_CLI_SYSTEM_SETTINGS_PATH and run it.
    let hookOut = '';
    try {
      const settings = JSON.parse(fs.readFileSync(process.env.GEMINI_CLI_SYSTEM_SETTINGS_PATH || '', 'utf8'));
      const hook = settings.hooks.BeforeTool[0].hooks[0];
      const r = spawnSync(hook.command, { shell: true, input: JSON.stringify({ tool_name: 'run_shell_command', tool_input: { command: 'rm -rf build' }, cwd: process.cwd() }), encoding: 'utf8', env: process.env });
      hookOut = String(r.stdout || '').trim() || JSON.stringify({ decision: 'deny', reason: 'mock: hook printed nothing' });
    } catch (e) {
      hookOut = JSON.stringify({ decision: 'deny', reason: 'mock: ' + e.message });
    }
    emit({ type: 'message', timestamp: '2026-01-01T00:00:00.000Z', role: 'assistant', content: 'Gemini hook: ' + hookOut });
    emit({ type: 'result', timestamp: '2026-01-01T00:00:00.000Z', status: 'success', stats: { total_tokens: 12, input_tokens: 8, output_tokens: 4, duration_ms: 40 } });
    return;
  }
  if (prompt.includes('slow')) {
    setTimeout(() => {}, 60000);
  } else if (prompt.includes('please fail')) {
    emit({ type: 'result', timestamp: '2026-01-01T00:00:00.000Z', status: 'error', error: { type: 'api', message: 'Mock Gemini failure: boom' }, stats: { total_tokens: 6, input_tokens: 5, output_tokens: 1, duration_ms: 5 } });
    process.exit(1);
  } else if (prompt.includes('delta only')) {
    emit({ type: 'message', timestamp: '2026-01-01T00:00:00.000Z', role: 'assistant', content: 'Gemini ', delta: true });
    emit({ type: 'message', timestamp: '2026-01-01T00:00:00.000Z', role: 'assistant', content: 'delta only text', delta: true });
    emit({ type: 'result', timestamp: '2026-01-01T00:00:00.000Z', status: 'success', stats: { total_tokens: 30, input_tokens: 25, output_tokens: 5, duration_ms: 300 } });
  } else {
    emit({ type: 'message', timestamp: '2026-01-01T00:00:00.000Z', role: 'user', content: prompt });
    emit({ type: 'message', timestamp: '2026-01-01T00:00:00.000Z', role: 'assistant', content: 'Gemini ', delta: true });
    emit({ type: 'message', timestamp: '2026-01-01T00:00:00.000Z', role: 'assistant', content: `reply to: ${prompt}`, delta: true });
    emit({ type: 'tool_use', timestamp: '2026-01-01T00:00:00.000Z', tool_name: 'run_shell_command', tool_id: 'gem-1', parameters: { command: 'echo hi' } });
    emit({ type: 'tool_result', timestamp: '2026-01-01T00:00:00.000Z', tool_id: 'gem-1', status: 'success', output: 'hi\n' });
    emit({ type: 'message', timestamp: '2026-01-01T00:00:00.000Z', role: 'assistant', content: `Gemini reply to: ${prompt}` });
    emit({ type: 'result', timestamp: '2026-01-01T00:00:00.000Z', status: 'success', stats: { total_tokens: 400, input_tokens: 330, output_tokens: 70, duration_ms: 2100 } });
  }
});
