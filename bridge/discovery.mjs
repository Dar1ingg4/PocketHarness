/*
 * LAN discovery for the PocketHarness app: the gateway answers UDP probes on
 * the same port number as its HTTP listener, so the phone can find PCs on the
 * local network without typing an address.
 *
 * Probe (sent by the app to 255.255.255.255:<port> and to its subnet
 * broadcast):
 *   {"app":"pocketharness","discover":1,"v":1}
 * (the plain text POCKETHARNESS_DISCOVER_V1 is accepted too).
 *
 * Answer (unicast back to the sender):
 *   {"app":"pocketharness","discovery":1,"v":1,"name":"<hostname>",
 *    "port":8787,"version":"2.0.0","harness":"bionic","tls":false,
 *    "addresses":[{"kind":"wifi","address":"192.168.1.3"}, ...]}
 *
 * The responder is read-only and reveals only the same hostname/address data
 * the phone would get from the HTTP /api/auth/info once it knows the address.
 * Disable it with --no-discovery or "discovery": false in config.json.
 */

import dgram from 'node:dgram';

export const DISCOVERY_PROBE_TEXT = 'POCKETHARNESS_DISCOVER_V1';
export const DISCOVERY_PROBE_JSON = JSON.stringify({ app: 'pocketharness', discover: 1, v: 1 });

/** Recognises a discovery probe; returns true for JSON or the plain text probe. */
export function isDiscoveryProbe(buf) {
  const s = Buffer.isBuffer(buf) ? buf.toString('utf8').trim() : String(buf || '').trim();
  if (!s || s.length > 200) return false;
  if (s === DISCOVERY_PROBE_TEXT) return true;
  try {
    const j = JSON.parse(s);
    return !!(j && j.app === 'pocketharness' && (j.discover === 1 || j.discover === true));
  } catch {
    return false;
  }
}

/** Builds the discovery answer from the current runtime state. */
export function buildDiscoveryAnswer({ name, port, version, harness, tls = false, addresses = [] }) {
  return {
    app: 'pocketharness',
    discovery: 1,
    v: 1,
    name: String(name || ''),
    port: Number(port) || 0,
    version: String(version || ''),
    harness: String(harness || ''),
    tls: !!tls,
    addresses: addresses
      .filter((a) => a && a.address && (a.kind === 'wifi' || a.kind === 'tailscale'))
      .map((a) => ({ kind: a.kind, address: String(a.address) })),
  };
}

/**
 * Starts the UDP responder. `getInfo()` returns the discovery answer (or null
 * to ignore a probe). Returns { start(), address(), close() }.
 */
export function createDiscoveryResponder({ port, getInfo, log = () => {}, socketFactory = () => dgram.createSocket({ type: 'udp4', reuseAddr: true }) }) {
  const socket = socketFactory();
  let closed = false;

  socket.on('message', (msg, rinfo) => {
    try {
      if (!isDiscoveryProbe(msg)) return;
      const info = getInfo ? getInfo() : null;
      if (!info) return;
      socket.send(Buffer.from(JSON.stringify(info)), rinfo.port, rinfo.address, (err) => {
        if (err) log(`[discovery] reply failed: ${err.message}`);
      });
    } catch (e) {
      log(`[discovery] ${e.message || e}`);
    }
  });
  socket.on('error', (e) => {
    if (!closed) log(`[discovery] UDP ${port} unavailable: ${e.message} (host discovery is off)`);
    try { socket.close(); } catch {}
    closed = true;
  });

  return {
    start() {
      return new Promise((resolve) => {
        try {
          socket.bind(port, () => {
            try { socket.setBroadcast(true); } catch {}
            resolve(true);
          });
        } catch (e) {
          log(`[discovery] could not bind UDP ${port}: ${e.message}`);
          resolve(false);
        }
      });
    },
    address() {
      try { return socket.address(); } catch { return null; }
    },
    close() {
      closed = true;
      try { socket.close(); } catch {}
    },
  };
}
