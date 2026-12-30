# Публикация PocketHarness в каталоге Obtainium

Здесь лежит готовая запись для каталога готовых конфигов Obtainium
https://apps.obtainium.imranr.dev — репозиторий
[ImranR98/apps.obtainium.imranr.dev](https://github.com/ImranR98/apps.obtainium.imranr.dev).

## Что в файле `dev.pocketharness.app.json`

- `config.id` — `dev.pocketharness.app` (applicationId), `config.url` —
  GitHub-репозиторий (Obtainium сам определяет источник GitHub Releases),
  `author` и `name`.
- `icon` — `store/play/icon-512.png` из ветки `main` (raw-URL, как в других
  записях каталога).
- `categories` — `automation`, `utilities`, `research_and_development`
  (валидные id из `public/data/categories.json` каталога).
- `description.en` — обязательное английское описание.

Это «простая» запись (`public/data/apps/simple/<package>.json`): обычный
GitHub-источник без `additionalSettings`, приложение — один универсальный APK
в релизе.

## Куда положить

`public/data/apps/simple/dev.pocketharness.app.json` — скопировать файл из
этой папки как есть.

## Условия каталога (APP_CRITERIA.md)

1. У репозитория на GitHub должно быть **не менее 100 звёзд**.
2. Проекту должно быть **не менее 8 месяцев** (по дате создания репозитория).
3. Только официальный источник (не форк, не перезалив).
4. Обязательно непустое английское описание.

**На 2026-12-30 условия не выполнены:** репозиторий `Dar1ingg4/PocketHarness`
создан 2026-12-21 и имеет 0 звёзд — сейчас PR отклонят. Файл уже готов:
вернуться к отправке, когда наберётся 100 звёзд и пройдёт 8 месяцев
(≈ конец августа 2027).

## Шаги, когда условия выполнены

1. Сделать форк https://github.com/ImranR98/apps.obtainium.imranr.dev.
2. Положить `dev.pocketharness.app.json` в `public/data/apps/simple/`.
3. По желанию проверить локально: `npm i`, затем `npm run validate:check`.
4. Открыть PR; в описании указать, что это официальный репозиторий
   разработчика, и приложить текст ниже.
5. Альтернатива — issue «app request» на
   https://github.com/ImranR98/apps.obtainium.imranr.dev/issues (шаблон
   попросит ссылку на APK и что уже пробовали).

## Текст для issue / PR (английский)

```text
App: PocketHarness
Package: dev.pocketharness.app
License: MIT
Source (official): https://github.com/Dar1ingg4/PocketHarness
Releases (APK): https://github.com/Dar1ingg4/PocketHarness/releases/latest
Icon: https://raw.githubusercontent.com/Dar1ingg4/PocketHarness/main/store/play/icon-512.png

Summary: Remote control for AI agent harnesses on your PC — read the transcript,
answer tool approvals, send tasks and pick models from the phone over home Wi-Fi
or Tailscale. Self-hosted, no cloud, no accounts, no telemetry.

Config file (public/data/apps/simple/dev.pocketharness.app.json):
{
    "config": {
        "id": "dev.pocketharness.app",
        "url": "https://github.com/Dar1ingg4/PocketHarness",
        "author": "Dar1ingg4",
        "name": "PocketHarness"
    },
    "icon": "https://raw.githubusercontent.com/Dar1ingg4/PocketHarness/main/store/play/icon-512.png",
    "categories": ["automation", "utilities", "research_and_development"],
    "description": {
        "en": "Remote control for AI agent harnesses on your PC: read the transcript, answer tool approvals, send tasks and pick models from your phone over home Wi-Fi or Tailscale. Self-hosted, no cloud, no accounts, no telemetry."
    }
}

What I tried: added the repository URL to Obtainium and installed
PocketHarness-v2.7.0.apk from the GitHub release — Obtainium picks the .apk asset
automatically (the release also carries .aab, Setup .exe and .sha256 files, which
Obtainium ignores).
```
