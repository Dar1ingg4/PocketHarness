// Unit tests for bridge/net.mjs — PC-side Tailscale / Wi-Fi listeners:
// interface detection, firewall rule matching (netsh), the Connections status
// payload (live address + numbered conditions) and the listener manager.
import test from 'node:test';
import assert from 'node:assert/strict';
import net from 'node:net';
import {
  detectInterfaces,
  isTailscaleAddress,
  parseNetshRules,
  ipListCovers,
  ruleCovers,
  firewallVerdict,
  buildNetStatus,
  createNetManager,
} from '../net.mjs';

test('isTailscaleAddress recognises the 100.64.0.0/10 tailnet range only', () => {
  assert.equal(isTailscaleAddress('100.64.0.1'), true);
  assert.equal(isTailscaleAddress('100.122.34.95'), true);
  assert.equal(isTailscaleAddress('100.127.255.254'), true);
  assert.equal(isTailscaleAddress('100.63.0.1'), false);
  assert.equal(isTailscaleAddress('100.128.0.1'), false);
  assert.equal(isTailscaleAddress('192.168.1.3'), false);
  assert.equal(isTailscaleAddress('not-an-ip'), false);
});

test('detectInterfaces picks Tailscale and the real Wi-Fi adapter, skipping virtual ones', () => {
  const v4 = (address, extra = {}) => ({ family: 'IPv4', address, internal: false, ...extra });
  const ifaces = {
    Tailscale: [v4('100.122.34.95')],
    'Беспроводная сеть': [v4('192.168.1.3'), { family: 'IPv6', address: 'fe80::1', internal: false }],
    'vEthernet (WSL)': [v4('172.20.0.1')],
    'VMware Network Adapter VMnet8': [v4('192.168.56.1')],
    'Loopback Pseudo-Interface 1': [{ family: 'IPv4', address: '127.0.0.1', internal: true }],
  };
  const d = detectInterfaces(ifaces);
  assert.deepEqual(d.tailscale, { name: 'Tailscale', address: '100.122.34.95' });
  assert.deepEqual(d.lan, { name: 'Беспроводная сеть', address: '192.168.1.3' });

  // Tailscale down: the adapter has no usable IPv4 address.
  const down = detectInterfaces({
    Tailscale: [{ family: 'IPv4', address: '169.254.1.2', internal: false }],
    Ethernet: [v4('10.0.0.5')],
  });
  assert.equal(down.tailscale, null);
  assert.deepEqual(down.lan, { name: 'Ethernet', address: '10.0.0.5' });

  // A 100.64/10 address is Tailscale even when the interface has another name.
  const odd = detectInterfaces({ 'VPN link': [v4('100.100.1.1')], 'Wi-Fi': [v4('192.168.0.7')] });
  assert.equal(odd.tailscale.address, '100.100.1.1');
  assert.equal(odd.lan.address, '192.168.0.7');
});

const NETSH_SAMPLE = `The following rules are active on this computer:

Rule Name:                            Node.js JavaScript Runtime
----------------------------------------------------------------------
Enabled:                              Yes
Direction:                            In
Profiles:                             Private
Grouping:
LocalIP:                              Any
RemoteIP:                             Any
Protocol:                             TCP
LocalPort:                            Any
RemotePort:                           Any
Edge traversal:                       Defer to user
Action:                               Allow

Rule Name:                            Tailscale-In
----------------------------------------------------------------------
Enabled:                              Yes
Direction:                            In
Profiles:                             Domain,Private
Grouping:
LocalIP:                              100.122.34.95/32
RemoteIP:                             Any
Protocol:                             Any
Edge traversal:                       No
Action:                               Allow

Rule Name:                            Some blocked port
----------------------------------------------------------------------
Enabled:                              Yes
Direction:                            In
Profiles:                             Any
LocalIP:                              Any
RemoteIP:                             Any
Protocol:                             TCP
LocalPort:                            9999
Action:                               Block

Ok.
`;

test('parseNetshRules keeps enabled inbound Allow rules and reads IP lists', () => {
  const rules = parseNetshRules(NETSH_SAMPLE);
  assert.equal(rules.length, 2);
  assert.equal(rules[0].name, 'Node.js JavaScript Runtime');
  assert.deepEqual(rules[0].profiles, ['Private']);
  assert.deepEqual(rules[0].localPort, ['Any']);
  assert.equal(rules[1].name, 'Tailscale-In');
  assert.deepEqual(rules[1].profiles, ['Domain', 'Private']);
  assert.equal(rules[1].localIp, '100.122.34.95/32');

  assert.equal(ipListCovers('100.122.34.95/32', '100.122.34.95'), true);
  assert.equal(ipListCovers('100.122.34.95/32', '100.122.34.96'), false);
  assert.equal(ipListCovers('192.168.1.0/24', '192.168.1.3'), true);
  assert.equal(ipListCovers('Any', '10.0.0.1'), true);
});

test('ruleCovers respects profile, port, protocol, program and local IP', () => {
  const [nodeRule, tsRule] = parseNetshRules(NETSH_SAMPLE);
  assert.equal(ruleCovers(nodeRule, 8787, 'Private', '192.168.1.3'), true);
  assert.equal(ruleCovers(nodeRule, 8787, 'Public', '192.168.1.3'), false);
  // Tailscale-In only allows the Tailscale address itself.
  assert.equal(ruleCovers(tsRule, 8787, 'Private', '100.122.34.95'), true);
  assert.equal(ruleCovers(tsRule, 8787, 'Private', '192.168.1.3'), false);

  const portOnly = { enabled: true, direction: 'in', action: 'allow', profiles: ['Any'], protocol: 'TCP', localPort: ['8787'], localIp: 'Any', remoteIp: 'Any', program: 'C:\\Program Files\\nodejs\\node.exe' };
  assert.equal(ruleCovers(portOnly, 8787, 'Public', '10.0.0.2'), true);
  assert.equal(ruleCovers({ ...portOnly, localPort: ['80'] }, 8787, 'Public', '10.0.0.2'), false);
  assert.equal(ruleCovers({ ...portOnly, program: 'C:\\Windows\\System32\\svchost.exe' }, 8787, 'Public', '10.0.0.2'), false);
  assert.equal(ruleCovers({ ...portOnly, protocol: 'UDP' }, 8787, 'Public', '10.0.0.2'), false);
  assert.equal(ruleCovers({ ...portOnly, enabled: false }, 8787, 'Public', '10.0.0.2'), false);
});

test('firewallVerdict: rules, disabled firewall and unknown probe', () => {
  const rules = parseNetshRules(NETSH_SAMPLE);
  const fwOn = { Domain: { enabled: true, defaultInbound: 'NotConfigured' }, Private: { enabled: true, defaultInbound: 'NotConfigured' }, Public: { enabled: true, defaultInbound: 'NotConfigured' } };
  // Node.js rule covers the LAN address; Tailscale-In covers only the tailnet address.
  const probeTsOnly = { profiles: [], firewall: fwOn, rules: [rules[1]] };
  assert.equal(firewallVerdict(probeTsOnly, 8787, 'Private', '100.122.34.95').ok, true);
  assert.equal(firewallVerdict(probeTsOnly, 8787, 'Private', '192.168.1.3').ok, false);
  const probeBoth = { profiles: [], firewall: fwOn, rules };
  assert.equal(firewallVerdict(probeBoth, 8787, 'Private', '192.168.1.3').ok, true);

  // Firewall off for the profile or default inbound Allow -> nothing blocks.
  assert.equal(firewallVerdict({ profiles: [], firewall: { ...fwOn, Private: { enabled: false, defaultInbound: 'NotConfigured' } }, rules: [] }, 8787, 'Private', '192.168.1.3').ok, true);
  assert.equal(firewallVerdict({ profiles: [], firewall: { ...fwOn, Private: { enabled: true, defaultInbound: 'Allow' } }, rules: [] }, 8787, 'Private', '192.168.1.3').ok, true);

  // No probe (non-Windows) -> not applicable.
  assert.equal(firewallVerdict(null, 8787, 'Private', '192.168.1.3').known, false);
});

test('buildNetStatus: live address, numbered conditions, unavailable and off states', () => {
  const detected = {
    tailscale: { name: 'Tailscale', address: '100.122.34.95' },
    lan: { name: 'Беспроводная сеть', address: '192.168.1.3' },
  };
  const fw = { Domain: { enabled: true, defaultInbound: 'NotConfigured' }, Private: { enabled: true, defaultInbound: 'NotConfigured' }, Public: { enabled: true, defaultInbound: 'NotConfigured' } };
  const probe = {
    profiles: [
      { alias: 'Tailscale', name: 'Tailscale', category: 'Private' },
      { alias: 'Беспроводная сеть', name: 'home27', category: 'Private' },
    ],
    firewall: fw,
    rules: parseNetshRules(NETSH_SAMPLE),
  };
  const runtime = {
    tailscale: { address: '100.122.34.95', bound: true, error: null },
    wifi: { address: '192.168.1.3', bound: true, error: null },
  };
  const st = buildNetStatus({ version: '1.9.2', hostname: 'PC', port: 8787, enabled: { wifi: true, tailscale: true }, detected, probe, runtime });
  assert.equal(st.mode, 'managed');
  const ts = st.variants.find((v) => v.id === 'tailscale');
  const wf = st.variants.find((v) => v.id === 'wifi');
  assert.equal(ts.state, 'ok');
  assert.equal(ts.available, true);
  assert.equal(ts.hostPort, '100.122.34.95:8787');
  assert.equal(ts.url, 'http://100.122.34.95:8787');
  assert.equal(ts.conditions.length, 4);
  assert.ok(ts.conditions.every((c) => c.ok));
  assert.match(ts.conditions[0].text, /Tailscale is connected/);
  assert.match(wf.conditions[0].text, /Wi-Fi adapter is connected/);
  assert.equal(wf.state, 'ok');
  assert.equal(wf.hostPort, '192.168.1.3:8787');

  // Firewall rule missing for Wi-Fi -> unavailable, failing step carries fix: 'firewall'.
  const stNoFw = buildNetStatus({
    version: '1.9.2', hostname: 'PC', port: 8787, enabled: {}, detected,
    probe: { ...probe, rules: [parseNetshRules(NETSH_SAMPLE)[1]] }, runtime,
  });
  const wf2 = stNoFw.variants.find((v) => v.id === 'wifi');
  assert.equal(wf2.state, 'unavailable');
  assert.equal(wf2.available, false);
  const badFw = wf2.conditions.find((c) => !c.ok);
  assert.ok(badFw);
  assert.equal(badFw.fix, 'firewall');
  assert.match(badFw.text, /Windows Firewall allows incoming TCP 8787 \(Private\)/);

  // Tailscale down: no address, first step fails, no listener step passes.
  const stDown = buildNetStatus({
    version: '1.9.2', hostname: 'PC', port: 8787, enabled: {},
    detected: { tailscale: null, lan: detected.lan },
    probe, runtime: { tailscale: { address: null, bound: false, error: null }, wifi: runtime.wifi },
  });
  const ts3 = stDown.variants.find((v) => v.id === 'tailscale');
  assert.equal(ts3.state, 'unavailable');
  assert.equal(ts3.hostPort, null);
  assert.equal(ts3.conditions[0].ok, false);
  assert.match(ts3.conditions[0].text, /Tailscale is running and connected/);
  assert.equal(ts3.conditions[ts3.conditions.length - 1].ok, false);

  // Public network profile -> the profile step fails.
  const stPublic = buildNetStatus({
    version: '1.9.2', hostname: 'PC', port: 8787, enabled: {}, detected,
    probe: { ...probe, profiles: probe.profiles.map((p) => (p.alias === 'Беспроводная сеть' ? { ...p, category: 'Public' } : p)) },
    runtime,
  });
  const wf3 = stPublic.variants.find((v) => v.id === 'wifi');
  assert.equal(wf3.state, 'unavailable');
  assert.ok(wf3.conditions.some((c) => !c.ok && /Network profile is Private/.test(c.text)));

  // Turned off in the window.
  const stOff = buildNetStatus({ version: '1.9.2', hostname: 'PC', port: 8787, enabled: { tailscale: false }, detected, probe, runtime });
  const ts4 = stOff.variants.find((v) => v.id === 'tailscale');
  assert.equal(ts4.state, 'off');
  assert.equal(ts4.available, false);
  assert.equal(ts4.enabled, false);
  assert.equal(ts4.hostPort, '100.122.34.95:8787');

  // Without a Windows probe (non-Windows) only adapter + listener steps remain.
  const stPlain = buildNetStatus({ version: '1.9.2', hostname: 'PC', port: 8787, enabled: {}, detected, probe: null, runtime });
  assert.equal(stPlain.variants[0].conditions.length, 2);
  assert.equal(stPlain.variants[0].state, 'ok');

  // Legacy --host mode.
  const stLegacy = buildNetStatus({ version: '1.9.2', hostname: 'PC', port: 8787, legacyHost: '0.0.0.0' });
  assert.equal(stLegacy.mode, 'legacy');
  assert.equal(stLegacy.variants.length, 2);
});

function freePort() {
  return new Promise((resolve, reject) => {
    const s = net.createServer();
    s.once('error', reject);
    s.listen(0, '127.0.0.1', () => {
      const { port } = s.address();
      s.close(() => resolve(port));
    });
  });
}

test('createNetManager: binds, unbinds and rebinds a variant listener on demand', async () => {
  const port = await freePort();
  const log = [];
  let detected = { tailscale: { name: 'Tailscale', address: '127.0.0.1' }, lan: null };
  const mgr = createNetManager({
    port,
    handler: (req, res) => { res.writeHead(200, { 'content-type': 'text/plain' }); res.end(`ok ${req.url}`); },
    enabled: { tailscale: true, wifi: true },
    detect: () => detected,
    log: (m) => log.push(m),
    intervalMs: 60000,
    loopback: false,
  });
  try {
    assert.equal(await mgr.start(), true);
    assert.deepEqual(mgr.runtime().tailscale, { address: '127.0.0.1', bound: true, error: null });
    assert.equal(mgr.runtime().wifi.bound, false);

    let r = await fetch(`http://127.0.0.1:${port}/hello`);
    assert.equal(r.status, 200);
    assert.equal(await r.text(), 'ok /hello');

    // Turn the variant off: the listener closes at once.
    await mgr.setEnabled('tailscale', false);
    assert.equal(mgr.runtime().tailscale.bound, false);
    await assert.rejects(fetch(`http://127.0.0.1:${port}/again`));

    // Turn it back on: the same address listens again.
    await mgr.setEnabled('tailscale', true);
    assert.equal(mgr.runtime().tailscale.bound, true);
    r = await fetch(`http://127.0.0.1:${port}/again`);
    assert.equal(await r.text(), 'ok /again');

    // Interface disappears (e.g. Tailscale disconnected): listener stops.
    detected = { tailscale: null, lan: null };
    await mgr.tick();
    assert.equal(mgr.runtime().tailscale.bound, false);
    assert.equal(mgr.runtime().tailscale.address, null);
    await assert.rejects(fetch(`http://127.0.0.1:${port}/gone`));

    // Interface comes back: listener is restored on the new tick.
    detected = { tailscale: { name: 'Tailscale', address: '127.0.0.1' }, lan: null };
    await mgr.tick();
    assert.equal(mgr.runtime().tailscale.bound, true);
    r = await fetch(`http://127.0.0.1:${port}/back`);
    assert.equal(await r.text(), 'ok /back');

    await mgr.close();
    assert.equal(mgr.runtime().tailscale.bound, false);
    await assert.rejects(fetch(`http://127.0.0.1:${port}/closed`));
    assert.ok(log.some((m) => /Tailscale listener on http:\/\/127\.0\.0\.1:/.test(m)));
    assert.ok(log.some((m) => /Tailscale listener stopped/.test(m)));
  } finally {
    await mgr.close();
  }
});

test('createNetManager: the Wi-Fi variant listens on the LAN interface (detected.lan)', async () => {
  const port = await freePort();
  const mgr = createNetManager({
    port,
    handler: (req, res) => { res.writeHead(200); res.end('wifi-ok'); },
    enabled: { tailscale: true, wifi: true },
    detect: () => ({ tailscale: null, lan: { name: 'Беспроводная сеть', address: '127.0.0.1' } }),
    log: () => {},
    intervalMs: 60000,
    loopback: false,
  });
  try {
    assert.equal(await mgr.start(), true);
    assert.deepEqual(mgr.runtime().wifi, { address: '127.0.0.1', bound: true, error: null });
    assert.equal(mgr.runtime().tailscale.bound, false);
    const r = await fetch(`http://127.0.0.1:${port}/wifi`);
    assert.equal(await r.text(), 'wifi-ok');
    await mgr.setEnabled('wifi', false);
    assert.equal(mgr.runtime().wifi.bound, false);
    await assert.rejects(fetch(`http://127.0.0.1:${port}/wifi`));
  } finally {
    await mgr.close();
  }
});
