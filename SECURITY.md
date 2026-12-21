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

- All `/api/*` routes except `/api/auth/info`, `/api/auth/request` and
  `/api/auth/poll` require a bearer token: the master token (stored in
  `~/.pocketharness/config.json`) or a per-device token (`phd_…`) issued only
  after the PC owner approves a request.
- Device tokens are stored as SHA-256 hashes in `~/.pocketharness/access.json`.
  The remote-control password is stored as a scrypt hash.
- Permissions are checked on every route: `view`, `send`, `models`, `admin`.
- Pending access requests expire after 5 minutes; non-remembered device tokens
  expire after 24 hours or a gateway restart; password attempts are rate-limited.
- The admin page `/admin` is served on loopback only. `/api/admin/*` allows a
  loopback request with `X-PocketHarness-Admin: 1`, the master token, or a
  device with the `admin` scope.
- The gateway listens on `0.0.0.0:8787` by default and speaks HTTP without TLS.
  Run it on your home network or inside a VPN (for example Tailscale); do not
  expose port 8787 to the public internet without a TLS-terminating reverse
  proxy of your own.
- The Bionic adapter opens the harness database read-only and drives the
  harness UI over a loopback CDP port. Anyone who can reach that CDP port can
  control the harness, so keep it bound to `127.0.0.1`.
- The `eval` control action (`admin` scope) runs JavaScript inside the Bionic
  renderer and is a debugging helper; grant the `admin` scope to trusted
  devices only.
