/*
 * Minimal RFC 6455 WebSocket server for the gateway (zero dependencies).
 *
 * Used by host mode: a phone that lets the PC agent control it keeps an
 * outgoing WebSocket open to /api/host/ws, and the gateway pushes JSON
 * commands (screenshot, tap, ui_dump, shell…) over that socket.
 *
 * The implementation covers what a JSON-RPC-style channel needs:
 *   - the HTTP upgrade handshake (SHA-1 + GUID, Sec-WebSocket-Accept);
 *   - masked client frames, unmasked server frames, 7/16/64-bit lengths;
 *   - fragmented messages (continuation frames);
 *   - ping / pong / close control frames;
 *   - a payload size limit so a broken peer cannot exhaust memory.
 *
 * Events: 'message' (string for text frames, Buffer for binary), 'pong',
 * 'close' (code, reason) — emitted once.
 */

import crypto from 'node:crypto';

const GUID = '258EAFA5-E914-47DA-95CA-C5AB0DC85B11';
export const WS_MAX_PAYLOAD = 16 * 1024 * 1024;

const STATUS_REASONS = {
  400: 'Bad Request',
  401: 'Unauthorized',
  403: 'Forbidden',
  404: 'Not Found',
  409: 'Conflict',
  426: 'Upgrade Required',
  503: 'Service Unavailable',
};

function encodeFrame(opcode, payload) {
  const len = payload.length;
  let header;
  if (len < 126) {
    header = Buffer.alloc(2);
    header[1] = len;
  } else if (len < 65536) {
    header = Buffer.alloc(4);
    header[1] = 126;
    header.writeUInt16BE(len, 2);
  } else {
    header = Buffer.alloc(10);
    header[1] = 127;
    header.writeBigUInt64BE(BigInt(len), 2);
  }
  header[0] = 0x80 | (opcode & 0x0f); // FIN + opcode; server frames are never masked
  return Buffer.concat([header, payload]);
}

function closePayload(code, reason) {
  const text = Buffer.from(String(reason || ''), 'utf8').subarray(0, 123);
  const buf = Buffer.alloc(2 + text.length);
  buf.writeUInt16BE(code & 0xffff, 0);
  text.copy(buf, 2);
  return buf;
}

export class WsConnection {
  constructor(socket, { maxPayload = WS_MAX_PAYLOAD, now = () => Date.now() } = {}) {
    this.socket = socket;
    this.maxPayload = maxPayload;
    this.now = now;
    this.open = true;
    this.lastActivity = now();
    this._handlers = { message: [], close: [], pong: [] };
    this._buf = Buffer.alloc(0);
    this._fragments = [];
    this._fragOpcode = 0;
    this._fragLength = 0;
    this._closeEmitted = false;
    this._closeSent = false;
    this._code = 1006;
    this._reason = '';
    this._killTimer = null;
    try { socket.setNoDelay(true); } catch { /* ignore */ }
    socket.on('data', (d) => this._onData(d));
    socket.on('close', () => this._finish());
    socket.on('error', () => { try { socket.destroy(); } catch { /* ignore */ } });
    socket.on('end', () => { try { socket.end(); } catch { /* ignore */ } });
  }

  on(event, cb) {
    const list = this._handlers[event];
    if (list && typeof cb === 'function') list.push(cb);
    return this;
  }

  _emit(event, ...args) {
    for (const cb of this._handlers[event] || []) {
      try { cb(...args); } catch { /* a listener must not break the parser */ }
    }
  }

  sendText(text) {
    if (!this.open) return false;
    try {
      this.socket.write(encodeFrame(0x1, Buffer.from(String(text), 'utf8')));
      return true;
    } catch {
      return false;
    }
  }

  sendJson(obj) {
    return this.sendText(JSON.stringify(obj));
  }

  ping(payload = Buffer.alloc(0)) {
    if (!this.open) return false;
    try {
      this.socket.write(encodeFrame(0x9, Buffer.isBuffer(payload) ? payload.subarray(0, 125) : Buffer.from(String(payload)).subarray(0, 125)));
      return true;
    } catch {
      return false;
    }
  }

  close(code = 1000, reason = '') {
    if (this._closeSent) return;
    this._closeSent = true;
    this.open = false;
    this._code = code;
    this._reason = String(reason || '');
    try {
      this.socket.write(encodeFrame(0x8, closePayload(code, reason)));
    } catch { /* ignore */ }
    try { this.socket.end(); } catch { /* ignore */ }
    // A peer that never closes its side of the TCP connection must not keep
    // the socket (and the listener) alive: drop it shortly after the close frame.
    this._killTimer = setTimeout(() => { try { this.socket.destroy(); } catch { /* ignore */ } }, 400);
    if (this._killTimer.unref) this._killTimer.unref();
  }

  terminate() {
    this.open = false;
    try { this.socket.destroy(); } catch { /* ignore */ }
  }

  _finish() {
    if (this._closeEmitted) return;
    this._closeEmitted = true;
    this.open = false;
    if (this._killTimer) { clearTimeout(this._killTimer); this._killTimer = null; }
    this._emit('close', this._code, this._reason);
  }

  _onData(chunk) {
    if (this._closeEmitted) return;
    this.lastActivity = this.now();
    this._buf = this._buf.length ? Buffer.concat([this._buf, chunk]) : chunk;
    try {
      while (this.open && this._parseOne()) { /* keep parsing frames */ }
    } catch {
      this.terminate();
    }
  }

  // Parses one frame from the buffer. Returns true when a whole frame was
  // consumed (call again), false when more bytes are needed or the connection
  // was closed.
  _parseOne() {
    if (!this.open || this._closeSent) return false;
    const buf = this._buf;
    if (buf.length < 2) return false;
    const b0 = buf[0];
    const b1 = buf[1];
    const fin = (b0 & 0x80) !== 0;
    const opcode = b0 & 0x0f;
    const masked = (b1 & 0x80) !== 0;
    let len = b1 & 0x7f;
    let off = 2;
    if (len === 126) {
      if (buf.length < 4) return false;
      len = buf.readUInt16BE(2);
      off = 4;
    } else if (len === 127) {
      if (buf.length < 10) return false;
      const big = buf.readBigUInt64BE(2);
      if (big > BigInt(this.maxPayload)) { this.close(1009, 'Message too big'); return false; }
      len = Number(big);
      off = 10;
    }
    if (len > this.maxPayload) { this.close(1009, 'Message too big'); return false; }
    if (!masked) { this.close(1002, 'Client frames must be masked'); return false; }
    if (buf.length < off + 4 + len) return false;
    const mask = buf.subarray(off, off + 4);
    off += 4;
    const payload = Buffer.allocUnsafe(len);
    for (let i = 0; i < len; i++) payload[i] = buf[off + i] ^ mask[i & 3];
    this._buf = buf.subarray(off + len);

    const isControl = (opcode & 0x08) !== 0;
    if (isControl) {
      if (!fin || len > 125) { this.close(1002, 'Invalid control frame'); return false; }
      if (opcode === 0x8) { // close
        let code = 1000;
        let reason = '';
        if (payload.length >= 2) {
          code = payload.readUInt16BE(0);
          reason = payload.subarray(2).toString('utf8');
        }
        if (!this._closeSent) {
          this._closeSent = true;
          this._code = code;
          this._reason = reason;
          try { this.socket.write(encodeFrame(0x8, closePayload(code, reason))); } catch { /* ignore */ }
          try { this.socket.end(); } catch { /* ignore */ }
          this._killTimer = setTimeout(() => { try { this.socket.destroy(); } catch { /* ignore */ } }, 400);
          if (this._killTimer.unref) this._killTimer.unref();
        }
        this.open = false;
        return false;
      }
      if (opcode === 0x9) { // ping -> pong with the same payload
        try { this.socket.write(encodeFrame(0xA, payload)); } catch { /* ignore */ }
        return true;
      }
      if (opcode === 0xA) { // pong
        this._emit('pong');
        return true;
      }
      this.close(1002, 'Unknown control frame');
      return false;
    }

    if (opcode === 0x0) {
      if (!this._fragOpcode) { this.close(1002, 'Unexpected continuation frame'); return false; }
    } else if (opcode === 0x1 || opcode === 0x2) {
      if (this._fragOpcode) { this.close(1002, 'Unexpected data frame inside a fragmented message'); return false; }
      this._fragOpcode = opcode;
      this._fragments = [];
      this._fragLength = 0;
    } else {
      this.close(1002, 'Unsupported opcode');
      return false;
    }

    this._fragLength += payload.length;
    if (this._fragLength > this.maxPayload) { this.close(1009, 'Message too big'); return false; }
    this._fragments.push(payload);
    if (!fin) return true;

    const op = this._fragOpcode;
    const whole = this._fragments.length === 1 ? this._fragments[0] : Buffer.concat(this._fragments);
    this._fragOpcode = 0;
    this._fragments = [];
    this._fragLength = 0;
    this._emit('message', op === 0x1 ? whole.toString('utf8') : whole);
    return true;
  }
}

export function rejectUpgrade(socket, status, message = '') {
  const text = String(message || '');
  const head =
    `HTTP/1.1 ${status} ${STATUS_REASONS[status] || 'Error'}\r\n` +
    'Connection: close\r\n' +
    'Content-Type: text/plain; charset=utf-8\r\n' +
    'Cache-Control: no-store\r\n' +
    `Content-Length: ${Buffer.byteLength(text)}\r\n\r\n${text}`;
  try { socket.write(head); } catch { /* ignore */ }
  try { socket.end(); } catch { /* ignore */ }
  const t = setTimeout(() => { try { socket.destroy(); } catch { /* ignore */ } }, 300);
  if (t.unref) t.unref();
}

/**
 * Completes a WebSocket upgrade on an HTTP server's 'upgrade' event.
 * Returns a WsConnection, or null after answering with a 400 error.
 */
export function acceptUpgrade(req, socket, head, opts = {}) {
  const upgrade = String((req.headers && req.headers.upgrade) || '').toLowerCase();
  const key = req.headers && req.headers['sec-websocket-key'];
  const version = String((req.headers && req.headers['sec-websocket-version']) || '');
  if (upgrade !== 'websocket' || typeof key !== 'string' || !key.trim() || version !== '13') {
    rejectUpgrade(socket, 400, 'Bad WebSocket handshake');
    return null;
  }
  const accept = crypto.createHash('sha1').update(key.trim() + GUID).digest('base64');
  socket.write(
    'HTTP/1.1 101 Switching Protocols\r\n' +
    'Upgrade: websocket\r\n' +
    'Connection: Upgrade\r\n' +
    `Sec-WebSocket-Accept: ${accept}\r\n\r\n`,
  );
  const conn = new WsConnection(socket, opts);
  if (head && head.length) conn._onData(head);
  return conn;
}
