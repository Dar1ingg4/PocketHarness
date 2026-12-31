# Публикация PocketHarness в Google Play

Пошаговая шпаргалка: что уже лежит в репозитории, что нажать в Play Console
и какие тексты/ответы вставить. Приложение бесплатное, без рекламы и без
внутренних покупок; `applicationId` — `dev.pocketharness.app`.

## Что уже готово в репозитории

| Артефакт | Где взять |
| --- | --- |
| Play AAB (флейвор `play`, без `REQUEST_INSTALL_PACKAGES`, без встроенного APK-апдейтера) | GitHub Release `v2.7.1` → `PocketHarness-v2.7.1.aab` (CI: `flutter build appbundle --release --flavor play --dart-define=PH_PLAY_BUILD=true` → `build/app/outputs/bundle/playRelease/app-play-release.aab`) |
| Иконка 512×512 | `store/play/icon-512.png` |
| Feature graphic 1024×500 | `store/play/feature-graphic-1024x500.png` |
| Политика конфиденциальности (MD) | `PRIVACY.md` |
| Политика конфиденциальности (страница для Play) | `docs/privacy.html` |
| Тексты листинга EN/RU | ниже в этом файле |
| Скриншоты телефона 1080×2400 (6 EN + 6 RU) | `store/play/screenshots/en/`, `store/play/screenshots/ru/` |
| Видео для FGS-деклараций | `store/play/videos/fgs-media-projection.mp4` (26 с), `store/play/videos/fgs-special-use.mp4` (42 с) — в git не лежат, залить на YouTube (Unlisted) или Google Drive |
| Демо-режим для ревью | `node bridge/bridge.mjs --demo --set-password <пароль>` |

**URL политики конфиденциальности.** Включите GitHub Pages один раз:
репозиторий → **Settings → Pages → Source: Deploy from a branch →
Branch: `main`, папка `/docs` → Save**. Через 1–2 минуты страница откроется по
адресу `https://dar1ingg4.github.io/PocketHarness/privacy.html` — его и
вставляйте в Play Console.

**Почему `play`-сборка отличается от GitHub-APK.** Политика Google Play
запрещает приложению обновлять себя в обход магазина, а разрешение
`REQUEST_INSTALL_PACKAGES` («Установка неизвестных приложений») относится к
ограниченным. Поэтому у флейвора `play` это разрешение удалено
(`android/app/src/play/AndroidManifest.xml`), а проверка обновлений на GitHub
выключена (`--dart-define=PH_PLAY_BUILD=true`: пункт «Проверить обновления»
отвечает «Обновления устанавливаются автоматически через Google Play»).
Флейвор `github` (APK из GitHub Releases) остаётся прежним — со встроенным
обновлением по APK.

## Шаги в Play Console

1. **Create app** (Apps → Create app):
   - App name: `PocketHarness: Agent remote`
   - Default language: `English (United States)` (русский добавите как перевод)
   - App or game: `App`; Free or paid: `Free`
   - Подтвердите Declarations (US export laws, Play policies).
2. **Upload the AAB to Internal testing** — самый быстрый способ проверить
   подпись и пройти ревью:
   - Testing → Internal testing → Create new release → Upload
     `PocketHarness-v2.7.1.aab` из GitHub Release.
   - Play App Signing: согласитесь на **Google-managed key** (рекомендуется).
     Ваш `pocket_harness-release.jks` становится *upload key*. Важно: сборка из
     Play будет подписана ключом Google, поэтому поверх GitHub-APK она не
     встанет — перед установкой из Play удалите старую версию (и наоборот).
   - Release name: `2.7.1 (29)`, Release notes — из `CHANGELOG.md`.
   - Testers: добавьте свой e-mail, скопируйте opt-in ссылку, установите из Play.
3. **App content** (Policy → App content) — заполнить один раз:
   - **Privacy policy**: URL страницы выше.
   - **App access**: «All or some functionality is restricted» → Add instructions
     (текст в разделе «App access для ревью» ниже). Это ключевой пункт.
   - **Ads**: No, my app does not contain ads.
   - **Content rating**: пройти опросник (Utility/Productivity, без
     пользовательского контента и азартных игр) → рейтинг Everyone / 3+.
   - **Target audience**: 18 and over (инструмент для разработчиков).
   - **Data safety**: ответы в таблице ниже.
   - **Government apps**: No. **Financial features**: No. **Health**: No.
   - **Data deletion**: приложение не создаёт аккаунт — удаление данных
     происходит при удалении приложения / отзыве устройства на ПК
     (отметьте «No account creation»).
4. **Store presence → Main store listing** (тексты ниже):
   - App name, Short description, Full description (EN и RU).
   - App icon 512×512, Feature graphic 1024×500.
   - Phone screenshots: готовые PNG 1080×2400 лежат в
     `store/play/screenshots/en/` (для EN-листинга) и
     `store/play/screenshots/ru/` (для RU-листинга): экран подключения, чаты,
     сессия с ответом агента, свайп-меню, настройки, экран «Телефон-хост».
     Загружать в том же порядке (01…06).
5. **Closed testing → Production**:
   - Личный аккаунт разработчика, созданный после 13.11.2023, обязан сначала
     провести **closed testing: 12 тестировщиков 14 дней подряд** (opt-in), и
     только потом подать заявку на Production. Аккаунты организаций (company)
     этого требования не имеют.
   - Production → Create release → добавить тот же AAB → Review and release.
     Ревью обычно 1–3 дня (первое — дольше).
6. **После публикации**: в README/релизах добавить ссылку
   `https://play.google.com/store/apps/details?id=dev.pocketharness.app`.

## Заявление о foreground-сервисах (FGS) и видео

В приложении два foreground-сервиса, оба объявлены в `AndroidManifest.xml`:

| Сервис | Тип FGS | Что делает | Уведомление |
| --- | --- | --- | --- |
| `PhConnectionService` | `specialUse` (`remote-control-connection`) | держит живое соединение с ПК, пока приложение в фоне: SSE-обновления, уведомления «Agent finished», кнопки Stop / Approve | *Connected to Workstation* / *Agent is working* |
| `PhoneHostScreenService` | `mediaProjection` | «Телефон-хост»: передаёт экран телефона агенту на ПК **только** после нажатия Allow и системного диалога MediaProjection | *Screen is available to your PC* с кнопкой Stop |

В Play Console это **App content → Foreground service permissions** (или
«Foreground services» в разделе Policy). Для каждого типа нужно описать
сценарий и приложить ссылку на видео (YouTube Unlisted или Google Drive с
доступом по ссылке). Готовые видео:

- `store/play/videos/fgs-media-projection.mp4` (26 с) — экран «Телефон-хост» →
  **Разрешить** → системный диалог MediaProjection → **Начать** → в шэйде
  появляется *Screen is available to your PC* с кнопкой Stop → возврат в
  приложение → **Остановить хостинг** → в шэйде снова «Нет уведомлений»
  (сервис и уведомление закрываются вместе с хостингом).
- `store/play/videos/fgs-special-use.mp4` (42 с) — чат с агентом → отправка
  задачи → Home → в шэйде постоянное уведомление *PocketHarness · Подключено
  к Workstation · агент работает* меняется на *Агент закончил* с превью
  ответа → возврат в приложение → меню → **Отключиться** → экран подключения.

Тексты для формы (вставить, подставив ссылки на видео):

**MediaProjection (Screen capture):**

```text
PocketHarness lets a user's own AI agent on their PC see the phone screen, but
only while the user turns on "Phone as a host" and confirms Android's
MediaProjection dialog. The foreground service (type mediaProjection) runs the
virtual display and keeps the capture alive while the user switches apps; the
ongoing notification "Screen is available to your PC" has a Stop action that
ends sharing immediately, and sharing also stops when hosting is stopped, the
role is changed, or the PC disconnects or revokes access.
```

**Special use (`remote-control-connection`):**

```text
PocketHarness is a remote control for AI agent harnesses running on the user's
own PC. The specialUse foreground service keeps the WebSocket/SSE connection
to that PC alive while the app is in the background so that long agent runs
keep streaming and the user still gets "Agent finished" and approval
notifications with working Stop / Allow / Deny buttons. It starts only after
the user connects to their own gateway and stops when the user disconnects or
swipes the app away.
```

## Store listing — English

**App name (27/30):** `PocketHarness: Agent remote`

**Short description (68/80):** `Remote control for AI agents on your PC: Claude Code, Codex, Bionic.`

**Full description:**

```text
PocketHarness turns your phone into a remote control for AI agent harnesses running on your own computer. Keep a long agent run going, answer its questions and steer it from anywhere — over Wi-Fi, Tailscale or any network you control.

YOUR PC, YOUR DATA
• No cloud account and no backend: the phone talks only to your computer through the free open-source PocketHarness gateway.
• Pair once with a QR code or an IP:port, approve the device on the PC, and the phone is remembered.

WORKS WITH THE HARNESS YOU ALREADY USE
• LM Studio Bionic
• Claude Code CLI and OpenAI Codex CLI (including Allow / Deny approvals on the phone)
• DeepSeek Harness, Google Antigravity, Gemini CLI, Qwen Code, OpenCode
• Any OpenAI-compatible API server (LM Studio Server, Ollama, vLLM, ...)
• Any command-line tool that reads a prompt on stdin and prints the answer

WHAT YOU CAN DO FROM THE PHONE
• See every chat and project, open any session, read reasoning and tool calls folded as “worked for …” blocks
• Send new tasks, queue several messages and send, edit, delete or reorder them
• Pick the model and reasoning effort, run slash commands (/compact, /model, …), auto-compact
• Approve or deny tool permissions on the phone
• Attach images and host files, dictate messages by voice, view images and diffs of changed files
• Search all chats, pin / rename / move / delete chats, create projects
• Weekly usage limits, connection diagnostics, connection and access management
• “Phone as a host”: let an agent on the PC see your phone's screen and control it through MCP
• Light, dark, AMOLED and custom themes, accent and text colours, 15 languages
• Live updates over SSE and notifications when a run finishes or asks for approval

FOR YOUR PC
• One zero-dependency Node.js gateway; runs in a terminal, from the tray icon or with the PocketHarness Desktop app for Windows (installer included in GitHub Releases)
• Tailscale and Wi-Fi addresses side by side, one-click firewall rule, master key with per-device remembered devices, password login, revocable access, audit log

FREE AND OPEN SOURCE
PocketHarness is MIT-licensed. Source code, gateway and guides: https://github.com/Dar1ingg4/PocketHarness

Note: the app needs the free PocketHarness gateway on a PC (Node.js 20+). The GitHub build can update itself from GitHub Releases; this Google Play build is updated by Google Play.
```

**What's new (2.7.1):** see `CHANGELOG.md` → 2.7.1 (the update dialog opens from the connect screen again, and the release ships the first portable macOS desktop archive). Everything from 2.7.0 is included: several PCs connected at once, offline outbox, approvals on every CLI harness, chat export as Markdown or JSON, certificate pinning for self-signed HTTPS, usage limits for Claude Code and Codex CLI, desktop app self-update, clickable links with a file tab.

## Store listing — Русский

**Название (27/30):** `PocketHarness: пульт агента`

**Краткое описание (70/80):** `Пульт для AI-агентов на вашем ПК: Claude Code, Codex, Bionic и другие.`

**Полное описание:**

```text
PocketHarness превращает телефон в пульт для AI-агентов, которые работают на вашем компьютере. Длинный запуск агента можно не прерывать: отвечайте на его вопросы и направляйте его откуда угодно — по Wi-Fi, через Tailscale или любую сеть, которую вы контролируете.

ВАШ ПК, ВАШИ ДАННЫЕ
• Нет облачного аккаунта и нет серверов PocketHarness: телефон общается только с вашим компьютером через бесплатный шлюз с открытым кодом.
• Подключение один раз по QR-коду или адресу IP:порт; одобрите устройство на ПК — и телефон запомнится.

РАБОТАЕТ С ТЕМ, ЧТО У ВАС УЖЕ ЕСТЬ
• LM Studio Bionic
• Claude Code CLI и OpenAI Codex CLI (включая подтверждения Allow / Deny на телефоне)
• DeepSeek Harness, Google Antigravity, Gemini CLI, Qwen Code, OpenCode
• Любой OpenAI-совместимый сервер (LM Studio Server, Ollama, vLLM, ...)
• Любой консольный инструмент: запрос в stdin, ответ в stdout

ЧТО МОЖНО ДЕЛАТЬ С ТЕЛЕФОНА
• Видеть все чаты и проекты, открывать любую сессию, читать размышления и вызовы инструментов, свёрнутые в блоки «worked for …»
• Отправлять новые задачи, ставить сообщения в очередь: отправить сейчас, редактировать, удалить, переставить
• Выбирать модель и уровень усилий, выполнять слэш-команды (/compact, /model, …), авто-компакт
• Разрешать или запрещать инструменты агента
• Прикреплять картинки и файлы хоста, диктовать голосом, смотреть изображения и диффы изменённых файлов
• Искать по всем чатам, закреплять / переименовывать / переносить / удалять чаты, создавать проекты
• Недельные лимиты, диагностика соединения, управление доступом
• «Телефон как хост»: агент на ПК видит экран телефона и управляет им через MCP
• Светлая, тёмная, AMOLED и своя тема, акцентный цвет и цвет текста, 15 языков
• Живые обновления по SSE и уведомления о завершении задачи и запросе подтверждения

НА ПК
• Шлюз на Node.js без зависимостей; запускается из терминала, из трея или в приложении PocketHarness Desktop для Windows (установщик — в GitHub Releases)
• Адреса Tailscale и Wi-Fi рядом, правило фаервола в один клик, мастер-ключ и запомненные устройства, вход по паролю, отзыв доступа, журнал аудита

БЕСПЛАТНО И С ОТКРЫТЫМ КОДОМ
PocketHarness распространяется по лицензии MIT. Код, шлюз и гайды: https://github.com/Dar1ingg4/PocketHarness

Важно: для работы нужен бесплатный шлюз PocketHarness на ПК (Node.js 20+). Сборка с GitHub обновляет себя сама из GitHub Releases; эта сборка из Google Play обновляется через Google Play.
```

## App access для ревью (важно!)

Приложение не имеет своего облака: оно подключается к шлюзу на компьютере
пользователя. Чтобы ревьюер мог проверить функциональность, на время ревью
нужен доступный из интернета демо-хост со встроенным эхо-агентом (не нужны
AI-ключи и нет расходов). На VPS или ПК с публичным адресом:

```sh
node bridge/bridge.mjs --demo --set-password "<пароль для ревьюера>"
node bridge/bridge.mjs --demo --host 0.0.0.0 --port 8787
```

`--demo` включает встроенный агент `bridge/demo-agent.mjs` и мгновенное
одобрение новых устройств с правами view / send / models / files (без admin,
без запоминания, только на сессию). После ревью смените пароль.

В Play Console → **App content → App access** → «All or some functionality is
restricted» → Add instructions (вставьте текст ниже, подставив адрес и пароль):

```text
PocketHarness is a client for an AI agent running on the user's own PC; it has no cloud backend of its own. For review, a demo host with a built-in echo agent is running:

1. On the first screen choose "Control my PC", type the host and port <PUBLIC_HOST>:8787 (no http://) and tap Connect.
2. Enter the remote-control password: <REVIEW_PASSWORD>.
3. No PC-side approval is needed: the demo host approves the device automatically (session only, view/send/models/files, no admin).
4. The chat list opens. Tap the new chat button, type any message and send it — the demo agent answers with a formatted Markdown reply. The swipe menu (top-left burger or swipe from the left edge) has hosts, settings, "Thank the author" and more.
5. To try the PC side too: on any computer run `node bridge/bridge.mjs --port 8787` (Node.js 20+, same repository), connect the app to <PC_IP>:8787 and approve the request on http://127.0.0.1:8787/admin . Full guide: https://github.com/Dar1ingg4/PocketHarness/blob/main/docs/GUIDE.md

Source code (MIT): https://github.com/Dar1ingg4/PocketHarness
```

Держите демо-хост включённым, пока идёт ревью (VPS или туннель на ваш ПК).

## Data safety (ответы)

- Does your app collect or share any of the required user data types? — **No**
  (приложение не имеет аналитики и не отправляет данные разработчику; трафик
  идёт только на выбранный пользователем ПК и в GitHub за обновлениями/ссылками).
- Data types — ничего не выбрано (None).
- Is all of the user data encrypted in transit? — **No** (локальная сеть / ваша
  сеть; Tailscale шифрует канал сам).
- Do you provide a way for users to request that their data is deleted? — **No**
  (аккаунтов нет; данные удаляются вместе с приложением или отзывом устройства
  на ПК — поясните это в поле описания).
- Children / Families policy — **No**; Ads — **No**; In-app purchases — **No**.
- Security practices: Data is encrypted in transit — **No**; you do not ask
  users to create an account — отметьте «My app does not have accounts».

## Финальный чек-лист

- [ ] GitHub Pages включён → `https://dar1ingg4.github.io/PocketHarness/privacy.html` открывается
- [ ] В Play Console вставлены Privacy policy URL, тексты EN/RU, иконка, feature graphic
- [ ] Загружены скриншоты из `store/play/screenshots/en/` (EN) и `store/play/screenshots/ru/` (RU)
- [ ] Видео из `store/play/videos/` залиты на YouTube (Unlisted) / Google Drive, ссылки вставлены в FGS-декларации
- [ ] AAB `PocketHarness-v2.7.1.aab` загружен в Internal testing, установка из Play работает
- [ ] Заполнены App content: App access (с живым демо-хостом!), Data safety, Content rating, Target audience, Foreground service permissions (mediaProjection + specialUse)
- [ ] Пройдено closed testing 12 тестировщиков × 14 дней (если аккаунт личный)
- [ ] Production → Review and release
