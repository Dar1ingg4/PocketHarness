# PocketHarness Privacy Policy

_Last updated: December 28, 2026_

PocketHarness is an open-source (MIT) client for controlling an AI agent harness
running on your own computer. It has no backend of its own: there is no
PocketHarness account, no PocketHarness server, no analytics and no advertising.

## What the app does with your data

- **Your phone talks only to the host you choose.** Every request goes to the
  PC address you enter (your own computer, on your local network, Tailscale or
  another network you control). The app does not send your chats, prompts,
  files, screen content, voice recordings or connection details to the
  developer or to any third party.
- **Locally stored on the phone:** saved hosts, the device identity and access
  token issued by your PC, app settings (theme, language, text size, model and
  auto-compact preferences), chat pins/renames and drafts, and the last update
  check result. This data stays on your device until you remove the app or
  clear its data / revoke the device.
- **Gateway on the PC:** the companion gateway (`bridge/bridge.mjs`) stores
  access tokens, remembered devices, the connection password hash, an audit
  log and the app's settings in its own data folder on your PC. It is operated
  by you, on your machine.
- **Microphone:** used only for voice dictation while you hold the dictation
  button; audio is processed by the speech recognition service of your device
  and only the recognised text is inserted into the message box.
- **Camera:** used only to scan the pairing QR code shown on your PC.
- **Photos / files:** used only when you attach an image or a file to a
  message; the file is sent to your PC gateway.
- **Notifications:** used to alert you when an agent finishes a task or asks
  for approval.
- **Install unknown apps:** used only for in-app updates, so the app can hand a
  downloaded PocketHarness APK to Android's package installer.
- **Screen capture / accessibility (optional, "phone as a host" role):** only
  when you explicitly turn on host mode; the screen and commands are shared
  with the PC you paired with.

## Network requests made by the app

1. The host you configure (your PC).
2. `api.github.com` — checks the latest GitHub Release for an update (only the
   version metadata is requested).
3. `raw.githubusercontent.com` — downloads `docs/support.json` (the optional
   list of donation links) from the project repository.

These requests contain no personal data and no identifiers other than the
usual HTTP metadata (IP address, user agent) seen by GitHub as the hosting
provider. GitHub's own privacy statement applies to them.

## No tracking, no ads, no data sales

PocketHarness collects no analytics, has no advertising SDKs, does not sell or
share data, and does not require an account or registration.

## Children

PocketHarness is a developer tool and is not directed at children.

## Changes

Any change to this policy will be published in this file in the project
repository: <https://github.com/Dar1ingg4/PocketHarness>.

## Contact

Questions about privacy: open an issue at
<https://github.com/Dar1ingg4/PocketHarness/issues>.
