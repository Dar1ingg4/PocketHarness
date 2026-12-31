<p align="center">
  <img src="assets/branding/logo_wide.png" alt="PocketHarness" width="620">
</p>

<p align="center">
  <a href="https://dar1ingg4.github.io/PocketHarness/"><img src="https://img.shields.io/badge/website-PocketHarness-2B7FFF" alt="Website"></a>
  <a href="https://github.com/Dar1ingg4/PocketHarness/actions/workflows/ci.yml"><img src="https://github.com/Dar1ingg4/PocketHarness/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI status"></a>
  <a href="https://github.com/Dar1ingg4/PocketHarness/releases/latest"><img src="https://img.shields.io/github/v/release/Dar1ingg4/PocketHarness?label=release" alt="Latest release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/Dar1ingg4/PocketHarness?label=license" alt="License: MIT"></a>
  <img src="https://img.shields.io/badge/platform-Android%20%7C%20Windows-1f6feb" alt="Platforms: Android and Windows">
  <img src="https://img.shields.io/badge/PC-Windows%20desktop%20app%20%2B%20Node.js%20gateway-1f6feb" alt="PC: Windows desktop app plus Node.js gateway">
  <a href="https://apps.obtainium.imranr.dev/redirect?r=obtainium://app/%7B%22id%22%3A%22dev.pocketharness.app%22%2C%22url%22%3A%22https%3A//github.com/Dar1ingg4/PocketHarness%22%2C%22author%22%3A%22Dar1ingg4%22%2C%22name%22%3A%22PocketHarness%22%7D"><img src="docs/assets/obtainium-badge.png" width="161" height="48" alt="Get it on Obtainium"></a>
</p>

# PocketHarness

**Your AI agent harness in your pocket.** An Android app and a Windows
desktop app that let you watch and drive AI agent sessions on your PC from
your phone — over home Wi-Fi or [Tailscale](https://tailscale.com). The
desktop app is the control room on the PC and runs the small, zero-dependency
Node.js gateway: access control, the API, the remote-control overlay and the
admin page.

The interface mirrors the harness sidebar, transcript and composer and is tuned
for a phone: projects and chats, live transcript, Markdown, reasoning, tool
calls, approvals, model picker, Stop, New Chat. Ten harness adapters ship in
the box — LM Studio Bionic, Claude Code, Codex CLI, DeepSeek Harness, Google
Antigravity, Gemini CLI, Qwen Code, OpenCode, any OpenAI-compatible API and a
generic CLI — and `--harness auto` picks the one installed on your PC.

It also works in reverse: pick the **host** role on the phone and the AI agent
on the PC can work with the phone itself — screenshots, taps, typing, the UI
tree and shell — through a built-in MCP server. See
[Phone as a host](docs/phone-host.md).

Free and open source (MIT). Free as in beer too: home Wi-Fi or Tailscale, no
cloud, no accounts, no telemetry.

```
Phone (PocketHarness app)  ──HTTP──▶  Gateway (bridge.mjs, Node 22+, no deps)  ──▶  Harness adapter
   LAN / Tailscale                     access control, API, remote-control        ├─ bionic       (LM Studio Bionic)
                                       indicator, admin page, pairing QR          ├─ claude       (Claude Code CLI)
                                                                                  ├─ codex        (OpenAI Codex CLI)
                                                                                  ├─ deepseek     (DeepSeek Harness)
                                                                                  ├─ antigravity  (Google Antigravity CLI)
                                                                                  ├─ gemini       (Google Gemini CLI)
                                                                                  ├─ qwen         (Qwen Code CLI)
                                                                                  ├─ opencode     (OpenCode CLI)
                                                                                  ├─ openai       (any /v1/chat/completions)
                                                                                  └─ cli          (any command-line agent)
```

## Features

**View**

- Projects and chats, like the desktop harness sidebar; working / waiting for
  approval / unread status dots.
- Session transcript: user bubbles, assistant answers, rendered Markdown,
  collapsed **Reasoned** blocks, tool calls with arguments and results, changed
  file badges (+/−), approval cards, errors, sub-sessions (tap to open).
- **Collapsible work trace**, like the desktop harness: reasoning, tool calls
  and sub-sessions between two direct answers are folded into one row —
  `Worked for 12s` once the turn ends, or the live `Called 3 tools, read 1
  file, edited 1 file` counter (plain `Worked` when there are only thoughts so
  far). Tap to expand: every `Reasoned` block and every tool call inside opens
  on its own; the expanded group is annotated with the full counts. Group and
  tile state is keyed by block ids, so an open `Reasoned` or tool detail stays
  open while the agent keeps working and new blocks arrive.
- **Live updates over SSE** (`GET /api/events`): new blocks, turn start/end,
  approvals, queued messages and session-list changes are pushed by the
  gateway, and the app fetches only the new transcript page — no polling while
  the stream is healthy (the status bar dot is blue; grey = polling fallback).
  When the stream drops the app reconnects with backoff and polls every 2.5 s
  meanwhile; gateways older than 1.9.0 (no `/api/events`) are polled silently.
- Status bar with entry count and context tokens, **Load older messages**
  paging for huge sessions, images shown inline (loaded from the gateway with
  the device token; tap an image to open it full screen — pinch to zoom, drag
  to pan, double-tap to zoom) and file chips.
- **Clickable links in the chat.** Web links (`http`, `https`, `mailto`, `tel`
  and other schemes) never open silently: a confirmation dialog shows the full
  address, and only *Open in browser* hands it to the system browser. Links to
  files — `file://` URIs, Windows and POSIX paths, paths relative to the
  chat's working folder, and the gateway's own file links
  (`/api/projects/:pid/files/:key`) — open in a bottom **file tab**: text and
  code with syntax highlighting (the first 128 KB of larger files), images
  with pinch-to-zoom, and a short notice for binaries. The tab does not have
  to be closed — **Minimize**, a tap outside or a swipe down turns it into a
  thin strip right under the composer (tap the strip to bring the file back,
  ✕ to close it). Reading files on the PC needs the `hostFiles` permission; a
  gateway without `/api/host-files/read` shows a *needs a newer gateway*
  notice instead of failing silently.
- Any existing session can be opened.
- **Several PCs at once (multi-host).** Signing in to another PC from the menu
  (**Change host / add host**) keeps the previous one connected: every PC
  keeps its live stream, notifications and background service running. The
  **Quick connect** list marks PCs connected in the background (cloud icon,
  “Connected”) — tap one to switch the chat list to it at once; Back from the
  connect screen returns to the current PC. Notifications are tagged with
  their PC and open that PC's chat; the foreground-service notification reads
  `PocketHarness · 2 PCs` with one status line per PC. **Disconnect** drops only
  the PC you are on.
- **Export chat.** The share button in the session app bar exports the whole
  chat as **Markdown** (transcript with reasoning, tool calls, diffs and
  errors) or **JSON** (raw blocks for backup) through the Android share sheet
  (`GET /api/projects/:pid/sessions/:sid/export?format=md|json`).
- **Phone-friendly transcript UX:** the composer keeps a **draft per session**
  (survives switching chats and app restarts), a **N new messages / Jump to
  latest** pill appears when you scroll up while the agent keeps writing, and a
  **long press** on a user bubble or an assistant answer copies its text.

**Control** (depends on the harness adapter, see [Harnesses](#harnesses))

- Send prompts from the composer; if the session is busy the message is queued
  (Bionic's *Add to send queue*), with a queued counter in the status bar.
- **Offline outbox:** a message written while the PC cannot be reached (no
  Wi-Fi/Tailscale, the gateway is down) is not lost — it waits in a **Waiting
  for connection** panel above the composer (attachments included), can be
  removed before sending, and is delivered automatically the moment the chat
  reaches the PC again.
- **Send queue panel** (above the composer, collapsible): the messages waiting
  for the current turn, each with **Send now** (stops the current turn and sends
  it right away — asks for confirmation when a turn is running), **Steer after
  tools** (bolt toggle), **Edit** (in-place dialog) and **Remove from queue**.
- **Slash commands**: typing `/` in the composer opens the harness command
  list with descriptions and live filtering as you type. Tap a command to put
  its keyword into the composer — **Send** then runs it as a real command:
  with Bionic it goes through Bionic's own "/" menu (Install Skill, Create
  Skill, Archive, Rename Session, Fork, Compact, Code Review — `/compact`
  compacts the chat instead of being sent to the model, `/review` opens the
  Code Review card), and every CLI harness offers `/compact` and `/rename`
  (Claude Code adds its own headless commands: `/clear`, `/context`, `/usage`,
  `/init`, `/review`, `/security-review`, `/mcp`, `/doctor`). Typing a keyword
  by hand works the same way (a hint above the input says what Send will do);
  a `/word` that is not a built-in command is sent as ordinary text.
- **Attachments** (paperclip): an **Attach files** sheet with two storages,
  each guarded by its own permission:
  - **User storage** (`userFiles`): files uploaded from this phone and kept on
    the PC for a week. **Upload from this phone** sends new files (25 MB each),
    tap a file to attach it to the next message, the trash icon deletes it from
    storage. The list survives app restarts, so a file can be attached again
    later without re-uploading.
  - **Host storage** (`hostFiles`): browse folders on the PC itself — quick
    roots (home, Desktop, Documents, Downloads, Pictures, drives), an up button
    and the current path — and tap a file to attach it by path. The file is
    read from the PC's disk when the prompt is sent and is never copied or
    deleted. Set `POCKETHARNESS_HOST_ROOTS` on the gateway to narrow the
    browsable folders.
  Up to 8 files per message (25 MB each); chips above the input show name and
  size, tap ✕ to remove. Without either permission the sheet explains how to
  grant it on the PC.
- **Usage limits** in the left menu (☰): a Billing-style sheet that mirrors
  Bionic's *Settings → Billing* tab — the billing account, **Your plan**
  (name and monthly price) and **Usage limit**: **Weekly usage limit** with the
  percentage remaining, a progress bar and the reset time (plus 5-hour and
  model-specific limits when the harness reports them). Backed by
  `GET /api/control/billing` (capability `billing`, `view` scope). With Bionic
  it reads the cloud account cache Bionic keeps locally
  (`cloud-account.json`); with Claude Code and Codex CLI it asks the provider
  using the OAuth token of the CLI already logged in on the PC
  (`~/.claude/.credentials.json`, `~/.codex/auth.json`), cached for 30 seconds
  (`?fresh=1` bypasses the cache).
- **Shell mode** button (shield / robot / warning icon, colour shows the
  policy): *Off*, *Ask every time*, *Auto Review*, *Allow all* — identical to
  Bionic's Command approval settings. With the CLI harnesses the same four
  policies map onto each CLI's own permission flags (Claude Code
  `--permission-mode`, Codex `--sandbox` / `-a`, Antigravity `--mode`,
  Gemini/Qwen `--approval-mode`, DeepSeek Harness `--permission-mode` /
  `--approval-policy`); OpenCode and the generic CLI have no reliable flag to
  map onto, so the button stays hidden there.
  Changing it requires the `admin` permission.
- **Composer actions menu** (⋯ button left of Shell mode, accent while
  auto-compact is on): expands the three compact buttons that used to sit in
  the row — **Paste image from clipboard**, **Auto-compact** and **Send later**
  (shown when there is text or an attachment). **Auto-compact** opens a sheet
  with a per-session switch and a context threshold in tokens (default 100000);
  while it is on and the session is idle with context at or above the
  threshold, the gateway runs `/compact` (needs the `send` scope and
  `slashCommands`: Bionic and every CLI harness — Claude Code compacts with
  its own headless command, the other CLIs get a gateway-written digest).
- **Custom accent colour** (Settings → Appearance → Accent colour): next to the
  five presets there is a rainbow **Custom colour** slot; tapping it opens a
  palette pop-up with a saturation/brightness field, a hue bar and a live
  preview (sample button, link text, dot, hex value). **Apply** recolours the
  whole app (buttons, links, selection, indicators); **Cancel** keeps the
  previous colour.
- **Themes and text colour** (Settings → Appearance): four theme cards with a
  mini preview — **System** (follows the phone's light/dark switch live),
  **Light**, **Dark** and **Custom**; with Custom selected a **Customise theme**
  button opens an editor with a live chat preview and three colour slots —
  **Background**, **Panel** and **Text colour** (the same palette pop-up with a
  saturation/brightness field, hue bar and preview). **Text colour** is a
  separate row of presets (Default, White, Soft grey, Warm, Blue tint, Pink
  tint) plus a rainbow **Custom colour** slot with the same palette; secondary
  text (dim/muted) is derived from the picked colour automatically. The light
  theme also recolours syntax highlighting, diffs, the limits cards and the
  status-bar icons; the AMOLED black switch is shown in dark themes only.
- **Voice dictation** (microphone): dictates into the composer using the
  phone's speech recognizer; works with existing text and appends to it. When
  the recognizer refuses with `error_permission`, the app finds out why — its
  own microphone permission, the system microphone switch, or the speech
  service that lacks its own Microphone permission (a known MIUI/Xiaomi case)
  — and offers the matching fix: allow the microphone right there, open the
  speech service's app settings or open the system *Voice input* settings.
- **Stop** to interrupt the current turn.
- Approval cards above the composer (choice buttons, plus free-form answer for
  "No, tell the agent to do something else").
- Model chip → bottom sheet with model search, model list and reasoning levels
  (the set of levels depends on the model).
- **New Chat** and opening a session in the desktop harness.
- **Chat list actions:** swipe a chat right to pin/unpin it, swipe left for
  **Rename · Move · Remove** (rename on the phone, pin to top, hide from the
  list on this phone with Undo). **Move to project…** (capability `moveSession`)
  moves the chat to another project on the PC — on Bionic the harness copies it
  under a new session id and the phone carries the pin, title, mute, draft and
  auto-compact setting over to the copy; on the CLI harnesses projects are
  folders, the chat keeps its id, and a move to another folder starts a fresh
  CLI session with a short digest of the previous conversation.
  **Move to project → New project…** creates a project and moves the chat into
  it in one go.
- **Projects:** the **Projects** section header has a **New project** button
  (capability `createProject`): project name plus an optional working directory
  (on Bionic an empty field lets Bionic create the folder; on the CLI harnesses
  it means the gateway's working folder, and a path that is missing or is not
  a folder is reported before anything is created); the new project appears in
  the list right away, expanded. Works with Bionic and every CLI harness.

**Phone as a host (reverse control)**

- **Role picker on first launch:** *Control my PC* or *Use this phone from my
  PC* (host). The role can be changed later from the menus (**Change role**).
- **Host mode** turns the phone into a device the PC agent works on: the phone
  dials the gateway over WebSocket (`/api/host/ws`, `host` permission) and
  exposes its screen (JPEG screenshots), UI tree, taps / swipes / typing /
  system keys (Accessibility) and shell inside the app sandbox. A first-run
  pop-up explains what each Android permission is for; nothing is shared until
  hosting starts.
- **Host screen:** connection state, device card, Screen capture / Accessibility
  / Shell permission cards (with the Android 13+ *Allow restricted settings*
  hint and an App info button), the list of recent commands from the PC, Stop
  hosting / Reconnect, Change role. When the PC stops or disconnects the host,
  the phone shows *Stopped on the PC* and does not reconnect on its own.
- **MCP server for the PC agent** (`bridge/mcp.mjs`, stdio, zero dependencies):
  `phone_status`, `phone_screenshot`, `phone_ui`, `phone_tap`,
  `phone_tap_text`, `phone_long_press`, `phone_swipe`, `phone_type`,
  `phone_key`, `phone_shell`, `phone_open_app`. Any MCP-capable harness can use
  it; the admin API it calls (`/api/admin/host*`) is loopback-only.
- Guide: [docs/phone-host.md](docs/phone-host.md)
  ([по-русски](docs/phone-host.ru.md)).

**Remote access with a password**

- One sign-in flow: enter the PC address and tap **Connect**. The app asks the
  PC whether it remembers this device.
- **Remembered device** → it just signs in: no password, no approval on the PC.
  The phone sends its client id and its own device key, the PC verifies them.
- **QR pairing:** on the PC open `http://127.0.0.1:8787/pair` — it shows a QR
  code with the address and a **one-time pairing code** (valid 5 minutes,
  single use; *New code* refreshes it). On the phone tap **Scan QR code**: the
  address and code are filled in, and the code is sent instead of the password.
  The QR never contains the password or the master key.
- **Find hosts on Wi-Fi:** the phone broadcasts a small UDP probe on the gateway
  port and lists the PocketHarness PCs that answer (name, address, harness,
  version) — tap one to connect or **+** to save it to Quick connect. Disable
  with `--no-discovery` (or `"discovery": false` in `config.json`).
- **New device** → the app shows the remote-control password field (the
  password is set on the PC). Enter it with a device name → a pending request
  appears on the PC.
- The PC owner approves it in the local admin page `http://127.0.0.1:8787/admin`:
  tick permissions, keep **Remember this device** ticked, press Approve.
- **Device keys come from the master key.** The master key lives only on the
  PC in `~/.pocketharness/config.json`: it is never shown, never printed and is
  not accepted as a login. When the PC remembers a device it derives a key for
  it — `HMAC-SHA256(masterKey, "pocketharness-device-key-v1:" + deviceId)`.
  Every device gets its own key, nothing secret is stored in `access.json`, and
  rotating the master key invalidates every remembered device.
- **Permissions (scopes):** `view` (projects, sessions, transcripts), `send`
  (prompts, Stop, approvals, New Chat), `models` (model and reasoning), `admin`
  (administration, debug `eval`), `userFiles` (upload files from the phone to
  the user storage and attach them), `hostFiles` (browse folders on the PC and
  attach files from the host storage). File access is off unless granted: the
  admin page has **User files** and **Host files** checkboxes (the *Full*
  preset enables both). The app hides actions a device may not use and the
  gateway answers `403 insufficient_scope`.
- **Remembered devices** survive gateway restarts and reconnect without a
  password until revoked; session devices expire after 24 h or a gateway restart.
- **Disconnect** in the app asks whether to revoke access: *Disconnect* keeps
  the device remembered (reconnect without a password); *Revoke access* calls
  the PC and revokes this device immediately — its key stops working at once.
- **Remote-control overlay** in the harness window: while a remote device has
  been active in the last 60 seconds, a panel in the top-left corner says
  `● Remote control · <N>`. Every active connection gets its **own cell** with
  its own **■ Stop** and **Revoke access** buttons. **■ Stop** disconnects that
  device immediately — its token stops working at once; for a remembered device
  the overlay then asks `Revoke access?`: **✓** removes it from the remembered
  devices for good, **✕** keeps it remembered (the hold is released and the
  phone can sign in silently again); an unanswered question times out after
  60 seconds and also keeps it remembered. A session device (not remembered) is
  revoked right away and no question is shown. **Revoke access** in a cell
  disconnects the device and removes it from the remembered devices right away,
  without asking. Collapsed to the small “!” square, the overlay shows a badge
  with the number of active connections in the bottom-right corner.

**Agent notifications (Android)**

- While connected, the app watches the gateway's SSE stream and posts local
  alerts: **Agent is working** (with a **Stop** button that interrupts the
  turn), **Approval needed** (the approval choices become notification
  buttons), **Agent finished / stopped / error**, and **Disconnected** when
  remote control is stopped or revoked on the PC. Tapping an alert opens that
  chat.
- **Settings → Agent notifications** (left menu): master switch, per-event
  switches, **Only when the app is in the background** (on by default),
  **Keep the connection alive in the background** (a low-importance ongoing
  *Connected to <PC>* foreground notification, on by default), the system
  permission status with **Allow**, and **Test**. Android 13+ asks for the
  notification permission once.

**Security (2.0)**

- **Security audit log:** logins, password and pairing-code failures, access
  requests, approvals, revocations, Stop/keep decisions and master-key
  rotations are appended to `~/.pocketharness/audit.jsonl` (never a secret).
  Read the last 30 events on the admin page (**Security log**) or run
  `node bridge/bridge.mjs --list-audit [n]`.
- **Rate limits:** 8 wrong passwords in 10 minutes or 10 wrong pairing codes
  lock the endpoint for 5 minutes; 120 failed sign-ins per IP in 5 minutes are
  blocked (`429 too_many_attempts`).
- **Master key rotation:** `node bridge/bridge.mjs --rotate-master-key` replaces
  the root key (takes effect after a gateway restart); every remembered device
  must be approved again.
- **Optional HTTPS:** `--tls-cert cert.pem --tls-key key.pem` makes the gateway
  serve HTTPS; use a certificate the phone trusts (for example a Tailscale or
  Let's Encrypt certificate) and enter `https://host:port`.
- **Hardening headers** on every response: `X-Content-Type-Options: nosniff`,
  `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer`, `Permissions-Policy`
  and a Content-Security-Policy on the local pages.

- **After Stop the app stays quiet:** once the PC stops remote control, the
  app makes no requests to the PC at all — no polling, no silent sign-in, no
  SSE reconnect — and shows *Disconnected on the PC* with a **Reconnect**
  button. That holds even after **✕** on the PC: the device stays remembered,
  but the app does not sign back in until you tap **Reconnect** (no password
  needed) or reopen the app — it starts on the connect screen with the last
  host filled in and the same notice — and press **Connect**.
  The switch **Settings → Auto-reconnect after Stop on the PC** (in the left
  menu, off by default) turns automatic sign-in back on: the app then retries
  every 2 s while the screen is in front and resumes by itself as soon as the
  PC releases the hold (within 75 s).

**PC connections window**

- **`bridge\connections.cmd`** opens a small window
  (`http://127.0.0.1:8787/connections`, local PC only) with two cards —
  **Tailscale** and **Wi-Fi**. Each has an on/off switch (both are on by
  default), the live address `IP:port` to type in the app (with **Copy**) and
  the numbered checklist of conditions: ✓ green — met, ✗ red — not met
  (adapter connected, network profile Private, Windows Firewall allows
  incoming TCP 8787, gateway is listening). A failed firewall step has an
  **Allow…** button that adds the Windows Firewall rule (UAC prompt on the PC).
- The gateway always listens on `127.0.0.1:8787` (admin page and the window
  itself) and opens a separate listener per enabled path:
  `<Tailscale IP>:8787` and `<Wi-Fi IP>:8787`. Turning a switch off closes that
  listener at once; the choice is saved as `listen.wifi` / `listen.tailscale`
  in `~/.pocketharness/config.json`. When the PC's IP changes (another Wi-Fi
  network, Tailscale reconnect), the listener moves to the new address within
  a few seconds.

**Windows tray icon**

- **`bridge\tray.cmd`** starts a tray icon for the PC (PowerShell + WinForms,
  nothing to install). Its colour is the state: blue — listening, amber — a
  device is waiting for approval, gray — no listeners, red — gateway not
  running. **Left click** opens a popup in the Connections style: gateway
  status, pending access requests (device, platform, IP, countdown, **Allow /
  Deny**, “Remember this device” on by default), Tailscale / Wi-Fi cards with
  a switch, the live `IP:port`, the ✓/✗ conditions and the firewall **Allow…**
  button; footer: **Pair phone…**, **Connections**, **Admin** (Edge app window
  when Edge is installed). **Right click** opens a quick menu with the same
  switches (unmet conditions in the tooltip), Refresh now and Quit. A new
  access request plays a sound and pops the popup open. Log:
  `~/.pocketharness/tray.log`; single instance.

**Connect screen**

- **No auto-connect on launch:** the app always opens on this screen with the
  last host filled in (the quick-connect list is right below) — in the *Control
  my PC* role and in the phone *host* role alike. PocketHarness signs in — or
  starts hosting — only after you tap **Connect**; a remembered device then
  gets in without a password.
- Enter only **IP and port** — `100.64.0.10:8787`, no `http://` needed
  (`http://` and `https://` are also accepted; the default port is `8787`).
- **Connect**: if the PC remembers this phone, one tap signs in without a
  password; otherwise the remote-control password field appears and the
  request goes to the PC for approval.
- **Scan QR code**: scans the pairing QR from the PC (`/pair`) and connects
  with the one-time code instead of the password.
- **Find hosts on Wi-Fi**: discovers PocketHarness gateways in the local
  network; tap a found PC to connect or **+** to save it to Quick connect. See
  the short [connection guide](docs/GUIDE.md) / [на русском](docs/GUIDE.ru.md).
- **Quick connect**: saved hosts as chips, plus **+ Add host** (IP/host, port,
  optional name). Tapping a saved host connects right away. A left-edge swipe
  (or the ☰ button) opens the hosts drawer, and the Home screen has the same
  drawer with the connection info and Disconnect. In the connect screen drawer
  **Check for updates** sits right under **Add host**.

**In-app updates**

- **Automatic checks**: on every app launch and then **every 4 hours** while
  the app is running (unless **Settings → Updates → Check for updates
  automatically** is turned off) the app quietly asks GitHub Releases in the
  background, and opening the swipe/burger menu refreshes a stale answer
  silently (a failed check is retried after 10 s; a successful answer is
  reused for 5 minutes). The last found release is cached on the
  phone, so if one exists **Check for updates** in the Home sidebar and in the
  connect screen hosts drawer under **Add host** turns into **Update
  available** (accent icon, title and dot; installed and new versions in the
  subtitle) the moment the menu opens — even before the network answers or
  when the check fails — and Home also shows an **Update available** banner
  above the chats. **✕** dismisses the banner until the next launch. Tapping
  either entry runs a fresh check; a network error never hides an update that
  was already found. With automatic checks off, only the manual button asks
  the release feed.
- Tapping **Update** downloads the release APK inside the app with a progress
  bar and byte counter (Cancel works), stores it in
  `Android/data/dev.pocketharness.app/files/Download/` and hands it to the
  Android package installer. A second attempt reuses the already downloaded
  APK.
- The first in-app update asks for the Android **Install unknown apps**
  permission: the app opens the system *Install unknown apps → PocketHarness*
  screen, you enable *Allow from this source*, come back and tap **Update**
  again. If Google Play Protect offers to scan the app, choose *Install without
  scanning*.

**Harness adapters**

The gateway is harness-agnostic; the harness-specific part lives in an adapter.
Ten adapters ship in the box, plus `auto`, which picks one for your PC:

| Adapter | What it talks to | Capabilities |
| --- | --- | --- |
| `auto` | Auto-detect: the first harness installed on the PC (an explicit CLI command → Bionic data → CLI on PATH → local OpenAI-compatible server) | `view, send, interrupt, approvals, models, reasoning, newChat, open, files, queue, attachments, shellMode, slashCommands, moveSession, createProject` |
| `bionic` | LM Studio Bionic: sessions SQLite (read-only) + UI control over CDP | `view, send, interrupt, approvals, models, reasoning, newChat, open, files, eval, queue, attachments, shellMode, slashCommands, billing, moveSession, createProject` |
| `claude` | Claude Code CLI (`claude -p --output-format stream-json`): reasoning, text, tool calls, model choice, effort, shell approval modes, headless slash commands, projects (folders), tool images, resume, approvals | `view, send, interrupt, approvals, models, reasoning, newChat, open, files, queue, attachments, shellMode, slashCommands, moveSession, createProject` |
| `codex` | OpenAI Codex CLI (`codex exec --json`): reasoning, messages, shell commands, file edits, shell approval modes, `/compact` and `/rename`, projects (folders), resume, approvals | `view, send, interrupt, approvals, models, reasoning, newChat, open, files, queue, attachments, shellMode, slashCommands, moveSession, createProject` |
| `deepseek` | DeepSeek Harness CLI (`dsh --profile headless --json`): reasoning, text, tool calls with results, models and effort, shell approval modes, approval cards, `/compact` and `/rename`, projects (folders), resume | `view, send, interrupt, approvals, models, reasoning, newChat, open, files, queue, attachments, shellMode, slashCommands, moveSession, createProject` |
| `antigravity` | Google Antigravity CLI (`agy --input-format stream-json`): text, tool steps, models from `agy models`, effort, shell approval modes, approval cards, `/compact` and `/rename`, projects (folders) | `view, send, interrupt, approvals, models, reasoning, newChat, open, files, queue, attachments, shellMode, slashCommands, moveSession, createProject` |
| `gemini` | Google Gemini CLI (`gemini --output-format stream-json`): answers, tool calls, shell approval modes, approval cards, `/compact` and `/rename`, projects (folders), resume | `view, send, interrupt, approvals, models, newChat, open, files, queue, attachments, shellMode, slashCommands, moveSession, createProject` |
| `qwen` | Qwen Code CLI (`qwen --output-format stream-json`): answers, reasoning, tool calls, shell approval modes, approval cards, `/compact` and `/rename`, projects (folders), resume | `view, send, interrupt, approvals, models, newChat, open, files, queue, attachments, shellMode, slashCommands, moveSession, createProject` |
| `opencode` | OpenCode CLI (`opencode run --format json`): text, reasoning, tool calls, models from `opencode models`, approval cards, `/compact` and `/rename`, projects (folders), resume, `-f` attachments | `view, send, interrupt, approvals, models, newChat, open, files, queue, attachments, slashCommands, moveSession, createProject` |
| `openai` | Any OpenAI-compatible `/v1/chat/completions` server: LM Studio Server, Ollama, llama.cpp, vLLM, OpenAI… | `view, send, interrupt, models, reasoning, newChat, open, files, queue, attachments` |
| `cli` | A generic command-line harness: prompt on stdin, stdout is the answer; `/compact` and `/rename`, projects (folders), queue and attachments | `view, send, interrupt, newChat, open, files, queue, attachments, slashCommands, moveSession, createProject` |

`/api/health` and `/api/harness` report the active harness and its
capabilities; the app uses them to hide controls the harness does not support
(for example, the model chip disappears for the `cli` adapter).

**CLI harnesses at Bionic parity.** Every CLI adapter — Claude, Codex,
DeepSeek Harness, Antigravity, Gemini, Qwen, OpenCode and the generic command —
gets the same actions as the Bionic adapter, so the phone UI is the same
whichever one runs: projects are folders on the PC (**New project** takes a
name and a folder, the default project uses the gateway's working folder),
chats move between projects with the same **Move** sheet, `/` opens the command
list (with `/compact`), **Auto-compact** works, the shell-approval sheet maps
the four policies onto each CLI's own permission flags, tool-result images from
the transcript open in the viewer, and the attachment picker works the same.
What genuinely differs: `eval` exists only for Bionic and `billing` only for
Bionic, Claude Code and Codex CLI; shell modes are not offered for OpenCode and
the generic CLI (those CLIs have no reliable permission flag to map onto);
`/compact` runs as Claude Code's own headless
command there and as gateway summarisation (a short digest of the chat is fed
into the next prompt and a fresh CLI session starts) for the other CLIs;
moving a chat to a project with another folder also starts a fresh CLI session
with a handoff digest of the previous conversation.

## Screenshots

<p align="center">
  <img src="docs/screenshots/demo.gif" width="300" alt="Demo: chat list, a session with a code answer, sending a task from the phone and the agent's reply">
</p>

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/en/01-connect.jpg" width="220" alt="Connect screen"><br><sub><b>Connect</b> — IP:port, QR, LAN discovery, quick hosts</sub></td>
    <td align="center"><img src="docs/screenshots/en/02-chats.jpg" width="220" alt="Chats"><br><sub><b>Chats</b> — projects, search, pinned chats</sub></td>
    <td align="center"><img src="docs/screenshots/en/03-session.jpg" width="220" alt="Session"><br><sub><b>Session</b> — live transcript, code blocks, composer</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/en/04-menu.jpg" width="220" alt="Menu"><br><sub><b>Menu</b> — hosts, settings, usage limits, updates</sub></td>
    <td align="center"><img src="docs/screenshots/en/05-settings.jpg" width="220" alt="Settings"><br><sub><b>Settings</b> — theme, accent and text colours, updates</sub></td>
    <td align="center"><img src="docs/screenshots/en/06-phone-host.jpg" width="220" alt="Phone host"><br><sub><b>Phone host</b> — the PC agent can see and drive this phone</sub></td>
  </tr>
</table>

### Desktop app (Windows)

<p>The control room on the PC — shown with a demo gateway and sample data.</p>

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/desktop/en/overview.jpg" width="420" alt="Desktop app: Overview"><br><sub><b>Overview</b> — gateway, access requests, phone as host</sub></td>
    <td align="center"><img src="docs/screenshots/desktop/en/connections.jpg" width="420" alt="Desktop app: Connections"><br><sub><b>Connections</b> — Tailscale / Wi-Fi addresses and checklist</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/desktop/en/pairing.jpg" width="420" alt="Desktop app: Pairing"><br><sub><b>Pairing</b> — one-time code, QR codes, addresses</sub></td>
    <td align="center"><img src="docs/screenshots/desktop/en/access.jpg" width="420" alt="Desktop app: Access"><br><sub><b>Access</b> — approve requests, permissions, revoke</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/desktop/en/security.jpg" width="420" alt="Desktop app: Security"><br><sub><b>Security</b> — remote-control password</sub></td>
    <td align="center"><img src="docs/screenshots/desktop/en/logs.jpg" width="420" alt="Desktop app: Logs"><br><sub><b>Logs</b> — gateway output and security audit</sub></td>
  </tr>
</table>

## Quick start

### 1. PC — start the desktop app

Download `PocketHarness-Setup-<version>.exe` from
[Releases](https://github.com/Dar1ingg4/PocketHarness/releases/latest), run it
and press **Start gateway** in the app. [Node.js](https://nodejs.org) 22 or
newer must be installed; there is no `npm install`, the gateway has zero
dependencies. The desktop app is the control room for the PC side:
connections, pairing, access, harnesses and logs (see
[Desktop app for the PC](#desktop-app-for-the-pc-windows)).

No desktop app? Run the gateway from the repository instead:

```sh
node bridge/bridge.mjs
# or on Windows: bridge\start-bridge.cmd
```

### Docker (gateway only)

The gateway also ships as a container — handy for a Linux box or a small VPS
next to your agent CLIs:

```sh
docker compose up -d          # uses docker-compose.yml: port 8787, data in the pocketharness-data volume
# or, without compose:
docker run -d --name pocketharness -p 8787:8787 -v pocketharness-data:/data \
  ghcr.io/dar1ingg4/pocketharness-gateway:latest --host 0.0.0.0 --harness openai
```

State (config, device list, master key, uploads) lives in the `/data` volume
(`POCKETHARNESS_HOME=/data`). The image contains Node 22 and the gateway; the
CLI harnesses have to be installed inside the image (the Dockerfile lists the
commented-out `npm install -g` lines) or reached through `--openai-base` on the
host (`http://host.docker.internal:1234/v1` by default in the compose file).
Add `--tls-cert` / `--tls-key` and a published 8787 port when you terminate TLS
inside the container, or put a reverse proxy in front.

On first start the gateway prints its addresses (the master key is never
printed):

```
Access admin page: http://127.0.0.1:8787/admin
Connections window: http://127.0.0.1:8787/connections  (open bridge\connections.cmd)
Local: http://127.0.0.1:8787
  Tailscale: http://100.64.0.10:8787
  Wi-Fi:     http://192.168.1.3:8787
```

- The master key is generated on first start and stored in
  `~/.pocketharness/config.json` (mode 0600). It never leaves the PC and is not
  a login: it only derives the individual keys of remembered devices.
- Config directory: `~/.pocketharness` (`%USERPROFILE%\.pocketharness` on
  Windows). Override with `POCKETHARNESS_HOME`. A legacy `~/.bionic-remote`
  directory is migrated automatically on first start.
- Default port `8787` (`--port 8787`). By default the gateway binds
  `127.0.0.1` plus a separate listener on the Tailscale address and on the
  Wi-Fi/LAN address (switched in the Connections window, see above);
  `--host <addr>` (or `BRIDGE_HOST`) gives the old fixed single bind and turns
  the Connections switches off.

Options:

```
--port <n>             Port to listen on (default 8787, env BRIDGE_PORT)
--host <addr>          Fixed single bind (default: 127.0.0.1 + managed Tailscale and Wi-Fi listeners), env BRIDGE_HOST
--harness <id>         Harness adapter: auto | bionic | claude | codex | deepseek | antigravity | gemini | qwen | opencode | openai | cli
                       (default bionic, env POCKETHARNESS_HARNESS)
--list-harnesses       Print the available harness adapters and exit
--demo                 Quick-try / store-review mode: built-in echo agent, new devices approved on the spot
                       (view, send, models, files; never admin, never remembered)
--set-password [pw]    Set the remote-control password (asked on stdin when omitted)
--clear-password       Remove the remote-control password
--list-devices         Print approved remote devices and exit
--revoke-device <id>   Revoke a remote device and exit
--list-audit [n]       Print the last n security audit events (default 20) and exit
--rotate-master-key    Replace the master key (every remembered device must be approved again; restart the gateway)
--no-discovery         Do not answer LAN host-discovery probes (UDP <port>)
--tls-cert <file>      Serve HTTPS with this certificate (PEM; use with --tls-key)
--tls-key <file>       Private key (PEM) for --tls-cert
                       (self-signed: the app asks once to trust the SHA-256 fingerprint printed at startup)
```

Open `http://127.0.0.1:8787/pair` for the pairing QR code and one-time code,
and `http://127.0.0.1:8787/connections` for the Tailscale / Wi-Fi switches and
live addresses.

### 2. Choose a harness

One harness per gateway process; pick it with `--harness` (or
`POCKETHARNESS_HARNESS`). Rather not pick at all? Run with `--harness auto` and
the gateway finds what is installed on the PC itself.

<details>
<summary><b>Auto-detect</b> (<code>--harness auto</code>)</summary>

The gateway picks the adapter by what is on the PC and logs
`[auto] harness: <id> — <reason>`:

1. a CLI command given explicitly (`--claude-command`, `--dsh-command`,
   `--agy-command`, `--gemini-command`, `--qwen-command`, `--opencode-command`);
2. Bionic data (`~/.lmstudio/apps/bionic`, or `--bionic-home`);
3. the first CLI on `PATH`, in priority order: `claude`, `codex`, `dsh`, `agy`,
   `gemini`, `qwen`, `opencode`;
4. a local OpenAI-compatible server on `127.0.0.1:1234/v1` (LM Studio) or
   `127.0.0.1:11434/v1` (Ollama).

If nothing is found, the gateway exits with a hint on what to install or pass
as a flag.

```sh
node bridge/bridge.mjs --harness auto
```
</details>

<details>
<summary><b>LM Studio Bionic</b> (<code>--harness bionic</code>, default)</summary>

- **Viewing** reads Bionic's session database (`~/.lmstudio`, or `--bionic-home
  <dir>`) — read-only, the gateway never writes to it.
- **Control** goes through Bionic's UI over a local CDP port. Start Bionic with
  `--remote-debugging-port=9222` — on Windows use `scripts\start-bionic-debug.cmd`
  after fully quitting Bionic. Without CDP the app still works in view-only mode.
- Options: `--bionic-home <dir>` (env `BIONIC_HOME`), `--cdp-port <n>` (default
  9222, env `BIONIC_CDP_PORT`).
- This is the richest adapter: projects, sub-sessions, files, approvals, model
  and reasoning picker, the remote-control overlay.
</details>

<details>
<summary><b>Any OpenAI-compatible API</b> (<code>--harness openai</code>)</summary>

Works with LM Studio Server (start the local server in LM Studio, default
`http://127.0.0.1:1234/v1`), Ollama (`http://127.0.0.1:11434/v1`),
llama.cpp server, vLLM, OpenAI and friends.

```sh
node bridge/bridge.mjs --harness openai --openai-base http://127.0.0.1:1234/v1
node bridge/bridge.mjs --harness openai --openai-base http://127.0.0.1:11434/v1 --openai-key sk-...
```

- Options: `--openai-base <url>` (env `OPENAI_BASE_URL`, default
  `http://127.0.0.1:1234/v1`; a bare `host:port` gets `/v1` appended),
  `--openai-key <key>` (env `OPENAI_API_KEY`).
- Chats are stored locally by the gateway in
  `~/.pocketharness/adapters/openai.json` and shown in the app under *Chats*.
- It is a plain chat harness: no tools and no approvals. The send queue works
  here too (waiting messages, Send now, edit, remove); attachments are sent
  the way the OpenAI API expects: images as `image_url` parts (data URLs), small
  text files inlined into the message, other files only as a note. Projects
  are not offered.
</details>

<details>
<summary><b>Claude Code CLI</b> (<code>--harness claude</code>)</summary>

Runs `claude -p --output-format stream-json --verbose` for every prompt and
parses its NDJSON stream: reasoning, answers, tool calls with results, model
choice (`sonnet`, `opus`, `haiku`), and conversation resume (`--resume`).

```sh
node bridge/bridge.mjs --harness claude --claude-cwd D:\repo
node bridge/bridge.mjs --harness claude --claude-model sonnet --claude-permission-mode plan
```

- Options: `--claude-command <cmd>` (default `claude`), `--claude-cwd <dir>`,
  `--claude-model <name>`, `--claude-models a,b,c` (list shown in the app
  picker, default `sonnet,opus,haiku`), `--claude-permission-mode default|acceptEdits|plan|bypassPermissions`
  (default `acceptEdits`), `--claude-effort low|medium|high|xhigh|max`,
  `--claude-extra-arg <arg>`, `--claude-timeout <sec>`.
- Parity with Bionic: projects are folders (`--claude-cwd` is the default
  project), chats move between projects, the shell-mode sheet maps onto
  `--permission-mode` (`off` → plan, `manualReview` → default, `autoReview` →
  acceptEdits, `allowAll` → bypassPermissions), `/` lists Claude's own headless
  commands (the list is refreshed from the CLI's `init` event: `/compact`,
  `/clear`, `/context`, `/usage`, `/init`, `/review`, `/security-review`,
  `/mcp`, `/doctor`) and `/compact` runs natively, `/rename` works locally,
  images from tool results open in the viewer. Approval cards come from the
  `PermissionRequest` hook.
- The CLI must be installed and logged in on the PC; chats are stored in
  `~/.pocketharness/adapters/claude.json`.
</details>

<details>
<summary><b>OpenAI Codex CLI</b> (<code>--harness codex</code>)</summary>

Runs `codex exec --json` (and `codex exec resume <thread-id>`) and parses the
JSON event stream: reasoning, messages, shell commands with output, file
changes. The thread id is kept so follow-up prompts continue the conversation.

```sh
node bridge/bridge.mjs --harness codex --codex-cwd D:\repo
node bridge/bridge.mjs --harness codex --codex-model gpt-5-codex
```

- Options: `--codex-command <cmd>` (default `codex`), `--codex-cwd <dir>`,
  `--codex-model <name>`, `--codex-models a,b,c` (list shown in the app
  picker), `--codex-reasoning-effort low|medium|high|xhigh|max`,
  `--codex-extra-arg <arg>`, `--codex-timeout <sec>`.
- Parity with Bionic: projects are folders, chats move between projects, the
  shell-mode sheet maps onto `--sandbox` / `-a` (`off` → `--sandbox read-only`,
  `manualReview` → `--sandbox workspace-write -a on-request`, `autoReview` →
  the CLI default, `allowAll` → `--sandbox danger-full-access -a never`), `/`
  lists `/compact` and `/rename`; `/compact` is summarised by the gateway (a
  digest goes into the next prompt and a fresh CLI session starts), `/rename`
  works locally, images from tool results open in the viewer. Approval cards
  come from the `PermissionRequest` hook.
- The CLI must be installed and logged in on the PC; chats are stored in
  `~/.pocketharness/adapters/codex.json`.
</details>

<details>
<summary><b>Generic CLI command</b> (<code>--harness cli</code>)</summary>

Runs a command for every prompt: the prompt is written to **stdin** (and passed
in `POCKETHARNESS_PROMPT`), **stdout** becomes the assistant answer.

```sh
node bridge/bridge.mjs --harness cli --cli-command "ollama run qwen2.5-coder"
node bridge/bridge.mjs --harness cli --cli-command "my-agent --headless" --cli-cwd D:\repo
```

- Options: `--cli-command <cmd>` (env `POCKETHARNESS_CLI_COMMAND`), `--cli-cwd
  <dir>` (env `POCKETHARNESS_CLI_CWD`), `--cli-timeout <seconds>` (default 600,
  env `POCKETHARNESS_CLI_TIMEOUT`).
- Stop/interrupt kills the whole process tree. A non-zero exit code is shown as
  an error block in the transcript.
- Supports the queue, attachments, projects (folders), chat moves, `/compact`
  (gateway summarisation) and `/rename`. No shell-mode sheet.
- Chats are stored in `~/.pocketharness/adapters/cli.json`. The command is
  started fresh for every prompt, so keep conversation state inside the command
  if you need it.
</details>

<details>
<summary><b>DeepSeek Harness CLI</b> (<code>--harness deepseek</code>)</summary>

Run `dsh --profile headless --json` for every prompt (the prompt goes to
stdin) and parses its NDJSON events: reasoning, text, tool calls with results,
the session (`--session-id` continues the conversation), step statuses and the
final result. Model and reasoning effort can be picked from the app
(`--dsh-model`, `--dsh-models`, `--dsh-effort`, `--dsh-effort-levels`); they are
written into the `dsh` config patch the gateway passes to the CLI.

```sh
node bridge/bridge.mjs --harness deepseek --dsh-cwd D:\repo
node bridge/bridge.mjs --harness deepseek --dsh-permission-mode workspace-write --dsh-approval-policy never
```

- Options: `--dsh-command <cmd>` (default `dsh`), `--dsh-cwd <dir>`,
  `--dsh-model <name>` (provider/model or a bare id), `--dsh-models a,b,c`,
  `--dsh-effort <level>`, `--dsh-effort-levels a,b,c`,
  `--dsh-permission-mode <mode>`, `--dsh-approval-policy ask|never`,
  `--dsh-add-dir <dir>` (repeatable), `--dsh-extra-arg <arg>` (repeatable),
  `--dsh-timeout <sec>`.
- Shell mode: `off` → read-only, `manualReview` / `autoReview` →
  workspace-write with `ask`, `allowAll` → danger-full-access + `never`.
  Approval cards come from the DeepSeek Harness approval hook/plugin the
  gateway installs on first use; a request is answered on the phone (Allow /
  Deny / typed answer) and "Always allow" switches the session to `allowAll`.
- Supports the send queue, attachments (phone uploads and host storage),
  projects (folders), chat moves, `/compact` and `/rename`, tool images and
  Stop.
- Chats live in `~/.pocketharness/adapters/deepseek.json`.
</details>

<details>
<summary><b>Google Antigravity CLI</b> (<code>--harness antigravity</code>)</summary>

Runs `agy --input-format stream-json --output-format stream-json`, sends the
prompt as a JSON user event on stdin and parses the `init` / `step_update` /
`result` stream: text (deltas are joined), tool steps with results, turn
duration and usage. Models come from `agy models` (refreshed when the app opens
the model picker); the conversation continues by its id (`--conversation`).

```sh
node bridge/bridge.mjs --harness antigravity --agy-cwd D:\repo
node bridge/bridge.mjs --harness antigravity --agy-model gemini-4-neon-high --agy-effort high --agy-mode accept-edits
```

- Options: `--agy-command <cmd>` (default `agy`), `--agy-cwd <dir>`,
  `--agy-model <slug>`, `--agy-effort low|medium|high|xhigh|max`,
  `--agy-mode <mode>`, `--agy-add-dir <dir>`, `--agy-skip-permissions`,
  `--agy-arg-prompt` (pass the prompt as a `-p` argument instead of
  stream-json), `--agy-extra-arg <arg>`, `--agy-timeout <sec>`.
- Supports the model and reasoning pickers, the send queue, attachments,
  projects (folders), chat moves, `/compact` and `/rename`, tool images and
  Stop. The shell-mode sheet maps onto `--mode` (`off` → plan, `manualReview` →
  accept-edits, `autoReview` → auto, `allowAll` → `--dangerously-skip-permissions`).
</details>

<details>
<summary><b>Gemini CLI</b> (<code>--harness gemini</code>)</summary>

Runs `gemini --output-format stream-json` (the prompt goes to stdin, which is
the CLI's headless mode) and parses `init` / `message` / `tool_use` /
`tool_result` / `error` / `result` events: answer deltas are joined, tool calls
are shown with results, usage and duration go into the turn summary. The
conversation continues with `--resume <session_id>`.

```sh
node bridge/bridge.mjs --harness gemini --gemini-cwd D:\repo
node bridge/bridge.mjs --harness gemini --gemini-model gemini-2.5-pro --gemini-approval-mode auto_edit
```

- Options: `--gemini-command <cmd>` (default `gemini`), `--gemini-cwd <dir>`,
  `--gemini-model <name>`, `--gemini-models a,b,c` (list offered in the app),
  `--gemini-approval-mode default|auto_edit|yolo|plan` (default `yolo`),
  `--gemini-include-dir <dir>`, `--gemini-extra-arg <arg>`,
  `--gemini-timeout <sec>`.
- Supports the model picker (when `--gemini-model`/`--gemini-models` are set),
  the send queue, attachments, projects (folders), chat moves, `/compact` and
  `/rename`, tool images and Stop. The shell-mode sheet maps onto
  `--approval-mode` (`off` → plan, `manualReview` → default, `autoReview` →
  auto_edit, `allowAll` → yolo). Gemini CLI's own `/compress` does not run in
  headless mode, so `/compact` is summarised by the gateway instead.
</details>

<details>
<summary><b>Qwen Code CLI</b> (<code>--harness qwen</code>)</summary>

Runs `qwen --output-format stream-json` (the prompt goes to stdin) and
understands two event shapes: Claude-like (`system` / `assistant` / `user` /
`result` — reasoning, text, tool_use/tool_result, usage) and Gemini-like
(`init` / `message` / `tool_use` / `tool_result` / `error`). The conversation
continues with `--resume <session_id>`.

```sh
node bridge/bridge.mjs --harness qwen --qwen-cwd D:\repo
node bridge/bridge.mjs --harness qwen --qwen-model qwen3-coder-plus --qwen-approval-mode auto-edit
```

- Options: `--qwen-command <cmd>` (default `qwen`), `--qwen-cwd <dir>`,
  `--qwen-model <name>`, `--qwen-models a,b,c`,
  `--qwen-approval-mode yolo|auto-edit|...` (default `yolo` → `--yolo`),
  `--qwen-extra-arg <arg>`, `--qwen-timeout <sec>`.
- Supports the model picker (when a model is set), the send queue, attachments,
  projects (folders), chat moves, `/compact` and `/rename`, tool images and
  Stop. The shell-mode sheet maps onto `--approval-mode` like Gemini.
</details>

<details>
<summary><b>OpenCode CLI</b> (<code>--harness opencode</code>)</summary>

Runs `opencode run --format json` (the prompt goes to stdin) and parses JSONL
events `step_start` / `text` / `reasoning` / `tool_use` / `step_finish` /
`error`. Models come from `opencode models` (`provider/model`), the
conversation continues with `-s <sessionID>`, attachments are passed with
`-f <file>`.

```sh
node bridge/bridge.mjs --harness opencode --opencode-cwd D:\repo
node bridge/bridge.mjs --harness opencode --opencode-model lmstudio/qwen3-coder --opencode-thinking
```

- Options: `--opencode-command <cmd>` (default `opencode`), `--opencode-cwd
  <dir>`, `--opencode-model <provider/model>`, `--opencode-agent <name>`,
  `--opencode-thinking`, `--opencode-extra-arg <arg>`, `--opencode-timeout
  <sec>`.
- Supports the model picker, the send queue, attachments, projects (folders),
  chat moves, `/compact` and `/rename`, tool images and Stop. No shell-mode
  sheet.
</details>


### 3. Phone — install the app

- Build it yourself (below) or download the APK from GitHub
  [Releases](https://github.com/Dar1ingg4/PocketHarness/releases). After the
  first install the app keeps itself up to date: it checks for new releases
  and installs the APK in-app (see *In-app updates* above).
- Prefer a store-like tracker? [Obtainium](https://github.com/ImranR98/Obtainium)
  follows GitHub Releases and offers each new APK for update without an
  account — tap the badge below on the phone (it opens Obtainium with
  PocketHarness ready to add) or paste
  `https://github.com/Dar1ingg4/PocketHarness` into Obtainium by hand.

  [![Get it on Obtainium](docs/assets/obtainium-badge.png)](https://apps.obtainium.imranr.dev/redirect?r=obtainium://app/%7B%22id%22%3A%22dev.pocketharness.app%22%2C%22url%22%3A%22https%3A//github.com/Dar1ingg4/PocketHarness%22%2C%22author%22%3A%22Dar1ingg4%22%2C%22name%22%3A%22PocketHarness%22%7D)
- **Already have 1.9.0 or older?** Uninstall it before installing 2.0.0:
  installing 2.0.0 over 1.9.0 fails with Android's “conflicts with another
  package” error (the new APK conflicts with the older copy of itself).
  Uninstalling clears app data, so the phone will need access approval again.
- Easiest: on the PC open `http://127.0.0.1:8787/pair` and tap **Scan QR
  code** on the phone — the address and the one-time pairing code are filled in
  automatically. Or tap **Find hosts on Wi-Fi** to pick the PC from the list.
- Or type `IP:port` of the PC, for example `100.64.0.10:8787` (Tailscale) or
  `192.168.1.50:8787` (home Wi-Fi). Save it with **+ Add host** to reconnect
  with one tap later.
- Tap **Connect**: a remembered device signs in at once; a new device asks for
  the remote-control password (or uses the code from the QR) and waits for
  approval on the PC.

### 4. Remote access (recommended for phones)

1. On the PC set a remote-control password:

   ```sh
   node bridge/bridge.mjs --set-password        # asks for the password
   node bridge/bridge.mjs --set-password my-pass
   ```

   It can also be set, changed and cleared on `http://127.0.0.1:8787/admin`
   (opens in a browser on the PC only). The password is stored as a scrypt hash
   in `~/.pocketharness/access.json`.

2. On the phone open the connect screen, enter the PC address and tap
   **Connect**. The PC checks whether it remembers this device: if it does, the
   phone is in without a password. Otherwise the app shows the password field —
   enter the password and a device name → **Request access**. The phone waits
   for approval.

3. On the PC open `http://127.0.0.1:8787/admin`: tick permissions (View /
   Control / Model / Admin, or a preset), keep **Remember this device** ticked,
   press **Approve**. The phone connects automatically and gets its own device
   key derived from the PC's master key — the next time it signs in without a
   password. **Disconnect** on the phone asks whether to keep that trust or
   revoke the device; a plain *Disconnect* also tells the PC right away, so the
   *Remote control* overlay disappears within a moment while the device stays
   remembered.

In the same admin page you can change a device's permissions or **Revoke** it;
CLI equivalents:

```sh
node bridge/bridge.mjs --list-devices
node bridge/bridge.mjs --revoke-device dev_…
node bridge/bridge.mjs --clear-password
```

If a device is revoked while the app is open, the session shows a red
"Access revoked" bar and hides the composer; Home switches to an "Access
revoked" screen with Retry / Change connection.

### 5. Tailscale (from anywhere)

1. Install Tailscale on the PC and on the phone and sign in to the same account.
2. Restart the gateway — its output shows the `Tailscale: http://100.x.y.z:8787`
   line (the Connections window also shows it live, with a switch to turn the
   tailnet listener off).
3. In the app use that address.

Tailscale is free for personal use and everything stays in your tailnet. (LM
Studio's LM Link can coexist with Tailscale — their FAQ says so.)

### Autostart on Windows

`Win+R` → `shell:startup` → put a shortcut to `bridge\start-bridge.cmd` there.

### Desktop app for the PC (Windows)

The same project builds a native Windows application: the control room for the
gateway on this PC. Download `PocketHarness-Setup-<version>.exe` from
[Releases](https://github.com/Dar1ingg4/PocketHarness/releases) — the installer
bundles the desktop app, `bridge\` and the debug scripts (Node.js 22+ must be
installed on the PC) — or build it yourself:

```sh
flutter build windows --release
build/windows/x64/runner/Release/pocket_harness.exe
```

- **Gateway**: *Start gateway* runs `node bridge/bridge.mjs` from the chosen
  folder, *Stop* stops it, and a gateway that is already running is adopted
  automatically. The folder, port, harness, extra args and CDP port are
  remembered in Settings.
- **Overview** — pending access requests (Allow / Deny / Remember this device),
  stats, the gateway card (version, host, harness, port, PID, started at,
  Restart and Stop) and the phone-as-host card.
- **Connections** — Tailscale and Wi-Fi switches, the live `IP:PORT`, numbered
  conditions with green checks and red crosses, and *Allow in Windows
  Firewall*.
- **Pairing** — one-time code with a countdown, QR code and addresses, copy
  address / copy pairing link.
- **Access** — devices (Remembered / Session), a permission editor with
  presets, *Save permissions* and *Revoke access*.
- **Security** — set or remove the remote-control password.
- **Harnesses** — the Bionic CDP status and *Restart Bionic with CDP*, install
  probes for the other harnesses, a **Debug launch** button that opens a
  terminal with the right debug command (`claude --debug`,
  `RUST_LOG=debug codex`, `gemini --debug`, ...) and *Use with gateway*.
- **Logs** — gateway output and the security audit log.
- **Settings** — folder, launch options, Windows autostart (a `PocketHarness`
  entry in HKCU Run), language (15 languages), updates and the same look &
  feel as on the phone: system / light / dark / custom theme with a live
  preview, AMOLED, accent colour with a custom slot, text colour with a custom
  slot, text scale.
- **Updates** — the desktop app checks GitHub Releases on every launch and
  shows an *Update available* banner on Overview. **Settings → Updates** has
  **Check for updates** and **Download and install**: on Windows the installer
  is downloaded in the app and started silently (the app closes while the files
  are replaced); the release workflow also publishes a Linux `.tar.gz` and a
  macOS `.zip`, which the app downloads and reveals in the file manager.
- **Security** also shows when the master key was created and last rotated,
  with a *Rotation recommended* warning after 180 days and the exact command
  to rotate it (`node bridge/bridge.mjs --rotate-master-key`). The **Access**
  page lists each device's last seen time and IP and the approval date/IP.

### Desktop app on macOS and Linux

Releases also carry portable desktop builds from the same sources:
`PocketHarness-<version>-macos.zip` (unzip → `PocketHarness.app`) and
`PocketHarness-<version>-linux-x64.tar.gz` (unpack → run `./pocket_harness`).
The macOS archive is ad-hoc signed, not notarised, so the first launch needs
right-click → **Open** (or `xattr -dr com.apple.quarantine PocketHarness.app`).
The bundles hold the desktop app only; to run the gateway on that machine keep
a checkout of this repository and point **Settings → Folder** at it (or start
`node bridge/bridge.mjs` yourself — the app adopts a running gateway). Phones
connect to a macOS or Linux host exactly as to a Windows one.

**Bionic in debug mode.** `scripts\start-bionic-debug.cmd` (backed by
`scripts/bionic-debug.ps1`) checks `http://127.0.0.1:9222/json/version` and
waits for an open Bionic window (a `page` target in `http://127.0.0.1:9222/json`),
releases the port when a stale `adb.exe` inherited it (`adb kill-server`) and
starts `Bionic.exe --remote-debugging-port=9222`. When Bionic is already
running without CDP, or the port answers but no window is open, the script
says so and offers a restart (`-Restart` skips the question). The gateway's
CDP client also polls `/json` for up to 4 seconds while no page target is
listed, so a Bionic that is still opening its window connects on its own.
`-Json` prints one result line for the desktop app.

## API

Everything except the public auth endpoints requires
`Authorization: Bearer <device token>` (the key of a remembered device or a
live session device; the master key is **not** accepted). Errors use JSON
`{"error": {"code": "...", "message": "..."}}`; an action that is not possible
returns HTTP 200 with `{"ok": false, "error": "<code>"}`.

**View**

| Endpoint | Purpose |
| --- | --- |
| `GET /api/harness` | Active harness: `{id, name, description, capabilities, offlineHint}` |
| `GET /api/health` | Gateway + harness state, hostname, version, `harness`, `adapters` |
| `GET /api/projects` | Projects (or the single *No Project* of a local-chat adapter) |
| `GET /api/projects/:pid/sessions?includeTransient=1` | Sessions of a project |
| `GET /api/projects/:pid/sessions/:sid` | Session metadata |
| `GET /api/projects/:pid/sessions/:sid/blocks?limit=60&before=&head=` | Transcript pages (`before` = older cursor, `head` = poll for changes) |
| `GET /api/projects/:pid/sessions/:sid/export?format=md\|json` | Whole chat as a downloadable Markdown transcript (reasoning, tool calls, diffs, errors) or a JSON bundle (`pocketharness-export` v1); `view` scope, `Content-Disposition` file name |
| `GET /api/projects/:pid/sessions/:sid/queue` | Queued follow-up turns: `{items: [{id, type, text, createdAt, isSteering, scheduledForTimestamp?, attachments}]}` (capability `queue`; `supported: false` otherwise) |
| `GET /api/projects/:pid/files/:storeKey` | Images / attachments (capability `files`); links in transcripts are paths relative to the gateway, the app resolves them against the gateway URL |
| `POST /api/uploads` | Upload a file to the user storage: raw body, `X-File-Name` header (URI-encoded), `Content-Type`; returns `{upload: {id, name, size, mime}}` (`userFiles` scope, capability `attachments`, 25 MB limit) |
| `GET /api/user-files` | Files in the user storage: `{ok, files: [{id, name, size, mime, createdAt}]}`, newest first (`userFiles` scope; kept for 7 days) |
| `POST /api/user-files/remove` `{id}` | Delete a file from the user storage (`userFiles` scope; 404 if it is already gone) |
| `GET /api/host-files?path=` | Browse host storage (`hostFiles` scope): lists a folder — without `path` the first root (the home folder). Returns `{ok, path, parent, roots: [{name, path, kind: "root"}], entries: [{name, path, kind: "dir" or "file", size, mime}], truncated}`. Folders first, hidden entries skipped, 500 entries per page. `403 outside_roots` for paths outside the allowed roots |
| `GET /api/host-files/read?path=&base=` | Preview one host file (`hostFiles` scope) for the chat's file tab: `{ok, kind: "text" or "image" or "binary", name, path, size, mime, text?, truncated?}`. `path` must stay inside the allowed PC roots; `base` (optional) is the folder a relative `path` resolves against — the app sends the chat's working folder. Text comes back as the first 128 KB (`truncated: true` when cut, UTF-16 BOMs decoded), raster images as `kind: "image"` (fetch the bytes from `/raw`), anything else as `kind: "binary"`. Errors: `400 path_required / bad_path / host_file_not_a_file`, `403 insufficient_scope / outside_roots / host_file_unreadable`, `404 host_file_not_found`, `413 host_file_too_large` (25 MB) |
| `GET /api/host-files/raw?path=&base=` | Stream the bytes of one host file (`hostFiles` scope) with a `Content-Type` from its extension — same path rules and limits as `/read`; used for images in the file tab |

**Live events (SSE, gateway 1.9.0+)**

| Endpoint | Purpose |
| --- | --- |
| `GET /api/events` | Server-Sent Events stream (`view` scope, `Accept: text/event-stream`). First frame: `event: hello` `{protocol: 1, streamId, version, serverTime, heartbeatMs: 20000}`; then `control.status` (composer, pending approval, tabs — only when it changes) and, for the focused session, `session.updated` `{projectId, sessionId, headEntryId, totalEntries, generatedAt}` and `queue` `{projectId, sessionId, queue}`. `sessions.changed` `{projectId, generatedAt}` fires when a project's session store or the project list changes. `device.revoked` is sent right before the gateway revokes the device and closes the stream. A `: hb <ms>` comment every 20 s keeps the connection alive and re-checks the device token. Up to 4 streams per device (a new one replaces the oldest) |
| `POST /api/events/focus` `{streamId, projectId, sessionId}` | Point a stream at a session (empty ids = follow nothing). The gateway sends a `session.updated` + `queue` snapshot right away when anything changed; an unknown or foreign `streamId` returns 404 `stream_not_found` |

`/api/health` carries `events: {protocol: 1, heartbeatMs: 20000}` so clients can
tell the hub is there. The stream itself is require-authenticated like every
other `/api/*` route; `403 insufficient_scope` without `view`.

**Control** (capability-gated; `not_supported` when the adapter lacks it)

| Endpoint | Purpose |
| --- | --- |
| `GET /api/control/status` | Control interface state, active composer, pending approval, tabs |
| `GET /api/control/models?projectId=&sessionId=` | Models and reasoning levels (capability `models`) |
| `GET /api/control/billing` | Plan and usage limits (`view` scope, capability `billing`): `{ok, supported, available, generatedAtIso, account: {type, organization}, plan: {name, monthlyPriceMicrodollars} | null, limits: [{category, modelIdentifier, modelLabel, fiveHour?, weekly: {limitMicrocredits, remainingMicrocredits, remainingBasisPoints, resetsAtIso, canFundNextRequest}}]}` — a sanitised view of the harness cloud account cache (no account ids or tokens) |
| `GET /api/control/slash-commands?projectId=&sessionId=` | Built-in slash commands (`send` scope, capability `slashCommands`): `{ok, supported, source: "ui"|"static"|"cli", commands: [{id, keyword, aliases, label, description, mode, args}]}` — Bionic reads the list live from its "/" menu (`mode`: `direct`, `dialog`, `card`, `template`); CLI harnesses return `/compact` and `/rename`, Claude Code also its headless commands |
| `POST /api/control/slash_command` `{projectId, sessionId, command, text?}` | Run a built-in slash command through the harness menu (`command` = id, keyword or label: `compact`, `/compact`, `Compact`; `text` = argument for `/rename`) (capability `slashCommands`) |
| `POST /api/control/prompt` `{projectId, sessionId, text, attachments?: [{id} | {hostPath}]}` | Send a prompt / queue a message, optionally with files (capability `send`). `{id}` = a file from the user storage (`userFiles` scope, removed from storage after a successful send); `{hostPath}` = a file from the host storage (`hostFiles` scope, read from the PC's disk on every send and never removed). Up to 8 files, 30 MB in total. If the whole text is a built-in slash command (`/compact`, `/rename New name`) it runs as that command instead of being sent to the model |
| `POST /api/control/move_session` `{projectId, sessionId, targetProjectId}` | Move a chat to another project (`send` scope, capability `moveSession`, Bionic and CLI harnesses): on Bionic the harness copies the chat under a **new** `sessionId` returned in the answer (`sourceRetained: true` when the original stayed in the source project); on the CLI harnesses the chat keeps its id and `{ok: true, moved: true, sessionId, sourceProjectId, targetProjectId, sourceRetained: false, verified: true}` comes back, a move to another folder starts a fresh CLI session with a handoff digest. Errors: `same_project`, `project_not_found`, `destination_not_found`, `session_not_found`, `session_busy`, `move_failed` |
| `POST /api/control/create_project` `{name, workingDirectory?}` | Create a project on the PC (`send` scope, capability `createProject`, Bionic and CLI harnesses): returns `{ok, project: {id, name, projectType, sessionCount, subSessionCount, totalSessions, shortIdentifier}}` (CLI harnesses also include `workingDirectory`). Errors: `name_required`, `project_name_too_long`, `text_too_long`, `create_project_failed` with the harness's `detail` (for example a missing folder) |
| `POST /api/control/interrupt` `{projectId, sessionId}` | Stop the current turn (capability `interrupt`) |
| `POST /api/control/queue_remove` `{projectId, sessionId, queuedUserTurnId}` | Remove a queued message (capability `queue`) |
| `POST /api/control/queue_edit` `{projectId, sessionId, queuedUserTurnId, text}` | Edit a queued message (capability `queue`) |
| `POST /api/control/queue_steer` `{projectId, sessionId, queuedUserTurnId, steering}` | Toggle *Steer after tools* (capability `queue`) |
| `POST /api/control/queue_send_now` `{projectId, sessionId, queuedUserTurnId}` | Interrupt the current turn and send this message right away (capability `queue`) |
| `POST /api/control/shell_mode` `{projectId, sessionId, mode}` | `off` · `manualReview` · `autoReview` · `allowAll` — shell-command approval policy (`admin` scope, capability `shellMode`) |
| `POST /api/control/model` `{projectId, sessionId, name}` | Pick a model (capability `models`) |
| `POST /api/control/reasoning` `{projectId, sessionId, level}` | Pick a reasoning level (capability `reasoning`) |
| `POST /api/control/answer` `{projectId, sessionId, label, freeForm?}` | Answer a pending approval (capability `approvals`) |
| `POST /api/control/new_chat` | Create a new chat → `{sessionId}` (capability `newChat`) |
| `POST /api/control/open` `{projectId, sessionId}` | Switch the desktop harness to a session (capability `open`) |
| `POST /api/control/eval` `{expression}` | Run JS in the desktop renderer; `admin` scope only (capability `eval`) |

**Access**

| Endpoint | Purpose |
| --- | --- |
| `GET /api/auth/info` | Public: is a password set, gateway version |
| `POST /api/auth/login` `{clientId, token?}` | Public: silent sign-in for a remembered (or live session) device → `{status: "approved", token, scopes, deviceId, remembered}`; anything else → `{status: "password_required"}` |
| `POST /api/auth/request` `{password, deviceName, platform, clientId}` | Public: create an access request (401 `bad_password`, 409 `password_not_set`, 429 `too_many_attempts`) |
| `POST /api/auth/poll` `{requestId, pollToken}` | Public: poll a request; after approval returns the device `token` |
| `GET /api/auth/me` | Who am I: `{deviceId, isMaster: false, scopes, name, platform, remembered, expiresAt}` |
| `POST /api/auth/disconnect` | Phone went offline (plain *Disconnect*): the PC stops showing it as active at once and ends its SSE streams quietly; a remembered device stays remembered, a session-only device is removed |
| `POST /api/auth/revoke-self` | Revoke this device ("Disconnect & revoke access" on the phone); its key stops working at once |
| `GET /admin` (and `/`) | Local admin page (loopback only) |
| `GET /api/admin/overview` | Password state, pending requests, devices |
| `GET /api/admin/net` · `POST /api/admin/net` `{variant, enabled}` | Live Tailscale / Wi-Fi listeners: addresses, conditions checklist (`wifi`, `tailscale`), on/off switch (saved to `config.json`; admin API) |
| `POST /api/admin/net/firewall` | Ask Windows to add the inbound firewall rule for the gateway port (UAC prompt on the PC) |
| `POST /api/admin/password` `{password}` · `/password/clear` | Set / clear the remote-control password |
| `POST /api/admin/approve` `{id, scopes, remember}` · `/deny` `{id}` | Approve / deny a request |
| `POST /api/admin/revoke` `{id}` · `/scopes` `{id, scopes}` | Revoke a device / change its scopes |

**Phone host**

| Endpoint | Purpose |
| --- | --- |
| `GET /api/host/ws` (WebSocket upgrade) | Phone → PC channel: the phone dials out with its device token; requires the `host` scope (401 / 403 otherwise). JSON messages; one host at a time (a newer connection replaces the older one with close code 4000) |
| `GET /api/admin/host` | Host status: connected device, capabilities, permissions (`screen`, `accessibility`, `shell`) — loopback only |
| `POST /api/admin/host/command` `{method, params, timeoutMs?}` | Run a host command: `status`, `screenshot`, `ui_dump`, `tap`, `tap_text`, `long_press`, `swipe`, `type`, `key`, `shell`, `open_app` — loopback only; `409 host_not_connected`, `502 host_error`, `504 host_timeout` |
| `POST /api/admin/host/disconnect` `{deviceId?}` | Close the host socket (code 4001); the phone shows *Stopped on the PC* and waits for **Reconnect** — loopback only |

`node bridge/mcp.mjs` (stdio, zero dependencies) exposes the phone host to any
MCP-capable harness as `phone_*` tools; `--status` prints the host status.

Scopes: `view`, `send`, `models`, `admin`, `userFiles`, `hostFiles`, `host`. The admin API accepts a loopback
request with the `X-PocketHarness-Admin: 1` header (which a third-party web page
cannot send) or a device with the `admin` scope. The host endpoints
(`/api/admin/host*`) are stricter: loopback only.

Error codes include `not_supported`, `harness_unavailable`, `session_busy`,
`no_api_key`, `model_required`, `command_failed`, `command_timeout`,
`cli_not_configured`, `session_not_in_sidebar`, `wrong_active_session`,
`model_not_found`, `free_form_required`, `choice_not_found`, `not_working`,
`queue_item_gone`, `queue_item_has_attachments`, `queue_item_empty`,
`queuedUserTurnId_required`, `bad_shell_mode`, `interrupt_timeout`,
`session_became_busy`, `attachment_not_found`, `too_many_attachments`,
`attachments_too_large`, `too_large`, `unknown_slash_command`,
`slash_command_not_found`, `slash_menu_not_opened`, `slash_command_failed`,
`unexpected_arguments`, `dialog_not_found`, `rename_input_not_found`,
`save_button_not_found`, `host_file_not_found`, `host_path_not_found`,
`host_file_not_a_file`, `host_file_too_large`, `host_file_unreadable`,
`bad_reasoning_level`, `level_required`, `attachment_missing`,
`attachment_write_failed`, `text_too_long`,
`host_path_not_a_directory`, `host_path_denied`, `outside_roots`,
`host_roots_unavailable`, `path_required`.

## Security

- The master key (192 random bits, stored only on the PC in `config.json`,
  mode 0600) is never printed, never shown and never accepted as a login. It
  is only the root secret for remembered devices: each one gets its own key
  `phd_… = HMAC-SHA256(masterKey, "pocketharness-device-key-v1:" + deviceId)`.
  `access.json` stores no token hashes for them (nothing to steal), and
  replacing the master key revokes every remembered device.
- All `/api/*` endpoints require `Authorization: Bearer <device key>`: a key
  derived from the master key for a remembered device, or a random key for a
  session device (kept in memory only, SHA-256 hash).
- A remembered device is bound to the phone's `clientId`: `POST /api/auth/login`
  lets it in only when the client id and the device key belong to the same
  device; any other answer is just `password_required`, so the endpoint does
  not reveal whether a device exists.
- The only public endpoints are `/api/auth/info`, `/api/auth/login`,
  `/api/auth/request` and `/api/auth/poll`. Passwords are checked against a
  scrypt hash; 8 failures in 10 minutes lock the endpoint for 5 minutes
  (`429 too_many_attempts`). Silent sign-in attempts are limited separately
  (120 failures per IP in 5 minutes), so a stolen token cannot be brute-forced.
- **Pairing QR codes** (`/pair`, shown on loopback only) contain the address
  and a random one-time code (unambiguous alphabet, 8 characters, 5 minutes,
  single use). The code only authorises *creating an access request* — the PC
  owner still approves it and picks permissions; 10 wrong codes in 5 minutes
  block the endpoint. The QR never contains the password, a device key or the
  master key.
- **LAN discovery** answers a UDP probe on the gateway port with hostname,
  harness id, version and local addresses only — the same data the phone gets
  from `/api/auth/info`. Turn it off with `--no-discovery` or
  `"discovery": false` in `config.json`.
- **Audit log:** security events (login approved/rate-limited, password and
  pairing-code rejections, access request created/approved/denied, device
  revoked, overlay Stop / Revoke access decisions, master-key rotation) are
  written to `~/.pocketharness/audit.jsonl`; secrets never are. The admin page
  shows the latest events under **Security log**; `--list-audit [n]` prints
  them on the console.
- **Master key rotation:** `node bridge/bridge.mjs --rotate-master-key` writes a
  new root key to `config.json`; after a gateway restart every remembered
  device key stops working and those devices must request access again.
- **TLS:** `--tls-cert/--tls-key` switches every listener to HTTPS (TLS 1.2+).
  Use a certificate the phone trusts; the app accepts `https://host:port`
  anywhere an address is entered (the QR carries `tls=1`).
- **Response hardening:** `X-Content-Type-Options: nosniff`, `X-Frame-Options:
  DENY`, `Referrer-Policy: no-referrer`, `Permissions-Policy` on API responses
  and a CSP with `frame-ancestors 'none'` on the local pages.
- Scopes are checked on every route; missing scope → `403 insufficient_scope`.
  A device can always revoke itself (`/api/auth/revoke-self`).
- Pending requests expire after 5 minutes; session devices after 24 hours or a
  gateway restart. Approving a remembered device again from the same phone
  replaces its old record and key.
- The admin page is served on loopback only. `/api/admin/*` allows loopback with
  `X-PocketHarness-Admin: 1` or a device with the `admin` scope.
- **Phone as a host** is a separate `host` permission and an outgoing WebSocket
  from the phone (`/api/host/ws`). The host admin API (`/api/admin/host*`) is
  loopback-only, so nothing on the network — not even a device with the `admin`
  scope — can drive another device's screen; only processes on the PC (the MCP
  server, the admin page) can. Screen capture, Accessibility and the
  app-sandbox shell are opt-in on the phone with a first-run explanation;
  Stop / Revoke on the PC closes the host socket and the phone does not
  reconnect by itself.
- Viewing Bionic never writes to its files (SQLite is opened read-only). Control
  uses Bionic's UI over CDP, which listens on loopback (`127.0.0.1:9222`) only.
- File access is split into two opt-in permissions. `userFiles` lets a device
  upload files (25 MB max) into `~/.pocketharness/uploads` and attach those; the
  store is cleaned of files older than 7 days. `hostFiles` lets a device list
  folders and attach files on the PC, but only inside the allowed roots (home,
  Desktop, Documents, Downloads, Pictures and the Windows drives by default;
  override with `POCKETHARNESS_HOST_ROOTS`). Paths are resolved and symlinks
  followed before the containment check, hidden entries are not listed, and
  files over 25 MB are refused. With the same `hostFiles` permission a device
  can also preview a file inside those roots: `/api/host-files/read` returns at
  most the first 128 KB of a text file (or only its name, size and type for
  images and binaries) and `/api/host-files/raw` streams raster images — that
  is what the chat's file tab uses. Paths outside the roots and symlinks that
  lead out of them stay refused, and attachments sent to the harness are still
  read from the PC's disk at send time only.
- The gateway is not meant for the public internet: use home Wi-Fi or
  Tailscale. Do not port-forward 8787 on your router.
- Without `--tls-cert/--tls-key` the gateway speaks plain HTTP. Over Tailscale
  traffic is encrypted by the tunnel; on untrusted Wi-Fi use TLS (the gateway's
  own `--tls-cert/--tls-key` or a reverse proxy) or Tailscale.
- **HTTPS with a self-signed certificate (TOFU).** When the gateway serves
  HTTPS with a certificate Android does not know, the first sign-in fails the
  handshake and the app shows the certificate's **SHA-256 fingerprint** —
  compare it with the one the gateway prints at startup (`TLS certificate
  SHA-256: …`) and press **Trust and connect**. The fingerprint is pinned per
  origin (`https://host:port`) in the app; if the certificate ever changes the
  app asks again instead of accepting it silently. Images in the chat are
  fetched through the same pinned transport. Cleared app data forgets pins.
- In-app updates come from the GitHub Releases feed over HTTPS and are handed
  to Android's package installer, which refuses an APK signed with a different
  key — an update installs only over a build signed with the same key.

## Limitations

- **Phone as a host** (the PC agent controls the phone) is Android-only for
  now: the host lives in the Android app (screen capture, accessibility
  service, shell as the app's uid). A desktop viewer on the same protocol is
  possible later. Keep the Host screen open while hosting; on Android 13+
  installed from an APK the Accessibility switch needs *App info → ⋮ → Allow
  restricted settings* first (the app shows a hint with an App info button).
- **Bionic adapter:** control goes through Bionic's UI, so an action switches
  Bionic's active tab to the managed session (like clicking it in the sidebar).
  Pending approvals are read from the active composer; an approval waiting in
  another chat is shown as "Approval needed in another chat". Transient
  sub-sessions are view-only. The set of reasoning levels depends on the model.
  A message sent while the session is busy is queued by Bionic; Stop interrupts
  only the current turn. Bionic must run with `--remote-debugging-port=9222`
  for control (otherwise view-only).
- **Attachments** work with Bionic, Claude, Codex, DeepSeek Harness,
  Antigravity, Gemini, Qwen, OpenCode, the generic CLI adapter and the
  OpenAI-compatible API (images as `image_url` parts, small text files inlined,
  other files only as a note). Uploading from the phone and attaching
  user-storage files need
  the `userFiles` permission; browsing the PC in host storage and attaching
  files from it need `hostFiles`. A device that was paired before these
  permissions existed keeps working for everything else and shows a hint in the
  Attach files sheet until the PC ticks the permissions on the admin page.
  CLI adapters copy attachments into `~/.pocketharness/adapters/files/<session>/`
  under readable names and list their paths in the prompt (OpenCode also
  passes `-f <file>`); limits are 8 files and 30 MB per message.
- **Usage limits** for Bionic come from the cloud account cache
  (`~/.lmstudio/apps/bionic/.internal/cloud-account.json`), which Bionic itself
  refreshes while it runs. Without a signed-in cloud account the sheet says
  there is no billing data yet.
- **Send queue** works with every adapter (including the OpenAI-compatible
  API):
  for the CLI adapters (Claude, Codex, DeepSeek, Antigravity, Gemini, Qwen,
  OpenCode, CLI) the gateway keeps the queue itself — a prompt sent while a
  turn is running comes back with `queued: true`, the next item starts by
  itself after a normal finish, and after Stop the queue waits for you.
  Listing, editing, reordering, removing and **Send now** work wherever the
  queue exists; **Steer** as a separate mode exists only for Bionic (CLI
  adapters keep the flag, but the message still runs after the current turn).
  **Shell mode** works with Bionic (its own menu), Claude Code
  (`--permission-mode`: off → plan, manualReview → default, autoReview →
  acceptEdits, allowAll → bypassPermissions), Codex (`--sandbox` / `-a`: off →
  read-only, manualReview → workspace-write + on-request, autoReview → the CLI
  default, allowAll → danger-full-access + never), Antigravity (`--mode` /
  `--dangerously-skip-permissions`) and Gemini/Qwen (`--approval-mode`: off →
  plan, manualReview → default, autoReview → auto_edit, allowAll → yolo).
  as does DeepSeek Harness (`off` → read-only, `manualReview`/`autoReview` →
  workspace-write + `ask`, `allowAll` → danger-full-access + `never`).
  OpenCode, the generic CLI and the OpenAI-compatible API report
  `not_supported` and the app hides that button. With Bionic, editing,
  Send now and Steer go through the desktop UI, so queued messages that carry
  attachments can only be removed from the phone (Bionic re-inserts attachment
  chips only for composer text). Changing the shell mode needs the `admin`
  permission; a `send`-only device gets a clear message.
- **Slash commands** exist for every adapter except the OpenAI-compatible
  API. With Bionic they follow its menu: Compact, Archive and Fork run right
  away; Rename Session is filled from `/rename <new name>`; Code Review and
  Create/Install Skill open a wizard card or a template chip in Bionic on the
  PC and the app tells you to finish them there. Bionic only runs a command
  when its menu option is picked, so the gateway types `/` + the command name
  and clicks the option. With the CLI adapters `/` lists `/compact` and
  `/rename`; Claude Code adds its own headless commands (the list is refreshed
  from the CLI's `init` event: `/clear`, `/context`, `/usage`, `/init`,
  `/review`, `/security-review`, `/mcp`, `/doctor`). `/compact` runs as Claude
  Code's own headless command there and as gateway summarisation for the other
  CLIs (a digest of the chat is fed into the next prompt and a fresh CLI
  session starts), `/rename <new name>` works locally everywhere. A `/word`
  that is not a built-in command is sent as ordinary text.
- **Live updates:** the SSE stream (`/api/events`) exists in gateway 1.9.0+.
  Older gateways answer 404 and the app silently falls back to polling every
  2.5 s; the same fallback runs while the stream is reconnecting. On the
  Bionic adapter the gateway watches the projects folder (`fs.watch` on
  `projects/<id>/.internal/ng-sessions*`) and debounces the events; on a slow
  network drive the watcher may lag, and a missed event is repaired by the
  reconnect snapshot or the Refresh button. Adapters without a file watcher
  (CLI, OpenAI-compatible) are polled once a second, so `sessions.changed`
  still fires when a run finishes.
- **Notifications** are Android-only and driven by the SSE stream (gateway
  1.9.0+). Approval buttons come from every adapter that offers approval
  cards (Bionic, Claude Code, Codex CLI, DeepSeek Harness, Antigravity, Gemini,
  Qwen, OpenCode); the others report working/finished from their session list.
  Alerts arrive while the app is running or kept in the background by the
  foreground service; swiping the app away from Recents stops the service and
  closes the connection until the app is opened again. Android 13+ needs the
  notification permission — without it everything else works, just without
  alerts.
- **Auto-compact** needs a harness with the `slashCommands` capability (Bionic
  and every CLI adapter) and a device with the `send` scope; the button is
  hidden otherwise.
  It fires only while the session is idle and the reported context is at or
  above the threshold, once per crossing, and waits 60 seconds after an error.
- **Overlay:** shown only with the Bionic adapter (CDP) and only while a remote
  device was active in the last 60 seconds; after a minute of silence it hides
  itself. Every active connection has its own cell with its own **■ Stop** and
  **Revoke access** buttons. **■ Stop** disconnects that device immediately:
  the phone loses access at once. A remembered device is only put on hold —
  the phone cannot sign in until the PC answers `Revoke access?`: **✓** removes
  it from the remembered devices for good, **✕** keeps it remembered and
  releases the hold; an unanswered question times out after 60 seconds and
  keeps the device remembered too. Session devices (not remembered) are revoked
  at once with no question. **Revoke access** in a cell disconnects the device
  and removes it from the remembered devices right away, without asking; while
  a question is open the cells of the other devices stay in place. Collapsed
  to the “!” square, a badge in the bottom-right corner shows how many
  connections are active. A plain **Disconnect** on the phone (or losing its
  last SSE stream) clears the active device at once, so the overlay disappears
  promptly; the device stays remembered. After Stop the app sends no requests
  to the PC and waits for **Reconnect** (or for the *Auto-reconnect after Stop
  on the PC* setting). A cold start never signs in by itself: the connect
  screen opens with the last host filled in, and after a Stop it also shows
  the notice. The Stop square in the app's composer is different: it
  interrupts the agent's current turn.
- **Network listeners:** without `--host` the gateway binds `127.0.0.1`, the
  Tailscale address and the Wi-Fi/LAN address as separate sockets, switched in
  the Connections window (`http://127.0.0.1:8787/connections`, local PC only).
  A variant is shown as unavailable with its conditions when the adapter has no
  IPv4 address (Tailscale disconnected / no Wi-Fi), the network profile is
  Public, Windows Firewall blocks the port (netsh rules are parsed without
  administrator rights; a localized netsh output may hide the rule check) or
  the listener could not start (port is taken). Only IPv4 addresses are used.
- **OpenAI-compatible adapter:** plain chat — chats live in the gateway's JSON
  file, not in the server; no approvals or tools. The queue and attachments
  (vision images, inlined text files) are supported. Extra
  request fields can be added with `--openai-extra-body '{...}'` (env
  `POCKETHARNESS_OPENAI_EXTRA_BODY`), and reasoning levels
  (`--openai-reasoning-levels low,medium,high`, env
  `POCKETHARNESS_OPENAI_REASONING_LEVELS`, default
  `--openai-reasoning-effort`) turn on the reasoning picker in the app — the
  chosen level is sent as `reasoning_effort`. For example the DeepSeek API:
  `--harness openai --openai-base https://api.deepseek.com/v1 --openai-key sk-...`.
- **CLI adapter:** one process per prompt (the prompt goes to stdin and to
  `POCKETHARNESS_PROMPT`); conversation memory depends on the command you run.
  Queue, attachments, projects (folders), chat moves, `/compact` (gateway
  summarisation) and `/rename` are supported; no approvals, model list or
  shell-mode sheet.
- **Claude / Codex adapters:** one CLI process per prompt (queued one after
  another while a turn is running; Stop kills the process tree). Conversation
  state is resumed through the CLI's session id (`--resume` / `codex exec
  resume`). Claude offers the three model aliases `sonnet`, `opus`, `haiku`,
  the list can be extended with `--claude-models a,b`, and effort is passed as
  `--effort low|medium|high|xhigh|max` (`--claude-effort`); Codex uses the CLI
  default model unless `--codex-model` is set, `--codex-models a,b` adds a model
  list, and `--effort` is used when `codex exec --help` knows it (otherwise
  `-c model_reasoning_effort`). Queue and attachments are supported; approval
  cards work through each CLI's `PermissionRequest` hook (see *Approvals on the
  phone for CLI harnesses* below) — interactive tools such as
  `AskUserQuestion` are denied right away. Projects are folders on the PC
  (chat moves keep the same session id; a move to another folder starts a
  fresh CLI session with a handoff digest of the previous conversation),
  shell modes and slash commands work as described above, tool-result images
  open in the viewer. Chats live in `~/.pocketharness/adapters/<id>.json`.
  Both CLIs run with the permissions of the PC user —
  `--claude-permission-mode acceptEdits` (default) lets Claude edit files in
  the working directory.
- **DeepSeek Harness / Antigravity / Gemini / Qwen / OpenCode adapters:** one
  CLI process per prompt; the prompt goes to **stdin** (multi-line arguments
  are cut by `cmd.exe` on Windows, so the CLI must read the task from stdin:
  `dsh --profile headless --json`, `agy --input-format stream-json`,
  `gemini --output-format stream-json`, `qwen --output-format stream-json`,
  `opencode run --format json`; Antigravity has `--agy-arg-prompt` for the
  `-p` style). Queue and attachments are supported; projects are folders on
  the PC (chat moves included), slash commands (`/compact`, `/rename`) work
  through the gateway, tool-result images open in the viewer. Approval cards
  come from the approval hook / plugin each CLI gets (DeepSeek Harness: config
  patch + plugin; Antigravity, Gemini, Qwen: settings hook; OpenCode: plugin);
  a request the CLI cannot forward (for example an interactive question tool)
  is denied right away. Shell modes exist for Antigravity, Gemini, Qwen and
  DeepSeek Harness; OpenCode has no reliable permission flag to map onto.
  Gemini CLI's own `/compress` does not run in headless mode, so `/compact` is
  summarised by the gateway there. Model lists come from `agy models` and
  `opencode models`, for Gemini/Qwen only when `--gemini-model`/`--gemini-models`
  or `--qwen-model`/`--qwen-models` are given, and for DeepSeek Harness from
  `--dsh-model`/`--dsh-models`; reasoning is supported by Antigravity
  (`--agy-effort`) and DeepSeek Harness (`--dsh-effort`). Chats live in
  `~/.pocketharness/adapters/<id>.json`.
- **LAN discovery** needs UDP on the same port number as HTTP and works within
  one broadcast domain; routers or phones that block broadcast may hide the
  PC — type the address instead. One-time pairing codes are single-use; the
  `/pair` page refreshes them automatically when they expire.
- **In-app updates** are Android-only and follow the release GitHub marks as
  *Latest* that carries an `.apk` asset; a release without an APK shows a note
  to download it manually. Pre-releases are not offered.
- **Fresh install once when coming from 1.9.0 or older, or from 2.0.0:**
  Android rejects installing 2.1.0 over 1.9.0 or 2.0.0 with the “conflicts
  with another package” error, because those releases were signed with
  different keys (2.0.0 was built with a temporary CI key). Uninstall
  PocketHarness first, then install the 2.1.0 APK. Uninstalling clears local
  app data — the phone will have to request access on the PC again
  (remote-control password + approval). Starting with 2.1.0 every release is
  signed with the same project release key, so later in-app updates install
  in place.
- One harness per gateway process: restart the gateway with another `--harness`
  to switch (the phone just reconnects to the same address — or run several
  gateways on different ports and save each as a quick-connect host).
- The admin page is available in a browser on the PC only (loopback); from the
  phone use the app.

## Project layout

```
bridge/
  bridge.mjs              gateway: HTTP API, access control, admin page, overlay, adapter host
  events.mjs              SSE hub: GET /api/events, POST /api/events/focus, heartbeat, focus, revoke notices
  adapters/
    index.mjs             adapter registry + contract; --list-harnesses
    bionic.mjs            LM Studio Bionic (SQLite read-only + CDP control)
    claude.mjs            Claude Code CLI adapter (stream-json, resume, model aliases, --effort)
    codex.mjs             OpenAI Codex CLI adapter (codex exec --json, resume, effort, model list)
    deepseek.mjs          DeepSeek Harness CLI (dsh --profile headless --json, NDJSON, resume)
    antigravity.mjs       Google Antigravity CLI (stream-json, models from agy models, effort, conversations)
    gemini.mjs            Gemini CLI and Qwen Code CLI (stream-json, stdin prompt, resume)
    opencode.mjs          OpenCode CLI (run --format json, models from opencode models, -f attachments)
    openai.mjs            OpenAI-compatible /v1/chat/completions adapter (extra body, reasoning)
    cli.mjs               generic command-line adapter
    agentcli.mjs          shared runner for CLI harnesses: process per prompt, JSONL, queue, attachments, reasoning, interrupt, projects (folders), chat moves with handoff digest, slash commands (/compact, /rename), tool images
    store.mjs, errors.mjs shared helpers (JSON chat store, errors)
  auth.mjs                password (scrypt), access requests, devices, per-device keys derived from the master key, scopes, rate limit
  control.mjs, cdp.mjs    Bionic UI control over CDP (composer, model picker, queue, shell mode, "/" command menu)
  uploads.mjs             user storage: phone uploads (~/.pocketharness/uploads, kept 7 days, listed/removed over the API)
  hostfiles.mjs           host storage: folder listing + file preview/stream inside the allowed PC roots (hostFiles scope)
  indicator.mjs           "Remote control" overlay in the Bionic window (per-device cells with Stop / Revoke access, collapse with active-count badge, Revoke access? prompt)
  kick.mjs                Stop / Revoke access flow: immediate disconnect, temporary hold of remembered devices
  net.mjs                 PC listeners: interface detection, Windows firewall probe (netsh/PowerShell), status conditions, listener manager
  connections.html        Connections window: Tailscale / Wi-Fi switches, live IP:port, numbered conditions (✓/✗)
  connections.cmd         Windows launcher: opens the Connections window as a small Edge app window
  tray.ps1                Windows tray icon: state, pending access requests (Allow/Deny), Tailscale / Wi-Fi switches, menu, notifications
  tray.cmd                Windows launcher: starts the tray icon hidden (powershell -File tray.ps1)
  pair.html               pairing page http://127.0.0.1:8787/pair: QR code, one-time code, addresses (loopback only)
  qr.mjs                  pairing URI, QR module matrix and SVG (vendored MIT qrcode-generator, vendor/)
  discovery.mjs           UDP LAN discovery responder (probe → hostname/addresses/harness)
  audit.mjs               JSONL security audit log (~/.pocketharness/audit.jsonl, ring buffer, formatting)
  admin.html              local admin page http://127.0.0.1:8787/admin (devices, requests, security log)
  start-bridge.cmd        Windows launcher
  test/                   node --test suites + mock OpenAI / CLI / Claude / Codex harnesses (parity.test.mjs: CLI harnesses at Bionic parity; net.test.mjs: listeners, netsh rules, conditions)
scripts/
  start-bionic-debug.cmd  starts Bionic with --remote-debugging-port=9222
  bionic-debug.ps1        CDP check, frees the port from adb, restarts Bionic without CDP, -Json for the desktop app
lib/
  main.dart               startup gate: role picker / connect screen with the saved host (never an automatic sign-in), update checks
  api.dart, models.dart   HTTP client, data models, scopes, harness capabilities
  events.dart             SSE client: events, focus, reconnect with backoff, polling fallback state
  notification_center.dart  agent notifications from SSE: working / approval / finished / disconnected, foreground service, auto-compact trigger
  notifications.dart      Android notification channel bridge (alerts, action buttons, foreground service)
  auto_compact.dart       per-session auto-compact config and store (SharedPreferences)
  transcript.dart         transcript items: user/text blocks, collapsible work groups (counts, durations)
  device_identity.dart    persistent clientId + per-host device keys (passwordless login)
  saved_hosts.dart        quick-connect hosts (SharedPreferences)
  qr_payload.dart         pairing QR parsing (pocketharness://pair?…, http(s) links, host:port)
  discovery.dart          LAN discovery: UDP probe, answer parsing, broadcast targets
  drafts.dart             per-session composer drafts (SharedPreferences)
  control_text.dart       reasoning/model labels and error texts
  slash_commands.dart     "/" command parsing, filtering and send planning
  platform_native.dart    Android platform channel: speech diagnosis (mic permission, AppOps, recognizer), settings shortcuts
  updater.dart            GitHub Releases check, version compare, APK download/cache, installer channel
  widgets/attachments_sheet.dart  Attach files sheet: user storage (upload/list/delete) + host storage (folder browser)
  widgets/auto_compact_sheet.dart  Auto-compact sheet: per-session switch + context threshold
  widgets/limits_sheet.dart       Billing-style sheet: plan and weekly / 5-hour usage limits
  l10n.dart               UI localization engine (English source keys, {0} placeholders, System + per-language picker)
  l10n/*.dart             translation tables: ru, uk, de, fr, es, it, pt, pl, tr, vi, id, ja, ko, zh (add a file + a table entry for a new language)
  widgets/l10n_text.dart  drop-in Text widget that translates its string at build time
  theme.dart              palette (dark, AMOLED, light, custom) and theme previews for the cards
  theme_controller.dart   theme, accent colour, text colour and font scale preferences (SharedPreferences)
  screens/                connect / qr_scan (camera QR scanner) / access_pending / home (sidebar) / session (transcript + composer)
  widgets/                transcript blocks, Markdown, composer, model sheet, update dialogs, attachments & limits sheets,
                          voice problem dialog (fix for error_permission), brand_logo.dart (emblem + wide lockup)
  desktop/                desktop app (Windows): gateway, connections, pairing, access, security,
                          harnesses with debug launch, logs, settings, themes and colour palettes
test/                     Flutter widget tests (auth flow, QR/discovery, drafts, session UX, update service, features,
                          slash commands, storage, limits, Stop auto-reconnect, notifications,
                          auto-compact, keyboard focus, branding)
docs/GUIDE.md, GUIDE.ru.md  short "connect any harness in 3 steps" guide (EN / RU) with the desktop app pages
docs/screenshots/        phone screenshots (en/ru) and desktop app screenshots (desktop/en, desktop/ru)
CHANGELOG.md, CONTRIBUTING.md, SECURITY.md, .github/  release notes, contributor guide, security policy, CI + release workflow
assets/branding/          logo.png (app emblem), logo_wide.png (README banner), logo_wide_blend.png (in-app wide lockup),
                          logo.svg (monochrome vector trace of the emblem)
android/, pubspec.yaml    Flutter Android project (adaptive launcher icon: mipmap-anydpi-v26/ic_launcher.xml)
windows/                  native Windows shell: runner, window title, app icon
```

## Writing an adapter

An adapter is one file in `bridge/adapters/` registered in
`bridge/adapters/index.mjs`. It exports a factory returning an object with:

```
id, name, description, capabilities[], offlineHint?, dataInfo?
healthExtra() -> object                      extra fields for /api/health
projects() -> { projects: [...] }
sessions(pid, { includeTransient }) -> { project, counts, sessions }
session(pid, sid) -> { project, session, headEntryId, totalEntries }
blocks(pid, sid, { head, before, limit }) -> BlocksPage
file(pid, key) -> { path, size, mime }      capability "files"
controlStatus() -> status payload
controlModels({ pid, sid }) -> models payload  capability "models"
controlAction(action, body) -> action result
slashCommands({ pid, sid }) -> { commands: [...] }  capability "slashCommands"
billing() -> { plan, limits, ... }           capability "billing"
evaluate(expr) -> JSON value                 capability "eval"
watch(onChange) -> { close() } | null        optional: call onChange() when sessions change (SSE sessions.changed)
close()
```

Capabilities: `view, send, interrupt, approvals, models, reasoning, newChat,
open, files, eval, queue, attachments, shellMode, slashCommands, billing,
moveSession, createProject`. The gateway rejects unsupported actions with
`not_supported`, and the app hides controls the active harness lacks. The
`openai.mjs` adapter is a short template for a plain chat harness; the CLI
harnesses share `agentcli.mjs`, which adds queue, projects, chat moves, slash
commands and images. `store.mjs` has the shared JSON chat store and paging
helpers.

## Development

```sh
# gateway tests (OpenAI adapter, CLI adapter, access control, uploads/queue/scopes)
node --test bridge/test/*.test.mjs

# Flutter
flutter pub get
flutter analyze
flutter test
flutter run --flavor github         # Android has two flavors: github (GitHub APK) / play (Play Store)
flutter build apk --release --flavor github   # → build/app/outputs/flutter-apk/app-github-release.apk
flutter build appbundle --release --flavor play --dart-define=PH_PLAY_BUILD=true
                                     # Play AAB → build/app/outputs/bundle/playRelease/app-play-release.aab
flutter build windows --release      # desktop app → build/windows/x64/runner/Release/

# local update-feed test: point the app at another Releases JSON
flutter build apk --release --flavor github --dart-define=PH_UPDATE_FEED=http://10.0.2.2:8899/latest.json

# Windows installer (Inno Setup 6): bundles the desktop build, bridge/ and scripts/
iscc /DAppVersion=2.7.1 installer\pocketharness.iss   # → build\installer\PocketHarness-Setup-2.7.1.exe
```

**Flavors.** `github` keeps the in-app APK updater (`REQUEST_INSTALL_PACKAGES`);
`play` removes that permission (`android/app/src/play/AndroidManifest.xml`) and
is built with `PH_PLAY_BUILD=true`, which turns the GitHub update check off —
Google Play updates the app itself. `docs/play/GOOGLE_PLAY.md` has the publishing
guide and store listing texts; `PRIVACY.md` and `docs/privacy.html` are the
privacy policy.

CI runs the gateway tests and `flutter analyze` / `flutter test` on every push
(`.github/workflows/ci.yml`). Pushing a `v*` tag runs the same checks and
publishes a GitHub Release with the built APK, the Play AAB and the Windows
installer (`release.yml`); the release workflow can also be started by hand from
the Actions tab.

**Demo harness.** `node bridge/bridge.mjs --demo` (set the remote-control
password first) runs PocketHarness with a tiny built-in echo agent and approves
new devices on the spot (session only: view, send, models, files — never admin,
never remembered). The same agent also works without auto-approval as
`--harness cli --cli-command "node bridge/demo-agent.mjs"`. No AI CLI or API
key needed — handy for a first look, for tests and for store reviewers.

**Thank the author.** The swipe menu has a *Thank the author* entry. Donation
channels are read from `docs/support.json` on every open — currently Boosty
(<https://boosty.to/dar1ingg/donate>, one-time or monthly, cards in rubles, US
dollars and euros) — followed by the free ways to help (GitHub star, issues,
copy link). Icon keys: favorite, star, card, crypto, coffee, telegram, bolt, so
a channel can be added or changed on GitHub without a new app release. All ways
to help are also on the [support page](https://dar1ingg4.github.io/PocketHarness/support.html).

**Approvals on the phone for CLI harnesses.** Every named CLI harness forwards
its tool-permission hook or plugin to the gateway (loopback
`POST /api/internal/approval`), and the phone answers with the same Allow /
Deny card as for Bionic (`POST /api/control/answer`, capability `approvals`):
Claude Code, Codex CLI and Qwen Code use a `PermissionRequest` hook
(`bridge/approval-hook.mjs`), Gemini CLI a `BeforeTool` and Antigravity a
`PreToolUse` hook (`bridge/approval-gate-hook.mjs`), DeepSeek Harness an
`approval/request` plugin (`bridge/plugins/dsh-approval.mjs`) and OpenCode a
`permission.ask` plugin (`bridge/plugins/opencode-approval.js`). Claude gets a
per-run `--settings` override, Qwen a per-run settings file
(`QWEN_CODE_SYSTEM_SETTINGS_PATH`), Gemini a per-run system settings file and
Codex `-c hooks.PermissionRequest=... --dangerously-bypass-hook-trust -a
on-request` when `codex exec --help` supports hooks; Antigravity registers
its hook in the hooks file without removing the user's own entries. The
generic `cli` command has no approval channel. Each harness can opt out with
`--no-claude-approvals`, `--no-codex-approvals`, `--no-dsh-approvals`,
`--no-agy-approvals`, `--no-gemini-approvals`, `--no-qwen-approvals` or
`--no-opencode-approvals` (or `POCKETHARNESS_<ID>_APPROVALS=0`, for example
`POCKETHARNESS_DSH_APPROVALS=0`).

**Release signing.** Official APKs are signed with the PocketHarness release
key: `release.yml` restores it from the repository secrets
`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`
and `ANDROID_KEY_PASSWORD` into `android/key.properties` (git-ignored).
A local build uses its own `android/key.properties` pointing at a keystore,
or falls back to the debug key — fine for testing, but such an APK will not
install over an official release.

## License

[MIT](LICENSE) © Dar1ingg4
