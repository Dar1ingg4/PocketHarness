#!/usr/bin/env node
/*
 * Mock Qwen Code CLI for tests: speaks the Claude-like stream-json of
 * `qwen --output-format stream-json ...` with the prompt on stdin.
 */
import fs from 'node:fs';

const argv = process.argv.slice(2);
if (process.env.MOCK_ARGS_FILE) {
  try { fs.appendFileSync(process.env.MOCK_ARGS_FILE, JSON.stringify(argv) + '\n'); } catch {}
}

let input = '';
process.stdin.setEncoding('utf8');
process.stdin.on('data', (c) => { input += c; });
process.stdin.on('end', () => {
  const prompt = (input.trim() || argv[argv.length - 1] || '').trim();
  const emit = (o) => process.stdout.write(JSON.stringify(o) + '\n');
  const sid = 'qwen-session-0001';

  emit({ type: 'system', subtype: 'init', session_id: sid, model: 'qwen-test' });

  if (prompt.includes('slow')) {
    setTimeout(() => {}, 60000);
  } else if (prompt.includes('please fail')) {
    emit({ type: 'result', subtype: 'error_during_execution', is_error: true, result: 'Mock Qwen failure: boom', session_id: sid, duration_ms: 10, usage: { input_tokens: 5, output_tokens: 1 } });
    process.exit(1);
  } else {
    emit({
      type: 'assistant',
      message: {
        role: 'assistant', model: 'qwen-test',
        content: [
          { type: 'thinking', thinking: `Qwen thinking about ${prompt}` },
          { type: 'tool_use', id: 'qwen-tool-1', name: 'read_file', input: { file_path: 'README.md' } },
        ],
      },
      session_id: sid,
    });
    emit({
      type: 'user',
      message: { role: 'user', content: [{ type: 'tool_result', tool_use_id: 'qwen-tool-1', content: '# readme', is_error: false }] },
      session_id: sid,
    });
    emit({
      type: 'assistant',
      message: { role: 'assistant', model: 'qwen-test', content: [{ type: 'text', text: `Qwen reply to: ${prompt}` }] },
      session_id: sid,
    });
    emit({ type: 'result', subtype: 'success', is_error: false, duration_ms: 777, num_turns: 2, result: `Qwen reply to: ${prompt}`, session_id: sid, usage: { input_tokens: 150, output_tokens: 25 } });
  }
});
