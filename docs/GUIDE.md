# Connect PocketHarness to any harness in 3 steps

You need: **Node.js 22+** and the **PocketHarness desktop app** for Windows on
the PC (or the repository checked out and `node bridge/bridge.mjs`), the
**PocketHarness APK** on an Android phone, and the phone on the same Wi-Fi as
the PC (or both in [Tailscale](https://tailscale.com) — free for personal use).

## 1. PC — start the desktop app

Install `PocketHarness-Setup-<version>.exe` from
[Releases](https://github.com/Dar1ingg4/PocketHarness/releases/latest) and
press **Start gateway** on the Overview page. The desktop app is the control
room for the PC side: it starts and stops the gateway, shows the connections
and the pairing code, asks you to approve phones, lists the harnesses installed
on this PC and keeps the logs. Pick the harness on **Harnesses** (or
**Settings → Harness for the gateway**); `auto` finds what is installed. The
desktop app checks GitHub Releases on launch and updates itself; Releases also
carries a portable Linux bundle, a macOS archive and a Docker image of the
gateway (`docker compose up -d`).

<p align="center"><img src="screenshots/desktop/en/overview.jpg" width="720" alt="PocketHarness Desktop: the Overview page with the gateway running"></p>

No desktop app? Run the gateway from the repository instead:

```sh
node bridge/bridge.mjs --harness <id>
```

| Harness | `<id>` | Extra flags / requirements |
| --- | --- | --- |
| Auto-detect | `auto` | Finds what is installed on the PC (CLI or Bionic, otherwise a local OpenAI server); the gateway log shows the pick: `[auto] harness: <id>` |
| LM Studio Bionic | `bionic` | Start Bionic with `--remote-debugging-port=9222` (or `scripts\start-bionic-debug.cmd`) for control; without it the app is view-only. |
| OpenAI-compatible API (LM Studio Server, Ollama, vLLM…) | `openai` | `--openai-base http://127.0.0.1:1234/v1` (`--openai-key` if needed) |
| Claude Code CLI | `claude` | `claude` installed and logged in; optional `--claude-cwd`, `--claude-model`, `--claude-models`, `--claude-effort` |
| OpenAI Codex CLI | `codex` | `codex` installed and logged in; optional `--codex-cwd`, `--codex-model`, `--codex-models`, `--codex-reasoning-effort` |
| DeepSeek Harness CLI | `deepseek` | `dsh` installed and configured; optional `--dsh-cwd`, `--dsh-permission-mode`, `--dsh-approval-policy` |
| Google Antigravity CLI | `antigravity` | `agy` installed and logged in; optional `--agy-cwd`, `--agy-model`, `--agy-effort`, `--agy-mode`, `--agy-skip-permissions` |
| Gemini CLI | `gemini` | `gemini` installed and logged in; optional `--gemini-cwd`, `--gemini-model`, `--gemini-models`, `--gemini-approval-mode` |
| Qwen Code CLI | `qwen` | `qwen` installed and logged in; optional `--qwen-cwd`, `--qwen-model`, `--qwen-models`, `--qwen-approval-mode` |
| OpenCode CLI | `opencode` | `opencode` installed and configured; optional `--opencode-cwd`, `--opencode-model`, `--opencode-thinking` |
| Any command-line agent | `cli` | `--cli-command "my-agent --flag"`, optional `--cli-cwd` |

`node bridge/bridge.mjs --list-harnesses` prints the list. Adapters other than
`bionic` store their chats in `~/.pocketharness/adapters/<id>.json` — pick
*Chats* in the app and press **New Chat**.

Every CLI harness gives the phone the same actions as Bionic: projects are
folders on the PC, chats move between them, `/` opens the command list
(`/compact`, `/rename`), the shell-mode sheet maps onto each CLI's permission
flags (Claude, Codex, Antigravity, Gemini, Qwen) and images from tool results
open in the viewer. `/compact` runs natively in Claude Code and as gateway
summarisation in the other CLIs. Details: [README](../README.md#2-choose-a-harness).

## 2. PC — password and pairing code

In the desktop app:

- **Security** — set the remote-control password (stored as a scrypt hash; it
  guards new devices only — remembered ones sign in with their own keys);
- **Pairing** — the one-time code (5 minutes, one device) and a QR code for
  every reachable network;
- **Connections** — Tailscale and Wi-Fi switches, the live `IP:port` of each
  variant and a numbered checklist of what is missing when a variant is
  unavailable (*Allow in Windows Firewall* is one click away).

<p align="center"><img src="screenshots/desktop/en/pairing.jpg" width="720" alt="Pairing page: one-time code, QR codes and the address of every reachable network"></p>

The gateway serves the same pages for a browser on the PC only:
`http://127.0.0.1:8787/pair` (pairing QR code) and
`http://127.0.0.1:8787/connections` (Tailscale / Wi-Fi switches). Running the
gateway from a terminal, set the password once with:

```sh
node bridge/bridge.mjs --set-password        # asked once, stored as a scrypt hash
```

<p align="center"><img src="screenshots/desktop/en/connections.jpg" width="720" alt="Connections page: Tailscale and Wi-Fi addresses, each with its checklist"></p>

## 3. Phone — connect

1. Open PocketHarness and tap **Scan QR code** — the address and the one-time
   code are filled in automatically (or tap **Find hosts on Wi-Fi** to pick a
   PC on your network, or type `IP:port` by hand).
2. Tap **Connect**. The PC checks whether it remembers this phone: if yes, you
   are in without a password. If not, the app shows the password field (or uses
   the QR code instead) and sends an access request.
3. On the PC the request appears on the **Access** page of the desktop app (or
   `http://127.0.0.1:8787/admin` in a browser): tick the permissions, keep
   **Remember this device** ticked and press **Allow**. The phone connects
   right away; next time the app opens on the connect screen with the PC
   already filled in — just tap **Connect** (no password needed).

<p align="center"><img src="screenshots/desktop/en/access.jpg" width="720" alt="Access page: a pending request with permissions, Remember this device, Deny and Allow"></p>

Everything is free and local: no cloud, no accounts, no telemetry. Outside home
Wi-Fi install Tailscale on both devices and use the `100.x.y.z:8787` address
shown on the **Connections** / **Pairing** pages or in the gateway output.

**Several PCs at once.** **Change host / add host** in the menu signs in to
another PC while the first one stays connected — its live stream, notifications
and background service keep running. Tap a PC in the **Quick connect** list to
switch the chat list to it; **Disconnect** drops only the PC you are on.

## Everyday use

- **Offline outbox** — a message written while the PC is unreachable stays on
  the phone in a *Waiting for connection* panel (attachments included) and is
  sent the moment the chat reaches the PC again.
- **Approvals on every CLI harness** — Claude Code, Codex CLI, DeepSeek
  Harness, Antigravity, Gemini, Qwen and OpenCode ask the phone before a tool
  call, just like Bionic.
- **Usage limits** — the Bionic billing tab on Bionic; the 5-hour and weekly
  account windows of the Claude Code and Codex CLI logins.
- **Export a chat** — the share button in the session header saves the whole
  chat as Markdown or JSON through the Android share sheet.
- **HTTPS with a self-signed certificate** — the first sign-in shows the
  certificate's SHA-256 fingerprint; compare it with the `TLS certificate
  SHA-256: …` line the gateway prints at startup and press **Trust and
  connect**. The fingerprint is pinned per address and a changed certificate
  is refused.

## If it doesn't connect

- **The desktop app says the gateway is stopped** — press **Start gateway** on
  the Overview page; while the gateway is stopped the other pages wait for it.
  **PocketHarness folder not found** — choose the folder that contains
  `bridge/bridge.mjs` in **Settings**; **Could not run node** — install
  Node.js 22+ and make sure `node` is on PATH.
- **Phone can't reach the PC** — same Wi-Fi? Windows network profile *Private*?
  Windows Firewall allows TCP 8787 (the **Connections** page lists the
  conditions and offers *Allow in Windows Firewall*)? The gateway is running?
- **`password_required` again after approval** — the device was not remembered
  or was revoked; approve again with *Remember this device*.
- **QR says the code is wrong/expired** — pairing codes are single-use and live
  5 minutes; press *New code* on the **Pairing** page and scan again.
- **Remote control offline** — the harness does not support control or is not
  reachable (Bionic: started without `--remote-debugging-port=9222` — the
  **Harnesses** page shows the CDP state and starts Bionic with CDP; any CLI:
  not installed or not logged in — check `--claude-command` /
  `--codex-command` / `--dsh-command` / `--agy-command` / `--gemini-command` /
  `--qwen-command` / `--opencode-command`).
- **`--harness auto` picked the wrong one** — look at the `[auto] harness: ...`
  line in the gateway log (**Logs** in the desktop app); pin the right adapter
  with an explicit `--harness <id>` or a command flag (for example
  `--dsh-command`).
- **Switching harness** — one harness per gateway process: restart the gateway
  with another `--harness`, or run a second gateway on another port
  (`--port 8788`) and save it as a second host in the app.
- **Nothing is found on Wi-Fi** — some routers block broadcast; type the
  address from **Connections** / **Pairing** instead. Discovery can be turned
  off with `--no-discovery` or `"discovery": false` in
  `~/.pocketharness/config.json`.
- **Security** — a remembered device signs in with its own key derived from the
  PC's master key (the master key itself is never accepted as a login). Rotate
  it with `node bridge/bridge.mjs --rotate-master-key` (every device must be
  approved again). The **Access** page lists each device's approval date, IP
  and last seen time; **Security** shows the master key's age and a rotation
  reminder after 180 days. Review logins and revocations with
  `node bridge/bridge.mjs --list-audit` or the **Logs** page of the desktop
  app.

<p align="center"><img src="screenshots/desktop/en/connections-firewall.jpg" width="720" alt="Connections page: a Wi-Fi condition with a red cross and the Allow in Windows Firewall button"></p>

The screenshots above come from a demo gateway with sample data (host
`studio-pc`, port 8788). The default port is 8787.

More details: [README](../README.md) · [Security](../SECURITY.md) ·
[Writing an adapter](../README.md#writing-an-adapter)
