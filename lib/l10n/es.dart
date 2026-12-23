// Spanish (es) UI strings.
// Keys are the English source texts; {0}, {1} are placeholders filled at runtime.
const Map<String, String> l10nEs = {
  // ---- shared / common ----
  'Cancel': 'Cancelar',
  'Close': 'Cerrar',
  'Save': 'Guardar',
  'Retry': 'Reintentar',
  'Refresh': 'Actualizar',
  'Back': 'Atrás',
  'Menu': 'Menú',
  'Connect': 'Conectar',
  'Reconnect': 'Reconectar',
  'Update': 'Actualizar',
  'Dismiss': 'Descartar',
  'Submit': 'Enviar',
  'Send': 'Enviar',
  'Stop': 'Detener',
  'Remove': 'Quitar',
  'Settings': 'Ajustes',
  'Language': 'Idioma',
  'System': 'Sistema',
  'Test': 'Probar',
  'Allow': 'Permitir',
  'Later': 'Más tarde',
  'Disconnect': 'Desconectar',
  'Copied': 'Copiado',
  'Update available': 'Actualización disponible',
  'Check for updates': 'Buscar actualizaciones',
  'now': 'ahora mismo',
  'Jan': 'ene',
  'Feb': 'feb',
  'Mar': 'mar',
  'Apr': 'abr',
  'May': 'may',
  'Jun': 'jun',
  'Jul': 'jul',
  'Aug': 'ago',
  'Sep': 'sep',
  'Oct': 'oct',
  'Nov': 'nov',
  'Dec': 'dic',

  // ---- connection / auth ----
  'Server did not respond': 'El servidor no respondió',
  'Cannot reach bridge ({0})': 'No se puede contactar con la pasarela ({0})',
  'TLS handshake failed': 'Error en el protocolo TLS',
  'HTTP error: {0}': 'Error HTTP: {0}',
  'Access denied: remote control was stopped on the PC or the token is invalid':
      'Acceso denegado: el control remoto se detuvo en el PC o el token no es válido',
  'Not enough permissions for this action': 'No hay permisos suficientes para esta acción',
  'Bridge error {0}': 'Error de la pasarela {0}',
  'Unexpected response from bridge': 'Respuesta inesperada de la pasarela',
  'Could not reach the PC ({0})': 'No se pudo contactar con el PC ({0})',
  'No remote-control password is set on the PC yet. On the PC open http://127.0.0.1:8787/admin (or run: node bridge/bridge.mjs --set-password).':
      'Todavía no hay contraseña de control remoto configurada en el PC. Abre en el PC http://127.0.0.1:8787/admin (o ejecuta: node bridge/bridge.mjs --set-password).',
  'Wrong password': 'Contraseña incorrecta',
  'The pairing code is wrong or expired. Show a fresh QR code on the PC.':
      'El código de emparejamiento es incorrecto o ha caducado. Muestra un QR nuevo en el PC.',
  'Too many wrong attempts. Try again in a few minutes.':
      'Demasiados intentos fallidos. Inténtalo de nuevo en unos minutos.',
  'Could not request access ({0})': 'No se pudo solicitar acceso ({0})',
  'Could not revoke access on the PC': 'No se pudo revocar el acceso en el PC',
  'Upload timed out': 'Se agotó el tiempo de subida',
  'The file is too large (max 25 MB)': 'El archivo es demasiado grande (máx. 25 MB)',
  'This harness does not support attachments': 'Este harness no admite archivos adjuntos',
  'This device is not allowed to upload files (the "User files" permission is off)':
      'Este dispositivo no puede subir archivos (el permiso «Archivos del usuario» está desactivado)',
  'Upload failed ({0})': 'Error al subir ({0})',

  // ---- connect screen ----
  'PC address': 'Dirección del PC',
  'IP or host:port — no http:// needed.': 'IP o host:puerto — no hace falta http://.',
  'Remote-control password': 'Contraseña de control remoto',
  'set on the PC': 'la configurada en el PC',
  'Show password': 'Mostrar contraseña',
  'Hide password': 'Ocultar contraseña',
  'Device name': 'Nombre del dispositivo',
  'Shown on the PC in the approval request': 'Se muestra en el PC en la solicitud de acceso',
  'Request access': 'Solicitar acceso',
  'How access works': 'Cómo funciona el acceso',
  '1. Enter the PC address and tap Connect — or tap Scan QR code and scan the pairing QR shown on the PC (http://127.0.0.1:8787/pair). The QR carries a one-time code that works instead of the password.\n2. If the PC remembers this device, you are in — no password needed.\n3. Otherwise enter the remote-control password (set on the PC: node bridge/bridge.mjs --set-password).\n4. On the PC open http://127.0.0.1:8787/admin, choose permissions and press Approve. With “Remember this device” ticked the phone connects without a password next time.\n5. Find hosts on Wi-Fi discovers PocketHarness PCs in your local network. For access outside home Wi-Fi install Tailscale on the PC and phone (free).':
      '1. Escribe la dirección del PC y pulsa Conectar — o pulsa Escanear código QR y escanea el QR de emparejamiento que aparece en el PC (http://127.0.0.1:8787/pair). El QR lleva un código de un solo uso que sustituye a la contraseña.\n2. Si el PC recuerda este dispositivo, entras directamente — sin contraseña.\n3. Si no, escribe la contraseña de control remoto (se configura en el PC: node bridge/bridge.mjs --set-password).\n4. En el PC abre http://127.0.0.1:8787/admin, elige los permisos y pulsa Aprobar. Con «Recordar este dispositivo» marcado, el teléfono se conectará sin contraseña la próxima vez.\n5. «Buscar hosts en Wi-Fi» descubre PCs con PocketHarness en tu red local. Para acceder fuera del Wi-Fi de casa instala Tailscale en el PC y el teléfono (gratis).',
  'Scan QR code': 'Escanear código QR',
  'Searching…': 'Buscando…',
  'Find hosts on Wi-Fi': 'Buscar hosts en Wi-Fi',
  'Forget the QR code': 'Olvidar el código QR',
  'Found on this network ({0})': 'Encontrados en esta red ({0})',
  'Save to Quick connect': 'Guardar en conexión rápida',
  'Quick connect': 'Conexión rápida',
  'Add host': 'Añadir host',
  'No saved hosts yet. Type an address above and tap “Add host”.':
      'Aún no hay hosts guardados. Escribe una dirección arriba y pulsa «Añadir host».',
  'Remove from quick connect': 'Quitar de conexión rápida',
  'Saved hosts will appear here. Add the PC address you connect to most often for one-tap access.':
      'Aquí aparecerán los hosts guardados. Añade la dirección del PC al que te conectas más a menudo para acceder con un toque.',
  'Enter the IP address or host name': 'Escribe la dirección IP o el nombre del host',
  'Port must be a number from 1 to 65535': 'El puerto debe ser un número del 1 al 65535',
  'IP address or host': 'Dirección IP o host',
  'Name (optional)': 'Nombre (opcional)',
  'Home PC': 'PC de casa',
  'Port': 'Puerto',
  'Enter the PC address (IP and port), e.g. 100.64.0.10:8787':
      'Escribe la dirección del PC (IP y puerto), p. ej. 100.64.0.10:8787',
  'Enter a valid address, e.g. 100.64.0.10:8787':
      'Escribe una dirección válida, p. ej. 100.64.0.10:8787',
  'Enter the remote-control password': 'Escribe la contraseña de control remoto',
  'No PocketHarness PCs found on this Wi-Fi. Check that the phone and the PC are on the same network and the gateway is running.':
      'No se encontraron PCs con PocketHarness en esta red Wi-Fi. Comprueba que el teléfono y el PC estén en la misma red y que la pasarela esté en marcha.',
  'Saved “{0}” to Quick connect': '«{0}» guardado en conexión rápida',
  '{0} saved hosts': '{0} hosts guardados',
  '{0} saved host': '{0} host guardado',
  'Your AI agent harness in your pocket': 'Tu harness de agente de IA en el bolsillo',
  'The PC does not remember this device yet. Enter the remote-control password set on the PC to send an access request.':
      'El PC aún no recuerda este dispositivo. Escribe la contraseña de control remoto configurada en el PC para enviar una solicitud de acceso.',
  'Pairing code {0} from the QR will be used instead of the password':
      'El código de emparejamiento {0} del QR se usará en lugar de la contraseña',
  'Address from the QR code': 'Dirección del código QR',
  'Address from the QR code ({0})': 'Dirección del código QR ({0})',

  // ---- access pending ----
  'Access denied on the PC.': 'Acceso denegado en el PC.',
  'The request expired after 5 minutes. Try again.': 'La solicitud caducó a los 5 minutos. Inténtalo de nuevo.',
  'The request is no longer valid (the bridge may have restarted). Try again.':
      'La solicitud ya no es válida (puede que la pasarela se haya reiniciado). Inténtalo de nuevo.',
  'Waiting for approval on the PC': 'Esperando aprobación en el PC',
  'Device: {0} · bridge: {1}': 'Dispositivo: {0} · pasarela: {1}',
  'Approve this request on the PC': 'Aprueba esta solicitud en el PC',
  '1. Open http://127.0.0.1:8787/admin in a browser on the PC running the PocketHarness gateway.\n2. In “Access requests” choose permissions for this device: View, Control, Model (and Admin if needed).\n3. Tick “Remember this device” (stays approved until revoked) and press Approve.':
      '1. Abre http://127.0.0.1:8787/admin en un navegador en el PC donde se ejecuta la pasarela PocketHarness.\n2. En «Solicitudes de acceso» elige los permisos para este dispositivo: Ver, Control, Modelo (y Admin si hace falta).\n3. Marca «Recordar este dispositivo» (sigue aprobado hasta que se revoque) y pulsa Aprobar.',
  'Waiting… request expires in {0}': 'Esperando… la solicitud caduca en {0}',
  'Connection lost, retrying: {0}': 'Conexión perdida, reintentando: {0}',
  'Request ID: {0}': 'ID de solicitud: {0}',

  // ---- QR scanner ----
  'This is not a PocketHarness pairing QR code': 'Este no es un código QR de emparejamiento de PocketHarness',
  'Scan pairing QR': 'Escanear QR de emparejamiento',
  'Torch': 'Linterna',
  'Switch camera': 'Cambiar cámara',
  'Camera permission is needed to scan the QR code. Allow the camera in Android settings, or type the PC address manually.':
      'Hace falta permiso de cámara para escanear el código QR. Permite la cámara en los ajustes de Android o escribe la dirección del PC a mano.',
  'The camera is not available on this device. Type the PC address manually.':
      'La cámara no está disponible en este dispositivo. Escribe la dirección del PC a mano.',
  'Enter address manually': 'Escribir dirección a mano',
  'Point the camera at the QR code on the PC pairing page (http://127.0.0.1:8787/pair)':
      'Apunta la cámara al código QR de la página de emparejamiento del PC (http://127.0.0.1:8787/pair)',

  // ---- home / projects / sessions ----
  'Remote control was stopped on the PC. Tap Connect to sign in again.':
      'El control remoto se detuvo en el PC. Pulsa Conectar para volver a iniciar sesión.',
  'Remote control was stopped on the PC. Tap Reconnect to sign in again.':
      'El control remoto se detuvo en el PC. Pulsa Reconectar para volver a iniciar sesión.',
  'The PC still does not let this device in. If access was revoked on the PC, tap “Change connection” and request it again with the password.':
      'El PC sigue sin dejar entrar a este dispositivo. Si el acceso se revocó en el PC, pulsa «Cambiar conexión» y solicítalo de nuevo con la contraseña.',
  'The PC still does not let this device in. Wait for the PC to release it (✕ Keep) and tap Reconnect again. If access was revoked, go back and request it again with the password.':
      'El PC sigue sin dejar entrar a este dispositivo. Espera a que el PC lo libere (✕ Keep) y pulsa Reconectar otra vez. Si el acceso se revocó, vuelve atrás y solicítalo de nuevo con la contraseña.',
  'Cannot reconnect: {0}': 'No se puede reconectar: {0}',
  'Could not create a new chat': 'No se pudo crear un chat nuevo',
  'The new chat was created, but it is not in the list yet':
      'El chat nuevo se creó, pero aún no aparece en la lista',
  'New chat': 'Chat nuevo',
  'New Chat': 'Chat nuevo',
  'Projects': 'Proyectos',
  'No projects yet': 'Aún no hay proyectos',
  'Chats': 'Chats',
  'No chats yet': 'Aún no hay chats',
  'Disconnected on the PC': 'Desconectado en el PC',
  'Cannot reach the bridge': 'No se puede contactar con la pasarela',
  'Change connection': 'Cambiar conexión',
  'Update available: v{0}': 'Actualización disponible: v{0}',
  'Update available: v{0} (you have {1})': 'Actualización disponible: v{0} (tienes {1})',
  'Hide sub-sessions': 'Ocultar subsesiones',
  'Sub-sessions ({0})': 'Subsesiones ({0})',
  'No Project': 'Sin proyecto',
  'PC admin': 'Admin del PC',
  'Connection': 'Conexión',

  // ---- session screen ----
  'Could not load older messages: {0}': 'No se pudieron cargar mensajes anteriores: {0}',
  'This device is not allowed to send tasks': 'Este dispositivo no puede enviar tareas',
  '{0} is open in Bionic on the PC — finish the choices there':
      '{0} está abierto en Bionic en el PC — completa las opciones allí',
  '{0} is ready in the Bionic composer on the PC — finish and send it there':
      '{0} está listo en el compositor de Bionic en el PC — termínalo y envíalo allí',
  'Renamed this chat to “{0}”': 'Chat renombrado a «{0}»',
  'Rename requested': 'Renombrado solicitado',
  '{0}: command sent to Bionic': '{0}: comando enviado a Bionic',
  'Could not run the command': 'No se pudo ejecutar el comando',
  'Add a {0} after {1} — e.g. {2} Project notes':
      'Añade {0} después de {1} — p. ej. {2} Notas del proyecto',
  'Pick a command from the list above': 'Elige un comando de la lista de arriba',
  'Added to send queue': 'Añadido a la cola de envío',
  'Could not send the message': 'No se pudo enviar el mensaje',
  'This device is not allowed to manage the queue': 'Este dispositivo no puede gestionar la cola',
  'Sent, but a copy is still in the queue — remove it manually.':
      'Enviado, pero queda una copia en la cola — quítala manualmente.',
  'Could not update the queue': 'No se pudo actualizar la cola',
  'Send now?': '¿Enviar ahora?',
  'This stops the current turn and sends this queued message right away. The rest of the queue stays queued.':
      'Esto detiene el turno actual y envía este mensaje de la cola de inmediato. El resto de la cola sigue en cola.',
  'Stop and send': 'Detener y enviar',
  'Edit queued message': 'Editar mensaje en cola',
  'Message text': 'Texto del mensaje',
  'This device is not allowed to send attachments': 'Este dispositivo no puede enviar archivos adjuntos',
  'Up to {0} attachments per message': 'Hasta {0} archivos adjuntos por mensaje',
  'Speech recognition is not available on this device. Enable Google speech services or use the keyboard.':
      'El reconocimiento de voz no está disponible en este dispositivo. Activa los servicios de voz de Google o usa el teclado.',
  'Speech recognition is not available on this device':
      'El reconocimiento de voz no está disponible en este dispositivo',
  'Voice input error: {0}': 'Error de entrada de voz: {0}',
  'Auto-compact: on at {0} tokens': 'Auto-compact: activo a los {0} tokens',
  'Auto-compact: off': 'Auto-compact: desactivado',
  'This device is not allowed to change shell command settings':
      'Este dispositivo no puede cambiar los ajustes de comandos de shell',
  'Shell mode: {0}': 'Modo shell: {0}',
  'Could not change the shell mode': 'No se pudo cambiar el modo shell',
  'Could not stop the session': 'No se pudo detener la sesión',
  'Could not submit the answer': 'No se pudo enviar la respuesta',
  'Your answer': 'Tu respuesta',
  'Tell the agent what to do instead…': 'Dile al agente qué hacer en su lugar…',
  'This device is not allowed to change the model': 'Este dispositivo no puede cambiar el modelo',
  'Approval needed in another chat: {0}': 'Se necesita aprobación en otro chat: {0}',
  'Approval needed in another chat': 'Se necesita aprobación en otro chat',
  'Remote control offline — {0}': 'Control remoto sin conexión — {0}',
  'Remote control is not available for this harness':
      'El control remoto no está disponible para este harness',
  'Send a follow-up message': 'Envía un mensaje de seguimiento',
  'Ask the agent to do something': 'Pide algo al agente',
  'Disconnected — remote control was stopped on the PC.':
      'Desconectado — el control remoto se detuvo en el PC.',
  'View only — this device is not allowed to send tasks or answer approvals':
      'Solo lectura — este dispositivo no puede enviar tareas ni responder aprobaciones',
  'Reconnecting…': 'Reconectando…',
  'Reconnected': 'Reconectado',
  'This session has no messages yet': 'Esta sesión aún no tiene mensajes',
  'Loading…': 'Cargando…',
  'Load older messages': 'Cargar mensajes anteriores',
  '{0} new message': '{0} mensaje nuevo',
  '{0} new messages': '{0} mensajes nuevos',
  'Jump to latest': 'Ir al último',
  'The agent is waiting for your approval': 'El agente espera tu aprobación',
  '{0} queued': '{0} en cola',
  '{0} entries': '{0} entradas',
  'Live updates': 'Actualizaciones en vivo',
  'Polling': 'Sondeo',
  'Session': 'Sesión',

  // ---- native notifications ----
  'Disconnected from {0}': 'Desconectado de {0}',
  'Remote control was stopped on the PC. Tap to open PocketHarness and reconnect.':
      'El control remoto se detuvo en el PC. Toca para abrir PocketHarness y reconectar.',
  'Agent error': 'Error del agente',
  'Agent stopped': 'Agente detenido',
  'Connected to {0}': 'Conectado a {0}',
  ' · approval needed': ' · falta aprobación',
  ' · agent is working': ' · el agente trabaja',
  'Approval not sent': 'Aprobación no enviada',
  'This approval needs a typed answer — open the chat.':
      'Esta aprobación requiere una respuesta escrita — abre el chat.',
  'Open PocketHarness to answer the approval.': 'Abre PocketHarness para responder a la aprobación.',

  // ---- composer / queue ----
  'Approval request': 'Solicitud de aprobación',
  'Answer on the PC — this device is not allowed to answer.':
      'Responde en el PC — este dispositivo no puede responder.',
  'Open the harness on the PC to answer this request.':
      'Abre el harness en el PC para responder a esta solicitud.',
  'Attach files': 'Adjuntar archivos',
  'Stop dictation': 'Detener dictado',
  'Dictate a message': 'Dictar un mensaje',
  'Add to send queue': 'Añadir a la cola de envío',
  'Uploading…': 'Subiendo…',
  'Model': 'Modelo',
  'Queued · {0}': 'En cola · {0}',
  'Sent after the current turn': 'Se enviará tras el turno actual',
  '(attachments only)': '(solo adjuntos)',
  '(empty)': '(vacío)',
  'Steering': 'Dirección',
  'Scheduled': 'Programado',
  'Send now': 'Enviar ahora',
  'Cancel steering': 'Cancelar dirección',
  'Steer after tools': 'Dirigir tras las herramientas',
  'Edit from the PC (message has attachments)': 'Editar desde el PC (el mensaje tiene adjuntos)',
  'Remove from queue': 'Quitar de la cola',

  // ---- transcript / tool blocks ----
  'Worked': 'Trabajó',
  'Worked for {0}': 'Trabajó {0}',
  'Called {0} tool': 'Llamó a {0} herramienta',
  'Called {0} tools': 'Llamó a {0} herramientas',
  'read {0} file': 'leyó {0} archivo',
  'read {0} files': 'leyó {0} archivos',
  'edited {0} file': 'editó {0} archivo',
  'edited {0} files': 'editó {0} archivos',
  'Reasoned': 'Razonó',
  'Interrupted': 'Interrumpido',
  'failed': 'error',
  'Image unavailable': 'Imagen no disponible',
  'Waiting for result…': 'Esperando resultado…',
  'Showing {0}k of {1}k characters': 'Mostrando {0}k de {1}k caracteres',
  '(no output)': '(sin salida)',
  'Waiting for an answer on the PC': 'Esperando una respuesta en el PC',
  'Sub-session': 'Subsesión',

  // ---- attachments ----
  'Could not load the user storage': 'No se pudo cargar el almacenamiento del usuario',
  'Could not list the folder on the PC': 'No se pudo listar la carpeta en el PC',
  'Upload to user storage': 'Subir al almacenamiento del usuario',
  'Could not open the file picker': 'No se pudo abrir el selector de archivos',
  '{0}: the file is empty': '{0}: el archivo está vacío',
  '{0}: larger than 25 MB': '{0}: mayor de 25 MB',
  '{0}: upload failed': '{0}: error al subir',
  'Could not delete the file from the user storage': 'No se pudo borrar el archivo del almacenamiento del usuario',
  '{0} of {1}': '{0} de {1}',
  'User storage': 'Almacenamiento del usuario',
  'Host storage': 'Almacenamiento del host',
  'Upload from this phone': 'Subir desde este teléfono',
  'Files stay on the PC for a week and can be attached to any task.':
      'Los archivos se guardan en el PC una semana y se pueden adjuntar a cualquier tarea.',
  'User storage is empty': 'El almacenamiento del usuario está vacío',
  'Upload a file from this phone — it will be attached to your next message and kept here.':
      'Sube un archivo desde este teléfono — se adjuntará a tu próximo mensaje y se guardará aquí.',
  'Delete from storage': 'Borrar del almacenamiento',
  'Up one folder': 'Subir una carpeta',
  'Home': 'Inicio',
  'Folder': 'Carpeta',
  'This folder is empty': 'Esta carpeta está vacía',
  'Pick another folder on the left or go up.': 'Elige otra carpeta a la izquierda o sube.',
  'Showing the first 500 entries — open a subfolder to see the rest.':
      'Mostrando las primeras 500 entradas — abre una subcarpeta para ver el resto.',
  'Attachments are off for this device': 'Los adjuntos están desactivados para este dispositivo',
  'File access is a separate permission on the PC:\n• User files — upload from this phone and attach those files\n• Host files — browse folders on the PC and attach files from there\n\nOn the PC open http://127.0.0.1:8787/admin, find this device and tick the permissions you need. They apply immediately.':
      'El acceso a archivos es un permiso aparte en el PC:\n• Archivos del usuario — sube desde este teléfono y adjunta esos archivos\n• Archivos del host — explora carpetas en el PC y adjunta archivos de allí\n\nEn el PC abre http://127.0.0.1:8787/admin, busca este dispositivo y marca los permisos que necesites. Se aplican de inmediato.',

  // ---- auto-compact ----
  'Enter {0}–{1} tokens': 'Escribe de {0} a {1} tokens',
  'Auto-compact': 'Auto-compact',
  'Send /compact automatically when the context grows too large':
      'Enviar /compact automáticamente cuando el contexto crezca demasiado',
  'Auto-compact for this session': 'Auto-compact para esta sesión',
  'Runs /compact for this chat only, when the agent is idle.':
      'Ejecuta /compact solo para este chat, cuando el agente está inactivo.',
  'Context limit (tokens)': 'Límite de contexto (tokens)',
  'When the context reaches this many tokens, PocketHarness sends /compact to this chat.':
      'Cuando el contexto llegue a esta cantidad de tokens, PocketHarness enviará /compact a este chat.',
  'When the context reaches this many tokens, PocketHarness sends /compact to this chat. Now: {0} tokens.':
      'Cuando el contexto llegue a esta cantidad de tokens, PocketHarness enviará /compact a este chat. Ahora: {0} tokens.',

  // ---- limits / billing ----
  '{0}% remaining': 'queda {0}%',
  'Could not load the usage limits': 'No se pudieron cargar los límites de uso',
  'The usage limits come from the PC gateway (view permission).':
      'Los límites de uso vienen de la pasarela del PC (permiso de ver).',
  'No usage limits for this harness': 'Este harness no tiene límites de uso',
  'This harness does not report a plan or weekly limits.':
      'Este harness no informa de plan ni límites semanales.',
  'No billing data yet': 'Aún no hay datos de facturación',
  'The harness has not cached the account usage. Open Billing once in the harness on the PC, then refresh.':
      'El harness aún no ha guardado el uso de la cuenta en caché. Abre Facturación una vez en el harness del PC y luego actualiza.',
  'Billing': 'Facturación',
  'Your plan': 'Tu plan',
  'Usage limit': 'Límite de uso',
  'Updated {0}': 'Actualizado {0}',
  'Billing account': 'Cuenta de facturación',
  'Cloud inference requests are billed to your account.':
      'Las solicitudes de inferencia en la nube se facturan a tu cuenta.',
  '5-hour usage limit': 'Límite de 5 horas',
  'Weekly usage limit': 'Límite semanal',
  'Resets {0}': 'Se reinicia {0}',
  'Organization': 'Organización',
  'Personal': 'Personal',

  // ---- model sheet / shell modes / slash panel ----
  'Could not load the model list': 'No se pudo cargar la lista de modelos',
  'Could not load the model list: {0}': 'No se pudo cargar la lista de modelos: {0}',
  'Could not switch the model': 'No se pudo cambiar el modelo',
  'Could not change reasoning': 'No se pudo cambiar el razonamiento',
  'Refresh models': 'Actualizar modelos',
  'Filter models': 'Filtrar modelos',
  'REASONING': 'RAZONAMIENTO',
  'No model list available': 'Lista de modelos no disponible',
  'No models match': 'Ningún modelo coincide',
  'Max': 'Máx.',
  'High': 'Alto',
  'Medium': 'Medio',
  'Low': 'Bajo',
  'Minimal': 'Mínimo',
  'Off': 'Desactivado',
  "Don't allow shell commands": 'No permitir comandos de shell',
  'Ask every time': 'Preguntar cada vez',
  'Get asked to review each command': 'Pedir revisar cada comando',
  'Auto Review': 'Revisión automática',
  'Agent reviews commands for you': 'El agente revisa los comandos por ti',
  'Allow all': 'Permitir todo',
  'Allow the agent to run any command': 'Permitir al agente ejecutar cualquier comando',
  'Command approval settings': 'Ajustes de aprobación de comandos',
  'How the agent may run shell commands in this chat':
      'Cómo puede el agente ejecutar comandos de shell en este chat',
  'Loading commands…': 'Cargando comandos…',
  'Opens in the harness on the PC': 'Se abre en el harness del PC',
  'Type a {0} and tap Send — e.g. {1} Project notes':
      'Escribe {0} y pulsa Enviar — p. ej. {1} Notas del proyecto',
  'Tap Send to rename this chat to “{0}”':
      'Pulsa Enviar para renombrar este chat a «{0}»',
  'Opens {0} in the harness on the PC — tap Send to open it there':
      'Abre {0} en el harness del PC — pulsa Enviar para abrirlo allí',
  'Tap Send to run this command in the harness (it is not sent to the model)':
      'Pulsa Enviar para ejecutar este comando en el harness (no se envía al modelo)',

  // ---- menu drawer / connection details ----
  'Disconnect from {0}?\n\nThis device is remembered on the PC, so you can reconnect without a password. “Revoke access” also removes this device on the PC: next time you will need the remote-control password and approval.':
      '¿Desconectar de {0}?\n\nEste dispositivo está recordado en el PC, así que puedes reconectar sin contraseña. «Revocar acceso» también elimina este dispositivo en el PC: la próxima vez necesitarás la contraseña de control remoto y aprobación.',
  'Revoke access': 'Revocar acceso',
  'Could not revoke access on the PC: {0}': 'No se pudo revocar el acceso en el PC: {0}',
  'Paired device': 'Dispositivo emparejado',
  'View': 'Ver',
  'Control': 'Control',
  'Admin': 'Admin',
  'User files': 'Archivos del usuario',
  'Host files': 'Archivos del host',
  'No permissions': 'Sin permisos',
  'Bridge': 'Pasarela',
  'PC': 'PC',
  'Device': 'Dispositivo',
  'Access': 'Acceso',
  'Connection & access': 'Conexión y acceso',
  'Change host / add host': 'Cambiar host / añadir host',
  'Auto-reconnect after Stop: on': 'Reconexión automática tras Detener: sí',
  'Auto-reconnect after Stop: off': 'Reconexión automática tras Detener: no',
  'QUICK CONNECT': 'CONEXIÓN RÁPIDA',
  'Saved hosts appear here for one-tap switching. Open the connect screen to add one.':
      'Aquí aparecen los hosts guardados para cambiar con un toque. Abre la pantalla de conexión para añadir uno.',
  'Usage limits': 'Límites de uso',
  'Plan and weekly limits': 'Plan y límites semanales',
  'PocketHarness {0} is available': 'PocketHarness {0} está disponible',
  'PocketHarness {0} is available · you have {1}': 'PocketHarness {0} está disponible · tienes {1}',

  // ---- settings ----
  'Notifications': 'Notificaciones',
  'Background connection': 'Conexión en segundo plano',
  'Auto-reconnect after Stop on the PC': 'Reconexión automática tras Detener en el PC',
  'Off: after the PC stops remote control and keeps this device remembered (✕), PocketHarness stays disconnected until you tap Reconnect. On: it signs back in by itself when the PC lets it.':
      'No: después de que el PC detenga el control remoto y mantenga este dispositivo recordado (✕), PocketHarness sigue desconectado hasta que pulses Reconectar. Sí: vuelve a iniciar sesión solo cuando el PC lo permite.',
  'Agent notifications': 'Notificaciones del agente',
  'Local alerts on this phone: the agent is working, needs approval, finished or failed.':
      'Avisos locales en este teléfono: el agente trabaja, necesita aprobación, terminó o falló.',
  'Agent is working': 'El agente trabaja',
  'Shown while a turn runs in the background, with a Stop button.':
      'Se muestra mientras un turno se ejecuta en segundo plano, con un botón Detener.',
  'Approval needed': 'Se necesita aprobación',
  'The approval choices (Approve / Deny) become notification buttons.':
      'Las opciones de aprobación (Aprobar / Denegar) se convierten en botones de la notificación.',
  'Agent finished': 'El agente terminó',
  'Finished, stopped or hit an error. Tap the alert to open the chat.':
      'Terminó, se detuvo o falló. Toca el aviso para abrir el chat.',
  'Only when the app is in the background': 'Solo cuando la app está en segundo plano',
  'Off: alerts also arrive while you are looking at PocketHarness.':
      'No: los avisos llegan también mientras miras PocketHarness.',
  'Keep the connection alive in the background': 'Mantener la conexión activa en segundo plano',
  'Android shows an ongoing "Connected to <PC>" notification (low importance) and keeps live updates and alerts coming while the app is not on screen. Off: the connection may pause when you leave the app.':
      'Android muestra una notificación permanente «Conectado a <PC>» (poca importancia) y mantiene las actualizaciones en vivo y los avisos mientras la app no está en pantalla. No: la conexión puede pausarse al salir de la app.',
  'System notifications are allowed': 'Las notificaciones del sistema están permitidas',
  'Android blocks notifications for PocketHarness, so alerts cannot appear yet.':
      'Android bloquea las notificaciones de PocketHarness, así que aún no pueden aparecer avisos.',
  'Notifications work — alerts from your agent will appear here.':
      'Las notificaciones funcionan — aquí aparecerán los avisos de tu agente.',

  // ---- update dialog / updater ----
  'Checking for updates…': 'Buscando actualizaciones…',
  'You have the latest version ({0})': 'Tienes la última versión ({0})',
  'PocketHarness {0} is available. You have {1}.': 'PocketHarness {0} está disponible. Tienes {1}.',
  'Download size: {0}': 'Tamaño de descarga: {0}',
  'This release has no APK attached. Open GitHub Releases to download it manually.':
      'Esta versión no tiene APK adjunto. Abre GitHub Releases para descargarlo a mano.',
  "What's new": 'Novedades',
  'Allow app installs': 'Permitir instalación de apps',
  'Android needs your permission to install updates for PocketHarness. Open the settings, enable "Allow from this source", come back and tap Update again — the APK is already downloaded.':
      'Android necesita tu permiso para instalar actualizaciones de PocketHarness. Abre los ajustes, activa «Permitir desde esta fuente», vuelve y pulsa Actualizar otra vez — el APK ya está descargado.',
  'Open settings': 'Abrir ajustes',
  'Download failed. Check the connection and try again.':
      'Error de descarga. Comprueba la conexión e inténtalo de nuevo.',
  '{0} downloaded': '{0} descargado',
  'Downloading {0}': 'Descargando {0}',
  'Update check failed. Check the internet connection.':
      'No se pudo buscar actualizaciones. Comprueba la conexión a internet.',
  'Update server did not respond. Check the internet connection.':
      'El servidor de actualizaciones no respondió. Comprueba la conexión a internet.',
  'No internet connection to check for updates.':
      'Sin conexión a internet para buscar actualizaciones.',
  'Update check failed: {0}': 'No se pudo buscar actualizaciones: {0}',
  'GitHub rate limit reached. Try again in a few minutes.':
      'Límite de peticiones de GitHub alcanzado. Inténtalo de nuevo en unos minutos.',
  'Update check failed (HTTP {0}).': 'No se pudo buscar actualizaciones (HTTP {0}).',
  'Unexpected response from the update server.': 'Respuesta inesperada del servidor de actualizaciones.',
  'This release has no APK attached.': 'Esta versión no tiene APK adjunto.',
  'The release APK link is not valid.': 'El enlace del APK de la versión no es válido.',
  'Download server did not respond.': 'El servidor de descargas no respondió.',
  'No internet connection to download the update.':
      'Sin conexión a internet para descargar la actualización.',
  'Download failed: {0}': 'Error de descarga: {0}',
  'Download failed (HTTP {0}).': 'Error de descarga (HTTP {0}).',
  'Download cancelled.': 'Descarga cancelada.',
  'Download interrupted. Check the connection and try again.':
      'Descarga interrumpida. Comprueba la conexión e inténtalo de nuevo.',
  'The downloaded file is incomplete. Try again.':
      'El archivo descargado está incompleto. Inténtalo de nuevo.',
  'Could not save the update file.': 'No se pudo guardar el archivo de actualización.',

  // ---- voice problems ----
  'Microphone is still not allowed. Enable it in the app settings.':
      'El micrófono sigue sin estar permitido. Actívalo en los ajustes de la app.',
  'Microphone permission is off': 'El permiso de micrófono está desactivado',
  'PocketHarness is not allowed to use the microphone right now. Allow Microphone for PocketHarness and tap the mic button again.':
      'PocketHarness no puede usar el micrófono ahora mismo. Permite el micrófono para PocketHarness y pulsa de nuevo el botón del micro.',
  'Allow microphone': 'Permitir micrófono',
  'App settings': 'Ajustes de la app',
  'Microphone is blocked by the system': 'El micrófono está bloqueado por el sistema',
  'The permission is granted, but the system privacy switch (AppOps) still blocks the microphone for PocketHarness. Open the app settings and allow Microphone there; on Xiaomi/MIUI also check Privacy protection → Microphone access.':
      'El permiso está concedido, pero el interruptor de privacidad del sistema (AppOps) sigue bloqueando el micrófono para PocketHarness. Abre los ajustes de la app y permite el micrófono allí; en Xiaomi/MIUI revisa también Protección de privacidad → Acceso al micrófono.',
  'Voice input settings': 'Ajustes de entrada de voz',
  'Speech recognition is set up wrongly': 'El reconocimiento de voz está mal configurado',
  "PocketHarness is selected as the phone's speech recognition service, but it is not one. Choose another recognizer — for example Google speech services — in Voice input settings.":
      'PocketHarness está seleccionado como servicio de reconocimiento de voz del teléfono, pero no lo es. Elige otro reconocedor — por ejemplo, los servicios de voz de Google — en los ajustes de entrada de voz.',
  'Speech service has no microphone permission': 'El servicio de reconocimiento no tiene permiso de micrófono',
  'PocketHarness has the microphone, but the phone\'s recognition service “{0}” is denied its own Microphone permission, so it refuses every request. Allow Microphone for it, or switch to another recognizer (for example Google speech services) in Voice input settings.':
      'PocketHarness tiene el micrófono, pero al servicio de reconocimiento «{0}» se le deniega su propio permiso de micrófono, por lo que rechaza todas las peticiones. Permite el micrófono para él o cambia a otro reconocedor (por ejemplo, los servicios de voz de Google) en los ajustes de entrada de voz.',
  'PocketHarness has the microphone, but the phone\'s recognition service “{0}” ({1}) is denied its own Microphone permission, so it refuses every request. Allow Microphone for it, or switch to another recognizer (for example Google speech services) in Voice input settings.':
      'PocketHarness tiene el micrófono, pero al servicio de reconocimiento «{0}» ({1}) se le deniega su propio permiso de micrófono, por lo que rechaza todas las peticiones. Permite el micrófono para él o cambia a otro reconocedor (por ejemplo, los servicios de voz de Google) en los ajustes de entrada de voz.',
  'Allow microphone for {0}': 'Permitir micrófono para {0}',
  'No speech recognition service': 'Sin servicio de reconocimiento de voz',
  'The phone has no speech recognition service selected. Install or enable Google speech services, then pick it in Voice input settings.':
      'El teléfono no tiene servicio de reconocimiento de voz seleccionado. Instala o activa los servicios de voz de Google y elígelo en los ajustes de entrada de voz.',
  'Voice input was refused': 'Se rechazó la entrada de voz',
  'The recognition service “{0}” refused the microphone (error_permission). Grant Microphone access to it, or switch to another recognizer — for example Google speech services — in Voice input settings.':
      'El servicio de reconocimiento «{0}» rechazó el micrófono (error_permission). Concédele acceso al micrófono o cambia a otro reconocedor — por ejemplo, los servicios de voz de Google — en los ajustes de entrada de voz.',
  '{0} settings': 'Ajustes de {0}',

  // ---- control errors ----
  'Something went wrong': 'Algo salió mal',
  'This chat is not in the harness sidebar. Sub-sessions and hidden chats can only be controlled from the PC.':
      'Este chat no está en la barra lateral del harness. Las subsesiones y los chats ocultos solo se pueden controlar desde el PC.',
  'The harness did not switch to this chat. Try again.': 'El harness no cambió a este chat. Inténtalo de nuevo.',
  'The harness switched chats while sending. Try again.': 'El harness cambió de chat mientras enviaba. Inténtalo de nuevo.',
  'Could not type into the harness composer. Try again.': 'No se pudo escribir en el compositor del harness. Inténtalo de nuevo.',
  'The Send button is not available right now.': 'El botón Enviar no está disponible ahora mismo.',
  'Could not open the model picker in the harness.': 'No se pudo abrir el selector de modelos en el harness.',
  'Could not open the reasoning menu in the harness.': 'No se pudo abrir el menú de razonamiento en el harness.',
  'This model is not available in the harness.': 'Este modelo no está disponible en el harness.',
  'This reasoning level is not available for the selected model.': 'Este nivel de razonamiento no está disponible para el modelo elegido.',
  'This approval is no longer pending.': 'Esta aprobación ya no está pendiente.',
  'The approval choice was not found in the harness.': 'La opción de aprobación no se encontró en el harness.',
  'The session is not running.': 'La sesión no está en ejecución.',
  'Could not find the New Chat button in the harness.': 'No se encontró el botón de chat nuevo en el harness.',
  'The harness did not open a new chat. Try again.': 'El harness no abrió un chat nuevo. Inténtalo de nuevo.',
  'Remote control is not available.': 'El control remoto no está disponible.',
  'The harness composer is not ready. Try again.': 'El compositor del harness no está listo. Inténtalo de nuevo.',
  'Session id is missing.': 'Falta el ID de la sesión.',
  'This harness does not support this action.': 'Este harness no admite esta acción.',
  'The harness on the PC is not reachable.': 'No se puede contactar con el harness en el PC.',
  'The session is still working. Wait for it to finish or stop it first.': 'La sesión sigue trabajando. Espera a que termine o detenla primero.',
  'The session started working again. Try Send now once more.': 'La sesión volvió a trabajar. Pulsa Enviar ahora otra vez.',
  'This queued message is no longer in the queue.': 'Este mensaje ya no está en la cola.',
  'Queued message id is missing.': 'Falta el ID del mensaje en cola.',
  'The message text is empty.': 'El texto del mensaje está vacío.',
  'Messages with attachments can only be removed from the queue; edit or send them from the PC.':
      'Los mensajes con adjuntos solo se pueden quitar de la cola; edítalos o envíalos desde el PC.',
  'Could not find that queued message in the harness. Refresh and try again.':
      'No se encontró ese mensaje en la cola del harness. Actualiza e inténtalo de nuevo.',
  'The harness did not remove the queued message in time. Try again.':
      'El harness no quitó el mensaje de la cola a tiempo. Inténtalo de nuevo.',
  'Unknown shell-command policy.': 'Política de comandos de shell desconocida.',
  'The current turn did not stop in time. Try again.': 'El turno actual no se detuvo a tiempo. Inténtalo de nuevo.',
  'This command is not supported by the harness.': 'Este comando no es compatible con el harness.',
  'The harness menu does not have this command right now.': 'El menú del harness no tiene este comando ahora mismo.',
  'Could not open the command menu in the harness. Try again.':
      'No se pudo abrir el menú de comandos en el harness. Inténtalo de nuevo.',
  'The harness did not run the command. Try again.': 'El harness no ejecutó el comando. Inténtalo de nuevo.',
  'This command does not take any text after it.': 'Este comando no acepta texto después.',
  'Could not fill the rename dialog in the harness. Try again.':
      'No se pudo rellenar el diálogo de renombrado en el harness. Inténtalo de nuevo.',
  'An attached file is no longer available. Attach it again.': 'Un archivo adjunto ya no está disponible. Adjúntalo de nuevo.',
  'Too many attachments for one message (max 8).': 'Demasiados adjuntos para un mensaje (máx. 8).',
  'Attachments are too large (max 30 MB per message).': 'Los adjuntos son demasiado grandes (máx. 30 MB por mensaje).',
  'The file is too large (max 25 MB).': 'El archivo es demasiado grande (máx. 25 MB).',
  'The file is no longer on the PC. Pick it again from host storage.':
      'El archivo ya no está en el PC. Elígelo de nuevo desde el almacenamiento del host.',
  'That path on the PC is a folder, not a file.': 'Esa ruta en el PC es una carpeta, no un archivo.',
  'The file on the PC is larger than 25 MB.': 'El archivo en el PC supera los 25 MB.',
  'The PC could not read that file.': 'El PC no pudo leer ese archivo.',
  'The PC denied access to that folder.': 'El PC denegó el acceso a esa carpeta.',
  'That path is outside the folders shared from the PC.': 'Esa ruta está fuera de las carpetas compartidas desde el PC.',
  'No host folders are shared on the PC.': 'No hay carpetas del host compartidas en el PC.',
  'Pick a file on the PC first.': 'Elige primero un archivo en el PC.',
  'Pick a model first.': 'Elige primero un modelo.',
  'The CLI harness command failed. Check the gateway log on the PC.':
      'El comando del harness CLI falló. Revisa el registro de la pasarela en el PC.',
  'The CLI harness command timed out.': 'Se agotó el tiempo del comando del harness CLI.',
  'No CLI command is configured on the PC gateway (--cli-command).':
      'No hay comando CLI configurado en la pasarela del PC (--cli-command).',
  'The OpenAI-compatible server rejected the request (check the API key on the PC).':
      'El servidor compatible con OpenAI rechazó la petición (revisa la clave API en el PC).',
  'Remote control is offline. The harness must be running with its control interface enabled (for Bionic: --remote-debugging-port=9222, see scripts/start-bionic-debug.cmd).':
      'El control remoto está sin conexión. El harness debe ejecutarse con la interfaz de control activada (para Bionic: --remote-debugging-port=9222, ver scripts/start-bionic-debug.cmd).',
};
