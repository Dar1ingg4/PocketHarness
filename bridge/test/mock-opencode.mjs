#!/usr/bin/env node
/*
 * Mock OpenCode CLI for tests: speaks `opencode run --format json ...` with the
 * prompt on stdin, and `opencode models`.
 */
import fs from 'node:fs';

const argv = process.argv.slice(2);
if (argv[0] === 'models') {
  process.stdout.write('mock/model-a\nmock/model-b\n');
  process.exit(0);
}
if (process.env.MOCK_ARGS_FILE) {
  try { fs.appendFileSync(process.env.MOCK_ARGS_FILE, JSON.stringify(argv) + '\n'); } catch {}
}

let input = '';
process.stdin.setEncoding('utf8');
process.stdin.on('data', (c) => { input += c; });
process.stdin.on('end', () => {
  let argPrompt = '';
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === 'run' || a === '--format' || a === 'json' || a === '--thinking') continue;
    if (a === '-s' || a === '--session' || a === '-m' || a === '--model' || a === '--agent' || a === '-f' || a === '--file') { i++; continue; }
    argPrompt = a;
  }
  const prompt = (input.trim() || argPrompt).trim();

  function readAttached(p) {
    if (!p.includes('Attached files saved on this PC')) return null;
    const m = p.match(/\): (.+)$/m);
    if (!m) return null;
    try { return fs.readFileSync(m[1].trim(), 'utf8'); } catch { return 'missing'; }
  }

  const emit = (o) => process.stdout.write(JSON.stringify(o) + '\n');
  const sid = 'opencode-session-0001';
  emit({ type: 'step_start', timestamp: 1, sessionID: sid, part: { type: 'step-start' } });

  if (prompt.includes('slow')) {
    setTimeout(() => {}, 60000);
  } else if (prompt.includes('please fail')) {
    emit({ type: 'error', timestamp: 2, sessionID: sid, error: { name: 'ProviderAuthError', data: { message: 'Mock OpenCode failure: boom' } } });
    process.exit(1);
  } else {
    const attached = readAttached(prompt);
    if (attached === null) {
      emit({ type: 'reasoning', timestamp: 2, sessionID: sid, part: { type: 'reasoning', text: `OpenCode thinking about ${prompt}` } });
      emit({ type: 'tool_use', timestamp: 3, sessionID: sid, part: { id: 'op-tool-1', tool: 'read', state: { status: 'completed', input: { filePath: 'README.md' }, output: '# readme', title: 'README.md' } } });
    }
    const answer = attached !== null ? `OpenCode attachment content: ${attached}` : `OpenCode reply to: ${prompt}`;
    emit({ type: 'text', timestamp: 4, sessionID: sid, part: { type: 'text', text: answer, time: { start: 1, end: 2 } } });
    emit({ type: 'step_finish', timestamp: 5, sessionID: sid, part: { type: 'step-finish', reason: 'stop', tokens: { input: 200, output: 30, reasoning: 5, cache: { read: 0, write: 0 } }, cost: 0.001 } });
  }
});
