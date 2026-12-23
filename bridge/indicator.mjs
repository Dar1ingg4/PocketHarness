/*
 * "Remote control active" overlay injected into the harness window (CDP, Bionic adapter).
 *
 * Shown in the top-left corner of Bionic whenever a remote device has used the
 * bridge during the last REMOTE_ACTIVE_MS. The PC user always sees that the
 * harness is being used remotely; the overlay can be collapsed into a small
 * square with an exclamation mark and a badge showing how many remote devices
 * are active right now, and expanded back by clicking it.
 *
 * Every active connection gets its own cell with its own ■ Stop button and its
 * own Revoke access button:
 *   Stop           — disconnect that device at once. A remembered device is put
 *                    on a short hold and the overlay asks "Revoke access?"
 *                    (see kick.mjs); a session device is revoked right away.
 *   Revoke access  — disconnect that device and remove it from the remembered
 *                    devices for good, without asking.
 * The "Revoke access?" question uses ✓ (confirm — remove the held device for
 * good) and ✕ (keep it remembered — the hold is released and the phone can
 * sign in silently again).
 *
 * The element lives in a shadow root (#pocketharness-indicator) so the
 * harness's own styles and React tree are not affected.
 */

export const REMOTE_ACTIVE_MS = 60 * 1000;
const DEFAULT_INTERVAL_MS = 2000;
const ERROR_LOG_INTERVAL_MS = 30 * 1000;

function payloadFor(devices) {
  return JSON.stringify(
    (Array.isArray(devices) ? devices : []).map((d) => ({
      id: String(d.id || ''),
      name: String(d.name || 'Remote device').slice(0, 40),
      scopes: Array.isArray(d.scopes) ? d.scopes : [],
      remembered: !!d.remembered,
    })),
  );
}

function askPayloadFor(ask) {
  if (!ask || !Array.isArray(ask.names) || ask.names.length === 0) return 'null';
  return JSON.stringify({ names: ask.names.map((n) => String(n || 'Remote device').slice(0, 40)) });
}

export function indicatorExpression(devices, ask = null) {
  const payload = payloadFor(devices);
  const askPayload = askPayloadFor(ask);
  return `(function(devices, ask){
  var ID = 'pocketharness-indicator';
  var st = window.__pocketHarnessIndicator;
  if (!st) { st = window.__pocketHarnessIndicator = { collapsed: false, key: '', pending: {}, stopIds: [], revokeIds: [], answer: null, devices: [], ask: null, text: '' }; }
  if (!st.pending) st.pending = {};
  if (!st.stopIds) st.stopIds = [];
  if (!st.revokeIds) st.revokeIds = [];
  var stopIds = st.stopIds.length ? st.stopIds : [];
  st.stopIds = [];
  var revokeIds = st.revokeIds.length ? st.revokeIds : [];
  st.revokeIds = [];
  var answer = null;
  if (st.answer) { answer = st.answer; st.answer = null; }
  st.devices = devices;
  st.ask = answer ? null : ask;
  if (ask && !answer) { st.collapsed = false; }
  var host = document.getElementById(ID);
  if (!devices.length && !st.ask) {
    if (host) host.remove();
    st.key = '';
    st.collapsed = false;
    st.pending = {};
    st.text = '';
    return { present: false, collapsed: false, text: '', stop: stopIds, revoke: revokeIds, answer: answer };
  }
  if (!host || !host.isConnected) {
    host = document.createElement('div');
    host.id = ID;
    host.setAttribute('data-pocketharness-indicator', '1');
    host.style.cssText = 'all: initial; position: fixed; top: 10px; left: 10px; z-index: 2147483647; display: block;';
    (document.body || document.documentElement).appendChild(host);
    st.key = '';
  }
  var root = host.shadowRoot || host.attachShadow({ mode: 'open' });
  var css = [
    ':host { all: initial; }',
    '* { box-sizing: border-box; }',
    '.panel { display: flex; flex-direction: column; gap: 5px; padding: 6px; background: #1B2024; color: #E7EBEE; border: 1px solid rgba(245,165,36,0.75); border-radius: 10px; box-shadow: 0 4px 16px rgba(0,0,0,0.45); font: 500 12px/1.25 system-ui, -apple-system, "Segoe UI", sans-serif; }',
    '.head { display: flex; align-items: center; gap: 7px; padding: 1px 2px 1px 4px; }',
    '.ht { flex: 1; font-weight: 600; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; max-width: 230px; }',
    '.cell { display: flex; align-items: center; gap: 6px; padding: 5px 6px; background: rgba(255,255,255,0.04); border: 1px solid rgba(255,255,255,0.08); border-radius: 8px; }',
    '.dot { width: 8px; height: 8px; border-radius: 50%; background: #F5A524; box-shadow: 0 0 0 3px rgba(245,165,36,0.25); flex: none; animation: rpulse 1.6s ease-in-out infinite; }',
    '@keyframes rpulse { 0%, 100% { opacity: 1; } 50% { opacity: 0.45; } }',
    '.txt { display: flex; flex-direction: column; gap: 1px; min-width: 0; flex: 1; }',
    '.t { font-weight: 600; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; max-width: 190px; }',
    '.s { color: #98A3AB; font-weight: 500; font-size: 11px; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; max-width: 190px; }',
    'button { all: unset; cursor: pointer; }',
    '.stop { width: 22px; height: 22px; border-radius: 6px; display: flex; align-items: center; justify-content: center; color: #FF9EA0; font-size: 11px; line-height: 1; background: rgba(229,72,77,0.16); border: 1px solid rgba(229,72,77,0.5); flex: none; }',
    '.stop:hover { background: rgba(229,72,77,0.32); color: #FFFFFF; }',
    '.rev { height: 22px; padding: 0 7px; border-radius: 6px; display: flex; align-items: center; justify-content: center; color: #FF9EA0; font: 600 10.5px/1 system-ui, -apple-system, "Segoe UI", sans-serif; white-space: nowrap; background: rgba(229,72,77,0.10); border: 1px solid rgba(229,72,77,0.42); flex: none; }',
    '.rev:hover { background: rgba(229,72,77,0.30); color: #FFFFFF; }',
    '#mini { width: 22px; height: 22px; border-radius: 6px; display: flex; align-items: center; justify-content: center; color: #98A3AB; font-size: 16px; line-height: 1; background: rgba(255,255,255,0.06); flex: none; }',
    '#mini:hover { color: #E7EBEE; background: rgba(255,255,255,0.14); }',
    '#ok { width: 22px; height: 22px; border-radius: 6px; display: flex; align-items: center; justify-content: center; color: #9BE7A8; font-size: 12px; line-height: 1; background: rgba(60,190,100,0.18); border: 1px solid rgba(60,190,100,0.55); flex: none; }',
    '#ok:hover { background: rgba(60,190,100,0.34); color: #FFFFFF; }',
    '#no { width: 22px; height: 22px; border-radius: 6px; display: flex; align-items: center; justify-content: center; color: #98A3AB; font-size: 12px; line-height: 1; background: rgba(255,255,255,0.06); border: 1px solid rgba(255,255,255,0.12); flex: none; }',
    '#no:hover { color: #E7EBEE; background: rgba(255,255,255,0.14); }',
    '#sq { position: relative; width: 30px; height: 30px; border-radius: 8px; background: #1B2024; color: #F5A524; border: 1px solid rgba(245,165,36,0.75); box-shadow: 0 4px 16px rgba(0,0,0,0.45); display: flex; align-items: center; justify-content: center; font: 800 16px/1 system-ui, -apple-system, "Segoe UI", sans-serif; }',
    '#sq:hover { background: #252C31; }',
    '.ask { display: flex; align-items: center; gap: 6px; padding: 4px 4px 4px 6px; background: rgba(245,165,36,0.08); border: 1px solid rgba(245,165,36,0.35); border-radius: 8px; }',
    '.badge { position: absolute; right: -6px; bottom: -6px; min-width: 15px; height: 15px; padding: 0 3px; border-radius: 8px; background: #F5A524; color: #1B2024; font: 800 10px/15px system-ui, -apple-system, "Segoe UI", sans-serif; text-align: center; box-shadow: 0 0 0 2px #1B2024; }'
  ].join(' ');
  function esc(s) {
    return String(s).replace(/[&<>"']/g, function (c) {
      return ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c];
    });
  }
  function subFor(d) {
    var sc = d.scopes || [];
    if (!sc.length) return '';
    var onlyView = sc.every(function (s) { return s === 'view'; });
    return onlyView ? 'view only' : sc.join(' · ');
  }
  function render() {
    var ds = st.devices || [];
    if (!ds.length && !st.ask) {
      if (host && host.isConnected) host.remove();
      st.key = '';
      st.collapsed = false;
      st.pending = {};
      st.text = '';
      return;
    }
    Object.keys(st.pending).forEach(function (id) {
      if (!ds.some(function (d) { return String(d.id == null ? '' : d.id) === String(id); })) delete st.pending[id];
    });
    var allView = ds.length > 0 && ds.every(function (d) {
      var sc = d.scopes || [];
      return sc.length > 0 && sc.every(function (s) { return s === 'view'; });
    });
    var title = allView ? 'Remote view' : 'Remote control';
    var nameList = ds.map(function (d) { return d.name || 'Remote device'; }).join(', ');
    var askNames = st.ask ? (st.ask.names || []).join(', ') : '';
    var askHtml = '';
    if (st.ask) {
      askHtml = '<div class="ask" aria-label="Revoke access?">' +
        '<span class="dot"></span>' +
        '<div class="txt"><div class="t">Revoke access?</div><div class="s">' + esc(askNames) + ' — disconnected</div></div>' +
        '<button id="ok" type="button" title="Yes — revoke access: remove this device from the remembered devices" aria-label="Yes: revoke access">✓</button>' +
        '<button id="no" type="button" title="No — keep this device remembered (it can connect again without a password)" aria-label="No: keep the device remembered">✕</button>' +
        '</div>';
    }
    if (st.collapsed && !st.ask) {
      root.innerHTML = '<style>' + css + '</style>' +
        '<button id="sq" type="button" title="' + esc(title + ' — ' + ds.length + ' active — click to expand') + '" aria-label="' + esc(title + ': ' + ds.length + ' active — click to expand') + '">!' +
          '<span class="badge" aria-label="' + ds.length + ' active">' + ds.length + '</span>' +
        '</button>';
      var sq = root.getElementById('sq');
      sq.addEventListener('click', function () { st.collapsed = false; render(); });
      st.text = title + ' · ' + ds.length + ' — ' + nameList;
      return;
    }
    var cells = '';
    ds.forEach(function (d) {
      var id = String(d.id == null ? '' : d.id);
      var pend = st.pending[id] || '';
      var sub = pend === 'revoke' ? 'Revoking access…' : (pend === 'stop' ? 'Disconnecting…' : subFor(d));
      var name = esc(d.name || 'Remote device');
      cells += '<div class="cell" data-device="' + esc(id) + '">' +
        '<div class="txt"><div class="t">' + name + '</div><div class="s">' + esc(sub) + '</div></div>' +
        (pend ? '' :
          '<button class="stop" id="stop-' + esc(id) + '" type="button" title="Stop — disconnect ' + name + ' now" aria-label="Stop: disconnect ' + name + ' now">■</button>' +
          '<button class="rev" id="revoke-' + esc(id) + '" type="button" title="Revoke access — disconnect ' + name + ' and remove it from the remembered devices" aria-label="Revoke access: remove ' + name + ' from the remembered devices">Revoke</button>') +
        '</div>';
    });
    root.innerHTML = '<style>' + css + '</style>' +
      '<div class="panel" role="' + (st.ask ? 'alertdialog' : 'status') + '" aria-live="' + (st.ask ? 'assertive' : 'polite') + '">' +
        '<div class="head">' +
          '<span class="dot"></span>' +
          '<div class="ht">' + esc(title + (ds.length ? ' · ' + ds.length : '')) + '</div>' +
          '<button id="mini" type="button" title="Collapse to a small square with the active device count">–</button>' +
        '</div>' +
        askHtml +
        cells +
      '</div>';
    var mini = root.getElementById('mini');
    mini.addEventListener('click', function () { st.collapsed = true; render(); });
    if (st.ask) {
      var okBtn = root.getElementById('ok');
      if (okBtn) okBtn.addEventListener('click', function () { st.answer = 'revoke'; st.ask = null; render(); });
      var noBtn = root.getElementById('no');
      if (noBtn) noBtn.addEventListener('click', function () { st.answer = 'keep'; st.ask = null; render(); });
    }
    ds.forEach(function (d) {
      var id = String(d.id == null ? '' : d.id);
      if (st.pending[id]) return;
      var sb = root.getElementById('stop-' + id);
      if (sb) sb.addEventListener('click', function () { st.pending[id] = 'stop'; if (st.stopIds.indexOf(id) < 0) st.stopIds.push(id); render(); });
      var rb = root.getElementById('revoke-' + id);
      if (rb) rb.addEventListener('click', function () { st.pending[id] = 'revoke'; if (st.revokeIds.indexOf(id) < 0) st.revokeIds.push(id); render(); });
    });
    st.text = st.ask ? ('Revoke access? — ' + askNames) : (title + ' · ' + ds.length + ' — ' + nameList);
  }
  var key = JSON.stringify([devices, st.ask, st.collapsed, st.pending]);
  if (key !== st.key) { st.key = key; render(); }
  return { present: true, collapsed: !!st.collapsed, text: st.text || '', stop: stopIds, revoke: revokeIds, answer: answer };
})(${payload}, ${askPayload})`;
}

export function createRemoteIndicator({
  cdp,
  getActiveDevices,
  getAsk = null,
  onStop = null,
  onRevoke = null,
  onAnswer = null,
  log = () => {},
  intervalMs = DEFAULT_INTERVAL_MS,
}) {
  let timer = null;
  let running = false;
  let lastErrorAt = 0;
  let last = null; // last successful evaluate result + time

  async function paint() {
    const devices = getActiveDevices();
    const ask = getAsk ? getAsk() : null;
    const res = await cdp.evaluate(indicatorExpression(devices, ask), { timeoutMs: 4000 });
    last = { ...(res || {}), devices: devices.length, at: Date.now() };
    return res || {};
  }

  async function tick() {
    if (running) return;
    running = true;
    try {
      const res = await paint();
      let acted = false;
      const stopIds = Array.isArray(res.stop) ? res.stop : [];
      if (stopIds.length && onStop) {
        let stopped = null;
        try {
          stopped = await onStop(stopIds);
        } catch (e) {
          log(`[indicator] stop failed: ${e.message || e}`);
        }
        last = { ...last, stopped };
        acted = true;
      }
      const revokeIds = Array.isArray(res.revoke) ? res.revoke : [];
      if (revokeIds.length && onRevoke) {
        let revoked = null;
        try {
          revoked = await onRevoke(revokeIds);
        } catch (e) {
          log(`[indicator] revoke failed: ${e.message || e}`);
        }
        last = { ...last, revoked };
        acted = true;
      }
      if (res.answer && onAnswer) {
        try {
          await onAnswer(res.answer);
        } catch (e) {
          log(`[indicator] answer failed: ${e.message || e}`);
        }
        acted = true;
      }
      // Show the result right away: the "Revoke access?" prompt (remembered
      // device), the remaining cells, or nothing when no device is active.
      if (acted) await paint();
    } catch (e) {
      last = { present: false, error: e.message || String(e), at: Date.now() };
      if (Date.now() - lastErrorAt > ERROR_LOG_INTERVAL_MS) {
        lastErrorAt = Date.now();
        log(`[indicator] overlay not updated: ${e.message || e}`);
      }
    } finally {
      running = false;
    }
  }

  return {
    start() {
      if (timer) return;
      tick();
      timer = setInterval(tick, intervalMs);
      if (timer.unref) timer.unref();
    },
    stop() {
      if (timer) clearInterval(timer);
      timer = null;
    },
    tick,
    lastState() {
      return last;
    },
  };
}
