/*
 * Registry of phones acting as a host for the PC agent ("phone as host").
 *
 * A phone connects to the gateway with its approved device token and the
 * "host" scope, opens an outgoing WebSocket to /api/host/ws and announces
 * itself with a {type:'hello'} message. While it stays connected the gateway
 * can push commands to it:
 *
 *   gateway -> phone   { id, method, params }
 *   phone -> gateway   { id, ok: true, result } | { id, ok: false, error:{code,message} }
 *
 * Only one phone is the active host at a time: a new connection replaces the
 * previous one (the older socket is closed with code 4000). The local MCP
 * server (bridge/mcp.mjs) drives it through /api/admin/host/* on loopback.
 */

export const HOST_METHODS = Object.freeze([
  'status', 'screenshot', 'ui_dump',
  'tap', 'tap_text', 'long_press', 'swipe', 'type', 'key',
  'shell', 'open_app',
]);

export const HOST_COMMAND_TIMEOUT_MS = 20000;
export const HOST_MAX_TIMEOUT_MS = 120000;
export const HOST_HEARTBEAT_MS = 15000;
export const HOST_DEAD_MS = 50000;

const MAX_CAPS = 32;
const MAX_STR = 200;

function cleanStr(v, max = MAX_STR) {
  return typeof v === 'string' ? v.slice(0, max) : '';
}

function cleanHello(msg) {
  const out = { device: {}, capabilities: [], permissions: {} };
  const d = msg.device && typeof msg.device === 'object' ? msg.device : {};
  out.device = {
    model: cleanStr(d.model),
    android: cleanStr(d.android, 40),
    name: cleanStr(d.name),
  };
  if (Array.isArray(msg.capabilities)) {
    out.capabilities = msg.capabilities.filter((c) => typeof c === 'string' && c && c.length <= 40).slice(0, MAX_CAPS);
  }
  const p = msg.permissions && typeof msg.permissions === 'object' ? msg.permissions : {};
  out.permissions = {
    screen: p.screen === true,
    accessibility: p.accessibility === true,
    shell: p.shell !== false,
  };
  return out;
}

function hostError(code, message) {
  return { ok: false, error: { code, message } };
}

export function createHostRegistry({
  log = () => {},
  version = '',
  hostname = '',
  onActivity = null,
  onConnect = null,
  onDisconnect = null,
  heartbeatMs = HOST_HEARTBEAT_MS,
  deadMs = HOST_DEAD_MS,
  now = () => Date.now(),
} = {}) {
  let current = null; // { deviceId, name, platform, scopes, conn, hello, connectedAt, lastSeen, pending: Map }
  let seq = 1;
  let timer = null;

  function startTimer() {
    if (timer || !heartbeatMs) return;
    timer = setInterval(() => {
      if (!current) return;
      const t = now();
      if (t - current.lastSeen > deadMs) {
        log(`[host] "${current.name}" stopped answering — closing the host connection`);
        try { current.conn.terminate(); } catch { /* ignore */ }
        return;
      }
      try { current.conn.ping(); } catch { /* ignore */ }
    }, Math.max(1000, heartbeatMs));
    if (timer.unref) timer.unref();
  }

  function stopTimer() {
    if (!timer) return;
    clearInterval(timer);
    timer = null;
  }

  function settlePending(entry, code, message) {
    for (const [, p] of entry.pending) {
      clearTimeout(p.timer);
      p.resolve(hostError(code, message));
    }
    entry.pending.clear();
  }

  function dropEntry(entry, code, message, logLine) {
    let wasCurrent = false;
    if (current === entry) {
      current = null;
      wasCurrent = true;
    }
    settlePending(entry, code, message);
    if (wasCurrent && logLine) log(logLine);
    if (wasCurrent && typeof onDisconnect === 'function') {
      try { onDisconnect(entry); } catch { /* ignore */ }
    }
    if (!current) stopTimer();
  }

  function onMessage(entry, raw) {
    if (current !== entry) return;
    const t = now();
    entry.lastSeen = t;
    if (typeof onActivity === 'function') {
      try { onActivity(entry); } catch { /* ignore */ }
    }
    let msg;
    try { msg = JSON.parse(String(raw)); } catch { return; }
    if (!msg || typeof msg !== 'object') return;

    if (msg.type === 'hello') {
      entry.hello = cleanHello(msg);
      log(`[host] "${entry.name}" announced: ${entry.hello.capabilities.join(', ') || 'no capabilities'}` +
        ` (screen ${entry.hello.permissions.screen ? 'on' : 'off'}, accessibility ${entry.hello.permissions.accessibility ? 'on' : 'off'})`);
      return;
    }
    if (msg.type === 'ping') {
      try { entry.conn.sendJson({ type: 'pong', t: msg.t ?? null }); } catch { /* ignore */ }
      return;
    }
    if (msg.id === undefined || msg.id === null) return;
    const id = String(msg.id);
    const p = entry.pending.get(id);
    if (!p) return;
    entry.pending.delete(id);
    clearTimeout(p.timer);
    if (msg.ok === true) {
      p.resolve({ ok: true, result: msg.result === undefined ? null : msg.result });
    } else {
      const err = msg.error && typeof msg.error === 'object' ? msg.error : {};
      p.resolve(hostError(cleanStr(err.code, 60) || 'host_error', cleanStr(err.message, 400) || 'The phone reported an error'));
    }
  }

  function attach(conn, principal) {
    if (!conn || !principal || !principal.id) return null;
    if (current) {
      const old = current;
      current = null;
      try { old.conn.close(4000, 'Replaced by a newer host connection'); } catch { /* ignore */ }
      settlePending(old, 'host_disconnected', 'The phone was replaced by another host connection');
      if (typeof onDisconnect === 'function') {
        try { onDisconnect(old); } catch { /* ignore */ }
      }
    }
    const entry = {
      deviceId: principal.id,
      name: principal.name || principal.id,
      platform: principal.platform || '',
      scopes: Array.isArray(principal.scopes) ? [...principal.scopes] : [],
      conn,
      hello: null,
      connectedAt: now(),
      lastSeen: now(),
      pending: new Map(),
    };
    current = entry;
    conn.on('message', (raw) => onMessage(entry, raw));
    conn.on('pong', () => {
      if (current !== entry) return;
      entry.lastSeen = now();
      if (typeof onActivity === 'function') {
        try { onActivity(entry); } catch { /* ignore */ }
      }
    });
    conn.on('close', () => {
      dropEntry(entry, 'host_disconnected', 'The phone disconnected before answering', `[host] "${entry.name}" disconnected`);
    });
    startTimer();
    try {
      conn.sendJson({ type: 'welcome', gatewayVersion: version, hostname, serverTime: now(), protocol: 1 });
    } catch { /* ignore */ }
    log(`[host] "${entry.name}" connected as a host (${entry.platform || 'unknown platform'})`);
    if (typeof onConnect === 'function') {
      try { onConnect(entry); } catch { /* ignore */ }
    }
    return entry;
  }

  function command(method, params = {}, { timeoutMs } = {}) {
    if (!HOST_METHODS.includes(method)) {
      return Promise.resolve(hostError('bad_request', `Unknown host command: ${method || '(none)'}`));
    }
    if (!current || !current.conn || !current.conn.open) {
      return Promise.resolve(hostError('host_not_connected',
        'No phone is connected as a host. In PocketHarness on the phone choose "Use this phone from my PC" and keep the app open.'));
    }
    const entry = current;
    const rawTimeout = Number(timeoutMs);
    const timeout = Number.isFinite(rawTimeout) && rawTimeout > 0
      ? Math.min(HOST_MAX_TIMEOUT_MS, Math.max(1000, Math.round(rawTimeout)))
      : HOST_COMMAND_TIMEOUT_MS;
    const id = `h${seq++}`;
    return new Promise((resolve) => {
      const t = setTimeout(() => {
        if (!entry.pending.has(id)) return;
        entry.pending.delete(id);
        resolve(hostError('host_timeout', `The phone did not answer "${method}" within ${Math.round(timeout / 1000)} s`));
      }, timeout);
      entry.pending.set(id, { resolve, timer: t });
      const sent = entry.conn.sendJson({ id, method, params: params && typeof params === 'object' ? params : {} });
      if (!sent) {
        entry.pending.delete(id);
        clearTimeout(t);
        resolve(hostError('host_disconnected', 'The phone connection closed before the command could be sent'));
      }
    });
  }

  function status() {
    if (!current || !current.conn || !current.conn.open) {
      return { connected: false, device: null, info: null, permissions: null, capabilities: [], connectedAt: null, lastSeen: null, pending: 0 };
    }
    const h = current.hello;
    return {
      connected: true,
      device: {
        id: current.deviceId,
        name: current.name,
        platform: current.platform,
        scopes: current.scopes,
        model: h ? h.device.model : '',
        android: h ? h.device.android : '',
      },
      info: h ? h.device : null,
      permissions: h ? h.permissions : null,
      capabilities: h ? h.capabilities : [],
      connectedAt: current.connectedAt,
      lastSeen: current.lastSeen,
      pending: current.pending.size,
    };
  }

  // Closes the active host socket when it belongs to [deviceId] (or any host
  // when deviceId is omitted). Called on Stop / Revoke / self-disconnect.
  function disconnectDevice(deviceId = null) {
    if (!current) return 0;
    if (deviceId && current.deviceId !== deviceId) return 0;
    const entry = current;
    try { entry.conn.close(4001, 'Disconnected on the PC'); } catch { /* ignore */ }
    dropEntry(entry, 'host_disconnected', 'The PC disconnected the phone', `[host] "${entry.name}" disconnected by the PC`);
    return 1;
  }

  function close() {
    stopTimer();
    if (current) {
      const entry = current;
      try { entry.conn.close(1001, 'Gateway shutting down'); } catch { /* ignore */ }
      dropEntry(entry, 'host_disconnected', 'The gateway shut down', null);
    }
  }

  return { attach, command, status, disconnectDevice, close };
}
