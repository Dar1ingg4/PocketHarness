// German (de) UI strings.
// Keys are the English source texts; {0}, {1} are placeholders filled at runtime.
const Map<String, String> l10nDe = {
  // ---- shared / common ----
  'Cancel': 'Abbrechen',
  'Close': 'Schließen',
  'Save': 'Speichern',
  'Retry': 'Erneut versuchen',
  'Refresh': 'Aktualisieren',
  'Back': 'Zurück',
  'Menu': 'Menü',
  'Connect': 'Verbinden',
  'Reconnect': 'Neu verbinden',
  'Update': 'Aktualisieren',
  'Dismiss': 'Ausblenden',
  'Submit': 'Senden',
  'Send': 'Senden',
  'Stop': 'Stopp',
  'Remove': 'Entfernen',
  'Settings': 'Einstellungen',
  'Language': 'Sprache',
  'System': 'System',
  'Test': 'Testen',
  'Allow': 'Erlauben',
  'Later': 'Später',
  'Disconnect': 'Trennen',
  'Copied': 'Kopiert',
  'Update available': 'Update verfügbar',
  'Check for updates': 'Nach Updates suchen',
  'now': 'gerade eben',
  'Jan': 'Jan',
  'Feb': 'Feb',
  'Mar': 'Mär',
  'Apr': 'Apr',
  'May': 'Mai',
  'Jun': 'Jun',
  'Jul': 'Jul',
  'Aug': 'Aug',
  'Sep': 'Sep',
  'Oct': 'Okt',
  'Nov': 'Nov',
  'Dec': 'Dez',

  // ---- connection / auth ----
  'Server did not respond': 'Der Server hat nicht geantwortet',
  'Cannot reach bridge ({0})': 'Gateway nicht erreichbar ({0})',
  'TLS handshake failed': 'TLS-Handshake fehlgeschlagen',
  'HTTP error: {0}': 'HTTP-Fehler: {0}',
  'Access denied: remote control was stopped on the PC or the token is invalid':
      'Zugriff verweigert: Die Fernsteuerung wurde am PC beendet oder das Token ist ungültig',
  'Not enough permissions for this action': 'Nicht genügend Berechtigungen für diese Aktion',
  'Bridge error {0}': 'Gateway-Fehler {0}',
  'Unexpected response from bridge': 'Unerwartete Antwort vom Gateway',
  'Could not reach the PC ({0})': 'PC nicht erreichbar ({0})',
  'No remote-control password is set on the PC yet. On the PC open http://127.0.0.1:8787/admin (or run: node bridge/bridge.mjs --set-password).':
      'Am PC ist noch kein Fernsteuerungspasswort festgelegt. Öffne am PC http://127.0.0.1:8787/admin (oder führe aus: node bridge/bridge.mjs --set-password).',
  'Wrong password': 'Falsches Passwort',
  'The pairing code is wrong or expired. Show a fresh QR code on the PC.':
      'Der Kopplungscode ist falsch oder abgelaufen. Zeige einen neuen QR-Code am PC.',
  'Too many wrong attempts. Try again in a few minutes.':
      'Zu viele Fehlversuche. Versuche es in ein paar Minuten erneut.',
  'Could not request access ({0})': 'Zugriff konnte nicht angefordert werden ({0})',
  'Could not revoke access on the PC': 'Zugriff konnte am PC nicht widerrufen werden',
  'Upload timed out': 'Zeitüberschreitung beim Hochladen',
  'The file is too large (max 25 MB)': 'Die Datei ist zu groß (max. 25 MB)',
  'This harness does not support attachments': 'Dieses Harness unterstützt keine Anhänge',
  'This device is not allowed to upload files (the "User files" permission is off)':
      'Dieses Gerät darf keine Dateien hochladen (Berechtigung „Benutzerdateien“ ist aus)',
  'Upload failed ({0})': 'Hochladen fehlgeschlagen ({0})',

  // ---- connect screen ----
  'PC address': 'PC-Adresse',
  'IP or host:port — no http:// needed.': 'IP oder Host:Port — http:// ist nicht nötig.',
  'Remote-control password': 'Fernsteuerungspasswort',
  'set on the PC': 'am PC festgelegt',
  'Show password': 'Passwort anzeigen',
  'Hide password': 'Passwort verbergen',
  'Device name': 'Gerätename',
  'Shown on the PC in the approval request': 'Wird am PC in der Zugriffsanfrage angezeigt',
  'Request access': 'Zugriff anfordern',
  'How access works': 'So funktioniert der Zugriff',
  '1. Enter the PC address and tap Connect — or tap Scan QR code and scan the pairing QR shown on the PC (http://127.0.0.1:8787/pair). The QR carries a one-time code that works instead of the password.\n2. If the PC remembers this device, you are in — no password needed.\n3. Otherwise enter the remote-control password (set on the PC: node bridge/bridge.mjs --set-password).\n4. On the PC open http://127.0.0.1:8787/admin, choose permissions and press Approve. With “Remember this device” ticked the phone connects without a password next time.\n5. Find hosts on Wi-Fi discovers PocketHarness PCs in your local network. For access outside home Wi-Fi install Tailscale on the PC and phone (free).':
      '1. Gib die PC-Adresse ein und tippe auf Verbinden — oder tippe auf QR-Code scannen und scanne den Kopplungs-QR-Code am PC (http://127.0.0.1:8787/pair). Der QR-Code enthält einen Einmalcode, der das Passwort ersetzt.\n2. Kennt der PC dieses Gerät bereits, bist du sofort drin — kein Passwort nötig.\n3. Sonst gib das Fernsteuerungspasswort ein (am PC festgelegt: node bridge/bridge.mjs --set-password).\n4. Öffne am PC http://127.0.0.1:8787/admin, wähle die Berechtigungen und drücke Genehmigen. Mit „Dieses Gerät merken“ verbindet sich das Handy beim nächsten Mal ohne Passwort.\n5. „Hosts im WLAN finden“ findet PocketHarness-PCs in deinem lokalen Netzwerk. Für Zugriff außerhalb des Heim-WLANs installiere Tailscale auf PC und Handy (kostenlos).',
  'Scan QR code': 'QR-Code scannen',
  'Searching…': 'Suche…',
  'Find hosts on Wi-Fi': 'Hosts im WLAN finden',
  'Forget the QR code': 'QR-Code vergessen',
  'Found on this network ({0})': 'In diesem Netzwerk gefunden ({0})',
  'Save to Quick connect': 'In Schnellverbindung speichern',
  'Quick connect': 'Schnellverbindung',
  'Add host': 'Host hinzufügen',
  'No saved hosts yet. Type an address above and tap “Add host”.':
      'Noch keine gespeicherten Hosts. Gib oben eine Adresse ein und tippe auf „Host hinzufügen“.',
  'Remove from quick connect': 'Aus Schnellverbindung entfernen',
  'Saved hosts will appear here. Add the PC address you connect to most often for one-tap access.':
      'Gespeicherte Hosts erscheinen hier. Füge die PC-Adresse hinzu, mit der du dich am häufigsten verbindest, für Zugriff mit einem Tipp.',
  'Enter the IP address or host name': 'Gib die IP-Adresse oder den Hostnamen ein',
  'Port must be a number from 1 to 65535': 'Der Port muss eine Zahl von 1 bis 65535 sein',
  'IP address or host': 'IP-Adresse oder Host',
  'Name (optional)': 'Name (optional)',
  'Home PC': 'Heim-PC',
  'Port': 'Port',
  'Enter the PC address (IP and port), e.g. 100.64.0.10:8787':
      'Gib die PC-Adresse ein (IP und Port), z. B. 100.64.0.10:8787',
  'Enter a valid address, e.g. 100.64.0.10:8787':
      'Gib eine gültige Adresse ein, z. B. 100.64.0.10:8787',
  'Enter the remote-control password': 'Gib das Fernsteuerungspasswort ein',
  'No PocketHarness PCs found on this Wi-Fi. Check that the phone and the PC are on the same network and the gateway is running.':
      'Keine PocketHarness-PCs in diesem WLAN gefunden. Prüfe, ob Handy und PC im selben Netzwerk sind und das Gateway läuft.',
  'Saved “{0}” to Quick connect': '„{0}“ in Schnellverbindung gespeichert',
  '{0} saved hosts': '{0} gespeicherte Hosts',
  '{0} saved host': '{0} gespeicherter Host',
  'Your AI agent harness in your pocket': 'Dein KI-Agent-Harness für die Hosentasche',
  'The PC does not remember this device yet. Enter the remote-control password set on the PC to send an access request.':
      'Der PC kennt dieses Gerät noch nicht. Gib das am PC festgelegte Fernsteuerungspasswort ein, um eine Zugriffsanfrage zu senden.',
  'Pairing code {0} from the QR will be used instead of the password':
      'Kopplungscode {0} aus dem QR-Code wird statt des Passworts verwendet',
  'Address from the QR code': 'Adresse aus dem QR-Code',
  'Address from the QR code ({0})': 'Adresse aus dem QR-Code ({0})',

  // ---- access pending ----
  'Access denied on the PC.': 'Zugriff am PC verweigert.',
  'The request expired after 5 minutes. Try again.': 'Die Anfrage ist nach 5 Minuten abgelaufen. Versuche es erneut.',
  'The request is no longer valid (the bridge may have restarted). Try again.':
      'Die Anfrage ist nicht mehr gültig (das Gateway wurde evtl. neu gestartet). Versuche es erneut.',
  'Waiting for approval on the PC': 'Warte auf Genehmigung am PC',
  'Device: {0} · bridge: {1}': 'Gerät: {0} · Gateway: {1}',
  'Approve this request on the PC': 'Genehmige diese Anfrage am PC',
  '1. Open http://127.0.0.1:8787/admin in a browser on the PC running the PocketHarness gateway.\n2. In “Access requests” choose permissions for this device: View, Control, Model (and Admin if needed).\n3. Tick “Remember this device” (stays approved until revoked) and press Approve.':
      '1. Öffne http://127.0.0.1:8787/admin in einem Browser am PC mit dem PocketHarness-Gateway.\n2. Wähle unter „Zugriffsanfragen“ die Berechtigungen für dieses Gerät: Ansehen, Steuern, Modell (und Admin bei Bedarf).\n3. Hake „Dieses Gerät merken“ an (bleibt bis zum Widerruf genehmigt) und drücke Genehmigen.',
  'Waiting… request expires in {0}': 'Warte… Anfrage läuft ab in {0}',
  'Connection lost, retrying: {0}': 'Verbindung verloren, neuer Versuch: {0}',
  'Request ID: {0}': 'Anfrage-ID: {0}',

  // ---- QR scanner ----
  'This is not a PocketHarness pairing QR code': 'Das ist kein PocketHarness-Kopplungs-QR-Code',
  'Scan pairing QR': 'Kopplungs-QR scannen',
  'Torch': 'Taschenlampe',
  'Switch camera': 'Kamera wechseln',
  'Camera permission is needed to scan the QR code. Allow the camera in Android settings, or type the PC address manually.':
      'Zum Scannen des QR-Codes wird die Kameraberechtigung benötigt. Erlaube die Kamera in den Android-Einstellungen oder gib die PC-Adresse manuell ein.',
  'The camera is not available on this device. Type the PC address manually.':
      'Die Kamera ist auf diesem Gerät nicht verfügbar. Gib die PC-Adresse manuell ein.',
  'Enter address manually': 'Adresse manuell eingeben',
  'Point the camera at the QR code on the PC pairing page (http://127.0.0.1:8787/pair)':
      'Richte die Kamera auf den QR-Code auf der PC-Kopplungsseite (http://127.0.0.1:8787/pair)',

  // ---- home / projects / sessions ----
  'Remote control was stopped on the PC. Tap Connect to sign in again.':
      'Die Fernsteuerung wurde am PC beendet. Tippe auf Verbinden, um dich erneut anzumelden.',
  'Remote control was stopped on the PC. Tap Reconnect to sign in again.':
      'Die Fernsteuerung wurde am PC beendet. Tippe auf Neu verbinden, um dich erneut anzumelden.',
  'The PC still does not let this device in. If access was revoked on the PC, tap “Change connection” and request it again with the password.':
      'Der PC lässt dieses Gerät noch nicht herein. Falls der Zugriff am PC widerrufen wurde, tippe auf „Verbindung ändern“ und fordere ihn mit dem Passwort erneut an.',
  'The PC still does not let this device in. Wait for the PC to release it (✕ Keep) and tap Reconnect again. If access was revoked, go back and request it again with the password.':
      'Der PC lässt dieses Gerät noch nicht herein. Warte, bis es am PC freigegeben wird (✕ Keep), und tippe erneut auf Neu verbinden. Wurde der Zugriff widerrufen, gehe zurück und fordere ihn mit dem Passwort erneut an.',
  'Cannot reconnect: {0}': 'Neu verbinden fehlgeschlagen: {0}',
  'Could not create a new chat': 'Neuer Chat konnte nicht erstellt werden',
  'The new chat was created, but it is not in the list yet':
      'Der neue Chat wurde erstellt, ist aber noch nicht in der Liste',
  'New chat': 'Neuer Chat',
  'New Chat': 'Neuer Chat',
  'Projects': 'Projekte',
  'No projects yet': 'Noch keine Projekte',
  'Chats': 'Chats',
  'No chats yet': 'Noch keine Chats',
  'Disconnected on the PC': 'Am PC getrennt',
  'Cannot reach the bridge': 'Gateway nicht erreichbar',
  'Change connection': 'Verbindung ändern',
  'Update available: v{0}': 'Update verfügbar: v{0}',
  'Update available: v{0} (you have {1})': 'Update verfügbar: v{0} (du hast {1})',
  'Hide sub-sessions': 'Untersitzungen ausblenden',
  'Sub-sessions ({0})': 'Untersitzungen ({0})',
  'No Project': 'Kein Projekt',
  'PC admin': 'PC-Admin',
  'Connection': 'Verbindung',

  // ---- session screen ----
  'Could not load older messages: {0}': 'Ältere Nachrichten konnten nicht geladen werden: {0}',
  'This device is not allowed to send tasks': 'Dieses Gerät darf keine Aufgaben senden',
  '{0} is open in Bionic on the PC — finish the choices there':
      '{0} ist in Bionic am PC geöffnet — schließe die Auswahl dort ab',
  '{0} is ready in the Bionic composer on the PC — finish and send it there':
      '{0} ist im Bionic-Eingabefeld am PC vorbereitet — schließe es dort ab und sende es',
  'Renamed this chat to “{0}”': 'Chat umbenannt in „{0}“',
  'Rename requested': 'Umbenennung angefordert',
  '{0}: command sent to Bionic': '{0}: Befehl an Bionic gesendet',
  'Could not run the command': 'Der Befehl konnte nicht ausgeführt werden',
  'Add a {0} after {1} — e.g. {2} Project notes':
      'Füge {0} nach {1} hinzu — z. B. {2} Projektnotizen',
  'Pick a command from the list above': 'Wähle einen Befehl aus der Liste oben',
  'Added to send queue': 'Zur Sendewarteschlange hinzugefügt',
  'Could not send the message': 'Nachricht konnte nicht gesendet werden',
  'This device is not allowed to manage the queue': 'Dieses Gerät darf die Warteschlange nicht verwalten',
  'Sent, but a copy is still in the queue — remove it manually.':
      'Gesendet, aber eine Kopie ist noch in der Warteschlange — entferne sie manuell.',
  'Could not update the queue': 'Warteschlange konnte nicht aktualisiert werden',
  'Send now?': 'Jetzt senden?',
  'This stops the current turn and sends this queued message right away. The rest of the queue stays queued.':
      'Dadurch wird der laufende Zug gestoppt und diese Nachricht sofort gesendet. Der Rest der Warteschlange bleibt in der Warteschlange.',
  'Stop and send': 'Stoppen und senden',
  'Edit queued message': 'Wartende Nachricht bearbeiten',
  'Message text': 'Nachrichtentext',
  'This device is not allowed to send attachments': 'Dieses Gerät darf keine Anhänge senden',
  'Up to {0} attachments per message': 'Bis zu {0} Anhänge pro Nachricht',
  'Speech recognition is not available on this device. Enable Google speech services or use the keyboard.':
      'Spracherkennung ist auf diesem Gerät nicht verfügbar. Aktiviere die Google-Sprachdienste oder nutze die Tastatur.',
  'Speech recognition is not available on this device':
      'Spracherkennung ist auf diesem Gerät nicht verfügbar',
  'Voice input error: {0}': 'Spracheingabe-Fehler: {0}',
  'Auto-compact: on at {0} tokens': 'Auto-compact: an bei {0} Tokens',
  'Auto-compact: off': 'Auto-compact: aus',
  'This device is not allowed to change shell command settings':
      'Dieses Gerät darf die Shell-Befehlseinstellungen nicht ändern',
  'Shell mode: {0}': 'Shell-Modus: {0}',
  'Could not change the shell mode': 'Shell-Modus konnte nicht geändert werden',
  'Could not stop the session': 'Sitzung konnte nicht gestoppt werden',
  'Could not submit the answer': 'Antwort konnte nicht gesendet werden',
  'Your answer': 'Deine Antwort',
  'Tell the agent what to do instead…': 'Sag dem Agenten, was er stattdessen tun soll…',
  'This device is not allowed to change the model': 'Dieses Gerät darf das Modell nicht ändern',
  'Approval needed in another chat: {0}': 'Genehmigung in einem anderen Chat nötig: {0}',
  'Approval needed in another chat': 'Genehmigung in einem anderen Chat nötig',
  'Remote control offline — {0}': 'Fernsteuerung offline — {0}',
  'Remote control is not available for this harness':
      'Fernsteuerung ist für dieses Harness nicht verfügbar',
  'Send a follow-up message': 'Folgenachricht senden',
  'Ask the agent to do something': 'Bitte den Agenten, etwas zu tun',
  'Disconnected — remote control was stopped on the PC.':
      'Getrennt — die Fernsteuerung wurde am PC beendet.',
  'View only — this device is not allowed to send tasks or answer approvals':
      'Nur Ansicht — dieses Gerät darf keine Aufgaben senden und keine Genehmigungen beantworten',
  'Reconnecting…': 'Verbinde neu…',
  'Reconnected': 'Neu verbunden',
  'This session has no messages yet': 'Diese Sitzung hat noch keine Nachrichten',
  'Loading…': 'Laden…',
  'Load older messages': 'Ältere Nachrichten laden',
  '{0} new message': '{0} neue Nachricht',
  '{0} new messages': '{0} neue Nachrichten',
  'Jump to latest': 'Zum Neuesten springen',
  'The agent is waiting for your approval': 'Der Agent wartet auf deine Genehmigung',
  '{0} queued': '{0} in der Warteschlange',
  '{0} entries': '{0} Einträge',
  'Live updates': 'Live-Updates',
  'Polling': 'Abfrage',
  'Session': 'Sitzung',

  // ---- native notifications ----
  'Disconnected from {0}': 'Getrennt von {0}',
  'Remote control was stopped on the PC. Tap to open PocketHarness and reconnect.':
      'Die Fernsteuerung wurde am PC beendet. Tippe, um PocketHarness zu öffnen und dich neu zu verbinden.',
  'Agent error': 'Agentenfehler',
  'Agent stopped': 'Agent gestoppt',
  'Connected to {0}': 'Verbunden mit {0}',
  ' · approval needed': ' · Genehmigung nötig',
  ' · agent is working': ' · Agent arbeitet',
  'Approval not sent': 'Genehmigung nicht gesendet',
  'This approval needs a typed answer — open the chat.':
      'Diese Genehmigung braucht eine getippte Antwort — öffne den Chat.',
  'Open PocketHarness to answer the approval.': 'Öffne PocketHarness, um die Genehmigung zu beantworten.',

  // ---- composer / queue ----
  'Approval request': 'Genehmigungsanfrage',
  'Answer on the PC — this device is not allowed to answer.':
      'Antworte am PC — dieses Gerät darf nicht antworten.',
  'Open the harness on the PC to answer this request.':
      'Öffne das Harness am PC, um diese Anfrage zu beantworten.',
  'Attach files': 'Dateien anhängen',
  'Stop dictation': 'Diktat stoppen',
  'Dictate a message': 'Nachricht diktieren',
  'Add to send queue': 'Zur Sendewarteschlange hinzufügen',
  'Uploading…': 'Hochladen…',
  'Model': 'Modell',
  'Queued · {0}': 'Warteschlange · {0}',
  'Sent after the current turn': 'Wird nach dem laufenden Zug gesendet',
  '(attachments only)': '(nur Anhänge)',
  '(empty)': '(leer)',
  'Steering': 'Steuerung',
  'Scheduled': 'Geplant',
  'Send now': 'Jetzt senden',
  'Cancel steering': 'Steuerung abbrechen',
  'Steer after tools': 'Nach Tools steuern',
  'Edit from the PC (message has attachments)': 'Am PC bearbeiten (Nachricht hat Anhänge)',
  'Remove from queue': 'Aus Warteschlange entfernen',

  // ---- transcript / tool blocks ----
  'Worked': 'Gearbeitet',
  'Worked for {0}': 'Gearbeitet: {0}',
  'Called {0} tool': '{0} Tool aufgerufen',
  'Called {0} tools': '{0} Tools aufgerufen',
  'read {0} file': '{0} Datei gelesen',
  'read {0} files': '{0} Dateien gelesen',
  'edited {0} file': '{0} Datei bearbeitet',
  'edited {0} files': '{0} Dateien bearbeitet',
  'Reasoned': 'Nachgedacht',
  'Interrupted': 'Unterbrochen',
  'failed': 'fehlgeschlagen',
  'Image unavailable': 'Bild nicht verfügbar',
  'Waiting for result…': 'Warte auf Ergebnis…',
  'Showing {0}k of {1}k characters': '{0}k von {1}k Zeichen angezeigt',
  '(no output)': '(keine Ausgabe)',
  'Waiting for an answer on the PC': 'Warte auf Antwort am PC',
  'Sub-session': 'Untersitzung',

  // ---- attachments ----
  'Could not load the user storage': 'Benutzerspeicher konnte nicht geladen werden',
  'Could not list the folder on the PC': 'Ordner am PC konnte nicht aufgelistet werden',
  'Upload to user storage': 'In Benutzerspeicher hochladen',
  'Could not open the file picker': 'Dateiauswahl konnte nicht geöffnet werden',
  '{0}: the file is empty': '{0}: Die Datei ist leer',
  '{0}: larger than 25 MB': '{0}: größer als 25 MB',
  '{0}: upload failed': '{0}: Hochladen fehlgeschlagen',
  'Could not delete the file from the user storage': 'Datei konnte nicht aus dem Benutzerspeicher gelöscht werden',
  '{0} of {1}': '{0} von {1}',
  'User storage': 'Benutzerspeicher',
  'Host storage': 'Host-Speicher',
  'Upload from this phone': 'Von diesem Handy hochladen',
  'Files stay on the PC for a week and can be attached to any task.':
      'Dateien bleiben eine Woche auf dem PC und können an jede Aufgabe angehängt werden.',
  'User storage is empty': 'Der Benutzerspeicher ist leer',
  'Upload a file from this phone — it will be attached to your next message and kept here.':
      'Lade eine Datei von diesem Handy hoch — sie wird an deine nächste Nachricht angehängt und hier aufbewahrt.',
  'Delete from storage': 'Aus Speicher löschen',
  'Up one folder': 'Eine Ebene höher',
  'Home': 'Start',
  'Folder': 'Ordner',
  'This folder is empty': 'Dieser Ordner ist leer',
  'Pick another folder on the left or go up.': 'Wähle links einen anderen Ordner oder gehe nach oben.',
  'Showing the first 500 entries — open a subfolder to see the rest.':
      'Die ersten 500 Einträge werden angezeigt — öffne einen Unterordner, um den Rest zu sehen.',
  'Attachments are off for this device': 'Anhänge sind für dieses Gerät aus',
  'File access is a separate permission on the PC:\n• User files — upload from this phone and attach those files\n• Host files — browse folders on the PC and attach files from there\n\nOn the PC open http://127.0.0.1:8787/admin, find this device and tick the permissions you need. They apply immediately.':
      'Dateizugriff ist eine eigene Berechtigung am PC:\n• Benutzerdateien — von diesem Handy hochladen und diese Dateien anhängen\n• Host-Dateien — Ordner am PC durchsuchen und Dateien von dort anhängen\n\nÖffne am PC http://127.0.0.1:8787/admin, finde dieses Gerät und hake die benötigten Berechtigungen an. Sie gelten sofort.',

  // ---- auto-compact ----
  'Enter {0}–{1} tokens': 'Gib {0}–{1} Tokens ein',
  'Auto-compact': 'Auto-compact',
  'Send /compact automatically when the context grows too large':
      '/compact automatisch senden, wenn der Kontext zu groß wird',
  'Auto-compact for this session': 'Auto-compact für diese Sitzung',
  'Runs /compact for this chat only, when the agent is idle.':
      'Führt /compact nur für diesen Chat aus, wenn der Agent untätig ist.',
  'Context limit (tokens)': 'Kontextlimit (Tokens)',
  'When the context reaches this many tokens, PocketHarness sends /compact to this chat.':
      'Erreicht der Kontext diese Anzahl Tokens, sendet PocketHarness /compact an diesen Chat.',
  'When the context reaches this many tokens, PocketHarness sends /compact to this chat. Now: {0} tokens.':
      'Erreicht der Kontext diese Anzahl Tokens, sendet PocketHarness /compact an diesen Chat. Jetzt: {0} Tokens.',

  // ---- limits / billing ----
  '{0}% remaining': '{0}% übrig',
  'Could not load the usage limits': 'Nutzungslimits konnten nicht geladen werden',
  'The usage limits come from the PC gateway (view permission).':
      'Die Nutzungslimits kommen vom PC-Gateway (Berechtigung Ansehen).',
  'No usage limits for this harness': 'Keine Nutzungslimits für dieses Harness',
  'This harness does not report a plan or weekly limits.':
      'Dieses Harness meldet keinen Tarif und keine Wochenlimits.',
  'No billing data yet': 'Noch keine Abrechnungsdaten',
  'The harness has not cached the account usage. Open Billing once in the harness on the PC, then refresh.':
      'Das Harness hat die Kontonutzung noch nicht zwischengespeichert. Öffne die Abrechnung einmal im Harness am PC und aktualisiere dann.',
  'Billing': 'Abrechnung',
  'Your plan': 'Dein Tarif',
  'Usage limit': 'Nutzungslimit',
  'Updated {0}': 'Aktualisiert {0}',
  'Billing account': 'Abrechnungskonto',
  'Cloud inference requests are billed to your account.':
      'Cloud-Inferenz-Anfragen werden über dein Konto abgerechnet.',
  '5-hour usage limit': '5-Stunden-Limit',
  'Weekly usage limit': 'Wochenlimit',
  'Resets {0}': 'Zurücksetzung {0}',
  'Organization': 'Organisation',
  'Personal': 'Persönlich',

  // ---- model sheet / shell modes / slash panel ----
  'Could not load the model list': 'Modellliste konnte nicht geladen werden',
  'Could not load the model list: {0}': 'Modellliste konnte nicht geladen werden: {0}',
  'Could not switch the model': 'Modell konnte nicht gewechselt werden',
  'Could not change reasoning': 'Denkstufe konnte nicht geändert werden',
  'Refresh models': 'Modelle aktualisieren',
  'Filter models': 'Modelle filtern',
  'REASONING': 'DENKEN',
  'No model list available': 'Keine Modellliste verfügbar',
  'No models match': 'Keine passenden Modelle',
  'Max': 'Max.',
  'High': 'Hoch',
  'Medium': 'Mittel',
  'Low': 'Niedrig',
  'Minimal': 'Minimal',
  'Off': 'Aus',
  "Don't allow shell commands": 'Shell-Befehle nicht erlauben',
  'Ask every time': 'Jedes Mal fragen',
  'Get asked to review each command': 'Jeden Befehl zur Prüfung vorlegen',
  'Auto Review': 'Auto-Prüfung',
  'Agent reviews commands for you': 'Der Agent prüft Befehle für dich',
  'Allow all': 'Alle erlauben',
  'Allow the agent to run any command': 'Dem Agenten erlauben, jeden Befehl auszuführen',
  'Command approval settings': 'Einstellungen für Befehlsfreigaben',
  'How the agent may run shell commands in this chat':
      'Wie der Agent in diesem Chat Shell-Befehle ausführen darf',
  'Loading commands…': 'Befehle werden geladen…',
  'Opens in the harness on the PC': 'Öffnet sich im Harness am PC',
  'Type a {0} and tap Send — e.g. {1} Project notes':
      'Gib {0} ein und tippe auf Senden — z. B. {1} Projektnotizen',
  'Tap Send to rename this chat to “{0}”':
      'Tippe auf Senden, um diesen Chat in „{0}“ umzubenennen',
  'Opens {0} in the harness on the PC — tap Send to open it there':
      'Öffnet {0} im Harness am PC — tippe auf Senden, um es dort zu öffnen',
  'Tap Send to run this command in the harness (it is not sent to the model)':
      'Tippe auf Senden, um diesen Befehl im Harness auszuführen (er geht nicht an das Modell)',

  // ---- menu drawer / connection details ----
  'Disconnect from {0}?\n\nThis device is remembered on the PC, so you can reconnect without a password. “Revoke access” also removes this device on the PC: next time you will need the remote-control password and approval.':
      'Von {0} trennen?\n\nDieses Gerät ist am PC gespeichert, du kannst dich also ohne Passwort neu verbinden. „Zugriff widerrufen“ entfernt dieses Gerät auch am PC: Beim nächsten Mal brauchst du das Fernsteuerungspasswort und eine Genehmigung.',
  'Revoke access': 'Zugriff widerrufen',
  'Could not revoke access on the PC: {0}': 'Zugriff konnte am PC nicht widerrufen werden: {0}',
  'Paired device': 'Gekoppeltes Gerät',
  'View': 'Ansehen',
  'Control': 'Steuern',
  'Admin': 'Admin',
  'User files': 'Benutzerdateien',
  'Host files': 'Host-Dateien',
  'No permissions': 'Keine Berechtigungen',
  'Bridge': 'Gateway',
  'PC': 'PC',
  'Device': 'Gerät',
  'Access': 'Zugriff',
  'Connection & access': 'Verbindung & Zugriff',
  'Change host / add host': 'Host wechseln / hinzufügen',
  'Auto-reconnect after Stop: on': 'Automatisch neu verbinden nach Stopp: an',
  'Auto-reconnect after Stop: off': 'Automatisch neu verbinden nach Stopp: aus',
  'QUICK CONNECT': 'SCHNELLVERBINDUNG',
  'Saved hosts appear here for one-tap switching. Open the connect screen to add one.':
      'Gespeicherte Hosts erscheinen hier für den Wechsel mit einem Tipp. Öffne den Verbindungsbildschirm, um einen hinzuzufügen.',
  'Usage limits': 'Nutzungslimits',
  'Plan and weekly limits': 'Tarif und Wochenlimits',
  'PocketHarness {0} is available': 'PocketHarness {0} ist verfügbar',
  'PocketHarness {0} is available · you have {1}': 'PocketHarness {0} ist verfügbar · du hast {1}',

  // ---- settings ----
  'Notifications': 'Benachrichtigungen',
  'Background connection': 'Hintergrundverbindung',
  'Auto-reconnect after Stop on the PC': 'Automatisch neu verbinden nach Stopp am PC',
  'Off: after the PC stops remote control and keeps this device remembered (✕), PocketHarness stays disconnected until you tap Reconnect. On: it signs back in by itself when the PC lets it.':
      'Aus: Nachdem der PC die Fernsteuerung beendet und dieses Gerät gespeichert hat (✕), bleibt PocketHarness getrennt, bis du auf Neu verbinden tippst. An: Es meldet sich von selbst wieder an, sobald der PC es zulässt.',
  'Agent notifications': 'Agenten-Benachrichtigungen',
  'Local alerts on this phone: the agent is working, needs approval, finished or failed.':
      'Lokale Hinweise auf diesem Handy: Der Agent arbeitet, braucht eine Genehmigung, ist fertig oder fehlgeschlagen.',
  'Agent is working': 'Agent arbeitet',
  'Shown while a turn runs in the background, with a Stop button.':
      'Wird angezeigt, während ein Zug im Hintergrund läuft, mit Stopp-Button.',
  'Approval needed': 'Genehmigung nötig',
  'The approval choices (Approve / Deny) become notification buttons.':
      'Die Genehmigungsoptionen (Genehmigen / Ablehnen) werden zu Buttons in der Benachrichtigung.',
  'Agent finished': 'Agent fertig',
  'Finished, stopped or hit an error. Tap the alert to open the chat.':
      'Fertig, gestoppt oder Fehler. Tippe auf den Hinweis, um den Chat zu öffnen.',
  'Only when the app is in the background': 'Nur wenn die App im Hintergrund ist',
  'Off: alerts also arrive while you are looking at PocketHarness.':
      'Aus: Hinweise kommen auch, während du PocketHarness gerade ansiehst.',
  'Keep the connection alive in the background': 'Verbindung im Hintergrund aufrechterhalten',
  'Android shows an ongoing "Connected to <PC>" notification (low importance) and keeps live updates and alerts coming while the app is not on screen. Off: the connection may pause when you leave the app.':
      'Android zeigt eine dauerhafte Benachrichtigung „Verbunden mit <PC>“ (geringe Wichtigkeit) und hält Live-Updates und Hinweise am Laufen, während die App nicht auf dem Bildschirm ist. Aus: Die Verbindung kann pausieren, wenn du die App verlässt.',
  'System notifications are allowed': 'Systembenachrichtigungen sind erlaubt',
  'Android blocks notifications for PocketHarness, so alerts cannot appear yet.':
      'Android blockiert Benachrichtigungen für PocketHarness, daher können noch keine Hinweise erscheinen.',
  'Notifications work — alerts from your agent will appear here.':
      'Benachrichtigungen funktionieren — Hinweise von deinem Agenten erscheinen hier.',

  // ---- update dialog / updater ----
  'Checking for updates…': 'Suche nach Updates…',
  'You have the latest version ({0})': 'Du hast die neueste Version ({0})',
  'PocketHarness {0} is available. You have {1}.': 'PocketHarness {0} ist verfügbar. Du hast {1}.',
  'Download size: {0}': 'Downloadgröße: {0}',
  'This release has no APK attached. Open GitHub Releases to download it manually.':
      'Diesem Release ist keine APK angehängt. Öffne GitHub Releases, um sie manuell herunterzuladen.',
  "What's new": 'Neues',
  'Allow app installs': 'App-Installationen erlauben',
  'Android needs your permission to install updates for PocketHarness. Open the settings, enable "Allow from this source", come back and tap Update again — the APK is already downloaded.':
      'Android braucht deine Erlaubnis, um Updates für PocketHarness zu installieren. Öffne die Einstellungen, aktiviere „Aus dieser Quelle zulassen“, komm zurück und tippe erneut auf Aktualisieren — die APK ist bereits heruntergeladen.',
  'Open settings': 'Einstellungen öffnen',
  'Download failed. Check the connection and try again.':
      'Download fehlgeschlagen. Prüfe die Verbindung und versuche es erneut.',
  '{0} downloaded': '{0} heruntergeladen',
  'Downloading {0}': 'Lade {0} herunter',
  'Update check failed. Check the internet connection.':
      'Updateprüfung fehlgeschlagen. Prüfe die Internetverbindung.',
  'Update server did not respond. Check the internet connection.':
      'Der Update-Server hat nicht geantwortet. Prüfe die Internetverbindung.',
  'No internet connection to check for updates.':
      'Keine Internetverbindung für die Updateprüfung.',
  'Update check failed: {0}': 'Updateprüfung fehlgeschlagen: {0}',
  'GitHub rate limit reached. Try again in a few minutes.':
      'GitHub-Ratenlimit erreicht. Versuche es in ein paar Minuten erneut.',
  'Update check failed (HTTP {0}).': 'Updateprüfung fehlgeschlagen (HTTP {0}).',
  'Unexpected response from the update server.': 'Unerwartete Antwort vom Update-Server.',
  'This release has no APK attached.': 'Diesem Release ist keine APK angehängt.',
  'The release APK link is not valid.': 'Der APK-Link des Releases ist ungültig.',
  'Download server did not respond.': 'Der Download-Server hat nicht geantwortet.',
  'No internet connection to download the update.':
      'Keine Internetverbindung zum Herunterladen des Updates.',
  'Download failed: {0}': 'Download fehlgeschlagen: {0}',
  'Download failed (HTTP {0}).': 'Download fehlgeschlagen (HTTP {0}).',
  'Download cancelled.': 'Download abgebrochen.',
  'Download interrupted. Check the connection and try again.':
      'Download unterbrochen. Prüfe die Verbindung und versuche es erneut.',
  'The downloaded file is incomplete. Try again.':
      'Die heruntergeladene Datei ist unvollständig. Versuche es erneut.',
  'Could not save the update file.': 'Die Update-Datei konnte nicht gespeichert werden.',

  // ---- voice problems ----
  'Microphone is still not allowed. Enable it in the app settings.':
      'Das Mikrofon ist immer noch nicht erlaubt. Aktiviere es in den App-Einstellungen.',
  'Microphone permission is off': 'Mikrofonberechtigung ist aus',
  'PocketHarness is not allowed to use the microphone right now. Allow Microphone for PocketHarness and tap the mic button again.':
      'PocketHarness darf das Mikrofon gerade nicht verwenden. Erlaube PocketHarness das Mikrofon und tippe erneut auf die Mikrofontaste.',
  'Allow microphone': 'Mikrofon erlauben',
  'App settings': 'App-Einstellungen',
  'Microphone is blocked by the system': 'Mikrofon wird vom System blockiert',
  'The permission is granted, but the system privacy switch (AppOps) still blocks the microphone for PocketHarness. Open the app settings and allow Microphone there; on Xiaomi/MIUI also check Privacy protection → Microphone access.':
      'Die Berechtigung ist erteilt, aber der System-Datenschutzschalter (AppOps) blockiert das Mikrofon für PocketHarness weiterhin. Öffne die App-Einstellungen und erlaube das Mikrofon dort; prüfe bei Xiaomi/MIUI auch Datenschutz → Mikrofonzugriff.',
  'Voice input settings': 'Spracheingabe-Einstellungen',
  'Speech recognition is set up wrongly': 'Spracherkennung ist falsch eingerichtet',
  "PocketHarness is selected as the phone's speech recognition service, but it is not one. Choose another recognizer — for example Google speech services — in Voice input settings.":
      'PocketHarness ist als Spracherkennungsdienst des Handys ausgewählt, ist aber keiner. Wähle in den Spracheingabe-Einstellungen einen anderen Erkenner — z. B. Google-Sprachdienste.',
  'Speech service has no microphone permission': 'Der Spracherkennungsdienst hat keine Mikrofonberechtigung',
  'PocketHarness has the microphone, but the phone\'s recognition service “{0}” is denied its own Microphone permission, so it refuses every request. Allow Microphone for it, or switch to another recognizer (for example Google speech services) in Voice input settings.':
      'PocketHarness hat das Mikrofon, aber dem Erkennungsdienst „{0}“ fehlt die eigene Mikrofonberechtigung, daher lehnt er jede Anfrage ab. Erlaube das Mikrofon für ihn oder wechsle in den Spracheingabe-Einstellungen zu einem anderen Erkenner (z. B. Google-Sprachdienste).',
  'PocketHarness has the microphone, but the phone\'s recognition service “{0}” ({1}) is denied its own Microphone permission, so it refuses every request. Allow Microphone for it, or switch to another recognizer (for example Google speech services) in Voice input settings.':
      'PocketHarness hat das Mikrofon, aber dem Erkennungsdienst „{0}“ ({1}) fehlt die eigene Mikrofonberechtigung, daher lehnt er jede Anfrage ab. Erlaube das Mikrofon für ihn oder wechsle in den Spracheingabe-Einstellungen zu einem anderen Erkenner (z. B. Google-Sprachdienste).',
  'Allow microphone for {0}': 'Mikrofon erlauben für {0}',
  'No speech recognition service': 'Kein Spracherkennungsdienst',
  'The phone has no speech recognition service selected. Install or enable Google speech services, then pick it in Voice input settings.':
      'Auf dem Handy ist kein Spracherkennungsdienst ausgewählt. Installiere oder aktiviere Google-Sprachdienste und wähle sie in den Spracheingabe-Einstellungen aus.',
  'Voice input was refused': 'Spracheingabe wurde abgelehnt',
  'The recognition service “{0}” refused the microphone (error_permission). Grant Microphone access to it, or switch to another recognizer — for example Google speech services — in Voice input settings.':
      'Der Erkennungsdienst „{0}“ hat das Mikrofon abgelehnt (error_permission). Erteile ihm Mikrofonzugriff oder wechsle in den Spracheingabe-Einstellungen zu einem anderen Erkenner — z. B. Google-Sprachdienste.',
  '{0} settings': '{0}-Einstellungen',

  // ---- control errors ----
  'Something went wrong': 'Etwas ist schiefgelaufen',
  'This chat is not in the harness sidebar. Sub-sessions and hidden chats can only be controlled from the PC.':
      'Dieser Chat ist nicht in der Seitenleiste des Harness. Untersitzungen und versteckte Chats können nur am PC gesteuert werden.',
  'The harness did not switch to this chat. Try again.': 'Das Harness hat nicht zu diesem Chat gewechselt. Versuche es erneut.',
  'The harness switched chats while sending. Try again.': 'Das Harness hat während des Sendens den Chat gewechselt. Versuche es erneut.',
  'Could not type into the harness composer. Try again.': 'Konnte nicht in das Eingabefeld des Harness tippen. Versuche es erneut.',
  'The Send button is not available right now.': 'Die Schaltfläche Senden ist gerade nicht verfügbar.',
  'Could not open the model picker in the harness.': 'Die Modellauswahl im Harness konnte nicht geöffnet werden.',
  'Could not open the reasoning menu in the harness.': 'Das Denkstufen-Menü im Harness konnte nicht geöffnet werden.',
  'This model is not available in the harness.': 'Dieses Modell ist im Harness nicht verfügbar.',
  'This reasoning level is not available for the selected model.': 'Diese Denkstufe ist für das gewählte Modell nicht verfügbar.',
  'This approval is no longer pending.': 'Diese Genehmigung ist nicht mehr offen.',
  'The approval choice was not found in the harness.': 'Die Genehmigungsoption wurde im Harness nicht gefunden.',
  'The session is not running.': 'Die Sitzung läuft nicht.',
  'Could not find the New Chat button in the harness.': 'Die Schaltfläche Neuer Chat wurde im Harness nicht gefunden.',
  'The harness did not open a new chat. Try again.': 'Das Harness hat keinen neuen Chat geöffnet. Versuche es erneut.',
  'Remote control is not available.': 'Fernsteuerung ist nicht verfügbar.',
  'The harness composer is not ready. Try again.': 'Das Eingabefeld des Harness ist nicht bereit. Versuche es erneut.',
  'Session id is missing.': 'Sitzungs-ID fehlt.',
  'This harness does not support this action.': 'Dieses Harness unterstützt diese Aktion nicht.',
  'The harness on the PC is not reachable.': 'Das Harness am PC ist nicht erreichbar.',
  'The session is still working. Wait for it to finish or stop it first.': 'Die Sitzung arbeitet noch. Warte, bis sie fertig ist, oder stoppe sie zuerst.',
  'The session started working again. Try Send now once more.': 'Die Sitzung hat wieder angefangen zu arbeiten. Tippe noch einmal auf Jetzt senden.',
  'This queued message is no longer in the queue.': 'Diese Nachricht ist nicht mehr in der Warteschlange.',
  'Queued message id is missing.': 'Die ID der Warteschlangennachricht fehlt.',
  'The message text is empty.': 'Der Nachrichtentext ist leer.',
  'Messages with attachments can only be removed from the queue; edit or send them from the PC.':
      'Nachrichten mit Anhängen können nur aus der Warteschlange entfernt werden; bearbeite oder sende sie am PC.',
  'Could not find that queued message in the harness. Refresh and try again.':
      'Diese Warteschlangennachricht wurde im Harness nicht gefunden. Aktualisiere und versuche es erneut.',
  'The harness did not remove the queued message in time. Try again.':
      'Das Harness hat die Nachricht nicht rechtzeitig aus der Warteschlange entfernt. Versuche es erneut.',
  'Unknown shell-command policy.': 'Unbekannte Shell-Befehlsrichtlinie.',
  'The current turn did not stop in time. Try again.': 'Der laufende Zug hat nicht rechtzeitig gestoppt. Versuche es erneut.',
  'This command is not supported by the harness.': 'Dieser Befehl wird vom Harness nicht unterstützt.',
  'The harness menu does not have this command right now.': 'Das Menü des Harness enthält diesen Befehl gerade nicht.',
  'Could not open the command menu in the harness. Try again.':
      'Das Befehlsmenü im Harness konnte nicht geöffnet werden. Versuche es erneut.',
  'The harness did not run the command. Try again.': 'Das Harness hat den Befehl nicht ausgeführt. Versuche es erneut.',
  'This command does not take any text after it.': 'Dieser Befehl nimmt keinen Text danach an.',
  'Could not fill the rename dialog in the harness. Try again.':
      'Der Umbenennen-Dialog im Harness konnte nicht ausgefüllt werden. Versuche es erneut.',
  'An attached file is no longer available. Attach it again.': 'Eine angehängte Datei ist nicht mehr verfügbar. Hänge sie erneut an.',
  'Too many attachments for one message (max 8).': 'Zu viele Anhänge für eine Nachricht (max. 8).',
  'Attachments are too large (max 30 MB per message).': 'Anhänge sind zu groß (max. 30 MB pro Nachricht).',
  'The file is too large (max 25 MB).': 'Die Datei ist zu groß (max. 25 MB).',
  'The file is no longer on the PC. Pick it again from host storage.':
      'Die Datei ist nicht mehr am PC. Wähle sie erneut aus dem Host-Speicher.',
  'That path on the PC is a folder, not a file.': 'Dieser Pfad am PC ist ein Ordner, keine Datei.',
  'The file on the PC is larger than 25 MB.': 'Die Datei am PC ist größer als 25 MB.',
  'The PC could not read that file.': 'Der PC konnte diese Datei nicht lesen.',
  'The PC denied access to that folder.': 'Der PC hat den Zugriff auf diesen Ordner verweigert.',
  'That path is outside the folders shared from the PC.': 'Dieser Pfad liegt außerhalb der vom PC freigegebenen Ordner.',
  'No host folders are shared on the PC.': 'Am PC sind keine Host-Ordner freigegeben.',
  'Pick a file on the PC first.': 'Wähle zuerst eine Datei am PC aus.',
  'Pick a model first.': 'Wähle zuerst ein Modell.',
  'The CLI harness command failed. Check the gateway log on the PC.':
      'Der CLI-Harness-Befehl ist fehlgeschlagen. Prüfe das Gateway-Log am PC.',
  'The CLI harness command timed out.': 'Zeitüberschreitung beim CLI-Harness-Befehl.',
  'No CLI command is configured on the PC gateway (--cli-command).':
      'Am PC-Gateway ist kein CLI-Befehl konfiguriert (--cli-command).',
  'The OpenAI-compatible server rejected the request (check the API key on the PC).':
      'Der OpenAI-kompatible Server hat die Anfrage abgelehnt (prüfe den API-Schlüssel am PC).',
  'Remote control is offline. The harness must be running with its control interface enabled (for Bionic: --remote-debugging-port=9222, see scripts/start-bionic-debug.cmd).':
      'Fernsteuerung ist offline. Das Harness muss mit aktivierter Steuerungsschnittstelle laufen (für Bionic: --remote-debugging-port=9222, siehe scripts/start-bionic-debug.cmd).',
};
