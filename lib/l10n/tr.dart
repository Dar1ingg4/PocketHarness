// Turkish (tr) UI strings.
// Keys are the English source texts; {0}, {1} are placeholders filled at runtime.
const Map<String, String> l10nTr = {
  // ---- shared / common ----
  'Cancel': 'İptal',
  'Close': 'Kapat',
  'Save': 'Kaydet',
  'Retry': 'Yeniden dene',
  'Refresh': 'Yenile',
  'Back': 'Geri',
  'Menu': 'Menü',
  'Connect': 'Bağlan',
  'Reconnect': 'Yeniden bağlan',
  'Update': 'Güncelle',
  'Dismiss': 'Kapat',
  'Submit': 'Gönder',
  'Send': 'Gönder',
  'Stop': 'Durdur',
  'Remove': 'Kaldır',
  'Settings': 'Ayarlar',
  'Language': 'Dil',
  'System': 'Sistem',
  'Test': 'Test et',
  'Allow': 'İzin ver',
  'Later': 'Daha sonra',
  'Disconnect': 'Bağlantıyı kes',
  'Copied': 'Kopyalandı',
  'Update available': 'Güncelleme var',
  'Check for updates': 'Güncellemeleri denetle',
  'now': 'şimdi',
  'Jan': 'Oca',
  'Feb': 'Şub',
  'Mar': 'Mar',
  'Apr': 'Nis',
  'May': 'May',
  'Jun': 'Haz',
  'Jul': 'Tem',
  'Aug': 'Ağu',
  'Sep': 'Eyl',
  'Oct': 'Eki',
  'Nov': 'Kas',
  'Dec': 'Ara',

  // ---- connection / auth ----
  'Server did not respond': 'Sunucu yanıt vermedi',
  'Cannot reach bridge ({0})': 'Ağ geçidine ulaşılamıyor ({0})',
  'TLS handshake failed': 'TLS el sıkışması başarısız',
  'HTTP error: {0}': 'HTTP hatası: {0}',
  'Access denied: remote control was stopped on the PC or the token is invalid':
      'Erişim reddedildi: bilgisayarda uzaktan denetim durduruldu veya belirteç geçersiz',
  'Not enough permissions for this action': 'Bu işlem için yeterli izin yok',
  'Bridge error {0}': 'Ağ geçidi hatası {0}',
  'Unexpected response from bridge': 'Ağ geçidinden beklenmeyen yanıt',
  'Could not reach the PC ({0})': 'Bilgisayara ulaşılamıyor ({0})',
  'No remote-control password is set on the PC yet. On the PC open http://127.0.0.1:8787/admin (or run: node bridge/bridge.mjs --set-password).':
      'Bilgisayarda henüz uzaktan denetim parolası ayarlanmadı. Bilgisayarda http://127.0.0.1:8787/admin adresini açın (veya şunu çalıştırın: node bridge/bridge.mjs --set-password).',
  'Wrong password': 'Yanlış parola',
  'The pairing code is wrong or expired. Show a fresh QR code on the PC.':
      'Eşleştirme kodu yanlış veya süresi dolmuş. Bilgisayarda yeni bir QR kod gösterin.',
  'Too many wrong attempts. Try again in a few minutes.':
      'Çok fazla yanlış deneme. Birkaç dakika sonra tekrar deneyin.',
  'Could not request access ({0})': 'Erişim istenemedi ({0})',
  'Could not revoke access on the PC': 'Bilgisayarda erişim iptal edilemedi',
  'Upload timed out': 'Yükleme zaman aşımına uğradı',
  'The file is too large (max 25 MB)': 'Dosya çok büyük (en fazla 25 MB)',
  'This harness does not support attachments': 'Bu harness ekleri desteklemiyor',
  'This device is not allowed to upload files (the "User files" permission is off)':
      'Bu cihazın dosya yüklemesine izin verilmiyor (“Kullanıcı dosyaları” izni kapalı)',
  'Upload failed ({0})': 'Yükleme başarısız ({0})',

  // ---- connect screen ----
  'PC address': 'Bilgisayar adresi',
  'IP or host:port — no http:// needed.': 'IP veya sunucu:port — http:// gerekmez.',
  'Remote-control password': 'Uzaktan denetim parolası',
  'set on the PC': 'bilgisayarda ayarlandı',
  'Show password': 'Parolayı göster',
  'Hide password': 'Parolayı gizle',
  'Device name': 'Cihaz adı',
  'Shown on the PC in the approval request': 'Erişim isteğinde bilgisayarda gösterilir',
  'Request access': 'Erişim iste',
  'How access works': 'Erişim nasıl çalışır',
  '1. Enter the PC address and tap Connect — or tap Scan QR code and scan the pairing QR shown on the PC (http://127.0.0.1:8787/pair). The QR carries a one-time code that works instead of the password.\n2. If the PC remembers this device, you are in — no password needed.\n3. Otherwise enter the remote-control password (set on the PC: node bridge/bridge.mjs --set-password).\n4. On the PC open http://127.0.0.1:8787/admin, choose permissions and press Approve. With “Remember this device” ticked the phone connects without a password next time.\n5. Find hosts on Wi-Fi discovers PocketHarness PCs in your local network. For access outside home Wi-Fi install Tailscale on the PC and phone (free).':
      '1. Bilgisayar adresini girin ve Bağlan’a dokunun — veya QR kod tara’ya dokunup bilgisayarda gösterilen eşleştirme QR kodunu tarayın (http://127.0.0.1:8787/pair). QR, parola yerine geçen tek kullanımlık bir kod taşır.\n2. Bilgisayar bu cihazı hatırlıyorsa doğrudan girersiniz — parola gerekmez.\n3. Aksi halde uzaktan denetim parolasını girin (bilgisayarda ayarlanır: node bridge/bridge.mjs --set-password).\n4. Bilgisayarda http://127.0.0.1:8787/admin adresini açın, izinleri seçin ve Onayla’ya basın. “Bu cihazı hatırla” işaretliyse telefon bir sonraki sefer parolasız bağlanır.\n5. Wi-Fi’de ana bilgisayar bul, yerel ağınızdaki PocketHarness bilgisayarlarını bulur. Ev Wi-Fi’si dışında erişim için bilgisayara ve telefona Tailscale kurun (ücretsiz).',
  'Scan QR code': 'QR kod tara',
  'Searching…': 'Aranıyor…',
  'Find hosts on Wi-Fi': 'Wi-Fi’de ana bilgisayar bul',
  'Forget the QR code': 'QR kodu unut',
  'Found on this network ({0})': 'Bu ağda bulundu ({0})',
  'Save to Quick connect': 'Hızlı bağlantıya kaydet',
  'Quick connect': 'Hızlı bağlantı',
  'Add host': 'Ana bilgisayar ekle',
  'No saved hosts yet. Type an address above and tap “Add host”.':
      'Henüz kayıtlı ana bilgisayar yok. Yukarıya bir adres yazın ve “Ana bilgisayar ekle”ye dokunun.',
  'Remove from quick connect': 'Hızlı bağlantıdan kaldır',
  'Saved hosts will appear here. Add the PC address you connect to most often for one-tap access.':
      'Kayıtlı ana bilgisayarlar burada görünür. Tek dokunuşla erişim için en sık bağlandığınız bilgisayar adresini ekleyin.',
  'Enter the IP address or host name': 'IP adresini veya ana bilgisayar adını girin',
  'Port must be a number from 1 to 65535': 'Port 1 ile 65535 arasında bir sayı olmalıdır',
  'IP address or host': 'IP adresi veya ana bilgisayar',
  'Name (optional)': 'Ad (isteğe bağlı)',
  'Home PC': 'Ev bilgisayarı',
  'Port': 'Port',
  'Enter the PC address (IP and port), e.g. 100.64.0.10:8787':
      'Bilgisayar adresini (IP ve port) girin, ör. 100.64.0.10:8787',
  'Enter a valid address, e.g. 100.64.0.10:8787': 'Geçerli bir adres girin, ör. 100.64.0.10:8787',
  'Enter the remote-control password': 'Uzaktan denetim parolasını girin',
  'No PocketHarness PCs found on this Wi-Fi. Check that the phone and the PC are on the same network and the gateway is running.':
      'Bu Wi-Fi’de PocketHarness bilgisayarı bulunamadı. Telefon ve bilgisayarın aynı ağda olduğundan ve ağ geçidinin çalıştığından emin olun.',
  'Saved “{0}” to Quick connect': '“{0}” Hızlı bağlantıya kaydedildi',
  '{0} saved hosts': '{0} kayıtlı ana bilgisayar',
  '{0} saved host': '{0} kayıtlı ana bilgisayar',
  'Your AI agent harness in your pocket': 'Yapay zekâ ajan harness’ınız cebinizde',
  'The PC does not remember this device yet. Enter the remote-control password set on the PC to send an access request.':
      'Bilgisayar bu cihazı henüz hatırlamıyor. Erişim isteği göndermek için bilgisayarda ayarlanan uzaktan denetim parolasını girin.',
  'Pairing code {0} from the QR will be used instead of the password':
      'QR kodundaki {0} eşleştirme kodu parola yerine kullanılacak',
  'Address from the QR code': 'QR kodundan adres',
  'Address from the QR code ({0})': 'QR kodundan adres ({0})',

  // ---- access pending ----
  'Access denied on the PC.': 'Bilgisayarda erişim reddedildi.',
  'The request expired after 5 minutes. Try again.':
      'İstek 5 dakika sonra sona erdi. Tekrar deneyin.',
  'The request is no longer valid (the bridge may have restarted). Try again.':
      'İstek artık geçerli değil (ağ geçidi yeniden başlatılmış olabilir). Tekrar deneyin.',
  'Waiting for approval on the PC': 'Bilgisayarda onay bekleniyor',
  'Device: {0} · bridge: {1}': 'Cihaz: {0} · ağ geçidi: {1}',
  'Approve this request on the PC': 'Bu isteği bilgisayarda onaylayın',
  '1. Open http://127.0.0.1:8787/admin in a browser on the PC running the PocketHarness gateway.\n2. In “Access requests” choose permissions for this device: View, Control, Model (and Admin if needed).\n3. Tick “Remember this device” (stays approved until revoked) and press Approve.':
      '1. PocketHarness ağ geçidinin çalıştığı bilgisayarda bir tarayıcıda http://127.0.0.1:8787/admin adresini açın.\n2. “Erişim istekleri” bölümünde bu cihazın izinlerini seçin: Görüntüle, Denetle, Model (gerekirse Yönetici).\n3. “Bu cihazı hatırla”yı işaretleyin (iptal edilene kadar onaylı kalır) ve Onayla’ya basın.',
  'Waiting… request expires in {0}': 'Bekleniyor… istek {0} içinde sona eriyor',
  'Connection lost, retrying: {0}': 'Bağlantı koptu, tekrar deneniyor: {0}',
  'Request ID: {0}': 'İstek kimliği: {0}',

  // ---- QR scanner ----
  'This is not a PocketHarness pairing QR code': 'Bu bir PocketHarness eşleştirme QR kodu değil',
  'Scan pairing QR': 'Eşleştirme QR’ı tara',
  'Torch': 'El feneri',
  'Switch camera': 'Kamerayı değiştir',
  'Camera permission is needed to scan the QR code. Allow the camera in Android settings, or type the PC address manually.':
      'QR kodu taramak için kamera izni gerekir. Android ayarlarından kameraya izin verin veya bilgisayar adresini elle girin.',
  'The camera is not available on this device. Type the PC address manually.':
      'Bu cihazda kamera kullanılamıyor. Bilgisayar adresini elle girin.',
  'Enter address manually': 'Adresi elle gir',
  'Point the camera at the QR code on the PC pairing page (http://127.0.0.1:8787/pair)':
      'Kamerayı bilgisayar eşleştirme sayfasındaki QR koduna doğrultun (http://127.0.0.1:8787/pair)',

  // ---- home / projects / sessions ----
  'Remote control was stopped on the PC. Tap Connect to sign in again.':
      'Uzaktan denetim bilgisayarda durduruldu. Yeniden giriş yapmak için Bağlan’a dokunun.',
  'Remote control was stopped on the PC. Tap Reconnect to sign in again.':
      'Uzaktan denetim bilgisayarda durduruldu. Yeniden giriş yapmak için Yeniden bağlan’a dokunun.',
  'The PC still does not let this device in. If access was revoked on the PC, tap “Change connection” and request it again with the password.':
      'Bilgisayar bu cihazı hâlâ içeri almıyor. Bilgisayarda erişim iptal edildiyse “Bağlantıyı değiştir”e dokunun ve parolayla yeniden isteyin.',
  'The PC still does not let this device in. Wait for the PC to release it (✕ Keep) and tap Reconnect again. If access was revoked, go back and request it again with the password.':
      'Bilgisayar bu cihazı hâlâ içeri almıyor. Bilgisayarın onu serbest bırakmasını (✕ Tut) bekleyin ve Yeniden bağlan’a tekrar dokunun. Erişim iptal edildiyse geri dönüp parolayla yeniden isteyin.',
  'Cannot reconnect: {0}': 'Yeniden bağlanılamadı: {0}',
  'Could not create a new chat': 'Yeni sohbet oluşturulamadı',
  'The new chat was created, but it is not in the list yet':
      'Yeni sohbet oluşturuldu ama henüz listede değil',
  'New chat': 'Yeni sohbet',
  'New Chat': 'Yeni sohbet',
  'Projects': 'Projeler',
  'No projects yet': 'Henüz proje yok',
  'Chats': 'Sohbetler',
  'No chats yet': 'Henüz sohbet yok',
  'Disconnected on the PC': 'Bilgisayarda bağlantı kesildi',
  'Cannot reach the bridge': 'Ağ geçidine ulaşılamıyor',
  'Change connection': 'Bağlantıyı değiştir',
  'Update available: v{0}': 'Güncelleme var: v{0}',
  'Update available: v{0} (you have {1})': 'Güncelleme var: v{0} (sizde {1})',
  'Hide sub-sessions': 'Alt oturumları gizle',
  'Sub-sessions ({0})': 'Alt oturumlar ({0})',
  'No Project': 'Proje yok',
  'PC admin': 'Bilgisayar yöneticisi',
  'Connection': 'Bağlantı',

  // ---- session screen ----
  'Could not load older messages: {0}': 'Daha eski iletiler yüklenemedi: {0}',
  'This device is not allowed to send tasks': 'Bu cihazın görev göndermesine izin verilmiyor',
  '{0} is open in Bionic on the PC — finish the choices there':
      '{0} bilgisayarda Bionic’te açık — seçimleri orada tamamlayın',
  '{0} is ready in the Bionic composer on the PC — finish and send it there':
      '{0} bilgisayarda Bionic düzenleyicisinde hazır — orada tamamlayıp gönderin',
  'Renamed this chat to “{0}”': 'Bu sohbet “{0}” olarak yeniden adlandırıldı',
  'Rename requested': 'Yeniden adlandırma istendi',
  '{0}: command sent to Bionic': '{0}: komut Bionic’e gönderildi',
  'Could not run the command': 'Komut çalıştırılamadı',
  'Add a {0} after {1} — e.g. {2} Project notes':
      '{1} sonrasına {0} ekleyin — ör. {2} Proje notları',
  'Pick a command from the list above': 'Yukarıdaki listeden bir komut seçin',
  'Added to send queue': 'Gönderim kuyruğuna eklendi',
  'Could not send the message': 'İleti gönderilemedi',
  'This device is not allowed to manage the queue':
      'Bu cihazın kuyruğu yönetmesine izin verilmiyor',
  'Sent, but a copy is still in the queue — remove it manually.':
      'Gönderildi ama bir kopyası hâlâ kuyrukta — elle kaldırın.',
  'Could not update the queue': 'Kuyruk güncellenemedi',
  'Send now?': 'Şimdi gönderilsin mi?',
  'This stops the current turn and sends this queued message right away. The rest of the queue stays queued.':
      'Bu, geçerli turu durdurur ve bu kuyruktaki iletiyi hemen gönderir. Kuyruğun geri kalanı kuyrukta kalır.',
  'Stop and send': 'Durdur ve gönder',
  'Edit queued message': 'Kuyruktaki iletiyi düzenle',
  'Message text': 'İleti metni',
  'This device is not allowed to send attachments': 'Bu cihazın ek göndermesine izin verilmiyor',
  'Up to {0} attachments per message': 'İleti başına en fazla {0} ek',
  'Speech recognition is not available on this device. Enable Google speech services or use the keyboard.':
      'Bu cihazda konuşma tanıma kullanılamıyor. Google konuşma hizmetlerini etkinleştirin veya klavyeyi kullanın.',
  'Speech recognition is not available on this device': 'Bu cihazda konuşma tanıma kullanılamıyor',
  'Voice input error: {0}': 'Ses girişi hatası: {0}',
  'Auto-compact: on at {0} tokens': 'Otomatik sıkıştırma: {0} belirteçte açık',
  'Auto-compact: off': 'Otomatik sıkıştırma: kapalı',
  'This device is not allowed to change shell command settings':
      'Bu cihazın kabuk komutu ayarlarını değiştirmesine izin verilmiyor',
  'Shell mode: {0}': 'Kabuk modu: {0}',
  'Could not change the shell mode': 'Kabuk modu değiştirilemedi',
  'Could not stop the session': 'Oturum durdurulamadı',
  'Could not submit the answer': 'Yanıt gönderilemedi',
  'Your answer': 'Yanıtınız',
  'Tell the agent what to do instead…': 'Ajana bunun yerine ne yapacağını söyleyin…',
  'This device is not allowed to change the model':
      'Bu cihazın modeli değiştirmesine izin verilmiyor',
  'Approval needed in another chat: {0}': 'Başka bir sohbette onay gerekli: {0}',
  'Approval needed in another chat': 'Başka bir sohbette onay gerekli',
  'Remote control offline — {0}': 'Uzaktan denetim çevrimdışı — {0}',
  'Remote control is not available for this harness':
      'Uzaktan denetim bu harness için kullanılamıyor',
  'Send a follow-up message': 'Takip iletisi gönder',
  'Ask the agent to do something': 'Ajandan bir şey yapmasını isteyin',
  'Disconnected — remote control was stopped on the PC.':
      'Bağlantı kesildi — uzaktan denetim bilgisayarda durduruldu.',
  'View only — this device is not allowed to send tasks or answer approvals':
      'Yalnızca görüntüleme — bu cihazın görev göndermesine veya onayları yanıtlamasına izin verilmiyor',
  'Reconnecting…': 'Yeniden bağlanılıyor…',
  'Reconnected': 'Yeniden bağlandı',
  'This session has no messages yet': 'Bu oturumda henüz ileti yok',
  'Loading…': 'Yükleniyor…',
  'Load older messages': 'Daha eski iletileri yükle',
  '{0} new message': '{0} yeni ileti',
  '{0} new messages': '{0} yeni ileti',
  'Jump to latest': 'En yeniye git',
  'The agent is waiting for your approval': 'Ajan onayınızı bekliyor',
  '{0} queued': 'Kuyrukta {0}',
  '{0} entries': '{0} girdi',
  'Live updates': 'Canlı güncellemeler',
  'Polling': 'Yoklama',
  'Session': 'Oturum',

  // ---- native notifications ----
  'Disconnected from {0}': '{0} bağlantısı kesildi',
  'Remote control was stopped on the PC. Tap to open PocketHarness and reconnect.':
      'Uzaktan denetim bilgisayarda durduruldu. PocketHarness’ı açıp yeniden bağlanmak için dokunun.',
  'Agent error': 'Ajan hatası',
  'Agent stopped': 'Ajan durduruldu',
  'Connected to {0}': '{0} bağlandı',
  ' · approval needed': ' · onay gerekli',
  ' · agent is working': ' · ajan çalışıyor',
  'Approval not sent': 'Onay gönderilmedi',
  'This approval needs a typed answer — open the chat.':
      'Bu onay yazılı yanıt gerektirir — sohbeti açın.',
  'Open PocketHarness to answer the approval.': 'Onayı yanıtlamak için PocketHarness’ı açın.',

  // ---- composer / queue ----
  'Approval request': 'Onay isteği',
  'Answer on the PC — this device is not allowed to answer.':
      'Bilgisayarda yanıtlayın — bu cihazın yanıtlamasına izin verilmiyor.',
  'Open the harness on the PC to answer this request.':
      'Bu isteği yanıtlamak için harness’ı bilgisayarda açın.',
  'Attach files': 'Dosya ekle',
  'Stop dictation': 'Dikteyi durdur',
  'Dictate a message': 'İleti dikte et',
  'Add to send queue': 'Gönderim kuyruğuna ekle',
  'Uploading…': 'Yükleniyor…',
  'Model': 'Model',
  'Queued · {0}': 'Kuyrukta · {0}',
  'Sent after the current turn': 'Geçerli turdan sonra gönderilir',
  '(attachments only)': '(yalnızca ekler)',
  '(empty)': '(boş)',
  'Steering': 'Yönlendirme',
  'Scheduled': 'Zamanlandı',
  'Send now': 'Şimdi gönder',
  'Cancel steering': 'Yönlendirmeyi iptal et',
  'Steer after tools': 'Araçlardan sonra yönlendir',
  'Edit from the PC (message has attachments)': 'Bilgisayardan düzenle (iletide ekler var)',
  'Remove from queue': 'Kuyruktan kaldır',

  // ---- transcript / tool blocks ----
  'Worked': 'Çalıştı',
  'Worked for {0}': '{0} çalıştı',
  'Called {0} tool': '{0} araç çağrıldı',
  'Called {0} tools': '{0} araç çağrıldı',
  'read {0} file': '{0} dosya okundu',
  'read {0} files': '{0} dosya okundu',
  'edited {0} file': '{0} dosya düzenlendi',
  'edited {0} files': '{0} dosya düzenlendi',
  'Reasoned': 'Düşündü',
  'Interrupted': 'Kesildi',
  'failed': 'başarısız',
  'Image unavailable': 'Görsel kullanılamıyor',
  'Waiting for result…': 'Sonuç bekleniyor…',
  'Showing {0}k of {1}k characters': '{1}k karakterden {0}k gösteriliyor',
  '(no output)': '(çıktı yok)',
  'Waiting for an answer on the PC': 'Bilgisayarda yanıt bekleniyor',
  'Sub-session': 'Alt oturum',

  // ---- attachments ----
  'Could not load the user storage': 'Kullanıcı depolaması yüklenemedi',
  'Could not list the folder on the PC': 'Bilgisayardaki klasör listelenemedi',
  'Upload to user storage': 'Kullanıcı depolamasına yükle',
  'Could not open the file picker': 'Dosya seçici açılamadı',
  '{0}: the file is empty': '{0}: dosya boş',
  '{0}: larger than 25 MB': '{0}: 25 MB’tan büyük',
  '{0}: upload failed': '{0}: yükleme başarısız',
  'Could not delete the file from the user storage': 'Dosya kullanıcı depolamasından silinemedi',
  '{0} of {1}': '{0} / {1}',
  'User storage': 'Kullanıcı depolaması',
  'Host storage': 'Ana bilgisayar depolaması',
  'Upload from this phone': 'Bu telefondan yükle',
  'Files stay on the PC for a week and can be attached to any task.':
      'Dosyalar bilgisayarda bir hafta kalır ve herhangi bir göreve eklenebilir.',
  'User storage is empty': 'Kullanıcı depolaması boş',
  'Upload a file from this phone — it will be attached to your next message and kept here.':
      'Bu telefondan bir dosya yükleyin — sonraki iletinize eklenir ve burada tutulur.',
  'Delete from storage': 'Depolamadan sil',
  'Up one folder': 'Bir üst klasör',
  'Home': 'Ana dizin',
  'Folder': 'Klasör',
  'This folder is empty': 'Bu klasör boş',
  'Pick another folder on the left or go up.': 'Soldan başka bir klasör seçin veya yukarı çıkın.',
  'Showing the first 500 entries — open a subfolder to see the rest.':
      'İlk 500 girdi gösteriliyor — kalanını görmek için bir alt klasör açın.',
  'Attachments are off for this device': 'Bu cihaz için ekler kapalı',
  'File access is a separate permission on the PC:\n• User files — upload from this phone and attach those files\n• Host files — browse folders on the PC and attach files from there\n\nOn the PC open http://127.0.0.1:8787/admin, find this device and tick the permissions you need. They apply immediately.':
      'Dosya erişimi bilgisayarda ayrı bir izindir:\n• Kullanıcı dosyaları — bu telefondan yükleyin ve bu dosyaları ekleyin\n• Ana bilgisayar dosyaları — bilgisayardaki klasörlere göz atın ve oradan dosya ekleyin\n\nBilgisayarda http://127.0.0.1:8787/admin adresini açın, bu cihazı bulun ve gereken izinleri işaretleyin. Hemen geçerli olur.',

  // ---- auto-compact ----
  'Enter {0}–{1} tokens': '{0}–{1} belirteç girin',
  'Auto-compact': 'Otomatik sıkıştırma',
  'Send /compact automatically when the context grows too large':
      'Bağlam çok büyüdüğünde /compact komutunu otomatik gönder',
  'Auto-compact for this session': 'Bu oturum için otomatik sıkıştırma',
  'Runs /compact for this chat only, when the agent is idle.':
      'Ajan boştayken yalnızca bu sohbet için /compact çalıştırır.',
  'Context limit (tokens)': 'Bağlam sınırı (belirteç)',
  'When the context reaches this many tokens, PocketHarness sends /compact to this chat.':
      'Bağlam bu belirteç sayısına ulaştığında PocketHarness bu sohbete /compact gönderir.',
  'When the context reaches this many tokens, PocketHarness sends /compact to this chat. Now: {0} tokens.':
      'Bağlam bu belirteç sayısına ulaştığında PocketHarness bu sohbete /compact gönderir. Şu an: {0} belirteç.',

  // ---- limits / billing ----
  '{0}% remaining': '%{0} kaldı',
  'Could not load the usage limits': 'Kullanım sınırları yüklenemedi',
  'The usage limits come from the PC gateway (view permission).':
      'Kullanım sınırları bilgisayar ağ geçidinden gelir (görüntüleme izni).',
  'No usage limits for this harness': 'Bu harness için kullanım sınırı yok',
  'This harness does not report a plan or weekly limits.':
      'Bu harness plan veya haftalık sınır bildirmez.',
  'No billing data yet': 'Henüz faturalama verisi yok',
  'The harness has not cached the account usage. Open Billing once in the harness on the PC, then refresh.':
      'Harness hesap kullanımını henüz önbelleğe almadı. Bilgisayarda harness’ta Faturalama’yı bir kez açın, sonra yenileyin.',
  'Billing': 'Faturalama',
  'Your plan': 'Planınız',
  'Usage limit': 'Kullanım sınırı',
  'Updated {0}': '{0} güncellendi',
  'Billing account': 'Faturalama hesabı',
  'Cloud inference requests are billed to your account.':
      'Bulut çıkarım istekleri hesabınıza faturalanır.',
  '5-hour usage limit': '5 saatlik kullanım sınırı',
  'Weekly usage limit': 'Haftalık kullanım sınırı',
  'Resets {0}': 'Sıfırlama {0}',
  'Organization': 'Kuruluş',
  'Personal': 'Kişisel',

  // ---- model sheet / shell modes / slash panel ----
  'Could not load the model list': 'Model listesi yüklenemedi',
  'Could not load the model list: {0}': 'Model listesi yüklenemedi: {0}',
  'Could not switch the model': 'Model değiştirilemedi',
  'Could not change reasoning': 'Düşünme düzeyi değiştirilemedi',
  'Refresh models': 'Modelleri yenile',
  'Filter models': 'Modelleri filtrele',
  'REASONING': 'DÜŞÜNME',
  'No model list available': 'Model listesi yok',
  'No models match': 'Eşleşen model yok',
  'Max': 'Maks',
  'High': 'Yüksek',
  'Medium': 'Orta',
  'Low': 'Düşük',
  'Minimal': 'Minimal',
  'Off': 'Kapalı',
  'Don\'t allow shell commands': 'Kabuk komutlarına izin verme',
  'Ask every time': 'Her seferinde sor',
  'Get asked to review each command': 'Her komutu incelemek için sorulsun',
  'Auto Review': 'Otomatik inceleme',
  'Agent reviews commands for you': 'Ajan komutları sizin için inceler',
  'Allow all': 'Tümüne izin ver',
  'Allow the agent to run any command': 'Ajanın herhangi bir komutu çalıştırmasına izin ver',
  'Command approval settings': 'Komut onay ayarları',
  'How the agent may run shell commands in this chat':
      'Ajanın bu sohbette kabuk komutlarını nasıl çalıştırabileceği',
  'Loading commands…': 'Komutlar yükleniyor…',
  'Opens in the harness on the PC': 'Bilgisayardaki harness’ta açılır',
  'Type a {0} and tap Send — e.g. {1} Project notes':
      '{0} yazın ve Gönder’e dokunun — ör. {1} Proje notları',
  'Tap Send to rename this chat to “{0}”':
      'Bu sohbeti “{0}” olarak yeniden adlandırmak için Gönder’e dokunun',
  'Opens {0} in the harness on the PC — tap Send to open it there':
      '{0} öğesini bilgisayardaki harness’ta açar — orada açmak için Gönder’e dokunun',
  'Tap Send to run this command in the harness (it is not sent to the model)':
      'Bu komutu harness’ta çalıştırmak için Gönder’e dokunun (modele gönderilmez)',

  // ---- menu drawer / connection details ----
  'Disconnect from {0}?\n\nThis device is remembered on the PC, so you can reconnect without a password. “Revoke access” also removes this device on the PC: next time you will need the remote-control password and approval.':
      '{0} bağlantısı kesilsin mi?\n\nBu cihaz bilgisayarda hatırlanıyor, bu yüzden parolasız yeniden bağlanabilirsiniz. “Erişimi iptal et” bu cihazı bilgisayarda da kaldırır: bir dahaki sefere uzaktan denetim parolası ve onay gerekir.',
  'Revoke access': 'Erişimi iptal et',
  'Could not revoke access on the PC: {0}': 'Bilgisayarda erişim iptal edilemedi: {0}',
  'Paired device': 'Eşleştirilmiş cihaz',
  'View': 'Görüntüle',
  'Control': 'Denetle',
  'Admin': 'Yönetici',
  'User files': 'Kullanıcı dosyaları',
  'Host files': 'Ana bilgisayar dosyaları',
  'No permissions': 'İzin yok',
  'Bridge': 'Ağ geçidi',
  'PC': 'Bilgisayar',
  'Device': 'Cihaz',
  'Access': 'Erişim',
  'Connection & access': 'Bağlantı ve erişim',
  'Change host / add host': 'Ana bilgisayarı değiştir / ekle',
  'Auto-reconnect after Stop: on': 'Durdur’dan sonra otomatik yeniden bağlan: açık',
  'Auto-reconnect after Stop: off': 'Durdur’dan sonra otomatik yeniden bağlan: kapalı',
  'QUICK CONNECT': 'HIZLI BAĞLANTI',
  'Saved hosts appear here for one-tap switching. Open the connect screen to add one.':
      'Kayıtlı ana bilgisayarlar tek dokunuşla geçiş için burada görünür. Eklemek için bağlantı ekranını açın.',
  'Usage limits': 'Kullanım sınırları',
  'Plan and weekly limits': 'Plan ve haftalık sınırlar',
  'PocketHarness {0} is available': 'PocketHarness {0} kullanılabilir',
  'PocketHarness {0} is available · you have {1}': 'PocketHarness {0} kullanılabilir · sizde {1}',

  // ---- settings ----
  'Notifications': 'Bildirimler',
  'Background connection': 'Arka plan bağlantısı',
  'Auto-reconnect after Stop on the PC': 'Bilgisayarda Durdur’dan sonra otomatik yeniden bağlan',
  'Off: after the PC stops remote control and keeps this device remembered (✕), PocketHarness stays disconnected until you tap Reconnect. On: it signs back in by itself when the PC lets it.':
      'Kapalı: bilgisayar uzaktan denetimi durdurup bu cihazı hatırladığında (✕), Yeniden bağlan’a dokunana kadar PocketHarness bağlantısı kesik kalır. Açık: bilgisayar izin verdiğinde kendiliğinden yeniden giriş yapar.',
  'Agent notifications': 'Ajan bildirimleri',
  'Local alerts on this phone: the agent is working, needs approval, finished or failed.':
      'Bu telefondaki yerel uyarılar: ajan çalışıyor, onay gerekiyor, bitti veya başarısız oldu.',
  'Agent is working': 'Ajan çalışıyor',
  'Shown while a turn runs in the background, with a Stop button.':
      'Arka planda bir tur çalışırken Durdur düğmesiyle gösterilir.',
  'Approval needed': 'Onay gerekli',
  'The approval choices (Approve / Deny) become notification buttons.':
      'Onay seçenekleri (Onayla / Reddet) bildirim düğmeleri olur.',
  'Agent finished': 'Ajan bitti',
  'Finished, stopped or hit an error. Tap the alert to open the chat.':
      'Bitti, durdu veya hata verdi. Sohbeti açmak için uyarıya dokunun.',
  'Only when the app is in the background': 'Yalnızca uygulama arka plandayken',
  'Off: alerts also arrive while you are looking at PocketHarness.':
      'Kapalı: PocketHarness’a bakarken de uyarılar gelir.',
  'Keep the connection alive in the background': 'Bağlantıyı arka planda canlı tut',
  'Android shows an ongoing "Connected to <PC>" notification (low importance) and keeps live updates and alerts coming while the app is not on screen. Off: the connection may pause when you leave the app.':
      'Android, “Bilgisayara bağlandı” sürekli bildirimi gösterir (düşük önem) ve uygulama ekranda değilken canlı güncellemeleri ve uyarıları sürdürür. Kapalı: uygulamadan çıktığınızda bağlantı duraklayabilir.',
  'System notifications are allowed': 'Sistem bildirimlerine izin verildi',
  'Android blocks notifications for PocketHarness, so alerts cannot appear yet.':
      'Android PocketHarness bildirimlerini engelliyor, bu yüzden uyarılar henüz görünemez.',
  'Notifications work — alerts from your agent will appear here.':
      'Bildirimler çalışıyor — ajanınızdan gelen uyarılar burada görünecek.',

  // ---- update dialog / updater ----
  'Checking for updates…': 'Güncellemeler denetleniyor…',
  'You have the latest version ({0})': 'En son sürümdesiniz ({0})',
  'PocketHarness {0} is available. You have {1}.': 'PocketHarness {0} kullanılabilir. Sizde {1}.',
  'Download size: {0}': 'İndirme boyutu: {0}',
  'This release has no APK attached. Open GitHub Releases to download it manually.':
      'Bu sürümde APK ekli değil. Elle indirmek için GitHub Releases’i açın.',
  'What\'s new': 'Yenilikler',
  'Allow app installs': 'Uygulama kurulumuna izin ver',
  'Android needs your permission to install updates for PocketHarness. Open the settings, enable "Allow from this source", come back and tap Update again — the APK is already downloaded.':
      'Android’in PocketHarness güncellemelerini yüklemek için izninize ihtiyacı var. Ayarları açın, “Bu kaynaktan izin ver”i etkinleştirin, geri dönüp Güncelle’ye tekrar dokunun — APK zaten indirildi.',
  'Open settings': 'Ayarları aç',
  'Download failed. Check the connection and try again.':
      'İndirme başarısız. Bağlantıyı denetleyip tekrar deneyin.',
  '{0} downloaded': '{0} indirildi',
  'Downloading {0}': '{0} indiriliyor',
  'Update check failed. Check the internet connection.':
      'Güncelleme denetimi başarısız. İnternet bağlantısını denetleyin.',
  'Update server did not respond. Check the internet connection.':
      'Güncelleme sunucusu yanıt vermedi. İnternet bağlantısını denetleyin.',
  'No internet connection to check for updates.':
      'Güncellemeleri denetlemek için internet bağlantısı yok.',
  'Update check failed: {0}': 'Güncelleme denetimi başarısız: {0}',
  'GitHub rate limit reached. Try again in a few minutes.':
      'GitHub istek sınırına ulaşıldı. Birkaç dakika sonra tekrar deneyin.',
  'Update check failed (HTTP {0}).': 'Güncelleme denetimi başarısız (HTTP {0}).',
  'Unexpected response from the update server.': 'Güncelleme sunucusundan beklenmeyen yanıt.',
  'This release has no APK attached.': 'Bu sürümde APK ekli değil.',
  'The release APK link is not valid.': 'Sürüm APK bağlantısı geçersiz.',
  'Download server did not respond.': 'İndirme sunucusu yanıt vermedi.',
  'No internet connection to download the update.':
      'Güncellemeyi indirmek için internet bağlantısı yok.',
  'Download failed: {0}': 'İndirme başarısız: {0}',
  'Download failed (HTTP {0}).': 'İndirme başarısız (HTTP {0}).',
  'Download cancelled.': 'İndirme iptal edildi.',
  'Download interrupted. Check the connection and try again.':
      'İndirme kesildi. Bağlantıyı denetleyip tekrar deneyin.',
  'The downloaded file is incomplete. Try again.': 'İndirilen dosya eksik. Tekrar deneyin.',
  'Could not save the update file.': 'Güncelleme dosyası kaydedilemedi.',

  // ---- voice problems ----
  'Microphone is still not allowed. Enable it in the app settings.':
      'Mikrofona hâlâ izin verilmiyor. Uygulama ayarlarından etkinleştirin.',
  'Microphone permission is off': 'Mikrofon izni kapalı',
  'PocketHarness is not allowed to use the microphone right now. Allow Microphone for PocketHarness and tap the mic button again.':
      'PocketHarness şu anda mikrofonu kullanamıyor. PocketHarness’a Mikrofon izni verin ve mikrofon düğmesine tekrar dokunun.',
  'Allow microphone': 'Mikrofona izin ver',
  'App settings': 'Uygulama ayarları',
  'Microphone is blocked by the system': 'Mikrofon sistem tarafından engelleniyor',
  'The permission is granted, but the system privacy switch (AppOps) still blocks the microphone for PocketHarness. Open the app settings and allow Microphone there; on Xiaomi/MIUI also check Privacy protection → Microphone access.':
      'İzin verildi, ancak sistem gizlilik anahtarı (AppOps) PocketHarness için mikrofonu hâlâ engelliyor. Uygulama ayarlarını açıp mikrofonu orada etkinleştirin; Xiaomi/MIUI’de Gizlilik koruması → Mikrofon erişimini de denetleyin.',
  'Voice input settings': 'Ses girişi ayarları',
  'Speech recognition is set up wrongly': 'Konuşma tanıma yanlış ayarlanmış',
  'PocketHarness is selected as the phone\'s speech recognition service, but it is not one. Choose another recognizer — for example Google speech services — in Voice input settings.':
      'PocketHarness telefonun konuşma tanıma hizmeti olarak seçili ama öyle değil. Ses girişi ayarlarından başka bir tanıyıcı seçin — örneğin Google konuşma hizmetleri.',
  'Speech service has no microphone permission': 'Konuşma hizmetinin mikrofon izni yok',
  'PocketHarness has the microphone, but the phone\'s recognition service “{0}” is denied its own Microphone permission, so it refuses every request. Allow Microphone for it, or switch to another recognizer (for example Google speech services) in Voice input settings.':
      'PocketHarness’ın mikrofon izni var ama telefonun tanıma hizmeti “{0}”nın kendi Mikrofon izni yok, bu yüzden her isteği reddediyor. Ona Mikrofon izni verin veya ses girişi ayarlarından başka bir tanıyıcıya (örneğin Google konuşma hizmetleri) geçin.',
  'PocketHarness has the microphone, but the phone\'s recognition service “{0}” ({1}) is denied its own Microphone permission, so it refuses every request. Allow Microphone for it, or switch to another recognizer (for example Google speech services) in Voice input settings.':
      'PocketHarness’ın mikrofon izni var ama telefonun tanıma hizmeti “{0}” ({1}) kendi Mikrofon iznine sahip değil, bu yüzden her isteği reddediyor. Ona Mikrofon izni verin veya ses girişi ayarlarından başka bir tanıyıcıya (örneğin Google konuşma hizmetleri) geçin.',
  'Allow microphone for {0}': '{0} için mikrofona izin ver',
  'No speech recognition service': 'Konuşma tanıma hizmeti yok',
  'The phone has no speech recognition service selected. Install or enable Google speech services, then pick it in Voice input settings.':
      'Telefonda seçili konuşma tanıma hizmeti yok. Google konuşma hizmetlerini kurun veya etkinleştirin, ardından ses girişi ayarlarından seçin.',
  'Voice input was refused': 'Ses girişi reddedildi',
  'The recognition service “{0}” refused the microphone (error_permission). Grant Microphone access to it, or switch to another recognizer — for example Google speech services — in Voice input settings.':
      'Tanıma hizmeti “{0}” mikrofonu reddetti (error_permission). Ona mikrofon erişimi verin veya ses girişi ayarlarından başka bir tanıyıcıya — örneğin Google konuşma hizmetleri — geçin.',
  '{0} settings': '{0} ayarları',

  // ---- control errors ----
  'Something went wrong': 'Bir şeyler ters gitti',
  'This chat is not in the harness sidebar. Sub-sessions and hidden chats can only be controlled from the PC.':
      'Bu sohbet harness kenar çubuğunda değil. Alt oturumlar ve gizli sohbetler yalnızca bilgisayardan denetlenebilir.',
  'The harness did not switch to this chat. Try again.':
      'Harness bu sohbete geçmedi. Tekrar deneyin.',
  'The harness switched chats while sending. Try again.':
      'Harness gönderim sırasında sohbeti değiştirdi. Tekrar deneyin.',
  'Could not type into the harness composer. Try again.':
      'Harness düzenleyicisine yazılamadı. Tekrar deneyin.',
  'The Send button is not available right now.': 'Gönder düğmesi şu anda kullanılamıyor.',
  'Could not open the model picker in the harness.': 'Harness’ta model seçici açılamadı.',
  'Could not open the reasoning menu in the harness.': 'Harness’ta düşünme menüsü açılamadı.',
  'This model is not available in the harness.': 'Bu model harness’ta kullanılamıyor.',
  'This reasoning level is not available for the selected model.':
      'Bu düşünme düzeyi seçilen model için kullanılamıyor.',
  'This approval is no longer pending.': 'Bu onay artık beklemede değil.',
  'The approval choice was not found in the harness.': 'Onay seçeneği harness’ta bulunamadı.',
  'The session is not running.': 'Oturum çalışmıyor.',
  'Could not find the New Chat button in the harness.':
      'Harness’ta Yeni sohbet düğmesi bulunamadı.',
  'The harness did not open a new chat. Try again.': 'Harness yeni sohbet açmadı. Tekrar deneyin.',
  'Remote control is not available.': 'Uzaktan denetim kullanılamıyor.',
  'The harness composer is not ready. Try again.':
      'Harness düzenleyicisi hazır değil. Tekrar deneyin.',
  'Session id is missing.': 'Oturum kimliği eksik.',
  'This harness does not support this action.': 'Bu harness bu işlemi desteklemiyor.',
  'The harness on the PC is not reachable.': 'Bilgisayardaki harness’a ulaşılamıyor.',
  'The session is still working. Wait for it to finish or stop it first.':
      'Oturum hâlâ çalışıyor. Bitmesini bekleyin veya önce durdurun.',
  'The session started working again. Try Send now once more.':
      'Oturum yeniden çalışmaya başladı. Şimdi gönder’e bir kez daha dokunun.',
  'This queued message is no longer in the queue.': 'Bu kuyruktaki ileti artık kuyrukta değil.',
  'Queued message id is missing.': 'Kuyruk iletisi kimliği eksik.',
  'The message text is empty.': 'İleti metni boş.',
  'Messages with attachments can only be removed from the queue; edit or send them from the PC.':
      'Ekli iletiler yalnızca kuyruktan kaldırılabilir; bunları bilgisayardan düzenleyin veya gönderin.',
  'Could not find that queued message in the harness. Refresh and try again.':
      'Bu kuyruk iletisi harness’ta bulunamadı. Yenileyip tekrar deneyin.',
  'The harness did not remove the queued message in time. Try again.':
      'Harness kuyruk iletisini zamanında kaldırmadı. Tekrar deneyin.',
  'Unknown shell-command policy.': 'Bilinmeyen kabuk komutu ilkesi.',
  'The current turn did not stop in time. Try again.':
      'Geçerli tur zamanında durmadı. Tekrar deneyin.',
  'This command is not supported by the harness.': 'Bu komut harness tarafından desteklenmiyor.',
  'The harness menu does not have this command right now.':
      'Harness menüsünde şu anda bu komut yok.',
  'Could not open the command menu in the harness. Try again.':
      'Harness’ta komut menüsü açılamadı. Tekrar deneyin.',
  'The harness did not run the command. Try again.': 'Harness komutu çalıştırmadı. Tekrar deneyin.',
  'This command does not take any text after it.': 'Bu komut arkasından metin almaz.',
  'Could not fill the rename dialog in the harness. Try again.':
      'Harness’taki yeniden adlandırma iletişim kutusu doldurulamadı. Tekrar deneyin.',
  'An attached file is no longer available. Attach it again.':
      'Ekli bir dosya artık kullanılamıyor. Yeniden ekleyin.',
  'Too many attachments for one message (max 8).': 'Tek ileti için çok fazla ek (en fazla 8).',
  'Attachments are too large (max 30 MB per message).':
      'Ekler çok büyük (ileti başına en fazla 30 MB).',
  'The file is too large (max 25 MB).': 'Dosya çok büyük (en fazla 25 MB).',
  'The file is no longer on the PC. Pick it again from host storage.':
      'Dosya artık bilgisayarda yok. Ana bilgisayar depolamasından yeniden seçin.',
  'That path on the PC is a folder, not a file.': 'Bilgisayardaki bu yol bir dosya değil, klasör.',
  'The file on the PC is larger than 25 MB.': 'Bilgisayardaki dosya 25 MB’tan büyük.',
  'The PC could not read that file.': 'Bilgisayar bu dosyayı okuyamadı.',
  'The PC denied access to that folder.': 'Bilgisayar bu klasöre erişimi reddetti.',
  'That path is outside the folders shared from the PC.':
      'Bu yol, bilgisayardan paylaşılan klasörlerin dışında.',
  'No host folders are shared on the PC.': 'Bilgisayarda paylaşılan ana bilgisayar klasörü yok.',
  'Pick a file on the PC first.': 'Önce bilgisayarda bir dosya seçin.',
  'Pick a model first.': 'Önce bir model seçin.',
  'The CLI harness command failed. Check the gateway log on the PC.':
      'CLI harness komutu başarısız. Bilgisayardaki ağ geçidi günlüğünü denetleyin.',
  'The CLI harness command timed out.': 'CLI harness komutu zaman aşımına uğradı.',
  'No CLI command is configured on the PC gateway (--cli-command).':
      'Bilgisayar ağ geçidinde CLI komutu yapılandırılmadı (--cli-command).',
  'The OpenAI-compatible server rejected the request (check the API key on the PC).':
      'OpenAI uyumlu sunucu isteği reddetti (bilgisayardaki API anahtarını denetleyin).',
  'Remote control is offline. The harness must be running with its control interface enabled (for Bionic: --remote-debugging-port=9222, see scripts/start-bionic-debug.cmd).':
      'Uzaktan denetim çevrimdışı. Harness, denetim arayüzü etkin olarak çalışıyor olmalı (Bionic için: --remote-debugging-port=9222, bkz. scripts/start-bionic-debug.cmd).',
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
};
