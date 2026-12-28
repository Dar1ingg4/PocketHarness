/*
 * Live events for the phone: Server-Sent Events (SSE) hub.
 *
 * GET  /api/events        — a long-lived text/event-stream. The phone keeps one
 *                           connection open instead of polling the transcript,
 *                           the queue and the composer status every few seconds.
 * POST /api/events/focus  — { streamId, projectId, sessionId }: which session
 *                           this connection is looking at right now ('' clears).
 *
 * Events sent to the client (all JSON in `data:`):
 *   hello           { protocol, streamId, version, serverTime, heartbeatMs }
 *   control.status  the same payload as GET /api/control/status, when it changes
 *   session.updated { projectId, sessionId, headEntryId, totalEntries, generatedAt }
 *                   — the session head / metadata changed; fetch the delta with
 *                     GET .../blocks?head=<old head>
 *   queue           { projectId, sessionId, queue } — the send queue of the
 *                   focused session changed
 *   sessions.changed { projectId, generatedAt } — the session list changed
 *   device.revoked  { reason } — this device was revoked; the stream ends
 *
 * Heartbeat: a comment line (": hb <ms>") every HEARTBEAT_MS keeps NAT /
 * Tailscale mappings alive and lets the client detect a dead connection.
 *
 * Data sources:
 *   - adapters that expose watch(onChange) (Bionic: fs.watch on the SQLite
 *     files) push changes to the hub as they happen;
 *   - a 1 s ticker checks the focused sessions (adapter.session / adapter.queue)
 *     and the global composer status (adapter.controlStatus), sharing one call
 *     across all streams and sending only what changed. It also covers adapters
 *     without a watcher (CLI, OpenAI-compatible).
 *
 * Zero dependencies, plain Node http: works through Tailscale as normal HTTP.
 */
import crypto from 'node:crypto';

export const EVENTS_PROTOCOL = 1;
export const HEARTBEAT_MS = 20000;
const TICK_MS = 1000;
const MAX_STREAMS_PER_DEVICE = 4;
const WATCH_DEBOUNCE_MS = 80;
const SESSIONS_CHANGED_DEBOUNCE_MS = 250;

export function createEventHub({ getAdapter, getAuth, version = '', log = () => {}, touch = null, onDeviceIdle = null }) {
  const streams = new Map(); // streamId -> stream record
  let closed = false;
  let tickTimeout = null; // one-shot tick (watch-driven / pulse)
  let tickInterval = null; // 1 s ticker while there are streams
  let heartbeatInterval = null;
  let stopWatch = null;
  let watchTimer = null;
  let watchHint = '';
  let sessionsTimer = null;
  let sessionsHint = '';
  let runControlBusy = false;
  let runFocusBusy = false;
  let lastControl = null;
  let lastControlJson = '';

  function write(stream, event, data) {
    if (stream.dead) return;
    try {
      stream.res.write(`event: ${event}\ndata: ${JSON.stringify(data)}\n\n`);
    } catch {
      // The socket is gone; the close handler cleans the stream up.
    }
  }

  function broadcast(event, data) {
    for (const s of streams.values()) write(s, event, data);
  }

  function hasStreamFor(deviceId) {
    if (!deviceId) return false;
    for (const s of streams.values()) if (s.deviceId === deviceId) return true;
    return false;
  }

  // Called when the last SSE stream of a device is gone: the device is no
  // longer connected, so it must stop keeping the "remote control" overlay on.
  function noteDeviceIdle(deviceId) {
    if (!deviceId || hasStreamFor(deviceId)) return;
    if (onDeviceIdle) {
      try { onDeviceIdle(deviceId); } catch {}
    }
  }

  function endStream(s) {
    if (s.dead) return;
    s.dead = true;
    streams.delete(s.id);
    try { s.res.end(); } catch {}
    if (streams.size === 0) stopLoops();
    noteDeviceIdle(s.deviceId);
  }

  // ---- Ticks ---------------------------------------------------------------

  async function runControlTick() {
    if (runControlBusy || streams.size === 0) return;
    const adapter = getAdapter();
    if (!adapter || typeof adapter.controlStatus !== 'function') return;
    runControlBusy = true;
    try {
      let st = null;
      try { st = await adapter.controlStatus(); } catch { st = null; }
      if (!st) return;
      lastControl = st;
      const json = JSON.stringify(st);
      if (json !== lastControlJson) {
        lastControlJson = json;
        broadcast('control.status', st);
      }
    } finally {
      runControlBusy = false;
    }
  }

  async function runFocusTick() {
    if (runFocusBusy || streams.size === 0) return;
    const adapter = getAdapter();
    if (!adapter) return;
    const focuses = new Map();
    for (const s of streams.values()) {
      if (s.focus) focuses.set(`${s.focus.pid}\n${s.focus.sid}`, s.focus);
    }
    if (focuses.size === 0) return;
    runFocusBusy = true;
    try {
      for (const f of focuses.values()) {
        let sess = null;
        try { sess = await adapter.session(f.pid, f.sid); } catch { sess = null; }
        let queue = null;
        if (adapter.capabilities.includes('queue') && typeof adapter.queue === 'function') {
          try { queue = await adapter.queue(f.pid, f.sid); } catch { queue = null; }
        }
        const sessJson = sess ? JSON.stringify(sess) : '';
        const queueJson = queue ? JSON.stringify(queue) : '';
        for (const s of streams.values()) {
          if (s.dead || !s.focus || s.focus.pid !== f.pid || s.focus.sid !== f.sid) continue;
          if (sess && sessJson !== s.lastSessionJson) {
            s.lastSessionJson = sessJson;
            write(s, 'session.updated', {
              projectId: f.pid,
              sessionId: f.sid,
              headEntryId: sess.headEntryId || null,
              totalEntries: sess.totalEntries == null ? null : sess.totalEntries,
              generatedAt: Date.now(),
            });
          }
          if (queue && queueJson !== s.lastQueueJson) {
            s.lastQueueJson = queueJson;
            write(s, 'queue', { projectId: f.pid, sessionId: f.sid, queue });
          }
        }
      }
    } finally {
      runFocusBusy = false;
    }
  }

  // Adapters without watch() (the CLI harnesses, the OpenAI-compatible API)
  // have no change feed: poll their session lists once a second and announce
  // sessions.changed when something moved, so the phone's chat list and the
  // "Agent finished" notification work for them too.
  let sessionsPollBusy = false;
  const lastSessionsPoll = new Map();

  async function runSessionsTick() {
    if (sessionsPollBusy || streams.size === 0) return;
    const adapter = getAdapter();
    if (!adapter || typeof adapter.watch === 'function') return;
    if (typeof adapter.projects !== 'function' || typeof adapter.sessions !== 'function') return;
    sessionsPollBusy = true;
    try {
      let projects = [];
      try {
        const r = await adapter.projects();
        projects = r && Array.isArray(r.projects) ? r.projects : [];
      } catch { projects = []; }
      for (const p of projects) {
        const pid = p && p.id;
        if (!pid) continue;
        let list = null;
        try { list = await adapter.sessions(pid, { includeTransient: false }); } catch { list = null; }
        const json = list ? JSON.stringify(list) : '';
        const prev = lastSessionsPoll.get(pid);
        lastSessionsPoll.set(pid, json);
        if (prev !== undefined && prev !== json) sessionsChanged(pid);
      }
    } finally {
      sessionsPollBusy = false;
    }
  }

  // Run a tick soon: after a watcher event, a control action or a new focus.
  function scheduleTick(delay = 0) {
    if (closed || tickTimeout) return;
    tickTimeout = setTimeout(() => {
      tickTimeout = null;
      if (streams.size === 0) return;
      runControlTick();
      runFocusTick();
    }, Math.max(0, delay));
    if (tickTimeout.unref) tickTimeout.unref();
  }

  function heartbeat() {
    const auth = getAuth();
    for (const s of [...streams.values()]) {
      if (s.dead) continue;
      if (auth && s.token) {
        const p = auth.authenticate(s.token);
        if (!p) {
          write(s, 'device.revoked', { reason: 'revoked' });
          endStream(s);
          continue;
        }
        if (touch) { try { touch(p); } catch {} }
      }
      try { s.res.write(`: hb ${Date.now()}\n\n`); } catch {}
    }
  }

  // ---- Change sources --------------------------------------------------------

  // Coalesces bursts of watcher events into one sessions.changed + one tick.
  function onAdapterChange(hint) {
    if (closed) return;
    const pid = hint && typeof hint.projectId === 'string' ? hint.projectId : '';
    if (watchTimer) { if (pid) watchHint = pid; return; }
    watchTimer = setTimeout(() => {
      watchTimer = null;
      const p = watchHint || pid;
      watchHint = '';
      sessionsChanged(p);
      scheduleTick(0);
    }, WATCH_DEBOUNCE_MS);
    if (watchTimer.unref) watchTimer.unref();
    if (pid && !watchHint) watchHint = pid;
  }

  function sessionsChanged(projectId = '') {
    if (closed) return;
    if (projectId) sessionsHint = projectId;
    if (sessionsTimer) return;
    sessionsTimer = setTimeout(() => {
      sessionsTimer = null;
      const pid = sessionsHint;
      sessionsHint = '';
      broadcast('sessions.changed', { projectId: pid || null, generatedAt: Date.now() });
    }, SESSIONS_CHANGED_DEBOUNCE_MS);
    if (sessionsTimer.unref) sessionsTimer.unref();
  }

  // ---- Loops -----------------------------------------------------------------

  function ensureLoops() {
    if (closed) return;
    if (!tickInterval) {
      tickInterval = setInterval(() => {
        if (streams.size === 0) return;
        runControlTick();
        runFocusTick();
        runSessionsTick();
      }, TICK_MS);
      if (tickInterval.unref) tickInterval.unref();
    }
    if (!heartbeatInterval) {
      heartbeatInterval = setInterval(heartbeat, HEARTBEAT_MS);
      if (heartbeatInterval.unref) heartbeatInterval.unref();
    }
    if (!stopWatch) {
      const adapter = getAdapter();
      if (adapter && typeof adapter.watch === 'function') {
        try { stopWatch = adapter.watch(onAdapterChange); } catch { stopWatch = null; }
      }
    }
  }

  function stopLoops() {
    if (tickInterval) { clearInterval(tickInterval); tickInterval = null; }
    if (heartbeatInterval) { clearInterval(heartbeatInterval); heartbeatInterval = null; }
    if (tickTimeout) { clearTimeout(tickTimeout); tickTimeout = null; }
    if (watchTimer) { clearTimeout(watchTimer); watchTimer = null; watchHint = ''; }
    if (sessionsTimer) { clearTimeout(sessionsTimer); sessionsTimer = null; sessionsHint = ''; }
    lastSessionsPoll.clear();
    if (stopWatch) {
      try { if (typeof stopWatch.close === 'function') stopWatch.close(); } catch {}
      stopWatch = null;
    }
  }

  // ---- Streams ---------------------------------------------------------------

  function handleStream(req, res, principal, token) {
    if (closed) {
      res.writeHead(503, { 'Content-Type': 'application/json; charset=utf-8' });
      res.end(JSON.stringify({ error: { code: 'events_unavailable', message: 'Live events are not available' } }));
      return;
    }
    res.writeHead(200, {
      'Content-Type': 'text/event-stream; charset=utf-8',
      'Cache-Control': 'no-cache, no-transform',
      'Connection': 'keep-alive',
      'X-Accel-Buffering': 'no',
      'X-Content-Type-Options': 'nosniff',
    });
    if (typeof res.flushHeaders === 'function') res.flushHeaders();
    try {
      req.socket.setNoDelay(true);
      req.socket.setTimeout(0);
      req.setTimeout(0);
      res.setTimeout(0);
    } catch {}

    const streamId = 's_' + crypto.randomBytes(8).toString('hex');
    const s = {
      id: streamId,
      deviceId: principal.id || '',
      deviceName: principal.name || '',
      token: token || '',
      res,
      focus: null,
      lastSessionJson: '',
      lastQueueJson: '',
      dead: false,
    };
    streams.set(streamId, s);

    // Cap concurrent streams per device: drop the oldest ones.
    const mine = [...streams.values()].filter((x) => x.deviceId === s.deviceId);
    if (mine.length > MAX_STREAMS_PER_DEVICE) {
      for (const old of mine.slice(0, mine.length - MAX_STREAMS_PER_DEVICE)) {
        if (old !== s) endStream(old);
      }
    }

    ensureLoops();
    write(s, 'hello', {
      protocol: EVENTS_PROTOCOL,
      streamId,
      version,
      serverTime: Date.now(),
      heartbeatMs: HEARTBEAT_MS,
    });
    if (lastControl) write(s, 'control.status', lastControl);

    const cleanup = () => {
      if (s.dead) return;
      s.dead = true;
      streams.delete(streamId);
      log(`[events] stream ${streamId} closed (${s.deviceName || s.deviceId}); streams: ${streams.size}`);
      if (streams.size === 0) stopLoops();
      noteDeviceIdle(s.deviceId);
    };
    req.on('close', cleanup);
    res.on('close', cleanup);
    res.on('error', cleanup);
    log(`[events] stream ${streamId} open (${s.deviceName || s.deviceId}); streams: ${streams.size}`);
    scheduleTick(0);
  }

  function sendJson(res, status, obj) {
    const body = Buffer.from(JSON.stringify(obj));
    res.writeHead(status, {
      'Content-Type': 'application/json; charset=utf-8',
      'Content-Length': body.length,
      'Cache-Control': 'no-store',
    });
    res.end(body);
  }

  // POST /api/events/focus — switch the session a stream is watching.
  function handleFocus(req, res, principal, body) {
    const streamId = body && typeof body.streamId === 'string' ? body.streamId : '';
    const s = streams.get(streamId);
    if (!s || s.dead || (s.deviceId && principal && principal.id && s.deviceId !== principal.id)) {
      sendJson(res, 404, { error: { code: 'stream_not_found', message: 'Unknown event stream (reconnect and try again)' } });
      return;
    }
    const pid = body && typeof body.projectId === 'string' ? body.projectId : '';
    const sid = body && typeof body.sessionId === 'string' ? body.sessionId : '';
    s.focus = pid && sid ? { pid, sid } : null;
    s.lastSessionJson = '';
    s.lastQueueJson = '';
    sendJson(res, 200, { ok: true, focused: !!s.focus });
    scheduleTick(0);
  }

  // Drop the streams of a revoked device right away (admin revoke, revoke-self,
  // Stop confirmed in the harness overlay).
  function revokeDevice(deviceId) {
    if (!deviceId) return;
    for (const s of [...streams.values()]) {
      if (s.deviceId !== deviceId) continue;
      write(s, 'device.revoked', { reason: 'revoked' });
      endStream(s);
    }
  }

  // The phone tapped "Disconnect" (keeps the device remembered): close its
  // streams quietly — no device.revoked event — so the app knows this was a
  // normal goodbye rather than a revocation. Returns how many streams ended.
  function disconnectDevice(deviceId) {
    if (!deviceId) return 0;
    let n = 0;
    for (const s of [...streams.values()]) {
      if (s.deviceId !== deviceId) continue;
      n++;
      endStream(s);
    }
    return n;
  }

  // Called after control actions: refresh the focused sessions + status now,
  // and for adapters without a watcher also announce a session-list change.
  function pulse() {
    if (closed) return;
    scheduleTick(40);
    const adapter = getAdapter();
    if (!adapter || typeof adapter.watch !== 'function') sessionsChanged('');
  }

  function stats() {
    const focused = [...streams.values()].filter((s) => s.focus).length;
    return { streams: streams.size, focused };
  }

  function close() {
    closed = true;
    stopLoops();
    for (const s of [...streams.values()]) {
      s.dead = true;
      try { s.res.end(); } catch {}
    }
    streams.clear();
  }

  return { handleStream, handleFocus, revokeDevice, disconnectDevice, pulse, sessionsChanged, stats, close };
}
