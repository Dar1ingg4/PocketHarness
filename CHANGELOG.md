# Changelog

All notable changes to PocketHarness are recorded here. Versions follow the
app `versionName` in `pubspec.yaml`; the gateway reports the same version from
`/api/health`.

## 2.7.1

### Fixed

- **Update button on the connect screen did nothing.** The "Update available"
  row in the swipe menu captured the drawer builder's `BuildContext`, which is
  unmounted as soon as the drawer closes; `runUpdateCheck` then bailed out at
  `context.mounted` and no dialog appeared. It now uses the screen's own
  context, so the update dialog and download flow open from the connect screen
  just like from the chat list.

### Desktop — macOS portable build

- **`PocketHarness-<version>-macos.zip`** (unzip → `PocketHarness.app`) is now
  built and attached to the release. The v2.7.0 run never started the macOS
  job (the runner stayed queued until GitHub cancelled it), so 2.7.1 brings it
  back together with the fixes the app needs to work on a Mac: the generated
  runner uses the `dev.pocketharness` bundle id, its Release entitlements drop
  the App Sandbox and allow incoming and outgoing connections
  (`network.client` / `network.server`) so host mode can spawn `node`, listen
  on a port and talk over Wi-Fi and Tailscale, and `Info.plist` carries
  `NSLocalNetworkUsageDescription` plus the display name `PocketHarness`. The
  archive is ad-hoc signed, not notarised — first launch via right-click →
  Open or `xattr -dr com.apple.quarantine PocketHarness.app`. README (EN/RU)
  gained a "Desktop app on macOS and Linux" section.

## 2.7.0

### Obtainium badge and catalog entry

- **"Get it on Obtainium" badge** in the READMEs (top badge row and the
  *Phone — install the app* section) and on the landing page (step 2 and the
  download block). It is a redirect deep link
  (`apps.obtainium.imranr.dev/redirect?r=obtainium://app/…`) that opens
  Obtainium with PocketHarness ready to add, or shows how to get Obtainium when
  it is not installed. Badge image: `docs/assets/obtainium-badge.png`
  (trimmed Obtainium badge, 564×168, shown at 161×48).
- **Catalog config** `store/obtainium/dev.pocketharness.app.json` for the
  crowdsourced directory at apps.obtainium.imranr.dev (simple GitHub source,
  icon from `store/play/icon-512.png`, categories automation / utilities /
  research_and_development, English description), with
  `store/obtainium/README.md` explaining where the file goes, the directory
  rules (100 stars, an 8-month-old repository — not met yet) and a ready
  issue/PR text.

### Multi-host — several PCs at once

- **Staying connected to several PCs.** Signing in to another PC from the
  menu (**Change host / add host**) no longer drops the previous one: the
  hub in `lib/host_hub.dart` keeps every signed-in PC alive with its own
  client, event stream, notifications and folder state. `HostRoot`
  (`lib/screens/host_root.dart`) swaps the chat list when another PC is
  chosen in **Quick connect** (connected PCs get a cloud icon and
  "Connected", the active one a green check); **Back** from the connect
  screen returns to the current PC, and **Disconnect** drops only the PC you
  are on.
- **Notifications follow the PC.** Every notification payload carries its
  host, so tapping a notification or its Stop action goes to the right PC
  (`lib/notification_center.dart` keeps a registry of centres). The
  foreground-service notification is shared: `PocketHarness · 2 PCs` with
  one status line per PC.
- **Unchanged single-host behaviour** for a standalone client (outside the
  hub) — the existing tests still cover it.

### Offline outbox

- **A message written without a connection is not lost.** When the chat
  cannot reach the PC (no Wi-Fi/Tailscale, the gateway is down), pressing
  Send puts the message — attachments included — into a local outbox on the
  phone (`lib/outbox.dart`) shown as a **Waiting for connection** panel above
  the composer (`lib/widgets/outbox_panel.dart`); a message can be removed
  before it goes out. The moment the session is back online the outbox is
  flushed automatically. `ControlResult.network` marks the failures that mean
  "PC unreachable" (as opposed to a refused action).

### Approvals for every CLI harness

- **Phone approvals in all seven CLI adapters.** Claude Code and Codex CLI
  were the first two; now DeepSeek Harness (`approval/request` plugin),
  Google Antigravity (`PreToolUse` hook), Gemini CLI (`BeforeTool` gate
  hook), Qwen Code (`PermissionRequest` hook) and OpenCode (`permission.ask`
  plugin) also ask the phone before a tool call. The shared pieces are
  `bridge/approval-gate-hook.mjs` and `bridge/approval-hook.mjs`;
  `bridge/plugins/{dsh-approval.mjs,opencode-approval.js}`; every one of the
  seven adapters reports the `approvals` capability and shows it in its
  `dataInfo`. The generic `cli` command has no approval channel.
- **Opting out** — `--no-dsh-approvals`, `--no-agy-approvals`,
  `--no-gemini-approvals`, `--no-qwen-approvals`, `--no-opencode-approvals`
  (and `POCKETHARNESS_<ID>_APPROVALS=0`) alongside the existing Claude and
  Codex flags.
- **Tests:** `bridge/test/approvals-all.test.mjs`.

### OpenAI-compatible adapter: queue and attachments

- The OpenAI-compatible endpoint (`--harness openai`) is no longer plain
  chat: it accepts **attachments** (images are sent as vision content) and
  keeps the same **queue** as the other adapters — send now, steer, edit,
  reorder — and advertises `queue`, `attachments` and `files` in its
  capabilities. Covered in `bridge/test/adapters.test.mjs` and
  `bridge/test/features.test.mjs`.

### Usage limits for Claude Code and Codex CLI

- **Billing-style limits outside Bionic.** `bridge/usage.mjs` reads the
  account usage windows of the Claude Code login (5-hour and weekly) and the
  Codex CLI login and exposes them through `GET /api/control/billing` with
  the same shape the app already draws for the Bionic billing tab. The
  limits sheet now works on Claude Code and Codex CLI too. Test:
  `bridge/test/usage.test.mjs`.

### Export chat

- **Gateway:** `GET /api/projects/:pid/sessions/:sid/export?format=md|json`
  (`bridge/export.mjs`, `view` scope). Markdown is the readable transcript —
  answers, reasoning, tool calls, diffs and errors; JSON is a self-contained
  bundle (`pocketharness-export` v1) for backup. The whole chat is paginated
  through `nextOlder` with a loop guard; the response carries a
  `Content-Disposition` file name and is gzip-compressed above 1 KB. Test:
  `bridge/test/export.test.mjs`.
- **App:** `ApiClient.exportSession()` and a share menu in the session app
  bar (**Export as Markdown** / **Export as JSON**). On Android the file is
  written to the cache and sent through the system share sheet
  (`NativePlatform.shareDocument` → `MainActivity.kt`, `FileProvider`); when
  no share target exists the text goes to the clipboard. Tests:
  `bridge/test/export.test.mjs`, `test/export_chat_test.dart`.

### HTTPS with a self-signed certificate (TOFU)

- **Trust on first use instead of "install the CA".** When the gateway
  serves HTTPS with a certificate Android does not know, sign-in fails the
  handshake and the app shows the certificate's SHA-256 fingerprint (plus the
  origin) to compare with the `TLS certificate SHA-256: …` line the gateway
  prints at startup; **Trust and connect** pins it per origin in
  `tls_pins_v1` (`lib/tls_pins.dart`). A later certificate that does not
  match is refused. The same pinned HTTP client loads chat images
  (`TrustedNetworkImage`), so images keep working over self-signed HTTPS.
  Tests: `test/tls_pins_test.dart` (including a real self-signed TLS server).
- The gateway prints the certificate fingerprint at startup and mentions it
  in `--help`.

### Device details and master-key age

- **Access page:** each device now shows when it was approved, the IP it was
  approved from and when it was last seen (`createdIp` / `lastSeenIp` from
  `bridge/auth.mjs`).
- **Security page:** a card shows when the master key was created and last
  rotated (`masterKeyCreatedAt` / `masterKeyRotatedAt` in
  `/api/admin/overview`) and warns that rotation is recommended after 180
  days, with the exact `--rotate-master-key` command. Test:
  `bridge/test/device-info.test.mjs`.

### Desktop app: self-update, Linux and macOS builds, Docker gateway

- **Updates inside the desktop app.** `lib/desktop/desktop_updater.dart`
  checks GitHub Releases, downloads the asset and, on Windows, runs the
  installer silently while the app exits; on other platforms it reveals the
  downloaded archive. Overview shows an *Update available* banner and
  **Settings → Updates** has **Check for updates** and **Download and
  install**.
- **Release workflow:** a portable Linux `.tar.gz`, a macOS `.zip`, and a
  `ghcr.io` Docker image of the gateway (`Dockerfile`, `docker-compose.yml`,
  documented in the README).
- **Harness catalogue** on the Harnesses page follows the adapters: new
  capabilities (approvals everywhere, DeepSeek shell modes, queue on the
  OpenAI adapter) and updated descriptions.

### DeepSeek Harness: model, effort and shell modes

- `--dsh-model`, `--dsh-models`, `--dsh-effort` and `--dsh-effort-levels`
  choose the default model and reasoning effort and the lists shown in the
  app picker; the shell-mode sheet maps the four policies onto DeepSeek's
  permission presets (`DEEPSEEK_SHELL_MODES`).

### Clickable links and the file tab

- **Clickable links in the chat.** Web links (`http`, `https`, `mailto`, `tel`
  and other schemes) open in the system browser only after a warning dialog
  that shows the full address. Links to files — `file://` URIs, Windows and
  POSIX paths, paths relative to the chat's working folder and gateway file
  links (`/api/projects/:pid/files/:key`) — open in a bottom **file tab**:
  text and code with syntax highlighting (the first 128 KB of larger files),
  images with pinch-to-zoom, a short notice for binaries. **Minimize**, a tap
  outside or a swipe down turns the tab into a thin strip under the composer —
  tap the strip to bring the file back, ✕ to close it for good.
- **Gateway: host file preview API.** `GET /api/host-files/read?path=&base=`
  returns a capped text preview (128 KB) or just the kind, size and type of an
  image or binary file; `GET /api/host-files/raw?path=&base=` streams raster
  images. Both need the `hostFiles` scope and stay inside the shared PC roots;
  `base` resolves relative paths from chat links against the chat's working
  folder. Host paths now also accept `~`.
- New strings translated into all 14 languages (links, file tab, offline
  outbox, export, TLS trust dialog, desktop updates, master key, multi-host
  status).

## 2.6.0

### CLI harnesses at Bionic parity

- **Projects, chat moves and project creation for every CLI harness.** Claude,
  Codex, DeepSeek Harness, Antigravity, Gemini, Qwen, OpenCode and the generic
  CLI now treat projects as folders on the PC: **New project** takes a name and
  an optional working folder (an empty field means the gateway's folder) and
  **Move** moves a chat between projects with the same sheet as with Bionic —
  the chat keeps its id. A move to another folder starts a fresh CLI session
  and puts a short digest of the previous conversation in front of the next
  prompt, so the agent does not lose the thread when the working directory
  changes; another project with the same folder keeps resuming as before.
- **Shell approval modes where the CLI has them.** The shell-mode sheet works
  with Claude Code (`--permission-mode`: off → plan, manualReview → default,
  autoReview → acceptEdits, allowAll → bypassPermissions), Codex
  (`--sandbox` / `-a`: off → read-only, manualReview → workspace-write +
  on-request, autoReview → the CLI default, allowAll → danger-full-access +
  never), Antigravity (`--mode` / `--dangerously-skip-permissions`), Gemini
  and Qwen (`--approval-mode`: off → plan, manualReview → default, autoReview
  → auto_edit, allowAll → yolo). DeepSeek Harness, OpenCode and the generic
  CLI do not claim `shellMode` — there is no reliable flag to map it onto.
- **Slash commands everywhere except the OpenAI-compatible API.** `/` opens
  the command list with `/compact` and `/rename`; Claude Code also reports its
  own headless commands (`/clear`, `/context`, `/usage`, `/init`, `/review`,
  `/security-review`, `/mcp`, `/doctor`), read live from the CLI's `init`
  event. `/compact` runs as Claude's own headless command and as gateway
  summarisation for the other CLIs (a digest goes into the next prompt and a
  new CLI session starts; the summary itself is not added to the transcript).
  `/rename <new name>` works locally for every harness. **Auto-compact** now
  works with the CLI harnesses too, and the command toast says "command sent"
  instead of naming one harness.
- **Images from tool results** in CLI transcripts are stored in the session's
  media folder and served through `/api/projects/:pid/files/:key`, so they open
  in the image viewer like in Bionic and keep working after a chat is moved.
- **Open from the phone** (`POST /api/control/open`) is available for all CLI
  harnesses; the session metadata now carries the working folder.
- **What stays harness-specific:** usage limits (`billing`) and `eval` remain
  Bionic-only; approval cards stay with Claude Code and Codex CLI
  (`PermissionRequest` hooks); the OpenAI-compatible adapter is unchanged
  (plain chat, no queue, projects or slash commands).
- **Desktop app:** the harness catalogue on the Harnesses page shows the new
  capabilities, descriptions and flags.
- **Docs:** README and the setup guide (EN/RU) have the new adapter table,
  options and honest limits; the Gemini/Qwen/DeepSeek/Antigravity sections
  lost their broken double-spaced formatting.
- **Tests:** `bridge/test/parity.test.mjs` covers Claude, Codex and the generic
  CLI paths — projects, moves with the handoff digest, shell modes, slash
  commands, `/compact`, images and `open`.

### Startup

- **No automatic connection at app start.** Launching the app no longer signs
  in to the last PC by itself and the phone-host role no longer starts hosting
  by itself. The connect screen opens with the last host filled in (both
  roles); the sign-in — silent for a remembered device — starts only when the
  user taps **Connect**. The "stopped on the PC" notice is still shown there
  after a Stop.
- **README**: adapters table and `--harness` list updated for all ten
  adapters (plus `auto`), installer download, `--demo`, CLI approvals and the
  new startup behaviour.

### Phone host

- **Stopping host mode now ends screen sharing.** Stop hosting, Change role,
  Stop / Revoke on the PC, a replaced connection, a revoked or forbidden
  device and leaving the screen all stop the media-projection foreground
  service as well: the screen is no longer captured and the "Screen is
  available to your PC" notification disappears instead of staying in the
  shade after hosting is gone.

### Sessions & notifications

- **Session polling for CLI adapters.** Adapters without a file watcher
  (CLI, OpenAI-compatible servers) are now polled once a second, so
  `sessions.changed` fires when a run finishes: the "Agent finished"
  notification arrives while the app is in the background and the chat list
  refreshes live.

### Play Store assets

- **Screenshots and FGS videos.** Six phone screenshots in English and
  Russian (`store/play/screenshots/{en,ru}/`, 1080×2400; smaller copies for
  the READMEs in `docs/screenshots/`) and two screen recordings for the
  Google Play foreground-service declarations (`store/play/videos/`, kept out
  of git). `docs/play/GOOGLE_PLAY.md` now covers the FGS forms and the video
  links.

### Bionic CDP

- **Waiting for Bionic's window.** `CdpClient._connect` now polls `/json` for
  up to 4 seconds while the debug port answers without a `page` target
  (Bionic is still opening its window) instead of failing on the first empty
  list. The error now says what to check: no open Bionic window, or another
  program on the port. `scripts/bionic-debug.ps1` counts page targets too: it
  reports `ready` only when a window is open, treats a port that answers
  without one as needing a restart (`needs_restart`, `reason: no_page`) and
  says so in the start timeout. Tests: `bridge/test/cdp.test.mjs`.

### Docs

- **README badges** — CI status, latest release, MIT licence, platforms and
  the PC requirements (Windows desktop app plus Node.js gateway) now sit at
  the top of `README.md` and `README.ru.md`; the quick start leads with the
  desktop app and keeps `node bridge/bridge.mjs` as the CLI path.
- **Landing page** — `docs/index.html` is served at
  `https://dar1ingg4.github.io/PocketHarness/` (GitHub Pages; linked from the
  README badges): hero with a real session screenshot, the feature
  list beside the demo GIF, phone-as-host band, the ten harness adapters,
  setup steps, access model and download links, in the app palette
  (`docs/assets/*.webp`, `og.png`, favicon, motion off under
  `prefers-reduced-motion`).
- **Demo GIF** — `docs/screenshots/demo.gif` (360×800, 11 s): chat list → a
  session answer with a code block → typing a task on the phone → the agent's
  reply. Shown at the top of the Screenshots section in both READMEs.
- **Guide covers the desktop app** — `docs/GUIDE.md` / `docs/GUIDE.ru.md` now
  lead with the desktop app: install the Windows app and press *Start gateway*;
  the password, the one-time code and the connections checklist live on the
  Security, Pairing and Connections pages (the browser pages stay as the
  terminal path), and the approval step shows the Access page. The
  troubleshooting list adds the desktop messages (gateway stopped, folder not
  found, node not found).
- **Desktop app screenshots** — Overview, Connections (both variants active and
  the firewall checklist with red crosses and *Allow in Windows Firewall*),
  Pairing, Access, Security and Logs in `docs/screenshots/desktop/{en,ru}/`,
  rendered from a demo gateway with sample data (host `studio-pc`, port 8788)
  so no real PC, network or device data is shown. Both READMEs get a desktop
  screenshot table and the landing page shows the Overview under the setup
  steps.

## 2.5.0

### Approvals on the phone for Claude Code & Codex CLI

- **Remote approvals for CLI harnesses**: Claude Code and Codex CLI runs now
  forward their permission prompts to the phone through their
  `PermissionRequest` hook, so Allow / Deny work for them like they do for
  Bionic. Claude gets a per-run `--settings <gateway data dir>/claude-approval-hooks.json`
  (the user's own `~/.claude/settings.json` is never touched); Codex gets
  `-c hooks.PermissionRequest=[...] --dangerously-bypass-hook-trust -a on-request`
  when `codex exec --help` advertises hook support (otherwise approvals simply
  stay off). The shared hook script `bridge/approval-hook.mjs` posts the tool
  request to the loopback-only `POST /api/internal/approval` endpoint, which
  is guarded by a per-process random token and keeps the hook waiting until
  the phone answers through the existing `POST /api/control/answer`
  (`approvals` capability). Sessions waiting for an answer show the
  `awaiting_approval` state; stopping the run, flushing the queue or closing
  the gateway releases the waiting hook, and any error fails closed (deny).
  Interactive tools (`AskUserQuestion`, `ExitPlanMode`) are denied right away.
  `--no-claude-approvals` / `--no-codex-approvals` (or
  `POCKETHARNESS_CLAUDE_APPROVALS=0` / `POCKETHARNESS_CODEX_APPROVALS=0`)
  turn the hooks off; the desktop harness catalogue lists `approvals` for both.

### Thank the author (voluntary support)

- **Thank the author** at the bottom of the left swipe menu on the connect
  screen and on the home / session screens: a sheet with the voluntary support
  channels and the free ways to help — star the repository on GitHub, open an
  issue, or copy the project link (*Tell a friend*, copies
  `https://github.com/Dar1ingg4/PocketHarness`). Donation channels come from
  `docs/support.json` in the repository and are read every time the sheet
  opens (4 s timeout, offline falls back to the built-in list), so a platform
  can be added or changed without an app release. Icons: favorite, star, card,
  crypto, coffee, telegram, bolt. Links open in the system browser
  (`url_launcher`).
- New UI strings are translated into all 14 languages.

### Desktop app (Windows) & Bionic debug launch

- **PocketHarness Desktop**: the Flutter project now builds a native Windows
  application (`flutter build windows`) — the PC control room for the gateway.
  Sidebar with the brand lockup, live gateway status and pages: **Overview**
  (pending access requests with Allow / Deny / Remember this device, stats,
  gateway card with version, host, harness, port, PID, started at, Restart and
  Stop, phone-as-host card), **Connections** (Tailscale / Wi-Fi switches, live
  `IP:PORT`, numbered conditions with green checks and red crosses, one-click
  *Allow in Windows Firewall*), **Pairing** (one-time code with countdown, QR,
  addresses, copy address / copy pairing link), **Access** (devices with
  Remembered / Session pills, permission editor with presets and dirty-state
  Save, Revoke access), **Security** (set or remove the remote-control
  password), **Harnesses**, **Logs** (gateway output + security audit),
  **Settings**. The app starts and stops the gateway itself
  (`node bridge/bridge.mjs`), adopts a gateway that is already running, and
  remembers the folder, port, harness, extra args and CDP port.
- **Harnesses page**: the LM Studio Bionic card shows the CDP status (online /
  running without CDP / offline) and can restart Bionic with the DevTools port
  through `scripts/bionic-debug.ps1`; the other adapters (Claude Code, Codex,
  DeepSeek Harness, Antigravity, Gemini, Qwen, OpenCode, OpenAI-compatible
  server, generic CLI) get an install probe, a one-click **Debug launch** that
  opens a terminal with the right debug command and environment
  (`claude --debug`, `RUST_LOG=debug codex`, ...) and *Use with gateway*.
  Harness descriptions are localized in all 15 interface languages.
- **Customization on the desktop**: the same themes (system / light / dark /
  custom with live preview), AMOLED black, accent colour with a custom palette
  slot, text colour with a custom slot, text scale and languages as on the
  phone. The wide logo now rebuilds with the theme and sits on a dark brand
  plate in the light theme.
- **Windows autostart**: a switch in Settings writes the per-user Run entry
  `PocketHarness` pointing to the desktop executable.
- **`scripts/bionic-debug.ps1`** (used by `scripts/start-bionic-debug.cmd`):
  checks `http://127.0.0.1:<port>/json/version`, releases the port when a
  stale `adb.exe` inherited it (`adb kill-server`), detects a Bionic instance
  running without CDP and offers a restart (`-Restart` for unattended runs),
  launches `Bionic.exe --remote-debugging-port=<port>` and waits until CDP
  answers. `-Json` prints one machine-readable line (`ready`, `needs_restart`,
  `cancelled`, `port_busy`, `exe_not_found`, `timeout`, `error`); exit codes
  0 / 2 / 3 / 4 / 5 / 1. Fixes the phone message that port 9222 is not active
  when the debug command actually started Bionic without CDP.
- **Dependencies**: `qr_flutter` for the pairing QR code; tests
  `test/desktop_core_test.dart` and `test/desktop_ui_test.dart`.

### Move chats between projects & create projects (Bionic)

- **Move to project…** in the chat swipe-left sheet (now subtitled *Rename ·
  Move · Remove*): picks a destination project on the PC and moves the chat
  there through Bionic's own `moveSessionToProject` RPC (capability
  `moveSession`, `send` scope). The current project is never offered and
  `default-project-identifier` is never a destination; **No Project** can be
  chosen to move a chat out of a named project. Since Bionic
  copies the chat under a **new** session id, the phone carries the chat's pin,
  custom title, mute, unsent draft and auto-compact setting over to the new
  project/session key. If the harness keeps the original chat in the source
  project, the snackbar says so (*Moved to “Work”, but the original chat stayed
  in “No Project”*). **Move to project → New project…** creates a project and
  moves the chat into it in one go.
- **Create projects:** the **Projects** section header gets a **New project**
  button (and the empty state a **New project** text button) when the harness
  reports the `createProject` capability. The dialog asks for a project name
  and an optional working directory (empty lets the harness create the folder);
  validation errors and the harness's own explanation (for example a missing
  folder) are shown right in the dialog. The new project is expanded and shown
  in the list immediately.
- **Gateway:** `POST /api/control/move_session` and
  `POST /api/control/create_project` (`send` scope, capabilities `moveSession` /
  `createProject`; other adapters answer `not_supported`). Move waits for the
  new session to appear in the target project and the old one to leave the
  source (SQLite watcher), then reports `{ok, moved, sessionId, sourceRetained,
  verified}`; create waits for `project.json` and returns the project summary.
- **Multi-window Bionic:** when creating a project opens a second Bionic window,
  the CDP client now probes pages and keeps driving the **workspace** window
  (the one with the session sidebar), instead of whichever window Chromium
  happens to list first. While a workspace window stays open it is kept without
  re-probing. Project folders without `project.json` (leftovers of a partial
  deletion) are hidden from the project list.
- New UI strings are translated into all 14 languages.

## 2.4.0

### Phone as a host (reverse control)

- **Role picker on first launch:** the app asks whether this phone is a *user*
  (**Control my PC**) or a *host* (**Use this phone from my PC**). The role is
  saved and can be changed later from the Connect screen (**Change role** in
  the swipe menu / host banner), the Host screen and the app menu.
- **Host mode on Android:** the phone dials the gateway over WebSocket
  (`GET /api/host/ws`, a separate `host` permission) and answers commands:
  `status`, `screenshot` (JPEG via MediaProjection foreground service),
  `ui_dump`, `tap`, `tap_text`, `long_press`, `swipe`, `type`, `key` (back,
  home, recents, notifications, quick settings — Accessibility service),
  `shell` (as the app's uid inside its own sandbox) and `open_app`.
- **Host screen:** connection state, device card, permission cards (Screen
  capture with Android's consent dialog, Accessibility with a shortcut to
  Android settings, Shell), the list of recent commands from the PC, Stop
  hosting / Reconnect, Change role. The first visit shows a pop-up explaining
  why each permission is needed; nothing is shared until hosting starts.
- **Android 13+ restricted settings:** until Accessibility is on, the Host
  screen shows a hint with an **App info** button (*App info → ⋮ → Allow
  restricted settings*), because Android blocks the Accessibility switch for
  apps installed from an APK.
- **PC side:** host registry and loopback-only admin API (`GET /api/admin/host`,
  `POST /api/admin/host/command`, `POST /api/admin/host/disconnect`); one host
  at a time (a newer connection replaces the old one, close code 4000).
  Disconnect / overlay Stop / Revoke close the phone's socket with code 4001;
  the phone shows *Stopped on the PC* and does **not** reconnect on its own
  (tap Reconnect to host again).
- **MCP server** `bridge/mcp.mjs` (stdio JSON-RPC 2.0, zero dependencies) for
  any MCP-capable harness: `phone_status`, `phone_screenshot`, `phone_ui`,
  `phone_tap`, `phone_tap_text`, `phone_long_press`, `phone_swipe`,
  `phone_type`, `phone_key`, `phone_shell`, `phone_open_app`; `--status` prints
  the host status, `--gateway` / `--port` / `--host` select the gateway.
- **Access control & admin page:** new `host` scope (in requests created with
  `want: "host"`, pre-ticked in the admin page and tagged *Host mode*; part of
  the *Full* preset). Security events `host.connected` / `host.disconnected`.
  Guide: `docs/phone-host.md`, `docs/phone-host.ru.md`.
- New UI strings are translated into all 14 languages.

### In-app updates

- **Periodic update check:** while the app is running it now asks GitHub
  Releases **every 4 hours** in addition to the check on app start and the
  refresh when a menu opens. The same **Settings → Updates** switch (now
  labelled **Check for updates automatically**, the subtitle mentions the
  4-hour interval) turns all automatic checks off and back on without a
  restart; the manual **Check for updates** button still works either way.

### Fixes

- Buttons placed in a row on the Host screen no longer force an infinite width
  with the app button theme (`minimumSize: Size.fromHeight(...)`), which used
  to abort layout of the whole Host screen on a real device.
- `HostService.stop()` no longer waits for the socket/subscription teardown,
  so switching roles or stopping hosting is immediate even when the peer is
  gone.

## 2.3.0

### Harnesses

- **New adapters:** **DeepSeek Harness CLI** (`--harness deepseek`, `dsh --profile
  headless --json`), **Google Antigravity CLI** (`--harness antigravity`, `agy
  --input-format stream-json`), **Gemini CLI** (`--harness gemini`), **Qwen
  Code CLI** (`--harness qwen`) and **OpenCode CLI** (`--harness opencode`).
  Each streams reasoning, text, tool calls with results, usage and turn
  duration into the transcript, resumes the CLI session on follow-up prompts,
  supports the send queue, phone/host attachments and Stop; model lists come
  from `agy models` / `opencode models` (Antigravity refreshes them lazily),
  reasoning levels from `--agy-effort`.
- **Auto-detect on the PC:** `--harness auto` (env `POCKETHARNESS_HARNESS=auto`)
  picks an adapter on its own — an explicitly configured CLI command, Bionic
  data (`--bionic-home`), the first CLI on PATH (`claude`, `codex`, `dsh`, `agy`,
  `gemini`, `qwen`, `opencode`) or a local OpenAI-compatible server
  (`127.0.0.1:1234` / `:11434`). The gateway logs `[auto] harness: <id> —
  <reason>`; if nothing is found it exits with a clear hint.
- **Claude Code & Codex CLI:** reasoning effort (`--effort low|medium|high|xhigh|max`
  for Claude via `--claude-effort`; Codex uses `--effort` when `codex exec
  --help` knows it, otherwise `-c model_reasoning_effort`), optional model
  lists (`--claude-models`, `--codex-models`), the send queue with edit /
  reorder / remove / Send now, and attachments (phone uploads and host files
  are copied into `~/.pocketharness/adapters/files/<session>/` and listed in
  the prompt).
- **Generic CLI & OpenAI-compatible adapters:** the CLI adapter gains the queue
  and attachments; the OpenAI adapter gains `--openai-extra-body` (JSON merged
  into every request) and `--openai-reasoning-levels` /
  `--openai-reasoning-effort` (`reasoning_effort` is sent and the reasoning
  picker appears in the app).
- **Queue for CLI harnesses:** a prompt sent while a turn is running comes back
  with `queued: true`; the next item starts by itself after a normal finish and
  waits for the user after Stop. `queue_edit`, `queue_remove`, `queue_move`,
  `queue_send_now`, `queue_steer` work on the gateway side.
- **Attachments for CLI harnesses:** up to 8 files, 30 MB per message; host
  storage files are read on send, phone uploads move out of user storage once
  the agent has a copy.
- Prompt text for Gemini / Qwen / OpenCode / DeepSeek / Antigravity is sent on
  stdin, so multi-line tasks are not cut by `cmd.exe` on Windows.

### Look & feel

- **Themes** (Settings → Appearance): four cards with a mini preview —
  **System** (follows the phone's light/dark switch live), **Light**, **Dark**
  and **Custom**. Custom opens **Customise theme**: a live chat preview and
  three colour slots (Background, Panel, Text colour) edited with the palette
  pop-up; Apply saves, Cancel keeps the previous theme. The light palette
  recolours the whole app, syntax highlighting, diffs, the limits cards and the
  status-bar icons; AMOLED black is offered in dark themes only.
- **Text colour**: presets (Default, White, Soft grey, Warm, Blue tint, Pink
  tint) plus a rainbow custom slot with the palette pop-up and a live text
  preview; secondary text (dim / muted) is derived from the picked colour.
- New UI strings are translated into all 14 languages.

### Docs

- README (EN / RU), the 3-step guide and `--help` describe the new adapters,
  `--harness auto` and the theme / text colour settings.

## 2.2.1

### Look & feel

- **Custom accent colour**: the accent row in Settings → Appearance has a new
  rainbow slot. Tapping it opens a palette pop-up with a saturation/brightness
  field, a hue bar and a live preview (sample button, link text, dot and the
  hex value); **Apply** makes it the app-wide accent everywhere (buttons,
  links, selection, indicators), **Cancel** keeps the previous colour. The
  chosen colour is remembered separately from the five presets.
- **Settings → Updates**: a new **Check for updates at startup** switch (on by
  default) controls automatic update checks — when off, only the manual
  **Check for updates** button asks the release feed.
- The **Settings** row in the swipe menu no longer has the secondary
  "Auto-reconnect after Stop: on/off" line; the switch itself stays in
  Settings → Connection.

### Composer

- **One actions button** instead of three separate buttons: the place of the
  old Auto-compact button now holds a single **⋯ More actions** button (accent
  while auto-compact is on). Tapping it expands a menu with the very same
  buttons as before — **Paste image from clipboard**, **Auto-compact** (same
  icon, colour, busy state and threshold tooltip) and **Send later** (shown
  when there is text or an attachment). Only the packaging changed.
- **Image viewer**: tapping an image in a session (a user message or a tool
  result) opens it full screen on a black background; pinch to zoom, drag to
  pan, double-tap to zoom in/out, ✕ or Back closes it.

### Updates

- **Highlight when the swipe menu opens**: opening the swipe/burger menu now
  refreshes the update state silently, and the last found release is cached on
  the phone — so **Update available** (accent row + dot) lights up the moment
  the menu opens, even before the network answers or when the check fails, not
  only after a manual check or download. After a failed check the next menu
  open retries within 10 seconds; a successful answer is reused for 5 minutes.
- Automatic checks (at startup and when the menu opens) respect the new
  **Settings → Updates → Check for updates at startup** switch; the cached
  highlight is still shown when it is off.

### Fixes

- Switching the host from an open chat (swipe menu → Change host / add host)
  no longer shows a raw `ClientException: HTTP request failed. Client is
  already closed.` snackbar on the Connect screen: a closed client now reports
  a silent `client_closed` error, Home ignores results of in-flight requests
  after the client is closed, and stale snackbars are cleared when the Connect
  screen opens.

## 2.2.0

> **Upgrading from 1.9.0 or older?** Install PocketHarness 2.2.0 fresh: after
> the package/signing change in 2.0.0 an in-place update over 1.9.0 fails with
> “conflicts with another package” (the old copy of the app itself). Uninstall
> the old app first, then install this APK.

### Quick access (Android)

- Home-screen **widget** and a **Quick Settings tile** with the live state
  (working / approval needed / done / error); a tap opens the chat.
- App **shortcuts** (long-press the launcher icon): new chat, search, updates.
- **Inline reply** to an approval right from the notification, plus
  **Always allow** (when the gateway supports shell mode and the approval
  choice is an allow-all one).
- **Mute chat**: no working / finished alerts for that chat, only approvals.

### Share to PocketHarness

- Share a file, screenshot or plain text from any app (ACTION_SEND /
  ACTION_SEND_MULTIPLE) → pick a chat (or start a new one) → the files are
  uploaded to the PC and attached to the message.
- **Paste an image from the clipboard** into the composer.
- **Quick phrases** above the keyboard: editable chips inserted with one tap
  (Settings → Quick phrases).

### Composer, queue and transcript

- **Send later**: 15 min, 1 hour, 3 hours, tomorrow 9:00 or a custom date and
  time. Scheduled messages are stored by the gateway (`scheduled.json`) and
  sent by the PC even when the phone is offline; they can be cancelled.
- **Reorder the queue** with up/down arrows (messages with attachments stay in
  place and say so).
- **File diffs**: changed files in tool calls expand into a +/− diff view
  (file path, line numbers, added/removed lines).
- **Code highlighting** in Markdown code blocks + a **Copy** button.
- **Select and copy part of a message** (every message is selectable text).
- **Search**: in the current chat (filter + match counter) and across **all
  chats** (`GET /api/search?q=` — full-text on the PC, snippets highlighted).
- **Chat list gestures**: swipe right to pin / unpin, swipe left for Rename /
  Pin / Remove from the list (with Undo; the chat itself stays on the PC).
  Pinned chats stay on top.

### Connection & reliability

- **One PC, two addresses**: the gateway now reports a stable `hostId`, so
  the same PC is remembered both over **Tailscale** and over **Wi-Fi** — one
  approval works on both addresses, and the app quietly picks the address of
  the network it is on.
- Instant reconnect when the phone switches networks (Wi-Fi ↔ mobile data)
  through Android's `ConnectivityManager`.
- **Connection diagnostics** (menu → Connection diagnostics): address,
  network, SSE state, latency, gateway version, host ID, harness adapter,
  capabilities, device scopes and the master-token flag; the report can be
  copied.
- Saved hosts show live availability (online / offline / checking) and the
  active address for the current network.

### Security & appearance

- **App lock**: fingerprint / face / screen PIN through the phone's own
  screen lock (`KeyguardManager`), optional re-lock timeout (every time, 1,
  5, 15, 30, 60 min).
- **Hide notification text on the lock screen**.
- **AMOLED black** theme, **accent colour** picker (blue, violet, green,
  orange, pink) and **text size** slider.
- Tablet / landscape layout: two panes (chat list on the left, session on
  the right) from 840 dp.

### PC side

- **Overlay** (“Remote control” in the harness window): every active
  connection now has its **own cell** with its own **■ Stop** and **Revoke
  access** buttons; collapsed, the “!” square shows a badge with the number
  of active devices. Stop → “Revoke access?” ✓ / ✕ still applies per device.
- **Start with Windows**: the tray menu has “Start with Windows (gateway +
  tray)” (`HKCU\…\Run` → `bridge\autostart.vbs`).
- Gateway: `/api/control/scheduled`, `/api/control/schedule`,
  `/api/control/schedule_cancel`, `/api/search`, `hostId` in
  `/api/auth/info`, queue reordering and real file diffs in the Bionic
  adapter, block search in the CLI adapter.

### UI localization

- Eight more languages: **Français, Italiano, Português, Українська, 한국어,
  Türkçe, Tiếng Việt, Bahasa Indonesia** (in addition to English, Русский,
  Deutsch, Español, Polski, 日本語, 中文). All 14 tables carry the same
  keys (including the 2.2.0 additions) and the same `{0}` / `{1}`
  placeholders as the reference table.
- Language picker order: System, English, Русский, Українська, Deutsch,
  Français, Español, Italiano, Português, Polski, Türkçe, Tiếng Việt,
  Bahasa Indonesia, 日本語, 한국어, 中文.
- `test/l10n_test.dart` checks that every table has the same keys and
  placeholder sets as the Russian table.

## 2.1.1

### Windows tray icon (`bridge\tray.cmd`)

- New optional **system tray icon** for the PC (Windows, PowerShell + WinForms,
  no dependencies): `bridge\tray.cmd` (or `powershell -ExecutionPolicy Bypass
  -File bridge\tray.ps1`). The icon colour shows the gateway state — blue:
  listening, amber: a device is waiting for approval, gray: no listeners,
  red: gateway not running.
- **Left click** opens a dark popup styled like the Connections window:
  gateway status and address, pending access requests with device name,
  platform, IP, countdown and the **Allow / Deny** buttons (with the
  “Remember this device” checkbox, on by default), and the **Tailscale** /
  **Wi-Fi** cards with a switch, the live `IP:port`, the numbered ✓/✗
  conditions and the **Allow…** firewall button when needed. Footer buttons:
  **Pair phone…**, **Connections**, **Admin** (in an Edge app window when
  Edge is installed).
- **Right click** opens a menu: gateway status, pending access request,
  Tailscale / Wi‑Fi toggles with their unmet conditions as a tooltip, Pair a
  phone, Open Connections, Open admin page, Refresh now, Quit.
- A **new access request** plays a sound and pops the popup open; a single
  instance is enforced (mutex), activity is logged to `~/.pocketharness/tray.log`.
  The gateway banner now mentions the tray launcher.
- `tray.ps1 -SelfTest [-Port N] [-RenderOut file.png]` prints the live state
  and the popup hit boxes as JSON and can render the popup to a PNG (used for
  automated checks without showing a window).

### Usage limits refresh

- The **Billing / Usage limits** sheet now shows fresh numbers: Bionic only
  refreshes its `cloud-account.json` cache when its Billing settings tab is
  opened, so the gateway opens that tab briefly through CDP (about a second),
  waits for the cache to update and returns to the route the user was on. The
  live app state (open tabs, current chat) is preserved. Cached data younger
  than 60 s is reused; the **Refresh** button in the sheet forces a refresh
  (`GET /api/control/billing?fresh=1`).

### UI localization

- The app is now localized: **English, Русский, Deutsch, Español, Polski,
  日本語, 中文 (简体)**. Language picker: **Settings → Language** — System
  (follows the phone) or an explicit language; the UI switches instantly
  without restarting.
- Everything is translated through a lightweight table keyed by the English
  source text (`lib/l10n.dart` + `lib/l10n/<lang>.dart`, placeholders `{0}`,
  `{1}`); every `Text` widget goes through `lib/widgets/l10n_text.dart`, and
  tooltips, input hints, Android notifications, voice-problem dialogs, update
  errors and the transcript labels (“Worked for …”, “Called N tools, read M
  files”) are translated too. Unknown strings fall back to English; agent
  output is never translated. Month names in relative times are localized.
- Adding another language = one new `lib/l10n/<code>.dart` file + an entry in
  `L10n.tables` and `L10n.nativeNames`.

## 2.1.0

### Notifications (Android)

- **Agent notifications** driven by the gateway's SSE stream: **Agent is
  working** (ongoing alert with a **Stop** button that interrupts the current
  turn), **Approval needed** (the approval choices become notification buttons
  — Approve / Deny / free-form choices reported by the harness), **Agent
  finished** / **stopped** / **error**, and **Disconnected** when the PC stops
  or revokes remote control. Tapping an alert opens that chat.
- **Settings → Agent notifications**: master switch, per-event switches
  (**Agent is working**, **Approval needed**, **Agent finished**), **Only when
  the app is in the background** (on by default), **Keep the connection alive
  in the background** (a low-importance ongoing *Connected to <PC>* foreground
  notification, on by default), a live status of the system notification
  permission with an **Allow** button, and **Test** to send a sample alert.
  Android 13+ asks for `POST_NOTIFICATIONS` once; the app keeps working
  without it (no alerts until allowed).
- Foreground service `PhConnectionService` (`specialUse`, subtype
  `remote-control-connection`) keeps the SSE connection and notifications alive
  while PocketHarness is in the background. Swiping the app away from Recents
  stops the service and closes the connection; alerts are cancelled on
  disconnect/revoke.

### Auto-compact

- **Auto-compact** button in the composer, left of **Shell mode**. It opens a
  sheet like Shell mode with a per-session switch and a context threshold
  (tokens, default 100000; range 1000–10000000). While the switch is on, the
  gateway sends `/compact` through the harness's own slash-command menu as soon
  as the session is **idle** and its context reaches the threshold. It runs
  once per crossing (until the context drops below the threshold or the
  setting changes); after a failed attempt it waits 60 seconds before retrying.
  Stored per host/project/session; requires the `send` scope and a harness
  with `slashCommands` (Bionic) — the button is hidden otherwise.

### Fixes

- **Keyboard stays down after closing menus**: closing the swipe / burger
  menu, or the Shell mode, Auto-compact, Attachments and Model sheets, no
  longer puts focus back into the composer, so the keyboard only appears when
  you tap the input field.
- **Update indicator and automatic startup check**: the app now checks GitHub
  Releases once on every launch (in the background, not skipped because of the
  previous check timestamp). When a newer release exists, **Check for updates**
  in the Home/Session sidebar and in the connect screen hosts drawer under
  **Add host** turns into **Update available** (accent icon, text and dot; the
  new and installed versions are shown in the subtitle). Home also shows the
  **Update available** banner. Manual checks refresh the same shared state; a
  network error keeps an already found update visible.

### Gateway

- Version 2.1.0. Behaviour is unchanged from 2.0.0: `/api/health`, the SSE
  `hello` event and LAN discovery replies now report `2.1.0`. Restart the
  gateway with the new `bridge/bridge.mjs` to pick up the version string.
- **Release signing:** official APKs are now signed with the project's
  release key (stored in GitHub Actions secrets), so every release from 2.1.0
  on installs over the previous one and the in-app updater works. The 2.0.0
  assets were built with a temporary CI key, so **coming to 2.1.0 from 1.9.0
  or 2.0.0 needs a one-time fresh install**: uninstall PocketHarness first,
  then install 2.1.0 (Android otherwise reports “conflicts with another
  package”).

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
