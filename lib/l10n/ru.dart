// Russian (ru) UI strings.
// Keys are the English source texts; {0}, {1} are placeholders filled at runtime.
const Map<String, String> l10nRu = {
  // ---- shared / common ----
  'Cancel': 'Отмена',
  'Close': 'Закрыть',
  'Save': 'Сохранить',
  'Retry': 'Повторить',
  'Refresh': 'Обновить',
  'Back': 'Назад',
  'Menu': 'Меню',
  'Connect': 'Подключиться',
  'Reconnect': 'Переподключиться',
  'Update': 'Обновить',
  'Dismiss': 'Скрыть',
  'Submit': 'Отправить',
  'Send': 'Отправить',
  'Stop': 'Стоп',
  'Remove': 'Удалить',
  'Settings': 'Настройки',
  'Language': 'Язык',
  'System': 'Системный',
  'Test': 'Проверить',
  'Allow': 'Разрешить',
  'Later': 'Позже',
  'Disconnect': 'Отключиться',
  'Copied': 'Скопировано',
  'Update available': 'Доступно обновление',
  'Check for updates': 'Проверить обновления',
  'now': 'только что',
  'Jan': 'янв',
  'Feb': 'фев',
  'Mar': 'мар',
  'Apr': 'апр',
  'May': 'май',
  'Jun': 'июн',
  'Jul': 'июл',
  'Aug': 'авг',
  'Sep': 'сен',
  'Oct': 'окт',
  'Nov': 'ноя',
  'Dec': 'дек',

  // ---- connection / auth (api.dart) ----
  'Server did not respond': 'Сервер не ответил',
  'Cannot reach bridge ({0})': 'Не удаётся связаться со шлюзом ({0})',
  'TLS handshake failed': 'Ошибка TLS-рукопожатия',
  'HTTP error: {0}': 'Ошибка HTTP: {0}',
  'Access denied: remote control was stopped on the PC or the token is invalid':
      'Доступ запрещён: удалённое управление остановлено на ПК или токен недействителен',
  'Not enough permissions for this action': 'Недостаточно прав для этого действия',
  'Bridge error {0}': 'Ошибка шлюза {0}',
  'Unexpected response from bridge': 'Неожиданный ответ шлюза',
  'Could not reach the PC ({0})': 'Не удалось связаться с ПК ({0})',
  'No remote-control password is set on the PC yet. On the PC open http://127.0.0.1:8787/admin (or run: node bridge/bridge.mjs --set-password).':
      'На ПК ещё не задан пароль удалённого управления. Откройте на ПК http://127.0.0.1:8787/admin (или выполните: node bridge/bridge.mjs --set-password).',
  'Wrong password': 'Неверный пароль',
  'The pairing code is wrong or expired. Show a fresh QR code on the PC.':
      'Код привязки неверный или истёк. Покажите свежий QR-код на ПК.',
  'Too many wrong attempts. Try again in a few minutes.':
      'Слишком много неверных попыток. Повторите через несколько минут.',
  'Could not request access ({0})': 'Не удалось запросить доступ ({0})',
  'Could not revoke access on the PC': 'Не удалось отозвать доступ на ПК',
  'Upload timed out': 'Время загрузки истекло',
  'The file is too large (max 25 MB)': 'Файл слишком большой (макс. 25 МБ)',
  'This harness does not support attachments': 'Этот харнесс не поддерживает вложения',
  'This device is not allowed to upload files (the "User files" permission is off)':
      'Устройству запрещено загружать файлы (право «Файлы пользователя» отключено)',
  'Upload failed ({0})': 'Ошибка загрузки ({0})',

  // ---- connect screen ----
  'PC address': 'Адрес ПК',
  'IP or host:port — no http:// needed.': 'IP или хост:порт — без http://.',
  'Remote-control password': 'Пароль удалённого управления',
  'set on the PC': 'заданный на ПК',
  'Show password': 'Показать пароль',
  'Hide password': 'Скрыть пароль',
  'Device name': 'Имя устройства',
  'Shown on the PC in the approval request': 'Отображается на ПК в запросе доступа',
  'Request access': 'Запросить доступ',
  'How access works': 'Как работает доступ',
  '1. Enter the PC address and tap Connect — or tap Scan QR code and scan the pairing QR shown on the PC (http://127.0.0.1:8787/pair). The QR carries a one-time code that works instead of the password.\n2. If the PC remembers this device, you are in — no password needed.\n3. Otherwise enter the remote-control password (set on the PC: node bridge/bridge.mjs --set-password).\n4. On the PC open http://127.0.0.1:8787/admin, choose permissions and press Approve. With “Remember this device” ticked the phone connects without a password next time.\n5. Find hosts on Wi-Fi discovers PocketHarness PCs in your local network. For access outside home Wi-Fi install Tailscale on the PC and phone (free).':
      '1. Введите адрес ПК и нажмите «Подключиться» — или нажмите «Сканировать QR-код» и отсканируйте QR привязки на ПК (http://127.0.0.1:8787/pair). В QR зашит одноразовый код, который заменяет пароль.\n2. Если ПК помнит это устройство, вы сразу внутри — пароль не нужен.\n3. Иначе введите пароль удалённого управления (задаётся на ПК: node bridge/bridge.mjs --set-password).\n4. На ПК откройте http://127.0.0.1:8787/admin, выберите права и нажмите «Одобрить». С отмеченным «Запомнить это устройство» телефон в следующий раз подключится без пароля.\n5. «Найти хосты в Wi-Fi» находит ПК с PocketHarness в локальной сети. Для доступа вне домашнего Wi-Fi установите Tailscale на ПК и телефон (бесплатно).',
  'Scan QR code': 'Сканировать QR-код',
  'Searching…': 'Поиск…',
  'Find hosts on Wi-Fi': 'Найти хосты в Wi-Fi',
  'Forget the QR code': 'Забыть QR-код',
  'Found on this network ({0})': 'Найдено в этой сети ({0})',
  'Save to Quick connect': 'Сохранить в быстрое подключение',
  'Quick connect': 'Быстрое подключение',
  'Add host': 'Добавить хост',
  'No saved hosts yet. Type an address above and tap “Add host”.':
      'Сохранённых хостов пока нет. Введите адрес выше и нажмите «Добавить хост».',
  'Remove from quick connect': 'Убрать из быстрого подключения',
  'Saved hosts will appear here. Add the PC address you connect to most often for one-tap access.':
      'Здесь появятся сохранённые хосты. Добавьте адрес ПК, к которому подключаетесь чаще всего, для входа в одно касание.',
  'Enter the IP address or host name': 'Введите IP-адрес или имя хоста',
  'Port must be a number from 1 to 65535': 'Порт должен быть числом от 1 до 65535',
  'IP address or host': 'IP-адрес или хост',
  'Name (optional)': 'Название (необязательно)',
  'Home PC': 'Домашний ПК',
  'Port': 'Порт',
  'Enter the PC address (IP and port), e.g. 100.64.0.10:8787':
      'Введите адрес ПК (IP и порт), например 100.64.0.10:8787',
  'Enter a valid address, e.g. 100.64.0.10:8787':
      'Введите корректный адрес, например 100.64.0.10:8787',
  'Enter the remote-control password': 'Введите пароль удалённого управления',
  'No PocketHarness PCs found on this Wi-Fi. Check that the phone and the PC are on the same network and the gateway is running.':
      'В этой Wi-Fi сети ПК с PocketHarness не найдены. Проверьте, что телефон и ПК в одной сети и шлюз запущен.',
  'Saved “{0}” to Quick connect': '«{0}» сохранён в быстром подключении',
  '{0} saved hosts': 'Сохранённых хостов: {0}',
  '{0} saved host': 'Сохранённых хостов: {0}',
  'Your AI agent harness in your pocket': 'Ваш ИИ-агент всегда в кармане',
  'The PC does not remember this device yet. Enter the remote-control password set on the PC to send an access request.':
      'ПК пока не помнит это устройство. Введите пароль удалённого управления, заданный на ПК, чтобы отправить запрос доступа.',
  'Pairing code {0} from the QR will be used instead of the password':
      'Код привязки {0} из QR-кода заменит пароль',
  'Address from the QR code': 'Адрес из QR-кода',
  'Address from the QR code ({0})': 'Адрес из QR-кода ({0})',

  // ---- access pending ----
  'Access denied on the PC.': 'Доступ отклонён на ПК.',
  'The request expired after 5 minutes. Try again.': 'Запрос истёк через 5 минут. Попробуйте снова.',
  'The request is no longer valid (the bridge may have restarted). Try again.':
      'Запрос больше недействителен (возможно, шлюз перезапущен). Попробуйте снова.',
  'Waiting for approval on the PC': 'Ожидание подтверждения на ПК',
  'Device: {0} · bridge: {1}': 'Устройство: {0} · шлюз: {1}',
  'Approve this request on the PC': 'Подтвердите этот запрос на ПК',
  '1. Open http://127.0.0.1:8787/admin in a browser on the PC running the PocketHarness gateway.\n2. In “Access requests” choose permissions for this device: View, Control, Model (and Admin if needed).\n3. Tick “Remember this device” (stays approved until revoked) and press Approve.':
      '1. Откройте http://127.0.0.1:8787/admin в браузере на ПК, где запущен шлюз PocketHarness.\n2. В «Запросах доступа» выберите права для этого устройства: Просмотр, Управление, Модель (и Админ при необходимости).\n3. Отметьте «Запомнить это устройство» (останется одобренным до отзыва) и нажмите «Одобрить».',
  'Waiting… request expires in {0}': 'Ожидание… запрос истекает через {0}',
  'Connection lost, retrying: {0}': 'Соединение потеряно, повтор: {0}',
  'Request ID: {0}': 'ID запроса: {0}',

  // ---- QR scanner ----
  'This is not a PocketHarness pairing QR code': 'Это не QR-код привязки PocketHarness',
  'Scan pairing QR': 'Сканировать QR привязки',
  'Torch': 'Фонарик',
  'Switch camera': 'Сменить камеру',
  'Camera permission is needed to scan the QR code. Allow the camera in Android settings, or type the PC address manually.':
      'Для сканирования QR-кода нужно разрешение на камеру. Разрешите камеру в настройках Android или введите адрес ПК вручную.',
  'The camera is not available on this device. Type the PC address manually.':
      'Камера на этом устройстве недоступна. Введите адрес ПК вручную.',
  'Enter address manually': 'Ввести адрес вручную',
  'Point the camera at the QR code on the PC pairing page (http://127.0.0.1:8787/pair)':
      'Наведите камеру на QR-код на странице привязки ПК (http://127.0.0.1:8787/pair)',

  // ---- home / projects / sessions ----
  'Remote control was stopped on the PC. Tap Connect to sign in again.':
      'Удалённое управление остановлено на ПК. Нажмите «Подключиться», чтобы войти снова.',
  'Remote control was stopped on the PC. Tap Reconnect to sign in again.':
      'Удалённое управление остановлено на ПК. Нажмите «Переподключиться», чтобы войти снова.',
  'The PC still does not let this device in. If access was revoked on the PC, tap “Change connection” and request it again with the password.':
      'ПК всё ещё не пускает это устройство. Если доступ отозван на ПК, нажмите «Сменить подключение» и запросите его снова с паролем.',
  'The PC still does not let this device in. Wait for the PC to release it (✕ Keep) and tap Reconnect again. If access was revoked, go back and request it again with the password.':
      'ПК всё ещё не пускает это устройство. Дождитесь, пока на ПК его отпустят (✕ Keep), и снова нажмите «Переподключиться». Если доступ отозван, вернитесь и запросите его снова с паролем.',
  'Cannot reconnect: {0}': 'Не удалось переподключиться: {0}',
  'Could not create a new chat': 'Не удалось создать новый чат',
  'The new chat was created, but it is not in the list yet':
      'Новый чат создан, но ещё не появился в списке',
  'New chat': 'Новый чат',
  'New Chat': 'Новый чат',
  'Projects': 'Проекты',
  'No projects yet': 'Проектов пока нет',
  'Chats': 'Чаты',
  'No chats yet': 'Чатов пока нет',
  'Disconnected on the PC': 'Отключено на ПК',
  'Cannot reach the bridge': 'Не удаётся связаться со шлюзом',
  'Change connection': 'Сменить подключение',
  'Update available: v{0}': 'Доступно обновление: v{0}',
  'Update available: v{0} (you have {1})': 'Доступно обновление: v{0} (у вас {1})',
  'Hide sub-sessions': 'Скрыть подсессии',
  'Sub-sessions ({0})': 'Подсессии ({0})',
  'No Project': 'Без проекта',
  'PC admin': 'Администратор ПК',
  'Connection': 'Подключение',

  // ---- session screen ----
  'Could not load older messages: {0}': 'Не удалось загрузить старые сообщения: {0}',
  'This device is not allowed to send tasks': 'Устройству не разрешено отправлять задачи',
  '{0} is open in Bionic on the PC — finish the choices there':
      '{0} открыто в Bionic на ПК — завершите выбор там',
  '{0} is ready in the Bionic composer on the PC — finish and send it there':
      '{0} готово в поле ввода Bionic на ПК — завершите и отправьте там',
  'Renamed this chat to “{0}”': 'Чат переименован в «{0}»',
  'Rename requested': 'Запрос на переименование отправлен',
  '{0}: command sent to Bionic': '{0}: команда отправлена в Bionic',
  'Could not run the command': 'Не удалось выполнить команду',
  'Add a {0} after {1} — e.g. {2} Project notes':
      'Добавьте {0} после {1} — например, {2} Заметки проекта',
  'Pick a command from the list above': 'Выберите команду из списка выше',
  'Added to send queue': 'Добавлено в очередь отправки',
  'Could not send the message': 'Не удалось отправить сообщение',
  'This device is not allowed to manage the queue': 'Устройству не разрешено управлять очередью',
  'Sent, but a copy is still in the queue — remove it manually.':
      'Отправлено, но копия осталась в очереди — удалите её вручную.',
  'Could not update the queue': 'Не удалось обновить очередь',
  'Send now?': 'Отправить сейчас?',
  'This stops the current turn and sends this queued message right away. The rest of the queue stays queued.':
      'Текущий ход будет остановлен, а это сообщение из очереди отправится сразу. Остальная очередь сохранится.',
  'Stop and send': 'Остановить и отправить',
  'Edit queued message': 'Редактировать сообщение в очереди',
  'Message text': 'Текст сообщения',
  'This device is not allowed to send attachments': 'Устройству не разрешено отправлять вложения',
  'Up to {0} attachments per message': 'До {0} вложений на сообщение',
  'Speech recognition is not available on this device. Enable Google speech services or use the keyboard.':
      'Распознавание речи недоступно на этом устройстве. Включите сервисы Google для распознавания речи или используйте клавиатуру.',
  'Speech recognition is not available on this device':
      'Распознавание речи недоступно на этом устройстве',
  'Voice input error: {0}': 'Ошибка голосового ввода: {0}',
  'Auto-compact: on at {0} tokens': 'Auto-compact: вкл. при {0} токенах',
  'Auto-compact: off': 'Auto-compact: выкл.',
  'This device is not allowed to change shell command settings':
      'Устройству не разрешено менять настройки команд оболочки',
  'Shell mode: {0}': 'Режим оболочки: {0}',
  'Could not change the shell mode': 'Не удалось изменить режим оболочки',
  'Could not stop the session': 'Не удалось остановить сессию',
  'Could not submit the answer': 'Не удалось отправить ответ',
  'Your answer': 'Ваш ответ',
  'Tell the agent what to do instead…': 'Скажите агенту, что делать вместо этого…',
  'This device is not allowed to change the model': 'Устройству не разрешено менять модель',
  'Approval needed in another chat: {0}': 'Нужно подтверждение в другом чате: {0}',
  'Approval needed in another chat': 'Нужно подтверждение в другом чате',
  'Remote control offline — {0}': 'Удалённое управление недоступно — {0}',
  'Remote control is not available for this harness':
      'Удалённое управление недоступно для этого харнесса',
  'Send a follow-up message': 'Отправьте следующее сообщение',
  'Ask the agent to do something': 'Попросите агента что-то сделать',
  'Disconnected — remote control was stopped on the PC.':
      'Отключено — удалённое управление остановлено на ПК.',
  'View only — this device is not allowed to send tasks or answer approvals':
      'Только просмотр — устройству нельзя отправлять задачи и отвечать на подтверждения',
  'Reconnecting…': 'Переподключение…',
  'Reconnected': 'Переподключено',
  'This session has no messages yet': 'В этой сессии пока нет сообщений',
  'Loading…': 'Загрузка…',
  'Load older messages': 'Загрузить старые сообщения',
  '{0} new message': 'Новое сообщение: {0}',
  '{0} new messages': 'Новых сообщений: {0}',
  'Jump to latest': 'К последнему',
  'The agent is waiting for your approval': 'Агент ждёт вашего подтверждения',
  '{0} queued': 'В очереди: {0}',
  '{0} entries': 'Записей: {0}',
  'Live updates': 'Обновления в реальном времени',
  'Polling': 'Опрос',
  'Session': 'Сессия',

  // ---- native notifications ----
  'Disconnected from {0}': 'Отключено от {0}',
  'Remote control was stopped on the PC. Tap to open PocketHarness and reconnect.':
      'Удалённое управление остановлено на ПК. Нажмите, чтобы открыть PocketHarness и переподключиться.',
  'Agent error': 'Ошибка агента',
  'Agent stopped': 'Агент остановлен',
  'Connected to {0}': 'Подключено к {0}',
  ' · approval needed': ' · нужно подтверждение',
  ' · agent is working': ' · агент работает',
  'Approval not sent': 'Подтверждение не отправлено',
  'This approval needs a typed answer — open the chat.':
      'Это подтверждение требует текстового ответа — откройте чат.',
  'Open PocketHarness to answer the approval.': 'Откройте PocketHarness, чтобы ответить на запрос.',

  // ---- composer / queue ----
  'Approval request': 'Запрос подтверждения',
  'Answer on the PC — this device is not allowed to answer.':
      'Ответьте на ПК — этому устройству не разрешено отвечать.',
  'Open the harness on the PC to answer this request.':
      'Откройте харнесс на ПК, чтобы ответить на этот запрос.',
  'Attach files': 'Прикрепить файлы',
  'Stop dictation': 'Остановить диктовку',
  'Dictate a message': 'Надиктовать сообщение',
  'Add to send queue': 'Добавить в очередь отправки',
  'Uploading…': 'Загрузка…',
  'Model': 'Модель',
  'Queued · {0}': 'В очереди · {0}',
  'Sent after the current turn': 'Будет отправлено после текущего хода',
  '(attachments only)': '(только вложения)',
  '(empty)': '(пусто)',
  'Steering': 'Подруливание',
  'Scheduled': 'По расписанию',
  'Send now': 'Отправить сейчас',
  'Cancel steering': 'Отменить подруливание',
  'Steer after tools': 'Подрулить после инструментов',
  'Edit from the PC (message has attachments)': 'Редактирование с ПК (сообщение с вложениями)',
  'Remove from queue': 'Убрать из очереди',

  // ---- transcript / tool blocks ----
  'Worked': 'Работал',
  'Worked for {0}': 'Работал {0}',
  'Called {0} tool': 'Вызван {0} инструмент',
  'Called {0} tools': 'Вызвано инструментов: {0}',
  'read {0} file': 'прочитан {0} файл',
  'read {0} files': 'прочитано файлов: {0}',
  'edited {0} file': 'изменён {0} файл',
  'edited {0} files': 'изменено файлов: {0}',
  'Reasoned': 'Рассуждения',
  'Interrupted': 'Прервано',
  'failed': 'ошибка',
  'Image unavailable': 'Изображение недоступно',
  'Waiting for result…': 'Ожидание результата…',
  'Showing {0}k of {1}k characters': 'Показано {0}k из {1}k символов',
  '(no output)': '(нет вывода)',
  'Waiting for an answer on the PC': 'Ожидание ответа на ПК',
  'Sub-session': 'Подсессия',

  // ---- attachments ----
  'Could not load the user storage': 'Не удалось загрузить хранилище пользователя',
  'Could not list the folder on the PC': 'Не удалось получить список файлов папки на ПК',
  'Upload to user storage': 'Загрузить в хранилище пользователя',
  'Could not open the file picker': 'Не удалось открыть выбор файлов',
  '{0}: the file is empty': '{0}: файл пуст',
  '{0}: larger than 25 MB': '{0}: больше 25 МБ',
  '{0}: upload failed': '{0}: ошибка загрузки',
  'Could not delete the file from the user storage': 'Не удалось удалить файл из хранилища пользователя',
  '{0} of {1}': '{0} из {1}',
  'User storage': 'Хранилище пользователя',
  'Host storage': 'Хранилище хоста',
  'Upload from this phone': 'Загрузить с этого телефона',
  'Files stay on the PC for a week and can be attached to any task.':
      'Файлы хранятся на ПК неделю и могут прикрепляться к любой задаче.',
  'User storage is empty': 'Хранилище пользователя пусто',
  'Upload a file from this phone — it will be attached to your next message and kept here.':
      'Загрузите файл с этого телефона — он прикрепится к следующему сообщению и останется здесь.',
  'Delete from storage': 'Удалить из хранилища',
  'Up one folder': 'На уровень выше',
  'Home': 'Главная',
  'Folder': 'Папка',
  'This folder is empty': 'Эта папка пуста',
  'Pick another folder on the left or go up.': 'Выберите другую папку слева или поднимитесь выше.',
  'Showing the first 500 entries — open a subfolder to see the rest.':
      'Показаны первые 500 элементов — откройте подпапку, чтобы увидеть остальные.',
  'Attachments are off for this device': 'Вложения для этого устройства отключены',
  'File access is a separate permission on the PC:\n• User files — upload from this phone and attach those files\n• Host files — browse folders on the PC and attach files from there\n\nOn the PC open http://127.0.0.1:8787/admin, find this device and tick the permissions you need. They apply immediately.':
      'Доступ к файлам — отдельное право на ПК:\n• Файлы пользователя — загрузка с этого телефона и прикрепление этих файлов\n• Файлы хоста — просмотр папок на ПК и прикрепление файлов оттуда\n\nНа ПК откройте http://127.0.0.1:8787/admin, найдите это устройство и отметьте нужные права. Они применяются сразу.',

  // ---- auto-compact ----
  'Enter {0}–{1} tokens': 'Введите от {0} до {1} токенов',
  'Auto-compact': 'Auto-compact',
  'Send /compact automatically when the context grows too large':
      'Автоматически отправлять /compact, когда контекст становится слишком большим',
  'Auto-compact for this session': 'Auto-compact для этой сессии',
  'Runs /compact for this chat only, when the agent is idle.':
      'Выполняет /compact только для этого чата, когда агент простаивает.',
  'Context limit (tokens)': 'Лимит контекста (токены)',
  'When the context reaches this many tokens, PocketHarness sends /compact to this chat.':
      'Когда контекст достигнет этого числа токенов, PocketHarness отправит /compact в этот чат.',
  'When the context reaches this many tokens, PocketHarness sends /compact to this chat. Now: {0} tokens.':
      'Когда контекст достигнет этого числа токенов, PocketHarness отправит /compact в этот чат. Сейчас: {0} токенов.',

  // ---- limits / billing ----
  '{0}% remaining': 'осталось {0}%',
  'Could not load the usage limits': 'Не удалось загрузить лимиты использования',
  'The usage limits come from the PC gateway (view permission).':
      'Лимиты использования приходят со шлюза на ПК (право просмотра).',
  'No usage limits for this harness': 'У этого харнесса нет лимитов использования',
  'This harness does not report a plan or weekly limits.':
      'Этот харнесс не сообщает о тарифе и недельных лимитах.',
  'No billing data yet': 'Данных об оплате пока нет',
  'The harness has not cached the account usage. Open Billing once in the harness on the PC, then refresh.':
      'Харнесс ещё не закэшировал использование аккаунта. Откройте «Оплата» в харнессе на ПК, затем обновите.',
  'Billing': 'Оплата и лимиты',
  'Your plan': 'Ваш тариф',
  'Usage limit': 'Лимит использования',
  'Updated {0}': 'Обновлено {0}',
  'Billing account': 'Аккаунт оплаты',
  'Cloud inference requests are billed to your account.':
      'Запросы к облачному инференсу оплачиваются с вашего аккаунта.',
  '5-hour usage limit': 'Лимит за 5 часов',
  'Weekly usage limit': 'Недельный лимит',
  'Resets {0}': 'Сброс {0}',
  'Organization': 'Организация',
  'Personal': 'Личный',

  // ---- model sheet / shell modes / slash panel ----
  'Could not load the model list': 'Не удалось загрузить список моделей',
  'Could not load the model list: {0}': 'Не удалось загрузить список моделей: {0}',
  'Could not switch the model': 'Не удалось сменить модель',
  'Could not change reasoning': 'Не удалось изменить уровень рассуждений',
  'Refresh models': 'Обновить список моделей',
  'Filter models': 'Фильтр моделей',
  'REASONING': 'РАССУЖДЕНИЯ',
  'No model list available': 'Список моделей недоступен',
  'No models match': 'Нет подходящих моделей',
  'Max': 'Макс.',
  'High': 'Высокий',
  'Medium': 'Средний',
  'Low': 'Низкий',
  'Minimal': 'Минимальный',
  'Off': 'Выкл.',
  "Don't allow shell commands": 'Не разрешать команды оболочки',
  'Ask every time': 'Спрашивать каждый раз',
  'Get asked to review each command': 'Запрос на проверку каждой команды',
  'Auto Review': 'Автопроверка',
  'Agent reviews commands for you': 'Агент сам проверяет команды',
  'Allow all': 'Разрешить все',
  'Allow the agent to run any command': 'Разрешить агенту любые команды',
  'Command approval settings': 'Настройки подтверждения команд',
  'How the agent may run shell commands in this chat':
      'Как агент может выполнять команды оболочки в этом чате',
  'Loading commands…': 'Загрузка команд…',
  'Opens in the harness on the PC': 'Откроется в харнессе на ПК',
  'Type a {0} and tap Send — e.g. {1} Project notes':
      'Введите {0} и нажмите «Отправить» — например, {1} Заметки проекта',
  'Tap Send to rename this chat to “{0}”':
      'Нажмите «Отправить», чтобы переименовать чат в «{0}»',
  'Opens {0} in the harness on the PC — tap Send to open it there':
      'Откроет {0} в харнессе на ПК — нажмите «Отправить», чтобы открыть',
  'Tap Send to run this command in the harness (it is not sent to the model)':
      'Нажмите «Отправить», чтобы выполнить команду в харнессе (она не отправляется модели)',

  // ---- menu drawer / connection details ----
  'Disconnect from {0}?\n\nThis device is remembered on the PC, so you can reconnect without a password. “Revoke access” also removes this device on the PC: next time you will need the remote-control password and approval.':
      'Отключиться от {0}?\n\nЭто устройство запомнено на ПК, поэтому вы сможете переподключиться без пароля. «Отозвать доступ» также удалит устройство на ПК: в следующий раз понадобятся пароль удалённого управления и подтверждение.',
  'Revoke access': 'Отозвать доступ',
  'Could not revoke access on the PC: {0}': 'Не удалось отозвать доступ на ПК: {0}',
  'Paired device': 'Привязанное устройство',
  'View': 'Просмотр',
  'Control': 'Управление',
  'Admin': 'Админ',
  'User files': 'Файлы пользователя',
  'Host files': 'Файлы хоста',
  'No permissions': 'Нет прав',
  'Bridge': 'Шлюз',
  'PC': 'ПК',
  'Device': 'Устройство',
  'Access': 'Доступ',
  'Connection & access': 'Подключение и доступ',
  'Change host / add host': 'Сменить хост / добавить хост',
  'Auto-reconnect after Stop: on': 'Автопереподключение после Стоп: вкл.',
  'Auto-reconnect after Stop: off': 'Автопереподключение после Стоп: выкл.',
  'QUICK CONNECT': 'БЫСТРОЕ ПОДКЛЮЧЕНИЕ',
  'Saved hosts appear here for one-tap switching. Open the connect screen to add one.':
      'Здесь появятся сохранённые хосты для переключения в одно касание. Откройте экран подключения, чтобы добавить хост.',
  'Usage limits': 'Лимиты использования',
  'Plan and weekly limits': 'Тариф и недельные лимиты',
  'PocketHarness {0} is available': 'PocketHarness {0} доступна',
  'PocketHarness {0} is available · you have {1}': 'Доступна PocketHarness {0} · у вас {1}',

  // ---- settings ----
  'Notifications': 'Уведомления',
  'Background connection': 'Фоновое подключение',
  'Auto-reconnect after Stop on the PC': 'Автопереподключение после Стоп на ПК',
  'Off: after the PC stops remote control and keeps this device remembered (✕), PocketHarness stays disconnected until you tap Reconnect. On: it signs back in by itself when the PC lets it.':
      'Выкл.: после остановки удалённого управления на ПК с сохранением устройства (✕) PocketHarness остаётся отключённым, пока вы не нажмёте «Переподключиться». Вкл.: приложение само войдёт снова, когда ПК разрешит.',
  'Agent notifications': 'Уведомления агента',
  'Local alerts on this phone: the agent is working, needs approval, finished or failed.':
      'Локальные оповещения на телефоне: агент работает, нужно подтверждение, завершено или ошибка.',
  'Agent is working': 'Агент работает',
  'Shown while a turn runs in the background, with a Stop button.':
      'Показывается, пока ход выполняется в фоне, с кнопкой «Стоп».',
  'Approval needed': 'Нужно подтверждение',
  'The approval choices (Approve / Deny) become notification buttons.':
      'Варианты подтверждения (одобрить / отклонить) становятся кнопками уведомления.',
  'Agent finished': 'Агент завершил работу',
  'Finished, stopped or hit an error. Tap the alert to open the chat.':
      'Завершено, остановлено или ошибка. Нажмите на уведомление, чтобы открыть чат.',
  'Only when the app is in the background': 'Только когда приложение в фоне',
  'Off: alerts also arrive while you are looking at PocketHarness.':
      'Выкл.: оповещения приходят и когда приложение открыто на экране.',
  'Keep the connection alive in the background': 'Поддерживать подключение в фоне',
  'Android shows an ongoing "Connected to <PC>" notification (low importance) and keeps live updates and alerts coming while the app is not on screen. Off: the connection may pause when you leave the app.':
      'Android показывает постоянное уведомление «Подключено к <ПК>» (низкая важность) и поддерживает живые обновления и оповещения, пока приложение не на экране. Выкл.: при уходе из приложения подключение может приостанавливаться.',
  'System notifications are allowed': 'Системные уведомления разрешены',
  'Android blocks notifications for PocketHarness, so alerts cannot appear yet.':
      'Android блокирует уведомления PocketHarness, поэтому оповещения пока не появляются.',
  'Notifications work — alerts from your agent will appear here.':
      'Уведомления работают — оповещения от агента появятся здесь.',

  // ---- update dialog / updater ----
  'Checking for updates…': 'Проверка обновлений…',
  'You have the latest version ({0})': 'У вас последняя версия ({0})',
  'PocketHarness {0} is available. You have {1}.': 'Доступна PocketHarness {0}. У вас {1}.',
  'Download size: {0}': 'Размер загрузки: {0}',
  'This release has no APK attached. Open GitHub Releases to download it manually.':
      'К этому релизу не приложен APK. Откройте GitHub Releases, чтобы скачать его вручную.',
  "What's new": 'Что нового',
  'Allow app installs': 'Разрешите установку приложений',
  'Android needs your permission to install updates for PocketHarness. Open the settings, enable "Allow from this source", come back and tap Update again — the APK is already downloaded.':
      'Android нужно разрешение на установку обновлений PocketHarness. Откройте настройки, включите «Разрешить установку из этого источника», вернитесь и снова нажмите «Обновить» — APK уже скачан.',
  'Open settings': 'Открыть настройки',
  'Download failed. Check the connection and try again.':
      'Ошибка загрузки. Проверьте подключение и попробуйте снова.',
  '{0} downloaded': 'Загружено {0}',
  'Downloading {0}': 'Загрузка {0}',
  'Update check failed. Check the internet connection.':
      'Не удалось проверить обновления. Проверьте подключение к интернету.',
  'Update server did not respond. Check the internet connection.':
      'Сервер обновлений не ответил. Проверьте подключение к интернету.',
  'No internet connection to check for updates.':
      'Нет подключения к интернету для проверки обновлений.',
  'Update check failed: {0}': 'Не удалось проверить обновления: {0}',
  'GitHub rate limit reached. Try again in a few minutes.':
      'Достигнут лимит запросов GitHub. Повторите через несколько минут.',
  'Update check failed (HTTP {0}).': 'Не удалось проверить обновления (HTTP {0}).',
  'Unexpected response from the update server.': 'Неожиданный ответ сервера обновлений.',
  'This release has no APK attached.': 'К этому релизу не приложен APK.',
  'The release APK link is not valid.': 'Ссылка на APK релиза недействительна.',
  'Download server did not respond.': 'Сервер загрузки не ответил.',
  'No internet connection to download the update.':
      'Нет подключения к интернету для загрузки обновления.',
  'Download failed: {0}': 'Ошибка загрузки: {0}',
  'Download failed (HTTP {0}).': 'Ошибка загрузки (HTTP {0}).',
  'Download cancelled.': 'Загрузка отменена.',
  'Download interrupted. Check the connection and try again.':
      'Загрузка прервана. Проверьте подключение и попробуйте снова.',
  'The downloaded file is incomplete. Try again.':
      'Скачанный файл неполный. Попробуйте снова.',
  'Could not save the update file.': 'Не удалось сохранить файл обновления.',

  // ---- voice problems ----
  'Microphone is still not allowed. Enable it in the app settings.':
      'Микрофон всё ещё не разрешён. Включите его в настройках приложения.',
  'Microphone permission is off': 'Разрешение на микрофон выключено',
  'PocketHarness is not allowed to use the microphone right now. Allow Microphone for PocketHarness and tap the mic button again.':
      'PocketHarness сейчас не может использовать микрофон. Разрешите микрофон для PocketHarness и снова нажмите кнопку микрофона.',
  'Allow microphone': 'Разрешить микрофон',
  'App settings': 'Настройки приложения',
  'Microphone is blocked by the system': 'Микрофон заблокирован системой',
  'The permission is granted, but the system privacy switch (AppOps) still blocks the microphone for PocketHarness. Open the app settings and allow Microphone there; on Xiaomi/MIUI also check Privacy protection → Microphone access.':
      'Разрешение выдано, но системный переключатель приватности (AppOps) всё равно блокирует микрофон для PocketHarness. Откройте настройки приложения и разрешите микрофон там; на Xiaomi/MIUI также проверьте «Защита приватности» → «Доступ к микрофону».',
  'Voice input settings': 'Настройки голосового ввода',
  'Speech recognition is set up wrongly': 'Распознавание речи настроено неверно',
  "PocketHarness is selected as the phone's speech recognition service, but it is not one. Choose another recognizer — for example Google speech services — in Voice input settings.":
      'PocketHarness выбран как сервис распознавания речи телефона, но им не является. Выберите другой распознаватель — например, сервисы Google — в настройках голосового ввода.',
  'Speech service has no microphone permission': 'У сервиса распознавания нет доступа к микрофону',
  'PocketHarness has the microphone, but the phone\'s recognition service “{0}” is denied its own Microphone permission, so it refuses every request. Allow Microphone for it, or switch to another recognizer (for example Google speech services) in Voice input settings.':
      'У PocketHarness микрофон есть, но сервису распознавания «{0}» не выдано собственное разрешение на микрофон, поэтому он отклоняет все запросы. Разрешите микрофон для него или выберите другой распознаватель (например, сервисы Google) в настройках голосового ввода.',
  'PocketHarness has the microphone, but the phone\'s recognition service “{0}” ({1}) is denied its own Microphone permission, so it refuses every request. Allow Microphone for it, or switch to another recognizer (for example Google speech services) in Voice input settings.':
      'У PocketHarness микрофон есть, но сервису распознавания «{0}» ({1}) не выдано собственное разрешение на микрофон, поэтому он отклоняет все запросы. Разрешите микрофон для него или выберите другой распознаватель (например, сервисы Google) в настройках голосового ввода.',
  'Allow microphone for {0}': 'Разрешить микрофон для {0}',
  'No speech recognition service': 'Нет сервиса распознавания речи',
  'The phone has no speech recognition service selected. Install or enable Google speech services, then pick it in Voice input settings.':
      'На телефоне не выбран сервис распознавания речи. Установите или включите сервисы Google для распознавания речи и выберите их в настройках голосового ввода.',
  'Voice input was refused': 'Голосовой ввод отклонён',
  'The recognition service “{0}” refused the microphone (error_permission). Grant Microphone access to it, or switch to another recognizer — for example Google speech services — in Voice input settings.':
      'Сервис распознавания «{0}» отказал в доступе к микрофону (error_permission). Выдайте ему разрешение на микрофон или выберите другой распознаватель — например, сервисы Google — в настройках голосового ввода.',
  '{0} settings': 'Настройки {0}',

  // ---- control errors ----
  'Something went wrong': 'Что-то пошло не так',
  'This chat is not in the harness sidebar. Sub-sessions and hidden chats can only be controlled from the PC.':
      'Этого чата нет в боковой панели харнесса. Подсессиями и скрытыми чатами можно управлять только с ПК.',
  'The harness did not switch to this chat. Try again.': 'Харнесс не переключился на этот чат. Попробуйте снова.',
  'The harness switched chats while sending. Try again.': 'Харнесс переключил чат во время отправки. Попробуйте снова.',
  'Could not type into the harness composer. Try again.': 'Не удалось ввести текст в поле ввода харнесса. Попробуйте снова.',
  'The Send button is not available right now.': 'Кнопка «Отправить» сейчас недоступна.',
  'Could not open the model picker in the harness.': 'Не удалось открыть выбор модели в харнессе.',
  'Could not open the reasoning menu in the harness.': 'Не удалось открыть меню уровня рассуждений в харнессе.',
  'This model is not available in the harness.': 'Эта модель недоступна в харнессе.',
  'This reasoning level is not available for the selected model.': 'Этот уровень рассуждений недоступен для выбранной модели.',
  'This approval is no longer pending.': 'Этот запрос подтверждения уже неактуален.',
  'The approval choice was not found in the harness.': 'Вариант подтверждения не найден в харнессе.',
  'The session is not running.': 'Сессия не выполняется.',
  'Could not find the New Chat button in the harness.': 'Не удалось найти кнопку нового чата в харнессе.',
  'The harness did not open a new chat. Try again.': 'Харнесс не открыл новый чат. Попробуйте снова.',
  'Remote control is not available.': 'Удалённое управление недоступно.',
  'The harness composer is not ready. Try again.': 'Поле ввода харнесса не готово. Попробуйте снова.',
  'Session id is missing.': 'Не указан идентификатор сессии.',
  'This harness does not support this action.': 'Этот харнесс не поддерживает это действие.',
  'The harness on the PC is not reachable.': 'Харнесс на ПК недоступен.',
  'The session is still working. Wait for it to finish or stop it first.': 'Сессия ещё работает. Дождитесь завершения или сначала остановите её.',
  'The session started working again. Try Send now once more.': 'Сессия снова начала работу. Нажмите «Отправить сейчас» ещё раз.',
  'This queued message is no longer in the queue.': 'Этого сообщения больше нет в очереди.',
  'Queued message id is missing.': 'Не указан идентификатор сообщения в очереди.',
  'The message text is empty.': 'Текст сообщения пуст.',
  'Messages with attachments can only be removed from the queue; edit or send them from the PC.':
      'Сообщения с вложениями можно только удалить из очереди; редактируйте и отправляйте их с ПК.',
  'Could not find that queued message in the harness. Refresh and try again.':
      'Не удалось найти это сообщение в очереди харнесса. Обновите и попробуйте снова.',
  'The harness did not remove the queued message in time. Try again.':
      'Харнесс не удалил сообщение из очереди вовремя. Попробуйте снова.',
  'Unknown shell-command policy.': 'Неизвестная политика команд оболочки.',
  'The current turn did not stop in time. Try again.': 'Текущий ход не остановился вовремя. Попробуйте снова.',
  'This command is not supported by the harness.': 'Эта команда не поддерживается харнессом.',
  'The harness menu does not have this command right now.': 'В меню харнесса сейчас нет этой команды.',
  'Could not open the command menu in the harness. Try again.':
      'Не удалось открыть меню команд в харнессе. Попробуйте снова.',
  'The harness did not run the command. Try again.': 'Харнесс не выполнил команду. Попробуйте снова.',
  'This command does not take any text after it.': 'Эта команда не принимает текст после себя.',
  'Could not fill the rename dialog in the harness. Try again.':
      'Не удалось заполнить окно переименования в харнессе. Попробуйте снова.',
  'An attached file is no longer available. Attach it again.':
      'Прикреплённый файл больше недоступен. Прикрепите его снова.',
  'Too many attachments for one message (max 8).': 'Слишком много вложений для одного сообщения (макс. 8).',
  'Attachments are too large (max 30 MB per message).': 'Вложения слишком большие (макс. 30 МБ на сообщение).',
  'The file is too large (max 25 MB).': 'Файл слишком большой (макс. 25 МБ).',
  'The file is no longer on the PC. Pick it again from host storage.':
      'Файла больше нет на ПК. Выберите его снова из хранилища хоста.',
  'That path on the PC is a folder, not a file.': 'Этот путь на ПК — папка, а не файл.',
  'The file on the PC is larger than 25 MB.': 'Файл на ПК больше 25 МБ.',
  'The PC could not read that file.': 'ПК не смог прочитать этот файл.',
  'The PC denied access to that folder.': 'ПК запретил доступ к этой папке.',
  'That path is outside the folders shared from the PC.':
      'Этот путь находится за пределами папок, открытых с ПК.',
  'No host folders are shared on the PC.': 'На ПК не открыто ни одной папки хоста.',
  'Pick a file on the PC first.': 'Сначала выберите файл на ПК.',
  'Pick a model first.': 'Сначала выберите модель.',
  'The CLI harness command failed. Check the gateway log on the PC.':
      'Команда CLI-харнесса завершилась с ошибкой. Проверьте лог шлюза на ПК.',
  'The CLI harness command timed out.': 'Время выполнения команды CLI-харнесса истекло.',
  'No CLI command is configured on the PC gateway (--cli-command).':
      'В шлюзе на ПК не настроена CLI-команда (--cli-command).',
  'The OpenAI-compatible server rejected the request (check the API key on the PC).':
      'OpenAI-совместимый сервер отклонил запрос (проверьте API-ключ на ПК).',
  'Remote control is offline. The harness must be running with its control interface enabled (for Bionic: --remote-debugging-port=9222, see scripts/start-bionic-debug.cmd).':
      'Удалённое управление недоступно. Харнесс должен работать с включённым интерфейсом управления (для Bionic: --remote-debugging-port=9222, см. scripts/start-bionic-debug.cmd).',
};
