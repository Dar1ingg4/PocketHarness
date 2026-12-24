#!/usr/bin/env node
/*
 * Mock OpenAI Codex CLI for tests: speaks the `codex exec --json` JSONL shape.
 * Reads the prompt from stdin. Records argv in $MOCK_ARGS_FILE when set.
 *
 * Prompts: "slow ..." waits for a signal; "please fail" emits turn.failed;
 * anything else: thread.started, reasoning, command_execution (started +
 * completed), agent_message, turn.completed.
 */
import fs from 'node:fs';

const argv = process.argv.slice(2);
// The adapter probes `codex exec --help` once to see whether --effort exists.
if (argv.includes('--help') || argv.includes('-h')) {
  process.stdout.write('Usage: codex exec [OPTIONS]\n  --json  JSONL output\n  --effort <level>  reasoning effort\n');
  process.exit(0);
}
if (process.env.MOCK_ARGS_FILE) {
  try { fs.appendFileSync(process.env.MOCK_ARGS_FILE, JSON.stringify(argv) + '\n'); } catch {}
}

let prompt = '';
process.stdin.setEncoding('utf8');
process.stdin.on('data', (c) => { prompt += c; });
process.stdin.on('end', () => {
  const emit = (o) => process.stdout.write(JSON.stringify(o) + '\n');
  emit({ type: 'thread.started', thread_id: 'codex-thread-0001' });
  emit({ type: 'turn.started' });

  if (prompt.includes('slow')) {
    setTimeout(() => {}, 60000);
    return;
  }
  if (prompt.includes('please fail')) {
    emit({ type: 'turn.failed', error: { message: 'Mock Codex failure: boom' } });
    return;
  }

  emit({ type: 'item.completed', item: { id: 'item_0', type: 'reasoning', text: `Codex thinking about ${prompt.trim()}` } });
  emit({ type: 'item.started', item: { id: 'item_1', type: 'command_execution', command: 'echo hi', aggregated_output: '', exit_code: null, status: 'in_progress' } });
  emit({ type: 'item.completed', item: { id: 'item_1', type: 'command_execution', command: 'echo hi', aggregated_output: 'hi\n', exit_code: 0, status: 'completed' } });
  emit({ type: 'item.completed', item: { id: 'item_2', type: 'agent_message', text: `Codex reply to: ${prompt.trim()}` } });
  emit({ type: 'turn.completed', usage: { input_tokens: 120, output_tokens: 30 } });
});
