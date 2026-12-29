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
// Bionic's CDP browser endpoint can answer a moment before its first window
// finishes loading (or while every window is closed), so /json may list no
// page target yet. Wait this long for one before giving up.
const PAGE_WAIT_MS = 4000;
const PAGE_POLL_MS = 250;
const NO_PAGE_ERROR = 'No page target found on the Bionic debugging port (Bionic has no open window, or another program holds the port)';

const PAGE_CONTEXT_EXPR = `(() => {
  try {
    const w = window.appWindow;
    if (!w) return null;
    const ctx = w.windowContext || {};
    return { type: String(ctx.type || ''), projectIdentifier: String(w.projectIdentifier || '') };
  } catch { return null; }
})()`;

/**
 * Picks which Bionic window to drive when several are open: creating a project
 * opens it in its own window, while the session sidebar with every project and
 * chat lives in the workspace window. `probes` maps a page id to its
 * `window.appWindow.windowContext` ({type: 'workspace' | 'singleProject' | ...}).
 * The previously used workspace window stays selected while it is open.
 */
export function chooseWorkspacePage(pages, probes, previousWorkspaceId) {
  if (!Array.isArray(pages) || pages.length === 0) return null;
  if (pages.length === 1) return pages[0];
  const at = (p) => (probes && typeof probes.get === 'function' ? probes.get(p.id) : (probes || {})[p.id]) || null;
  const workspace = pages.find((p) => {
    const info = at(p);
    return info && info.type === 'workspace';
  });
  if (workspace) return workspace;
  if (previousWorkspaceId) {
    const prev = pages.find((p) => p.id === previousWorkspaceId);
    if (prev) return prev;
  }
  // A page that could not be probed is not trusted over a known single-project
  // window: if every probe failed we still fall back to the first page below.
  const loose = pages.find((p) => {
    const info = at(p);
    return info && info.type !== 'singleProject' && info.type !== 'newProjectWindow' && info.type !== 'dedicatedProjectWindow';
  });
  return loose || pages[0];
}

export class CdpClient {
  constructor({ host = DEFAULT_HOST, port = DEFAULT_PORT, pageWaitMs = PAGE_WAIT_MS, pagePollMs = PAGE_POLL_MS } = {}) {
    this.host = host;
    this.port = Number(port) || DEFAULT_PORT;
    this.pageWaitMs = Math.max(0, Number(pageWaitMs) || 0);
    this.pagePollMs = Math.max(10, Number(pagePollMs) || PAGE_POLL_MS);
    this.ws = null;
    this.connecting = null;
    this.nextId = 1;
    this.pending = new Map();
    this.target = null;
    this.lastError = null;
    this._workspace = false;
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

  /** Page targets that can be driven (a CDP page with a WebSocket URL). */
  static pageTargets(targets) {
    return (Array.isArray(targets) ? targets : []).filter((t) => t && t.type === 'page' && t.webSocketDebuggerUrl);
  }

  /**
   * Returns the page targets, polling /json for up to pageWaitMs while there
   * are none (Bionic starting up, or its window not open yet).
   */
  async _waitForPages() {
    const deadline = Date.now() + this.pageWaitMs;
    for (;;) {
      const pages = CdpClient.pageTargets(await this.listTargets());
      if (pages.length > 0 || Date.now() >= deadline) return pages;
      await new Promise((r) => setTimeout(r, this.pagePollMs));
    }
  }

  static pickPage(targets) {
    const pages = CdpClient.pageTargets(targets);
    if (pages.length === 0) return null;
    const byName = pages.find((t) => /main[_ ]?window|bionic/i.test(`${t.title || ''} ${t.url || ''}`));
    return byName || pages[0];
  }

  /** Asks a page (without keeping the connection) what kind of Bionic window it is. */
  async _probePage(target) {
    if (!target || !target.webSocketDebuggerUrl) return null;
    return new Promise((resolve) => {
      let done = false;
      let ws;
      const finish = (v) => {
        if (done) return;
        done = true;
        clearTimeout(timer);
        try { if (ws) ws.close(); } catch {}
        resolve(v);
      };
      const timer = setTimeout(() => finish(null), 1800);
      try {
        ws = new WebSocket(target.webSocketDebuggerUrl);
      } catch {
        finish(null);
        return;
      }
      ws.addEventListener('open', () => {
        try {
          ws.send(JSON.stringify({ id: 1, method: 'Runtime.evaluate', params: { expression: PAGE_CONTEXT_EXPR, returnByValue: true, timeout: 1200 } }));
        } catch { finish(null); }
      });
      ws.addEventListener('message', (ev) => {
        try {
          const msg = JSON.parse(typeof ev.data === 'string' ? ev.data : Buffer.from(ev.data).toString('utf8'));
          if (msg.id !== 1) return;
          const v = msg.result && msg.result.result && msg.result.result.value;
          finish(v && typeof v === 'object' ? v : null);
        } catch { finish(null); }
      });
      ws.addEventListener('error', () => finish(null));
      ws.addEventListener('close', () => finish(null));
    });
  }

  /** Cheap probe used by /api/control/status. */
  async status() {
    try {
      const targets = await this.listTargets();
      const connected = !!(this.ws && this.ws.readyState === 1 && this.target);
      const target = connected ? this.target : CdpClient.pickPage(targets);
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

    const pages = await this._waitForPages();
    if (pages.length === 0) throw new Error(NO_PAGE_ERROR);
    let target = null;
    if (pages.length === 1) {
      target = pages[0];
    } else {
      const probes = new Map();
      const prevWorkspaceId = this._workspace && this.target && pages.some((p) => p.id === this.target.id) ? this.target.id : null;
      if (!prevWorkspaceId) {
        for (const p of pages) probes.set(p.id, await this._probePage(p));
      }
      target = chooseWorkspacePage(pages, probes, prevWorkspaceId);
      if (probes.has(target.id)) this._workspace = !!(probes.get(target.id) && probes.get(target.id).type === 'workspace');
    }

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
