# Changelog

All notable changes to PocketHarness are recorded here. Versions follow the
app `versionName` in `pubspec.yaml`; the gateway reports the same version from
`/api/health`.

## Unreleased

- **Update indicator and automatic startup check**: the app now checks GitHub
  Releases once on every launch (in the background, not skipped because of the
  previous check timestamp). When a newer release exists, **Check for updates**
  in the Home/Session sidebar and in the connect screen hosts drawer under
  **Add host** turns into **Update available** (accent icon, text and dot; the
  new and installed versions are shown in the subtitle). Home also shows the
  **Update available** banner. Manual checks refresh the same shared state; a
  network error keeps an already found update visible.

## 2.0.0

### Security

- **One-time pairing codes** (`/pair`, loopback only): a new pairing page shows
  a QR code with the gateway address and a random 8-character code (5 minutes,
  single use, auto-refresh). The phone sends `pairCode` instead of the password
  to create an access request; the PC owner still approves it. 10 wrong codes
  in 5 minutes lock the endpoint.
- **Rate limiting** for silent sign-in (`POST /api/auth/login`): 120 failed
  attempts per IP in 5 minutes → `429 too_many_attempts` with `Retry-After`.
- **Security audit log**: JSONL file `~/.pocketharness/audit.jsonl` (no
  secrets) recording logins, password/pairing-code rejections, access requests,
  approvals/denials, revocations, overlay Stop / Revoke access decisions and
  master-key rotations. Admin page **Security log** section and
  `--list-audit [n]` on the console.
- **Master key rotation**: `node bridge/bridge.mjs --rotate-master-key`
  (takes effect after a gateway restart; every remembered device must be
  approved again).
- **Optional HTTPS**: `--tls-cert <pem> --tls-key <pem>` (TLS 1.2+); the QR
  code carries `tls=1` and the app accepts `https://host:port`.
- **Hardening headers** on every response (`X-Content-Type-Options`,
  `X-Frame-Options`, `Referrer-Policy`, `Permissions-Policy`) and a CSP on the
  local pages.
- **Prompt disconnect**: *Disconnect* on the phone calls
  `POST /api/auth/disconnect` and closes the app's SSE stream. The PC stops
  counting the device as active at once, so the *Remote control* overlay is
  repainted immediately instead of lingering for up to 60 s. A remembered
  device stays remembered; a session-only device is removed for good. Losing
  the last SSE stream (app closed, network gone) also clears activity right
  away. The Connections window's **Access…** / **Pair…** buttons now open in
  the same tab.

### Pairing, discovery and mobile UX

- **Scan QR code** on the connect screen (`mobile_scanner`): fills the address
  and uses the one-time code instead of the password; a clear message is shown
  when the code is wrong or expired, and the password field returns.
- **Find hosts on Wi-Fi**: UDP LAN discovery on the gateway port
  (`--no-discovery` / `"discovery": false` to turn it off). Found PCs show
  name, address, harness and version; tap to connect or **+** to save to Quick
  connect.
- **Session UX**: per-session composer drafts (persisted), an **N new messages
  / Jump to latest** pill when you scroll up while the agent is writing, and
  long-press to copy a user message or an assistant answer.

### Harness adapters

- **`claude`** — Claude Code CLI (`claude -p --output-format stream-json
  --verbose`): reasoning, text, tool calls with results, model aliases
  (`sonnet`, `opus`, `haiku`), conversation resume (`--resume`), permission
  modes. Options: `--claude-command`, `--claude-cwd`, `--claude-model`,
  `--claude-permission-mode`, `--claude-timeout`.
- **`codex`** — OpenAI Codex CLI (`codex exec --json`, `codex exec resume`):
  reasoning, messages, shell commands with output, file changes, resume.
  Options: `--codex-command`, `--codex-cwd`, `--codex-model`, `--codex-timeout`.
- Shared CLI runner `bridge/adapters/agentcli.mjs` (process per prompt, JSONL
  event parsing, blocks, Stop kills the whole process tree — `taskkill /T` on
  Windows, a process group on Linux/macOS — and local chat store in
  `~/.pocketharness/adapters/<id>.json`).

### Open source and docs

- Short connection guide for any harness: [docs/GUIDE.md](docs/GUIDE.md) and
  [docs/GUIDE.ru.md](docs/GUIDE.ru.md).
- `CONTRIBUTING.md`, issue templates, pull-request template and a manual /
  tag-driven release workflow (`.github/workflows/release.yml`).
- Updated `README.md`, `README.ru.md`, `SECURITY.md`.

### Upgrade note

- **Coming from 1.9.0 or older, install 2.0.0 fresh.** Android refuses to
  install 2.0.0 on top of 1.9.0 through the in-app updater or the package
  installer: the update fails with the “conflicts with another package” error
  (the new APK conflicts with the older copy of itself). Uninstall the old
  PocketHarness first, then install the 2.0.0 APK. Uninstalling clears local
  app data, so the phone will have to request access on the PC again
  (remote-control password + approval).

## 1.9.0

- Remote-control overlay in the harness window (collapsible to a `!` square,
  **Stop** disconnects the remote user immediately, **Revoke access?** for
  remembered devices).
- Connections window: Tailscale / Wi-Fi switches with live `IP:port` and a
  numbered checklist of conditions.
- Voice input diagnostics for `error_permission`.
- Setting **Auto-reconnect after Stop on the PC** (off by default).
- Branding: PocketHarness logo, app icon, wide lockup.

## 1.8.0

- Live SSE updates (`/api/events`) with polling fallback.
- Collapsible work-trace groups (`Worked for 12s`, `Called N tools`).

## 1.7.0

- Host and user attachment storages with separate permissions.
- Session images loaded through the gateway.
- Usage limits sheet (Billing style).

## Earlier

- 1.6.0 — slash commands (`/`), `/compact` and other built-in commands.
- 1.5.0 — passwordless remembered devices, device keys derived from the
  master key, Stop / Revoke access flow.
- 1.4.0 — in-app updates from GitHub Releases.
- 1.3.0 — send queue panel (send now, edit, remove), attachments, shell mode
  control, voice input.
- 1.2.0 — quick-connect hosts and hosts drawer.
- 1.1.0 — IP:port connect screen without `http://`.
- 1.0.0 — first release: sessions, transcript, composer, model picker.
