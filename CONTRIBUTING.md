# Contributing to PocketHarness

Thanks for wanting to help! PocketHarness is an Android app (Flutter), a
Windows desktop control room and a zero-dependency Node.js gateway. Bug
reports, adapter ideas, docs fixes and pull requests are all welcome.

## Good first contributions

- **A new harness adapter** — one file in `bridge/adapters/` registered in
  `bridge/adapters/index.mjs` (see [Writing an adapter](README.md#writing-an-adapter));
  `bridge/adapters/openai.mjs`, `cli.mjs` and `deepseek.mjs` are short
  templates. Add a mock CLI + a `node --test` test next to it.
- **Translations and docs** — README / GUIDE wording, troubleshooting notes.
- **UI polish** — small, focused improvements to the Flutter screens.

## Development setup

Requirements:

- Node.js 22+ (the gateway has no npm dependencies)
- Flutter 3.47.x / Dart 3.13+ (Android SDK for building the APK)
- Android device or emulator for manual checks

```sh
# gateway tests
node --test bridge/test/*.test.mjs

# Flutter
flutter pub get
flutter analyze
flutter test
flutter build apk --release --flavor github
flutter build windows --release      # desktop app
```

Both suites must be green before a PR. If you touch the gateway, also run the
gateway manually (`node bridge/bridge.mjs --help`) and, when relevant, try a
remote flow against the app on an emulator.

## Pull requests

- Keep a PR focused on one problem; describe what changed and why.
- Add or update tests for behaviour changes (gateway: `bridge/test/*.test.mjs`,
  app: `test/*.dart`).
- Do not commit secrets, `PROJECT_STATE.md`, build outputs (`build/`, `dist/`)
  or your local `~/.pocketharness` data.
- By contributing you agree that your work is released under the MIT license.

## Security

Please report vulnerabilities privately — see [SECURITY.md](SECURITY.md). Do not
open a public issue for a security problem.
