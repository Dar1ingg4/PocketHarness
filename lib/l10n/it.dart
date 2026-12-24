// Italian (it) UI strings.
// Keys are the English source texts; {0}, {1} are placeholders filled at runtime.
const Map<String, String> l10nIt = {
  // ---- shared / common ----
  'Cancel': 'Annulla',
  'Close': 'Chiudi',
  'Save': 'Salva',
  'Retry': 'Riprova',
  'Refresh': 'Aggiorna',
  'Back': 'Indietro',
  'Menu': 'Menu',
  'Connect': 'Connetti',
  'Reconnect': 'Riconnetti',
  'Update': 'Aggiorna',
  'Dismiss': 'Chiudi',
  'Submit': 'Invia',
  'Send': 'Invia',
  'Stop': 'Ferma',
  'Remove': 'Rimuovi',
  'Settings': 'Impostazioni',
  'Language': 'Lingua',
  'System': 'Sistema',
  'Test': 'Prova',
  'Allow': 'Consenti',
  'Later': 'Più tardi',
  'Disconnect': 'Disconnetti',
  'Copied': 'Copiato',
  'Update available': 'Aggiornamento disponibile',
  'Check for updates': 'Controlla aggiornamenti',
  'now': 'ora',
  'Jan': 'gen',
  'Feb': 'feb',
  'Mar': 'mar',
  'Apr': 'apr',
  'May': 'mag',
  'Jun': 'giu',
  'Jul': 'lug',
  'Aug': 'ago',
  'Sep': 'set',
  'Oct': 'ott',
  'Nov': 'nov',
  'Dec': 'dic',

  // ---- connection / auth ----
  'Server did not respond': 'Il server non ha risposto',
  'Cannot reach bridge ({0})': 'Gateway non raggiungibile ({0})',
  'TLS handshake failed': 'Handshake TLS non riuscito',
  'HTTP error: {0}': 'Errore HTTP: {0}',
  'Access denied: remote control was stopped on the PC or the token is invalid':
      'Accesso negato: il controllo remoto è stato fermato sul PC o il token non è valido',
  'Not enough permissions for this action': 'Permessi insufficienti per questa azione',
  'Bridge error {0}': 'Errore del gateway {0}',
  'Unexpected response from bridge': 'Risposta inattesa dal gateway',
  'Could not reach the PC ({0})': 'Impossibile raggiungere il PC ({0})',
  'No remote-control password is set on the PC yet. On the PC open http://127.0.0.1:8787/admin (or run: node bridge/bridge.mjs --set-password).':
      'Sul PC non è ancora impostata una password di controllo remoto. Sul PC apri http://127.0.0.1:8787/admin (oppure esegui: node bridge/bridge.mjs --set-password).',
  'Wrong password': 'Password errata',
  'The pairing code is wrong or expired. Show a fresh QR code on the PC.':
      'Il codice di abbinamento è errato o scaduto. Mostra un nuovo codice QR sul PC.',
  'Too many wrong attempts. Try again in a few minutes.':
      'Troppi tentativi errati. Riprova tra qualche minuto.',
  'Could not request access ({0})': 'Impossibile richiedere l’accesso ({0})',
  'Could not revoke access on the PC': 'Impossibile revocare l’accesso sul PC',
  'Upload timed out': 'Tempo scaduto per il caricamento',
  'The file is too large (max 25 MB)': 'Il file è troppo grande (max 25 MB)',
  'This harness does not support attachments': 'Questo harness non supporta gli allegati',
  'This device is not allowed to upload files (the "User files" permission is off)':
      'Questo dispositivo non può caricare file (il permesso «File utente» è disattivato)',
  'Upload failed ({0})': 'Caricamento non riuscito ({0})',

  // ---- connect screen ----
  'PC address': 'Indirizzo del PC',
  'IP or host:port — no http:// needed.': 'IP o host:porta — senza http://.',
  'Remote-control password': 'Password di controllo remoto',
  'set on the PC': 'impostata sul PC',
  'Show password': 'Mostra password',
  'Hide password': 'Nascondi password',
  'Device name': 'Nome del dispositivo',
  'Shown on the PC in the approval request': 'Mostrato sul PC nella richiesta di accesso',
  'Request access': 'Richiedi accesso',
  'How access works': 'Come funziona l’accesso',
  '1. Enter the PC address and tap Connect — or tap Scan QR code and scan the pairing QR shown on the PC (http://127.0.0.1:8787/pair). The QR carries a one-time code that works instead of the password.\n2. If the PC remembers this device, you are in — no password needed.\n3. Otherwise enter the remote-control password (set on the PC: node bridge/bridge.mjs --set-password).\n4. On the PC open http://127.0.0.1:8787/admin, choose permissions and press Approve. With “Remember this device” ticked the phone connects without a password next time.\n5. Find hosts on Wi-Fi discovers PocketHarness PCs in your local network. For access outside home Wi-Fi install Tailscale on the PC and phone (free).':
      '1. Inserisci l’indirizzo del PC e tocca Connetti — oppure tocca Scansiona codice QR e inquadra il QR di abbinamento mostrato sul PC (http://127.0.0.1:8787/pair). Il QR contiene un codice monouso che sostituisce la password.\n2. Se il PC ricorda questo dispositivo, entri subito — nessuna password richiesta.\n3. Altrimenti inserisci la password di controllo remoto (impostata sul PC: node bridge/bridge.mjs --set-password).\n4. Sul PC apri http://127.0.0.1:8787/admin, scegli i permessi e premi Approva. Con «Ricorda questo dispositivo» spuntato, il telefono si collegherà senza password la volta successiva.\n5. Trova host sul Wi-Fi scopre i PC PocketHarness nella rete locale. Per l’accesso fuori dal Wi-Fi di casa installa Tailscale su PC e telefono (gratis).',
  'Scan QR code': 'Scansiona codice QR',
  'Searching…': 'Ricerca…',
  'Find hosts on Wi-Fi': 'Trova host sul Wi-Fi',
  'Forget the QR code': 'Dimentica il codice QR',
  'Found on this network ({0})': 'Trovati su questa rete ({0})',
  'Save to Quick connect': 'Salva in Connessione rapida',
  'Quick connect': 'Connessione rapida',
  'Add host': 'Aggiungi host',
  'No saved hosts yet. Type an address above and tap “Add host”.':
      'Nessun host salvato. Inserisci un indirizzo sopra e tocca «Aggiungi host».',
  'Remove from quick connect': 'Rimuovi da connessione rapida',
  'Saved hosts will appear here. Add the PC address you connect to most often for one-tap access.':
      'Gli host salvati appariranno qui. Aggiungi l’indirizzo del PC a cui ti colleghi più spesso per l’accesso con un tocco.',
  'Enter the IP address or host name': 'Inserisci l’indirizzo IP o il nome host',
  'Port must be a number from 1 to 65535': 'La porta deve essere un numero da 1 a 65535',
  'IP address or host': 'Indirizzo IP o host',
  'Name (optional)': 'Nome (facoltativo)',
  'Home PC': 'PC di casa',
  'Port': 'Porta',
  'Enter the PC address (IP and port), e.g. 100.64.0.10:8787':
      'Inserisci l’indirizzo del PC (IP e porta), ad es. 100.64.0.10:8787',
  'Enter a valid address, e.g. 100.64.0.10:8787':
      'Inserisci un indirizzo valido, ad es. 100.64.0.10:8787',
  'Enter the remote-control password': 'Inserisci la password di controllo remoto',
  'No PocketHarness PCs found on this Wi-Fi. Check that the phone and the PC are on the same network and the gateway is running.':
      'Nessun PC PocketHarness trovato su questo Wi-Fi. Verifica che telefono e PC siano sulla stessa rete e che il gateway sia in esecuzione.',
  'Saved “{0}” to Quick connect': '«{0}» salvato in Connessione rapida',
  '{0} saved hosts': '{0} host salvati',
  '{0} saved host': '{0} host salvato',
  'Your AI agent harness in your pocket': 'Il tuo harness per agenti IA in tasca',
  'The PC does not remember this device yet. Enter the remote-control password set on the PC to send an access request.':
      'Il PC non ricorda ancora questo dispositivo. Inserisci la password di controllo remoto impostata sul PC per inviare una richiesta di accesso.',
  'Pairing code {0} from the QR will be used instead of the password':
      'Il codice di abbinamento {0} dal QR verrà usato al posto della password',
  'Address from the QR code': 'Indirizzo dal codice QR',
  'Address from the QR code ({0})': 'Indirizzo dal codice QR ({0})',

  // ---- access pending ----
  'Access denied on the PC.': 'Accesso negato sul PC.',
  'The request expired after 5 minutes. Try again.':
      'La richiesta è scaduta dopo 5 minuti. Riprova.',
  'The request is no longer valid (the bridge may have restarted). Try again.':
      'La richiesta non è più valida (il gateway potrebbe essersi riavviato). Riprova.',
  'Waiting for approval on the PC': 'In attesa di approvazione sul PC',
  'Device: {0} · bridge: {1}': 'Dispositivo: {0} · gateway: {1}',
  'Approve this request on the PC': 'Approva questa richiesta sul PC',
  '1. Open http://127.0.0.1:8787/admin in a browser on the PC running the PocketHarness gateway.\n2. In “Access requests” choose permissions for this device: View, Control, Model (and Admin if needed).\n3. Tick “Remember this device” (stays approved until revoked) and press Approve.':
      '1. Apri http://127.0.0.1:8787/admin in un browser sul PC che esegue il gateway PocketHarness.\n2. In «Richieste di accesso» scegli i permessi per questo dispositivo: Visualizza, Controlla, Modello (e Admin se serve).\n3. Spunta «Ricorda questo dispositivo» (resta approvato fino alla revoca) e premi Approva.',
  'Waiting… request expires in {0}': 'In attesa… la richiesta scade tra {0}',
  'Connection lost, retrying: {0}': 'Connessione persa, nuovo tentativo: {0}',
  'Request ID: {0}': 'ID richiesta: {0}',

  // ---- QR scanner ----
  'This is not a PocketHarness pairing QR code':
      'Questo non è un codice QR di abbinamento PocketHarness',
  'Scan pairing QR': 'Scansiona QR di abbinamento',
  'Torch': 'Torcia',
  'Switch camera': 'Cambia fotocamera',
  'Camera permission is needed to scan the QR code. Allow the camera in Android settings, or type the PC address manually.':
      'Per scansionare il codice QR serve il permesso fotocamera. Consenti la fotocamera nelle impostazioni Android oppure inserisci manualmente l’indirizzo del PC.',
  'The camera is not available on this device. Type the PC address manually.':
      'La fotocamera non è disponibile su questo dispositivo. Inserisci manualmente l’indirizzo del PC.',
  'Enter address manually': 'Inserisci indirizzo manualmente',
  'Point the camera at the QR code on the PC pairing page (http://127.0.0.1:8787/pair)':
      'Inquadra con la fotocamera il codice QR nella pagina di abbinamento del PC (http://127.0.0.1:8787/pair)',

  // ---- home / projects / sessions ----
  'Remote control was stopped on the PC. Tap Connect to sign in again.':
      'Il controllo remoto è stato fermato sul PC. Tocca Connetti per accedere di nuovo.',
  'Remote control was stopped on the PC. Tap Reconnect to sign in again.':
      'Il controllo remoto è stato fermato sul PC. Tocca Riconnetti per accedere di nuovo.',
  'The PC still does not let this device in. If access was revoked on the PC, tap “Change connection” and request it again with the password.':
      'Il PC non lascia ancora entrare questo dispositivo. Se l’accesso è stato revocato sul PC, tocca «Cambia connessione» e richiedilo di nuovo con la password.',
  'The PC still does not let this device in. Wait for the PC to release it (✕ Keep) and tap Reconnect again. If access was revoked, go back and request it again with the password.':
      'Il PC non lascia ancora entrare questo dispositivo. Attendi che il PC lo rilasci (✕ Mantieni) e tocca di nuovo Riconnetti. Se l’accesso è stato revocato, torna indietro e richiedilo con la password.',
  'Cannot reconnect: {0}': 'Impossibile riconnettersi: {0}',
  'Could not create a new chat': 'Impossibile creare una nuova chat',
  'The new chat was created, but it is not in the list yet':
      'La nuova chat è stata creata, ma non è ancora nella lista',
  'New chat': 'Nuova chat',
  'New Chat': 'Nuova chat',
  'Projects': 'Progetti',
  'No projects yet': 'Ancora nessun progetto',
  'Chats': 'Chat',
  'No chats yet': 'Ancora nessuna chat',
  'Disconnected on the PC': 'Disconnesso sul PC',
  'Cannot reach the bridge': 'Gateway non raggiungibile',
  'Change connection': 'Cambia connessione',
  'Update available: v{0}': 'Aggiornamento disponibile: v{0}',
  'Update available: v{0} (you have {1})': 'Aggiornamento disponibile: v{0} (hai {1})',
  'Hide sub-sessions': 'Nascondi sotto-sessioni',
  'Sub-sessions ({0})': 'Sotto-sessioni ({0})',
  'No Project': 'Nessun progetto',
  'PC admin': 'Admin PC',
  'Connection': 'Connessione',

  // ---- session screen ----
  'Could not load older messages: {0}': 'Impossibile caricare i messaggi più vecchi: {0}',
  'This device is not allowed to send tasks': 'Questo dispositivo non può inviare attività',
  '{0} is open in Bionic on the PC — finish the choices there':
      '{0} è aperto in Bionic sul PC — completa le scelte lì',
  '{0} is ready in the Bionic composer on the PC — finish and send it there':
      '{0} è pronto nel composer Bionic sul PC — completa e invialo lì',
  'Renamed this chat to “{0}”': 'Chat rinominata in «{0}»',
  'Rename requested': 'Rinomina richiesta',
  '{0}: command sent to Bionic': '{0}: comando inviato a Bionic',
  'Could not run the command': 'Impossibile eseguire il comando',
  'Add a {0} after {1} — e.g. {2} Project notes':
      'Aggiungi {0} dopo {1} — ad es. {2} Note del progetto',
  'Pick a command from the list above': 'Scegli un comando dalla lista sopra',
  'Added to send queue': 'Aggiunto alla coda di invio',
  'Could not send the message': 'Impossibile inviare il messaggio',
  'This device is not allowed to manage the queue': 'Questo dispositivo non può gestire la coda',
  'Sent, but a copy is still in the queue — remove it manually.':
      'Inviato, ma una copia è ancora in coda — rimuovila manualmente.',
  'Could not update the queue': 'Impossibile aggiornare la coda',
  'Send now?': 'Inviare ora?',
  'This stops the current turn and sends this queued message right away. The rest of the queue stays queued.':
      'Questo ferma il turno attuale e invia subito questo messaggio in coda. Il resto della coda rimane in attesa.',
  'Stop and send': 'Ferma e invia',
  'Edit queued message': 'Modifica messaggio in coda',
  'Message text': 'Testo del messaggio',
  'This device is not allowed to send attachments': 'Questo dispositivo non può inviare allegati',
  'Up to {0} attachments per message': 'Fino a {0} allegati per messaggio',
  'Speech recognition is not available on this device. Enable Google speech services or use the keyboard.':
      'Il riconoscimento vocale non è disponibile su questo dispositivo. Attiva i servizi vocali Google o usa la tastiera.',
  'Speech recognition is not available on this device':
      'Il riconoscimento vocale non è disponibile su questo dispositivo',
  'Voice input error: {0}': 'Errore di input vocale: {0}',
  'Auto-compact: on at {0} tokens': 'Auto-compact: attivo a {0} token',
  'Auto-compact: off': 'Auto-compact: disattivato',
  'This device is not allowed to change shell command settings':
      'Questo dispositivo non può modificare le impostazioni dei comandi shell',
  'Shell mode: {0}': 'Modalità shell: {0}',
  'Could not change the shell mode': 'Impossibile cambiare la modalità shell',
  'Could not stop the session': 'Impossibile fermare la sessione',
  'Could not submit the answer': 'Impossibile inviare la risposta',
  'Your answer': 'La tua risposta',
  'Tell the agent what to do instead…': 'Di’ all’agente cosa fare invece…',
  'This device is not allowed to change the model':
      'Questo dispositivo non può cambiare il modello',
  'Approval needed in another chat: {0}': 'Approvazione necessaria in un’altra chat: {0}',
  'Approval needed in another chat': 'Approvazione necessaria in un’altra chat',
  'Remote control offline — {0}': 'Controllo remoto offline — {0}',
  'Remote control is not available for this harness':
      'Il controllo remoto non è disponibile per questo harness',
  'Send a follow-up message': 'Invia un messaggio di follow-up',
  'Ask the agent to do something': 'Chiedi all’agente di fare qualcosa',
  'Disconnected — remote control was stopped on the PC.':
      'Disconnesso — il controllo remoto è stato fermato sul PC.',
  'View only — this device is not allowed to send tasks or answer approvals':
      'Solo visualizzazione — questo dispositivo non può inviare attività né rispondere alle approvazioni',
  'Reconnecting…': 'Riconnessione…',
  'Reconnected': 'Riconnesso',
  'This session has no messages yet': 'Questa sessione non ha ancora messaggi',
  'Loading…': 'Caricamento…',
  'Load older messages': 'Carica messaggi più vecchi',
  '{0} new message': '{0} nuovo messaggio',
  '{0} new messages': '{0} nuovi messaggi',
  'Jump to latest': 'Vai al più recente',
  'The agent is waiting for your approval': 'L’agente attende la tua approvazione',
  '{0} queued': '{0} in coda',
  '{0} entries': '{0} voci',
  'Live updates': 'Aggiornamenti live',
  'Polling': 'Polling',
  'Session': 'Sessione',

  // ---- native notifications ----
  'Disconnected from {0}': 'Disconnesso da {0}',
  'Remote control was stopped on the PC. Tap to open PocketHarness and reconnect.':
      'Il controllo remoto è stato fermato sul PC. Tocca per aprire PocketHarness e riconnetterti.',
  'Agent error': 'Errore dell’agente',
  'Agent stopped': 'Agente fermato',
  'Connected to {0}': 'Connesso a {0}',
  ' · approval needed': ' · approvazione necessaria',
  ' · agent is working': ' · l’agente sta lavorando',
  'Approval not sent': 'Approvazione non inviata',
  'This approval needs a typed answer — open the chat.':
      'Questa approvazione richiede una risposta scritta — apri la chat.',
  'Open PocketHarness to answer the approval.':
      'Apri PocketHarness per rispondere all’approvazione.',

  // ---- composer / queue ----
  'Approval request': 'Richiesta di approvazione',
  'Answer on the PC — this device is not allowed to answer.':
      'Rispondi sul PC — questo dispositivo non può rispondere.',
  'Open the harness on the PC to answer this request.':
      'Apri l’harness sul PC per rispondere a questa richiesta.',
  'Attach files': 'Allega file',
  'Stop dictation': 'Ferma dettatura',
  'Dictate a message': 'Detta un messaggio',
  'Add to send queue': 'Aggiungi alla coda di invio',
  'Uploading…': 'Caricamento…',
  'Model': 'Modello',
  'Queued · {0}': 'In coda · {0}',
  'Sent after the current turn': 'Inviato dopo il turno attuale',
  '(attachments only)': '(solo allegati)',
  '(empty)': '(vuoto)',
  'Steering': 'Guida',
  'Scheduled': 'Pianificato',
  'Send now': 'Invia ora',
  'Cancel steering': 'Annulla guida',
  'Steer after tools': 'Guida dopo gli strumenti',
  'Edit from the PC (message has attachments)': 'Modifica dal PC (il messaggio ha allegati)',
  'Remove from queue': 'Rimuovi dalla coda',

  // ---- transcript / tool blocks ----
  'Worked': 'Ha lavorato',
  'Worked for {0}': 'Ha lavorato per {0}',
  'Called {0} tool': '{0} strumento chiamato',
  'Called {0} tools': '{0} strumenti chiamati',
  'read {0} file': '{0} file letto',
  'read {0} files': '{0} file letti',
  'edited {0} file': '{0} file modificato',
  'edited {0} files': '{0} file modificati',
  'Reasoned': 'Ha ragionato',
  'Interrupted': 'Interrotto',
  'failed': 'non riuscito',
  'Image unavailable': 'Immagine non disponibile',
  'Waiting for result…': 'In attesa del risultato…',
  'Showing {0}k of {1}k characters': '{0}k di {1}k caratteri mostrati',
  '(no output)': '(nessun output)',
  'Waiting for an answer on the PC': 'In attesa di una risposta sul PC',
  'Sub-session': 'Sotto-sessione',

  // ---- attachments ----
  'Could not load the user storage': 'Impossibile caricare lo spazio utente',
  'Could not list the folder on the PC': 'Impossibile elencare la cartella sul PC',
  'Upload to user storage': 'Carica nello spazio utente',
  'Could not open the file picker': 'Impossibile aprire il selettore file',
  '{0}: the file is empty': '{0}: il file è vuoto',
  '{0}: larger than 25 MB': '{0}: più di 25 MB',
  '{0}: upload failed': '{0}: caricamento non riuscito',
  'Could not delete the file from the user storage':
      'Impossibile eliminare il file dallo spazio utente',
  '{0} of {1}': '{0} di {1}',
  'User storage': 'Spazio utente',
  'Host storage': 'Spazio dell’host',
  'Upload from this phone': 'Carica da questo telefono',
  'Files stay on the PC for a week and can be attached to any task.':
      'I file restano sul PC per una settimana e possono essere allegati a qualsiasi attività.',
  'User storage is empty': 'Lo spazio utente è vuoto',
  'Upload a file from this phone — it will be attached to your next message and kept here.':
      'Carica un file da questo telefono — sarà allegato al tuo prossimo messaggio e conservato qui.',
  'Delete from storage': 'Elimina dallo spazio',
  'Up one folder': 'Cartella superiore',
  'Home': 'Home',
  'Folder': 'Cartella',
  'This folder is empty': 'Questa cartella è vuota',
  'Pick another folder on the left or go up.':
      'Scegli un’altra cartella a sinistra o sali di un livello.',
  'Showing the first 500 entries — open a subfolder to see the rest.':
      'Mostrati i primi 500 elementi — apri una sottocartella per vedere il resto.',
  'Attachments are off for this device': 'Gli allegati sono disattivati per questo dispositivo',
  'File access is a separate permission on the PC:\n• User files — upload from this phone and attach those files\n• Host files — browse folders on the PC and attach files from there\n\nOn the PC open http://127.0.0.1:8787/admin, find this device and tick the permissions you need. They apply immediately.':
      'L’accesso ai file è un permesso separato sul PC:\n• File utente — carica da questo telefono e allega quei file\n• File dell’host — sfoglia le cartelle sul PC e allega file da lì\n\nSul PC apri http://127.0.0.1:8787/admin, trova questo dispositivo e spunta i permessi necessari. Hanno effetto immediato.',

  // ---- auto-compact ----
  'Enter {0}–{1} tokens': 'Inserisci {0}–{1} token',
  'Auto-compact': 'Auto-compact',
  'Send /compact automatically when the context grows too large':
      'Invia /compact automaticamente quando il contesto diventa troppo grande',
  'Auto-compact for this session': 'Auto-compact per questa sessione',
  'Runs /compact for this chat only, when the agent is idle.':
      'Esegue /compact solo per questa chat, quando l’agente è inattivo.',
  'Context limit (tokens)': 'Limite di contesto (token)',
  'When the context reaches this many tokens, PocketHarness sends /compact to this chat.':
      'Quando il contesto raggiunge questo numero di token, PocketHarness invia /compact a questa chat.',
  'When the context reaches this many tokens, PocketHarness sends /compact to this chat. Now: {0} tokens.':
      'Quando il contesto raggiunge questo numero di token, PocketHarness invia /compact a questa chat. Ora: {0} token.',

  // ---- limits / billing ----
  '{0}% remaining': '{0}% rimanente',
  'Could not load the usage limits': 'Impossibile caricare i limiti di utilizzo',
  'The usage limits come from the PC gateway (view permission).':
      'I limiti di utilizzo provengono dal gateway del PC (permesso Visualizza).',
  'No usage limits for this harness': 'Nessun limite di utilizzo per questo harness',
  'This harness does not report a plan or weekly limits.':
      'Questo harness non riporta un piano né limiti settimanali.',
  'No billing data yet': 'Ancora nessun dato di fatturazione',
  'The harness has not cached the account usage. Open Billing once in the harness on the PC, then refresh.':
      'L’harness non ha ancora memorizzato l’utilizzo dell’account. Apri Fatturazione una volta nell’harness sul PC, poi aggiorna.',
  'Billing': 'Fatturazione',
  'Your plan': 'Il tuo piano',
  'Usage limit': 'Limite di utilizzo',
  'Updated {0}': 'Aggiornato {0}',
  'Billing account': 'Account di fatturazione',
  'Cloud inference requests are billed to your account.':
      'Le richieste di inferenza cloud vengono addebitate sul tuo account.',
  '5-hour usage limit': 'Limite di 5 ore',
  'Weekly usage limit': 'Limite settimanale',
  'Resets {0}': 'Reimpostazione {0}',
  'Organization': 'Organizzazione',
  'Personal': 'Personale',

  // ---- model sheet / shell modes / slash panel ----
  'Could not load the model list': 'Impossibile caricare la lista dei modelli',
  'Could not load the model list: {0}': 'Impossibile caricare la lista dei modelli: {0}',
  'Could not switch the model': 'Impossibile cambiare modello',
  'Could not change reasoning': 'Impossibile cambiare ragionamento',
  'Refresh models': 'Aggiorna modelli',
  'Filter models': 'Filtra modelli',
  'REASONING': 'RAGIONAMENTO',
  'No model list available': 'Nessuna lista di modelli disponibile',
  'No models match': 'Nessun modello corrisponde',
  'Max': 'Max',
  'High': 'Alto',
  'Medium': 'Medio',
  'Low': 'Basso',
  'Minimal': 'Minimo',
  'Off': 'Off',
  'Don\'t allow shell commands': 'Non consentire comandi shell',
  'Ask every time': 'Chiedi ogni volta',
  'Get asked to review each command': 'Ricevi richiesta di revisione per ogni comando',
  'Auto Review': 'Revisione auto',
  'Agent reviews commands for you': 'L’agente rivede i comandi per te',
  'Allow all': 'Consenti tutto',
  'Allow the agent to run any command': 'Consenti all’agente di eseguire qualsiasi comando',
  'Command approval settings': 'Impostazioni di approvazione dei comandi',
  'How the agent may run shell commands in this chat':
      'Come l’agente può eseguire comandi shell in questa chat',
  'Loading commands…': 'Caricamento comandi…',
  'Opens in the harness on the PC': 'Si apre nell’harness sul PC',
  'Type a {0} and tap Send — e.g. {1} Project notes':
      'Inserisci {0} e tocca Invia — ad es. {1} Note del progetto',
  'Tap Send to rename this chat to “{0}”': 'Tocca Invia per rinominare questa chat in «{0}»',
  'Opens {0} in the harness on the PC — tap Send to open it there':
      'Apre {0} nell’harness sul PC — tocca Invia per aprirlo lì',
  'Tap Send to run this command in the harness (it is not sent to the model)':
      'Tocca Invia per eseguire questo comando nell’harness (non viene inviato al modello)',

  // ---- menu drawer / connection details ----
  'Disconnect from {0}?\n\nThis device is remembered on the PC, so you can reconnect without a password. “Revoke access” also removes this device on the PC: next time you will need the remote-control password and approval.':
      'Disconnettersi da {0}?\n\nQuesto dispositivo è memorizzato sul PC, quindi puoi riconnetterti senza password. «Revoca accesso» rimuove questo dispositivo anche sul PC: la prossima volta serviranno la password di controllo remoto e l’approvazione.',
  'Revoke access': 'Revoca accesso',
  'Could not revoke access on the PC: {0}': 'Impossibile revocare l’accesso sul PC: {0}',
  'Paired device': 'Dispositivo abbinato',
  'View': 'Visualizza',
  'Control': 'Controlla',
  'Admin': 'Admin',
  'User files': 'File utente',
  'Host files': 'File dell’host',
  'No permissions': 'Nessun permesso',
  'Bridge': 'Gateway',
  'PC': 'PC',
  'Device': 'Dispositivo',
  'Access': 'Accesso',
  'Connection & access': 'Connessione e accesso',
  'Change host / add host': 'Cambia host / aggiungi host',
  'Auto-reconnect after Stop: on': 'Riconnessione automatica dopo Stop: attiva',
  'Auto-reconnect after Stop: off': 'Riconnessione automatica dopo Stop: disattivata',
  'QUICK CONNECT': 'CONNESSIONE RAPIDA',
  'Saved hosts appear here for one-tap switching. Open the connect screen to add one.':
      'Gli host salvati appaiono qui per passare con un tocco. Apri la schermata di connessione per aggiungerne uno.',
  'Usage limits': 'Limiti di utilizzo',
  'Plan and weekly limits': 'Piano e limiti settimanali',
  'PocketHarness {0} is available': 'PocketHarness {0} è disponibile',
  'PocketHarness {0} is available · you have {1}': 'PocketHarness {0} è disponibile · hai {1}',

  // ---- settings ----
  'Notifications': 'Notifiche',
  'Background connection': 'Connessione in background',
  'Auto-reconnect after Stop on the PC': 'Riconnessione automatica dopo Stop sul PC',
  'Off: after the PC stops remote control and keeps this device remembered (✕), PocketHarness stays disconnected until you tap Reconnect. On: it signs back in by itself when the PC lets it.':
      'Disattivata: dopo che il PC ha fermato il controllo remoto e ha mantenuto memorizzato questo dispositivo (✕), PocketHarness resta disconnesso finché non tocchi Riconnetti. Attiva: si ricollega da solo quando il PC lo consente.',
  'Agent notifications': 'Notifiche dell’agente',
  'Local alerts on this phone: the agent is working, needs approval, finished or failed.':
      'Avvisi locali su questo telefono: l’agente sta lavorando, ha bisogno di approvazione, ha finito o ha fallito.',
  'Agent is working': 'L’agente sta lavorando',
  'Shown while a turn runs in the background, with a Stop button.':
      'Mostrato mentre un turno è in esecuzione in background, con un pulsante Ferma.',
  'Approval needed': 'Approvazione necessaria',
  'The approval choices (Approve / Deny) become notification buttons.':
      'Le scelte di approvazione (Approva / Rifiuta) diventano pulsanti di notifica.',
  'Agent finished': 'Agente terminato',
  'Finished, stopped or hit an error. Tap the alert to open the chat.':
      'Terminato, fermato o errore. Tocca l’avviso per aprire la chat.',
  'Only when the app is in the background': 'Solo quando l’app è in background',
  'Off: alerts also arrive while you are looking at PocketHarness.':
      'Disattivato: gli avvisi arrivano anche mentre guardi PocketHarness.',
  'Keep the connection alive in the background': 'Mantieni la connessione attiva in background',
  'Android shows an ongoing "Connected to <PC>" notification (low importance) and keeps live updates and alerts coming while the app is not on screen. Off: the connection may pause when you leave the app.':
      'Android mostra una notifica fissa «Connesso a <PC>» (importanza bassa) e mantiene aggiornamenti live e avvisi mentre l’app non è sullo schermo. Disattivato: la connessione può sospendersi quando lasci l’app.',
  'System notifications are allowed': 'Le notifiche di sistema sono consentite',
  'Android blocks notifications for PocketHarness, so alerts cannot appear yet.':
      'Android blocca le notifiche per PocketHarness, quindi gli avvisi non possono ancora apparire.',
  'Notifications work — alerts from your agent will appear here.':
      'Le notifiche funzionano — gli avvisi del tuo agente appariranno qui.',

  // ---- update dialog / updater ----
  'Checking for updates…': 'Ricerca aggiornamenti…',
  'You have the latest version ({0})': 'Hai l’ultima versione ({0})',
  'PocketHarness {0} is available. You have {1}.': 'PocketHarness {0} è disponibile. Hai {1}.',
  'Download size: {0}': 'Dimensione download: {0}',
  'This release has no APK attached. Open GitHub Releases to download it manually.':
      'Questa versione non ha un APK allegato. Apri GitHub Releases per scaricarla manualmente.',
  'What\'s new': 'Novità',
  'Allow app installs': 'Consenti installazione app',
  'Android needs your permission to install updates for PocketHarness. Open the settings, enable "Allow from this source", come back and tap Update again — the APK is already downloaded.':
      'Android ha bisogno del tuo permesso per installare aggiornamenti di PocketHarness. Apri le impostazioni, attiva «Consenti da questa origine», torna indietro e tocca di nuovo Aggiorna — l’APK è già scaricato.',
  'Open settings': 'Apri impostazioni',
  'Download failed. Check the connection and try again.':
      'Download non riuscito. Controlla la connessione e riprova.',
  '{0} downloaded': '{0} scaricato',
  'Downloading {0}': 'Download di {0}',
  'Update check failed. Check the internet connection.':
      'Controllo aggiornamenti non riuscito. Controlla la connessione internet.',
  'Update server did not respond. Check the internet connection.':
      'Il server di aggiornamento non ha risposto. Controlla la connessione internet.',
  'No internet connection to check for updates.':
      'Nessuna connessione internet per controllare gli aggiornamenti.',
  'Update check failed: {0}': 'Controllo aggiornamenti non riuscito: {0}',
  'GitHub rate limit reached. Try again in a few minutes.':
      'Limite di richieste GitHub raggiunto. Riprova tra qualche minuto.',
  'Update check failed (HTTP {0}).': 'Controllo aggiornamenti non riuscito (HTTP {0}).',
  'Unexpected response from the update server.': 'Risposta inattesa dal server di aggiornamento.',
  'This release has no APK attached.': 'Questa versione non ha un APK allegato.',
  'The release APK link is not valid.': 'Il link APK della versione non è valido.',
  'Download server did not respond.': 'Il server di download non ha risposto.',
  'No internet connection to download the update.':
      'Nessuna connessione internet per scaricare l’aggiornamento.',
  'Download failed: {0}': 'Download non riuscito: {0}',
  'Download failed (HTTP {0}).': 'Download non riuscito (HTTP {0}).',
  'Download cancelled.': 'Download annullato.',
  'Download interrupted. Check the connection and try again.':
      'Download interrotto. Controlla la connessione e riprova.',
  'The downloaded file is incomplete. Try again.': 'Il file scaricato è incompleto. Riprova.',
  'Could not save the update file.': 'Impossibile salvare il file di aggiornamento.',

  // ---- voice problems ----
  'Microphone is still not allowed. Enable it in the app settings.':
      'Il microfono non è ancora consentito. Attivalo nelle impostazioni dell’app.',
  'Microphone permission is off': 'Il permesso del microfono è disattivato',
  'PocketHarness is not allowed to use the microphone right now. Allow Microphone for PocketHarness and tap the mic button again.':
      'PocketHarness non può usare il microfono in questo momento. Consenti il microfono a PocketHarness e tocca di nuovo il pulsante microfono.',
  'Allow microphone': 'Consenti microfono',
  'App settings': 'Impostazioni app',
  'Microphone is blocked by the system': 'Il microfono è bloccato dal sistema',
  'The permission is granted, but the system privacy switch (AppOps) still blocks the microphone for PocketHarness. Open the app settings and allow Microphone there; on Xiaomi/MIUI also check Privacy protection → Microphone access.':
      'Il permesso è concesso, ma l’interruttore privacy di sistema (AppOps) blocca ancora il microfono per PocketHarness. Apri le impostazioni dell’app e consenti il microfono; su Xiaomi/MIUI controlla anche Protezione privacy → Accesso al microfono.',
  'Voice input settings': 'Impostazioni input vocale',
  'Speech recognition is set up wrongly': 'Riconoscimento vocale configurato male',
  'PocketHarness is selected as the phone\'s speech recognition service, but it is not one. Choose another recognizer — for example Google speech services — in Voice input settings.':
      'PocketHarness è selezionato come servizio di riconoscimento vocale del telefono, ma non lo è. Scegli un altro riconoscitore — ad esempio i servizi vocali Google — nelle impostazioni di input vocale.',
  'Speech service has no microphone permission':
      'Il servizio di riconoscimento non ha il permesso del microfono',
  'PocketHarness has the microphone, but the phone\'s recognition service “{0}” is denied its own Microphone permission, so it refuses every request. Allow Microphone for it, or switch to another recognizer (for example Google speech services) in Voice input settings.':
      'PocketHarness ha il microfono, ma il servizio di riconoscimento del telefono «{0}» non ha il proprio permesso Microfono, quindi rifiuta ogni richiesta. Consenti il microfono per esso o passa a un altro riconoscitore (ad esempio i servizi vocali Google) nelle impostazioni di input vocale.',
  'PocketHarness has the microphone, but the phone\'s recognition service “{0}” ({1}) is denied its own Microphone permission, so it refuses every request. Allow Microphone for it, or switch to another recognizer (for example Google speech services) in Voice input settings.':
      'PocketHarness ha il microfono, ma il servizio di riconoscimento del telefono «{0}» ({1}) non ha il proprio permesso Microfono, quindi rifiuta ogni richiesta. Consenti il microfono per esso o passa a un altro riconoscitore (ad esempio i servizi vocali Google) nelle impostazioni di input vocale.',
  'Allow microphone for {0}': 'Consenti microfono per {0}',
  'No speech recognition service': 'Nessun servizio di riconoscimento vocale',
  'The phone has no speech recognition service selected. Install or enable Google speech services, then pick it in Voice input settings.':
      'Nessun servizio di riconoscimento vocale selezionato sul telefono. Installa o attiva i servizi vocali Google, poi sceglilo nelle impostazioni di input vocale.',
  'Voice input was refused': 'Input vocale rifiutato',
  'The recognition service “{0}” refused the microphone (error_permission). Grant Microphone access to it, or switch to another recognizer — for example Google speech services — in Voice input settings.':
      'Il servizio di riconoscimento «{0}» ha rifiutato il microfono (error_permission). Concedigli l’accesso al microfono o passa a un altro riconoscitore — ad esempio i servizi vocali Google — nelle impostazioni di input vocale.',
  '{0} settings': 'Impostazioni {0}',

  // ---- control errors ----
  'Something went wrong': 'Qualcosa è andato storto',
  'This chat is not in the harness sidebar. Sub-sessions and hidden chats can only be controlled from the PC.':
      'Questa chat non è nella barra laterale dell’harness. Le sotto-sessioni e le chat nascoste possono essere controllate solo dal PC.',
  'The harness did not switch to this chat. Try again.':
      'L’harness non è passato a questa chat. Riprova.',
  'The harness switched chats while sending. Try again.':
      'L’harness ha cambiato chat durante l’invio. Riprova.',
  'Could not type into the harness composer. Try again.':
      'Impossibile digitare nel composer dell’harness. Riprova.',
  'The Send button is not available right now.':
      'Il pulsante Invia non è disponibile in questo momento.',
  'Could not open the model picker in the harness.':
      'Impossibile aprire il selettore modelli nell’harness.',
  'Could not open the reasoning menu in the harness.':
      'Impossibile aprire il menu del ragionamento nell’harness.',
  'This model is not available in the harness.': 'Questo modello non è disponibile nell’harness.',
  'This reasoning level is not available for the selected model.':
      'Questo livello di ragionamento non è disponibile per il modello selezionato.',
  'This approval is no longer pending.': 'Questa approvazione non è più in sospeso.',
  'The approval choice was not found in the harness.':
      'La scelta di approvazione non è stata trovata nell’harness.',
  'The session is not running.': 'La sessione non è in esecuzione.',
  'Could not find the New Chat button in the harness.':
      'Pulsante Nuova chat non trovato nell’harness.',
  'The harness did not open a new chat. Try again.':
      'L’harness non ha aperto una nuova chat. Riprova.',
  'Remote control is not available.': 'Il controllo remoto non è disponibile.',
  'The harness composer is not ready. Try again.':
      'Il composer dell’harness non è pronto. Riprova.',
  'Session id is missing.': 'ID sessione mancante.',
  'This harness does not support this action.': 'Questo harness non supporta questa azione.',
  'The harness on the PC is not reachable.': 'L’harness sul PC non è raggiungibile.',
  'The session is still working. Wait for it to finish or stop it first.':
      'La sessione sta ancora lavorando. Attendi che finisca o fermala prima.',
  'The session started working again. Try Send now once more.':
      'La sessione ha ripreso a lavorare. Tocca di nuovo Invia ora.',
  'This queued message is no longer in the queue.': 'Questo messaggio in coda non è più in coda.',
  'Queued message id is missing.': 'ID del messaggio in coda mancante.',
  'The message text is empty.': 'Il testo del messaggio è vuoto.',
  'Messages with attachments can only be removed from the queue; edit or send them from the PC.':
      'I messaggi con allegati possono solo essere rimossi dalla coda; modificali o inviali dal PC.',
  'Could not find that queued message in the harness. Refresh and try again.':
      'Impossibile trovare quel messaggio in coda nell’harness. Aggiorna e riprova.',
  'The harness did not remove the queued message in time. Try again.':
      'L’harness non ha rimosso il messaggio in coda in tempo. Riprova.',
  'Unknown shell-command policy.': 'Criterio dei comandi shell sconosciuto.',
  'The current turn did not stop in time. Try again.':
      'Il turno attuale non si è fermato in tempo. Riprova.',
  'This command is not supported by the harness.': 'Questo comando non è supportato dall’harness.',
  'The harness menu does not have this command right now.':
      'Il menu dell’harness non ha questo comando in questo momento.',
  'Could not open the command menu in the harness. Try again.':
      'Impossibile aprire il menu dei comandi nell’harness. Riprova.',
  'The harness did not run the command. Try again.':
      'L’harness non ha eseguito il comando. Riprova.',
  'This command does not take any text after it.': 'Questo comando non accetta testo dopo di sé.',
  'Could not fill the rename dialog in the harness. Try again.':
      'Impossibile compilare la finestra di rinomina nell’harness. Riprova.',
  'An attached file is no longer available. Attach it again.':
      'Un file allegato non è più disponibile. Allegalo di nuovo.',
  'Too many attachments for one message (max 8).': 'Troppi allegati per un messaggio (max 8).',
  'Attachments are too large (max 30 MB per message).':
      'Gli allegati sono troppo grandi (max 30 MB per messaggio).',
  'The file is too large (max 25 MB).': 'Il file è troppo grande (max 25 MB).',
  'The file is no longer on the PC. Pick it again from host storage.':
      'Il file non è più sul PC. Selezionalo di nuovo dallo spazio dell’host.',
  'That path on the PC is a folder, not a file.':
      'Quel percorso sul PC è una cartella, non un file.',
  'The file on the PC is larger than 25 MB.': 'Il file sul PC supera i 25 MB.',
  'The PC could not read that file.': 'Il PC non ha potuto leggere quel file.',
  'The PC denied access to that folder.': 'Il PC ha negato l’accesso a quella cartella.',
  'That path is outside the folders shared from the PC.':
      'Quel percorso è fuori dalle cartelle condivise dal PC.',
  'No host folders are shared on the PC.': 'Nessuna cartella dell’host è condivisa sul PC.',
  'Pick a file on the PC first.': 'Scegli prima un file sul PC.',
  'Pick a model first.': 'Scegli prima un modello.',
  'The CLI harness command failed. Check the gateway log on the PC.':
      'Il comando CLI dell’harness non è riuscito. Controlla il log del gateway sul PC.',
  'The CLI harness command timed out.': 'Tempo scaduto per il comando CLI dell’harness.',
  'No CLI command is configured on the PC gateway (--cli-command).':
      'Nessun comando CLI configurato sul gateway del PC (--cli-command).',
  'The OpenAI-compatible server rejected the request (check the API key on the PC).':
      'Il server compatibile OpenAI ha rifiutato la richiesta (controlla la chiave API sul PC).',
  'Remote control is offline. The harness must be running with its control interface enabled (for Bionic: --remote-debugging-port=9222, see scripts/start-bionic-debug.cmd).':
      'Il controllo remoto è offline. L’harness deve essere in esecuzione con l’interfaccia di controllo abilitata (per Bionic: --remote-debugging-port=9222, vedi scripts/start-bionic-debug.cmd).',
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
  'Theme': 'Tema',
  'Light, dark, follow the phone or your own colours.': 'Chiaro, scuro, come il telefono o i tuoi colori.',
  'Light': 'Chiaro',
  'Dark': 'Scuro',
  'Custom': 'Personalizzato',
  'Customise theme': 'Personalizza tema',
  'Custom theme': 'Tema personalizzato',
  'Background': 'Sfondo',
  'Panel': 'Pannello',
  'Text colour': 'Colore del testo',
  'Messages, headings and labels. Secondary text follows automatically.': 'Messaggi, titoli ed etichette. Il testo secondario si adatta da solo.',
  'Default': 'Predefinito',
  'White': 'Bianco',
  'Soft grey': 'Grigio morbido',
  'Warm': 'Caldo',
  'Blue tint': 'Tinta blu',
  'Pink tint': 'Tinta rosa',
  'Agent reply in your colours': 'Risposta dell’agente nei tuoi colori',
  'Message…': 'Messaggio…',
  'The agent reply looks like this.': 'Così appare la risposta dell’agente.',
  'Secondary text follows the main colour.': 'Il testo secondario segue il colore principale.',
};
