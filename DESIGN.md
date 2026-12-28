# PocketHarness Desktop — design direction

A control room for the gateway on the PC, not a marketing page. It shares the
phone app's palette, type and brand assets, and is laid out for a mouse on a
1360x880 window (it collapses to an icon rail below 900 px).

## Principles

- One job per section. The sidebar is the map: Overview, Connections, Pairing,
  Access, Security, Harnesses, Logs, Settings. Nothing else lives in it.
- State is always visible. The gateway box in the sidebar shows Stopped /
  Starting / Running with the port; the active page never hides whether it is
  looking at live data or at an empty state.
- Actions are verbs in the user's language: Start gateway, Restart, Stop,
  Allow in Windows Firewall, Save permissions, Revoke access, Debug launch.
- Plain copy. No exclamation marks, no marketing adjectives, no emoji. Errors
  say what happened and what to do next (for example: *Gateway is stopped.
  Start the gateway to see and switch the Tailscale and Wi-Fi addresses.*).
- Every value that the user may need elsewhere can be copied: addresses,
  folder path, pairing link, logs.

## Tokens

Colours come from `BColor` (shared with the phone app), so both apps follow
the same ThemeController: system / light / dark / custom theme, AMOLED black,
accent colour and text colour with custom slots. Do not hard-code colours in
new widgets except the fixed brand plate `#14191D` behind the wide logo in the
light theme.

- Dark theme: background `#14191D`, panel `#1B2024`, panelHi `#252C31`,
  border `#2A3238`, code `#12161A`.
- Light theme: background `#F4F6F8`, panel `#FFFFFF`, panelHi `#ECEFF2`,
  border `#D7DEE4`, code `#F0F2F4`.
- Semantics: green = active / approved / condition met; amber = waiting /
  running without CDP; red = unavailable / denied / destructive; accent = the
  primary action and the selected item only.
- Status pills (coloured 14% fill, 38% border, 11.5 px semibold) carry state;
  cards carry content.

## Typography and density

- UI text: Segoe UI via the Material defaults; monospace for addresses, PIDs,
  IDs, commands and log lines (Consolas, 13.5 / 18 px large addresses).
- Page header: 22 px semibold title + 13.5 px dim subtitle. Section title:
  12 px uppercase dim. Card title: 14.5 px semibold; body 13 px with 1.45
  line height; meta 12.5 px dim.
- Spacing scale: 4 / 6 / 8 / 10 / 12 / 14 / 16 / 20 / 24. Cards use 16 px
  padding and a 1 px `BColor.border` hairline, radius 14.
- Layout: sidebar 236 px (rail 64), content max width 1080 px, page padding
  24. Desktop controls are 38 px tall; icon buttons 32 px with tooltips.

## Components

- `DCard` — title, optional subtitle, leading icon, trailing pill/actions, body.
- `DStatusPill` — state only, never interactive.
- `DCheckRow` — numbered condition: `1.` + green check or red cross + text;
  the failed condition is red and explains what to fix on this PC.
- `DAddressBox` — monospace value + copy button; used for `IP:PORT` and paths.
- `DNotice` — inline explanation with an icon, tone colour and optional action.
- `DEmptyState` — icon, one-line title, one sentence of guidance, optional
  action button.
- `DPageHeader`, `DSectionTitle`, `DKeyValue`, `DSwitchRow`, `DStack`.

## States

- Stopped: every management page shows a short stopped state with the primary
  *Start gateway* action instead of stale content. Overview also explains what
  the app does.
- Busy: buttons keep their width and swap the icon for a 14 px spinner; switches
  and destructive actions are disabled while a request is in flight.
- Errors: localized through `dError()`; shown inline (forms) or as a snack.
- Empty: Pairing with no reachable address points to Connections; Access with
  no devices explains how a phone appears there.

## Accessibility

- Text meets contrast on both themes; dim text is reserved for supporting copy,
  never for the only label of a control.
- Colour is never the only signal: conditions also carry a check/cross icon,
  pills carry a label, external links carry an icon.
- Focus and hover are visible (InkWell / Material states). All copy actions
  confirm through a snackbar.
- Text scale from Settings scales the whole UI; layouts are built from `Wrap`
  and `Expanded` so nothing clips at 100–140%.
