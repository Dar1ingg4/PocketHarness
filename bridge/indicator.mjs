/*
 * "Remote control active" overlay injected into the harness window (CDP, Bionic adapter).
 *
 * Shown in the top-left corner of Bionic whenever a remote device has used the
 * bridge during the last REMOTE_ACTIVE_MS. The PC user always sees that the
 * harness is being used remotely; the overlay can be collapsed into a small
 * square with an exclamation mark and expanded back by clicking it.
 *
 * Stop (■) disconnects the remote device immediately. If the device is a
 * remembered one, the overlay then asks "Revoke access?" with ✓ (confirm —
 * remove the device from the remembered devices for good) and ✕ (keep it
 * remembered — the hold is released and the phone can sign in silently again).
 * A session device (not remembered) is disconnected and revoked right away,
 * so no question is shown for it. The bridge side lives in kick.mjs.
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
  if (!st) { st = window.__pocketHarnessIndicator = { collapsed: false, key: '', stopping: false, stopRequested: false, answer: null, devices: [], ask: null, text: '' }; }
  var stopRequested = false;
  if (st.stopRequested) { st.stopRequested = false; stopRequested = true; }
  var answer = null;
  if (st.answer) { answer = st.answer; st.answer = null; }
  st.devices = devices;
  st.ask = answer ? null : ask;
  if (ask && !answer) { st.stopping = false; st.collapsed = false; }
  var host = document.getElementById(ID);
  if (!devices.length && !st.ask) {
    if (host) host.remove();
    st.key = '';
    st.collapsed = false;
    st.stopping = false;
    st.text = '';
    return { present: false, collapsed: false, stopping: false, text: '', stop: stopRequested, answer: answer };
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
    '.pill { display: flex; align-items: center; gap: 8px; padding: 6px 6px 6px 10px; background: #1B2024; color: #E7EBEE; border: 1px solid rgba(245,165,36,0.75); border-radius: 10px; box-shadow: 0 4px 16px rgba(0,0,0,0.45); font: 500 12px/1.25 system-ui, -apple-system, "Segoe UI", sans-serif; }',
    '.dot { width: 8px; height: 8px; border-radius: 50%; background: #F5A524; box-shadow: 0 0 0 3px rgba(245,165,36,0.25); flex: none; animation: rpulse 1.6s ease-in-out infinite; }',
    '@keyframes rpulse { 0%, 100% { opacity: 1; } 50% { opacity: 0.45; } }',
    '.txt { display: flex; flex-direction: column; gap: 1px; max-width: 230px; }',
    '.t { font-weight: 600; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }',
    '.s { color: #98A3AB; font-weight: 500; font-size: 11px; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }',
    'button { all: unset; cursor: pointer; }',
    '#stop { width: 22px; height: 22px; border-radius: 6px; display: flex; align-items: center; justify-content: center; color: #FF9EA0; font-size: 11px; line-height: 1; background: rgba(229,72,77,0.16); border: 1px solid rgba(229,72,77,0.5); flex: none; }',
    '#stop:hover { background: rgba(229,72,77,0.32); color: #FFFFFF; }',
    '#mini { width: 22px; height: 22px; border-radius: 6px; display: flex; align-items: center; justify-content: center; color: #98A3AB; font-size: 16px; line-height: 1; background: rgba(255,255,255,0.06); flex: none; }',
    '#mini:hover { color: #E7EBEE; background: rgba(255,255,255,0.14); }',
    '#ok { width: 22px; height: 22px; border-radius: 6px; display: flex; align-items: center; justify-content: center; color: #9BE7A8; font-size: 12px; line-height: 1; background: rgba(60,190,100,0.18); border: 1px solid rgba(60,190,100,0.55); flex: none; }',
    '#ok:hover { background: rgba(60,190,100,0.34); color: #FFFFFF; }',
    '#no { width: 22px; height: 22px; border-radius: 6px; display: flex; align-items: center; justify-content: center; color: #98A3AB; font-size: 12px; line-height: 1; background: rgba(255,255,255,0.06); border: 1px solid rgba(255,255,255,0.12); flex: none; }',
    '#no:hover { color: #E7EBEE; background: rgba(255,255,255,0.14); }',
    '#sq { width: 30px; height: 30px; border-radius: 8px; background: #1B2024; color: #F5A524; border: 1px solid rgba(245,165,36,0.75); box-shadow: 0 4px 16px rgba(0,0,0,0.45); display: flex; align-items: center; justify-content: center; font: 800 16px/1 system-ui, -apple-system, "Segoe UI", sans-serif; }',
    '#sq:hover { background: #252C31; }'
  ].join(' ');
  function esc(s) {
    return String(s).replace(/[&<>"']/g, function (c) {
      return ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c];
    });
  }
  function names() {
    return (st.devices || []).map(function (d) { return d.name; }).join(', ');
  }
  function render() {
    var ds = st.devices || [];
    if (!ds.length && !st.ask && !st.stopping) {
      if (host && host.isConnected) host.remove();
      st.key = '';
      st.collapsed = false;
      st.text = '';
      return;
    }
    var nameList = names();
    var scopes = [];
    ds.forEach(function (d) { (d.scopes || []).forEach(function (s) { if (scopes.indexOf(s) < 0) scopes.push(s); }); });
    var onlyView = scopes.length > 0 && scopes.every(function (s) { return s === 'view'; });
    var title = (onlyView ? 'Remote view' : 'Remote control') + ': ' + nameList;
    var sub = onlyView ? 'view only' : scopes.join(' · ');
    if (st.ask) {
      var askNames = (st.ask.names || []).join(', ');
      root.innerHTML = '<style>' + css + '</style>' +
        '<div class="pill" role="alertdialog" aria-label="Revoke access?" aria-live="assertive">' +
          '<span class="dot"></span>' +
          '<div class="txt"><div class="t">Revoke access?</div><div class="s">' + esc(askNames) + ' — disconnected</div></div>' +
          '<button id="ok" type="button" title="Yes — revoke access: remove this device from the remembered devices" aria-label="Yes: revoke access">✓</button>' +
          '<button id="no" type="button" title="No — keep this device remembered (it can connect again without a password)" aria-label="No: keep the device remembered">✕</button>' +
        '</div>';
      var okBtn = root.getElementById('ok');
      okBtn.addEventListener('click', function () { st.answer = 'revoke'; st.ask = null; st.stopping = false; render(); });
      var noBtn = root.getElementById('no');
      noBtn.addEventListener('click', function () { st.answer = 'keep'; st.ask = null; st.stopping = false; render(); });
      st.text = 'Revoke access? — ' + askNames;
    } else if (st.collapsed) {
      root.innerHTML = '<style>' + css + '</style>' +
        '<button id="sq" type="button" title="' + esc(title + ' — click to expand') + '">!</button>';
      var sq = root.getElementById('sq');
      sq.addEventListener('click', function () { st.collapsed = false; render(); });
      st.text = title;
    } else if (st.stopping) {
      root.innerHTML = '<style>' + css + '</style>' +
        '<div class="pill" role="status" aria-live="polite">' +
          '<span class="dot"></span>' +
          '<div class="txt"><div class="t">Disconnecting…</div><div class="s">' + esc(nameList) + '</div></div>' +
        '</div>';
      st.text = 'Disconnecting…';
    } else {
      root.innerHTML = '<style>' + css + '</style>' +
        '<div class="pill" role="status" aria-live="polite">' +
          '<span class="dot"></span>' +
          '<div class="txt"><div class="t">' + esc(title) + '</div><div class="s">' + esc(sub) + '</div></div>' +
          '<button id="stop" type="button" title="Stop — disconnect the remote device now" aria-label="Stop: disconnect the remote device now">■</button>' +
          '<button id="mini" type="button" title="Collapse to a small square">–</button>' +
        '</div>';
      var stopBtn = root.getElementById('stop');
      stopBtn.addEventListener('click', function () { st.stopping = true; st.stopRequested = true; render(); });
      var mini = root.getElementById('mini');
      mini.addEventListener('click', function () { st.collapsed = true; render(); });
      st.text = title + ' — ' + sub;
    }
  }
  var key = JSON.stringify([devices, st.ask, st.collapsed, st.stopping]);
  if (key !== st.key) { st.key = key; render(); }
  return { present: true, collapsed: !!st.collapsed, stopping: !!st.stopping, text: st.text || '', stop: stopRequested, answer: answer };
})(${payload}, ${askPayload})`;
}

export function createRemoteIndicator({
  cdp,
  getActiveDevices,
  getAsk = null,
  onStop = null,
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
      if (res.stop && onStop) {
        let stopped = null;
        try {
          stopped = await onStop();
        } catch (e) {
          log(`[indicator] stop failed: ${e.message || e}`);
        }
        last = { ...last, stopped };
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
      // device), the normal bar again, or nothing when no device is active.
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
