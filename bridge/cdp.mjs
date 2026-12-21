/*
 * Minimal Chrome DevTools Protocol client for LM Studio Bionic (Electron).
 *
 * Bionic must be started with --remote-debugging-port=9222 (see
 * scripts/start-bionic-debug.cmd). Chromium binds that port to loopback only.
 *
 * Uses the global WebSocket / fetch of Node 22+ — no dependencies.
 */

const DEFAULT_HOST = '127.0.0.1';
const DEFAULT_PORT = 9222;
const REQUEST_TIMEOUT_MS = 15000;
const CONNECT_TIMEOUT_MS = 6000;

export class CdpClient {
  constructor({ host = DEFAULT_HOST, port = DEFAULT_PORT } = {}) {
    this.host = host;
    this.port = Number(port) || DEFAULT_PORT;
    this.ws = null;
    this.connecting = null;
    this.nextId = 1;
    this.pending = new Map();
    this.target = null;
    this.lastError = null;
  }

  get baseUrl() {
    return `http://${this.host}:${this.port}`;
  }

  /** GET /json — list of debuggable targets. Throws if the port is closed. */
  async listTargets() {
    const res = await fetch(`${this.baseUrl}/json`, { signal: AbortSignal.timeout(2500) });
    if (!res.ok) throw new Error(`CDP HTTP ${res.status}`);
    const list = await res.json();
    return Array.isArray(list) ? list : [];
  }

  static pickPage(targets) {
    const pages = targets.filter((t) => t && t.type === 'page' && t.webSocketDebuggerUrl);
    if (pages.length === 0) return null;
    const byName = pages.find((t) => /main[_ ]?window|bionic/i.test(`${t.title || ''} ${t.url || ''}`));
    return byName || pages[0];
  }

  /** Cheap probe used by /api/control/status. */
  async status() {
    try {
      const targets = await this.listTargets();
      const target = CdpClient.pickPage(targets);
      this.lastError = null;
      return {
        available: true,
        connected: !!(this.ws && this.ws.readyState === 1),
        target: target ? { id: target.id, title: target.title || '', url: target.url || '' } : null,
        pages: targets.filter((t) => t && t.type === 'page').length,
      };
    } catch (e) {
      this.lastError = e.message || String(e);
      return {
        available: false,
        connected: false,
        target: null,
        pages: 0,
        error: 'Bionic is not running with --remote-debugging-port (see scripts/start-bionic-debug.cmd)',
      };
    }
  }

  async ensureConnected() {
    if (this.ws && this.ws.readyState === 1) return;
    if (this.connecting) return this.connecting;
    this.connecting = this._connect().finally(() => {
      this.connecting = null;
    });
    return this.connecting;
  }

  async _connect() {
    this._dropSocket(new Error('reconnecting'));

    const targets = await this.listTargets();
    const target = CdpClient.pickPage(targets);
    if (!target) throw new Error('No page target found on the Bionic debugging port');

    const ws = new WebSocket(target.webSocketDebuggerUrl);
    await new Promise((resolve, reject) => {
      const timer = setTimeout(() => {
        try { ws.close(); } catch {}
        reject(new Error('CDP WebSocket connect timeout'));
      }, CONNECT_TIMEOUT_MS);
      ws.addEventListener('open', () => {
        clearTimeout(timer);
        resolve();
      }, { once: true });
      ws.addEventListener('error', (ev) => {
        clearTimeout(timer);
        reject(new Error(`CDP WebSocket error: ${ev && ev.message ? ev.message : 'connect failed'}`));
      }, { once: true });
    });

    ws.addEventListener('message', (ev) => this._onMessage(ev));
    ws.addEventListener('close', () => {
      if (this.ws === ws) {
        this.ws = null;
      }
      this._rejectPending(new Error('CDP connection closed'));
    });
    ws.addEventListener('error', () => {});

    this.ws = ws;
    this.target = { id: target.id, title: target.title || '', url: target.url || '' };
    this.lastError = null;
    try {
      await this.send('Runtime.enable', {}, 4000);
    } catch {
      // Non-fatal: evaluate still works without the Runtime domain events.
    }
  }

  _dropSocket(reason) {
    const ws = this.ws;
    this.ws = null;
    if (ws) {
      try { ws.close(); } catch {}
    }
    if (reason) this._rejectPending(reason);
  }

  _rejectPending(err) {
    for (const [id, p] of this.pending) {
      clearTimeout(p.timer);
      p.reject(err);
      this.pending.delete(id);
    }
  }

  _onMessage(ev) {
    let msg;
    try {
      msg = JSON.parse(typeof ev.data === 'string' ? ev.data : Buffer.from(ev.data).toString('utf8'));
    } catch {
      return;
    }
    if (msg.id != null && this.pending.has(msg.id)) {
      const p = this.pending.get(msg.id);
      this.pending.delete(msg.id);
      clearTimeout(p.timer);
      if (msg.error) p.reject(new Error(`CDP ${msg.error.message || 'error'}${msg.error.code != null ? ` (${msg.error.code})` : ''}`));
      else p.resolve(msg.result || {});
    }
    // Events (Runtime.executionContextCreated, etc.) are ignored.
  }

  async send(method, params = {}, timeoutMs = REQUEST_TIMEOUT_MS) {
    if (!this.ws || this.ws.readyState !== 1) {
      await this.ensureConnected();
    }
    return new Promise((resolve, reject) => {
      const id = this.nextId++;
      const timer = setTimeout(() => {
        this.pending.delete(id);
        reject(new Error(`CDP timeout: ${method}`));
      }, timeoutMs);
      this.pending.set(id, { resolve, reject, timer });
      try {
        this.ws.send(JSON.stringify({ id, method, params }));
      } catch (e) {
        clearTimeout(timer);
        this.pending.delete(id);
        reject(e);
      }
    });
  }

  /**
   * Runs JS in the Bionic renderer page and returns the (JSON-serializable) value.
   * Throws when the expression throws.
   */
  async evaluate(expression, { awaitPromise = true, returnByValue = true, timeoutMs = REQUEST_TIMEOUT_MS } = {}) {
    const r = await this.send(
      'Runtime.evaluate',
      {
        expression,
        awaitPromise,
        returnByValue,
        userGesture: true,
        timeout: timeoutMs,
      },
      timeoutMs + 2000,
    );
    if (r.exceptionDetails) {
      const ex = r.exceptionDetails;
      const desc = (ex.exception && ex.exception.description) || ex.text || 'evaluate failed';
      throw new Error(String(desc).split('\n')[0]);
    }
    return r.result ? r.result.value : undefined;
  }

  close() {
    this._dropSocket(new Error('closed'));
  }
}
