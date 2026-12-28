#!/usr/bin/env node
/*
 * Tiny demo harness for trying PocketHarness without any AI CLI installed
 * (handy for quick tests and for store reviewers). It reads the prompt from
 * stdin (the generic CLI adapter writes it there) and prints a Markdown
 * answer after a short pause.
 *
 *   node bridge/bridge.mjs --harness cli --cli-command "node bridge/demo-agent.mjs"
 */
const delay = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

let prompt = '';
process.stdin.setEncoding('utf8');
if (process.stdin.isTTY) {
  prompt = process.env.POCKETHARNESS_PROMPT || '';
  await run();
} else {
  process.stdin.on('data', (chunk) => { prompt += chunk; });
  process.stdin.on('end', () => { run(); });
}

async function run() {
  const text = String(prompt || process.env.POCKETHARNESS_PROMPT || '').trim();
  const firstLine = text.split(/\r?\n/).find((line) => line.trim().length > 0) || '(empty message)';
  const quoted = firstLine.length > 160 ? firstLine.slice(0, 157) + '…' : firstLine;
  const tick = String.fromCharCode(96);
  const fence = tick + tick + tick;
  await delay(500);
  const lines = [
    '**PocketHarness demo agent** — no AI model is connected; this reply comes from ' + tick + 'bridge/demo-agent.mjs' + tick + '.',
    '',
    'You said: ' + quoted,
    '',
    'This demo shows that the link works end to end:',
    '',
    '- Markdown: **bold**, *italic*, ' + tick + 'inline code' + tick + ' and lists',
    '- Code blocks:',
    '',
    fence + 'js',
    'console.log("hello from PocketHarness");',
    fence,
    '',
    'Connect a real harness on the PC (Claude Code, Codex, Bionic, DeepSeek, OpenAI-compatible server…) when you are ready.',
    '',
  ];
  process.stdout.write(lines.join('\n'));
}
