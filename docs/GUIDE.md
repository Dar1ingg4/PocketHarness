# Connect PocketHarness to any harness in 3 steps

You need: **Node.js 22+** on the PC, the **PocketHarness APK** on an Android
phone, and the phone on the same Wi-Fi as the PC (or both in
[Tailscale](https://tailscale.com) — free for personal use).

## 1. PC — start the gateway for your harness

```sh
node bridge/bridge.mjs --harness <id>
```

| Harness | `<id>` | Extra flags / requirements |
| --- | --- | --- |
| Auto-detect | `auto` | Finds what is installed on the PC (CLI or Bionic, otherwise a local OpenAI server); the gateway log shows the pick: `[auto] harness: <id>` |
| LM Studio Bionic | `bionic` | Start Bionic with `--remote-debugging-port=9222` (or `scripts\start-bionic-debug.cmd`) for control; without it the app is view-only. |
| OpenAI-compatible API (LM Studio Server, Ollama, vLLM…) | `openai` | `--openai-base http://127.0.0.1:1234/v1` (`--openai-key` if needed) |
| Claude Code CLI | `claude` | `claude` installed and logged in; optional `--claude-cwd`, `--claude-model`, `--claude-permission-mode` |
| OpenAI Codex CLI | `codex` | `codex` installed and logged in; optional `--codex-cwd`, `--codex-model`, `--codex-models` |
| DeepSeek Harness CLI | `deepseek` | `dsh` installed and configured; optional `--dsh-cwd`, `--dsh-permission-mode`, `--dsh-approval-policy` |
| Google Antigravity CLI | `antigravity` | `agy` installed and logged in; optional `--agy-cwd`, `--agy-model`, `--agy-effort` |
| Gemini CLI | `gemini` | `gemini` installed and logged in; optional `--gemini-cwd`, `--gemini-model`, `--gemini-approval-mode` |
| Qwen Code CLI | `qwen` | `qwen` installed and logged in; optional `--qwen-cwd`, `--qwen-model`, `--qwen-approval-mode` |
| OpenCode CLI | `opencode` | `opencode` installed and configured; optional `--opencode-cwd`, `--opencode-model`, `--opencode-thinking` |
| Any command-line agent | `cli` | `--cli-command "my-agent --flag"`, optional `--cli-cwd` |

`node bridge/bridge.mjs --list-harnesses` prints the list. Adapters other than
`bionic` store their chats in `~/.pocketharness/adapters/<id>.json` — pick
*Chats* in the app and press **New Chat**.

## 2. PC — password and pairing code

```sh
node bridge/bridge.mjs --set-password        # asked once, stored as a scrypt hash
```

Start the gateway normally, then on the PC open:

- `http://127.0.0.1:8787/pair` — **pairing QR code** with a one-time code
  (valid 5 minutes, works once; the *New code* button makes a fresh one);
- `http://127.0.0.1:8787/connections` — Tailscale / Wi-Fi switches and the live
  `IP:port` to type by hand.

Both pages open on the PC only.

## 3. Phone — connect

1. Open PocketHarness and tap **Scan QR code** — the address and the one-time
   code are filled in automatically (or tap **Find hosts on Wi-Fi** to pick a
   PC on your network, or type `IP:port` by hand).
2. Tap **Connect**. The PC checks whether it remembers this phone: if yes, you
   are in without a password. If not, the app shows the password field (or uses
   the QR code instead) and sends an access request.
3. On the PC open `http://127.0.0.1:8787/admin`, tick the permissions, keep
   **Remember this device** ticked and press **Approve**. The phone connects
   right away; next time the app opens on the connect screen with the PC
   already filled in — just tap **Connect** (no password needed).

Everything is free and local: no cloud, no accounts, no telemetry. Outside home
Wi-Fi install Tailscale on both devices and use the `100.x.y.z:8787` address
shown on the `/connections` page or in the gateway output.

## If it doesn't connect

- **Phone can't reach the PC** — same Wi-Fi? Windows network profile *Private*?
  Windows Firewall allows TCP 8787 (the Connections page shows a checklist and
  an *Allow…* button)? The gateway is running?
- **`password_required` again after approval** — the device was not remembered
  or was revoked; approve again with *Remember this device*.
- **QR says the code is wrong/expired** — pairing codes are single-use and live
  5 minutes; press *New code* on `/pair` and scan again.
- **Remote control offline** — the harness does not support control or is not
  reachable (Bionic: started without `--remote-debugging-port=9222`; any CLI:
  not installed or not logged in — check `--claude-command` /
  `--codex-command` / `--dsh-command` / `--agy-command` / `--gemini-command` /
  `--qwen-command` / `--opencode-command`).
- **`--harness auto` picked the wrong one** — look at the `[auto] harness: ...`
  line in the gateway log; pin the right adapter with an explicit
  `--harness <id>` or a command flag (for example `--dsh-command`).
- **Switching harness** — one harness per gateway process: restart the gateway
  with another `--harness`, or run a second gateway on another port
  (`--port 8788`) and save it as a second host in the app.
- **Nothing is found on Wi-Fi** — some routers block broadcast; type the
  address from `/connections` instead. Discovery can be turned off with
  `--no-discovery` or `"discovery": false` in `~/.pocketharness/config.json`.
- **Security** — a remembered device signs in with its own key derived from the
  PC's master key (the master key itself is never accepted as a login). Rotate
  it with `node bridge/bridge.mjs --rotate-master-key` (every device must be
  approved again). Review logins and revocations with
  `node bridge/bridge.mjs --list-audit`.

More details: [README](../README.md) · [Security](../SECURITY.md) ·
[Writing an adapter](../README.md#writing-an-adapter)
