<p align="center">
  <img src="assets/branding/logo_wide.png" alt="PocketHarness" width="620">
</p>

# PocketHarness

**Ваш AI-агентный харнесс в кармане.** Android-приложение (Flutter) и небольшой
шлюз на Node.js без зависимостей, который позволяет смотреть и вести сессии
AI-агента на ПК с телефона — по домашнему Wi-Fi или через
[Tailscale](https://tailscale.com).

Интерфейс повторяет сайдбар, ленту и композер харнесса и адаптирован под
телефон: проекты и чаты, живой транскрипт, Markdown, reasoning, tool calls,
подтверждения, выбор модели, Stop, New Chat.

Бесплатно и open source (MIT). Без облака, аккаунтов и телеметрии.

```
Телефон (приложение PocketHarness)  ──HTTP──▶  Шлюз (bridge.mjs, Node 22+, без зависимостей)  ──▶  Адаптер харнесса
   LAN / Tailscale                            доступ, API, оверлей, админка, QR-привязка           ├─ bionic  (LM Studio Bionic)
                                                                                                  ├─ claude  (Claude Code CLI)
                                                                                                  ├─ codex   (OpenAI Codex CLI)
                                                                                                  ├─ openai  (любой /v1/chat/completions)
                                                                                                  └─ cli     (любая консольная команда)
```

## Что умеет

**Просмотр**

- Проекты и чаты, как в сайдбаре на ПК; статусы: работает / ждёт подтверждения /
  непрочитанные.
- Транскрипт сессии: реплики пользователя, ответы ассистента, Markdown,
  свёрнутые блоки **Reasoned**, tool calls с аргументами и результатом, бейджи
  изменённых файлов (+/−), карточки одобрения, ошибки, подсессии (открываются
  тапом).
- **Сворачиваемая лента работы (work trace)**, как в настольном харнессе:
  размышления, вызовы инструментов и подсессии между двумя прямыми ответами
  собираются в одну строку — `Worked for 12s` после завершения хода или живой
  счётчик `Called 3 tools, read 1 file, edited 1 file`, пока агент работает
  (просто `Worked`, если пока только размышления). Тап разворачивает: внутри
  каждый блок `Reasoned` и каждый вызов инструмента открывается отдельно, а в
  заголовке группы появляется полная сводка. Состояние группы и плиток
  привязано к id блоков, поэтому открытая `Reasoned` или детали вызова не
  закрываются, пока агент продолжает работу и приходят новые блоки.
- **Живые обновления по SSE** (`GET /api/events`): новые блоки, начало и конец
  хода, подтверждения, очередь и изменения списка сессий присылает шлюз, а
  приложение догружает только новую страницу транскрипта — без опроса, пока
  поток жив (точка в статус-баре синяя; серая — запасной опрос). При обрыве
  приложение переподключается с задержкой и тем временем опрашивает раз в
  2.5 с; шлюзы старее 1.9.0 (без `/api/events`) опрашиваются молча.
- Статус-бар с числом записей и токенами контекста, **Load older messages**
  для огромных сессий, картинки и вложения.
- Можно открыть любую существующую сессию.
- **Удобства для телефона:** композер хранит **черновик для каждой сессии**
  (переживает переключение чатов и перезапуск приложения), при прокрутке вверх,
  пока агент пишет, появляется кнопка **«N new messages / Jump to latest»**, а
  **долгое нажатие** на сообщение копирует его текст.

**Управление** (зависит от адаптера харнесса, см. [Харнессы](#харнессы))

- Отправка задач из композера; если сессия занята, сообщение встаёт в очередь
  Bionic (*Add to send queue*) со счётчиком в статус-баре.
- **Панель очереди** (над композером, сворачивается): сообщения, ждущие
  текущего хода; у каждого — **Send now** (прервать ход и отправить это
  сообщение сразу же; при работающем ходе спрашивает подтверждение),
  **Steer after tools** (переключатель-молния), **Edit** (диалог на месте) и
  **удаление из очереди**.
- **Слэш-команды**: ввод `/` в композере открывает список команд харнесса
  (Bionic: Install Skill, Create Skill, Archive, Rename Session, Fork, Compact,
  Code Review) с описаниями и живой фильтрацией по мере ввода. Тап по команде
  подставляет её ключевое слово в композер — **Send** запускает её как
  настоящую команду через меню «/» самого Bionic: `/compact` сжимает чат, а не
  уходит модели как текст, `/rename Новое имя` переименовывает чат, `/review`
  открывает карточку Code Review и т.д. Набранное вручную ключевое слово
  работает так же (подсказка над полем говорит, что сделает Send).
- **Вложения** (скрепка): шторка **Attach files** с двумя хранилищами, у
  каждого своё право доступа:
  - **Хранилище пользователя** (`userFiles`): файлы, загруженные с телефона и
    хранящиеся на ПК неделю. **Upload from this phone** загружает новые файлы
    (до 25 МБ), тап по файлу прикрепляет его к следующему сообщению, корзина
    удаляет из хранилища. Список переживает перезапуск приложения — файл можно
    прикрепить позже без повторной загрузки.
  - **Хранилище хоста** (`hostFiles`): просмотр папок самого ПК — быстрые
    корни (домашняя папка, Desktop, Documents, Downloads, Pictures, диски),
    кнопка вверх и текущий путь — тап по файлу прикрепляет его по пути. Файл
    читается с диска ПК в момент отправки задачи и никогда не копируется и не
    удаляется. Набор доступных папок можно сузить переменной
    `POCKETHARNESS_HOST_ROOTS` на шлюзе.
  До 8 файлов на сообщение (по 25 МБ); чипы над полем показывают имя и размер,
  крестик убирает вложение. Без обоих прав шторка подсказывает, как выдать их
  на ПК.
- **Недельные лимиты** в левом меню (☰): шторка в стиле вкладки *Billing* из
  настроек Bionic — биллинг-аккаунт, **Your plan** (название и цена в месяц) и
  **Usage limit**: **Weekly usage limit** с процентом остатка, полосой
  прогресса и временем сброса (плюс 5-часовые и модельные лимиты, если харнесс
  их отдаёт). Данные — `GET /api/control/billing` (capability `billing`, scope
  `view`), читает локальный кэш облачного аккаунта Bionic (`cloud-account.json`).
- **Shell mode** (иконка щита / робота / предупреждения, цвет показывает
  режим): *Off*, *Ask every time*, *Auto Review*, *Allow all* — как в Bionic
  Command approval settings (нужно право `admin`).
- **Auto-compact** (кнопка слева от Shell mode, иконка сжатия, акцентный цвет
  при включённом): открывает шторку с переключателем для сессии и порогом
  контекста в токенах (по умолчанию 100000). Пока функция включена, а сессия
  свободна и контекст достиг порога, шлюз запускает `/compact` через штатное
  меню команд харнесса (нужны право `send` и возможность `slashCommands` —
  Bionic).
- **Голосовой ввод** (микрофон): диктовка в композер через распознавание речи
  телефона; дописывает к уже набранному тексту. Если распознаватель отвечает
  `error_permission`, приложение выясняет причину — своё разрешение на
  микрофон, системный переключатель микрофона или сервис распознавания без
  собственного разрешения Microphone (известный случай MIUI/Xiaomi) — и
  предлагает исправление: выдать микрофон сразу, открыть настройки приложения
  сервиса распознавания или системные настройки «Голосовой ввод».
- **Stop** — прервать текущий ход.
- Карточки подтверждений над композером (кнопки выбора + свободный ответ для
  «No, tell the agent to do something else»).
- Чип модели → bottom sheet: поиск по моделям, список моделей, уровни reasoning
  (набор зависит от модели).
- **New Chat** и переключение сессии на ПК.

**Удалённый доступ по паролю**

- Один сценарий входа: ввести адрес ПК и нажать **Connect**. Приложение
  спрашивает ПК, помнит ли он это устройство.
- **Запомненное устройство** → просто входит: без пароля и без подтверждения на
  ПК. Телефон присылает свой client id и собственный ключ устройства, ПК их
  сверяет.
- **QR-привязка:** на ПК откройте `http://127.0.0.1:8787/pair` — там QR-код с
  адресом и **одноразовым кодом привязки** (живёт 5 минут, срабатывает один
  раз; кнопка *New code* обновляет). На телефоне нажмите **Scan QR code**:
  адрес и код подставятся сами, код уходит вместо пароля. В QR нет пароля и
  мастер-ключа.
- **Поиск хостов в Wi-Fi:** телефон рассылает маленький UDP-запрос на порт
  шлюза и показывает все ответившие ПК PocketHarness (имя, адрес, харнесс,
  версия) — тап подключает, **+** сохраняет в Quick connect. Отключается
  ключом `--no-discovery` (или `"discovery": false` в `config.json`).
- **Новое устройство** → приложение показывает поле remote-control пароля
  (задаётся на ПК). Введите его и имя устройства → на ПК появляется запрос.
- Владелец ПК подтверждает его в локальной админ-странице
  `http://127.0.0.1:8787/admin`: галочки прав, галочка **Remember this device**
  (включена по умолчанию), кнопка Approve.
- **Ключи устройств — из мастер-ключа.** Мастер-ключ лежит только на ПК в
  `~/.pocketharness/config.json`: он никогда не показывается, не печатается и
  не принимается как вход. Запоминая устройство, ПК выводит для него ключ —
  `HMAC-SHA256(masterKey, "pocketharness-device-key-v1:" + deviceId)`. У каждого
  устройства свой ключ, в `access.json` не хранится ничего секретного, а замена
  мастер-ключа обнуляет доверие ко всем запомненным устройствам.
- **Права (scopes):** `view` (проекты, сессии, транскрипты), `send` (задачи,
  Stop, подтверждения, New Chat), `models` (модель и reasoning), `admin`
  (администрирование и отладочный `eval`), `userFiles` (загрузка файлов с
  телефона в хранилище пользователя и их прикрепление), `hostFiles` (просмотр
  папок ПК и прикрепление файлов из хранилища хоста). Доступ к файлам выключен,
  пока его не выдали: на админ-странице есть галочки **User files** и
  **Host files** (пресет *Full* включает обе). Приложение скрывает недоступные
  действия, шлюз отвечает `403 insufficient_scope`.
- **Запомненные устройства** переживают перезапуск шлюза и переподключаются без
  пароля до отзыва; session-устройства — 24 часа или до перезапуска шлюза.
- **Disconnect** в приложении спрашивает, отзывать ли доступ: *Disconnect* —
  устройство остаётся запомненным (вход без пароля); *Revoke access* — отзывает
  устройство на ПК сразу, его ключ моментально перестаёт работать.
- **Оверлей «Remote control»** в окне харнесса: пока удалённое устройство было
  активно за последние 60 секунд, слева сверху висит плашка
  `● Remote control · <N>`. Каждое активное подключение — отдельная ячейка со
  своими кнопками **■ Stop** и **Revoke access**. **■ Stop** мгновенно отключает
  это устройство — его токен перестаёт работать сразу; для запомненного
  устройства затем спрашивается `Revoke access?`: **✓** навсегда убирает его из
  запомненных, **✕** оставляет запомненным (удержание снимается, телефон снова
  входит без пароля); если вопрос остался без ответа 60 секунд, устройство тоже
  остаётся запомненным. Session-устройство (не запомненное) отзывается сразу,
  вопрос не показывается. **Revoke access** в ячейке сразу отключает устройство
  и убирает его из запомненных без вопроса. Свёрнутая в маленький квадрат с `!`
  плашка показывает в правом нижнем углу число активных подключений. Обычный
  **Disconnect** на телефоне (или потеря его последнего SSE-потока) сразу
  убирает устройство из активных — оверлей пропадает своевременно, устройство
  при этом остаётся запомненным.

**Уведомления агента (Android)**

- Пока приложение подключено, оно следит за SSE-потоком шлюза и показывает
  локальные уведомления: **Agent is working** (с кнопкой **Stop**, прерывающей
  ход), **Approval needed** (варианты подтверждения становятся кнопками
  уведомления), **Agent finished / stopped / error**, а также **Disconnected**,
  когда на ПК нажали Stop или отозвали доступ. Тап по уведомлению открывает
  этот чат.
- **Settings → Agent notifications** (в левом меню): общий переключатель,
  переключатели событий, **Only when the app is in the background** (по
  умолчанию включён), **Keep the connection alive in the background**
  (foreground-сервис с постоянным малозаметным уведомлением *Connected to
  <PC>*, по умолчанию включён), статус системного разрешения с кнопкой
  **Allow** и **Test**. Android 13+ один раз спрашивает разрешение на
  уведомления.

**Безопасность (2.0)**

- **Журнал аудита:** входы, ошибки пароля и кодов привязки, запросы доступа,
  одобрения, отзывы, решения Stop/Keep и ротация мастер-ключа пишутся в
  `~/.pocketharness/audit.jsonl` (секреты — никогда). Последние 30 событий —
  на админ-странице (**Security log**), в консоли — `node bridge/bridge.mjs
  --list-audit [n]`.
- **Лимиты попыток:** 8 неверных паролей за 10 минут или 10 неверных кодов
  привязки за 5 минут блокируют эндпоинт на 5 минут; 120 неудачных тихих
  входов с одного IP за 5 минут блокируются (`429 too_many_attempts`).
- **Ротация мастер-ключа:** `node bridge/bridge.mjs --rotate-master-key`
  заменяет корневой ключ (действует после перезапуска шлюза); каждое
  запомненное устройство надо подтвердить заново.
- **Опциональный HTTPS:** `--tls-cert cert.pem --tls-key key.pem` включает HTTPS;
  нужен сертификат, которому доверяет телефон (например, Tailscale или
  Let's Encrypt), адрес — `https://host:port`.
- **Заголовки защиты** на всех ответах: `X-Content-Type-Options: nosniff`,
  `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer`, `Permissions-Policy`
  и CSP на локальных страницах.

- **После Stop приложение молчит:** как только ПК остановил удалённое
  управление, приложение не делает к ПК ни одного запроса — ни опроса, ни
  тихого входа, ни переподключения SSE — и показывает *Disconnected on the PC*
  с кнопкой **Reconnect**. Это действует и после **✕** на ПК: устройство
  остаётся запомненным, но приложение само не входит, пока вы не нажмёте
  **Reconnect** (пароль не нужен) или не откроете приложение заново и не
  нажмёте **Connect** на показанном там уведомлении. Переключатель
  **Settings → Auto-reconnect after Stop on the PC** (в левом меню, по
  умолчанию выключен) возвращает автоматический вход: приложение повторяет
  попытку каждые 2 с, пока экран на переднем плане, и само продолжает работу,
  как только ПК снимает удержание (в течение 75 с).

**Окно подключений на ПК (Connections)**

- **`bridge\connections.cmd`** открывает небольшое окно
  (`http://127.0.0.1:8787/connections`, только на самом ПК) с двумя
  карточками — **Tailscale** и **Wi-Fi**. У каждой переключатель вкл/выкл (по
  умолчанию включены оба), живой адрес `IP:port` для ввода в приложении
  (с кнопкой **Copy**) и нумерованный список условий: ✓ зелёная галочка —
  условие выполнено, ✗ красный крестик — не выполнено (адаптер подключён,
  профиль сети Private, брандмауэр Windows пропускает входящий TCP 8787,
  шлюз слушает адрес). У невыполненного условия про брандмауэр есть кнопка
  **Allow…** — она добавляет правило брандмауэра Windows (запрос UAC на ПК).
- Шлюз всегда слушает `127.0.0.1:8787` (админ-страница и само окно) и открывает
  отдельный слушатель на каждый включённый путь: `<IP Tailscale>:8787` и
  `<IP Wi-Fi>:8787`. Выключение переключателя сразу закрывает слушатель, выбор
  сохраняется в `listen.wifi` / `listen.tailscale` в `~/.pocketharness/config.json`.
  Если IP ПК поменялся (другая Wi-Fi-сеть, переподключение Tailscale), слушатель
  в течение нескольких секунд переезжает на новый адрес.

**Иконка в трее Windows**

- **`bridge\tray.cmd`** запускает иконку в системном трее ПК (PowerShell +
  WinForms, ничего доустанавливать не нужно). Цвет иконки — состояние: синий —
  шлюз слушает, янтарный — устройство ждёт подтверждения, серый — нет ни одного
  слушателя, красный — шлюз не запущен. **Левый клик** открывает тёмную
  всплывающую панель в стиле Connections: статус шлюза, ожидающие запросы
  доступа (устройство, платформа, IP, обратный отсчёт, **Allow / Deny**,
  «Remember this device» включён по умолчанию), карточки **Tailscale** и
  **Wi-Fi** с переключателем, живой `IP:port`, условия ✓/✗ и кнопку **Allow…**
  для брандмауэра; внизу — **Pair phone…**, **Connections**, **Admin** (окно
  Edge, если Edge установлен). **Правый клик** — быстрое меню с теми же
  переключателями (невыполненные условия в подсказке), Refresh now и Quit.
  Новый запрос доступа проигрывает звук и сам открывает панель. Лог:
  `~/.pocketharness/tray.log`; запускается в одном экземпляре.

**Экран подключения**

- Вводится только **IP и порт** — `100.64.0.10:8787`, без `http://`
  (`http://` и `https://` тоже принимаются; порт по умолчанию `8787`).
- **Connect**: если ПК помнит этот телефон, вход в один тап и без пароля; иначе
  появляется поле remote-control пароля и запрос уходит на ПК на подтверждение.
- **Scan QR code**: сканирует QR-код привязки с ПК (`/pair`) и подключается по
  одноразовому коду вместо пароля.
- **Find hosts on Wi-Fi**: ищет шлюзы PocketHarness в локальной сети; тап по
  найденному ПК подключает, **+** сохраняет в Quick connect. Короткий гайд:
  [docs/GUIDE.ru.md](docs/GUIDE.ru.md) · [in English](docs/GUIDE.md).
- **Quick connect**: сохранённые хосты чипами и кнопка **+ Add host**
  (IP/хост, порт, необязательное имя). Тап по сохранённому хосту сразу
  подключается. Свайп от левого края (или ☰) открывает шторку со списком хостов;
  на Home такая же шторка с данными подключения и Disconnect. В шторке экрана
  подключения сразу под **Add host** находится **Check for updates**.

**Обновление внутри приложения**

- При каждом запуске приложение один раз тихо проверяет GitHub Releases в
  фоне на наличие новой версии. Если обновление есть, пункт **Check for
  updates** в боковом меню Home и в шторке экрана подключения под **Add host**
  заменяется на **Update available** (акцентные иконка, текст и точка; в
  подзаголовке — установленная и новая версии), а на Home над списком чатов
  появляется баннер **Update available**. **✕** скрывает баннер до следующего
  запуска. Нажатие на любой из пунктов всегда запускает свежую проверку;
  сетевая ошибка не скрывает уже найденное обновление.
- Кнопка **Update** скачивает APK релиза прямо в приложении с прогресс-баром
  и счётчиком байт (можно отменить), кладёт его в
  `Android/data/dev.pocketharness.app/files/Download/` и передаёт системному
  установщику Android. Повторная попытка использует уже скачанный APK.
- Для первого обновления Android попросит разрешение **«Установка неизвестных
  приложений»**: приложение откроет системный экран *«Установка неизвестных
  приложений → PocketHarness»*, где нужно включить *«Разрешить установку из
  этого источника»* и, вернувшись, снова нажать **Update**. Если Google Play
  Защита предложит проверку — выберите *«Установить без проверки»*.

**Адаптеры харнессов**

Шлюз не знает, с каким харнессом работает: всё специфичное — в адаптере. В
комплекте пять адаптеров:

| Адаптер | С чем работает | Возможности |
| --- | --- | --- |
| `bionic` | LM Studio Bionic: SQLite сессий (только чтение) + управление UI по CDP | `view, send, interrupt, approvals, models, reasoning, newChat, open, files, eval, queue, attachments, shellMode, slashCommands` |
| `claude` | Claude Code CLI (`claude -p --output-format stream-json`): размышления, текст, tool calls, выбор модели, продолжение диалога | `view, send, interrupt, models, newChat` |
| `codex` | OpenAI Codex CLI (`codex exec --json`): размышления, сообщения, shell-команды, изменения файлов, продолжение диалога | `view, send, interrupt, newChat` |
| `openai` | любой OpenAI-совместимый `/v1/chat/completions`: LM Studio Server, Ollama, llama.cpp, vLLM, OpenAI… | `view, send, interrupt, models, newChat` |
| `cli` | консольный харнесс: задача на stdin, ответ из stdout | `view, send, interrupt, newChat` |

`/api/health` и `/api/harness` сообщают активный харнесс и его capabilities;
приложение по ним скрывает недоступные элементы (например, у `cli` исчезает
чип модели).

## Быстрый старт

### 1. ПК — запустить шлюз

Нужен [Node.js](https://nodejs.org) 22+ (проверено на Node 26). `npm install`
не нужен — у шлюза нет зависимостей.

```sh
node bridge/bridge.mjs
# или в Windows: bridge\start-bridge.cmd
```

При первом старте шлюз печатает адреса (мастер-ключ не печатается никогда):

```
Access admin page: http://127.0.0.1:8787/admin
Connections window: http://127.0.0.1:8787/connections  (open bridge\connections.cmd)
Local: http://127.0.0.1:8787
  Tailscale: http://100.64.0.10:8787
  Wi-Fi:     http://192.168.1.3:8787
```

- Мастер-ключ генерируется при первом старте и хранится в
  `~/.pocketharness/config.json` (права 0600). Он никогда не покидает ПК и не
  является входом: только из него выводятся ключи запомненных устройств.
- Каталог настроек: `~/.pocketharness` (`%USERPROFILE%\.pocketharness` в
  Windows), переопределяется `POCKETHARNESS_HOME`. Старый `~/.bionic-remote`
  мигрирует автоматически при первом старте.
- Порт по умолчанию `8787` (`--port`). По умолчанию шлюз слушает `127.0.0.1`
  и отдельно — адрес Tailscale и адрес Wi-Fi/LAN (переключаются в окне
  Connections, см. выше); `--host <addr>` (или `BRIDGE_HOST`) задаёт старую
  фиксированную привязку и отключает переключатели Connections.

Ключи:

```
--port <n>             порт (по умолчанию 8787, env BRIDGE_PORT)
--host <addr>          фиксированная одна привязка (по умолчанию: 127.0.0.1 + управляемые слушатели Tailscale и Wi-Fi), env BRIDGE_HOST
--harness <id>         адаптер: bionic | claude | codex | openai | cli (по умолчанию bionic, env POCKETHARNESS_HARNESS)
--list-harnesses       показать доступные адаптеры и выйти
--set-password [pw]    задать remote-control пароль (без аргумента — спросит в консоли)
--clear-password       снять пароль
--list-devices         список одобренных устройств
--revoke-device <id>   отозвать устройство
--list-audit [n]       последние n событий аудита безопасности (по умолчанию 20) и выход
--rotate-master-key    заменить мастер-ключ (все запомненные устройства придётся одобрить заново; перезапустить шлюз)
--no-discovery         не отвечать на UDP-поиск хостов в локальной сети
--tls-cert <file>      отдавать HTTPS с этим сертификатом (PEM; вместе с --tls-key)
--tls-key <file>       приватный ключ (PEM) для --tls-cert
```

`http://127.0.0.1:8787/pair` — QR-код привязки и одноразовый код,
`http://127.0.0.1:8787/connections` — переключатели Tailscale / Wi-Fi и живые
адреса.

### 2. Выбрать харнесс

Один харнесс на процесс шлюза; выбирается ключом `--harness` (или env
`POCKETHARNESS_HARNESS`).

<details>
<summary><b>LM Studio Bionic</b> (<code>--harness bionic</code>, по умолчанию)</summary>

- **Просмотр** читает базу сессий Bionic (`~/.lmstudio` или `--bionic-home
  <dir>`) — только чтение, шлюз в неё не пишет.
- **Управление** идёт через UI Bionic по локальному CDP-порту. Запустите Bionic
  с `--remote-debugging-port=9222` — в Windows это
  `scripts\start-bionic-debug.cmd` (Bionic предварительно полностью закрыть).
  Без CDP приложение работает в режиме просмотра.
- Ключи: `--bionic-home <dir>` (env `BIONIC_HOME`), `--cdp-port <n>` (по
  умолчанию 9222, env `BIONIC_CDP_PORT`).
- Самый богатый адаптер: проекты, подсессии, файлы, подтверждения, выбор модели
  и reasoning, оверлей «Remote control».
</details>

<details>
<summary><b>Любой OpenAI-совместимый API</b> (<code>--harness openai</code>)</summary>

LM Studio Server (включить локальный сервер в LM Studio, по умолчанию
`http://127.0.0.1:1234/v1`), Ollama (`http://127.0.0.1:11434/v1`),
llama.cpp server, vLLM, OpenAI и т.п.

```sh
node bridge/bridge.mjs --harness openai --openai-base http://127.0.0.1:1234/v1
node bridge/bridge.mjs --harness openai --openai-base http://127.0.0.1:11434/v1 --openai-key sk-...
```

- Ключи: `--openai-base <url>` (env `OPENAI_BASE_URL`, по умолчанию
  `http://127.0.0.1:1234/v1`; к голому `host:port` дописывается `/v1`),
  `--openai-key <key>` (env `OPENAI_API_KEY`).
- Чаты хранятся локально у шлюза в `~/.pocketharness/adapters/openai.json` и
  видны в приложении в разделе *Chats*.
- Это обычный чат: без инструментов, подтверждений и проектов.
</details>

<details>
<summary><b>Claude Code CLI</b> (<code>--harness claude</code>)</summary>

Запускает `claude -p --output-format stream-json --verbose` на каждую задачу и
разбирает NDJSON-поток: размышления, ответы, tool calls с результатами, выбор
модели (`sonnet`, `opus`, `haiku`) и продолжение диалога (`--resume`).

```sh
node bridge/bridge.mjs --harness claude --claude-cwd D:\repo
node bridge/bridge.mjs --harness claude --claude-model sonnet --claude-permission-mode plan
```

- Ключи: `--claude-command <cmd>` (по умолчанию `claude`), `--claude-cwd <dir>`,
  `--claude-model <name>`, `--claude-permission-mode default|acceptEdits|plan|bypassPermissions`
  (по умолчанию `acceptEdits`), `--claude-timeout <сек>`.
- CLI должен быть установлен и залогинен на ПК; чаты — в
  `~/.pocketharness/adapters/claude.json`.
</details>

<details>
<summary><b>OpenAI Codex CLI</b> (<code>--harness codex</code>)</summary>

Запускает `codex exec --json` (и `codex exec resume <thread-id>`) и разбирает
поток JSON-событий: размышления, сообщения, shell-команды с выводом, изменения
файлов. Id треда сохраняется, поэтому следующие задачи продолжают диалог.

```sh
node bridge/bridge.mjs --harness codex --codex-cwd D:\repo
node bridge/bridge.mjs --harness codex --codex-model gpt-5-codex
```

- Ключи: `--codex-command <cmd>` (по умолчанию `codex`), `--codex-cwd <dir>`,
  `--codex-model <name>`, `--codex-timeout <сек>`.
- CLI должен быть установлен и залогинен на ПК; чаты — в
  `~/.pocketharness/adapters/codex.json`.
</details>

<details>
<summary><b>Консольная команда</b> (<code>--harness cli</code>)</summary>

Запускает команду на каждую задачу: задача пишется в **stdin** (и в переменную
`POCKETHARNESS_PROMPT`), **stdout** становится ответом ассистента.

```sh
node bridge/bridge.mjs --harness cli --cli-command "ollama run qwen2.5-coder"
node bridge/bridge.mjs --harness cli --cli-command "my-agent --headless" --cli-cwd D:\repo
```

- Ключи: `--cli-command <cmd>` (env `POCKETHARNESS_CLI_COMMAND`), `--cli-cwd
  <dir>` (env `POCKETHARNESS_CLI_CWD`), `--cli-timeout <секунд>` (по умолчанию
  600, env `POCKETHARNESS_CLI_TIMEOUT`).
- Stop прерывает всё дерево процессов; ненулевой код выхода показывается
  блоком ошибки в транскрипте.
- Чаты хранятся в `~/.pocketharness/adapters/cli.json`. Команда запускается
  заново на каждую задачу — историю храните внутри команды, если она нужна.
</details>

### 3. Телефон — установить приложение

- Собрать самому (см. ниже) или скачать APK из [Releases](https://github.com/Dar1ingg4/PocketHarness/releases) на GitHub.
  После первой установки приложение обновляется само: проверяет новые релизы и
  ставит APK внутри приложения (см. «Обновление внутри приложения» выше).
- **Уже стоит 1.9.0 или старее?** Удалите старую версию перед установкой
  2.0.0: установка 2.0.0 поверх 1.9.0 падает с ошибкой Android «конфликтует с
  другим пакетом» (новый APK конфликтует со старой копией самого себя).
  Удаление стирает данные приложения, поэтому телефон придётся заново
  подтвердить на ПК.
- Проще всего: на ПК откройте `http://127.0.0.1:8787/pair` и нажмите на
  телефоне **Scan QR code** — адрес и одноразовый код привязки подставятся
  сами. Или **Find hosts on Wi-Fi** — выбрать ПК из списка.
- Либо введите `IP:порт` ПК, например `100.64.0.10:8787` (Tailscale) или
  `192.168.1.50:8787` (домашний Wi-Fi). Сохраните кнопкой **+ Add host**,
  чтобы потом подключаться одним тапом.
- Нажмите **Connect**: запомненное устройство войдёт сразу; новое спросит
  remote-control пароль (или возьмёт код из QR) и будет ждать подтверждения
  на ПК.

### 4. Удалённый доступ (рекомендуется для телефона)

1. На ПК задайте remote-control пароль:

   ```sh
   node bridge/bridge.mjs --set-password        # спросит пароль
   node bridge/bridge.mjs --set-password my-pass
   ```

   Пароль также задаётся, меняется и снимается на `http://127.0.0.1:8787/admin`
   (страница открывается только в браузере на ПК). Хранится как scrypt-хэш в
   `~/.pocketharness/access.json`.

2. На телефоне откройте экран подключения, введите адрес ПК и нажмите
   **Connect**. ПК проверяет, помнит ли он это устройство: если да — телефон
   входит без пароля. Если нет — появляется поле пароля: введите пароль и имя
   устройства → **Request access**. Телефон ждёт подтверждения.

3. На ПК откройте `http://127.0.0.1:8787/admin`: отметьте права (View / Control
   / Model / Admin или пресет), оставьте галочку **Remember this device**, нажмите
   **Approve**. Телефон подключится сам и получит собственный ключ устройства,
   выведенный из мастер-ключа ПК, — в следующий раз он войдёт без пароля.
   **Disconnect** на телефоне спрашивает, сохранить ли это доверие или отозвать
   устройство; обычный *Disconnect* ещё и сразу сообщает ПК об уходе, поэтому
   оверлей *Remote control* пропадает через мгновение, а устройство остаётся
   запомненным.

Там же можно менять права устройств и отзывать их; из консоли:

```sh
node bridge/bridge.mjs --list-devices
node bridge/bridge.mjs --revoke-device dev_…
node bridge/bridge.mjs --clear-password
```

Если устройство отозвали, пока приложение открыто, сессия показывает красную
плашку «Access revoked» и прячет композер, а Home — экран «Access revoked» с
кнопками Retry и Change connection.

### 5. Tailscale (работа откуда угодно)

1. Поставьте Tailscale на ПК и на телефон, войдите в один аккаунт.
2. Перезапустите шлюз — в выводе появится строка `Tailscale: http://100.x.y.z:8787`
   (окно Connections тоже показывает его вживую, с переключателем).
3. Укажите этот адрес в приложении.

Tailscale бесплатен для личного использования, трафик идёт внутри вашего
tailnet. LM Studio LM Link с Tailscale сосуществует (так написано в их FAQ).

### Автозапуск в Windows

`Win+R` → `shell:startup` → положить туда ярлык на `bridge\start-bridge.cmd`.

## API

Всё, кроме публичных auth-эндпоинтов, требует
`Authorization: Bearer <ключ устройства>` (ключ запомненного устройства или
живого session-устройства; мастер-ключ **не** принимается). Ошибки — JSON
`{"error": {"code": "...", "message": "..."}}`; невозможное действие
возвращает HTTP 200 и `{"ok": false, "error": "<код>"}`.

**Просмотр**

| Эндпоинт | Назначение |
| --- | --- |
| `GET /api/harness` | Активный харнесс: `{id, name, description, capabilities, offlineHint}` |
| `GET /api/health` | Состояние шлюза и харнесса, hostname, версия, `harness`, `adapters` |
| `GET /api/projects` | Проекты (или один *No Project* у локальных чат-адаптеров) |
| `GET /api/projects/:pid/sessions?includeTransient=1` | Сессии проекта |
| `GET /api/projects/:pid/sessions/:sid` | Метаданные сессии |
| `GET /api/projects/:pid/sessions/:sid/blocks?limit=60&before=&head=` | Страницы транскрипта (`before` — в прошлое, `head` — опрос изменений) |
| `GET /api/projects/:pid/sessions/:sid/queue` | Очередь сообщений: `{items: [{id, type, text, createdAt, isSteering, scheduledForTimestamp?, attachments}]}` (capability `queue`; иначе `supported: false`) |
| `GET /api/projects/:pid/files/:storeKey` | Картинки и вложения (capability `files`); ссылки в транскрипте — пути относительно шлюза, приложение достраивает адрес шлюза |
| `POST /api/uploads` | Загрузить файл в хранилище пользователя: тело — сырые байты, заголовок `X-File-Name` (URI-encoded), `Content-Type`; ответ `{upload: {id, name, size, mime}}` (scope `userFiles`, capability `attachments`, лимит 25 МБ) |
| `GET /api/user-files` | Файлы в хранилище пользователя: `{ok, files: [{id, name, size, mime, createdAt}]}`, новые первыми (scope `userFiles`; хранятся 7 дней) |
| `POST /api/user-files/remove` `{id}` | Удалить файл из хранилища пользователя (scope `userFiles`; 404, если его уже нет) |
| `GET /api/host-files?path=` | Просмотр хранилища хоста (scope `hostFiles`): список папки — без `path` первый корень (домашняя папка). Ответ `{ok, path, parent, roots: [{name, path, kind: "root"}], entries: [{name, path, kind: "dir" или "file", size, mime}], truncated}`. Сначала папки, скрытые записи пропускаются, до 500 записей. `403 outside_roots` для путей вне разрешённых корней |

**Живые события (SSE, шлюз 1.9.0+)**

| Эндпоинт | Назначение |
| --- | --- |
| `GET /api/events` | Поток Server-Sent Events (scope `view`, `Accept: text/event-stream`). Первый кадр — `event: hello` `{protocol: 1, streamId, version, serverTime, heartbeatMs: 20000}`; затем `control.status` (композер, pending-подтверждение, вкладки — только при изменении) и для сессии в фокусе `session.updated` `{projectId, sessionId, headEntryId, totalEntries, generatedAt}` и `queue` `{projectId, sessionId, queue}`. `sessions.changed` `{projectId, generatedAt}` приходит при изменении хранилища сессий проекта или списка проектов. `device.revoked` отправляется прямо перед тем, как шлюз отзывает устройство и закрывает поток. Комментарий `: hb <ms>` каждые 20 с держит соединение и перепроверяет токен устройства. До 4 потоков на устройство (новый вытесняет самый старый) |
| `POST /api/events/focus` `{streamId, projectId, sessionId}` | Направить поток на сессию (пустые id — сбросить фокус). Шлюз сразу шлёт снимок `session.updated` + `queue`, если что-то изменилось; неизвестный или чужой `streamId` → 404 `stream_not_found` |

В `/api/health` есть `events: {protocol: 1, heartbeatMs: 20000}` — клиент по нему
понимает, что хаб на месте. Поток, как и всё `/api/*`, требует токен
устройства; без scope `view` → `403 insufficient_scope`.

**Управление** (проверяется capability; иначе `not_supported`)

| Эндпоинт | Назначение |
| --- | --- |
| `GET /api/control/status` | Состояние управления, активный композер, pending-подтверждение, вкладки |
| `GET /api/control/models?projectId=&sessionId=` | Модели и уровни reasoning (capability `models`) |
| `GET /api/control/billing` | План и лимиты использования (scope `view`, capability `billing`): `{ok, supported, available, generatedAtIso, account: {type, organization}, plan: {name, monthlyPriceMicrodollars} | null, limits: [{category, modelIdentifier, modelLabel, fiveHour?, weekly: {limitMicrocredits, remainingMicrocredits, remainingBasisPoints, resetsAtIso, canFundNextRequest}}]}` — очищенный вид кэша облачного аккаунта харнесса (без id и токенов) |
| `GET /api/control/slash-commands?projectId=&sessionId=` | Встроенные слэш-команды (scope `send`, capability `slashCommands`): `{ok, supported, source: "ui"|"static", commands: [{id, keyword, aliases, label, description, mode, args}]}` — Bionic читает список живьём из своего меню «/» (`mode`: `direct`, `dialog`, `card`, `template`) |
| `POST /api/control/slash_command` `{projectId, sessionId, command, text?}` | Выполнить встроенную слэш-команду через меню харнесса (`command` = id, keyword или label: `compact`, `/compact`, `Compact`; `text` = аргумент для `/rename`) (capability `slashCommands`) |
| `POST /api/control/prompt` `{projectId, sessionId, text, attachments?: [{id} | {hostPath}]}` | Отправить задачу / поставить в очередь, с файлами (capability `send`). `{id}` — файл из хранилища пользователя (scope `userFiles`, после успешной отправки удаляется из хранилища); `{hostPath}` — файл из хранилища хоста (scope `hostFiles`, читается с диска ПК при каждой отправке и не удаляется). До 8 файлов, 30 МБ суммарно. Если весь текст — встроенная слэш-команда (`/compact`, `/rename Новое имя`), выполняется команда, а не отправка модели |
| `POST /api/control/interrupt` `{projectId, sessionId}` | Stop текущего хода (capability `interrupt`) |
| `POST /api/control/queue_remove` `{projectId, sessionId, queuedUserTurnId}` | Удалить сообщение из очереди (capability `queue`) |
| `POST /api/control/queue_edit` `{projectId, sessionId, queuedUserTurnId, text}` | Отредактировать сообщение в очереди (capability `queue`) |
| `POST /api/control/queue_steer` `{projectId, sessionId, queuedUserTurnId, steering}` | Переключить *Steer after tools* (capability `queue`) |
| `POST /api/control/queue_send_now` `{projectId, sessionId, queuedUserTurnId}` | Прервать текущий ход и отправить это сообщение сразу (capability `queue`) |
| `POST /api/control/shell_mode` `{projectId, sessionId, mode}` | `off` · `manualReview` · `autoReview` · `allowAll` — политика запуска shell-команд (scope `admin`, capability `shellMode`) |
| `POST /api/control/model` `{projectId, sessionId, name}` | Выбрать модель (capability `models`) |
| `POST /api/control/reasoning` `{projectId, sessionId, level}` | Выбрать уровень reasoning (capability `reasoning`) |
| `POST /api/control/answer` `{projectId, sessionId, label, freeForm?}` | Ответить на подтверждение (capability `approvals`) |
| `POST /api/control/new_chat` | Создать новый чат → `{sessionId}` (capability `newChat`) |
| `POST /api/control/open` `{projectId, sessionId}` | Переключить харнесс на сессию (capability `open`) |
| `POST /api/control/eval` `{expression}` | Выполнить JS в рендерере харнесса; scope `admin` (capability `eval`) |

**Доступ**

| Эндпоинт | Назначение |
| --- | --- |
| `GET /api/auth/info` | Публично: задан ли пароль, версия шлюза |
| `POST /api/auth/login` `{clientId, token?}` | Публично: тихий вход запомненного (или живого session-) устройства → `{status: "approved", token, scopes, deviceId, remembered}`; иначе → `{status: "password_required"}` |
| `POST /api/auth/request` `{password, deviceName, platform, clientId}` | Публично: создать запрос доступа (401 `bad_password`, 409 `password_not_set`, 429 `too_many_attempts`) |
| `POST /api/auth/poll` `{requestId, pollToken}` | Публично: статус запроса; после Approve вернёт ключ устройства |
| `GET /api/auth/me` | Кто я: `{deviceId, isMaster: false, scopes, name, platform, remembered, expiresAt}` |
| `POST /api/auth/disconnect` | Телефон ушёл (обычный *Disconnect*): ПК сразу перестаёт считать его активным и тихо закрывает его SSE-потоки; запомненное устройство остаётся запомненным, session-устройство удаляется |
| `POST /api/auth/revoke-self` | Отозвать это устройство («Disconnect & revoke access» на телефоне); его ключ сразу перестаёт работать |
| `GET /admin` (и `/`) | Локальная админ-страница (только loopback) |
| `GET /api/admin/overview` | Пароль, ожидающие запросы, устройства |
| `GET /api/admin/net` · `POST /api/admin/net` `{variant, enabled}` | Живые слушатели Tailscale / Wi-Fi: адреса, список условий (`wifi`, `tailscale`), вкл/выкл (сохраняется в `config.json`; admin API) |
| `POST /api/admin/net/firewall` | Попросить Windows добавить входящее правило брандмауэра для порта шлюза (запрос UAC на ПК) |
| `POST /api/admin/password` `{password}` · `/password/clear` | Задать / снять пароль |
| `POST /api/admin/approve` `{id, scopes, remember}` · `/deny` `{id}` | Подтвердить / отклонить запрос |
| `POST /api/admin/revoke` `{id}` · `/scopes` `{id, scopes}` | Отозвать устройство / изменить права |

Права: `view`, `send`, `models`, `admin`, `userFiles`, `hostFiles`. Admin API пускает loopback с
заголовком `X-PocketHarness-Admin: 1` (сторонняя веб-страница такой запрос
отправить не может) или устройство с правом `admin`.

Коды ошибок: `not_supported`, `harness_unavailable`, `session_busy`,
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
`host_path_not_a_directory`, `host_path_denied`, `outside_roots`,
`host_roots_unavailable`, `path_required`.

## Безопасность

- Мастер-ключ (192 случайных бита, хранится только на ПК в `config.json`,
  права 0600) никогда не печатается, не показывается и не принимается как
  вход. Он — только корневой секрет для запомненных устройств: каждое получает
  собственный ключ
  `phd_… = HMAC-SHA256(masterKey, "pocketharness-device-key-v1:" + deviceId)`.
  В `access.json` для них не хранится даже хэш ключа (нечего украсть), а
  замена мастер-ключа отзывает все запомненные устройства.
- Все `/api/*` требуют `Authorization: Bearer <ключ устройства>`: ключ
  запомненного устройства, выведенный из мастер-ключа, или случайный ключ
  session-устройства (только в памяти, SHA-256-хэш).
- Запомненное устройство привязано к `clientId` телефона: `POST /api/auth/login`
  пускает его, только когда client id и ключ принадлежат одному устройству;
  любой другой ответ — просто `password_required`, так что эндпоинт не выдаёт,
  существует ли устройство.
- Публичные эндпоинты: `/api/auth/info`, `/api/auth/login`, `/api/auth/request`,
  `/api/auth/poll`. Пароль проверяется по scrypt-хэшу; 8 ошибок за 10 минут →
  блокировка на 5 минут (`429 too_many_attempts`). Тихие входы ограничиваются
  отдельно (120 неудач с IP за 5 минут), так что украденный токен не перебрать.
- **Коды привязки из QR** (страница `/pair`, только loopback): адрес и
  случайный одноразовый код (однозначный алфавит, 8 символов, 5 минут, один
  раз). Код даёт право только *создать запрос доступа* — владелец ПК всё равно
  одобряет его и выбирает права; 10 неверных кодов за 5 минут блокируют
  эндпоинт. В QR нет пароля, ключа устройства или мастер-ключа.
- **Поиск в локальной сети** отвечает на UDP-запрос на порту шлюза только
  именем хоста, id харнесса, версией и локальными адресами — те же данные, что
  телефон получает от `/api/auth/info`. Отключается: `--no-discovery` или
  `"discovery": false` в `config.json`.
- **Журнал аудита:** события безопасности (вход одобрен/ограничен, отказ
  пароля или кода привязки, запрос создан/одобрен/отклонён, устройство отозвано,
  решения Stop / Revoke access, ротация мастер-ключа) пишутся в
  `~/.pocketharness/audit.jsonl`; секреты — никогда. Последние события видны на
  админ-странице в **Security log**, в консоли — `--list-audit [n]`.
- **Ротация мастер-ключа:** `node bridge/bridge.mjs --rotate-master-key` пишет
  новый корневой ключ в `config.json`; после перезапуска шлюза ключи всех
  запомненных устройств перестают работать, и они запрашивают доступ заново.
- **TLS:** `--tls-cert/--tls-key` переводит все слушатели на HTTPS (TLS 1.2+).
  Нужен сертификат, которому доверяет телефон; приложение принимает
  `https://host:port` в любом поле адреса (в QR есть `tls=1`).
- **Заголовки защиты:** `X-Content-Type-Options: nosniff`, `X-Frame-Options:
  DENY`, `Referrer-Policy: no-referrer`, `Permissions-Policy` на ответах API и
  CSP с `frame-ancestors 'none'` на локальных страницах.
- Права проверяются на каждом роуте; нехватка права → `403 insufficient_scope`.
  Устройство всегда может отозвать само себя (`/api/auth/revoke-self`).
- Запросы доступа живут 5 минут; session-устройства — 24 часа или до
  перезапуска шлюза. Повторное одобрение запомненного устройства с того же
  телефона заменяет его старую запись и ключ.
- Админ-страница отдаётся только на loopback. `/api/admin/*` пускает loopback с
  заголовком `X-PocketHarness-Admin: 1` или устройство с правом `admin`.
- Просмотр Bionic ничего не пишет в его файлы (SQLite открывается read-only).
  Управление идёт через UI Bionic по CDP, который слушает только loopback
  (`127.0.0.1:9222`).
- Доступ к файлам разделён на два отдельных права. `userFiles` позволяет
  загружать файлы (до 25 МБ) в `~/.pocketharness/uploads` и прикреплять их;
  файлы старше 7 дней вычищаются. `hostFiles` позволяет смотреть папки и
  прикреплять файлы ПК, но только внутри разрешённых корней (по умолчанию —
  домашняя папка, Desktop, Documents, Downloads, Pictures и диски Windows;
  сужается переменной `POCKETHARNESS_HOST_ROOTS`). Пути разрешаются и
  symlink-и проверяются на выход из корней, скрытые записи не показываются,
  файлы больше 25 МБ отклоняются. Содержимое файлов хоста не отдаётся телефону
  напрямую — оно читается в композер харнесса только при отправке задачи с
  таким вложением.
- Шлюз не рассчитан на публичный интернет: домашний Wi-Fi или Tailscale. Не
  пробрасывайте порт 8787 на роутере.
- Без `--tls-cert/--tls-key` шлюз говорит по обычному HTTP. В Tailscale трафик
  шифрует туннель; в чужом Wi-Fi используйте TLS (собственный
  `--tls-cert/--tls-key` шлюза или reverse proxy) либо Tailscale. Самоподписанный
  сертификат Android не примет, пока его CA не установлен на телефоне.
- Обновления внутри приложения берутся из ленты GitHub Releases по HTTPS и
  передаются системному установщику Android, который не примет APK,
  подписанный другим ключом: обновление ставится только поверх сборки с тем же
  ключом.

## Ограничения

- **Адаптер Bionic:** управление идёт через UI Bionic, поэтому действие
  переключает активную вкладку Bionic на управляемую сессию (как клик в
  сайдбаре). Pending-подтверждение читается из активного композера; запрос,
  ждущий в другом чате, показывается как «Approval needed in another chat».
  Transient-подсессии — только просмотр. Набор уровней reasoning зависит от
  модели. Сообщение, отправленное во время работы сессии, Bionic ставит в
  очередь; Stop прерывает только текущий ход. Для управления Bionic должен быть
  запущен с `--remote-debugging-port=9222` (иначе только просмотр).
- **Вложения** есть только у адаптера Bionic: остальные отвечают
  `not_supported`, и приложение скрывает скрепку. Загрузка с телефона и
  прикрепление файлов из хранилища пользователя требуют права `userFiles`;
  просмотр ПК в хранилище хоста и прикрепление оттуда — `hostFiles`. Устройство,
  спаренное до появления этих прав, продолжает работать для всего остального и
  показывает подсказку в шторке Attach files, пока на админ-странице ПК не
  отметить права.
- **Недельные лимиты** берутся из кэша облачного аккаунта Bionic
  (`~/.lmstudio/apps/bionic/.internal/cloud-account.json`), который Bionic сам
  обновляет, пока запущен. Без входа в облачный аккаунт шторка сообщит, что
  данных биллинга пока нет.
- **Очередь / shell mode** есть только у адаптера Bionic: остальные
  отвечают `not_supported`, и приложение скрывает эти элементы. Редактирование,
  Send now и Steer работают через UI на ПК, поэтому сообщения очереди с
  вложениями с телефона можно только удалить (Bionic вставляет чипы вложений
  только в текст композера). Смена shell mode требует права `admin`; устройству
  только с `send` придёт понятное сообщение.
- **Слэш-команды** повторяют меню харнесса, поэтому есть только у адаптера
  Bionic. Compact, Archive и Fork выполняются сразу; Rename Session
  заполняется из `/rename <новое имя>`; Code Review и Create/Install Skill
  открывают карточку-мастер или чип-шаблон в Bionic на ПК, и приложение
  подсказывает завершить их там. Bionic запускает команду только при выборе
  пункта меню, поэтому шлюз набирает `/` + имя команды и кликает пункт;
  `/слово`, не являющееся встроенной командой, уходит как обычный текст.
- **Живые обновления:** поток SSE (`/api/events`) есть в шлюзе 1.9.0+. Старые
  шлюзы отвечают 404, и приложение молча переходит на опрос раз в 2.5 с;
  тот же запасной режим работает, пока поток переподключается. У адаптера
  Bionic шлюз следит за папкой проектов (`fs.watch` на
  `projects/<id>/.internal/ng-sessions*`) и склеивает события; на медленном
  сетевом диске слежение может запаздывать, пропущенное событие чинится
  снимком при переподключении или кнопкой Refresh.
- **Уведомления** — только Android и только по SSE-потоку (шлюз 1.9.0+).
  Кнопки подтверждений даёт адаптер Bionic; остальные адаптеры сообщают о
  работе/завершении по списку сессий. Уведомления приходят, пока приложение
  запущено или удерживается в фоне foreground-сервисом; свайп из недавних
  останавливает сервис и закрывает соединение до следующего открытия
  приложения. На Android 13+ нужно разрешение на уведомления — без него всё
  остальное работает, просто без оповещений.
- **Auto-compact** требует харнесс с возможностью `slashCommands` (Bionic) и
  устройство с правом `send`; иначе кнопка скрыта. Срабатывает только когда
  сессия свободна и контекст достиг порога, один раз на пересечение порога, а
  после ошибки ждёт 60 секунд.
- **Оверлей:** только с адаптером Bionic (CDP) и только пока удалённое
  устройство было активно за последние 60 секунд; через минуту простоя он сам
  исчезает. У каждого активного подключения своя ячейка с кнопками **■ Stop** и
  **Revoke access**. **■ Stop** мгновенно отключает это устройство — телефон
  теряет доступ сразу; запомненное устройство берётся на удержание: войти без
  пароля оно не может, пока ПК не ответит на `Revoke access?` — **✓** навсегда
  убирает устройство из запомненных, **✕** оставляет запомненным и снимает
  удержание; если вопрос остался без ответа 60 секунд, устройство тоже остаётся
  запомненным. Session-устройства (не запомненные) отзываются сразу и без
  вопроса. **Revoke access** в ячейке сразу отключает устройство и убирает его из
  запомненных без вопроса; пока открыт вопрос, ячейки остальных устройств
  остаются на месте. В свёрнутом квадрате с `!` справа снизу — число активных
  подключений. После Stop приложение не шлёт к ПК запросов и ждёт **Reconnect**
  (или включает настройка *Auto-reconnect after Stop on the PC*); холодный старт
  в этом случае показывает экран подключения с уведомлением вместо тихого входа.
  Квадрат Stop в композере приложения — другое: он прерывает ход агента.
- **Слушатели сети:** без `--host` шлюз держит отдельные сокеты на `127.0.0.1`,
  адресе Tailscale и адресе Wi-Fi/LAN — они переключаются в окне Connections
  (`http://127.0.0.1:8787/connections`, только на ПК). Вариант показывается как
  недоступный со списком условий, если у адаптера нет IPv4-адреса (Tailscale
  отключён / нет Wi-Fi), профиль сети Public, брандмауэр Windows блокирует порт
  (правила netsh читаются без прав администратора; при локализованном выводе
  netsh проверка правил может не сработать) или слушатель не запустился (порт
  занят). Используется только IPv4.
- **Адаптер OpenAI-совместимый:** обычный чат — чаты лежат в JSON-файле шлюза,
  а не на сервере; нет подтверждений, инструментов и проектов; `reasoning` не
  передаётся.
- **Адаптер CLI:** один процесс на задачу; память диалога зависит от команды.
  Нет подтверждений и списка моделей.
- **Адаптеры Claude / Codex:** один процесс CLI на задачу (пока ход идёт, задачи
  встают в очередь; Stop убивает дерево процессов). Диалог продолжается через
  id сессии CLI (`--resume` / `codex exec resume`). У Claude три алиаса модели
  `sonnet`, `opus`, `haiku`; Codex использует модель CLI по умолчанию, если не
  задан `--codex-model`. Нет проектов, карточек подтверждений и вложений; чаты
  лежат в `~/.pocketharness/adapters/<id>.json`. Оба CLI работают с правами
  пользователя ПК — `--claude-permission-mode acceptEdits` (по умолчанию)
  разрешает Claude править файлы в рабочей папке.
- **Поиск в локальной сети** требует UDP на том же номере порта, что и HTTP, и
  работает в одном broadcast-домене; роутеры и телефоны, режущие broadcast,
  могут скрыть ПК — введите адрес вручную. Одноразовые коды привязки
  одноразовые; страница `/pair` сама обновляет код по истечении срока.
- **Обновление внутри приложения** — только Android и только по релизу,
  который GitHub помечает как *Latest* и к которому приложен `.apk`; если APK
  в релизе нет, приложение предложит скачать его вручную. Pre-release не
  предлагаются.
- **Один раз через переустановку при переходе с 1.9.0 или старше, а также
  с 2.0.0:** Android не даёт поставить 2.1.0 поверх 1.9.0 или 2.0.0 — ошибка
  «конфликтует с другим пакетом», потому что эти релизы подписаны разными
  ключами (2.0.0 собран с временным CI-ключом). Удалите PocketHarness, затем
  установите APK 2.1.0 заново. Удаление стирает данные приложения, поэтому
  телефону снова понадобится доступ на ПК (пароль + подтверждение).
  Начиная с 2.1.0 все релизы подписаны одним ключом проекта, поэтому
  дальнейшие обновления внутри приложения ставятся поверх без переустановки.
- Один харнесс на процесс шлюза: чтобы сменить, перезапустите шлюз с другим
  `--harness` (телефон просто переподключится по тому же адресу), либо держите
  несколько шлюзов на разных портах и сохраните их как хосты в Quick connect.
- Админ-страница доступна только в браузере на ПК (loopback); с телефона —
  приложение.

## Структура

```
bridge/
  bridge.mjs              шлюз: HTTP API, доступ, админка, оверлей, хост адаптеров
  events.mjs              SSE-хаб: GET /api/events, POST /api/events/focus, heartbeat, фокус, уведомления об отзыве
  adapters/
    index.mjs             реестр адаптеров и контракт; --list-harnesses
    bionic.mjs            LM Studio Bionic (SQLite read-only + управление по CDP)
    claude.mjs            адаптер Claude Code CLI (stream-json, resume, алиасы моделей)
    codex.mjs             адаптер OpenAI Codex CLI (codex exec --json, resume)
    openai.mjs            OpenAI-совместимый /v1/chat/completions
    cli.mjs               универсальная консольная команда
    agentcli.mjs          общий раннер CLI-харнессов (процесс на задачу, JSONL-события, блоки, interrupt)
    store.mjs, errors.mjs общие помощники (JSON-хранилище чатов, ошибки)
  auth.mjs                пароль (scrypt), запросы доступа, устройства, ключи устройств из мастер-ключа, scopes, rate limit
  control.mjs, cdp.mjs    управление UI Bionic через CDP (композер, выбор модели, очередь, shell mode, меню команд «/»)
  uploads.mjs             хранилище пользователя: загрузки с телефона (~/.pocketharness/uploads, 7 дней, список/удаление через API)
  hostfiles.mjs           хранилище хоста: листинг папок и чтение файлов внутри разрешённых корней ПК (scope hostFiles)
  indicator.mjs           оверлей «Remote control» в окне Bionic (ячейка на устройство со Stop / Revoke access, сворачивание с бейджем числа активных, вопрос Revoke access?)
  kick.mjs                сценарий Stop / Revoke access: мгновенное отключение и временное удержание запомненных устройств
  net.mjs                 слушатели ПК: определение интерфейсов, проверка брандмауэра Windows (netsh/PowerShell), условия статуса, менеджер слушателей
  connections.html        окно Connections: переключатели Tailscale / Wi-Fi, живой IP:port, нумерованные условия (✓/✗)
  connections.cmd         запуск окна Connections как небольшого app-окна Edge
  tray.ps1                иконка в трее Windows: состояние, запросы доступа (Allow/Deny), переключатели Tailscale / Wi-Fi, меню, уведомления
  tray.cmd                запуск иконки в трее скрыто (powershell -File tray.ps1)
  pair.html               страница привязки http://127.0.0.1:8787/pair: QR-код, одноразовый код, адреса (только loopback)
  qr.mjs                  URI привязки, матрица и SVG QR-кода (вендоренный MIT qrcode-generator, vendor/)
  discovery.mjs           UDP-ответчик поиска в локальной сети (probe → hostname/адреса/харнесс)
  audit.mjs               JSONL-журнал аудита безопасности (~/.pocketharness/audit.jsonl, кольцо в памяти, форматирование)
  admin.html              локальная админ-страница http://127.0.0.1:8787/admin (устройства, запросы, журнал безопасности)
  start-bridge.cmd        запуск в Windows
  test/                   тесты node --test + mock OpenAI / CLI / Claude / Codex (net.test.mjs: слушатели, правила netsh, условия)
scripts/
  start-bionic-debug.cmd  запуск Bionic с --remote-debugging-port=9222
lib/
  main.dart               старт, тихий вход запомненного устройства, сохранённое подключение
  api.dart, models.dart   HTTP-клиент, модели, scopes, capabilities харнесса
  events.dart             SSE-клиент: события, фокус, переподключение с задержкой, состояние запасного опроса
  notification_center.dart  уведомления агента по SSE: working / approval / finished / disconnected, foreground-сервис, запуск auto-compact
  l10n.dart               движок локализации UI (английские ключи-исходники, плейсхолдеры {0}, System + выбор языка)
  l10n/*.dart             таблицы переводов: ru, uk, de, fr, es, it, pt, pl, tr, vi, id, ja, ko, zh (новый язык = файл + строка в L10n.tables)
  widgets/l10n_text.dart  drop-in Text, переводящий свою строку при сборке
  notifications.dart      мост к Android-уведомлениям (оповещения, кнопки действий, foreground-сервис)
  auto_compact.dart       настройки и хранилище auto-compact по сессиям (SharedPreferences)
  transcript.dart         элементы транскрипта: реплики/текст и сворачиваемые группы работы (счётчики, длительность)
  device_identity.dart    постоянный clientId + ключи устройств по хостам (вход без пароля)
  saved_hosts.dart        хосты Quick connect (SharedPreferences)
  qr_payload.dart         разбор QR привязки (pocketharness://pair?…, http(s)-ссылки, host:port)
  discovery.dart          поиск в локальной сети: UDP-запрос, разбор ответа, broadcast-адреса
  drafts.dart             черновики композера по сессиям (SharedPreferences)
  control_text.dart       подписи reasoning/моделей и тексты ошибок
  slash_commands.dart     разбор, фильтрация и план отправки слэш-команд «/»
  platform_native.dart    платформенный канал Android: диагностика распознавания речи (микрофон, AppOps, распознаватель), переходы в настройки
  updater.dart            проверка GitHub Releases, сравнение версий, загрузка/кэш APK, канал установщика
  widgets/attachments_sheet.dart  шторка Attach files: хранилище пользователя + браузер хранилища хоста
  widgets/auto_compact_sheet.dart  шторка Auto-compact: переключатель для сессии + порог контекста
  widgets/limits_sheet.dart       шторка в стиле Billing: план и недельные / 5-часовые лимиты
  theme.dart              палитра
  screens/                connect / qr_scan (камера, QR-сканер) / access_pending / home (сайдбар) / session (лента + композер)
  widgets/                блоки транскрипта, Markdown, composer, model sheet, диалоги обновления, шторки вложений и лимитов,
                          диалог проблемы голосового ввода (error_permission), brand_logo.dart (эмблема + широкий логотип)
test/                     Flutter-тесты (вход, QR/поиск хостов, черновики, UX сессии, сервис обновлений, фичи,
                          слэш-команды, хранилища, лимиты, авто-реконнект после Stop, уведомления,
                          auto-compact, фокус клавиатуры, брендинг)
docs/GUIDE.md, GUIDE.ru.md  краткий гайд «подключить любой харнесс за 3 шага» (EN / RU)
CHANGELOG.md, CONTRIBUTING.md, SECURITY.md, .github/  релиз-ноты, гайд контрибьютора, политика безопасности, CI + релизный workflow
assets/branding/          logo.png (эмблема), logo_wide.png (баннер для README), logo_wide_blend.png (широкий логотип для приложения),
                          logo.svg (монохромный векторный контур эмблемы)
android/, pubspec.yaml    Flutter-проект (адаптивная иконка: mipmap-anydpi-v26/ic_launcher.xml)
```

## Как написать адаптер

Адаптер — один файл в `bridge/adapters/`, зарегистрированный в
`bridge/adapters/index.mjs`. Фабрика возвращает объект:

```
id, name, description, capabilities[], offlineHint?, dataInfo?
healthExtra() -> объект                      доп. поля для /api/health
projects() -> { projects: [...] }
sessions(pid, { includeTransient }) -> { project, counts, sessions }
session(pid, sid) -> { project, session, headEntryId, totalEntries }
blocks(pid, sid, { head, before, limit }) -> страница блоков
file(pid, key) -> { path, size, mime }       capability "files"
controlStatus() -> статус
controlModels({ pid, sid }) -> модели        capability "models"
controlAction(action, body) -> результат
slashCommands({ pid, sid }) -> { commands: [...] }  capability "slashCommands"
billing() -> { plan, limits, ... }           capability "billing"
evaluate(expr) -> JSON                       capability "eval"
watch(onChange) -> { close() } | null        необязательно: вызывать onChange() при изменении сессий (SSE sessions.changed)
close()
```

Capabilities: `view, send, interrupt, approvals, models, reasoning, newChat,
open, files, eval, queue, attachments, shellMode, slashCommands, billing`. Шлюз отклоняет неподдерживаемые действия с
`not_supported`, приложение скрывает недоступные элементы. `openai.mjs` и
`cli.mjs` — короткие шаблоны; в `store.mjs` общее JSON-хранилище чатов и
постраничная нарезка.

## Разработка

```sh
# тесты шлюза (OpenAI-адаптер, CLI-адаптер, доступ, uploads/очередь/scopes)
node --test bridge/test/*.test.mjs

# Flutter
flutter pub get
flutter analyze
flutter test
flutter build apk --release   # → build/app/outputs/flutter-apk/app-release.apk

# локальный тест обновлений: направить приложение на другую ленту Releases JSON
flutter build apk --release --dart-define=PH_UPDATE_FEED=http://10.0.2.2:8899/latest.json
```

CI гоняет тесты шлюза и `flutter analyze` / `flutter test` на каждый push
(`.github/workflows/ci.yml`). Пуш тега `v*` запускает те же проверки и
публикует GitHub Release с собранным APK (`release.yml`); workflow можно
запустить и вручную из вкладки Actions.

**Подпись релизов.** Официальные APK подписываются релизным ключом
PocketHarness: `release.yml` восстанавливает его из секретов репозитория
`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`
и `ANDROID_KEY_PASSWORD` в `android/key.properties` (файл в .gitignore).
Локальная сборка использует свой `android/key.properties` с путём к keystore
либо откатывается на debug-ключ — это годится для тестов, но такой APK не
установится поверх официального релиза.

## Лицензия

[MIT](LICENSE) © Dar1ingg4
