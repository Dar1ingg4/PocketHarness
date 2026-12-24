/*
 * PC-side network listeners and their live status.
 *
 * The gateway always listens on 127.0.0.1:<port> (the admin page and the
 * Connections window on this PC). On top of that it binds one listener per
 * access path:
 *   - tailscale: <Tailscale IP>:<port>  (when Tailscale is connected)
 *   - wifi:      <Wi-Fi/LAN IP>:<port>  (when a LAN adapter is up)
 *
 * Each one can be switched off separately (listen.wifi / listen.tailscale in
 * ~/.pocketharness/config.json, or the toggle in the Connections window).
 * A short tick re-reads the interfaces, so a listener follows the PC's IP
 * when Wi-Fi changes network or Tailscale reconnects.
 *
 * buildNetStatus() produces the payload the Connections window renders:
 * the live IP:port of each variant and, when it is unavailable, the numbered
 * checklist of conditions (✓ green — met, ✗ red — not met).
 *
 * Windows conditions come from two non-elevated sources: PowerShell
 * (Get-NetConnectionProfile / Get-NetFirewallProfile) and
 * `netsh advfirewall firewall show rule name=all dir=in` (enumerating rules
 * via Get-NetFirewallRule needs administrator rights). On other systems only
 * the adapter and listener conditions apply.
 */

import http from 'node:http';
import os from 'node:os';
import { execFile } from 'node:child_process';

export const VARIANTS = ['tailscale', 'wifi'];
export const VARIANT_LABELS = { tailscale: 'Tailscale', wifi: 'Wi-Fi' };

// 100.64.0.0/10 — the address range Tailscale hands out (CGNAT).
export function isTailscaleAddress(address) {
  const p = String(address || '').split('.');
  if (p.length !== 4) return false;
  const n = p.map((x) => (/^\d{1,3}$/.test(x) ? Number(x) : NaN));
  if (n.some((x) => !Number.isInteger(x) || x < 0 || x > 255)) return false;
  return n[0] === 100 && n[1] >= 64 && n[1] <= 127;
}

// Adapters that are not the real LAN path (WSL / Hyper-V / VM bridges, VPNs…).
const VIRTUAL_IFACE_RE = /vethernet|virtual|vmware|virtualbox|vbox|hyper-v|wsl|docker|podman|bluetooth|loopback|teredo|isatap|zerotier|hamachi|radmin|npcap|wireguard|openvpn|nordlynx|proton|wintun/i;
const WIFI_IFACE_RE = /^(wl|en.*wi)|wi-?fi|wireless|wlan|беспровод/i;
const LAN_IFACE_RE = /^(eth|en)|ethernet|локальная сеть|local area/i;

/** Classifies the PC's IPv4 interfaces into the Tailscale one and the Wi-Fi/LAN one. */
export function detectInterfaces(ifaces = os.networkInterfaces()) {
  let tailscale = null;
  const lan = [];
  for (const [name, list] of Object.entries(ifaces || {})) {
    for (const a of Array.isArray(list) ? list : []) {
      if (!a || a.family !== 'IPv4' || a.internal) continue;
      const address = String(a.address || '');
      if (!address || address.startsWith('169.254.')) continue; // link-local: not connected
      if (/tailscale/i.test(name) || isTailscaleAddress(address)) {
        if (!tailscale) tailscale = { name, address };
        continue;
      }
      if (VIRTUAL_IFACE_RE.test(name)) continue;
      const rank = WIFI_IFACE_RE.test(name) ? 3 : LAN_IFACE_RE.test(name) ? 2 : 1;
      lan.push({ name, address, rank });
    }
  }
  lan.sort((a, b) => b.rank - a.rank || a.address.localeCompare(b.address));
  return { tailscale, lan: lan[0] ? { name: lan[0].name, address: lan[0].address } : null };
}

// ---------------------------------------------------------------------------
// Windows probe (connection profiles, firewall state, firewall rules)
// ---------------------------------------------------------------------------

function parseJsonLoose(text) {
  const s = String(text || '').trim();
  if (!s) return null;
  try { return JSON.parse(s); } catch {}
  const i = s.indexOf('{');
  const j = s.lastIndexOf('}');
  if (i >= 0 && j > i) {
    try { return JSON.parse(s.slice(i, j + 1)); } catch {}
  }
  return null;
}

function runPowerShellInfo() {
  return new Promise((resolve) => {
    const script = [
      '[Console]::OutputEncoding=[Text.Encoding]::UTF8',
      "$ErrorActionPreference='SilentlyContinue'",
      '$o=@{}',
      '$o.profiles=@(Get-NetConnectionProfile | ForEach-Object { @{ alias=[string]$_.InterfaceAlias; name=[string]$_.Name; category=[string]$_.NetworkCategory } })',
      '$o.firewall=@{}',
      'foreach($p in Get-NetFirewallProfile){ $o.firewall[[string]$p.Name]=@{ enabled=([string]$p.Enabled -eq \'True\'); defaultInbound=[string]$p.DefaultInboundAction } }',
      'ConvertTo-Json $o -Compress -Depth 4',
    ].join('; ');
    execFile('powershell.exe', ['-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-Command', script], {
      encoding: 'utf8', windowsHide: true, timeout: 12000, maxBuffer: 4 * 1024 * 1024,
    }, (err, stdout) => {
      if (err && !stdout) { resolve(null); return; }
      const j = parseJsonLoose(stdout);
      if (!j || typeof j !== 'object') { resolve(null); return; }
      const profiles = Array.isArray(j.profiles) ? j.profiles : j.profiles ? [j.profiles] : [];
      resolve({
        profiles: profiles
          .filter((p) => p && p.alias)
          .map((p) => ({ alias: String(p.alias), name: String(p.name || ''), category: String(p.category || '') })),
        firewall: j.firewall && typeof j.firewall === 'object' ? j.firewall : {},
      });
    });
  });
}

function runNetshRules() {
  // Through PowerShell with a UTF-8 console the rule labels come out in
  // English (a direct execFile gets localized cp866 labels on Russian Windows).
  const cmd = '[Console]::OutputEncoding=[Text.Encoding]::UTF8; & netsh advfirewall firewall show rule name=all dir=in';
  return new Promise((resolve) => {
    execFile('powershell.exe', ['-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-Command', cmd], {
      encoding: 'utf8', windowsHide: true, timeout: 15000, maxBuffer: 32 * 1024 * 1024,
    }, (err, stdout) => {
      if (err && !stdout) { resolve([]); return; }
      try { resolve(parseNetshRules(stdout)); } catch { resolve([]); }
    });
  });
}

/**
 * Parses `netsh advfirewall firewall show rule name=all dir=in` output into
 * inbound Allow rules that matter for the gateway: enabled, Allow, TCP or Any
 * protocol. Labels are matched in English and Russian.
 */
export function parseNetshRules(text) {
  const out = [];
  const lines = String(text || '').split(/\r?\n/);
  let cur = null;
  const push = () => {
    if (cur && cur.name && cur.enabled && cur.action === 'allow' && cur.direction === 'in') out.push(cur);
  };
  for (const raw of lines) {
    const line = raw.trim();
    if (!line || /^-{5,}$/.test(line)) continue;
    const m = /^([^:]+):\s*(.*)$/.exec(line);
    if (!m) continue;
    const key = m[1].trim().toLowerCase();
    const val = m[2].trim();
    if (key === 'rule name' || key === 'имя правила') {
      push();
      cur = { name: val, enabled: false, direction: '', action: '', profiles: [], protocol: '', localPort: [], localIp: '', remoteIp: '', program: '' };
      continue;
    }
    if (!cur) continue;
    if (key === 'enabled' || key === 'включено') cur.enabled = /^(yes|да)$/i.test(val);
    else if (key === 'direction' || key === 'направление') cur.direction = /^(in|входящ)/i.test(val) ? 'in' : 'out';
    else if (key === 'action' || key === 'действие') cur.action = /^(allow|разрешить)/i.test(val) ? 'allow' : 'block';
    else if (key === 'profiles' || key === 'профили') cur.profiles = val.split(',').map((s) => s.trim()).filter(Boolean);
    else if (key === 'protocol' || key === 'протокол') cur.protocol = val;
    else if (key === 'localport' || key === 'локальный порт') cur.localPort = val.split(',').map((s) => s.trim()).filter(Boolean);
    else if (key === 'localip' || key === 'локальный ip-адрес') cur.localIp = val;
    else if (key === 'remoteip' || key === 'удалённый ip-адрес' || key === 'удаленный ip-адрес') cur.remoteIp = val;
    else if (key === 'program' || key === 'программа') cur.program = val;
  }
  push();
  return out;
}

function ipv4ToInt(ip) {
  const p = String(ip || '').split('.');
  if (p.length !== 4) return null;
  let n = 0;
  for (const part of p) {
    if (!/^\d{1,3}$/.test(part)) return null;
    const v = Number(part);
    if (v > 255) return null;
    n = ((n << 8) | v) >>> 0;
  }
  return n;
}

/** True when the netsh IP list ("Any", "192.168.1.0/24, 10.0.0.1") covers the address. */
export function ipListCovers(list, address, { subnetIsCover = false } = {}) {
  const s = String(list || '').trim();
  if (!s || /^any$/i.test(s)) return true;
  const a = ipv4ToInt(address);
  if (a == null) return false;
  for (const tokRaw of s.split(',')) {
    const tok = tokRaw.trim();
    if (!tok) continue;
    if (/^any$/i.test(tok)) return true;
    if (/^localsubnet$/i.test(tok)) { if (subnetIsCover) return true; continue; }
    const [ip, bitsStr] = tok.split('/');
    const i = ipv4ToInt(ip);
    if (i == null) continue;
    const bits = bitsStr === undefined ? 32 : Number(bitsStr);
    if (!Number.isInteger(bits) || bits < 0 || bits > 32) continue;
    const mask = bits === 0 ? 0 : (0xFFFFFFFF << (32 - bits)) >>> 0;
    if (((a & mask) >>> 0) === ((i & mask) >>> 0)) return true;
  }
  return false;
}

/** Does an inbound Allow rule cover incoming TCP to <address>:<port> on the given profile? */
export function ruleCovers(rule, port, category, address) {
  if (!rule || !rule.enabled || rule.direction !== 'in' || rule.action !== 'allow') return false;
  const profs = (rule.profiles || []).map((p) => String(p).toLowerCase());
  if (!profs.includes(String(category).toLowerCase()) && !profs.includes('any')) return false;
  const proto = String(rule.protocol || '').toUpperCase();
  if (proto !== 'TCP' && proto !== 'ANY') return false;
  const ports = (rule.localPort && rule.localPort.length ? rule.localPort : ['Any']).map((p) => String(p).toLowerCase());
  if (!ports.includes('any') && !ports.includes(String(port))) return false;
  const prog = String(rule.program || '').trim();
  if (prog && !/^any$/i.test(prog) && !/(^|[\\/])node(\.exe)?$/i.test(prog)) return false;
  if (rule.localIp && !ipListCovers(rule.localIp, address)) return false;
  if (rule.remoteIp && !ipListCovers(rule.remoteIp, address, { subnetIsCover: true })) return false;
  return true;
}

/**
 * Firewall verdict for a profile category (Private / Public / Domain).
 * `known: false` means there is nothing to check on this system (non-Windows
 * or the probe failed) — the condition is then not shown.
 */
export function firewallVerdict(probe, port, category, address) {
  if (!probe || !probe.firewall) return { known: false, ok: true };
  const profile = category === 'DomainAuthenticated' ? 'Domain' : category;
  const fw = probe.firewall[profile];
  if (!fw) return { known: false, ok: true };
  if (fw.enabled === false || fw.defaultInbound === 'Allow') return { known: true, ok: true };
  const rule = (probe.rules || []).find((r) => ruleCovers(r, port, profile, address));
  return { known: true, ok: !!rule };
}

let probeCache = { key: '', at: 0, value: null, pending: null };

/**
 * Cached Windows network probe (connection profiles, firewall profiles, rules).
 * Returns null on other systems. The cache lives ~8 seconds and one probe is
 * in flight at a time.
 */
export async function probeSystem(port, { ttlMs = 8000, force = false } = {}) {
  if (process.platform !== 'win32') return null;
  const key = String(port);
  const now = Date.now();
  if (!force && probeCache.value && probeCache.key === key && now - probeCache.at < ttlMs) return probeCache.value;
  if (probeCache.pending && probeCache.key === key) return probeCache.pending;
  const p = Promise.all([runPowerShellInfo(), runNetshRules()])
    .then(([info, rules]) => {
      if (!info) { probeCache = { key, at: Date.now(), value: probeCache.value, pending: null }; return probeCache.value; }
      const value = { profiles: info.profiles, firewall: info.firewall, rules };
      probeCache = { key, at: Date.now(), value, pending: null };
      return value;
    })
    .catch(() => { probeCache.pending = null; return probeCache.value; });
  probeCache = { key, at: probeCache.at, value: probeCache.value, pending: p };
  return p;
}

export function invalidateProbe() { probeCache.at = 0; }

// ---------------------------------------------------------------------------
// Status payload (pure — unit-tested)
// ---------------------------------------------------------------------------

function normCategory(category) {
  const c = String(category || '').trim();
  return c === 'DomainAuthenticated' ? 'Domain' : c || 'Private';
}

function profileFor(probe, iface) {
  if (!probe || !iface || !Array.isArray(probe.profiles)) return null;
  return probe.profiles.find((p) => p && String(p.alias).toLowerCase() === String(iface.name).toLowerCase()) || null;
}

/**
 * Builds the Connections window payload.
 *  - enabled: { wifi: bool, tailscale: bool }
 *  - detected: detectInterfaces() result ({ tailscale: {name,address}|null, lan: ... })
 *  - probe: probeSystem() result or null
 *  - runtime: { wifi: {address, bound, error}, tailscale: {...} } from the manager
 *  - legacyHost: set when the gateway was started with an explicit --host
 */
export function buildNetStatus({
  version = '', hostname = '', port = 8787, enabled = {}, detected = {},
  probe = null, runtime = {}, legacyHost = null,
} = {}) {
  const base = { ok: true, version, hostname, port, mode: legacyHost ? 'legacy' : 'managed', legacyHost: legacyHost || null };
  if (legacyHost) {
    return {
      ...base,
      variants: VARIANTS.map((id) => ({
        id, label: VARIANT_LABELS[id], state: 'off', enabled: false, available: false,
        address: null, hostPort: null, url: null, bound: false, interface: null,
        conditions: [{ ok: true, text: `The gateway is bound to http://${legacyHost}:${port} (--host ${legacyHost})` }],
      })),
    };
  }
  const variants = VARIANTS.map((id) => {
    const on = enabled[id] !== false;
    const iface = (id === 'tailscale' ? detected.tailscale : detected.lan) || null;
    const address = iface ? iface.address : null;
    const rt = runtime[id] || { address, bound: false, error: null };
    const bound = !!rt && rt.bound === true && rt.address === address;
    const profile = profileFor(probe, iface);
    const category = normCategory(profile ? profile.category : 'Private');
    const conditions = [];

    if (id === 'tailscale') {
      conditions.push({
        ok: !!iface,
        text: iface
          ? `Tailscale is connected (${iface.address})`
          : 'Tailscale is running and connected to the tailnet (no 100.x address on this PC)',
      });
    } else {
      conditions.push({
        ok: !!iface,
        text: iface
          ? `Wi-Fi adapter is connected (${iface.name} — ${iface.address})`
          : 'Wi-Fi adapter is connected and has an IPv4 address',
      });
    }

    if (iface && profile) {
      const okProfile = category === 'Private' || category === 'Domain';
      conditions.push({
        ok: okProfile,
        text: okProfile
          ? `Network profile is Private (${profile.name || profile.alias})`
          : `Network profile is Private (now ${category} for ${profile.name || profile.alias} — set the network to Private)`,
      });
    }

    if (iface && probe) {
      const fw = firewallVerdict(probe, port, category, iface.address);
      if (fw.known) {
        conditions.push({
          ok: fw.ok,
          text: `Windows Firewall allows incoming TCP ${port} (${category})`,
          ...(fw.ok ? {} : { fix: 'firewall' }),
        });
      }
    }

    let listenText;
    if (bound) listenText = `Gateway is listening on ${address}:${port}`;
    else if (!on) listenText = address ? `Gateway is listening on ${address}:${port} (turned off)` : `Gateway is listening on the ${VARIANT_LABELS[id]} address (turned off)`;
    else if (address) listenText = `Gateway is listening on ${address}:${port}${rt && rt.error ? ` — ${rt.error}` : ' — not started'}`;
    else listenText = `Gateway is listening on the ${VARIANT_LABELS[id]} address`;
    conditions.push({ ok: bound, text: listenText });

    const allOk = conditions.every((c) => c.ok);
    const state = !on ? 'off' : allOk ? 'ok' : 'unavailable';
    return {
      id,
      label: VARIANT_LABELS[id],
      state,
      enabled: on,
      available: state === 'ok',
      address,
      hostPort: address ? `${address}:${port}` : null,
      url: address ? `http://${address}:${port}` : null,
      bound,
      interface: iface ? iface.name : null,
      conditions,
    };
  });
  return { ...base, variants };
}

// ---------------------------------------------------------------------------
// Listener manager
// ---------------------------------------------------------------------------

/**
 * Owns the HTTP listeners: loopback (always, when `loopback` is true) plus one
 * per enabled variant bound to that variant's current address. tick() is cheap
 * and idempotent: it re-reads the interfaces and moves/starts/stops listeners
 * only when something changed.
 */
export function createNetManager({
  port, handler, enabled = {}, detect = detectInterfaces, log = () => {}, intervalMs = 4000, loopback = true,
  createServer = (h) => http.createServer(h), scheme = 'http', onUpgrade = null,
}) {
  const stateEnabled = { tailscale: enabled.tailscale !== false, wifi: enabled.wifi !== false };
  // Every listener (loopback + each address variant) accepts WebSocket
  // upgrades for host mode; the gateway's upgrade handler does the rest.
  function makeServer() {
    const srv = createServer(handler);
    if (typeof onUpgrade === 'function') srv.on('upgrade', onUpgrade);
    return srv;
  }
  const servers = { tailscale: null, wifi: null };
  const runtime = {
    tailscale: { address: null, bound: false, error: null },
    wifi: { address: null, bound: false, error: null },
  };
  let loopbackServer = null;
  let timer = null;
  let chain = Promise.resolve();
  let stopped = false;

  function listenOne(server, address) {
    return new Promise((resolve) => {
      let done = false;
      const finish = (err) => { if (done) return; done = true; server.removeListener('error', onError); resolve(err || null); };
      const onError = (e) => finish(e);
      server.once('error', onError);
      try { server.listen(port, address, () => finish(null)); } catch (e) { finish(e); }
    });
  }

  async function closeServer(srv) {
    if (!srv) return;
    await new Promise((resolve) => {
      let settled = false;
      const done = () => { if (!settled) { settled = true; resolve(); } };
      try { srv.close(done); } catch { done(); }
      try { if (typeof srv.closeAllConnections === 'function') srv.closeAllConnections(); } catch {}
      const t = setTimeout(done, 800);
      if (t.unref) t.unref();
    });
  }

  async function apply() {
    if (stopped) return;
    let detected;
    try { detected = detect() || {}; } catch { detected = {}; }
    for (const v of VARIANTS) {
      const iface = (v === 'tailscale' ? detected.tailscale : detected.lan) || null;
      const want = stateEnabled[v] && iface ? iface.address : null;
      const cur = servers[v];
      const curAddr = cur ? cur.__phAddr : null;
      if (cur && curAddr === want) {
        runtime[v] = { address: curAddr, bound: true, error: null };
        continue;
      }
      if (cur) {
        servers[v] = null;
        await closeServer(cur);
        runtime[v] = { address: iface ? iface.address : null, bound: false, error: null };
        log(`[net] ${VARIANT_LABELS[v]} listener stopped (${curAddr}:${port})`);
      }
      if (want) {
        const srv = makeServer();
        srv.__phAddr = want;
        const err = await listenOne(srv, want);
        if (stopped) { await closeServer(srv); return; }
        if (err) {
          runtime[v] = { address: want, bound: false, error: err.code || err.message };
          log(`[net] ${VARIANT_LABELS[v]} listener on ${want}:${port} failed: ${err.code || err.message}`);
          try { srv.close(); } catch {}
        } else {
          servers[v] = srv;
          runtime[v] = { address: want, bound: true, error: null };
          log(`[net] ${VARIANT_LABELS[v]} listener on ${scheme}://${want}:${port}`);
        }
      } else {
        runtime[v] = { address: iface ? iface.address : null, bound: false, error: null };
      }
    }
  }

  function tick() {
    chain = chain.then(apply).catch((e) => { log(`[net] listener tick failed: ${e && e.message ? e.message : e}`); });
    return chain;
  }

  async function start() {
    stopped = false;
    if (loopback) {
      const srv = makeServer();
      const err = await listenOne(srv, '127.0.0.1');
      if (err) {
        log(`[net] cannot listen on 127.0.0.1:${port}: ${err.message}`);
        return false;
      }
      loopbackServer = srv;
      log(`[net] Local listener on ${scheme}://127.0.0.1:${port}`);
    }
    await tick();
    timer = setInterval(() => { tick(); }, Math.max(500, intervalMs));
    if (timer.unref) timer.unref();
    return true;
  }

  async function setEnabled(variant, on) {
    if (!VARIANTS.includes(variant)) return false;
    stateEnabled[variant] = !!on;
    await tick();
    return stateEnabled[variant];
  }

  async function close() {
    stopped = true;
    if (timer) { clearInterval(timer); timer = null; }
    await chain.catch(() => {});
    for (const v of VARIANTS) {
      const srv = servers[v];
      servers[v] = null;
      await closeServer(srv);
      runtime[v] = { ...runtime[v], bound: false };
    }
    const lb = loopbackServer;
    loopbackServer = null;
    await closeServer(lb);
  }

  return {
    start,
    close,
    tick,
    setEnabled,
    runtime: () => ({
      tailscale: { ...runtime.tailscale },
      wifi: { ...runtime.wifi },
    }),
    enabled: () => ({ ...stateEnabled }),
    loopbackListening: () => !!loopbackServer,
  };
}
