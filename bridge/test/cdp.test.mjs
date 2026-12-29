// Tests for the CDP client's handling of a debug port that answers but has no
// page target yet: Bionic's browser endpoint opens a moment before its first
// window loads (or answers while every window is closed). The client polls
// /json for a short while instead of failing on the first empty list.
// Run with: node --test bridge/test/
import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import crypto from 'node:crypto';
import { CdpClient } from '../cdp.mjs';

const WS_GUID = '258EAFA5-E914-47DA-95CA-C5AB0DC85B11';

function wsSend(socket, text) {
  const payload = Buffer.from(text, 'utf8');
  let head;
  if (payload.length < 126) {
    head = Buffer.from([0x81, payload.length]);
  } else if (payload.length < 65536) {
    head = Buffer.alloc(4);
    head[0] = 0x81;
    head[1] = 126;
    head.writeUInt16BE(payload.length, 2);
  } else {
    head = Buffer.alloc(10);
    head[0] = 0x81;
    head[1] = 127;
    head.writeBigUInt64BE(BigInt(payload.length), 2);
  }
  socket.write(Buffer.concat([head, payload]));
}

/** Minimal server-side WebSocket: reads masked text frames, answers Runtime.enable. */
function handleUpgrade(req, socket) {
  const key = req.headers['sec-websocket-key'] || '';
  const accept = crypto.createHash('sha1').update(key + WS_GUID).digest('base64');
  socket.write(
    'HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n' +
    `Sec-WebSocket-Accept: ${accept}\r\n\r\n`,
  );
  const state = { buf: Buffer.alloc(0) };
  const onText = (text) => {
    let msg;
    try { msg = JSON.parse(text); } catch { return; }
    if (msg && msg.method === 'Runtime.enable') wsSend(socket, JSON.stringify({ id: msg.id, result: {} }));
  };
  socket.on('data', (chunk) => {
    state.buf = Buffer.concat([state.buf, chunk]);
    for (;;) {
      const b = state.buf;
      if (b.length < 2) return;
      const op = b[0] & 0x0f;
      let len = b[1] & 0x7f;
      let off = 2;
      if (len === 126) {
        if (b.length < 4) return;
        len = b.readUInt16BE(2);
        off = 4;
      } else if (len === 127) {
        if (b.length < 10) return;
        len = Number(b.readBigUInt64BE(2));
        off = 10;
      }
      const masked = (b[1] & 0x80) !== 0;
      const maskLen = masked ? 4 : 0;
      if (b.length < off + maskLen + len) return;
      let payload = b.subarray(off + maskLen, off + maskLen + len);
      if (masked) {
        const mask = b.subarray(off, off + 4);
        payload = Buffer.from(payload.map((v, i) => v ^ mask[i % 4]));
      }
      state.buf = b.subarray(off + maskLen + len);
      if (op === 0x8) { socket.end(); return; }
      if (op === 0x1) onText(payload.toString('utf8'));
    }
  });
  socket.on('error', () => {});
}

/**
 * Fake CDP endpoint. `pageAfter`: the number of /json requests answered with
 * an empty list before a page target appears (Infinity = never).
 */
function makeCdp({ pageAfter = 0 } = {}) {
  const hits = { n: 0 };
  let port = 0;
  const server = http.createServer((req, res) => {
    if (req.url === '/json/version') {
      res.setHeader('content-type', 'application/json');
      res.end(JSON.stringify({ Browser: 'FakeBionic/1.0' }));
      return;
    }
    if (req.url === '/json') {
      hits.n += 1;
      res.setHeader('content-type', 'application/json');
      if (hits.n <= pageAfter) {
        res.end('[]');
        return;
      }
      res.end(JSON.stringify([
        { id: 'background-1', type: 'service_worker', title: 'worker', url: 'app://sw.js' },
        { id: 'page-1', type: 'page', title: 'Bionic main window', url: 'app://bionic/index.html', webSocketDebuggerUrl: `ws://127.0.0.1:${port}/devtools/page/page-1` },
      ]));
      return;
    }
    res.statusCode = 404;
    res.end('{}');
  });
  server.on('upgrade', handleUpgrade);
  return new Promise((resolve) => {
    server.listen(0, '127.0.0.1', () => {
      port = server.address().port;
      resolve({ server, port, hits });
    });
  });
}

test('a debug port without a page target is polled, then reported clearly', async () => {
  const { server, port, hits } = await makeCdp({ pageAfter: Infinity });
  try {
    const client = new CdpClient({ host: '127.0.0.1', port, pageWaitMs: 200, pagePollMs: 20 });
    const started = Date.now();
    await assert.rejects(
      () => client.ensureConnected(),
      /No page target found on the Bionic debugging port/,
    );
    assert.ok(Date.now() - started >= 150, 'kept polling for the whole pageWaitMs window');
    assert.ok(hits.n >= 3, `expected repeated /json polls, got ${hits.n}`);
  } finally {
    server.close();
  }
});

test('connects as soon as a page target shows up', async () => {
  const { server, port, hits } = await makeCdp({ pageAfter: 2 });
  try {
    const client = new CdpClient({ host: '127.0.0.1', port, pageWaitMs: 2000, pagePollMs: 20 });
    await client.ensureConnected();
    assert.equal(client.target.id, 'page-1');
    assert.equal(client.target.title, 'Bionic main window');
    assert.equal(hits.n, 3, 'two empty answers, then the page');
    client.close();
  } finally {
    server.close();
  }
});

test('pageTargets keeps only pages with a WebSocket URL', () => {
  const pages = CdpClient.pageTargets([
    { id: 'a', type: 'page', webSocketDebuggerUrl: 'ws://x/1' },
    { id: 'b', type: 'page' },
    { id: 'c', type: 'browser', webSocketDebuggerUrl: 'ws://x/2' },
    null,
  ]);
  assert.deepEqual(pages.map((p) => p.id), ['a']);
});
