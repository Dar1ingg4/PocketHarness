#!/usr/bin/env node
/*
 * Mock Claude Code CLI for tests: speaks the stream-json protocol shape of
 * `claude -p --output-format stream-json --verbose`. Reads the prompt from
 * stdin. Keeps a record of received argv in $MOCK_ARGS_FILE (one JSON line
 * per run) so tests can assert --resume / --model / --permission-mode.
 *
 * Prompts: "slow ..." waits for a signal; "please fail" returns an error
 * result; "result only" emits no assistant event (only the result event);
 * anything else: thinking + Bash tool call + tool result + text + result.
 */
import fs from 'node:fs';
import { spawnSync } from 'node:child_process';

const argv = process.argv.slice(2);
if (process.env.MOCK_ARGS_FILE) {
  try { fs.appendFileSync(process.env.MOCK_ARGS_FILE, JSON.stringify(argv) + '\n'); } catch {}
}
if (process.env.MOCK_CWD_FILE) {
  try { fs.appendFileSync(process.env.MOCK_CWD_FILE, JSON.stringify(process.cwd()) + '\n'); } catch {}
}

// 1x1 transparent PNG for the "show image" tool result.
const PNG_1X1 = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

let prompt = '';
process.stdin.setEncoding('utf8');
process.stdin.on('data', (c) => { prompt += c; });
process.stdin.on('end', () => {
  const sid = 'claude-session-0001';
  const emit = (o) => process.stdout.write(JSON.stringify(o) + '\n');

  emit({
    type: 'system', subtype: 'init', session_id: sid, model: 'claude-sonnet-4-5', tools: ['Bash'], permissionMode: 'acceptEdits',
    // Headless slash commands reported by Claude Code (a couple are unknown to the adapter on purpose).
    slash_commands: ['compact', 'clear', 'context', 'usage', 'init', 'code-review', 'security-review', 'mcp', 'doctor', 'resume'],
  });

  if (prompt.includes('slow')) {
    setTimeout(() => {}, 60000);
    return;
  }
  if (prompt.includes('show image')) {
    emit({ type: 'assistant', message: { role: 'assistant', model: 'claude-sonnet-4-5', content: [{ type: 'tool_use', id: 'toolu_img', name: 'Read', input: { file_path: 'shot.png' } }] }, session_id: sid });
    emit({
      type: 'user',
      message: {
        role: 'user',
        content: [{
          type: 'tool_result',
          tool_use_id: 'toolu_img',
          content: [
            { type: 'text', text: 'screenshot taken' },
            { type: 'image', source: { type: 'base64', media_type: 'image/png', data: PNG_1X1 } },
          ],
        }],
      },
      session_id: sid,
    });
    emit({ type: 'assistant', message: { role: 'assistant', model: 'claude-sonnet-4-5', content: [{ type: 'text', text: 'Image shown' }] }, session_id: sid });
    emit({ type: 'result', subtype: 'success', is_error: false, result: 'Image shown', session_id: sid, duration_ms: 30, usage: { input_tokens: 10, output_tokens: 5 } });
    return;
  }
  if (prompt.includes('needs approval')) {
    // Runs the PermissionRequest hook from --settings the way Claude Code
    // does: hook input JSON on stdin, decision JSON on stdout.
    let out = 'no-settings';
    try {
      const i = argv.indexOf('--settings');
      const settings = JSON.parse(fs.readFileSync(argv[i + 1], 'utf8'));
      const hook = settings.hooks.PermissionRequest[0].hooks[0];
      const r = spawnSync(hook.command, {
        shell: true, encoding: 'utf8', timeout: 30000, env: process.env,
        input: JSON.stringify({ session_id: sid, hook_event_name: 'PermissionRequest', tool_name: 'Bash', tool_input: { command: 'rm -rf build' }, cwd: process.cwd() }),
      });
      out = (r.stdout || '').trim() || ('hook-stderr:' + (r.stderr || '').trim());
    } catch (e) { out = 'settings-error:' + e.message; }
    emit({ type: 'assistant', message: { role: 'assistant', model: 'claude-sonnet-4-5', content: [{ type: 'text', text: 'Decision: ' + out }] }, session_id: sid });
    emit({ type: 'result', subtype: 'success', is_error: false, result: 'Decision: ' + out, session_id: sid, duration_ms: 5, usage: { input_tokens: 1, output_tokens: 1 } });
    return;
  }
  if (prompt.includes('please fail')) {
    emit({ type: 'result', subtype: 'error_during_execution', is_error: true, result: 'Mock Claude failure: boom', session_id: sid, duration_ms: 10, usage: { input_tokens: 5, output_tokens: 1 } });
    return;
  }
  if (prompt.includes('result only')) {
    emit({ type: 'result', subtype: 'success', is_error: false, result: `Result-only reply to: ${prompt.trim()}`, session_id: sid, duration_ms: 50, usage: { input_tokens: 10, output_tokens: 5 } });
    return;
  }

  emit({
    type: 'assistant',
    message: {
      role: 'assistant', model: 'claude-sonnet-4-5',
      content: [
        { type: 'thinking', thinking: `Thinking about ${prompt.trim()}` },
        { type: 'tool_use', id: 'toolu_1', name: 'Bash', input: { command: 'echo hi' } },
      ],
    },
    session_id: sid,
  });
  emit({
    type: 'user',
    message: { role: 'user', content: [{ type: 'tool_result', tool_use_id: 'toolu_1', content: 'hi\n' }] },
    session_id: sid,
  });
  emit({
    type: 'assistant',
    message: { role: 'assistant', model: 'claude-sonnet-4-5', content: [{ type: 'text', text: `Claude reply to: ${prompt.trim()}` }] },
    session_id: sid,
  });
  emit({
    type: 'result', subtype: 'success', is_error: false, duration_ms: 1234, num_turns: 2,
    result: `Claude reply to: ${prompt.trim()}`, session_id: sid,
    usage: { input_tokens: 100, output_tokens: 20 },
  });
});
