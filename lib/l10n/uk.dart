// Ukrainian (uk) UI strings.
// Keys are the English source texts; {0}, {1} are placeholders filled at runtime.
const Map<String, String> l10nUk = {
  // ---- shared / common ----
  'Cancel': 'Скасувати',
  'Close': 'Закрити',
  'Save': 'Зберегти',
  'Retry': 'Повторити',
  'Refresh': 'Оновити',
  'Back': 'Назад',
  'Menu': 'Меню',
  'Connect': 'Підключитися',
  'Reconnect': 'Перепідключитися',
  'Update': 'Оновити',
  'Dismiss': 'Приховати',
  'Submit': 'Надіслати',
  'Send': 'Надіслати',
  'Stop': 'Зупинити',
  'Remove': 'Видалити',
  'Settings': 'Налаштування',
  'Language': 'Мова',
  'System': 'Система',
  'Test': 'Перевірити',
  'Allow': 'Дозволити',
  'Later': 'Пізніше',
  'Disconnect': 'Від’єднатися',
  'Copied': 'Скопійовано',
  'Update available': 'Доступне оновлення',
  'Check for updates': 'Перевірити оновлення',
  'now': 'щойно',
  'Jan': 'січ',
  'Feb': 'лют',
  'Mar': 'бер',
  'Apr': 'кві',
  'May': 'тра',
  'Jun': 'чер',
  'Jul': 'лип',
  'Aug': 'сер',
  'Sep': 'вер',
  'Oct': 'жов',
  'Nov': 'лис',
  'Dec': 'гру',

  // ---- connection / auth ----
  'Server did not respond': 'Сервер не відповів',
  'Cannot reach bridge ({0})': 'Не вдалося підключитися до шлюзу ({0})',
  'TLS handshake failed': 'Помилка TLS-рукостискання',
  'HTTP error: {0}': 'Помилка HTTP: {0}',
  'Access denied: remote control was stopped on the PC or the token is invalid':
      'Доступ заборонено: віддалене керування зупинено на ПК або токен недійсний',
  'Not enough permissions for this action': 'Недостатньо дозволів для цієї дії',
  'Bridge error {0}': 'Помилка шлюзу {0}',
  'Unexpected response from bridge': 'Неочікувана відповідь від шлюзу',
  'Could not reach the PC ({0})': 'Не вдалося зв’язатися з ПК ({0})',
  'No remote-control password is set on the PC yet. On the PC open http://127.0.0.1:8787/admin (or run: node bridge/bridge.mjs --set-password).':
      'На ПК ще не встановлено пароль віддаленого керування. На ПК відкрийте http://127.0.0.1:8787/admin (або виконайте: node bridge/bridge.mjs --set-password).',
  'Wrong password': 'Неправильний пароль',
  'The pairing code is wrong or expired. Show a fresh QR code on the PC.':
      'Код сполучення неправильний або прострочений. Покажіть новий QR-код на ПК.',
  'Too many wrong attempts. Try again in a few minutes.':
      'Забагато неправильних спроб. Спробуйте ще раз за кілька хвилин.',
  'Could not request access ({0})': 'Не вдалося запросити доступ ({0})',
  'Could not revoke access on the PC': 'Не вдалося відкликати доступ на ПК',
  'Upload timed out': 'Час вивантаження вичерпано',
  'The file is too large (max 25 MB)': 'Файл завеликий (макс. 25 МБ)',
  'This harness does not support attachments': 'Цей harness не підтримує вкладення',
  'This device is not allowed to upload files (the "User files" permission is off)':
      'Цьому пристрою не дозволено вивантажувати файли (дозвіл «Файли користувача» вимкнено)',
  'Upload failed ({0})': 'Не вдалося вивантажити ({0})',

  // ---- connect screen ----
  'PC address': 'Адреса ПК',
  'IP or host:port — no http:// needed.': 'IP або host:порт — без http://.',
  'Remote-control password': 'Пароль віддаленого керування',
  'set on the PC': 'встановлено на ПК',
  'Show password': 'Показати пароль',
  'Hide password': 'Приховати пароль',
  'Device name': 'Назва пристрою',
  'Shown on the PC in the approval request': 'Показується на ПК у запиті доступу',
  'Request access': 'Запросити доступ',
  'How access works': 'Як працює доступ',
  '1. Enter the PC address and tap Connect — or tap Scan QR code and scan the pairing QR shown on the PC (http://127.0.0.1:8787/pair). The QR carries a one-time code that works instead of the password.\n2. If the PC remembers this device, you are in — no password needed.\n3. Otherwise enter the remote-control password (set on the PC: node bridge/bridge.mjs --set-password).\n4. On the PC open http://127.0.0.1:8787/admin, choose permissions and press Approve. With “Remember this device” ticked the phone connects without a password next time.\n5. Find hosts on Wi-Fi discovers PocketHarness PCs in your local network. For access outside home Wi-Fi install Tailscale on the PC and phone (free).':
      '1. Введіть адресу ПК і натисніть Підключитися — або натисніть Сканувати QR-код і відскануйте QR сполучення на ПК (http://127.0.0.1:8787/pair). QR містить одноразовий код, який діє замість пароля.\n2. Якщо ПК пам’ятає цей пристрій, ви входите одразу — без пароля.\n3. Інакше введіть пароль віддаленого керування (встановлений на ПК: node bridge/bridge.mjs --set-password).\n4. На ПК відкрийте http://127.0.0.1:8787/admin, виберіть дозволи й натисніть Схвалити. З відміченим «Запам’ятати цей пристрій» телефон наступного разу підключиться без пароля.\n5. Знайти хости у Wi-Fi знаходить ПК з PocketHarness у локальній мережі. Для доступу поза домашнім Wi-Fi встановіть Tailscale на ПК і телефон (безкоштовно).',
  'Scan QR code': 'Сканувати QR-код',
  'Searching…': 'Пошук…',
  'Find hosts on Wi-Fi': 'Знайти хости у Wi-Fi',
  'Forget the QR code': 'Забути QR-код',
  'Found on this network ({0})': 'Знайдено в цій мережі ({0})',
  'Save to Quick connect': 'Зберегти в Швидке підключення',
  'Quick connect': 'Швидке підключення',
  'Add host': 'Додати хост',
  'No saved hosts yet. Type an address above and tap “Add host”.':
      'Збережених хостів ще немає. Введіть адресу вище й натисніть «Додати хост».',
  'Remove from quick connect': 'Вилучити зі швидкого підключення',
  'Saved hosts will appear here. Add the PC address you connect to most often for one-tap access.':
      'Збережені хости з’являться тут. Додайте адресу ПК, до якого підключаєтеся найчастіше, для доступу в один дотик.',
  'Enter the IP address or host name': 'Введіть IP-адресу або ім’я хоста',
  'Port must be a number from 1 to 65535': 'Порт має бути числом від 1 до 65535',
  'IP address or host': 'IP-адреса або хост',
  'Name (optional)': 'Назва (необов’язково)',
  'Home PC': 'Домашній ПК',
  'Port': 'Порт',
  'Enter the PC address (IP and port), e.g. 100.64.0.10:8787':
      'Введіть адресу ПК (IP і порт), напр. 100.64.0.10:8787',
  'Enter a valid address, e.g. 100.64.0.10:8787': 'Введіть дійсну адресу, напр. 100.64.0.10:8787',
  'Enter the remote-control password': 'Введіть пароль віддаленого керування',
  'No PocketHarness PCs found on this Wi-Fi. Check that the phone and the PC are on the same network and the gateway is running.':
      'У цьому Wi-Fi не знайдено жодного ПК PocketHarness. Перевірте, що телефон і ПК в одній мережі й шлюз запущено.',
  'Saved “{0}” to Quick connect': '«{0}» збережено в Швидке підключення',
  '{0} saved hosts': 'Збережених хостів: {0}',
  '{0} saved host': 'Збережений хост: {0}',
  'Your AI agent harness in your pocket': 'Ваш harness ШІ-агента завжди в кишені',
  'The PC does not remember this device yet. Enter the remote-control password set on the PC to send an access request.':
      'ПК ще не пам’ятає цей пристрій. Введіть пароль віддаленого керування, встановлений на ПК, щоб надіслати запит доступу.',
  'Pairing code {0} from the QR will be used instead of the password':
      'Код сполучення {0} з QR буде використано замість пароля',
  'Address from the QR code': 'Адреса з QR-коду',
  'Address from the QR code ({0})': 'Адреса з QR-коду ({0})',

  // ---- access pending ----
  'Access denied on the PC.': 'Доступ заборонено на ПК.',
  'The request expired after 5 minutes. Try again.':
      'Запит прострочився через 5 хвилин. Спробуйте ще раз.',
  'The request is no longer valid (the bridge may have restarted). Try again.':
      'Запит більше не дійсний (можливо, шлюз перезапущено). Спробуйте ще раз.',
  'Waiting for approval on the PC': 'Очікування схвалення на ПК',
  'Device: {0} · bridge: {1}': 'Пристрій: {0} · шлюз: {1}',
  'Approve this request on the PC': 'Схваліть цей запит на ПК',
  '1. Open http://127.0.0.1:8787/admin in a browser on the PC running the PocketHarness gateway.\n2. In “Access requests” choose permissions for this device: View, Control, Model (and Admin if needed).\n3. Tick “Remember this device” (stays approved until revoked) and press Approve.':
      '1. Відкрийте http://127.0.0.1:8787/admin у браузері на ПК, де запущено шлюз PocketHarness.\n2. У «Запитах доступу» виберіть дозволи для цього пристрою: Перегляд, Керування, Модель (і Admin за потреби).\n3. Позначте «Запам’ятати цей пристрій» (залишається схваленим до відкликання) й натисніть Схвалити.',
  'Waiting… request expires in {0}': 'Очікування… запит спливає через {0}',
  'Connection lost, retrying: {0}': 'З’єднання втрачено, повтор: {0}',
  'Request ID: {0}': 'ID запиту: {0}',

  // ---- QR scanner ----
  'This is not a PocketHarness pairing QR code': 'Це не QR-код сполучення PocketHarness',
  'Scan pairing QR': 'Сканувати QR сполучення',
  'Torch': 'Ліхтарик',
  'Switch camera': 'Змінити камеру',
  'Camera permission is needed to scan the QR code. Allow the camera in Android settings, or type the PC address manually.':
      'Для сканування QR-коду потрібен дозвіл камери. Дозвольте камеру в налаштуваннях Android або введіть адресу ПК вручну.',
  'The camera is not available on this device. Type the PC address manually.':
      'Камера недоступна на цьому пристрої. Введіть адресу ПК вручну.',
  'Enter address manually': 'Ввести адресу вручну',
  'Point the camera at the QR code on the PC pairing page (http://127.0.0.1:8787/pair)':
      'Наведіть камеру на QR-код на сторінці сполучення ПК (http://127.0.0.1:8787/pair)',

  // ---- home / projects / sessions ----
  'Remote control was stopped on the PC. Tap Connect to sign in again.':
      'Віддалене керування зупинено на ПК. Натисніть Підключитися, щоб увійти знову.',
  'Remote control was stopped on the PC. Tap Reconnect to sign in again.':
      'Віддалене керування зупинено на ПК. Натисніть Перепідключитися, щоб увійти знову.',
  'The PC still does not let this device in. If access was revoked on the PC, tap “Change connection” and request it again with the password.':
      'ПК досі не впускає цей пристрій. Якщо доступ відкликано на ПК, натисніть «Змінити з’єднання» й запросіть його знову з паролем.',
  'The PC still does not let this device in. Wait for the PC to release it (✕ Keep) and tap Reconnect again. If access was revoked, go back and request it again with the password.':
      'ПК досі не впускає цей пристрій. Зачекайте, поки ПК звільнить його (✕ Залишити), і натисніть Перепідключитися ще раз. Якщо доступ відкликано, поверніться й запросіть його знову з паролем.',
  'Cannot reconnect: {0}': 'Не вдалося перепідключитися: {0}',
  'Could not create a new chat': 'Не вдалося створити новий чат',
  'The new chat was created, but it is not in the list yet':
      'Новий чат створено, але його ще немає в списку',
  'New chat': 'Новий чат',
  'New Chat': 'Новий чат',
  'Projects': 'Проєкти',
  'No projects yet': 'Проєктів ще немає',
  'Chats': 'Чати',
  'No chats yet': 'Чатів ще немає',
  'Disconnected on the PC': 'Від’єднано на ПК',
  'Cannot reach the bridge': 'Не вдалося зв’язатися зі шлюзом',
  'Change connection': 'Змінити з’єднання',
  'Update available: v{0}': 'Доступне оновлення: v{0}',
  'Update available: v{0} (you have {1})': 'Доступне оновлення: v{0} (у вас {1})',
  'Hide sub-sessions': 'Приховати підсесії',
  'Sub-sessions ({0})': 'Підсесії ({0})',
  'No Project': 'Без проєкту',
  'PC admin': 'Адмін ПК',
  'Connection': 'З’єднання',

  // ---- session screen ----
  'Could not load older messages: {0}': 'Не вдалося завантажити старіші повідомлення: {0}',
  'This device is not allowed to send tasks': 'Цьому пристрою не дозволено надсилати завдання',
  '{0} is open in Bionic on the PC — finish the choices there':
      '{0} відкрито в Bionic на ПК — завершіть вибір там',
  '{0} is ready in the Bionic composer on the PC — finish and send it there':
      '{0} готово в редакторі Bionic на ПК — завершіть і надішліть там',
  'Renamed this chat to “{0}”': 'Чат перейменовано на «{0}»',
  'Rename requested': 'Перейменування запитано',
  '{0}: command sent to Bionic': '{0}: команду надіслано в Bionic',
  'Could not run the command': 'Не вдалося виконати команду',
  'Add a {0} after {1} — e.g. {2} Project notes':
      'Додайте {0} після {1} — напр. {2} Нотатки проєкту',
  'Pick a command from the list above': 'Виберіть команду зі списку вище',
  'Added to send queue': 'Додано в чергу надсилання',
  'Could not send the message': 'Не вдалося надіслати повідомлення',
  'This device is not allowed to manage the queue': 'Цьому пристрою не дозволено керувати чергою',
  'Sent, but a copy is still in the queue — remove it manually.':
      'Надіслано, але копія ще в черзі — видаліть її вручну.',
  'Could not update the queue': 'Не вдалося оновити чергу',
  'Send now?': 'Надіслати зараз?',
  'This stops the current turn and sends this queued message right away. The rest of the queue stays queued.':
      'Це зупиняє поточний хід і негайно надсилає це повідомлення з черги. Решта черги залишається в черзі.',
  'Stop and send': 'Зупинити й надіслати',
  'Edit queued message': 'Редагувати повідомлення в черзі',
  'Message text': 'Текст повідомлення',
  'This device is not allowed to send attachments':
      'Цьому пристрою не дозволено надсилати вкладення',
  'Up to {0} attachments per message': 'До {0} вкладень на повідомлення',
  'Speech recognition is not available on this device. Enable Google speech services or use the keyboard.':
      'Розпізнавання мовлення недоступне на цьому пристрої. Увімкніть служби мовлення Google або скористайтеся клавіатурою.',
  'Speech recognition is not available on this device':
      'Розпізнавання мовлення недоступне на цьому пристрої',
  'Voice input error: {0}': 'Помилка голосового введення: {0}',
  'Auto-compact: on at {0} tokens': 'Авто-компакт: увімкнено на {0} токенів',
  'Auto-compact: off': 'Авто-компакт: вимкнено',
  'This device is not allowed to change shell command settings':
      'Цьому пристрою не дозволено змінювати налаштування shell-команд',
  'Shell mode: {0}': 'Режим shell: {0}',
  'Could not change the shell mode': 'Не вдалося змінити режим shell',
  'Could not stop the session': 'Не вдалося зупинити сесію',
  'Could not submit the answer': 'Не вдалося надіслати відповідь',
  'Your answer': 'Ваша відповідь',
  'Tell the agent what to do instead…': 'Скажіть агенту, що робити натомість…',
  'This device is not allowed to change the model': 'Цьому пристрою не дозволено змінювати модель',
  'Approval needed in another chat: {0}': 'Потрібне схвалення в іншому чаті: {0}',
  'Approval needed in another chat': 'Потрібне схвалення в іншому чаті',
  'Remote control offline — {0}': 'Віддалене керування офлайн — {0}',
  'Remote control is not available for this harness':
      'Віддалене керування недоступне для цього harness',
  'Send a follow-up message': 'Надіслати подальше повідомлення',
  'Ask the agent to do something': 'Попросіть агента щось зробити',
  'Disconnected — remote control was stopped on the PC.':
      'Від’єднано — віддалене керування зупинено на ПК.',
  'View only — this device is not allowed to send tasks or answer approvals':
      'Лише перегляд — цьому пристрою не дозволено надсилати завдання чи відповідати на схвалення',
  'Reconnecting…': 'Перепідключення…',
  'Reconnected': 'Перепідключено',
  'This session has no messages yet': 'У цій сесії ще немає повідомлень',
  'Loading…': 'Завантаження…',
  'Load older messages': 'Завантажити старіші повідомлення',
  '{0} new message': '{0} нове повідомлення',
  '{0} new messages': '{0} нових повідомлень',
  'Jump to latest': 'До найновішого',
  'The agent is waiting for your approval': 'Агент очікує вашого схвалення',
  '{0} queued': 'У черзі: {0}',
  '{0} entries': 'Записів: {0}',
  'Live updates': 'Оновлення наживо',
  'Polling': 'Опитування',
  'Session': 'Сесія',

  // ---- native notifications ----
  'Disconnected from {0}': 'Від’єднано від {0}',
  'Remote control was stopped on the PC. Tap to open PocketHarness and reconnect.':
      'Віддалене керування зупинено на ПК. Натисніть, щоб відкрити PocketHarness і перепідключитися.',
  'Agent error': 'Помилка агента',
  'Agent stopped': 'Агента зупинено',
  'Connected to {0}': 'Підключено до {0}',
  ' · approval needed': ' · потрібне схвалення',
  ' · agent is working': ' · агент працює',
  'Approval not sent': 'Схвалення не надіслано',
  'This approval needs a typed answer — open the chat.':
      'Це схвалення потребує введеної відповіді — відкрийте чат.',
  'Open PocketHarness to answer the approval.':
      'Відкрийте PocketHarness, щоб відповісти на схвалення.',

  // ---- composer / queue ----
  'Approval request': 'Запит на схвалення',
  'Answer on the PC — this device is not allowed to answer.':
      'Відповідайте на ПК — цьому пристрою не дозволено відповідати.',
  'Open the harness on the PC to answer this request.':
      'Відкрийте harness на ПК, щоб відповісти на цей запит.',
  'Attach files': 'Прикріпити файли',
  'Stop dictation': 'Зупинити диктування',
  'Dictate a message': 'Продиктувати повідомлення',
  'Add to send queue': 'Додати в чергу надсилання',
  'Uploading…': 'Вивантаження…',
  'Model': 'Модель',
  'Queued · {0}': 'У черзі · {0}',
  'Sent after the current turn': 'Надіслати після поточного ходу',
  '(attachments only)': '(лише вкладення)',
  '(empty)': '(порожньо)',
  'Steering': 'Керування',
  'Scheduled': 'Заплановано',
  'Send now': 'Надіслати зараз',
  'Cancel steering': 'Скасувати керування',
  'Steer after tools': 'Керувати після інструментів',
  'Edit from the PC (message has attachments)': 'Редагувати з ПК (повідомлення має вкладення)',
  'Remove from queue': 'Вилучити з черги',

  // ---- transcript / tool blocks ----
  'Worked': 'Працював',
  'Worked for {0}': 'Працював {0}',
  'Called {0} tool': 'Викликано {0} інструмент',
  'Called {0} tools': 'Викликано {0} інструментів',
  'read {0} file': 'прочитано {0} файл',
  'read {0} files': 'прочитано {0} файлів',
  'edited {0} file': 'змінено {0} файл',
  'edited {0} files': 'змінено {0} файлів',
  'Reasoned': 'Міркував',
  'Interrupted': 'Перервано',
  'failed': 'не вдалося',
  'Image unavailable': 'Зображення недоступне',
  'Waiting for result…': 'Очікування результату…',
  'Showing {0}k of {1}k characters': 'Показано {0}k з {1}k символів',
  '(no output)': '(немає виводу)',
  'Waiting for an answer on the PC': 'Очікування відповіді на ПК',
  'Sub-session': 'Підсесія',

  // ---- attachments ----
  'Could not load the user storage': 'Не вдалося завантажити сховище користувача',
  'Could not list the folder on the PC': 'Не вдалося отримати список теки на ПК',
  'Upload to user storage': 'Вивантажити в сховище користувача',
  'Could not open the file picker': 'Не вдалося відкрити вибір файлів',
  '{0}: the file is empty': '{0}: файл порожній',
  '{0}: larger than 25 MB': '{0}: більше 25 МБ',
  '{0}: upload failed': '{0}: не вдалося вивантажити',
  'Could not delete the file from the user storage':
      'Не вдалося видалити файл зі сховища користувача',
  '{0} of {1}': '{0} з {1}',
  'User storage': 'Сховище користувача',
  'Host storage': 'Сховище хоста',
  'Upload from this phone': 'Вивантажити з цього телефону',
  'Files stay on the PC for a week and can be attached to any task.':
      'Файли зберігаються на ПК тиждень і можуть бути прикріплені до будь-якого завдання.',
  'User storage is empty': 'Сховище користувача порожнє',
  'Upload a file from this phone — it will be attached to your next message and kept here.':
      'Вивантажте файл з цього телефону — він буде прикріплений до наступного повідомлення й збережений тут.',
  'Delete from storage': 'Видалити зі сховища',
  'Up one folder': 'На теку вище',
  'Home': 'Домівка',
  'Folder': 'Тека',
  'This folder is empty': 'Ця тека порожня',
  'Pick another folder on the left or go up.': 'Виберіть іншу теку ліворуч або підніміться вище.',
  'Showing the first 500 entries — open a subfolder to see the rest.':
      'Показано перші 500 елементів — відкрийте підтеку, щоб побачити решту.',
  'Attachments are off for this device': 'Вкладення вимкнено для цього пристрою',
  'File access is a separate permission on the PC:\n• User files — upload from this phone and attach those files\n• Host files — browse folders on the PC and attach files from there\n\nOn the PC open http://127.0.0.1:8787/admin, find this device and tick the permissions you need. They apply immediately.':
      'Доступ до файлів — окремий дозвіл на ПК:\n• Файли користувача — вивантажувати з цього телефону й прикріплювати ці файли\n• Файли хоста — переглядати теки на ПК і прикріплювати звідти файли\n\nНа ПК відкрийте http://127.0.0.1:8787/admin, знайдіть цей пристрій і позначте потрібні дозволи. Вони діють одразу.',

  // ---- auto-compact ----
  'Enter {0}–{1} tokens': 'Введіть {0}–{1} токенів',
  'Auto-compact': 'Авто-компакт',
  'Send /compact automatically when the context grows too large':
      'Автоматично надсилати /compact, коли контекст стає завеликим',
  'Auto-compact for this session': 'Авто-компакт для цієї сесії',
  'Runs /compact for this chat only, when the agent is idle.':
      'Виконує /compact лише для цього чату, коли агент неактивний.',
  'Context limit (tokens)': 'Ліміт контексту (токени)',
  'When the context reaches this many tokens, PocketHarness sends /compact to this chat.':
      'Коли контекст досягає цієї кількості токенів, PocketHarness надсилає /compact у цей чат.',
  'When the context reaches this many tokens, PocketHarness sends /compact to this chat. Now: {0} tokens.':
      'Коли контекст досягає цієї кількості токенів, PocketHarness надсилає /compact у цей чат. Зараз: {0} токенів.',

  // ---- limits / billing ----
  '{0}% remaining': 'Залишилося {0}%',
  'Could not load the usage limits': 'Не вдалося завантажити ліміти використання',
  'The usage limits come from the PC gateway (view permission).':
      'Ліміти використання надходять від шлюзу ПК (дозвіл Перегляд).',
  'No usage limits for this harness': 'Немає лімітів використання для цього harness',
  'This harness does not report a plan or weekly limits.':
      'Цей harness не повідомляє план або тижневі ліміти.',
  'No billing data yet': 'Даних про оплату ще немає',
  'The harness has not cached the account usage. Open Billing once in the harness on the PC, then refresh.':
      'Harness ще не закешував використання акаунта. Відкрийте Оплату один раз у harness на ПК, потім оновіть.',
  'Billing': 'Оплата',
  'Your plan': 'Ваш план',
  'Usage limit': 'Ліміт використання',
  'Updated {0}': 'Оновлено {0}',
  'Billing account': 'Акаунт оплати',
  'Cloud inference requests are billed to your account.':
      'Запити хмарного виводу оплачуються з вашого акаунта.',
  '5-hour usage limit': 'Ліміт 5 годин',
  'Weekly usage limit': 'Тижневий ліміт',
  'Resets {0}': 'Скидання {0}',
  'Organization': 'Організація',
  'Personal': 'Особистий',

  // ---- model sheet / shell modes / slash panel ----
  'Could not load the model list': 'Не вдалося завантажити список моделей',
  'Could not load the model list: {0}': 'Не вдалося завантажити список моделей: {0}',
  'Could not switch the model': 'Не вдалося змінити модель',
  'Could not change reasoning': 'Не вдалося змінити рівень міркування',
  'Refresh models': 'Оновити моделі',
  'Filter models': 'Фільтр моделей',
  'REASONING': 'МІРКУВАННЯ',
  'No model list available': 'Список моделей недоступний',
  'No models match': 'Немає відповідних моделей',
  'Max': 'Макс',
  'High': 'Високий',
  'Medium': 'Середній',
  'Low': 'Низький',
  'Minimal': 'Мінімальний',
  'Off': 'Вимкнено',
  'Don\'t allow shell commands': 'Не дозволяти shell-команди',
  'Ask every time': 'Питати щоразу',
  'Get asked to review each command': 'Питати про перевірку кожної команди',
  'Auto Review': 'Авто-перевірка',
  'Agent reviews commands for you': 'Агент перевіряє команди за вас',
  'Allow all': 'Дозволити все',
  'Allow the agent to run any command': 'Дозволити агенту виконувати будь-яку команду',
  'Command approval settings': 'Налаштування схвалення команд',
  'How the agent may run shell commands in this chat':
      'Як агент може виконувати shell-команди в цьому чаті',
  'Loading commands…': 'Завантаження команд…',
  'Opens in the harness on the PC': 'Відкривається в harness на ПК',
  'Type a {0} and tap Send — e.g. {1} Project notes':
      'Введіть {0} і натисніть Надіслати — напр. {1} Нотатки проєкту',
  'Tap Send to rename this chat to “{0}”':
      'Натисніть Надіслати, щоб перейменувати цей чат на «{0}»',
  'Opens {0} in the harness on the PC — tap Send to open it there':
      'Відкриває {0} в harness на ПК — натисніть Надіслати, щоб відкрити там',
  'Tap Send to run this command in the harness (it is not sent to the model)':
      'Натисніть Надіслати, щоб виконати цю команду в harness (вона не надсилається моделі)',

  // ---- menu drawer / connection details ----
  'Disconnect from {0}?\n\nThis device is remembered on the PC, so you can reconnect without a password. “Revoke access” also removes this device on the PC: next time you will need the remote-control password and approval.':
      'Від’єднатися від {0}?\n\nЦей пристрій запам’ятано на ПК, тож ви можете перепідключитися без пароля. «Відкликати доступ» також прибирає цей пристрій на ПК: наступного разу знадобляться пароль віддаленого керування й схвалення.',
  'Revoke access': 'Відкликати доступ',
  'Could not revoke access on the PC: {0}': 'Не вдалося відкликати доступ на ПК: {0}',
  'Paired device': 'Сполучений пристрій',
  'View': 'Перегляд',
  'Control': 'Керування',
  'Admin': 'Адмін',
  'User files': 'Файли користувача',
  'Host files': 'Файли хоста',
  'No permissions': 'Немає дозволів',
  'Bridge': 'Шлюз',
  'PC': 'ПК',
  'Device': 'Пристрій',
  'Access': 'Доступ',
  'Connection & access': 'З’єднання й доступ',
  'Change host / add host': 'Змінити хост / додати хост',
  'Auto-reconnect after Stop: on': 'Автоперепідключення після Stop: увімкнено',
  'Auto-reconnect after Stop: off': 'Автоперепідключення після Stop: вимкнено',
  'QUICK CONNECT': 'ШВИДКЕ ПІДКЛЮЧЕННЯ',
  'Saved hosts appear here for one-tap switching. Open the connect screen to add one.':
      'Збережені хости з’являються тут для перемикання в один дотик. Відкрийте екран підключення, щоб додати хост.',
  'Usage limits': 'Ліміти використання',
  'Plan and weekly limits': 'План і тижневі ліміти',
  'PocketHarness {0} is available': 'PocketHarness {0} доступна',
  'PocketHarness {0} is available · you have {1}': 'PocketHarness {0} доступна · у вас {1}',

  // ---- settings ----
  'Notifications': 'Сповіщення',
  'Background connection': 'Фонове з’єднання',
  'Auto-reconnect after Stop on the PC': 'Автоперепідключення після Stop на ПК',
  'Off: after the PC stops remote control and keeps this device remembered (✕), PocketHarness stays disconnected until you tap Reconnect. On: it signs back in by itself when the PC lets it.':
      'Вимкнено: після того як ПК зупинив віддалене керування й залишив цей пристрій запам’ятаним (✕), PocketHarness залишається від’єднаним, доки ви не натиснете Перепідключитися. Увімкнено: він сам входить знову, коли ПК дозволяє.',
  'Agent notifications': 'Сповіщення агента',
  'Local alerts on this phone: the agent is working, needs approval, finished or failed.':
      'Локальні сповіщення на цьому телефоні: агент працює, потребує схвалення, завершив або зазнав помилки.',
  'Agent is working': 'Агент працює',
  'Shown while a turn runs in the background, with a Stop button.':
      'Показується, коли хід виконується у фоні, з кнопкою Зупинити.',
  'Approval needed': 'Потрібне схвалення',
  'The approval choices (Approve / Deny) become notification buttons.':
      'Варіанти схвалення (Схвалити / Відхилити) стають кнопками сповіщення.',
  'Agent finished': 'Агент завершив',
  'Finished, stopped or hit an error. Tap the alert to open the chat.':
      'Завершив, зупинився або помилка. Натисніть сповіщення, щоб відкрити чат.',
  'Only when the app is in the background': 'Лише коли застосунок у фоні',
  'Off: alerts also arrive while you are looking at PocketHarness.':
      'Вимкнено: сповіщення надходять і тоді, коли ви дивитеся на PocketHarness.',
  'Keep the connection alive in the background': 'Тримати з’єднання активним у фоні',
  'Android shows an ongoing "Connected to <PC>" notification (low importance) and keeps live updates and alerts coming while the app is not on screen. Off: the connection may pause when you leave the app.':
      'Android показує постійне сповіщення «Підключено до <ПК>» (низька важливість) і підтримує оновлення наживо та сповіщення, коли застосунок не на екрані. Вимкнено: з’єднання може призупинитися, коли ви виходите із застосунку.',
  'System notifications are allowed': 'Системні сповіщення дозволено',
  'Android blocks notifications for PocketHarness, so alerts cannot appear yet.':
      'Android блокує сповіщення для PocketHarness, тому сповіщення ще не можуть з’являтися.',
  'Notifications work — alerts from your agent will appear here.':
      'Сповіщення працюють — сповіщення від вашого агента з’являтимуться тут.',

  // ---- update dialog / updater ----
  'Checking for updates…': 'Перевірка оновлень…',
  'You have the latest version ({0})': 'У вас остання версія ({0})',
  'PocketHarness {0} is available. You have {1}.': 'PocketHarness {0} доступна. У вас {1}.',
  'Download size: {0}': 'Розмір завантаження: {0}',
  'This release has no APK attached. Open GitHub Releases to download it manually.':
      'До цього випуску не додано APK. Відкрийте GitHub Releases, щоб завантажити вручну.',
  'What\'s new': 'Що нового',
  'Allow app installs': 'Дозволити встановлення застосунків',
  'Android needs your permission to install updates for PocketHarness. Open the settings, enable "Allow from this source", come back and tap Update again — the APK is already downloaded.':
      'Android потребує вашого дозволу для встановлення оновлень PocketHarness. Відкрийте налаштування, увімкніть «Дозволити з цього джерела», поверніться й натисніть Оновити ще раз — APK уже завантажено.',
  'Open settings': 'Відкрити налаштування',
  'Download failed. Check the connection and try again.':
      'Не вдалося завантажити. Перевірте з’єднання й спробуйте ще раз.',
  '{0} downloaded': '{0} завантажено',
  'Downloading {0}': 'Завантаження {0}',
  'Update check failed. Check the internet connection.':
      'Не вдалося перевірити оновлення. Перевірте з’єднання з інтернетом.',
  'Update server did not respond. Check the internet connection.':
      'Сервер оновлень не відповів. Перевірте з’єднання з інтернетом.',
  'No internet connection to check for updates.':
      'Немає з’єднання з інтернетом для перевірки оновлень.',
  'Update check failed: {0}': 'Не вдалося перевірити оновлення: {0}',
  'GitHub rate limit reached. Try again in a few minutes.':
      'Досягнуто ліміт запитів GitHub. Спробуйте ще раз за кілька хвилин.',
  'Update check failed (HTTP {0}).': 'Не вдалося перевірити оновлення (HTTP {0}).',
  'Unexpected response from the update server.': 'Неочікувана відповідь від сервера оновлень.',
  'This release has no APK attached.': 'До цього випуску не додано APK.',
  'The release APK link is not valid.': 'Посилання на APK випуску недійсне.',
  'Download server did not respond.': 'Сервер завантажень не відповів.',
  'No internet connection to download the update.':
      'Немає з’єднання з інтернетом для завантаження оновлення.',
  'Download failed: {0}': 'Не вдалося завантажити: {0}',
  'Download failed (HTTP {0}).': 'Не вдалося завантажити (HTTP {0}).',
  'Download cancelled.': 'Завантаження скасовано.',
  'Download interrupted. Check the connection and try again.':
      'Завантаження перервано. Перевірте з’єднання й спробуйте ще раз.',
  'The downloaded file is incomplete. Try again.': 'Завантажений файл неповний. Спробуйте ще раз.',
  'Could not save the update file.': 'Не вдалося зберегти файл оновлення.',

  // ---- voice problems ----
  'Microphone is still not allowed. Enable it in the app settings.':
      'Мікрофон досі не дозволено. Увімкніть його в налаштуваннях застосунку.',
  'Microphone permission is off': 'Дозвіл мікрофона вимкнено',
  'PocketHarness is not allowed to use the microphone right now. Allow Microphone for PocketHarness and tap the mic button again.':
      'PocketHarness зараз не може використовувати мікрофон. Дозвольте мікрофон для PocketHarness і натисніть кнопку мікрофона ще раз.',
  'Allow microphone': 'Дозволити мікрофон',
  'App settings': 'Налаштування застосунку',
  'Microphone is blocked by the system': 'Мікрофон заблоковано системою',
  'The permission is granted, but the system privacy switch (AppOps) still blocks the microphone for PocketHarness. Open the app settings and allow Microphone there; on Xiaomi/MIUI also check Privacy protection → Microphone access.':
      'Дозвіл надано, але системний перемикач приватності (AppOps) усе ще блокує мікрофон для PocketHarness. Відкрийте налаштування застосунку й дозвольте мікрофон там; на Xiaomi/MIUI також перевірте Захист приватності → Доступ до мікрофона.',
  'Voice input settings': 'Налаштування голосового введення',
  'Speech recognition is set up wrongly': 'Розпізнавання мовлення налаштовано неправильно',
  'PocketHarness is selected as the phone\'s speech recognition service, but it is not one. Choose another recognizer — for example Google speech services — in Voice input settings.':
      'PocketHarness вибрано як службу розпізнавання мовлення телефону, але він нею не є. Виберіть інший розпізнавач — наприклад, служби мовлення Google — у налаштуваннях голосового введення.',
  'Speech service has no microphone permission': 'Служба розпізнавання не має дозволу мікрофона',
  'PocketHarness has the microphone, but the phone\'s recognition service “{0}” is denied its own Microphone permission, so it refuses every request. Allow Microphone for it, or switch to another recognizer (for example Google speech services) in Voice input settings.':
      'PocketHarness має мікрофон, але служба розпізнавання телефону «{0}» не має власного дозволу Мікрофон, тому відхиляє кожен запит. Дозвольте мікрофон для неї або перейдіть на інший розпізнавач (наприклад, служби мовлення Google) у налаштуваннях голосового введення.',
  'PocketHarness has the microphone, but the phone\'s recognition service “{0}” ({1}) is denied its own Microphone permission, so it refuses every request. Allow Microphone for it, or switch to another recognizer (for example Google speech services) in Voice input settings.':
      'PocketHarness має мікрофон, але служба розпізнавання телефону «{0}» ({1}) не має власного дозволу Мікрофон, тому відхиляє кожен запит. Дозвольте мікрофон для неї або перейдіть на інший розпізнавач (наприклад, служби мовлення Google) у налаштуваннях голосового введення.',
  'Allow microphone for {0}': 'Дозволити мікрофон для {0}',
  'No speech recognition service': 'Немає служби розпізнавання мовлення',
  'The phone has no speech recognition service selected. Install or enable Google speech services, then pick it in Voice input settings.':
      'На телефоні не вибрано службу розпізнавання мовлення. Встановіть або увімкніть служби мовлення Google, потім виберіть їх у налаштуваннях голосового введення.',
  'Voice input was refused': 'Голосове введення відхилено',
  'The recognition service “{0}” refused the microphone (error_permission). Grant Microphone access to it, or switch to another recognizer — for example Google speech services — in Voice input settings.':
      'Служба розпізнавання «{0}» відхилила мікрофон (error_permission). Надайте їй доступ до мікрофона або перейдіть на інший розпізнавач — наприклад, служби мовлення Google — у налаштуваннях голосового введення.',
  '{0} settings': 'Налаштування {0}',

  // ---- control errors ----
  'Something went wrong': 'Щось пішло не так',
  'This chat is not in the harness sidebar. Sub-sessions and hidden chats can only be controlled from the PC.':
      'Цього чату немає в бічній панелі harness. Підсесіями й прихованими чатами можна керувати лише з ПК.',
  'The harness did not switch to this chat. Try again.':
      'Harness не перейшов на цей чат. Спробуйте ще раз.',
  'The harness switched chats while sending. Try again.':
      'Harness перемкнув чати під час надсилання. Спробуйте ще раз.',
  'Could not type into the harness composer. Try again.':
      'Не вдалося ввести текст у редактор harness. Спробуйте ще раз.',
  'The Send button is not available right now.': 'Кнопка Надіслати зараз недоступна.',
  'Could not open the model picker in the harness.': 'Не вдалося відкрити вибір моделей у harness.',
  'Could not open the reasoning menu in the harness.':
      'Не вдалося відкрити меню міркування в harness.',
  'This model is not available in the harness.': 'Ця модель недоступна в harness.',
  'This reasoning level is not available for the selected model.':
      'Цей рівень міркування недоступний для вибраної моделі.',
  'This approval is no longer pending.': 'Це схвалення більше не очікує.',
  'The approval choice was not found in the harness.': 'Варіант схвалення не знайдено в harness.',
  'The session is not running.': 'Сесія не запущена.',
  'Could not find the New Chat button in the harness.': 'Не знайдено кнопку Новий чат у harness.',
  'The harness did not open a new chat. Try again.':
      'Harness не відкрив новий чат. Спробуйте ще раз.',
  'Remote control is not available.': 'Віддалене керування недоступне.',
  'The harness composer is not ready. Try again.': 'Редактор harness не готовий. Спробуйте ще раз.',
  'Session id is missing.': 'Відсутній ID сесії.',
  'This harness does not support this action.': 'Цей harness не підтримує цю дію.',
  'The harness on the PC is not reachable.': 'Harness на ПК недосяжний.',
  'The session is still working. Wait for it to finish or stop it first.':
      'Сесія ще працює. Зачекайте завершення або зупиніть її спочатку.',
  'The session started working again. Try Send now once more.':
      'Сесія знову почала працювати. Натисніть Надіслати зараз ще раз.',
  'This queued message is no longer in the queue.':
      'Цього повідомлення з черги більше немає в черзі.',
  'Queued message id is missing.': 'Відсутній ID повідомлення з черги.',
  'The message text is empty.': 'Текст повідомлення порожній.',
  'Messages with attachments can only be removed from the queue; edit or send them from the PC.':
      'Повідомлення з вкладеннями можна лише вилучити з черги; редагуйте або надсилайте їх з ПК.',
  'Could not find that queued message in the harness. Refresh and try again.':
      'Не вдалося знайти це повідомлення в черзі harness. Оновіть і спробуйте ще раз.',
  'The harness did not remove the queued message in time. Try again.':
      'Harness не прибрав повідомлення з черги вчасно. Спробуйте ще раз.',
  'Unknown shell-command policy.': 'Невідома політика shell-команд.',
  'The current turn did not stop in time. Try again.':
      'Поточний хід не зупинився вчасно. Спробуйте ще раз.',
  'This command is not supported by the harness.': 'Ця команда не підтримується harness.',
  'The harness menu does not have this command right now.':
      'У меню harness зараз немає цієї команди.',
  'Could not open the command menu in the harness. Try again.':
      'Не вдалося відкрити меню команд у harness. Спробуйте ще раз.',
  'The harness did not run the command. Try again.':
      'Harness не виконав команду. Спробуйте ще раз.',
  'This command does not take any text after it.': 'Ця команда не приймає тексту після себе.',
  'Could not fill the rename dialog in the harness. Try again.':
      'Не вдалося заповнити діалог перейменування в harness. Спробуйте ще раз.',
  'An attached file is no longer available. Attach it again.':
      'Прикріплений файл більше недоступний. Прикріпіть його знову.',
  'Too many attachments for one message (max 8).':
      'Забагато вкладень для одного повідомлення (макс. 8).',
  'Attachments are too large (max 30 MB per message).':
      'Вкладення завеликі (макс. 30 МБ на повідомлення).',
  'The file is too large (max 25 MB).': 'Файл завеликий (макс. 25 МБ).',
  'The file is no longer on the PC. Pick it again from host storage.':
      'Файлу більше немає на ПК. Виберіть його знову у сховищі хоста.',
  'That path on the PC is a folder, not a file.': 'Цей шлях на ПК — тека, а не файл.',
  'The file on the PC is larger than 25 MB.': 'Файл на ПК більший за 25 МБ.',
  'The PC could not read that file.': 'ПК не зміг прочитати цей файл.',
  'The PC denied access to that folder.': 'ПК відмовив у доступі до цієї теки.',
  'That path is outside the folders shared from the PC.': 'Цей шлях поза теками, спільними з ПК.',
  'No host folders are shared on the PC.': 'На ПК не відкрито жодної теки хоста.',
  'Pick a file on the PC first.': 'Спершу виберіть файл на ПК.',
  'Pick a model first.': 'Спершу виберіть модель.',
  'The CLI harness command failed. Check the gateway log on the PC.':
      'Команда CLI harness не вдалася. Перевірте журнал шлюзу на ПК.',
  'The CLI harness command timed out.': 'Час команди CLI harness вичерпано.',
  'No CLI command is configured on the PC gateway (--cli-command).':
      'На шлюзі ПК не налаштовано жодної CLI-команди (--cli-command).',
  'The OpenAI-compatible server rejected the request (check the API key on the PC).':
      'Сервер, сумісний з OpenAI, відхилив запит (перевірте API-ключ на ПК).',
  'Remote control is offline. The harness must be running with its control interface enabled (for Bionic: --remote-debugging-port=9222, see scripts/start-bionic-debug.cmd).':
      'Віддалене керування офлайн. Harness має працювати з увімкненим інтерфейсом керування (для Bionic: --remote-debugging-port=9222, див. scripts/start-bionic-debug.cmd).',
  // ---- 2.2.0 ----
  'Adapter': 'Adapter',
  'Add': 'Add',
  'Address': 'Address',
  'Appearance': 'Appearance',
  'Blue': 'Blue',
  'Capabilities': 'Capabilities',
  'Chat': 'Chat',
  'Checked': 'Checked',
  'Clear': 'Clear',
  'Copy': 'Copy',
  'Green': 'Green',
  'Harness': 'Harness',
  'Hint': 'Hint',
  'Hostname': 'Hostname',
  'Latency': 'Latency',
  'Network': 'Network',
  'Offline': 'Offline',
  'Online': 'Online',
  'Orange': 'Orange',
  'Pin': 'Pin',
  'Pink': 'Pink',
  'Reset': 'Reset',
  'Scopes': 'Scopes',
  'Search': 'Search',
  'Security': 'Security',
  'Undo': 'Undo',
  'Unpin': 'Unpin',
  'Violet': 'Violet',
  'connected': 'connected',
  'connecting…': 'connecting…',
  'reconnecting…': 'reconnecting…',
  'not started': 'not started',
  'stopped by the PC': 'stopped by the PC',
  'not supported by this gateway': 'not supported by this gateway',
  'yes': 'yes',
  'no': 'no',
  'unknown': 'unknown',
  'none': 'none',
  'No chats match “{0}”': 'No chats match “{0}”',
  'No messages in this chat match “{0}”': 'No messages in this chat match “{0}”',
  'Scheduled · {0}': 'Scheduled · {0}',
  'Scheduled for {0}': 'Scheduled for {0}',
  'Could not paste the image: {0}': 'Could not paste the image: {0}',
  'Gateway is not answering: {0}': 'Gateway is not answering: {0}',
  '··· {0} unchanged lines': '··· {0} unchanged lines',
  '{0} result': '{0} result',
  '{0} results': '{0} results',
  'Online · {0}': 'Online · {0}',
  'Offline · {0}': 'Offline · {0}',
  'Checking… · {0}': 'Checking… · {0}',
  'Tomorrow {0}': 'Tomorrow {0}',
  'Confirm your screen lock to open the app': 'Confirm your screen lock to open the app',
  'PocketHarness is locked': 'PocketHarness is locked',
  'Unlock PocketHarness': 'Unlock PocketHarness',
  'Unlock with your fingerprint, face or screen PIN.': 'Unlock with your fingerprint, face or screen PIN.',
  'Waiting for screen lock…': 'Waiting for screen lock…',
  'Messages with attachments cannot be moved on the phone — reorder them on the PC.': 'Messages with attachments cannot be moved on the phone — reorder them on the PC.',
  'The queue can only be reordered while the agent is still working on a turn.': 'The queue can only be reordered while the agent is still working on a turn.',
  'Always allow': 'Always allow',
  'Reply…': 'Reply…',
  'Speech recognition service': 'Speech recognition service',
  'Connection diagnostics': 'Connection diagnostics',
  'Diagnostics copied': 'Diagnostics copied',
  'Gateway version': 'Gateway version',
  'Host ID': 'Host ID',
  'If the phone switches between Wi-Fi and mobile data, the app reconnects by itself and keeps using the address of this PC it was remembered on.': 'If the phone switches between Wi-Fi and mobile data, the app reconnects by itself and keeps using the address of this PC it was remembered on.',
  'Live events (SSE)': 'Live events (SSE)',
  'Master token': 'Master token',
  'Password set': 'Password set',
  'PocketHarness diagnostics': 'PocketHarness diagnostics',
  'This device': 'This device',
  'Chat title': 'Chat title',
  'Connect to the PC first to send shared content': 'Connect to the PC first to send shared content',
  'Hidden on this phone; the chat stays on the PC': 'Hidden on this phone; the chat stays on the PC',
  'No chats loaded yet': 'No chats loaded yet',
  'Pin to top': 'Pin to top',
  'Remove from list': 'Remove from list',
  'Rename · Remove': 'Rename · Remove',
  'Rename chat': 'Rename chat',
  'Select a chat to open it here': 'Select a chat to open it here',
  'Send to…': 'Send to…',
  'This device is not allowed to attach files': 'This device is not allowed to attach files',
  'Search all chats': 'Search all chats',
  'This PC gateway is too old for full-text search. Update PocketHarness on the PC.': 'This PC gateway is too old for full-text search. Update PocketHarness on the PC.',
  'Type at least 2 characters to search messages, titles and tool output in every chat.': 'Type at least 2 characters to search messages, titles and tool output in every chat.',
  'Chat muted — only approvals and finished alerts': 'Chat muted — only approvals and finished alerts',
  'Chat unmuted': 'Chat unmuted',
  'Close search': 'Close search',
  'Could not cancel the scheduled send': 'Could not cancel the scheduled send',
  'Could not reorder the queue': 'Could not reorder the queue',
  'Could not schedule the message': 'Could not schedule the message',
  'Image pasted': 'Image pasted',
  'In 1 hour': 'In 1 hour',
  'In 15 minutes': 'In 15 minutes',
  'In 3 hours': 'In 3 hours',
  'Mute chat': 'Mute chat',
  'No image in the clipboard': 'No image in the clipboard',
  'Pick a time in the future': 'Pick a time in the future',
  'Pick date and time…': 'Pick date and time…',
  'Scheduled send cancelled': 'Scheduled send cancelled',
  'Search in this chat': 'Search in this chat',
  'Send later': 'Send later',
  'This device is not allowed to manage scheduled messages': 'This device is not allowed to manage scheduled messages',
  'Tomorrow at 9:00': 'Tomorrow at 9:00',
  'Type a message first, then pick when to send it': 'Type a message first, then pick when to send it',
  'Unmute chat': 'Unmute chat',
  'Paste image from clipboard': 'Paste image from clipboard',
  'Changed file': 'Changed file',
  'More changes are shown on the PC': 'More changes are shown on the PC',
  'Latency, SSE, harness capabilities': 'Latency, SSE, harness capabilities',
  'Cancel scheduled send': 'Cancel scheduled send',
  'Move down': 'Move down',
  'Move up': 'Move up',
  'Sent by the PC at the set time': 'Sent by the PC at the set time',
  'Accent colour': 'Accent colour',
  'Add a phrase…': 'Add a phrase…',
  'AMOLED black': 'AMOLED black',
  'App lock': 'App lock',
  'Ask for your fingerprint, face or screen PIN when PocketHarness opens or returns from the background. Uses the phone screen lock — no separate password to remember.': 'Ask for your fingerprint, face or screen PIN when PocketHarness opens or returns from the background. Uses the phone screen lock — no separate password to remember.',
  'Buttons, links, selection and indicators.': 'Buttons, links, selection and indicators.',
  'Every time': 'Every time',
  'Hide notification text on the lock screen': 'Hide notification text on the lock screen',
  'How long the app may stay unlocked in the background.': 'How long the app may stay unlocked in the background.',
  'Lock again': 'Lock again',
  'No quick phrases yet': 'No quick phrases yet',
  'Notification cards show no chat titles or approval details while the phone is locked.': 'Notification cards show no chat titles or approval details while the phone is locked.',
  'Phrase text': 'Phrase text',
  'Quick phrase': 'Quick phrase',
  'Quick phrases': 'Quick phrases',
  'Shown as chips above the message field — tap one to insert it into the message.': 'Shown as chips above the message field — tap one to insert it into the message.',
  'Text size': 'Text size',
  'True-black background for OLED screens (saves battery in the dark).': 'True-black background for OLED screens (saves battery in the dark).',
  'Pick a colour': 'Pick a colour',
  'Preview': 'Preview',
  'Apply': 'Apply',
  'Custom colour': 'Custom colour',
  'More actions': 'More actions',
  'Updates': 'Updates',
  'Check for updates at startup': 'Check for updates at startup',
  'Ask GitHub Releases when the app opens and highlight new versions in the menu. Turn off to check only with the manual button.': 'Ask GitHub Releases when the app opens and highlight new versions in the menu. Turn off to check only with the manual button.',
  'View image': 'View image',
};
