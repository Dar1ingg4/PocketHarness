// Polish (pl) UI strings.
// Keys are the English source texts; {0}, {1} are placeholders filled at runtime.
const Map<String, String> l10nPl = {
  // ---- shared / common ----
  'Cancel': 'Anuluj',
  'Close': 'Zamknij',
  'Save': 'Zapisz',
  'Retry': 'Ponów',
  'Refresh': 'Odśwież',
  'Back': 'Wstecz',
  'Menu': 'Menu',
  'Connect': 'Połącz',
  'Reconnect': 'Połącz ponownie',
  'Update': 'Zaktualizuj',
  'Dismiss': 'Ukryj',
  'Submit': 'Wyślij',
  'Send': 'Wyślij',
  'Stop': 'Stop',
  'Remove': 'Usuń',
  'Settings': 'Ustawienia',
  'Language': 'Język',
  'System': 'Systemowy',
  'Test': 'Testuj',
  'Allow': 'Zezwól',
  'Later': 'Później',
  'Disconnect': 'Rozłącz',
  'Copied': 'Skopiowano',
  'Update available': 'Dostępna aktualizacja',
  'Check for updates': 'Sprawdź aktualizacje',
  'now': 'teraz',
  'Jan': 'sty',
  'Feb': 'lut',
  'Mar': 'mar',
  'Apr': 'kwi',
  'May': 'maj',
  'Jun': 'cze',
  'Jul': 'lip',
  'Aug': 'sie',
  'Sep': 'wrz',
  'Oct': 'paź',
  'Nov': 'lis',
  'Dec': 'gru',

  // ---- connection / auth ----
  'Server did not respond': 'Serwer nie odpowiedział',
  'Cannot reach bridge ({0})': 'Nie można połączyć się z bramą ({0})',
  'TLS handshake failed': 'Nie udało się uzgodnić TLS',
  'HTTP error: {0}': 'Błąd HTTP: {0}',
  'Access denied: remote control was stopped on the PC or the token is invalid':
      'Brak dostępu: zdalne sterowanie zostało zatrzymane na PC lub token jest nieprawidłowy',
  'Not enough permissions for this action': 'Brak wystarczających uprawnień do tej akcji',
  'Bridge error {0}': 'Błąd bramy {0}',
  'Unexpected response from bridge': 'Nieoczekiwana odpowiedź bramy',
  'Could not reach the PC ({0})': 'Nie udało się połączyć z PC ({0})',
  'No remote-control password is set on the PC yet. On the PC open http://127.0.0.1:8787/admin (or run: node bridge/bridge.mjs --set-password).':
      'Na PC nie ustawiono jeszcze hasła zdalnego sterowania. Otwórz na PC http://127.0.0.1:8787/admin (lub uruchom: node bridge/bridge.mjs --set-password).',
  'Wrong password': 'Nieprawidłowe hasło',
  'The pairing code is wrong or expired. Show a fresh QR code on the PC.':
      'Kod parowania jest nieprawidłowy lub wygasł. Pokaż nowy kod QR na PC.',
  'Too many wrong attempts. Try again in a few minutes.':
      'Zbyt wiele nieudanych prób. Spróbuj ponownie za kilka minut.',
  'Could not request access ({0})': 'Nie udało się poprosić o dostęp ({0})',
  'Could not revoke access on the PC': 'Nie udało się cofnąć dostępu na PC',
  'Upload timed out': 'Przekroczono czas wysyłania',
  'The file is too large (max 25 MB)': 'Plik jest za duży (maks. 25 MB)',
  'This harness does not support attachments': 'Ten harness nie obsługuje załączników',
  'This device is not allowed to upload files (the "User files" permission is off)':
      'To urządzenie nie może wysyłać plików (uprawnienie „Pliki użytkownika” jest wyłączone)',
  'Upload failed ({0})': 'Wysyłanie nie powiodło się ({0})',

  // ---- connect screen ----
  'PC address': 'Adres PC',
  'IP or host:port — no http:// needed.': 'IP lub host:port — bez http://.',
  'Remote-control password': 'Hasło zdalnego sterowania',
  'set on the PC': 'ustawione na PC',
  'Show password': 'Pokaż hasło',
  'Hide password': 'Ukryj hasło',
  'Device name': 'Nazwa urządzenia',
  'Shown on the PC in the approval request': 'Wyświetlana na PC w prośbie o dostęp',
  'Request access': 'Poproś o dostęp',
  'How access works': 'Jak działa dostęp',
  '1. Enter the PC address and tap Connect — or tap Scan QR code and scan the pairing QR shown on the PC (http://127.0.0.1:8787/pair). The QR carries a one-time code that works instead of the password.\n2. If the PC remembers this device, you are in — no password needed.\n3. Otherwise enter the remote-control password (set on the PC: node bridge/bridge.mjs --set-password).\n4. On the PC open http://127.0.0.1:8787/admin, choose permissions and press Approve. With “Remember this device” ticked the phone connects without a password next time.\n5. Find hosts on Wi-Fi discovers PocketHarness PCs in your local network. For access outside home Wi-Fi install Tailscale on the PC and phone (free).':
      '1. Wpisz adres PC i naciśnij Połącz — albo naciśnij Skanuj kod QR i zeskanuj kod QR parowania pokazany na PC (http://127.0.0.1:8787/pair). Kod QR zawiera jednorazowy kod, który zastępuje hasło.\n2. Jeśli PC pamięta to urządzenie, od razu wchodzisz — bez hasła.\n3. W przeciwnym razie wpisz hasło zdalnego sterowania (ustawiane na PC: node bridge/bridge.mjs --set-password).\n4. Na PC otwórz http://127.0.0.1:8787/admin, wybierz uprawnienia i naciśnij Zatwierdź. Z zaznaczonym „Zapamiętaj to urządzenie” telefon połączy się następnym razem bez hasła.\n5. „Znajdź hosty w Wi-Fi” znajduje komputery z PocketHarness w sieci lokalnej. Do dostępu poza domowym Wi-Fi zainstaluj Tailscale na PC i telefonie (bezpłatnie).',
  'Scan QR code': 'Skanuj kod QR',
  'Searching…': 'Szukanie…',
  'Find hosts on Wi-Fi': 'Znajdź hosty w Wi-Fi',
  'Forget the QR code': 'Zapomnij kod QR',
  'Found on this network ({0})': 'Znalezione w tej sieci ({0})',
  'Save to Quick connect': 'Zapisz w szybkim połączeniu',
  'Quick connect': 'Szybkie połączenie',
  'Add host': 'Dodaj host',
  'No saved hosts yet. Type an address above and tap “Add host”.':
      'Brak zapisanych hostów. Wpisz adres powyżej i naciśnij „Dodaj host”.',
  'Remove from quick connect': 'Usuń z szybkiego połączenia',
  'Saved hosts will appear here. Add the PC address you connect to most often for one-tap access.':
      'Tutaj pojawią się zapisane hosty. Dodaj adres PC, z którym łączysz się najczęściej, aby łączyć się jednym dotknięciem.',
  'Enter the IP address or host name': 'Wpisz adres IP lub nazwę hosta',
  'Port must be a number from 1 to 65535': 'Port musi być liczbą od 1 do 65535',
  'IP address or host': 'Adres IP lub host',
  'Name (optional)': 'Nazwa (opcjonalnie)',
  'Home PC': 'Domowy PC',
  'Port': 'Port',
  'Enter the PC address (IP and port), e.g. 100.64.0.10:8787':
      'Wpisz adres PC (IP i port), np. 100.64.0.10:8787',
  'Enter a valid address, e.g. 100.64.0.10:8787':
      'Wpisz prawidłowy adres, np. 100.64.0.10:8787',
  'Enter the remote-control password': 'Wpisz hasło zdalnego sterowania',
  'No PocketHarness PCs found on this Wi-Fi. Check that the phone and the PC are on the same network and the gateway is running.':
      'Nie znaleziono komputerów z PocketHarness w tej sieci Wi-Fi. Sprawdź, czy telefon i PC są w tej samej sieci i czy brama działa.',
  'Saved “{0}” to Quick connect': 'Zapisano „{0}” w szybkim połączeniu',
  '{0} saved hosts': 'Zapisane hosty: {0}',
  '{0} saved host': 'Zapisany host: {0}',
  'Your AI agent harness in your pocket': 'Twój harness agenta AI w kieszeni',
  'The PC does not remember this device yet. Enter the remote-control password set on the PC to send an access request.':
      'PC jeszcze nie pamięta tego urządzenia. Wpisz hasło zdalnego sterowania ustawione na PC, aby wysłać prośbę o dostęp.',
  'Pairing code {0} from the QR will be used instead of the password':
      'Kod parowania {0} z kodu QR zostanie użyty zamiast hasła',
  'Address from the QR code': 'Adres z kodu QR',
  'Address from the QR code ({0})': 'Adres z kodu QR ({0})',

  // ---- access pending ----
  'Access denied on the PC.': 'Dostęp odrzucony na PC.',
  'The request expired after 5 minutes. Try again.': 'Prośba wygasła po 5 minutach. Spróbuj ponownie.',
  'The request is no longer valid (the bridge may have restarted). Try again.':
      'Prośba nie jest już ważna (brama mogła zostać uruchomiona ponownie). Spróbuj ponownie.',
  'Waiting for approval on the PC': 'Oczekiwanie na zatwierdzenie na PC',
  'Device: {0} · bridge: {1}': 'Urządzenie: {0} · brama: {1}',
  'Approve this request on the PC': 'Zatwierdź tę prośbę na PC',
  '1. Open http://127.0.0.1:8787/admin in a browser on the PC running the PocketHarness gateway.\n2. In “Access requests” choose permissions for this device: View, Control, Model (and Admin if needed).\n3. Tick “Remember this device” (stays approved until revoked) and press Approve.':
      '1. Otwórz http://127.0.0.1:8787/admin w przeglądarce na PC, na którym działa brama PocketHarness.\n2. W „Prośbach o dostęp” wybierz uprawnienia dla tego urządzenia: Podgląd, Sterowanie, Model (i Admin w razie potrzeby).\n3. Zaznacz „Zapamiętaj to urządzenie” (pozostaje zatwierdzone do cofnięcia) i naciśnij Zatwierdź.',
  'Waiting… request expires in {0}': 'Oczekiwanie… prośba wygasa za {0}',
  'Connection lost, retrying: {0}': 'Utracono połączenie, ponawiam: {0}',
  'Request ID: {0}': 'ID prośby: {0}',

  // ---- QR scanner ----
  'This is not a PocketHarness pairing QR code': 'To nie jest kod QR parowania PocketHarness',
  'Scan pairing QR': 'Skanuj QR parowania',
  'Torch': 'Latarka',
  'Switch camera': 'Zmień kamerę',
  'Camera permission is needed to scan the QR code. Allow the camera in Android settings, or type the PC address manually.':
      'Do zeskanowania kodu QR potrzebne jest uprawnienie do kamery. Zezwól na kamerę w ustawieniach Androida lub wpisz adres PC ręcznie.',
  'The camera is not available on this device. Type the PC address manually.':
      'Kamera nie jest dostępna na tym urządzeniu. Wpisz adres PC ręcznie.',
  'Enter address manually': 'Wpisz adres ręcznie',
  'Point the camera at the QR code on the PC pairing page (http://127.0.0.1:8787/pair)':
      'Skieruj kamerę na kod QR na stronie parowania PC (http://127.0.0.1:8787/pair)',

  // ---- home / projects / sessions ----
  'Remote control was stopped on the PC. Tap Connect to sign in again.':
      'Zdalne sterowanie zostało zatrzymane na PC. Naciśnij Połącz, aby zalogować się ponownie.',
  'Remote control was stopped on the PC. Tap Reconnect to sign in again.':
      'Zdalne sterowanie zostało zatrzymane na PC. Naciśnij Połącz ponownie, aby zalogować się ponownie.',
  'The PC still does not let this device in. If access was revoked on the PC, tap “Change connection” and request it again with the password.':
      'PC nadal nie wpuszcza tego urządzenia. Jeśli dostęp został cofnięty na PC, naciśnij „Zmień połączenie” i poproś o niego ponownie z hasłem.',
  'The PC still does not let this device in. Wait for the PC to release it (✕ Keep) and tap Reconnect again. If access was revoked, go back and request it again with the password.':
      'PC nadal nie wpuszcza tego urządzenia. Poczekaj, aż PC je zwolni (✕ Keep), i ponownie naciśnij Połącz ponownie. Jeśli dostęp został cofnięty, wróć i poproś o niego ponownie z hasłem.',
  'Cannot reconnect: {0}': 'Nie można połączyć ponownie: {0}',
  'Could not create a new chat': 'Nie udało się utworzyć nowego czatu',
  'The new chat was created, but it is not in the list yet':
      'Nowy czat został utworzony, ale jeszcze nie ma go na liście',
  'New chat': 'Nowy czat',
  'New Chat': 'Nowy czat',
  'Projects': 'Projekty',
  'No projects yet': 'Brak projektów',
  'Chats': 'Czaty',
  'No chats yet': 'Brak czatów',
  'Disconnected on the PC': 'Rozłączono na PC',
  'Cannot reach the bridge': 'Nie można połączyć się z bramą',
  'Change connection': 'Zmień połączenie',
  'Update available: v{0}': 'Dostępna aktualizacja: v{0}',
  'Update available: v{0} (you have {1})': 'Dostępna aktualizacja: v{0} (masz {1})',
  'Hide sub-sessions': 'Ukryj podsesje',
  'Sub-sessions ({0})': 'Podsesje ({0})',
  'No Project': 'Bez projektu',
  'PC admin': 'Administrator PC',
  'Connection': 'Połączenie',

  // ---- session screen ----
  'Could not load older messages: {0}': 'Nie udało się wczytać starszych wiadomości: {0}',
  'This device is not allowed to send tasks': 'To urządzenie nie może wysyłać zadań',
  '{0} is open in Bionic on the PC — finish the choices there':
      '{0} jest otwarte w Bionic na PC — dokończ wybór tam',
  '{0} is ready in the Bionic composer on the PC — finish and send it there':
      '{0} jest gotowe w polu wpisywania Bionic na PC — dokończ i wyślij tam',
  'Renamed this chat to “{0}”': 'Zmieniono nazwę czatu na „{0}”',
  'Rename requested': 'Zamówiono zmianę nazwy',
  '{0}: command sent to Bionic': '{0}: polecenie wysłane do Bionic',
  'Could not run the command': 'Nie udało się wykonać polecenia',
  'Add a {0} after {1} — e.g. {2} Project notes':
      'Dodaj {0} po {1} — np. {2} Notatki projektu',
  'Pick a command from the list above': 'Wybierz polecenie z listy powyżej',
  'Added to send queue': 'Dodano do kolejki wysyłania',
  'Could not send the message': 'Nie udało się wysłać wiadomości',
  'This device is not allowed to manage the queue': 'To urządzenie nie może zarządzać kolejką',
  'Sent, but a copy is still in the queue — remove it manually.':
      'Wysłano, ale kopia nadal jest w kolejce — usuń ją ręcznie.',
  'Could not update the queue': 'Nie udało się zaktualizować kolejki',
  'Send now?': 'Wysłać teraz?',
  'This stops the current turn and sends this queued message right away. The rest of the queue stays queued.':
      'To zatrzyma bieżącą turę i od razu wyśle tę wiadomość z kolejki. Reszta kolejki pozostanie w kolejce.',
  'Stop and send': 'Zatrzymaj i wyślij',
  'Edit queued message': 'Edytuj wiadomość w kolejce',
  'Message text': 'Treść wiadomości',
  'This device is not allowed to send attachments': 'To urządzenie nie może wysyłać załączników',
  'Up to {0} attachments per message': 'Do {0} załączników na wiadomość',
  'Speech recognition is not available on this device. Enable Google speech services or use the keyboard.':
      'Rozpoznawanie mowy nie jest dostępne na tym urządzeniu. Włącz usługi mowy Google lub użyj klawiatury.',
  'Speech recognition is not available on this device':
      'Rozpoznawanie mowy nie jest dostępne na tym urządzeniu',
  'Voice input error: {0}': 'Błąd wejścia głosowego: {0}',
  'Auto-compact: on at {0} tokens': 'Auto-compact: włączone przy {0} tokenach',
  'Auto-compact: off': 'Auto-compact: wyłączone',
  'This device is not allowed to change shell command settings':
      'To urządzenie nie może zmieniać ustawień poleceń powłoki',
  'Shell mode: {0}': 'Tryb powłoki: {0}',
  'Could not change the shell mode': 'Nie udało się zmienić trybu powłoki',
  'Could not stop the session': 'Nie udało się zatrzymać sesji',
  'Could not submit the answer': 'Nie udało się wysłać odpowiedzi',
  'Your answer': 'Twoja odpowiedź',
  'Tell the agent what to do instead…': 'Powiedz agentowi, co zrobić zamiast tego…',
  'This device is not allowed to change the model': 'To urządzenie nie może zmieniać modelu',
  'Approval needed in another chat: {0}': 'Potrzebne zatwierdzenie w innym czacie: {0}',
  'Approval needed in another chat': 'Potrzebne zatwierdzenie w innym czacie',
  'Remote control offline — {0}': 'Zdalne sterowanie niedostępne — {0}',
  'Remote control is not available for this harness':
      'Zdalne sterowanie nie jest dostępne dla tego harnessu',
  'Send a follow-up message': 'Wyślij kolejną wiadomość',
  'Ask the agent to do something': 'Poproś agenta o zrobienie czegoś',
  'Disconnected — remote control was stopped on the PC.':
      'Rozłączono — zdalne sterowanie zostało zatrzymane na PC.',
  'View only — this device is not allowed to send tasks or answer approvals':
      'Tylko podgląd — to urządzenie nie może wysyłać zadań ani odpowiadać na zatwierdzenia',
  'Reconnecting…': 'Ponowne łączenie…',
  'Reconnected': 'Połączono ponownie',
  'This session has no messages yet': 'Ta sesja nie ma jeszcze wiadomości',
  'Loading…': 'Ładowanie…',
  'Load older messages': 'Wczytaj starsze wiadomości',
  '{0} new message': '{0} nowa wiadomość',
  '{0} new messages': '{0} nowych wiadomości',
  'Jump to latest': 'Przejdź do najnowszych',
  'The agent is waiting for your approval': 'Agent czeka na Twoje zatwierdzenie',
  '{0} queued': 'W kolejce: {0}',
  '{0} entries': 'Wpisów: {0}',
  'Live updates': 'Aktualizacje na żywo',
  'Polling': 'Odpytywanie',
  'Session': 'Sesja',

  // ---- native notifications ----
  'Disconnected from {0}': 'Rozłączono z {0}',
  'Remote control was stopped on the PC. Tap to open PocketHarness and reconnect.':
      'Zdalne sterowanie zostało zatrzymane na PC. Dotknij, aby otworzyć PocketHarness i połączyć ponownie.',
  'Agent error': 'Błąd agenta',
  'Agent stopped': 'Agent zatrzymany',
  'Connected to {0}': 'Połączono z {0}',
  ' · approval needed': ' · potrzebne zatwierdzenie',
  ' · agent is working': ' · agent pracuje',
  'Approval not sent': 'Nie wysłano zatwierdzenia',
  'This approval needs a typed answer — open the chat.':
      'To zatwierdzenie wymaga wpisanej odpowiedzi — otwórz czat.',
  'Open PocketHarness to answer the approval.': 'Otwórz PocketHarness, aby odpowiedzieć na zatwierdzenie.',

  // ---- composer / queue ----
  'Approval request': 'Prośba o zatwierdzenie',
  'Answer on the PC — this device is not allowed to answer.':
      'Odpowiedz na PC — to urządzenie nie może odpowiadać.',
  'Open the harness on the PC to answer this request.':
      'Otwórz harness na PC, aby odpowiedzieć na tę prośbę.',
  'Attach files': 'Załącz pliki',
  'Stop dictation': 'Zatrzymaj dyktowanie',
  'Dictate a message': 'Podyktuj wiadomość',
  'Add to send queue': 'Dodaj do kolejki wysyłania',
  'Uploading…': 'Wysyłanie…',
  'Model': 'Model',
  'Queued · {0}': 'W kolejce · {0}',
  'Sent after the current turn': 'Wysłane po bieżącej turze',
  '(attachments only)': '(tylko załączniki)',
  '(empty)': '(puste)',
  'Steering': 'Sterowanie',
  'Scheduled': 'Zaplanowane',
  'Send now': 'Wyślij teraz',
  'Cancel steering': 'Anuluj sterowanie',
  'Steer after tools': 'Steruj po narzędziach',
  'Edit from the PC (message has attachments)': 'Edytuj z PC (wiadomość ma załączniki)',
  'Remove from queue': 'Usuń z kolejki',

  // ---- transcript / tool blocks ----
  'Worked': 'Pracował',
  'Worked for {0}': 'Pracował {0}',
  'Called {0} tool': 'Wywołał {0} narzędzie',
  'Called {0} tools': 'Wywołał narzędzi: {0}',
  'read {0} file': 'odczytał {0} plik',
  'read {0} files': 'odczytał plików: {0}',
  'edited {0} file': 'edytował {0} plik',
  'edited {0} files': 'edytował plików: {0}',
  'Reasoned': 'Rozumowanie',
  'Interrupted': 'Przerwano',
  'failed': 'błąd',
  'Image unavailable': 'Obraz niedostępny',
  'Waiting for result…': 'Oczekiwanie na wynik…',
  'Showing {0}k of {1}k characters': 'Pokazano {0}k z {1}k znaków',
  '(no output)': '(brak wyjścia)',
  'Waiting for an answer on the PC': 'Oczekiwanie na odpowiedź na PC',
  'Sub-session': 'Podsesja',

  // ---- attachments ----
  'Could not load the user storage': 'Nie udało się wczytać pamięci użytkownika',
  'Could not list the folder on the PC': 'Nie udało się wyświetlić zawartości folderu na PC',
  'Upload to user storage': 'Wyślij do pamięci użytkownika',
  'Could not open the file picker': 'Nie udało się otworzyć wyboru plików',
  '{0}: the file is empty': '{0}: plik jest pusty',
  '{0}: larger than 25 MB': '{0}: większy niż 25 MB',
  '{0}: upload failed': '{0}: wysyłanie nie powiodło się',
  'Could not delete the file from the user storage': 'Nie udało się usunąć pliku z pamięci użytkownika',
  '{0} of {1}': '{0} z {1}',
  'User storage': 'Pamięć użytkownika',
  'Host storage': 'Pamięć hosta',
  'Upload from this phone': 'Wyślij z tego telefonu',
  'Files stay on the PC for a week and can be attached to any task.':
      'Pliki zostają na PC przez tydzień i można je dołączać do dowolnego zadania.',
  'User storage is empty': 'Pamięć użytkownika jest pusta',
  'Upload a file from this phone — it will be attached to your next message and kept here.':
      'Wyślij plik z tego telefonu — zostanie dołączony do następnej wiadomości i zachowany tutaj.',
  'Delete from storage': 'Usuń z pamięci',
  'Up one folder': 'Poziom wyżej',
  'Home': 'Początek',
  'Folder': 'Folder',
  'This folder is empty': 'Ten folder jest pusty',
  'Pick another folder on the left or go up.': 'Wybierz inny folder po lewej lub przejdź wyżej.',
  'Showing the first 500 entries — open a subfolder to see the rest.':
      'Pokazano pierwsze 500 pozycji — otwórz podfolder, aby zobaczyć resztę.',
  'Attachments are off for this device': 'Załączniki są wyłączone dla tego urządzenia',
  'File access is a separate permission on the PC:\n• User files — upload from this phone and attach those files\n• Host files — browse folders on the PC and attach files from there\n\nOn the PC open http://127.0.0.1:8787/admin, find this device and tick the permissions you need. They apply immediately.':
      'Dostęp do plików to osobne uprawnienie na PC:\n• Pliki użytkownika — wysyłanie z tego telefonu i dołączanie tych plików\n• Pliki hosta — przeglądanie folderów na PC i dołączanie plików stamtąd\n\nNa PC otwórz http://127.0.0.1:8787/admin, znajdź to urządzenie i zaznacz potrzebne uprawnienia. Działają od razu.',

  // ---- auto-compact ----
  'Enter {0}–{1} tokens': 'Wpisz od {0} do {1} tokenów',
  'Auto-compact': 'Auto-compact',
  'Send /compact automatically when the context grows too large':
      'Automatycznie wysyłaj /compact, gdy kontekst stanie się zbyt duży',
  'Auto-compact for this session': 'Auto-compact dla tej sesji',
  'Runs /compact for this chat only, when the agent is idle.':
      'Uruchamia /compact tylko dla tego czatu, gdy agent nie pracuje.',
  'Context limit (tokens)': 'Limit kontekstu (tokeny)',
  'When the context reaches this many tokens, PocketHarness sends /compact to this chat.':
      'Gdy kontekst osiągnie tę liczbę tokenów, PocketHarness wyśle /compact do tego czatu.',
  'When the context reaches this many tokens, PocketHarness sends /compact to this chat. Now: {0} tokens.':
      'Gdy kontekst osiągnie tę liczbę tokenów, PocketHarness wyśle /compact do tego czatu. Teraz: {0} tokenów.',

  // ---- limits / billing ----
  '{0}% remaining': 'pozostało {0}%',
  'Could not load the usage limits': 'Nie udało się wczytać limitów użycia',
  'The usage limits come from the PC gateway (view permission).':
      'Limity użycia pochodzą z bramy na PC (uprawnienie podglądu).',
  'No usage limits for this harness': 'Ten harness nie ma limitów użycia',
  'This harness does not report a plan or weekly limits.':
      'Ten harness nie zgłasza planu ani limitów tygodniowych.',
  'No billing data yet': 'Brak danych rozliczeniowych',
  'The harness has not cached the account usage. Open Billing once in the harness on the PC, then refresh.':
      'Harness nie zapisał jeszcze użycia konta w pamięci podręcznej. Otwórz raz Rozliczenia w harnessie na PC, a potem odśwież.',
  'Billing': 'Rozliczenia',
  'Your plan': 'Twój plan',
  'Usage limit': 'Limit użycia',
  'Updated {0}': 'Zaktualizowano {0}',
  'Billing account': 'Konto rozliczeniowe',
  'Cloud inference requests are billed to your account.':
      'Żądania wnioskowania w chmurze są rozliczane na Twoim koncie.',
  '5-hour usage limit': 'Limit 5-godzinny',
  'Weekly usage limit': 'Limit tygodniowy',
  'Resets {0}': 'Reset {0}',
  'Organization': 'Organizacja',
  'Personal': 'Osobiste',

  // ---- model sheet / shell modes / slash panel ----
  'Could not load the model list': 'Nie udało się wczytać listy modeli',
  'Could not load the model list: {0}': 'Nie udało się wczytać listy modeli: {0}',
  'Could not switch the model': 'Nie udało się zmienić modelu',
  'Could not change reasoning': 'Nie udało się zmienić poziomu rozumowania',
  'Refresh models': 'Odśwież modele',
  'Filter models': 'Filtruj modele',
  'REASONING': 'ROZUMOWANIE',
  'No model list available': 'Lista modeli niedostępna',
  'No models match': 'Brak pasujących modeli',
  'Max': 'Maks.',
  'High': 'Wysoki',
  'Medium': 'Średni',
  'Low': 'Niski',
  'Minimal': 'Minimalny',
  'Off': 'Wył.',
  "Don't allow shell commands": 'Nie zezwalaj na polecenia powłoki',
  'Ask every time': 'Pytaj za każdym razem',
  'Get asked to review each command': 'Proś o sprawdzenie każdego polecenia',
  'Auto Review': 'Automatyczne sprawdzanie',
  'Agent reviews commands for you': 'Agent sprawdza polecenia za Ciebie',
  'Allow all': 'Zezwól na wszystko',
  'Allow the agent to run any command': 'Zezwól agentowi na uruchamianie dowolnych poleceń',
  'Command approval settings': 'Ustawienia zatwierdzania poleceń',
  'How the agent may run shell commands in this chat':
      'Jak agent może uruchamiać polecenia powłoki w tym czacie',
  'Loading commands…': 'Ładowanie poleceń…',
  'Opens in the harness on the PC': 'Otwiera się w harnessie na PC',
  'Type a {0} and tap Send — e.g. {1} Project notes':
      'Wpisz {0} i naciśnij Wyślij — np. {1} Notatki projektu',
  'Tap Send to rename this chat to “{0}”':
      'Naciśnij Wyślij, aby zmienić nazwę czatu na „{0}”',
  'Opens {0} in the harness on the PC — tap Send to open it there':
      'Otwiera {0} w harnessie na PC — naciśnij Wyślij, aby otworzyć',
  'Tap Send to run this command in the harness (it is not sent to the model)':
      'Naciśnij Wyślij, aby wykonać to polecenie w harnessie (nie jest wysyłane do modelu)',

  // ---- menu drawer / connection details ----
  'Disconnect from {0}?\n\nThis device is remembered on the PC, so you can reconnect without a password. “Revoke access” also removes this device on the PC: next time you will need the remote-control password and approval.':
      'Rozłączyć z {0}?\n\nTo urządzenie jest zapamiętane na PC, więc możesz połączyć się ponownie bez hasła. „Cofnij dostęp” usunie też to urządzenie na PC: następnym razem potrzebne będą hasło zdalnego sterowania i zatwierdzenie.',
  'Revoke access': 'Cofnij dostęp',
  'Could not revoke access on the PC: {0}': 'Nie udało się cofnąć dostępu na PC: {0}',
  'Paired device': 'Sparowane urządzenie',
  'View': 'Podgląd',
  'Control': 'Sterowanie',
  'Admin': 'Admin',
  'User files': 'Pliki użytkownika',
  'Host files': 'Pliki hosta',
  'No permissions': 'Brak uprawnień',
  'Bridge': 'Brama',
  'PC': 'PC',
  'Device': 'Urządzenie',
  'Access': 'Dostęp',
  'Connection & access': 'Połączenie i dostęp',
  'Change host / add host': 'Zmień host / dodaj host',
  'Auto-reconnect after Stop: on': 'Automatyczne ponowne łączenie po Stop: wł.',
  'Auto-reconnect after Stop: off': 'Automatyczne ponowne łączenie po Stop: wył.',
  'QUICK CONNECT': 'SZYBKIE POŁĄCZENIE',
  'Saved hosts appear here for one-tap switching. Open the connect screen to add one.':
      'Tutaj pojawią się zapisane hosty do przełączania jednym dotknięciem. Otwórz ekran połączenia, aby dodać host.',
  'Usage limits': 'Limity użycia',
  'Plan and weekly limits': 'Plan i limity tygodniowe',
  'PocketHarness {0} is available': 'PocketHarness {0} jest dostępna',
  'PocketHarness {0} is available · you have {1}': 'PocketHarness {0} jest dostępna · masz {1}',

  // ---- settings ----
  'Notifications': 'Powiadomienia',
  'Background connection': 'Połączenie w tle',
  'Auto-reconnect after Stop on the PC': 'Automatyczne ponowne łączenie po Stop na PC',
  'Off: after the PC stops remote control and keeps this device remembered (✕), PocketHarness stays disconnected until you tap Reconnect. On: it signs back in by itself when the PC lets it.':
      'Wył.: po zatrzymaniu zdalnego sterowania na PC z zachowaniem urządzenia (✕) PocketHarness pozostaje rozłączony, dopóki nie naciśniesz Połącz ponownie. Wł.: sam loguje się ponownie, gdy PC na to pozwoli.',
  'Agent notifications': 'Powiadomienia agenta',
  'Local alerts on this phone: the agent is working, needs approval, finished or failed.':
      'Lokalne alerty na tym telefonie: agent pracuje, potrzebuje zatwierdzenia, skończył lub wystąpił błąd.',
  'Agent is working': 'Agent pracuje',
  'Shown while a turn runs in the background, with a Stop button.':
      'Pokazywane, gdy tura działa w tle, z przyciskiem Stop.',
  'Approval needed': 'Potrzebne zatwierdzenie',
  'The approval choices (Approve / Deny) become notification buttons.':
      'Opcje zatwierdzenia (Zatwierdź / Odrzuć) stają się przyciskami powiadomienia.',
  'Agent finished': 'Agent zakończył',
  'Finished, stopped or hit an error. Tap the alert to open the chat.':
      'Zakończono, zatrzymano lub błąd. Dotknij alertu, aby otworzyć czat.',
  'Only when the app is in the background': 'Tylko gdy aplikacja jest w tle',
  'Off: alerts also arrive while you are looking at PocketHarness.':
      'Wył.: alerty przychodzą też, gdy patrzysz na PocketHarness.',
  'Keep the connection alive in the background': 'Utrzymuj połączenie w tle',
  'Android shows an ongoing "Connected to <PC>" notification (low importance) and keeps live updates and alerts coming while the app is not on screen. Off: the connection may pause when you leave the app.':
      'Android pokazuje stałe powiadomienie „Połączono z <PC>” (niskie znaczenie) i utrzymuje aktualizacje na żywo oraz alerty, gdy aplikacja nie jest na ekranie. Wył.: po wyjściu z aplikacji połączenie może się wstrzymać.',
  'System notifications are allowed': 'Powiadomienia systemowe są dozwolone',
  'Android blocks notifications for PocketHarness, so alerts cannot appear yet.':
      'Android blokuje powiadomienia PocketHarness, więc alerty na razie nie mogą się pojawić.',
  'Notifications work — alerts from your agent will appear here.':
      'Powiadomienia działają — alerty od agenta pojawią się tutaj.',

  // ---- update dialog / updater ----
  'Checking for updates…': 'Sprawdzanie aktualizacji…',
  'You have the latest version ({0})': 'Masz najnowszą wersję ({0})',
  'PocketHarness {0} is available. You have {1}.': 'PocketHarness {0} jest dostępna. Masz {1}.',
  'Download size: {0}': 'Rozmiar pobierania: {0}',
  'This release has no APK attached. Open GitHub Releases to download it manually.':
      'To wydanie nie ma załączonego APK. Otwórz GitHub Releases, aby pobrać go ręcznie.',
  "What's new": 'Co nowego',
  'Allow app installs': 'Zezwól na instalację aplikacji',
  'Android needs your permission to install updates for PocketHarness. Open the settings, enable "Allow from this source", come back and tap Update again — the APK is already downloaded.':
      'Android potrzebuje Twojej zgody na instalację aktualizacji PocketHarness. Otwórz ustawienia, włącz „Zezwól z tego źródła”, wróć i ponownie naciśnij Zaktualizuj — APK jest już pobrany.',
  'Open settings': 'Otwórz ustawienia',
  'Download failed. Check the connection and try again.':
      'Pobieranie nie powiodło się. Sprawdź połączenie i spróbuj ponownie.',
  '{0} downloaded': 'Pobrano {0}',
  'Downloading {0}': 'Pobieranie {0}',
  'Update check failed. Check the internet connection.':
      'Nie udało się sprawdzić aktualizacji. Sprawdź połączenie z internetem.',
  'Update server did not respond. Check the internet connection.':
      'Serwer aktualizacji nie odpowiedział. Sprawdź połączenie z internetem.',
  'No internet connection to check for updates.':
      'Brak połączenia z internetem do sprawdzenia aktualizacji.',
  'Update check failed: {0}': 'Nie udało się sprawdzić aktualizacji: {0}',
  'GitHub rate limit reached. Try again in a few minutes.':
      'Osiągnięto limit zapytań GitHub. Spróbuj ponownie za kilka minut.',
  'Update check failed (HTTP {0}).': 'Nie udało się sprawdzić aktualizacji (HTTP {0}).',
  'Unexpected response from the update server.': 'Nieoczekiwana odpowiedź serwera aktualizacji.',
  'This release has no APK attached.': 'To wydanie nie ma załączonego APK.',
  'The release APK link is not valid.': 'Link do APK wydania jest nieprawidłowy.',
  'Download server did not respond.': 'Serwer pobierania nie odpowiedział.',
  'No internet connection to download the update.':
      'Brak połączenia z internetem do pobrania aktualizacji.',
  'Download failed: {0}': 'Pobieranie nie powiodło się: {0}',
  'Download failed (HTTP {0}).': 'Pobieranie nie powiodło się (HTTP {0}).',
  'Download cancelled.': 'Pobieranie anulowane.',
  'Download interrupted. Check the connection and try again.':
      'Pobieranie przerwane. Sprawdź połączenie i spróbuj ponownie.',
  'The downloaded file is incomplete. Try again.':
      'Pobrany plik jest niekompletny. Spróbuj ponownie.',
  'Could not save the update file.': 'Nie udało się zapisać pliku aktualizacji.',

  // ---- voice problems ----
  'Microphone is still not allowed. Enable it in the app settings.':
      'Mikrofon nadal nie jest dozwolony. Włącz go w ustawieniach aplikacji.',
  'Microphone permission is off': 'Uprawnienie do mikrofonu jest wyłączone',
  'PocketHarness is not allowed to use the microphone right now. Allow Microphone for PocketHarness and tap the mic button again.':
      'PocketHarness nie może teraz używać mikrofonu. Zezwól PocketHarness na mikrofon i ponownie naciśnij przycisk mikrofonu.',
  'Allow microphone': 'Zezwól na mikrofon',
  'App settings': 'Ustawienia aplikacji',
  'Microphone is blocked by the system': 'Mikrofon jest zablokowany przez system',
  'The permission is granted, but the system privacy switch (AppOps) still blocks the microphone for PocketHarness. Open the app settings and allow Microphone there; on Xiaomi/MIUI also check Privacy protection → Microphone access.':
      'Uprawnienie jest nadane, ale systemowy przełącznik prywatności (AppOps) nadal blokuje mikrofon dla PocketHarness. Otwórz ustawienia aplikacji i zezwól na mikrofon tam; na Xiaomi/MIUI sprawdź też Ochrona prywatności → Dostęp do mikrofonu.',
  'Voice input settings': 'Ustawienia wejścia głosowego',
  'Speech recognition is set up wrongly': 'Rozpoznawanie mowy skonfigurowano błędnie',
  "PocketHarness is selected as the phone's speech recognition service, but it is not one. Choose another recognizer — for example Google speech services — in Voice input settings.":
      'PocketHarness jest wybrany jako usługa rozpoznawania mowy telefonu, ale nią nie jest. Wybierz inny moduł rozpoznawania — np. usługi mowy Google — w ustawieniach wejścia głosowego.',
  'Speech service has no microphone permission': 'Usługa rozpoznawania nie ma uprawnienia do mikrofonu',
  'PocketHarness has the microphone, but the phone\'s recognition service “{0}” is denied its own Microphone permission, so it refuses every request. Allow Microphone for it, or switch to another recognizer (for example Google speech services) in Voice input settings.':
      'PocketHarness ma mikrofon, ale usługa rozpoznawania „{0}” nie ma własnego uprawnienia do mikrofonu, więc odrzuca każde żądanie. Zezwól jej na mikrofon lub wybierz inny moduł rozpoznawania (np. usługi mowy Google) w ustawieniach wejścia głosowego.',
  'PocketHarness has the microphone, but the phone\'s recognition service “{0}” ({1}) is denied its own Microphone permission, so it refuses every request. Allow Microphone for it, or switch to another recognizer (for example Google speech services) in Voice input settings.':
      'PocketHarness ma mikrofon, ale usługa rozpoznawania „{0}” ({1}) nie ma własnego uprawnienia do mikrofonu, więc odrzuca każde żądanie. Zezwól jej na mikrofon lub wybierz inny moduł rozpoznawania (np. usługi mowy Google) w ustawieniach wejścia głosowego.',
  'Allow microphone for {0}': 'Zezwól na mikrofon dla {0}',
  'No speech recognition service': 'Brak usługi rozpoznawania mowy',
  'The phone has no speech recognition service selected. Install or enable Google speech services, then pick it in Voice input settings.':
      'W telefonie nie wybrano usługi rozpoznawania mowy. Zainstaluj lub włącz usługi mowy Google, a potem wybierz je w ustawieniach wejścia głosowego.',
  'Voice input was refused': 'Wejście głosowe zostało odrzucone',
  'The recognition service “{0}” refused the microphone (error_permission). Grant Microphone access to it, or switch to another recognizer — for example Google speech services — in Voice input settings.':
      'Usługa rozpoznawania „{0}” odrzuciła mikrofon (error_permission). Przyznaj jej dostęp do mikrofonu lub wybierz inny moduł rozpoznawania — np. usługi mowy Google — w ustawieniach wejścia głosowego.',
  '{0} settings': 'Ustawienia {0}',

  // ---- control errors ----
  'Something went wrong': 'Coś poszło nie tak',
  'This chat is not in the harness sidebar. Sub-sessions and hidden chats can only be controlled from the PC.':
      'Tego czatu nie ma na pasku bocznym harnessu. Podsesjami i ukrytymi czatami można sterować tylko z PC.',
  'The harness did not switch to this chat. Try again.': 'Harness nie przełączył się na ten czat. Spróbuj ponownie.',
  'The harness switched chats while sending. Try again.': 'Harness przełączył czat podczas wysyłania. Spróbuj ponownie.',
  'Could not type into the harness composer. Try again.': 'Nie udało się wpisać tekstu w polu harnessu. Spróbuj ponownie.',
  'The Send button is not available right now.': 'Przycisk Wyślij jest teraz niedostępny.',
  'Could not open the model picker in the harness.': 'Nie udało się otworzyć wyboru modelu w harnessie.',
  'Could not open the reasoning menu in the harness.': 'Nie udało się otworzyć menu rozumowania w harnessie.',
  'This model is not available in the harness.': 'Ten model jest niedostępny w harnessie.',
  'This reasoning level is not available for the selected model.': 'Ten poziom rozumowania jest niedostępny dla wybranego modelu.',
  'This approval is no longer pending.': 'To zatwierdzenie nie jest już oczekujące.',
  'The approval choice was not found in the harness.': 'Nie znaleziono opcji zatwierdzenia w harnessie.',
  'The session is not running.': 'Sesja nie jest uruchomiona.',
  'Could not find the New Chat button in the harness.': 'Nie znaleziono przycisku nowego czatu w harnessie.',
  'The harness did not open a new chat. Try again.': 'Harness nie otworzył nowego czatu. Spróbuj ponownie.',
  'Remote control is not available.': 'Zdalne sterowanie jest niedostępne.',
  'The harness composer is not ready. Try again.': 'Pole harnessu nie jest gotowe. Spróbuj ponownie.',
  'Session id is missing.': 'Brak identyfikatora sesji.',
  'This harness does not support this action.': 'Ten harness nie obsługuje tej akcji.',
  'The harness on the PC is not reachable.': 'Harness na PC jest nieosiągalny.',
  'The session is still working. Wait for it to finish or stop it first.': 'Sesja jeszcze pracuje. Poczekaj na zakończenie lub najpierw ją zatrzymaj.',
  'The session started working again. Try Send now once more.': 'Sesja znów zaczęła pracować. Naciśnij Wyślij teraz jeszcze raz.',
  'This queued message is no longer in the queue.': 'Tej wiadomości nie ma już w kolejce.',
  'Queued message id is missing.': 'Brak identyfikatora wiadomości w kolejce.',
  'The message text is empty.': 'Treść wiadomości jest pusta.',
  'Messages with attachments can only be removed from the queue; edit or send them from the PC.':
      'Wiadomości z załącznikami można tylko usunąć z kolejki; edytuj je lub wyślij z PC.',
  'Could not find that queued message in the harness. Refresh and try again.':
      'Nie znaleziono tej wiadomości w kolejce harnessu. Odśwież i spróbuj ponownie.',
  'The harness did not remove the queued message in time. Try again.':
      'Harness nie usunął wiadomości z kolejki na czas. Spróbuj ponownie.',
  'Unknown shell-command policy.': 'Nieznana polityka poleceń powłoki.',
  'The current turn did not stop in time. Try again.': 'Bieżąca tura nie zatrzymała się na czas. Spróbuj ponownie.',
  'This command is not supported by the harness.': 'To polecenie nie jest obsługiwane przez harness.',
  'The harness menu does not have this command right now.': 'Menu harnessu nie ma teraz tego polecenia.',
  'Could not open the command menu in the harness. Try again.':
      'Nie udało się otworzyć menu poleceń w harnessie. Spróbuj ponownie.',
  'The harness did not run the command. Try again.': 'Harness nie wykonał polecenia. Spróbuj ponownie.',
  'This command does not take any text after it.': 'To polecenie nie przyjmuje tekstu po sobie.',
  'Could not fill the rename dialog in the harness. Try again.':
      'Nie udało się wypełnić okna zmiany nazwy w harnessie. Spróbuj ponownie.',
  'An attached file is no longer available. Attach it again.': 'Załączony plik nie jest już dostępny. Załącz go ponownie.',
  'Too many attachments for one message (max 8).': 'Za dużo załączników do jednej wiadomości (maks. 8).',
  'Attachments are too large (max 30 MB per message).': 'Załączniki są za duże (maks. 30 MB na wiadomość).',
  'The file is too large (max 25 MB).': 'Plik jest za duży (maks. 25 MB).',
  'The file is no longer on the PC. Pick it again from host storage.':
      'Pliku nie ma już na PC. Wybierz go ponownie z pamięci hosta.',
  'That path on the PC is a folder, not a file.': 'Ta ścieżka na PC to folder, a nie plik.',
  'The file on the PC is larger than 25 MB.': 'Plik na PC jest większy niż 25 MB.',
  'The PC could not read that file.': 'PC nie mógł odczytać tego pliku.',
  'The PC denied access to that folder.': 'PC odmówił dostępu do tego folderu.',
  'That path is outside the folders shared from the PC.': 'Ta ścieżka jest poza folderami udostępnionymi z PC.',
  'No host folders are shared on the PC.': 'Na PC nie udostępniono żadnych folderów hosta.',
  'Pick a file on the PC first.': 'Najpierw wybierz plik na PC.',
  'Pick a model first.': 'Najpierw wybierz model.',
  'The CLI harness command failed. Check the gateway log on the PC.':
      'Polecenie harnessu CLI nie powiodło się. Sprawdź log bramy na PC.',
  'The CLI harness command timed out.': 'Przekroczono czas polecenia harnessu CLI.',
  'No CLI command is configured on the PC gateway (--cli-command).':
      'W bramie na PC nie skonfigurowano polecenia CLI (--cli-command).',
  'The OpenAI-compatible server rejected the request (check the API key on the PC).':
      'Serwer zgodny z OpenAI odrzucił żądanie (sprawdź klucz API na PC).',
  'Remote control is offline. The harness must be running with its control interface enabled (for Bionic: --remote-debugging-port=9222, see scripts/start-bionic-debug.cmd).':
      'Zdalne sterowanie jest niedostępne. Harness musi działać z włączonym interfejsem sterowania (dla Bionic: --remote-debugging-port=9222, zobacz scripts/start-bionic-debug.cmd).',
};
