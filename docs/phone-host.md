# Phone as a host — let the PC agent control the phone

PocketHarness usually works one way: the phone controls the AI agent on the
PC. **Host mode** adds the opposite direction: the phone becomes a host and the
AI agent on the PC can look at the phone's screen, tap and type on it, read the
UI tree and run shell commands inside the PocketHarness app sandbox.

It is built into the same app. On first launch the app asks which role this
phone plays:

- **Control my PC** — the classic PocketHarness (user);
- **Use this phone from my PC** — host mode.

The role can be changed at any time: from the Connect screen (**Change** in
the host banner, or **Change role** in the swipe menu), from Host mode
(**Change role**), or from the app menu.

## What the phone shares (and what it does not)

Host mode is opt-in and uses three Android capabilities:

| Permission | What it allows | How it is granted |
| --- | --- | --- |
| **Screen capture** | The PC agent can take JPEG screenshots of the phone screen | Android's screen-capture consent dialog, every time sharing starts |
| **Accessibility** | Tap, long press, swipe, type text, press system keys (Back, Home, Recents, notifications, Quick settings) and read the UI tree | PocketHarness → "PocketHarness host" switch in Android Settings |
| **Shell inside the app** | Run shell commands as the PocketHarness app user (`uid u0_a…`), in the app's own sandbox — not root, no other apps' data | Always available; no extra Android permission |

The first time the Host screen opens it shows a pop-up explaining each
permission. **Nothing is shared until you start hosting**, and hosting can be
stopped at any time with **Stop hosting**, the notification action, or from
the PC.

The phone never opens a port: it dials **out** to the gateway over WebSocket
(`/api/host/ws`, `ws://<PC>:8787/api/host/ws`) and authenticates with its
device token. The PC only accepts that socket when the device has the
**Host mode** (`host`) permission.

## Step by step

1. **Start the gateway on the PC** with the harness you want the agent to run
   in (any adapter works — the phone host is independent of the harness):

   ```sh
   node bridge/bridge.mjs --harness <id>
   ```

2. **On the phone** open PocketHarness and pick **Use this phone from my PC**.
   Enter the PC address (`IP:port`, no `http://`) or scan the QR code from
   `http://127.0.0.1:8787/pair`, sign in and tap **Request access**.

3. **On the PC** open `http://127.0.0.1:8787/admin` (or the Connections window
   / tray). The request is tagged **Host mode** and the **Host mode** scope is
   ticked for it. Keep it ticked, tick any other permissions you want
   (`view`, `send`, `models`…), choose whether to remember the device and
   approve.

4. **On the phone** the Host screen opens and connects.

   - **Screen capture** → **Allow** → confirm Android's consent dialog
     ("Start now" / "Начать").
   - **Accessibility** → **Open settings** → enable **PocketHarness host**.

   > **Android 13+ and apps installed from an APK:** Android blocks the
   > Accessibility switch ("Restricted setting") for apps that were not
   > installed from a store. Open **App info → ⋮ → Allow restricted settings**
   > first, then turn the switch on. The Host screen shows a hint with an
   > **App info** button until Accessibility is enabled.

5. **On the PC** check that the phone is connected:

   ```sh
   node bridge/mcp.mjs --status
   ```

   `"connected": true` means the PC now sees the phone as a host, with its
   permissions (`screen`, `accessibility`, `shell`) and capabilities.

## Connect the agent on the PC (MCP)

The gateway exposes the phone through a loopback-only admin API, and
`bridge/mcp.mjs` wraps it as a **Model Context Protocol** server (stdio,
JSON-RPC 2.0, zero dependencies). Any MCP-capable harness can use it: the
harness starts the process, the agent sees `phone_*` tools, every call goes
`MCP → gateway (127.0.0.1) → WebSocket → phone`.

**Command to configure** (a stdio MCP server):

```sh
node /path/to/PocketHarness/bridge/mcp.mjs
```

Options:

```text
--gateway <url>   Gateway URL (default http://127.0.0.1:8787)
--port <n>        Gateway port (alternative to --gateway)
--host <name>     Gateway host (default 127.0.0.1)
--status          Print the host status as JSON and exit (smoke test)
--help            Show help
```

Typical configuration for common harnesses (check your harness's own
`mcp add --help`; the important part is the same everywhere — command `node`,
argument `/path/to/PocketHarness/bridge/mcp.mjs`):

```sh
# Claude Code / Codex CLI (typical syntax)
claude mcp add pocketharness -- node /path/to/PocketHarness/bridge/mcp.mjs
codex mcp add pocketharness -- node /path/to/PocketHarness/bridge/mcp.mjs
```

```jsonc
// JSON-based MCP configuration (LM Studio / Bionic, Claude Desktop, Cursor,
// Windsurf, OpenCode, Gemini/Qwen/Antigravity/DeepSeek Harness configs, …)
{
  "mcpServers": {
    "pocketharness": {
      "command": "node",
      "args": ["/path/to/PocketHarness/bridge/mcp.mjs"]
    }
  }
}
```

> Bionic (LM Studio): add the same server in LM Studio's MCP settings
> (`mcp.json`) with command `node` and the absolute path to `bridge/mcp.mjs`;
> restart the chat/model after adding it.

The agent gets these tools:

| Tool | Arguments | Needs |
| --- | --- | --- |
| `phone_status` | — | host connected |
| `phone_screenshot` | `quality` 30–90 | Screen capture |
| `phone_ui` | `limit` (default 120 nodes) | Accessibility |
| `phone_tap` | `x`, `y` (screen pixels, see `phone_status` width/height) | Accessibility |
| `phone_tap_text` | `text`, optional `index` (exact match first, then contains) | Accessibility |
| `phone_long_press` | `x`, `y`, `durationMs` | Accessibility |
| `phone_swipe` | `x1`, `y1`, `x2`, `y2`, `durationMs` | Accessibility |
| `phone_type` | `text` (types into the focused / first editable field) | Accessibility |
| `phone_key` | `key`: `back`, `home`, `recents`, `notifications`, `quick_settings` | Accessibility |
| `phone_shell` | `command` (run with `sh -c`, timeout, output limits) | Host connected |
| `phone_open_app` | `package` (launchable package id) | Host connected |

Errors come back as `isError: true` with a code and a hint, e.g.
`accessibility_not_enabled` (turn Accessibility on),
`screen_not_available` (allow Screen capture), `host_not_connected` (the phone
is not hosting), `not_found` (no UI element with that text).

## Stopping and disconnecting

- **Stop hosting** on the phone or the notification action closes the socket;
  the PC sees the phone disconnect.
- **Disconnect** on the PC (`POST /api/admin/host/disconnect`), **Stop** in
  the remote-control overlay and **Revoke access** close the phone's host
  socket with WebSocket code `4001`. The phone shows **Stopped on the PC**
  and does **not** reconnect on its own — tap **Reconnect** to host again.
- If the same device connects a second time (for example after reinstall),
  the gateway keeps the newest connection and closes the old one with code
  `4000`; the old connection also stays stopped instead of kicking the new one.
- **Revoke access** on the PC additionally forgets the device, so it needs the
  password (or approval) again.

## Security notes

- Host mode is a separate permission (`host`) in the access request. Without
  it the gateway rejects `/api/host/ws` with 403.
- `/api/admin/host*` is **loopback-only**: even a device with the `admin`
  scope cannot drive another device's screen over the network (403
  `local_only`). Only processes on the PC itself (the MCP server, the admin
  page) can send host commands.
- The phone opens the connection; no inbound port or ADB is required on the
  phone. Screenshots and UI trees travel only over that authenticated socket.
- While a host is connected the PC shows the usual **remote control** overlay
  (that the harness is being used remotely, with Stop / Revoke), and the audit
  log records `host.connected` and `host.disconnected`.
- The PC admin page shows the connection as a host device; the phone shows
  the last commands the PC sent.

## Troubleshooting

| Symptom | Fix |
| --- | --- |
| **Host permission is missing** on the phone | On the PC open `/admin`, find this device, tick **Host mode** and save, then tap **Check again**. |
| **Stopped on the PC** | The PC closed the host connection. Tap **Reconnect** (or approve the device again if it was revoked). |
| `phone_ui` → `accessibility_not_enabled` | Enable **PocketHarness host** in Android Settings → Accessibility. On Android 13+ with an APK install, first allow restricted settings (App info → ⋮ → Allow restricted settings — the Host screen has an **App info** button). |
| `phone_screenshot` → `screen_not_available` | On the Host screen tap **Allow** next to Screen capture and confirm the Android dialog. |
| `host_not_connected` | The phone is not hosting or the app was closed. Open PocketHarness (host role) and keep the Host screen open. |
| Phone shows hosting active but MCP says not connected | Make sure `bridge/mcp.mjs` points at the same gateway (`--gateway` / `POCKETHARNESS_GATEWAY`) as the phone. |

## Limitations

- **Android only** for now (the phone host lives in the Android app). A
  desktop viewer that uses the same protocol is possible later.
- Shell runs as the app's own Android user inside its sandbox — no root, no
  access to other apps' private data.
- Keep the PocketHarness Host screen open while hosting. When screen capture
  is on, its foreground service keeps the process alive in the background;
  without it, Android may stop the process when the app is in the background.
- Screen capture must be re-allowed after the app process is restarted
  (Android requirement for MediaProjection).
