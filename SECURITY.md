# Security policy

PocketHarness is a personal remote-control tool: the gateway runs on your own
PC and gives full control of your agent harness to devices you approve. Treat
access to the gateway like access to your PC.

## Reporting a vulnerability

Please do not open a public issue for security problems. Use GitHub's
**Report a vulnerability** (Security → Advisories) on this repository, or
contact the maintainer privately. Include the affected version, steps to
reproduce and what an attacker could do. Please give a reasonable time to fix
the issue before publishing it.

## Design notes

- **Master key vs. device keys.** The master key (192 random bits, stored only
  in `~/.pocketharness/config.json`, mode 0600) is never printed, never shown
  and never accepted as a login. It is only the root secret for remembered
  devices: each gets its own key
  `phd_… = HMAC-SHA256(masterKey, "pocketharness-device-key-v1:" + deviceId)`.
  Nothing secret about them is stored in `access.json`. Changing the master key
  (`--rotate-master-key`) revokes every remembered device after a gateway
  restart.
- **Authentication.** All `/api/*` routes except `/api/auth/info`,
  `/api/auth/login`, `/api/auth/request` and `/api/auth/poll` require
  `Authorization: Bearer <device key>`. Session devices get a random key kept
  in memory as a SHA-256 hash only. A remembered device is bound to the phone's
  `clientId`; any other answer to `POST /api/auth/login` is just
  `password_required`, so the endpoint does not reveal whether a device exists.
- **Passwords and pairing codes.** The remote-control password is stored as a
  scrypt hash. Pairing QR codes (`/pair`, loopback only) contain the address and
  a random one-time code (8 unambiguous characters, 5 minutes, single use, one
  active code at a time). A code only authorises creating an access request —
  the PC owner still approves it and picks permissions. Pairing codes work
  instead of the password, never as a device key.
- **Permissions (scopes)** are checked on every route: `view`, `send`, `models`,
  `admin`, `userFiles`, `hostFiles`. Missing scope → `403 insufficient_scope`.
  A device can always revoke itself (`/api/auth/revoke-self`) or report that it
  went offline (`/api/auth/disconnect`); the latter never grants anything — it
  only stops the device from counting as an active remote user and ends its
  SSE streams. A session-only device is removed on disconnect; a remembered
  device keeps its key until revoked.
- **Rate limits.** 8 wrong passwords in 10 minutes lock the password endpoint
  for 5 minutes; 10 wrong pairing codes in 5 minutes lock the pairing endpoint;
  silent sign-in failures are limited separately (120 per IP in 5 minutes).
  All answer `429 too_many_attempts`.
- **Lifetime.** Pending access requests expire after 5 minutes; session devices
  after 24 hours or a gateway restart. Approving a remembered device again from
  the same phone replaces its old record.
- **Audit log.** Security events (login approved / rate limited, password and
  pairing-code rejections, access request created / approved / denied, device
  disconnected / revoked, overlay Stop / Revoke access decisions, master-key
  rotation) are
  appended to `~/.pocketharness/audit.jsonl` (truncated when it grows past
  512 KB; last 200 events kept in memory). Secrets are never written there.
  Read them on the admin page (**Security log**) or with `--list-audit [n]`.
- **Local pages.** `/admin`, `/connections` and `/pair` are served on loopback
  only. `/api/admin/*` allows a loopback request with `X-PocketHarness-Admin: 1`,
  the master token, or a device with the `admin` scope.
- **LAN discovery** (UDP on the HTTP port) answers only with hostname, harness
  id, version, TLS flag and local addresses — the same data the phone gets from
  `/api/auth/info`. Disable it with `--no-discovery` or `"discovery": false` in
  `config.json`.
- **Network exposure.** By default the gateway binds `127.0.0.1` plus separate
  listeners on the Tailscale address and the Wi-Fi/LAN address (switchable in
  the Connections window). Do not expose port 8787 to the public internet.
  Without `--tls-cert/--tls-key` the gateway speaks plain HTTP: inside Tailscale
  the tunnel encrypts traffic, on untrusted Wi-Fi use TLS (the gateway's own
  certificate pair or a TLS-terminating reverse proxy) or Tailscale. A
  self-signed certificate is rejected by Android unless its CA is installed.
- **Response hardening.** `X-Content-Type-Options: nosniff`,
  `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer`, `Permissions-Policy`
  on responses; a Content-Security-Policy with `frame-ancestors 'none'` on the
  local HTML pages.
- **Host files.** `hostFiles` lets a device list folders and attach files on
  the PC only inside the allowed roots (home, Desktop, Documents, Downloads,
  Pictures and Windows drives by default; narrow with
  `POCKETHARNESS_HOST_ROOTS`). Paths are resolved and symlinks followed before
  the containment check; hidden entries are not listed; files over 25 MB are
  refused; contents are never sent to the phone — they are read into the
  harness composer only when a prompt with that attachment is sent. `userFiles`
  uploads live in `~/.pocketharness/uploads` (25 MB per file, cleaned after 7
  days).
- **Bionic adapter.** It opens the harness database read-only and drives the
  harness UI over a loopback CDP port. Anyone who can reach that CDP port can
  control the harness, so keep it bound to `127.0.0.1`.
- **`eval` control action** (`admin` scope) runs JavaScript inside the Bionic
  renderer and is a debugging helper; grant the `admin` scope to trusted
  devices only.
- **In-app updates** come from the GitHub Releases feed over HTTPS and are
  handed to Android's package installer, which refuses an APK signed with a
  different key — an update installs only over a build signed with the same key.
