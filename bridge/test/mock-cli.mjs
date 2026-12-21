// Mock CLI harness used by the adapter tests: reads the prompt from stdin and
// prints an answer. "slow" delays the answer (to test interrupt), "fail" exits
// with a non-zero code.
let data = '';
process.stdin.setEncoding('utf8');
process.stdin.on('data', (d) => { data += d; });
process.stdin.on('end', async () => {
  const msg = data.trim();
  if (msg.includes('slow')) await new Promise((r) => setTimeout(r, 8000));
  if (msg.includes('fail')) {
    console.error('mock cli failure');
    process.exit(2);
  }
  console.log(`CLI reply to: ${msg}`);
});
