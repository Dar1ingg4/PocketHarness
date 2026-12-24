// Portuguese (pt) UI strings.
// Keys are the English source texts; {0}, {1} are placeholders filled at runtime.
const Map<String, String> l10nPt = {
  // ---- shared / common ----
  'Cancel': 'Cancelar',
  'Close': 'Fechar',
  'Save': 'Salvar',
  'Retry': 'Tentar novamente',
  'Refresh': 'Atualizar',
  'Back': 'Voltar',
  'Menu': 'Menu',
  'Connect': 'Conectar',
  'Reconnect': 'Reconectar',
  'Update': 'Atualizar',
  'Dismiss': 'Dispensar',
  'Submit': 'Enviar',
  'Send': 'Enviar',
  'Stop': 'Parar',
  'Remove': 'Remover',
  'Settings': 'Configurações',
  'Language': 'Idioma',
  'System': 'Sistema',
  'Test': 'Testar',
  'Allow': 'Permitir',
  'Later': 'Mais tarde',
  'Disconnect': 'Desconectar',
  'Copied': 'Copiado',
  'Update available': 'Atualização disponível',
  'Check for updates': 'Verificar atualizações',
  'now': 'agora',
  'Jan': 'jan',
  'Feb': 'fev',
  'Mar': 'mar',
  'Apr': 'abr',
  'May': 'mai',
  'Jun': 'jun',
  'Jul': 'jul',
  'Aug': 'ago',
  'Sep': 'set',
  'Oct': 'out',
  'Nov': 'nov',
  'Dec': 'dez',

  // ---- connection / auth ----
  'Server did not respond': 'O servidor não respondeu',
  'Cannot reach bridge ({0})': 'Não foi possível alcançar o gateway ({0})',
  'TLS handshake failed': 'Falha no handshake TLS',
  'HTTP error: {0}': 'Erro HTTP: {0}',
  'Access denied: remote control was stopped on the PC or the token is invalid':
      'Acesso negado: o controle remoto foi interrompido no PC ou o token é inválido',
  'Not enough permissions for this action': 'Permissões insuficientes para esta ação',
  'Bridge error {0}': 'Erro do gateway {0}',
  'Unexpected response from bridge': 'Resposta inesperada do gateway',
  'Could not reach the PC ({0})': 'Não foi possível alcançar o PC ({0})',
  'No remote-control password is set on the PC yet. On the PC open http://127.0.0.1:8787/admin (or run: node bridge/bridge.mjs --set-password).':
      'Ainda não há uma senha de controle remoto definida no PC. No PC, abra http://127.0.0.1:8787/admin (ou execute: node bridge/bridge.mjs --set-password).',
  'Wrong password': 'Senha incorreta',
  'The pairing code is wrong or expired. Show a fresh QR code on the PC.':
      'O código de pareamento está incorreto ou expirou. Mostre um novo QR code no PC.',
  'Too many wrong attempts. Try again in a few minutes.':
      'Muitas tentativas incorretas. Tente novamente em alguns minutos.',
  'Could not request access ({0})': 'Não foi possível solicitar acesso ({0})',
  'Could not revoke access on the PC': 'Não foi possível revogar o acesso no PC',
  'Upload timed out': 'Tempo esgotado no envio',
  'The file is too large (max 25 MB)': 'O arquivo é muito grande (máx. 25 MB)',
  'This harness does not support attachments': 'Este harness não suporta anexos',
  'This device is not allowed to upload files (the "User files" permission is off)':
      'Este dispositivo não tem permissão para enviar arquivos (a permissão “Arquivos do usuário” está desativada)',
  'Upload failed ({0})': 'Falha no envio ({0})',

  // ---- connect screen ----
  'PC address': 'Endereço do PC',
  'IP or host:port — no http:// needed.': 'IP ou host:porta — sem http://.',
  'Remote-control password': 'Senha de controle remoto',
  'set on the PC': 'definida no PC',
  'Show password': 'Mostrar senha',
  'Hide password': 'Ocultar senha',
  'Device name': 'Nome do dispositivo',
  'Shown on the PC in the approval request': 'Mostrado no PC na solicitação de acesso',
  'Request access': 'Solicitar acesso',
  'How access works': 'Como funciona o acesso',
  '1. Enter the PC address and tap Connect — or tap Scan QR code and scan the pairing QR shown on the PC (http://127.0.0.1:8787/pair). The QR carries a one-time code that works instead of the password.\n2. If the PC remembers this device, you are in — no password needed.\n3. Otherwise enter the remote-control password (set on the PC: node bridge/bridge.mjs --set-password).\n4. On the PC open http://127.0.0.1:8787/admin, choose permissions and press Approve. With “Remember this device” ticked the phone connects without a password next time.\n5. Find hosts on Wi-Fi discovers PocketHarness PCs in your local network. For access outside home Wi-Fi install Tailscale on the PC and phone (free).':
      '1. Digite o endereço do PC e toque em Conectar — ou toque em Ler QR code e leia o QR de pareamento exibido no PC (http://127.0.0.1:8787/pair). O QR traz um código de uso único que funciona no lugar da senha.\n2. Se o PC lembrar deste dispositivo, você entra direto — sem senha.\n3. Caso contrário, digite a senha de controle remoto (definida no PC: node bridge/bridge.mjs --set-password).\n4. No PC, abra http://127.0.0.1:8787/admin, escolha as permissões e pressione Aprovar. Com “Lembrar deste dispositivo” marcado, o celular se conecta sem senha na próxima vez.\n5. Encontrar hosts no Wi-Fi descobre PCs com PocketHarness na sua rede local. Para acesso fora do Wi-Fi de casa, instale o Tailscale no PC e no celular (grátis).',
  'Scan QR code': 'Ler QR code',
  'Searching…': 'Pesquisando…',
  'Find hosts on Wi-Fi': 'Encontrar hosts no Wi-Fi',
  'Forget the QR code': 'Esquecer o QR code',
  'Found on this network ({0})': 'Encontrado nesta rede ({0})',
  'Save to Quick connect': 'Salvar em Conexão rápida',
  'Quick connect': 'Conexão rápida',
  'Add host': 'Adicionar host',
  'No saved hosts yet. Type an address above and tap “Add host”.':
      'Nenhum host salvo. Digite um endereço acima e toque em “Adicionar host”.',
  'Remove from quick connect': 'Remover da conexão rápida',
  'Saved hosts will appear here. Add the PC address you connect to most often for one-tap access.':
      'Os hosts salvos aparecerão aqui. Adicione o endereço do PC que você mais usa para acesso com um toque.',
  'Enter the IP address or host name': 'Digite o endereço IP ou o nome do host',
  'Port must be a number from 1 to 65535': 'A porta deve ser um número de 1 a 65535',
  'IP address or host': 'Endereço IP ou host',
  'Name (optional)': 'Nome (opcional)',
  'Home PC': 'PC de casa',
  'Port': 'Porta',
  'Enter the PC address (IP and port), e.g. 100.64.0.10:8787':
      'Digite o endereço do PC (IP e porta), ex.: 100.64.0.10:8787',
  'Enter a valid address, e.g. 100.64.0.10:8787':
      'Digite um endereço válido, ex.: 100.64.0.10:8787',
  'Enter the remote-control password': 'Digite a senha de controle remoto',
  'No PocketHarness PCs found on this Wi-Fi. Check that the phone and the PC are on the same network and the gateway is running.':
      'Nenhum PC PocketHarness encontrado neste Wi-Fi. Verifique se o celular e o PC estão na mesma rede e se o gateway está em execução.',
  'Saved “{0}” to Quick connect': '“{0}” salvo em Conexão rápida',
  '{0} saved hosts': '{0} hosts salvos',
  '{0} saved host': '{0} host salvo',
  'Your AI agent harness in your pocket': 'Seu harness de agente de IA no bolso',
  'The PC does not remember this device yet. Enter the remote-control password set on the PC to send an access request.':
      'O PC ainda não lembra deste dispositivo. Digite a senha de controle remoto definida no PC para enviar uma solicitação de acesso.',
  'Pairing code {0} from the QR will be used instead of the password':
      'O código de pareamento {0} do QR será usado no lugar da senha',
  'Address from the QR code': 'Endereço do QR code',
  'Address from the QR code ({0})': 'Endereço do QR code ({0})',

  // ---- access pending ----
  'Access denied on the PC.': 'Acesso negado no PC.',
  'The request expired after 5 minutes. Try again.':
      'A solicitação expirou após 5 minutos. Tente novamente.',
  'The request is no longer valid (the bridge may have restarted). Try again.':
      'A solicitação não é mais válida (o gateway pode ter reiniciado). Tente novamente.',
  'Waiting for approval on the PC': 'Aguardando aprovação no PC',
  'Device: {0} · bridge: {1}': 'Dispositivo: {0} · gateway: {1}',
  'Approve this request on the PC': 'Aprove esta solicitação no PC',
  '1. Open http://127.0.0.1:8787/admin in a browser on the PC running the PocketHarness gateway.\n2. In “Access requests” choose permissions for this device: View, Control, Model (and Admin if needed).\n3. Tick “Remember this device” (stays approved until revoked) and press Approve.':
      '1. Abra http://127.0.0.1:8787/admin em um navegador no PC que executa o gateway PocketHarness.\n2. Em “Solicitações de acesso”, escolha as permissões para este dispositivo: Visualizar, Controlar, Modelo (e Admin, se precisar).\n3. Marque “Lembrar deste dispositivo” (fica aprovado até ser revogado) e pressione Aprovar.',
  'Waiting… request expires in {0}': 'Aguardando… a solicitação expira em {0}',
  'Connection lost, retrying: {0}': 'Conexão perdida, tentando novamente: {0}',
  'Request ID: {0}': 'ID da solicitação: {0}',

  // ---- QR scanner ----
  'This is not a PocketHarness pairing QR code':
      'Este não é um QR code de pareamento do PocketHarness',
  'Scan pairing QR': 'Ler QR de pareamento',
  'Torch': 'Lanterna',
  'Switch camera': 'Trocar câmera',
  'Camera permission is needed to scan the QR code. Allow the camera in Android settings, or type the PC address manually.':
      'A permissão da câmera é necessária para ler o QR code. Permita a câmera nas configurações do Android ou digite o endereço do PC manualmente.',
  'The camera is not available on this device. Type the PC address manually.':
      'A câmera não está disponível neste dispositivo. Digite o endereço do PC manualmente.',
  'Enter address manually': 'Digitar endereço manualmente',
  'Point the camera at the QR code on the PC pairing page (http://127.0.0.1:8787/pair)':
      'Aponte a câmera para o QR code na página de pareamento do PC (http://127.0.0.1:8787/pair)',

  // ---- home / projects / sessions ----
  'Remote control was stopped on the PC. Tap Connect to sign in again.':
      'O controle remoto foi interrompido no PC. Toque em Conectar para entrar novamente.',
  'Remote control was stopped on the PC. Tap Reconnect to sign in again.':
      'O controle remoto foi interrompido no PC. Toque em Reconectar para entrar novamente.',
  'The PC still does not let this device in. If access was revoked on the PC, tap “Change connection” and request it again with the password.':
      'O PC ainda não está deixando este dispositivo entrar. Se o acesso foi revogado no PC, toque em “Alterar conexão” e solicite-o novamente com a senha.',
  'The PC still does not let this device in. Wait for the PC to release it (✕ Keep) and tap Reconnect again. If access was revoked, go back and request it again with the password.':
      'O PC ainda não está deixando este dispositivo entrar. Aguarde o PC liberá-lo (✕ Manter) e toque em Reconectar novamente. Se o acesso foi revogado, volte e solicite-o novamente com a senha.',
  'Cannot reconnect: {0}': 'Não foi possível reconectar: {0}',
  'Could not create a new chat': 'Não foi possível criar um novo chat',
  'The new chat was created, but it is not in the list yet':
      'O novo chat foi criado, mas ainda não está na lista',
  'New chat': 'Novo chat',
  'New Chat': 'Novo chat',
  'Projects': 'Projetos',
  'No projects yet': 'Nenhum projeto ainda',
  'Chats': 'Chats',
  'No chats yet': 'Nenhum chat ainda',
  'Disconnected on the PC': 'Desconectado no PC',
  'Cannot reach the bridge': 'Não foi possível alcançar o gateway',
  'Change connection': 'Alterar conexão',
  'Update available: v{0}': 'Atualização disponível: v{0}',
  'Update available: v{0} (you have {1})': 'Atualização disponível: v{0} (você tem {1})',
  'Hide sub-sessions': 'Ocultar subsessões',
  'Sub-sessions ({0})': 'Subsessões ({0})',
  'No Project': 'Sem projeto',
  'PC admin': 'Admin do PC',
  'Connection': 'Conexão',

  // ---- session screen ----
  'Could not load older messages: {0}': 'Não foi possível carregar mensagens mais antigas: {0}',
  'This device is not allowed to send tasks':
      'Este dispositivo não tem permissão para enviar tarefas',
  '{0} is open in Bionic on the PC — finish the choices there':
      '{0} está aberto no Bionic no PC — conclua as escolhas lá',
  '{0} is ready in the Bionic composer on the PC — finish and send it there':
      '{0} está pronto no editor do Bionic no PC — conclua e envie lá',
  'Renamed this chat to “{0}”': 'Chat renomeado para “{0}”',
  'Rename requested': 'Renomeação solicitada',
  '{0}: command sent to Bionic': '{0}: comando enviado ao Bionic',
  'Could not run the command': 'Não foi possível executar o comando',
  'Add a {0} after {1} — e.g. {2} Project notes':
      'Adicione {0} após {1} — ex.: {2} Notas do projeto',
  'Pick a command from the list above': 'Escolha um comando da lista acima',
  'Added to send queue': 'Adicionado à fila de envio',
  'Could not send the message': 'Não foi possível enviar a mensagem',
  'This device is not allowed to manage the queue':
      'Este dispositivo não tem permissão para gerenciar a fila',
  'Sent, but a copy is still in the queue — remove it manually.':
      'Enviado, mas uma cópia ainda está na fila — remova-a manualmente.',
  'Could not update the queue': 'Não foi possível atualizar a fila',
  'Send now?': 'Enviar agora?',
  'This stops the current turn and sends this queued message right away. The rest of the queue stays queued.':
      'Isso interrompe o turno atual e envia esta mensagem da fila imediatamente. O restante da fila continua na fila.',
  'Stop and send': 'Parar e enviar',
  'Edit queued message': 'Editar mensagem na fila',
  'Message text': 'Texto da mensagem',
  'This device is not allowed to send attachments':
      'Este dispositivo não tem permissão para enviar anexos',
  'Up to {0} attachments per message': 'Até {0} anexos por mensagem',
  'Speech recognition is not available on this device. Enable Google speech services or use the keyboard.':
      'O reconhecimento de fala não está disponível neste dispositivo. Ative os serviços de fala do Google ou use o teclado.',
  'Speech recognition is not available on this device':
      'O reconhecimento de fala não está disponível neste dispositivo',
  'Voice input error: {0}': 'Erro de entrada de voz: {0}',
  'Auto-compact: on at {0} tokens': 'Auto-compact: ativado em {0} tokens',
  'Auto-compact: off': 'Auto-compact: desativado',
  'This device is not allowed to change shell command settings':
      'Este dispositivo não tem permissão para alterar as configurações de comandos shell',
  'Shell mode: {0}': 'Modo shell: {0}',
  'Could not change the shell mode': 'Não foi possível alterar o modo shell',
  'Could not stop the session': 'Não foi possível parar a sessão',
  'Could not submit the answer': 'Não foi possível enviar a resposta',
  'Your answer': 'Sua resposta',
  'Tell the agent what to do instead…': 'Diga ao agente o que fazer em vez disso…',
  'This device is not allowed to change the model':
      'Este dispositivo não tem permissão para alterar o modelo',
  'Approval needed in another chat: {0}': 'Aprovação necessária em outro chat: {0}',
  'Approval needed in another chat': 'Aprovação necessária em outro chat',
  'Remote control offline — {0}': 'Controle remoto offline — {0}',
  'Remote control is not available for this harness':
      'O controle remoto não está disponível para este harness',
  'Send a follow-up message': 'Enviar uma mensagem de acompanhamento',
  'Ask the agent to do something': 'Peça ao agente para fazer algo',
  'Disconnected — remote control was stopped on the PC.':
      'Desconectado — o controle remoto foi interrompido no PC.',
  'View only — this device is not allowed to send tasks or answer approvals':
      'Somente visualização — este dispositivo não tem permissão para enviar tarefas nem responder aprovações',
  'Reconnecting…': 'Reconectando…',
  'Reconnected': 'Reconectado',
  'This session has no messages yet': 'Esta sessão ainda não tem mensagens',
  'Loading…': 'Carregando…',
  'Load older messages': 'Carregar mensagens mais antigas',
  '{0} new message': '{0} nova mensagem',
  '{0} new messages': '{0} novas mensagens',
  'Jump to latest': 'Ir para a mais recente',
  'The agent is waiting for your approval': 'O agente está aguardando sua aprovação',
  '{0} queued': '{0} na fila',
  '{0} entries': '{0} entradas',
  'Live updates': 'Atualizações ao vivo',
  'Polling': 'Polling',
  'Session': 'Sessão',

  // ---- native notifications ----
  'Disconnected from {0}': 'Desconectado de {0}',
  'Remote control was stopped on the PC. Tap to open PocketHarness and reconnect.':
      'O controle remoto foi interrompido no PC. Toque para abrir o PocketHarness e reconectar.',
  'Agent error': 'Erro do agente',
  'Agent stopped': 'Agente parado',
  'Connected to {0}': 'Conectado a {0}',
  ' · approval needed': ' · aprovação necessária',
  ' · agent is working': ' · agente trabalhando',
  'Approval not sent': 'Aprovação não enviada',
  'This approval needs a typed answer — open the chat.':
      'Esta aprovação requer uma resposta digitada — abra o chat.',
  'Open PocketHarness to answer the approval.': 'Abra o PocketHarness para responder à aprovação.',

  // ---- composer / queue ----
  'Approval request': 'Solicitação de aprovação',
  'Answer on the PC — this device is not allowed to answer.':
      'Responda no PC — este dispositivo não tem permissão para responder.',
  'Open the harness on the PC to answer this request.':
      'Abra o harness no PC para responder a esta solicitação.',
  'Attach files': 'Anexar arquivos',
  'Stop dictation': 'Parar ditado',
  'Dictate a message': 'Ditar uma mensagem',
  'Add to send queue': 'Adicionar à fila de envio',
  'Uploading…': 'Enviando…',
  'Model': 'Modelo',
  'Queued · {0}': 'Na fila · {0}',
  'Sent after the current turn': 'Enviado após o turno atual',
  '(attachments only)': '(somente anexos)',
  '(empty)': '(vazio)',
  'Steering': 'Direção',
  'Scheduled': 'Agendado',
  'Send now': 'Enviar agora',
  'Cancel steering': 'Cancelar direção',
  'Steer after tools': 'Dirigir após ferramentas',
  'Edit from the PC (message has attachments)': 'Editar pelo PC (a mensagem tem anexos)',
  'Remove from queue': 'Remover da fila',

  // ---- transcript / tool blocks ----
  'Worked': 'Trabalhou',
  'Worked for {0}': 'Trabalhou por {0}',
  'Called {0} tool': '{0} ferramenta chamada',
  'Called {0} tools': '{0} ferramentas chamadas',
  'read {0} file': '{0} arquivo lido',
  'read {0} files': '{0} arquivos lidos',
  'edited {0} file': '{0} arquivo editado',
  'edited {0} files': '{0} arquivos editados',
  'Reasoned': 'Raciocinou',
  'Interrupted': 'Interrompido',
  'failed': 'falhou',
  'Image unavailable': 'Imagem indisponível',
  'Waiting for result…': 'Aguardando resultado…',
  'Showing {0}k of {1}k characters': 'Mostrando {0}k de {1}k caracteres',
  '(no output)': '(sem saída)',
  'Waiting for an answer on the PC': 'Aguardando uma resposta no PC',
  'Sub-session': 'Subsessão',

  // ---- attachments ----
  'Could not load the user storage': 'Não foi possível carregar o armazenamento do usuário',
  'Could not list the folder on the PC': 'Não foi possível listar a pasta no PC',
  'Upload to user storage': 'Enviar para o armazenamento do usuário',
  'Could not open the file picker': 'Não foi possível abrir o seletor de arquivos',
  '{0}: the file is empty': '{0}: o arquivo está vazio',
  '{0}: larger than 25 MB': '{0}: maior que 25 MB',
  '{0}: upload failed': '{0}: falha no envio',
  'Could not delete the file from the user storage':
      'Não foi possível excluir o arquivo do armazenamento do usuário',
  '{0} of {1}': '{0} de {1}',
  'User storage': 'Armazenamento do usuário',
  'Host storage': 'Armazenamento do host',
  'Upload from this phone': 'Enviar deste celular',
  'Files stay on the PC for a week and can be attached to any task.':
      'Os arquivos ficam no PC por uma semana e podem ser anexados a qualquer tarefa.',
  'User storage is empty': 'O armazenamento do usuário está vazio',
  'Upload a file from this phone — it will be attached to your next message and kept here.':
      'Envie um arquivo deste celular — ele será anexado à sua próxima mensagem e mantido aqui.',
  'Delete from storage': 'Excluir do armazenamento',
  'Up one folder': 'Pasta acima',
  'Home': 'Início',
  'Folder': 'Pasta',
  'This folder is empty': 'Esta pasta está vazia',
  'Pick another folder on the left or go up.': 'Escolha outra pasta à esquerda ou suba.',
  'Showing the first 500 entries — open a subfolder to see the rest.':
      'Mostrando os primeiros 500 itens — abra uma subpasta para ver o restante.',
  'Attachments are off for this device': 'Os anexos estão desativados para este dispositivo',
  'File access is a separate permission on the PC:\n• User files — upload from this phone and attach those files\n• Host files — browse folders on the PC and attach files from there\n\nOn the PC open http://127.0.0.1:8787/admin, find this device and tick the permissions you need. They apply immediately.':
      'O acesso a arquivos é uma permissão separada no PC:\n• Arquivos do usuário — enviar deste celular e anexar esses arquivos\n• Arquivos do host — navegar pelas pastas no PC e anexar arquivos de lá\n\nNo PC, abra http://127.0.0.1:8787/admin, encontre este dispositivo e marque as permissões necessárias. Elas valem imediatamente.',

  // ---- auto-compact ----
  'Enter {0}–{1} tokens': 'Digite {0}–{1} tokens',
  'Auto-compact': 'Auto-compact',
  'Send /compact automatically when the context grows too large':
      'Enviar /compact automaticamente quando o contexto ficar grande demais',
  'Auto-compact for this session': 'Auto-compact para esta sessão',
  'Runs /compact for this chat only, when the agent is idle.':
      'Executa /compact apenas neste chat, quando o agente está ocioso.',
  'Context limit (tokens)': 'Limite de contexto (tokens)',
  'When the context reaches this many tokens, PocketHarness sends /compact to this chat.':
      'Quando o contexto atingir essa quantidade de tokens, o PocketHarness envia /compact para este chat.',
  'When the context reaches this many tokens, PocketHarness sends /compact to this chat. Now: {0} tokens.':
      'Quando o contexto atingir essa quantidade de tokens, o PocketHarness envia /compact para este chat. Agora: {0} tokens.',

  // ---- limits / billing ----
  '{0}% remaining': '{0}% restante',
  'Could not load the usage limits': 'Não foi possível carregar os limites de uso',
  'The usage limits come from the PC gateway (view permission).':
      'Os limites de uso vêm do gateway do PC (permissão Visualizar).',
  'No usage limits for this harness': 'Sem limites de uso para este harness',
  'This harness does not report a plan or weekly limits.':
      'Este harness não informa plano nem limites semanais.',
  'No billing data yet': 'Ainda sem dados de cobrança',
  'The harness has not cached the account usage. Open Billing once in the harness on the PC, then refresh.':
      'O harness ainda não armazenou em cache o uso da conta. Abra Cobrança uma vez no harness no PC e atualize.',
  'Billing': 'Cobrança',
  'Your plan': 'Seu plano',
  'Usage limit': 'Limite de uso',
  'Updated {0}': 'Atualizado {0}',
  'Billing account': 'Conta de cobrança',
  'Cloud inference requests are billed to your account.':
      'As solicitações de inferência na nuvem são cobradas na sua conta.',
  '5-hour usage limit': 'Limite de 5 horas',
  'Weekly usage limit': 'Limite semanal',
  'Resets {0}': 'Reinicia {0}',
  'Organization': 'Organização',
  'Personal': 'Pessoal',

  // ---- model sheet / shell modes / slash panel ----
  'Could not load the model list': 'Não foi possível carregar a lista de modelos',
  'Could not load the model list: {0}': 'Não foi possível carregar a lista de modelos: {0}',
  'Could not switch the model': 'Não foi possível trocar o modelo',
  'Could not change reasoning': 'Não foi possível alterar o raciocínio',
  'Refresh models': 'Atualizar modelos',
  'Filter models': 'Filtrar modelos',
  'REASONING': 'RACIOCÍNIO',
  'No model list available': 'Nenhuma lista de modelos disponível',
  'No models match': 'Nenhum modelo corresponde',
  'Max': 'Máx',
  'High': 'Alto',
  'Medium': 'Médio',
  'Low': 'Baixo',
  'Minimal': 'Mínimo',
  'Off': 'Desativado',
  'Don\'t allow shell commands': 'Não permitir comandos shell',
  'Ask every time': 'Perguntar sempre',
  'Get asked to review each command': 'Ser perguntado para revisar cada comando',
  'Auto Review': 'Revisão automática',
  'Agent reviews commands for you': 'O agente revisa os comandos para você',
  'Allow all': 'Permitir tudo',
  'Allow the agent to run any command': 'Permitir que o agente execute qualquer comando',
  'Command approval settings': 'Configurações de aprovação de comandos',
  'How the agent may run shell commands in this chat':
      'Como o agente pode executar comandos shell neste chat',
  'Loading commands…': 'Carregando comandos…',
  'Opens in the harness on the PC': 'Abre no harness no PC',
  'Type a {0} and tap Send — e.g. {1} Project notes':
      'Digite {0} e toque em Enviar — ex.: {1} Notas do projeto',
  'Tap Send to rename this chat to “{0}”': 'Toque em Enviar para renomear este chat para “{0}”',
  'Opens {0} in the harness on the PC — tap Send to open it there':
      'Abre {0} no harness no PC — toque em Enviar para abri-lo lá',
  'Tap Send to run this command in the harness (it is not sent to the model)':
      'Toque em Enviar para executar este comando no harness (ele não é enviado ao modelo)',

  // ---- menu drawer / connection details ----
  'Disconnect from {0}?\n\nThis device is remembered on the PC, so you can reconnect without a password. “Revoke access” also removes this device on the PC: next time you will need the remote-control password and approval.':
      'Desconectar de {0}?\n\nEste dispositivo está memorizado no PC, então você pode reconectar sem senha. “Revogar acesso” também remove este dispositivo no PC: da próxima vez você precisará da senha de controle remoto e de aprovação.',
  'Revoke access': 'Revogar acesso',
  'Could not revoke access on the PC: {0}': 'Não foi possível revogar o acesso no PC: {0}',
  'Paired device': 'Dispositivo pareado',
  'View': 'Visualizar',
  'Control': 'Controlar',
  'Admin': 'Admin',
  'User files': 'Arquivos do usuário',
  'Host files': 'Arquivos do host',
  'No permissions': 'Sem permissões',
  'Bridge': 'Gateway',
  'PC': 'PC',
  'Device': 'Dispositivo',
  'Access': 'Acesso',
  'Connection & access': 'Conexão e acesso',
  'Change host / add host': 'Alterar host / adicionar host',
  'Auto-reconnect after Stop: on': 'Reconexão automática após Stop: ativada',
  'Auto-reconnect after Stop: off': 'Reconexão automática após Stop: desativada',
  'QUICK CONNECT': 'CONEXÃO RÁPIDA',
  'Saved hosts appear here for one-tap switching. Open the connect screen to add one.':
      'Os hosts salvos aparecem aqui para trocar com um toque. Abra a tela de conexão para adicionar um.',
  'Usage limits': 'Limites de uso',
  'Plan and weekly limits': 'Plano e limites semanais',
  'PocketHarness {0} is available': 'PocketHarness {0} está disponível',
  'PocketHarness {0} is available · you have {1}':
      'PocketHarness {0} está disponível · você tem {1}',

  // ---- settings ----
  'Notifications': 'Notificações',
  'Background connection': 'Conexão em segundo plano',
  'Auto-reconnect after Stop on the PC': 'Reconexão automática após Stop no PC',
  'Off: after the PC stops remote control and keeps this device remembered (✕), PocketHarness stays disconnected until you tap Reconnect. On: it signs back in by itself when the PC lets it.':
      'Desativada: depois que o PC interrompe o controle remoto e mantém este dispositivo memorizado (✕), o PocketHarness fica desconectado até você tocar em Reconectar. Ativada: ele volta a entrar sozinho quando o PC permitir.',
  'Agent notifications': 'Notificações do agente',
  'Local alerts on this phone: the agent is working, needs approval, finished or failed.':
      'Alertas locais neste celular: o agente está trabalhando, precisa de aprovação, terminou ou falhou.',
  'Agent is working': 'Agente trabalhando',
  'Shown while a turn runs in the background, with a Stop button.':
      'Mostrado enquanto um turno roda em segundo plano, com um botão Parar.',
  'Approval needed': 'Aprovação necessária',
  'The approval choices (Approve / Deny) become notification buttons.':
      'As opções de aprovação (Aprovar / Negar) viram botões de notificação.',
  'Agent finished': 'Agente terminou',
  'Finished, stopped or hit an error. Tap the alert to open the chat.':
      'Terminou, parou ou deu erro. Toque no alerta para abrir o chat.',
  'Only when the app is in the background': 'Apenas quando o app está em segundo plano',
  'Off: alerts also arrive while you are looking at PocketHarness.':
      'Desativado: os alertas também chegam enquanto você está olhando o PocketHarness.',
  'Keep the connection alive in the background': 'Manter a conexão ativa em segundo plano',
  'Android shows an ongoing "Connected to <PC>" notification (low importance) and keeps live updates and alerts coming while the app is not on screen. Off: the connection may pause when you leave the app.':
      'O Android mostra uma notificação fixa “Conectado a <PC>” (importância baixa) e mantém atualizações ao vivo e alertas enquanto o app não está na tela. Desativado: a conexão pode pausar quando você sai do app.',
  'System notifications are allowed': 'As notificações do sistema estão permitidas',
  'Android blocks notifications for PocketHarness, so alerts cannot appear yet.':
      'O Android bloqueia notificações do PocketHarness, então os alertas ainda não podem aparecer.',
  'Notifications work — alerts from your agent will appear here.':
      'As notificações funcionam — os alertas do seu agente aparecerão aqui.',

  // ---- update dialog / updater ----
  'Checking for updates…': 'Verificando atualizações…',
  'You have the latest version ({0})': 'Você tem a versão mais recente ({0})',
  'PocketHarness {0} is available. You have {1}.':
      'PocketHarness {0} está disponível. Você tem {1}.',
  'Download size: {0}': 'Tamanho do download: {0}',
  'This release has no APK attached. Open GitHub Releases to download it manually.':
      'Esta versão não tem APK anexado. Abra o GitHub Releases para baixá-la manualmente.',
  'What\'s new': 'Novidades',
  'Allow app installs': 'Permitir instalação de apps',
  'Android needs your permission to install updates for PocketHarness. Open the settings, enable "Allow from this source", come back and tap Update again — the APK is already downloaded.':
      'O Android precisa da sua permissão para instalar atualizações do PocketHarness. Abra as configurações, ative “Permitir desta fonte”, volte e toque em Atualizar novamente — o APK já foi baixado.',
  'Open settings': 'Abrir configurações',
  'Download failed. Check the connection and try again.':
      'Falha no download. Verifique a conexão e tente novamente.',
  '{0} downloaded': '{0} baixado',
  'Downloading {0}': 'Baixando {0}',
  'Update check failed. Check the internet connection.':
      'Falha na verificação de atualização. Verifique a conexão com a internet.',
  'Update server did not respond. Check the internet connection.':
      'O servidor de atualização não respondeu. Verifique a conexão com a internet.',
  'No internet connection to check for updates.':
      'Sem conexão com a internet para verificar atualizações.',
  'Update check failed: {0}': 'Falha na verificação de atualização: {0}',
  'GitHub rate limit reached. Try again in a few minutes.':
      'Limite de requisições do GitHub atingido. Tente novamente em alguns minutos.',
  'Update check failed (HTTP {0}).': 'Falha na verificação de atualização (HTTP {0}).',
  'Unexpected response from the update server.': 'Resposta inesperada do servidor de atualização.',
  'This release has no APK attached.': 'Esta versão não tem APK anexado.',
  'The release APK link is not valid.': 'O link do APK da versão não é válido.',
  'Download server did not respond.': 'O servidor de download não respondeu.',
  'No internet connection to download the update.':
      'Sem conexão com a internet para baixar a atualização.',
  'Download failed: {0}': 'Falha no download: {0}',
  'Download failed (HTTP {0}).': 'Falha no download (HTTP {0}).',
  'Download cancelled.': 'Download cancelado.',
  'Download interrupted. Check the connection and try again.':
      'Download interrompido. Verifique a conexão e tente novamente.',
  'The downloaded file is incomplete. Try again.':
      'O arquivo baixado está incompleto. Tente novamente.',
  'Could not save the update file.': 'Não foi possível salvar o arquivo de atualização.',

  // ---- voice problems ----
  'Microphone is still not allowed. Enable it in the app settings.':
      'O microfone ainda não está permitido. Ative-o nas configurações do app.',
  'Microphone permission is off': 'A permissão do microfone está desativada',
  'PocketHarness is not allowed to use the microphone right now. Allow Microphone for PocketHarness and tap the mic button again.':
      'O PocketHarness não tem permissão para usar o microfone agora. Permita o microfone para o PocketHarness e toque no botão de microfone novamente.',
  'Allow microphone': 'Permitir microfone',
  'App settings': 'Configurações do app',
  'Microphone is blocked by the system': 'O microfone está bloqueado pelo sistema',
  'The permission is granted, but the system privacy switch (AppOps) still blocks the microphone for PocketHarness. Open the app settings and allow Microphone there; on Xiaomi/MIUI also check Privacy protection → Microphone access.':
      'A permissão está concedida, mas a chave de privacidade do sistema (AppOps) ainda bloqueia o microfone para o PocketHarness. Abra as configurações do app e permita o microfone; no Xiaomi/MIUI verifique também Proteção de privacidade → Acesso ao microfone.',
  'Voice input settings': 'Configurações de entrada de voz',
  'Speech recognition is set up wrongly':
      'O reconhecimento de fala está configurado incorretamente',
  'PocketHarness is selected as the phone\'s speech recognition service, but it is not one. Choose another recognizer — for example Google speech services — in Voice input settings.':
      'O PocketHarness está selecionado como serviço de reconhecimento de fala do celular, mas não é um. Escolha outro reconhecedor — por exemplo, os serviços de fala do Google — nas configurações de entrada de voz.',
  'Speech service has no microphone permission': 'O serviço de fala não tem permissão de microfone',
  'PocketHarness has the microphone, but the phone\'s recognition service “{0}” is denied its own Microphone permission, so it refuses every request. Allow Microphone for it, or switch to another recognizer (for example Google speech services) in Voice input settings.':
      'O PocketHarness tem o microfone, mas o serviço de reconhecimento do celular “{0}” não tem a própria permissão de Microfone, então recusa todas as solicitações. Permita o microfone para ele ou mude para outro reconhecedor (por exemplo, os serviços de fala do Google) nas configurações de entrada de voz.',
  'PocketHarness has the microphone, but the phone\'s recognition service “{0}” ({1}) is denied its own Microphone permission, so it refuses every request. Allow Microphone for it, or switch to another recognizer (for example Google speech services) in Voice input settings.':
      'O PocketHarness tem o microfone, mas o serviço de reconhecimento do celular “{0}” ({1}) não tem a própria permissão de Microfone, então recusa todas as solicitações. Permita o microfone para ele ou mude para outro reconhecedor (por exemplo, os serviços de fala do Google) nas configurações de entrada de voz.',
  'Allow microphone for {0}': 'Permitir microfone para {0}',
  'No speech recognition service': 'Nenhum serviço de reconhecimento de fala',
  'The phone has no speech recognition service selected. Install or enable Google speech services, then pick it in Voice input settings.':
      'O celular não tem nenhum serviço de reconhecimento de fala selecionado. Instale ou ative os serviços de fala do Google e selecione-o nas configurações de entrada de voz.',
  'Voice input was refused': 'A entrada de voz foi recusada',
  'The recognition service “{0}” refused the microphone (error_permission). Grant Microphone access to it, or switch to another recognizer — for example Google speech services — in Voice input settings.':
      'O serviço de reconhecimento “{0}” recusou o microfone (error_permission). Conceda acesso ao microfone a ele ou mude para outro reconhecedor — por exemplo, os serviços de fala do Google — nas configurações de entrada de voz.',
  '{0} settings': 'Configurações de {0}',

  // ---- control errors ----
  'Something went wrong': 'Algo deu errado',
  'This chat is not in the harness sidebar. Sub-sessions and hidden chats can only be controlled from the PC.':
      'Este chat não está na barra lateral do harness. Subsessões e chats ocultos só podem ser controlados pelo PC.',
  'The harness did not switch to this chat. Try again.':
      'O harness não mudou para este chat. Tente novamente.',
  'The harness switched chats while sending. Try again.':
      'O harness trocou de chat durante o envio. Tente novamente.',
  'Could not type into the harness composer. Try again.':
      'Não foi possível digitar no editor do harness. Tente novamente.',
  'The Send button is not available right now.': 'O botão Enviar não está disponível agora.',
  'Could not open the model picker in the harness.':
      'Não foi possível abrir o seletor de modelos no harness.',
  'Could not open the reasoning menu in the harness.':
      'Não foi possível abrir o menu de raciocínio no harness.',
  'This model is not available in the harness.': 'Este modelo não está disponível no harness.',
  'This reasoning level is not available for the selected model.':
      'Este nível de raciocínio não está disponível para o modelo selecionado.',
  'This approval is no longer pending.': 'Esta aprovação não está mais pendente.',
  'The approval choice was not found in the harness.':
      'A opção de aprovação não foi encontrada no harness.',
  'The session is not running.': 'A sessão não está em execução.',
  'Could not find the New Chat button in the harness.':
      'Não foi encontrado o botão Novo chat no harness.',
  'The harness did not open a new chat. Try again.':
      'O harness não abriu um novo chat. Tente novamente.',
  'Remote control is not available.': 'O controle remoto não está disponível.',
  'The harness composer is not ready. Try again.':
      'O editor do harness não está pronto. Tente novamente.',
  'Session id is missing.': 'Falta o ID da sessão.',
  'This harness does not support this action.': 'Este harness não suporta esta ação.',
  'The harness on the PC is not reachable.': 'O harness no PC não está acessível.',
  'The session is still working. Wait for it to finish or stop it first.':
      'A sessão ainda está trabalhando. Aguarde terminar ou pare-a primeiro.',
  'The session started working again. Try Send now once more.':
      'A sessão voltou a trabalhar. Toque em Enviar agora novamente.',
  'This queued message is no longer in the queue.': 'Esta mensagem da fila não está mais na fila.',
  'Queued message id is missing.': 'Falta o ID da mensagem na fila.',
  'The message text is empty.': 'O texto da mensagem está vazio.',
  'Messages with attachments can only be removed from the queue; edit or send them from the PC.':
      'Mensagens com anexos só podem ser removidas da fila; edite-as ou envie-as pelo PC.',
  'Could not find that queued message in the harness. Refresh and try again.':
      'Não foi possível encontrar essa mensagem da fila no harness. Atualize e tente novamente.',
  'The harness did not remove the queued message in time. Try again.':
      'O harness não removeu a mensagem da fila a tempo. Tente novamente.',
  'Unknown shell-command policy.': 'Política de comandos shell desconhecida.',
  'The current turn did not stop in time. Try again.':
      'O turno atual não parou a tempo. Tente novamente.',
  'This command is not supported by the harness.': 'Este comando não é suportado pelo harness.',
  'The harness menu does not have this command right now.':
      'O menu do harness não tem este comando agora.',
  'Could not open the command menu in the harness. Try again.':
      'Não foi possível abrir o menu de comandos no harness. Tente novamente.',
  'The harness did not run the command. Try again.':
      'O harness não executou o comando. Tente novamente.',
  'This command does not take any text after it.': 'Este comando não aceita texto depois dele.',
  'Could not fill the rename dialog in the harness. Try again.':
      'Não foi possível preencher a caixa de renomear no harness. Tente novamente.',
  'An attached file is no longer available. Attach it again.':
      'Um arquivo anexado não está mais disponível. Anexe-o novamente.',
  'Too many attachments for one message (max 8).': 'Muitos anexos para uma mensagem (máx. 8).',
  'Attachments are too large (max 30 MB per message).':
      'Os anexos são grandes demais (máx. 30 MB por mensagem).',
  'The file is too large (max 25 MB).': 'O arquivo é muito grande (máx. 25 MB).',
  'The file is no longer on the PC. Pick it again from host storage.':
      'O arquivo não está mais no PC. Escolha-o novamente no armazenamento do host.',
  'That path on the PC is a folder, not a file.': 'Esse caminho no PC é uma pasta, não um arquivo.',
  'The file on the PC is larger than 25 MB.': 'O arquivo no PC é maior que 25 MB.',
  'The PC could not read that file.': 'O PC não conseguiu ler esse arquivo.',
  'The PC denied access to that folder.': 'O PC negou acesso a essa pasta.',
  'That path is outside the folders shared from the PC.':
      'Esse caminho está fora das pastas compartilhadas pelo PC.',
  'No host folders are shared on the PC.': 'Nenhuma pasta do host está compartilhada no PC.',
  'Pick a file on the PC first.': 'Escolha primeiro um arquivo no PC.',
  'Pick a model first.': 'Escolha primeiro um modelo.',
  'The CLI harness command failed. Check the gateway log on the PC.':
      'O comando CLI do harness falhou. Verifique o log do gateway no PC.',
  'The CLI harness command timed out.': 'Tempo esgotado no comando CLI do harness.',
  'No CLI command is configured on the PC gateway (--cli-command).':
      'Nenhum comando CLI configurado no gateway do PC (--cli-command).',
  'The OpenAI-compatible server rejected the request (check the API key on the PC).':
      'O servidor compatível com OpenAI rejeitou a solicitação (verifique a chave de API no PC).',
  'Remote control is offline. The harness must be running with its control interface enabled (for Bionic: --remote-debugging-port=9222, see scripts/start-bionic-debug.cmd).':
      'O controle remoto está offline. O harness precisa estar em execução com a interface de controle ativada (para Bionic: --remote-debugging-port=9222, veja scripts/start-bionic-debug.cmd).',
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
  'Light, dark, follow the phone or your own colours.': 'Claro, escuro, como o telefone ou as suas cores.',
  'Light': 'Claro',
  'Dark': 'Escuro',
  'Custom': 'Personalizado',
  'Customise theme': 'Personalizar tema',
  'Custom theme': 'Tema personalizado',
  'Background': 'Fundo',
  'Panel': 'Painel',
  'Text colour': 'Cor do texto',
  'Messages, headings and labels. Secondary text follows automatically.': 'Mensagens, títulos e rótulos. O texto secundário se ajusta sozinho.',
  'Default': 'Padrão',
  'White': 'Branco',
  'Soft grey': 'Cinza suave',
  'Warm': 'Quente',
  'Blue tint': 'Tom azul',
  'Pink tint': 'Tom rosa',
  'Agent reply in your colours': 'Resposta do agente nas suas cores',
  'Message…': 'Mensagem…',
  'The agent reply looks like this.': 'A resposta do agente fica assim.',
  'Secondary text follows the main colour.': 'O texto secundário acompanha a cor principal.',
};
