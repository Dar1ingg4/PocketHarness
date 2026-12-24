/*
 * "Stop" in the harness overlay (Remote control bar): what happens to the
 * remote device when the PC user presses ■.
 *
 *   Stop          — the device is disconnected AT ONCE: its token stops
 *                   working and its SSE streams are closed.
 *   remembered    — the device is put on a short hold (auth.kickDevice), its
 *                   record stays in access.json, and the overlay asks
 *                   "Revoke access?":
 *                     ✓ revoke — the device is removed from the remembered
 *                                devices for good (the phone has to request
 *                                access again with the password);
 *                     ✕ keep   — the hold is released, the device stays
 *                                remembered and signs in silently again;
 *                     no answer for ttlMs — the hold expires on its own and
 *                                the device stays remembered.
 *   not remembered — session devices are revoked right away and there is
 *                   nothing to ask: no "Revoke access?" prompt is shown.
 */

export const KICK_TTL_MS = 60 * 1000;

export function createKickController({ auth, events = null, hosts = null, log = () => {}, ttlMs = KICK_TTL_MS, now = () => Date.now() }) {
  let hand = null; // { devices: [{ id, name }], until }

  // A phone acting as a host (host.mjs) must lose its WebSocket at once too.
  function dropHost(id) {
    try { if (hosts && typeof hosts.disconnectDevice === 'function') hosts.disconnectDevice(id); } catch { /* ignore */ }
  }

  function releaseExpired() {
    if (!hand) return;
    if (now() < hand.until) return;
    const names = hand.devices.map((d) => d.name).join(', ');
    for (const d of hand.devices) {
      try { auth.unkickDevice(d.id); } catch { /* ignore */ }
    }
    hand = null;
    log(`[auth] Revoke prompt timed out — device${names.includes(',') ? 's' : ''} kept remembered: ${names}`);
  }

  return {
    // Disconnect the given active devices right now. Remembered ones wait on
    // hold for the PC user's answer; session devices are revoked for good.
    // A hold that is already open (from an earlier Stop) is kept and extended
    // with the newly held devices, so no device is ever left in limbo.
    stop(active) {
      const list = Array.isArray(active) ? active.filter((a) => a && a.id) : [];
      const held = [];
      const revoked = [];
      for (const a of list) {
        let kicked = false;
        if (a.remembered && typeof auth.kickDevice === 'function') kicked = !!auth.kickDevice(a.id, ttlMs);
        if (kicked) held.push({ id: a.id, name: a.name || a.id });
        else if (auth.revokeDevice(a.id)) revoked.push(a.id);
        if (events) events.revokeDevice(a.id);
        dropHost(a.id);
      }
      if (held.length) {
        const existing = hand ? hand.devices.filter((d) => !held.some((h) => h.id === d.id)) : [];
        hand = { devices: [...existing, ...held], until: now() + ttlMs };
      }
      const names = list.map((d) => d.name || d.id).join(', ') || 'none';
      log(
        `[auth] Stop pressed in the harness overlay — disconnected: ${names}` +
          (held.length ? `; remembered, asking to revoke: ${held.map((d) => d.name).join(', ')}` : '') +
          (revoked.length ? `; session device${revoked.length === 1 ? '' : 's'} revoked: ${revoked.join(', ')}` : ''),
      );
      return { disconnected: list.length, held: held.length, revoked: revoked.length };
    },

    // "Revoke access" on a single device cell in the overlay: disconnect the
    // given active devices and remove them from the remembered devices for
    // good, with no further question.
    revoke(active) {
      const list = Array.isArray(active) ? active.filter((a) => a && a.id) : [];
      const revoked = [];
      for (const a of list) {
        if (hand) {
          hand.devices = hand.devices.filter((d) => d.id !== a.id);
          if (!hand.devices.length) hand = null;
        }
        if (auth.revokeDevice(a.id)) revoked.push(a.id);
        if (events) events.revokeDevice(a.id);
        dropHost(a.id);
      }
      if (revoked.length) {
        log(`[auth] Revoke access pressed in the harness overlay — removed from remembered devices: ${list.map((d) => d.name || d.id).join(', ')}`);
      }
      return { revoked: revoked.length };
    },

    // What the overlay should ask right now (null = nothing to ask).
    ask() {
      releaseExpired();
      return hand ? { names: hand.devices.map((d) => d.name), until: hand.until } : null;
    },

    // Answer from the overlay: 'revoke' removes the held devices for good,
    // 'keep' releases the hold (they stay remembered and can sign in again).
    answer(kind) {
      if (!hand) return { ok: false };
      releaseExpired();
      if (!hand) return { ok: false };
      const devices = hand.devices;
      hand = null;
      if (kind === 'revoke') {
        for (const d of devices) {
          auth.revokeDevice(d.id);
          if (events) events.revokeDevice(d.id);
          dropHost(d.id);
        }
        log(`[auth] Revoke access confirmed in the harness overlay — removed from remembered devices: ${devices.map((d) => d.name).join(', ')}`);
        return { ok: true, action: 'revoke', count: devices.length };
      }
      for (const d of devices) {
        try { auth.unkickDevice(d.id); } catch { /* ignore */ }
      }
      log(`[auth] Kept remembered (hold released): ${devices.map((d) => d.name).join(', ')}`);
      return { ok: true, action: 'keep', count: devices.length };
    },

    pending() {
      releaseExpired();
      return hand ? hand.devices.map((d) => ({ ...d })) : [];
    },
  };
}
