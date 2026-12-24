// French (fr) UI strings.
// Keys are the English source texts; {0}, {1} are placeholders filled at runtime.
const Map<String, String> l10nFr = {
  // ---- shared / common ----
  'Cancel': 'Annuler',
  'Close': 'Fermer',
  'Save': 'Enregistrer',
  'Retry': 'Réessayer',
  'Refresh': 'Actualiser',
  'Back': 'Retour',
  'Menu': 'Menu',
  'Connect': 'Se connecter',
  'Reconnect': 'Se reconnecter',
  'Update': 'Mettre à jour',
  'Dismiss': 'Masquer',
  'Submit': 'Envoyer',
  'Send': 'Envoyer',
  'Stop': 'Arrêter',
  'Remove': 'Supprimer',
  'Settings': 'Paramètres',
  'Language': 'Langue',
  'System': 'Système',
  'Test': 'Tester',
  'Allow': 'Autoriser',
  'Later': 'Plus tard',
  'Disconnect': 'Se déconnecter',
  'Copied': 'Copié',
  'Update available': 'Mise à jour disponible',
  'Check for updates': 'Rechercher des mises à jour',
  'now': 'à l’instant',
  'Jan': 'janv.',
  'Feb': 'févr.',
  'Mar': 'mars',
  'Apr': 'avr.',
  'May': 'mai',
  'Jun': 'juin',
  'Jul': 'juil.',
  'Aug': 'août',
  'Sep': 'sept.',
  'Oct': 'oct.',
  'Nov': 'nov.',
  'Dec': 'déc.',

  // ---- connection / auth ----
  'Server did not respond': 'Le serveur n’a pas répondu',
  'Cannot reach bridge ({0})': 'Passerelle inaccessible ({0})',
  'TLS handshake failed': 'Échec de la poignée de main TLS',
  'HTTP error: {0}': 'Erreur HTTP : {0}',
  'Access denied: remote control was stopped on the PC or the token is invalid':
      'Accès refusé : le contrôle à distance a été arrêté sur le PC ou le jeton est invalide',
  'Not enough permissions for this action': 'Permissions insuffisantes pour cette action',
  'Bridge error {0}': 'Erreur de la passerelle {0}',
  'Unexpected response from bridge': 'Réponse inattendue de la passerelle',
  'Could not reach the PC ({0})': 'Impossible de joindre le PC ({0})',
  'No remote-control password is set on the PC yet. On the PC open http://127.0.0.1:8787/admin (or run: node bridge/bridge.mjs --set-password).':
      'Aucun mot de passe de contrôle à distance n’est défini sur le PC. Sur le PC, ouvrez http://127.0.0.1:8787/admin (ou exécutez : node bridge/bridge.mjs --set-password).',
  'Wrong password': 'Mot de passe incorrect',
  'The pairing code is wrong or expired. Show a fresh QR code on the PC.':
      'Le code d’appairage est incorrect ou expiré. Affichez un nouveau QR code sur le PC.',
  'Too many wrong attempts. Try again in a few minutes.':
      'Trop de tentatives incorrectes. Réessayez dans quelques minutes.',
  'Could not request access ({0})': 'Impossible de demander l’accès ({0})',
  'Could not revoke access on the PC': 'Impossible de révoquer l’accès sur le PC',
  'Upload timed out': 'Délai d’envoi dépassé',
  'The file is too large (max 25 MB)': 'Le fichier est trop volumineux (max 25 Mo)',
  'This harness does not support attachments':
      'Ce harness ne prend pas en charge les pièces jointes',
  'This device is not allowed to upload files (the "User files" permission is off)':
      'Cet appareil n’est pas autorisé à envoyer des fichiers (la permission « Fichiers utilisateur » est désactivée)',
  'Upload failed ({0})': 'Échec de l’envoi ({0})',

  // ---- connect screen ----
  'PC address': 'Adresse du PC',
  'IP or host:port — no http:// needed.': 'IP ou hôte:port — sans http://.',
  'Remote-control password': 'Mot de passe de contrôle à distance',
  'set on the PC': 'défini sur le PC',
  'Show password': 'Afficher le mot de passe',
  'Hide password': 'Masquer le mot de passe',
  'Device name': 'Nom de l’appareil',
  'Shown on the PC in the approval request': 'Affiché sur le PC dans la demande d’accès',
  'Request access': 'Demander l’accès',
  'How access works': 'Comment fonctionne l’accès',
  '1. Enter the PC address and tap Connect — or tap Scan QR code and scan the pairing QR shown on the PC (http://127.0.0.1:8787/pair). The QR carries a one-time code that works instead of the password.\n2. If the PC remembers this device, you are in — no password needed.\n3. Otherwise enter the remote-control password (set on the PC: node bridge/bridge.mjs --set-password).\n4. On the PC open http://127.0.0.1:8787/admin, choose permissions and press Approve. With “Remember this device” ticked the phone connects without a password next time.\n5. Find hosts on Wi-Fi discovers PocketHarness PCs in your local network. For access outside home Wi-Fi install Tailscale on the PC and phone (free).':
      '1. Saisissez l’adresse du PC et touchez Se connecter — ou touchez Scanner un QR code et scannez le QR d’appairage affiché sur le PC (http://127.0.0.1:8787/pair). Le QR contient un code à usage unique qui remplace le mot de passe.\n2. Si le PC mémorise cet appareil, vous entrez directement — aucun mot de passe nécessaire.\n3. Sinon, saisissez le mot de passe de contrôle à distance (défini sur le PC : node bridge/bridge.mjs --set-password).\n4. Sur le PC, ouvrez http://127.0.0.1:8787/admin, choisissez les permissions et appuyez sur Approuver. Avec « Mémoriser cet appareil » coché, le téléphone se connectera sans mot de passe la prochaine fois.\n5. Trouver des hôtes sur le Wi-Fi découvre les PC PocketHarness sur votre réseau local. Pour l’accès hors du Wi-Fi domestique, installez Tailscale sur le PC et le téléphone (gratuit).',
  'Scan QR code': 'Scanner un QR code',
  'Searching…': 'Recherche…',
  'Find hosts on Wi-Fi': 'Trouver des hôtes sur le Wi-Fi',
  'Forget the QR code': 'Oublier le QR code',
  'Found on this network ({0})': 'Trouvé sur ce réseau ({0})',
  'Save to Quick connect': 'Enregistrer dans Connexion rapide',
  'Quick connect': 'Connexion rapide',
  'Add host': 'Ajouter un hôte',
  'No saved hosts yet. Type an address above and tap “Add host”.':
      'Aucun hôte enregistré. Saisissez une adresse ci-dessus et touchez « Ajouter un hôte ».',
  'Remove from quick connect': 'Retirer de la connexion rapide',
  'Saved hosts will appear here. Add the PC address you connect to most often for one-tap access.':
      'Les hôtes enregistrés apparaîtront ici. Ajoutez l’adresse du PC à laquelle vous vous connectez le plus souvent pour un accès en un geste.',
  'Enter the IP address or host name': 'Saisissez l’adresse IP ou le nom d’hôte',
  'Port must be a number from 1 to 65535': 'Le port doit être un nombre compris entre 1 et 65535',
  'IP address or host': 'Adresse IP ou hôte',
  'Name (optional)': 'Nom (facultatif)',
  'Home PC': 'PC maison',
  'Port': 'Port',
  'Enter the PC address (IP and port), e.g. 100.64.0.10:8787':
      'Saisissez l’adresse du PC (IP et port), p. ex. 100.64.0.10:8787',
  'Enter a valid address, e.g. 100.64.0.10:8787':
      'Saisissez une adresse valide, p. ex. 100.64.0.10:8787',
  'Enter the remote-control password': 'Saisissez le mot de passe de contrôle à distance',
  'No PocketHarness PCs found on this Wi-Fi. Check that the phone and the PC are on the same network and the gateway is running.':
      'Aucun PC PocketHarness trouvé sur ce Wi-Fi. Vérifiez que le téléphone et le PC sont sur le même réseau et que la passerelle est en cours d’exécution.',
  'Saved “{0}” to Quick connect': '« {0} » enregistré dans Connexion rapide',
  '{0} saved hosts': '{0} hôtes enregistrés',
  '{0} saved host': '{0} hôte enregistré',
  'Your AI agent harness in your pocket': 'Votre harness d’agent IA dans votre poche',
  'The PC does not remember this device yet. Enter the remote-control password set on the PC to send an access request.':
      'Le PC ne mémorise pas encore cet appareil. Saisissez le mot de passe de contrôle à distance défini sur le PC pour envoyer une demande d’accès.',
  'Pairing code {0} from the QR will be used instead of the password':
      'Le code d’appairage {0} du QR code sera utilisé à la place du mot de passe',
  'Address from the QR code': 'Adresse du QR code',
  'Address from the QR code ({0})': 'Adresse du QR code ({0})',

  // ---- access pending ----
  'Access denied on the PC.': 'Accès refusé sur le PC.',
  'The request expired after 5 minutes. Try again.':
      'La demande a expiré après 5 minutes. Réessayez.',
  'The request is no longer valid (the bridge may have restarted). Try again.':
      'La demande n’est plus valide (la passerelle a peut-être redémarré). Réessayez.',
  'Waiting for approval on the PC': 'En attente d’approbation sur le PC',
  'Device: {0} · bridge: {1}': 'Appareil : {0} · passerelle : {1}',
  'Approve this request on the PC': 'Approuvez cette demande sur le PC',
  '1. Open http://127.0.0.1:8787/admin in a browser on the PC running the PocketHarness gateway.\n2. In “Access requests” choose permissions for this device: View, Control, Model (and Admin if needed).\n3. Tick “Remember this device” (stays approved until revoked) and press Approve.':
      '1. Ouvrez http://127.0.0.1:8787/admin dans un navigateur sur le PC qui exécute la passerelle PocketHarness.\n2. Dans « Demandes d’accès », choisissez les permissions de cet appareil : Voir, Contrôler, Modèle (et Admin si besoin).\n3. Cochez « Mémoriser cet appareil » (il reste approuvé jusqu’à révocation) et appuyez sur Approuver.',
  'Waiting… request expires in {0}': 'En attente… la demande expire dans {0}',
  'Connection lost, retrying: {0}': 'Connexion perdue, nouvel essai : {0}',
  'Request ID: {0}': 'ID de la demande : {0}',

  // ---- QR scanner ----
  'This is not a PocketHarness pairing QR code':
      'Ce n’est pas un QR code d’appairage PocketHarness',
  'Scan pairing QR': 'Scanner le QR d’appairage',
  'Torch': 'Torche',
  'Switch camera': 'Changer de caméra',
  'Camera permission is needed to scan the QR code. Allow the camera in Android settings, or type the PC address manually.':
      'L’autorisation de la caméra est nécessaire pour scanner le QR code. Autorisez la caméra dans les paramètres Android ou saisissez l’adresse du PC manuellement.',
  'The camera is not available on this device. Type the PC address manually.':
      'La caméra n’est pas disponible sur cet appareil. Saisissez l’adresse du PC manuellement.',
  'Enter address manually': 'Saisir l’adresse manuellement',
  'Point the camera at the QR code on the PC pairing page (http://127.0.0.1:8787/pair)':
      'Dirigez la caméra vers le QR code de la page d’appairage du PC (http://127.0.0.1:8787/pair)',

  // ---- home / projects / sessions ----
  'Remote control was stopped on the PC. Tap Connect to sign in again.':
      'Le contrôle à distance a été arrêté sur le PC. Touchez Se connecter pour vous reconnecter.',
  'Remote control was stopped on the PC. Tap Reconnect to sign in again.':
      'Le contrôle à distance a été arrêté sur le PC. Touchez Se reconnecter pour vous reconnecter.',
  'The PC still does not let this device in. If access was revoked on the PC, tap “Change connection” and request it again with the password.':
      'Le PC n’autorise toujours pas cet appareil. Si l’accès a été révoqué sur le PC, touchez « Changer de connexion » et redemandez-le avec le mot de passe.',
  'The PC still does not let this device in. Wait for the PC to release it (✕ Keep) and tap Reconnect again. If access was revoked, go back and request it again with the password.':
      'Le PC n’autorise toujours pas cet appareil. Attendez que le PC le libère (✕ Garder) et touchez à nouveau Se reconnecter. Si l’accès a été révoqué, revenez en arrière et redemandez-le avec le mot de passe.',
  'Cannot reconnect: {0}': 'Impossible de se reconnecter : {0}',
  'Could not create a new chat': 'Impossible de créer un nouveau chat',
  'The new chat was created, but it is not in the list yet':
      'Le nouveau chat a été créé, mais il n’apparaît pas encore dans la liste',
  'New chat': 'Nouveau chat',
  'New Chat': 'Nouveau chat',
  'Projects': 'Projets',
  'No projects yet': 'Aucun projet pour l’instant',
  'Chats': 'Chats',
  'No chats yet': 'Aucun chat pour l’instant',
  'Disconnected on the PC': 'Déconnecté sur le PC',
  'Cannot reach the bridge': 'Passerelle inaccessible',
  'Change connection': 'Changer de connexion',
  'Update available: v{0}': 'Mise à jour disponible : v{0}',
  'Update available: v{0} (you have {1})': 'Mise à jour disponible : v{0} (vous avez {1})',
  'Hide sub-sessions': 'Masquer les sous-sessions',
  'Sub-sessions ({0})': 'Sous-sessions ({0})',
  'No Project': 'Aucun projet',
  'PC admin': 'Admin PC',
  'Connection': 'Connexion',

  // ---- session screen ----
  'Could not load older messages: {0}': 'Impossible de charger les messages plus anciens : {0}',
  'This device is not allowed to send tasks':
      'Cet appareil n’est pas autorisé à envoyer des tâches',
  '{0} is open in Bionic on the PC — finish the choices there':
      '{0} est ouvert dans Bionic sur le PC — terminez les choix là-bas',
  '{0} is ready in the Bionic composer on the PC — finish and send it there':
      '{0} est prêt dans l’éditeur Bionic sur le PC — terminez et envoyez-le là-bas',
  'Renamed this chat to “{0}”': 'Chat renommé en « {0} »',
  'Rename requested': 'Renommage demandé',
  '{0}: command sent to Bionic': '{0} : commande envoyée à Bionic',
  'Could not run the command': 'Impossible d’exécuter la commande',
  'Add a {0} after {1} — e.g. {2} Project notes':
      'Ajoutez {0} après {1} — p. ex. {2} Notes du projet',
  'Pick a command from the list above': 'Choisissez une commande dans la liste ci-dessus',
  'Added to send queue': 'Ajouté à la file d’envoi',
  'Could not send the message': 'Impossible d’envoyer le message',
  'This device is not allowed to manage the queue':
      'Cet appareil n’est pas autorisé à gérer la file d’attente',
  'Sent, but a copy is still in the queue — remove it manually.':
      'Envoyé, mais une copie est encore dans la file — supprimez-la manuellement.',
  'Could not update the queue': 'Impossible de mettre à jour la file d’attente',
  'Send now?': 'Envoyer maintenant ?',
  'This stops the current turn and sends this queued message right away. The rest of the queue stays queued.':
      'Cela arrête le tour en cours et envoie immédiatement ce message en attente. Le reste de la file reste en attente.',
  'Stop and send': 'Arrêter et envoyer',
  'Edit queued message': 'Modifier le message en attente',
  'Message text': 'Texte du message',
  'This device is not allowed to send attachments':
      'Cet appareil n’est pas autorisé à envoyer des pièces jointes',
  'Up to {0} attachments per message': 'Jusqu’à {0} pièces jointes par message',
  'Speech recognition is not available on this device. Enable Google speech services or use the keyboard.':
      'La reconnaissance vocale n’est pas disponible sur cet appareil. Activez les services vocaux Google ou utilisez le clavier.',
  'Speech recognition is not available on this device':
      'La reconnaissance vocale n’est pas disponible sur cet appareil',
  'Voice input error: {0}': 'Erreur de saisie vocale : {0}',
  'Auto-compact: on at {0} tokens': 'Auto-compact : activé à {0} tokens',
  'Auto-compact: off': 'Auto-compact : désactivé',
  'This device is not allowed to change shell command settings':
      'Cet appareil n’est pas autorisé à modifier les paramètres des commandes shell',
  'Shell mode: {0}': 'Mode shell : {0}',
  'Could not change the shell mode': 'Impossible de changer le mode shell',
  'Could not stop the session': 'Impossible d’arrêter la session',
  'Could not submit the answer': 'Impossible d’envoyer la réponse',
  'Your answer': 'Votre réponse',
  'Tell the agent what to do instead…': 'Dites à l’agent quoi faire à la place…',
  'This device is not allowed to change the model':
      'Cet appareil n’est pas autorisé à changer de modèle',
  'Approval needed in another chat: {0}': 'Approbation requise dans un autre chat : {0}',
  'Approval needed in another chat': 'Approbation requise dans un autre chat',
  'Remote control offline — {0}': 'Contrôle à distance hors ligne — {0}',
  'Remote control is not available for this harness':
      'Le contrôle à distance n’est pas disponible pour ce harness',
  'Send a follow-up message': 'Envoyer un message de suivi',
  'Ask the agent to do something': 'Demandez à l’agent de faire quelque chose',
  'Disconnected — remote control was stopped on the PC.':
      'Déconnecté — le contrôle à distance a été arrêté sur le PC.',
  'View only — this device is not allowed to send tasks or answer approvals':
      'Lecture seule — cet appareil n’est pas autorisé à envoyer des tâches ni à répondre aux approbations',
  'Reconnecting…': 'Reconnexion…',
  'Reconnected': 'Reconnecté',
  'This session has no messages yet': 'Cette session n’a pas encore de messages',
  'Loading…': 'Chargement…',
  'Load older messages': 'Charger les messages plus anciens',
  '{0} new message': '{0} nouveau message',
  '{0} new messages': '{0} nouveaux messages',
  'Jump to latest': 'Aller au plus récent',
  'The agent is waiting for your approval': 'L’agent attend votre approbation',
  '{0} queued': '{0} en attente',
  '{0} entries': '{0} entrées',
  'Live updates': 'Mises à jour en direct',
  'Polling': 'Interrogation',
  'Session': 'Session',

  // ---- native notifications ----
  'Disconnected from {0}': 'Déconnecté de {0}',
  'Remote control was stopped on the PC. Tap to open PocketHarness and reconnect.':
      'Le contrôle à distance a été arrêté sur le PC. Touchez pour ouvrir PocketHarness et vous reconnecter.',
  'Agent error': 'Erreur de l’agent',
  'Agent stopped': 'Agent arrêté',
  'Connected to {0}': 'Connecté à {0}',
  ' · approval needed': ' · approbation requise',
  ' · agent is working': ' · l’agent travaille',
  'Approval not sent': 'Approbation non envoyée',
  'This approval needs a typed answer — open the chat.':
      'Cette approbation nécessite une réponse écrite — ouvrez le chat.',
  'Open PocketHarness to answer the approval.':
      'Ouvrez PocketHarness pour répondre à l’approbation.',

  // ---- composer / queue ----
  'Approval request': 'Demande d’approbation',
  'Answer on the PC — this device is not allowed to answer.':
      'Répondez sur le PC — cet appareil n’est pas autorisé à répondre.',
  'Open the harness on the PC to answer this request.':
      'Ouvrez le harness sur le PC pour répondre à cette demande.',
  'Attach files': 'Joindre des fichiers',
  'Stop dictation': 'Arrêter la dictée',
  'Dictate a message': 'Dicter un message',
  'Add to send queue': 'Ajouter à la file d’envoi',
  'Uploading…': 'Envoi…',
  'Model': 'Modèle',
  'Queued · {0}': 'En attente · {0}',
  'Sent after the current turn': 'Envoyé après le tour en cours',
  '(attachments only)': '(pièces jointes uniquement)',
  '(empty)': '(vide)',
  'Steering': 'Pilotage',
  'Scheduled': 'Planifié',
  'Send now': 'Envoyer maintenant',
  'Cancel steering': 'Annuler le pilotage',
  'Steer after tools': 'Piloter après les outils',
  'Edit from the PC (message has attachments)':
      'Modifier depuis le PC (le message a des pièces jointes)',
  'Remove from queue': 'Retirer de la file',

  // ---- transcript / tool blocks ----
  'Worked': 'A travaillé',
  'Worked for {0}': 'A travaillé {0}',
  'Called {0} tool': '{0} outil appelé',
  'Called {0} tools': '{0} outils appelés',
  'read {0} file': '{0} fichier lu',
  'read {0} files': '{0} fichiers lus',
  'edited {0} file': '{0} fichier modifié',
  'edited {0} files': '{0} fichiers modifiés',
  'Reasoned': 'Raisonné',
  'Interrupted': 'Interrompu',
  'failed': 'échoué',
  'Image unavailable': 'Image indisponible',
  'Waiting for result…': 'En attente du résultat…',
  'Showing {0}k of {1}k characters': '{0}k sur {1}k caractères affichés',
  '(no output)': '(aucune sortie)',
  'Waiting for an answer on the PC': 'En attente d’une réponse sur le PC',
  'Sub-session': 'Sous-session',

  // ---- attachments ----
  'Could not load the user storage': 'Impossible de charger le stockage utilisateur',
  'Could not list the folder on the PC': 'Impossible de lister le dossier sur le PC',
  'Upload to user storage': 'Envoyer vers le stockage utilisateur',
  'Could not open the file picker': 'Impossible d’ouvrir le sélecteur de fichiers',
  '{0}: the file is empty': '{0} : le fichier est vide',
  '{0}: larger than 25 MB': '{0} : plus de 25 Mo',
  '{0}: upload failed': '{0} : échec de l’envoi',
  'Could not delete the file from the user storage':
      'Impossible de supprimer le fichier du stockage utilisateur',
  '{0} of {1}': '{0} sur {1}',
  'User storage': 'Stockage utilisateur',
  'Host storage': 'Stockage de l’hôte',
  'Upload from this phone': 'Envoyer depuis ce téléphone',
  'Files stay on the PC for a week and can be attached to any task.':
      'Les fichiers restent sur le PC pendant une semaine et peuvent être joints à n’importe quelle tâche.',
  'User storage is empty': 'Le stockage utilisateur est vide',
  'Upload a file from this phone — it will be attached to your next message and kept here.':
      'Envoyez un fichier depuis ce téléphone — il sera joint à votre prochain message et conservé ici.',
  'Delete from storage': 'Supprimer du stockage',
  'Up one folder': 'Dossier parent',
  'Home': 'Accueil',
  'Folder': 'Dossier',
  'This folder is empty': 'Ce dossier est vide',
  'Pick another folder on the left or go up.': 'Choisissez un autre dossier à gauche ou remontez.',
  'Showing the first 500 entries — open a subfolder to see the rest.':
      'Les 500 premiers éléments sont affichés — ouvrez un sous-dossier pour voir le reste.',
  'Attachments are off for this device': 'Les pièces jointes sont désactivées pour cet appareil',
  'File access is a separate permission on the PC:\n• User files — upload from this phone and attach those files\n• Host files — browse folders on the PC and attach files from there\n\nOn the PC open http://127.0.0.1:8787/admin, find this device and tick the permissions you need. They apply immediately.':
      'L’accès aux fichiers est une permission distincte sur le PC :\n• Fichiers utilisateur — envoyer depuis ce téléphone et joindre ces fichiers\n• Fichiers de l’hôte — parcourir les dossiers du PC et y joindre des fichiers\n\nSur le PC, ouvrez http://127.0.0.1:8787/admin, trouvez cet appareil et cochez les permissions nécessaires. Elles s’appliquent immédiatement.',

  // ---- auto-compact ----
  'Enter {0}–{1} tokens': 'Saisissez {0}–{1} tokens',
  'Auto-compact': 'Auto-compact',
  'Send /compact automatically when the context grows too large':
      'Envoyer /compact automatiquement quand le contexte devient trop grand',
  'Auto-compact for this session': 'Auto-compact pour cette session',
  'Runs /compact for this chat only, when the agent is idle.':
      'Exécute /compact pour ce chat uniquement, quand l’agent est inactif.',
  'Context limit (tokens)': 'Limite de contexte (tokens)',
  'When the context reaches this many tokens, PocketHarness sends /compact to this chat.':
      'Quand le contexte atteint ce nombre de tokens, PocketHarness envoie /compact à ce chat.',
  'When the context reaches this many tokens, PocketHarness sends /compact to this chat. Now: {0} tokens.':
      'Quand le contexte atteint ce nombre de tokens, PocketHarness envoie /compact à ce chat. Actuellement : {0} tokens.',

  // ---- limits / billing ----
  '{0}% remaining': '{0} % restants',
  'Could not load the usage limits': 'Impossible de charger les limites d’utilisation',
  'The usage limits come from the PC gateway (view permission).':
      'Les limites d’utilisation proviennent de la passerelle du PC (permission Voir).',
  'No usage limits for this harness': 'Aucune limite d’utilisation pour ce harness',
  'This harness does not report a plan or weekly limits.':
      'Ce harness ne communique ni forfait ni limites hebdomadaires.',
  'No billing data yet': 'Aucune donnée de facturation pour l’instant',
  'The harness has not cached the account usage. Open Billing once in the harness on the PC, then refresh.':
      'Le harness n’a pas encore mis en cache l’utilisation du compte. Ouvrez Facturation une fois dans le harness sur le PC, puis actualisez.',
  'Billing': 'Facturation',
  'Your plan': 'Votre forfait',
  'Usage limit': 'Limite d’utilisation',
  'Updated {0}': 'Mis à jour {0}',
  'Billing account': 'Compte de facturation',
  'Cloud inference requests are billed to your account.':
      'Les requêtes d’inférence cloud sont facturées sur votre compte.',
  '5-hour usage limit': 'Limite de 5 heures',
  'Weekly usage limit': 'Limite hebdomadaire',
  'Resets {0}': 'Réinitialisation {0}',
  'Organization': 'Organisation',
  'Personal': 'Personnel',

  // ---- model sheet / shell modes / slash panel ----
  'Could not load the model list': 'Impossible de charger la liste des modèles',
  'Could not load the model list: {0}': 'Impossible de charger la liste des modèles : {0}',
  'Could not switch the model': 'Impossible de changer de modèle',
  'Could not change reasoning': 'Impossible de changer le niveau de raisonnement',
  'Refresh models': 'Actualiser les modèles',
  'Filter models': 'Filtrer les modèles',
  'REASONING': 'RAISONNEMENT',
  'No model list available': 'Aucune liste de modèles disponible',
  'No models match': 'Aucun modèle ne correspond',
  'Max': 'Max',
  'High': 'Élevé',
  'Medium': 'Moyen',
  'Low': 'Faible',
  'Minimal': 'Minimal',
  'Off': 'Désactivé',
  'Don\'t allow shell commands': 'Ne pas autoriser les commandes shell',
  'Ask every time': 'Demander à chaque fois',
  'Get asked to review each command': 'Être invité à examiner chaque commande',
  'Auto Review': 'Vérification auto',
  'Agent reviews commands for you': 'L’agent vérifie les commandes pour vous',
  'Allow all': 'Tout autoriser',
  'Allow the agent to run any command': 'Autoriser l’agent à exécuter n’importe quelle commande',
  'Command approval settings': 'Paramètres d’approbation des commandes',
  'How the agent may run shell commands in this chat':
      'Comment l’agent peut exécuter des commandes shell dans ce chat',
  'Loading commands…': 'Chargement des commandes…',
  'Opens in the harness on the PC': 'S’ouvre dans le harness sur le PC',
  'Type a {0} and tap Send — e.g. {1} Project notes':
      'Saisissez {0} et touchez Envoyer — p. ex. {1} Notes du projet',
  'Tap Send to rename this chat to “{0}”': 'Touchez Envoyer pour renommer ce chat en « {0} »',
  'Opens {0} in the harness on the PC — tap Send to open it there':
      'Ouvre {0} dans le harness sur le PC — touchez Envoyer pour l’ouvrir là-bas',
  'Tap Send to run this command in the harness (it is not sent to the model)':
      'Touchez Envoyer pour exécuter cette commande dans le harness (elle n’est pas envoyée au modèle)',

  // ---- menu drawer / connection details ----
  'Disconnect from {0}?\n\nThis device is remembered on the PC, so you can reconnect without a password. “Revoke access” also removes this device on the PC: next time you will need the remote-control password and approval.':
      'Se déconnecter de {0} ?\n\nCet appareil est mémorisé sur le PC, vous pouvez donc vous reconnecter sans mot de passe. « Révoquer l’accès » supprime aussi cet appareil sur le PC : la prochaine fois, il faudra le mot de passe de contrôle à distance et une approbation.',
  'Revoke access': 'Révoquer l’accès',
  'Could not revoke access on the PC: {0}': 'Impossible de révoquer l’accès sur le PC : {0}',
  'Paired device': 'Appareil appairé',
  'View': 'Voir',
  'Control': 'Contrôler',
  'Admin': 'Admin',
  'User files': 'Fichiers utilisateur',
  'Host files': 'Fichiers de l’hôte',
  'No permissions': 'Aucune permission',
  'Bridge': 'Passerelle',
  'PC': 'PC',
  'Device': 'Appareil',
  'Access': 'Accès',
  'Connection & access': 'Connexion et accès',
  'Change host / add host': 'Changer d’hôte / ajouter un hôte',
  'Auto-reconnect after Stop: on': 'Reconnexion auto après Stop : activée',
  'Auto-reconnect after Stop: off': 'Reconnexion auto après Stop : désactivée',
  'QUICK CONNECT': 'CONNEXION RAPIDE',
  'Saved hosts appear here for one-tap switching. Open the connect screen to add one.':
      'Les hôtes enregistrés apparaissent ici pour basculer en un geste. Ouvrez l’écran de connexion pour en ajouter un.',
  'Usage limits': 'Limites d’utilisation',
  'Plan and weekly limits': 'Forfait et limites hebdomadaires',
  'PocketHarness {0} is available': 'PocketHarness {0} est disponible',
  'PocketHarness {0} is available · you have {1}':
      'PocketHarness {0} est disponible · vous avez {1}',

  // ---- settings ----
  'Notifications': 'Notifications',
  'Background connection': 'Connexion en arrière-plan',
  'Auto-reconnect after Stop on the PC': 'Reconnexion auto après Stop sur le PC',
  'Off: after the PC stops remote control and keeps this device remembered (✕), PocketHarness stays disconnected until you tap Reconnect. On: it signs back in by itself when the PC lets it.':
      'Désactivé : après que le PC a arrêté le contrôle à distance et gardé cet appareil mémorisé (✕), PocketHarness reste déconnecté jusqu’à ce que vous touchiez Se reconnecter. Activé : il se reconnecte tout seul quand le PC l’autorise.',
  'Agent notifications': 'Notifications de l’agent',
  'Local alerts on this phone: the agent is working, needs approval, finished or failed.':
      'Alertes locales sur ce téléphone : l’agent travaille, a besoin d’une approbation, a terminé ou a échoué.',
  'Agent is working': 'L’agent travaille',
  'Shown while a turn runs in the background, with a Stop button.':
      'Affiché pendant qu’un tour s’exécute en arrière-plan, avec un bouton Arrêter.',
  'Approval needed': 'Approbation requise',
  'The approval choices (Approve / Deny) become notification buttons.':
      'Les choix d’approbation (Approuver / Refuser) deviennent des boutons de notification.',
  'Agent finished': 'Agent terminé',
  'Finished, stopped or hit an error. Tap the alert to open the chat.':
      'Terminé, arrêté ou erreur. Touchez l’alerte pour ouvrir le chat.',
  'Only when the app is in the background': 'Uniquement quand l’app est en arrière-plan',
  'Off: alerts also arrive while you are looking at PocketHarness.':
      'Désactivé : les alertes arrivent aussi pendant que vous regardez PocketHarness.',
  'Keep the connection alive in the background': 'Garder la connexion active en arrière-plan',
  'Android shows an ongoing "Connected to <PC>" notification (low importance) and keeps live updates and alerts coming while the app is not on screen. Off: the connection may pause when you leave the app.':
      'Android affiche une notification permanente « Connecté à <PC> » (importance faible) et maintient les mises à jour en direct et les alertes quand l’app n’est pas à l’écran. Désactivé : la connexion peut se mettre en pause quand vous quittez l’app.',
  'System notifications are allowed': 'Les notifications système sont autorisées',
  'Android blocks notifications for PocketHarness, so alerts cannot appear yet.':
      'Android bloque les notifications pour PocketHarness, les alertes ne peuvent donc pas encore apparaître.',
  'Notifications work — alerts from your agent will appear here.':
      'Les notifications fonctionnent — les alertes de votre agent apparaîtront ici.',

  // ---- update dialog / updater ----
  'Checking for updates…': 'Recherche de mises à jour…',
  'You have the latest version ({0})': 'Vous avez la dernière version ({0})',
  'PocketHarness {0} is available. You have {1}.':
      'PocketHarness {0} est disponible. Vous avez {1}.',
  'Download size: {0}': 'Taille du téléchargement : {0}',
  'This release has no APK attached. Open GitHub Releases to download it manually.':
      'Cette version n’a pas d’APK joint. Ouvrez GitHub Releases pour la télécharger manuellement.',
  'What\'s new': 'Nouveautés',
  'Allow app installs': 'Autoriser l’installation d’apps',
  'Android needs your permission to install updates for PocketHarness. Open the settings, enable "Allow from this source", come back and tap Update again — the APK is already downloaded.':
      'Android a besoin de votre permission pour installer les mises à jour de PocketHarness. Ouvrez les paramètres, activez « Autoriser depuis cette source », revenez et touchez à nouveau Mettre à jour — l’APK est déjà téléchargée.',
  'Open settings': 'Ouvrir les paramètres',
  'Download failed. Check the connection and try again.':
      'Échec du téléchargement. Vérifiez la connexion et réessayez.',
  '{0} downloaded': '{0} téléchargé',
  'Downloading {0}': 'Téléchargement de {0}',
  'Update check failed. Check the internet connection.':
      'Échec de la recherche de mise à jour. Vérifiez la connexion Internet.',
  'Update server did not respond. Check the internet connection.':
      'Le serveur de mise à jour n’a pas répondu. Vérifiez la connexion Internet.',
  'No internet connection to check for updates.':
      'Pas de connexion Internet pour rechercher des mises à jour.',
  'Update check failed: {0}': 'Échec de la recherche de mise à jour : {0}',
  'GitHub rate limit reached. Try again in a few minutes.':
      'Limite de requêtes GitHub atteinte. Réessayez dans quelques minutes.',
  'Update check failed (HTTP {0}).': 'Échec de la recherche de mise à jour (HTTP {0}).',
  'Unexpected response from the update server.': 'Réponse inattendue du serveur de mise à jour.',
  'This release has no APK attached.': 'Cette version n’a pas d’APK joint.',
  'The release APK link is not valid.': 'Le lien de l’APK de la version n’est pas valide.',
  'Download server did not respond.': 'Le serveur de téléchargement n’a pas répondu.',
  'No internet connection to download the update.':
      'Pas de connexion Internet pour télécharger la mise à jour.',
  'Download failed: {0}': 'Échec du téléchargement : {0}',
  'Download failed (HTTP {0}).': 'Échec du téléchargement (HTTP {0}).',
  'Download cancelled.': 'Téléchargement annulé.',
  'Download interrupted. Check the connection and try again.':
      'Téléchargement interrompu. Vérifiez la connexion et réessayez.',
  'The downloaded file is incomplete. Try again.':
      'Le fichier téléchargé est incomplet. Réessayez.',
  'Could not save the update file.': 'Impossible d’enregistrer le fichier de mise à jour.',

  // ---- voice problems ----
  'Microphone is still not allowed. Enable it in the app settings.':
      'Le micro n’est toujours pas autorisé. Activez-le dans les paramètres de l’app.',
  'Microphone permission is off': 'L’autorisation du micro est désactivée',
  'PocketHarness is not allowed to use the microphone right now. Allow Microphone for PocketHarness and tap the mic button again.':
      'PocketHarness n’est pas autorisé à utiliser le micro pour le moment. Autorisez le micro pour PocketHarness et touchez à nouveau le bouton micro.',
  'Allow microphone': 'Autoriser le micro',
  'App settings': 'Paramètres de l’app',
  'Microphone is blocked by the system': 'Le micro est bloqué par le système',
  'The permission is granted, but the system privacy switch (AppOps) still blocks the microphone for PocketHarness. Open the app settings and allow Microphone there; on Xiaomi/MIUI also check Privacy protection → Microphone access.':
      'L’autorisation est accordée, mais l’interrupteur de confidentialité du système (AppOps) bloque encore le micro pour PocketHarness. Ouvrez les paramètres de l’app et autorisez le micro ; sur Xiaomi/MIUI, vérifiez aussi Protection de la vie privée → Accès au micro.',
  'Voice input settings': 'Paramètres de saisie vocale',
  'Speech recognition is set up wrongly': 'La reconnaissance vocale est mal configurée',
  'PocketHarness is selected as the phone\'s speech recognition service, but it is not one. Choose another recognizer — for example Google speech services — in Voice input settings.':
      'PocketHarness est sélectionné comme service de reconnaissance vocale du téléphone, mais ce n’en est pas un. Choisissez un autre moteur — par exemple les services vocaux Google — dans les paramètres de saisie vocale.',
  'Speech service has no microphone permission':
      'Le service de reconnaissance n’a pas l’autorisation du micro',
  'PocketHarness has the microphone, but the phone\'s recognition service “{0}” is denied its own Microphone permission, so it refuses every request. Allow Microphone for it, or switch to another recognizer (for example Google speech services) in Voice input settings.':
      'PocketHarness a le micro, mais le service de reconnaissance du téléphone « {0} » n’a pas sa propre autorisation Micro, il refuse donc chaque demande. Autorisez le micro pour lui ou passez à un autre moteur (par exemple les services vocaux Google) dans les paramètres de saisie vocale.',
  'PocketHarness has the microphone, but the phone\'s recognition service “{0}” ({1}) is denied its own Microphone permission, so it refuses every request. Allow Microphone for it, or switch to another recognizer (for example Google speech services) in Voice input settings.':
      'PocketHarness a le micro, mais le service de reconnaissance du téléphone « {0} » ({1}) n’a pas sa propre autorisation Micro, il refuse donc chaque demande. Autorisez le micro pour lui ou passez à un autre moteur (par exemple les services vocaux Google) dans les paramètres de saisie vocale.',
  'Allow microphone for {0}': 'Autoriser le micro pour {0}',
  'No speech recognition service': 'Aucun service de reconnaissance vocale',
  'The phone has no speech recognition service selected. Install or enable Google speech services, then pick it in Voice input settings.':
      'Aucun service de reconnaissance vocale n’est sélectionné sur le téléphone. Installez ou activez les services vocaux Google, puis choisissez-les dans les paramètres de saisie vocale.',
  'Voice input was refused': 'La saisie vocale a été refusée',
  'The recognition service “{0}” refused the microphone (error_permission). Grant Microphone access to it, or switch to another recognizer — for example Google speech services — in Voice input settings.':
      'Le service de reconnaissance « {0} » a refusé le micro (error_permission). Accordez-lui l’accès au micro ou passez à un autre moteur — par exemple les services vocaux Google — dans les paramètres de saisie vocale.',
  '{0} settings': 'Paramètres {0}',

  // ---- control errors ----
  'Something went wrong': 'Une erreur s’est produite',
  'This chat is not in the harness sidebar. Sub-sessions and hidden chats can only be controlled from the PC.':
      'Ce chat n’est pas dans la barre latérale du harness. Les sous-sessions et les chats masqués ne peuvent être contrôlés que depuis le PC.',
  'The harness did not switch to this chat. Try again.':
      'Le harness n’a pas basculé vers ce chat. Réessayez.',
  'The harness switched chats while sending. Try again.':
      'Le harness a changé de chat pendant l’envoi. Réessayez.',
  'Could not type into the harness composer. Try again.':
      'Impossible de saisir dans l’éditeur du harness. Réessayez.',
  'The Send button is not available right now.':
      'Le bouton Envoyer n’est pas disponible pour le moment.',
  'Could not open the model picker in the harness.':
      'Impossible d’ouvrir le sélecteur de modèle dans le harness.',
  'Could not open the reasoning menu in the harness.':
      'Impossible d’ouvrir le menu de raisonnement dans le harness.',
  'This model is not available in the harness.': 'Ce modèle n’est pas disponible dans le harness.',
  'This reasoning level is not available for the selected model.':
      'Ce niveau de raisonnement n’est pas disponible pour le modèle sélectionné.',
  'This approval is no longer pending.': 'Cette approbation n’est plus en attente.',
  'The approval choice was not found in the harness.':
      'Le choix d’approbation est introuvable dans le harness.',
  'The session is not running.': 'La session n’est pas en cours.',
  'Could not find the New Chat button in the harness.':
      'Le bouton Nouveau chat est introuvable dans le harness.',
  'The harness did not open a new chat. Try again.':
      'Le harness n’a pas ouvert de nouveau chat. Réessayez.',
  'Remote control is not available.': 'Le contrôle à distance n’est pas disponible.',
  'The harness composer is not ready. Try again.':
      'L’éditeur du harness n’est pas prêt. Réessayez.',
  'Session id is missing.': 'L’ID de session est manquant.',
  'This harness does not support this action.': 'Ce harness ne prend pas en charge cette action.',
  'The harness on the PC is not reachable.': 'Le harness sur le PC est injoignable.',
  'The session is still working. Wait for it to finish or stop it first.':
      'La session travaille encore. Attendez qu’elle se termine ou arrêtez-la d’abord.',
  'The session started working again. Try Send now once more.':
      'La session a recommencé à travailler. Touchez à nouveau Envoyer maintenant.',
  'This queued message is no longer in the queue.':
      'Ce message en attente n’est plus dans la file.',
  'Queued message id is missing.': 'L’ID du message en attente est manquant.',
  'The message text is empty.': 'Le texte du message est vide.',
  'Messages with attachments can only be removed from the queue; edit or send them from the PC.':
      'Les messages avec pièces jointes ne peuvent être que retirés de la file ; modifiez-les ou envoyez-les depuis le PC.',
  'Could not find that queued message in the harness. Refresh and try again.':
      'Ce message en attente est introuvable dans le harness. Actualisez et réessayez.',
  'The harness did not remove the queued message in time. Try again.':
      'Le harness n’a pas retiré le message en attente à temps. Réessayez.',
  'Unknown shell-command policy.': 'Politique de commandes shell inconnue.',
  'The current turn did not stop in time. Try again.':
      'Le tour en cours ne s’est pas arrêté à temps. Réessayez.',
  'This command is not supported by the harness.':
      'Cette commande n’est pas prise en charge par le harness.',
  'The harness menu does not have this command right now.':
      'Le menu du harness n’a pas cette commande pour le moment.',
  'Could not open the command menu in the harness. Try again.':
      'Impossible d’ouvrir le menu des commandes dans le harness. Réessayez.',
  'The harness did not run the command. Try again.':
      'Le harness n’a pas exécuté la commande. Réessayez.',
  'This command does not take any text after it.':
      'Cette commande n’accepte aucun texte après elle.',
  'Could not fill the rename dialog in the harness. Try again.':
      'Impossible de remplir la boîte de renommage dans le harness. Réessayez.',
  'An attached file is no longer available. Attach it again.':
      'Un fichier joint n’est plus disponible. Joignez-le à nouveau.',
  'Too many attachments for one message (max 8).':
      'Trop de pièces jointes pour un message (max 8).',
  'Attachments are too large (max 30 MB per message).':
      'Les pièces jointes sont trop volumineuses (max 30 Mo par message).',
  'The file is too large (max 25 MB).': 'Le fichier est trop volumineux (max 25 Mo).',
  'The file is no longer on the PC. Pick it again from host storage.':
      'Le fichier n’est plus sur le PC. Sélectionnez-le à nouveau dans le stockage de l’hôte.',
  'That path on the PC is a folder, not a file.':
      'Ce chemin sur le PC est un dossier, pas un fichier.',
  'The file on the PC is larger than 25 MB.': 'Le fichier sur le PC dépasse 25 Mo.',
  'The PC could not read that file.': 'Le PC n’a pas pu lire ce fichier.',
  'The PC denied access to that folder.': 'Le PC a refusé l’accès à ce dossier.',
  'That path is outside the folders shared from the PC.':
      'Ce chemin se trouve hors des dossiers partagés depuis le PC.',
  'No host folders are shared on the PC.': 'Aucun dossier de l’hôte n’est partagé sur le PC.',
  'Pick a file on the PC first.': 'Choisissez d’abord un fichier sur le PC.',
  'Pick a model first.': 'Choisissez d’abord un modèle.',
  'The CLI harness command failed. Check the gateway log on the PC.':
      'La commande du harness CLI a échoué. Vérifiez le journal de la passerelle sur le PC.',
  'The CLI harness command timed out.': 'Délai dépassé pour la commande du harness CLI.',
  'No CLI command is configured on the PC gateway (--cli-command).':
      'Aucune commande CLI n’est configurée sur la passerelle du PC (--cli-command).',
  'The OpenAI-compatible server rejected the request (check the API key on the PC).':
      'Le serveur compatible OpenAI a rejeté la requête (vérifiez la clé API sur le PC).',
  'Remote control is offline. The harness must be running with its control interface enabled (for Bionic: --remote-debugging-port=9222, see scripts/start-bionic-debug.cmd).':
      'Le contrôle à distance est hors ligne. Le harness doit fonctionner avec son interface de contrôle activée (pour Bionic : --remote-debugging-port=9222, voir scripts/start-bionic-debug.cmd).',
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
  'Check for updates automatically': 'Check for updates automatically',
  'Ask GitHub Releases when the app opens and every 4 hours while it runs, and highlight new versions in the menu. Turn off to check only with the manual button.': 'Ask GitHub Releases when the app opens and every 4 hours while it runs, and highlight new versions in the menu. Turn off to check only with the manual button.',
  'View image': 'View image',
  'Theme': 'Thème',
  'Light, dark, follow the phone or your own colours.': 'Clair, sombre, comme le téléphone ou vos propres couleurs.',
  'Light': 'Clair',
  'Dark': 'Sombre',
  'Custom': 'Personnalisé',
  'Customise theme': 'Personnaliser le thème',
  'Custom theme': 'Thème personnalisé',
  'Background': 'Arrière-plan',
  'Panel': 'Panneau',
  'Text colour': 'Couleur du texte',
  'Messages, headings and labels. Secondary text follows automatically.': 'Messages, titres et libellés. Le texte secondaire s’adapte automatiquement.',
  'Default': 'Par défaut',
  'White': 'Blanc',
  'Soft grey': 'Gris doux',
  'Warm': 'Chaud',
  'Blue tint': 'Teinte bleue',
  'Pink tint': 'Teinte rose',
  'Agent reply in your colours': 'Réponse de l’agent dans vos couleurs',
  'Message…': 'Message…',
  'The agent reply looks like this.': 'La réponse de l’agent ressemble à ceci.',
  'Secondary text follows the main colour.': 'Le texte secondaire suit la couleur principale.',
  'Role': 'Rôle',
  'How do you want to use PocketHarness?': 'Comment souhaitez-vous utiliser PocketHarness ?',
  'Choose a role. You can switch at any time in the menu.': 'Choisissez un rôle. Vous pouvez le changer à tout moment dans le menu.',
  'Control my PC': 'Contrôler mon PC',
  'Connect to a PC running PocketHarness and drive your AI agent from this phone: chats, models, queue, attachments and more.': 'Connectez-vous à un PC exécutant PocketHarness et pilotez votre agent IA depuis ce téléphone : discussions, modèles, file d\'attente, pièces jointes et plus.',
  'Use this phone from my PC': 'Utiliser ce téléphone depuis mon PC',
  'Let the AI agent on your PC see this phone\'s screen, tap and type, run shell commands and open apps. You stay in control and can stop hosting at any time.': 'Autorisez l\'agent IA sur votre PC à voir l\'écran de ce téléphone, à toucher, à saisir du texte, à exécuter des commandes shell et à ouvrir des applications. Vous gardez le contrôle et pouvez arrêter l\'hébergement à tout moment.',
  'Host mode explains every Android permission before turning it on. Commands come only from the PC you paired with, and the connection is started by this phone.': 'Le mode hôte explique chaque autorisation Android avant de l\'activer. Les commandes ne viennent que du PC associé et la connexion est lancée par ce téléphone.',
  'Phone host': 'Téléphone hôte',
  'Change role': 'Changer de rôle',
  'Screen capture was not allowed.': 'La capture d\'écran n\'a pas été autorisée.',
  'Could not open Android settings.': 'Impossible d\'ouvrir les paramètres Android.',
  'Hosting is active': 'Hébergement actif',
  'The PC agent can control this phone while this screen is open.': 'L\'agent IA sur le PC peut contrôler ce téléphone tant que cet écran est ouvert.',
  'Connecting to the PC…': 'Connexion au PC…',
  'Stopped on the PC': 'Arrêté sur le PC',
  'The PC stopped remote control for this phone. Tap Reconnect to host again.': 'Le PC a arrêté le contrôle à distance de ce téléphone. Touchez Reconnecter pour héberger à nouveau.',
  'Host permission is missing': 'Autorisation d\'hôte manquante',
  'On the PC open the admin page, find this device and tick “Host mode”, then tap Check again.': 'Sur le PC, ouvrez la page d\'administration, trouvez cet appareil, cochez « Mode hôte », puis touchez Vérifier à nouveau.',
  'Check again': 'Vérifier à nouveau',
  'Cannot reach the PC': 'Impossible de joindre le PC',
  'Not hosting': 'Hébergement arrêté',
  'Nothing is shared with the PC right now.': 'Rien n\'est partagé avec le PC pour l\'instant.',
  'Try again': 'Réessayer',
  'Stop hosting': 'Arrêter l\'hébergement',
  'Start hosting': 'Démarrer l\'hébergement',
  'Permissions on this phone': 'Autorisations sur ce téléphone',
  'Screen capture': 'Capture d\'écran',
  'The agent can see the screen': 'L\'agent peut voir l\'écran',
  'Accessibility': 'Accessibilité',
  'Tap, swipe, type and read the screen': 'Toucher, balayer, saisir et lire l\'écran',
  'Shell commands': 'Commandes shell',
  'Inside the PocketHarness app sandbox (not root)': 'Dans le bac à sable de l\'application PocketHarness (pas root)',
  'On': 'Activé',
  'Recent commands from the PC': 'Dernières commandes du PC',
  'No commands yet. Ask the agent on your PC to use the phone tools.': 'Aucune commande pour l\'instant. Demandez à l\'agent sur le PC d\'utiliser les outils du téléphone.',
  'Before you start hosting': 'Avant de commencer l\'hébergement',
  'PocketHarness needs two Android permissions to let the agent on your PC work with this phone. Here is exactly what each one is for.': 'PocketHarness a besoin de deux autorisations Android pour que l\'agent sur votre PC puisse travailler avec ce téléphone. Voici exactement à quoi sert chacune.',
  'Screen': 'Écran',
  'Lets the agent on your PC see what is on this phone\'s screen. Android asks you to confirm every time you start sharing.': 'Permet à l\'agent sur votre PC de voir ce qui est affiché sur l\'écran de ce téléphone. Android vous demande de confirmer à chaque fois que vous lancez le partage.',
  'Lets it tap, swipe, type and read the screen. Android warns about this permission because it is powerful — PocketHarness uses it only for commands from your paired PC while you are hosting.': 'Permet de toucher, balayer, saisir du texte et lire l\'écran. Android prévient au sujet de cette autorisation car elle est très puissante — PocketHarness l\'utilise uniquement pour les commandes venant de votre PC associé pendant l\'hébergement.',
  'Shell inside the app': 'Shell dans l\'application',
  'Lets it run commands in PocketHarness\'s own app sandbox (not root).': 'Permet d\'exécuter des commandes dans le bac à sable de PocketHarness (pas root).',
  'Nothing is shared until you start hosting. Stop at any time with the Stop hosting button or the notification.': 'Rien n\'est partagé tant que vous n\'avez pas démarré l\'hébergement. Arrêtez à tout moment avec le bouton Arrêter l\'hébergement ou la notification.',
  'Got it': 'Compris',
  'Phone host mode': 'Mode téléphone hôte',
  'This phone will be controlled by the PC agent after you connect.': 'Après la connexion, ce téléphone sera contrôlé par l\'agent IA sur le PC.',
  'Change': 'Changer',
  'This phone asked to act as a host: tick “Host mode” in the request.': 'Ce téléphone demande à être hôte : cochez « Mode hôte » dans la demande.',
  'Host mode': 'Mode hôte',
  // ---- phone host: Android restricted settings hint ----
  'If Android blocks the Accessibility switch for apps installed from an APK: open App info → ⋮ → Allow restricted settings.': 'Si Android bloque le commutateur d\'accessibilité pour les applis installées depuis un APK : ouvrez Infos sur l\'appli → ⋮ → Autoriser les paramètres restreints.',
  'App info': 'Infos sur l\'appli',
};
