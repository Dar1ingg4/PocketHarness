# Подключение PocketHarness к любому харнессу за 3 шага

Нужно: **Node.js 22+** на ПК, **APK PocketHarness** на Android-телефоне и
телефон в той же Wi-Fi сети, что и ПК (или оба в
[Tailscale](https://tailscale.com) — бесплатно для личного использования).

## 1. ПК — запустить шлюз для своего харнесса

```sh
node bridge/bridge.mjs --harness <id>
```

| Харнесс | `<id>` | Дополнительно |
| --- | --- | --- |
| Автодетект | `auto` | Сам находит, что установлено на ПК (CLI или Bionic, иначе локальный OpenAI-сервер); что выбрано — видно в логе шлюза: `[auto] harness: <id>` |
| LM Studio Bionic | `bionic` | Запустите Bionic с `--remote-debugging-port=9222` (или `scripts\start-bionic-debug.cmd`) для управления; без этого приложение работает только на просмотр. |
| OpenAI-совместимый API (LM Studio Server, Ollama, vLLM…) | `openai` | `--openai-base http://127.0.0.1:1234/v1` (`--openai-key`, если нужен) |
| Claude Code CLI | `claude` | Установленный и залогиненный `claude`; опционально `--claude-cwd`, `--claude-model`, `--claude-permission-mode` |
| OpenAI Codex CLI | `codex` | Установленный и залогиненный `codex`; опционально `--codex-cwd`, `--codex-model`, `--codex-models` |
| DeepSeek Harness CLI | `deepseek` | Установленный и настроенный `dsh`; опционально `--dsh-cwd`, `--dsh-permission-mode`, `--dsh-approval-policy` |
| Google Antigravity CLI | `antigravity` | Установленный и залогиненный `agy`; опционально `--agy-cwd`, `--agy-model`, `--agy-effort` |
| Gemini CLI | `gemini` | Установленный и залогиненный `gemini`; опционально `--gemini-cwd`, `--gemini-model`, `--gemini-approval-mode` |
| Qwen Code CLI | `qwen` | Установленный и залогиненный `qwen`; опционально `--qwen-cwd`, `--qwen-model`, `--qwen-approval-mode` |
| OpenCode CLI | `opencode` | Установленный и настроенный `opencode`; опционально `--opencode-cwd`, `--opencode-model`, `--opencode-thinking` |
| Любой консольный агент | `cli` | `--cli-command "my-agent --flag"`, опционально `--cli-cwd` |

Список адаптеров: `node bridge/bridge.mjs --list-harnesses`. Адаптеры кроме
`bionic` хранят чаты в `~/.pocketharness/adapters/<id>.json` — в приложении
откройте *Chats* и нажмите **New Chat**.

## 2. ПК — пароль и код привязки

```sh
node bridge/bridge.mjs --set-password        # спросит пароль, хранит только scrypt-хеш
```

Запустите шлюз как обычно и откройте на ПК:

- `http://127.0.0.1:8787/pair` — **QR-код привязки** с одноразовым кодом
  (живёт 5 минут, срабатывает один раз; кнопка *New code* создаёт новый);
- `http://127.0.0.1:8787/connections` — переключатели Tailscale / Wi-Fi и
  живой адрес `IP:port`, чтобы ввести его вручную.

Обе страницы открываются только на ПК.

## 3. Телефон — подключиться

1. Откройте PocketHarness и нажмите **Scan QR code** — адрес и одноразовый
   код подставятся сами (или **Find hosts on Wi-Fi** — поиск ПК в локальной
   сети, или введите `IP:port` вручную).
2. Нажмите **Connect**. ПК проверит, помнит ли он это устройство: если да —
   вход без пароля. Если нет — приложение покажет поле пароля (или отправит
   код из QR вместо пароля) и создаст запрос доступа.
3. На ПК откройте `http://127.0.0.1:8787/admin`, отметьте права, оставьте
   галочку **Remember this device** и нажмите **Approve**. Телефон подключится
   сразу; в следующий раз приложение откроется на экране подключения с уже
   подставленным ПК — просто нажмите **Connect** (пароль не нужен).

Всё бесплатно и локально: без облака, аккаунтов и телеметрии. Вне домашнего
Wi-Fi поставьте Tailscale на оба устройства и используйте адрес
`100.x.y.z:8787` со страницы `/connections` или из вывода шлюза.

## Если не подключается

- **Телефон не видит ПК** — та же Wi-Fi сеть? Профиль сети Windows *Private*?
  Брандмауэр разрешает TCP 8787 (на странице Connections есть чек-лист и
  кнопка *Allow…*)? Шлюз запущен?
- **Снова `password_required` после Approve** — устройство не было запомнено
  или доступ отозван; подтвердите заново с галочкой *Remember this device*.
- **QR пишет, что код неверный/истёк** — код одноразовый и живёт 5 минут;
  нажмите *New code* на `/pair` и отсканируйте заново.
- **Remote control offline** — харнесс не поддерживает управление или
  недоступен (Bionic запущен без `--remote-debugging-port=9222`; любой CLI —
  не установлен или не залогинен, проверьте `--claude-command` /
  `--codex-command` / `--dsh-command` / `--agy-command` / `--gemini-command` /
  `--qwen-command` / `--opencode-command`).
- **`--harness auto` выбрал не то** — посмотрите строку `[auto] harness: ...`
  в логе шлюза; нужный адаптер можно закрепить явным `--harness <id>` или
  флагом команды (например `--dsh-command`).
- **Смена харнесса** — один харнесс на процесс шлюза: перезапустите шлюз с
  другим `--harness` или запустите второй шлюз на другом порту
  (`--port 8788`) и сохраните его как второй хост в приложении.
- **Ничего не находится по Wi-Fi** — некоторые роутеры режут broadcast;
  введите адрес со страницы `/connections` вручную. Поиск можно отключить:
  `--no-discovery` или `"discovery": false` в `~/.pocketharness/config.json`.
- **Безопасность** — запомненное устройство входит по своему ключу,
  производному от мастер-ключа ПК (сам мастер-ключ для входа не принимается).
  Сменить его: `node bridge/bridge.mjs --rotate-master-key` (все устройства
  придётся подтвердить заново). Журнал входов и отзывов:
  `node bridge/bridge.mjs --list-audit`.

Подробнее: [README.ru](../README.ru.md) · [Безопасность](../SECURITY.md) ·
[Как написать адаптер](../README.ru.md#как-написать-адаптер)
