// Indonesian (id) UI strings.
// Keys are the English source texts; {0}, {1} are placeholders filled at runtime.
const Map<String, String> l10nId = {
  // ---- shared / common ----
  'Cancel': 'Batal',
  'Close': 'Tutup',
  'Save': 'Simpan',
  'Retry': 'Coba lagi',
  'Refresh': 'Segarkan',
  'Back': 'Kembali',
  'Menu': 'Menu',
  'Connect': 'Sambungkan',
  'Reconnect': 'Sambungkan ulang',
  'Update': 'Perbarui',
  'Dismiss': 'Tutup',
  'Submit': 'Kirim',
  'Send': 'Kirim',
  'Stop': 'Hentikan',
  'Remove': 'Hapus',
  'Settings': 'Pengaturan',
  'Language': 'Bahasa',
  'System': 'Sistem',
  'Test': 'Uji',
  'Allow': 'Izinkan',
  'Later': 'Nanti',
  'Disconnect': 'Putuskan',
  'Copied': 'Disalin',
  'Update available': 'Pembaruan tersedia',
  'Check for updates': 'Periksa pembaruan',
  'now': 'baru saja',
  'Jan': 'Jan',
  'Feb': 'Feb',
  'Mar': 'Mar',
  'Apr': 'Apr',
  'May': 'Mei',
  'Jun': 'Jun',
  'Jul': 'Jul',
  'Aug': 'Agu',
  'Sep': 'Sep',
  'Oct': 'Okt',
  'Nov': 'Nov',
  'Dec': 'Des',

  // ---- connection / auth ----
  'Server did not respond': 'Server tidak merespons',
  'Cannot reach bridge ({0})': 'Tidak dapat menjangkau gateway ({0})',
  'TLS handshake failed': 'Handshake TLS gagal',
  'HTTP error: {0}': 'Galat HTTP: {0}',
  'Access denied: remote control was stopped on the PC or the token is invalid':
      'Akses ditolak: kontrol jarak jauh dihentikan di PC atau token tidak valid',
  'Not enough permissions for this action': 'Izin tidak cukup untuk tindakan ini',
  'Bridge error {0}': 'Galat gateway {0}',
  'Unexpected response from bridge': 'Respons tak terduga dari gateway',
  'Could not reach the PC ({0})': 'Tidak dapat menjangkau PC ({0})',
  'No remote-control password is set on the PC yet. On the PC open http://127.0.0.1:8787/admin (or run: node bridge/bridge.mjs --set-password).':
      'Kata sandi kontrol jarak jauh belum diatur di PC. Di PC, buka http://127.0.0.1:8787/admin (atau jalankan: node bridge/bridge.mjs --set-password).',
  'Wrong password': 'Kata sandi salah',
  'The pairing code is wrong or expired. Show a fresh QR code on the PC.':
      'Kode pemasangan salah atau kedaluwarsa. Tampilkan kode QR baru di PC.',
  'Too many wrong attempts. Try again in a few minutes.':
      'Terlalu banyak percobaan salah. Coba lagi dalam beberapa menit.',
  'Could not request access ({0})': 'Tidak dapat meminta akses ({0})',
  'Could not revoke access on the PC': 'Tidak dapat mencabut akses di PC',
  'Upload timed out': 'Unggahan habis waktu',
  'The file is too large (max 25 MB)': 'File terlalu besar (maks. 25 MB)',
  'This harness does not support attachments': 'Harness ini tidak mendukung lampiran',
  'This device is not allowed to upload files (the "User files" permission is off)':
      'Perangkat ini tidak diizinkan mengunggah file (izin “File pengguna” mati)',
  'Upload failed ({0})': 'Unggahan gagal ({0})',

  // ---- connect screen ----
  'PC address': 'Alamat PC',
  'IP or host:port — no http:// needed.': 'IP atau host:port — tanpa http://.',
  'Remote-control password': 'Kata sandi kontrol jarak jauh',
  'set on the PC': 'diatur di PC',
  'Show password': 'Tampilkan kata sandi',
  'Hide password': 'Sembunyikan kata sandi',
  'Device name': 'Nama perangkat',
  'Shown on the PC in the approval request': 'Ditampilkan di PC dalam permintaan akses',
  'Request access': 'Minta akses',
  'How access works': 'Cara kerja akses',
  '1. Enter the PC address and tap Connect — or tap Scan QR code and scan the pairing QR shown on the PC (http://127.0.0.1:8787/pair). The QR carries a one-time code that works instead of the password.\n2. If the PC remembers this device, you are in — no password needed.\n3. Otherwise enter the remote-control password (set on the PC: node bridge/bridge.mjs --set-password).\n4. On the PC open http://127.0.0.1:8787/admin, choose permissions and press Approve. With “Remember this device” ticked the phone connects without a password next time.\n5. Find hosts on Wi-Fi discovers PocketHarness PCs in your local network. For access outside home Wi-Fi install Tailscale on the PC and phone (free).':
      '1. Masukkan alamat PC dan ketuk Sambungkan — atau ketuk Pindai kode QR dan pindai QR pemasangan yang ditampilkan di PC (http://127.0.0.1:8787/pair). QR berisi kode sekali pakai yang berlaku sebagai pengganti kata sandi.\n2. Jika PC mengingat perangkat ini, Anda langsung masuk — tanpa kata sandi.\n3. Jika tidak, masukkan kata sandi kontrol jarak jauh (diatur di PC: node bridge/bridge.mjs --set-password).\n4. Di PC, buka http://127.0.0.1:8787/admin, pilih izin, lalu tekan Setujui. Dengan “Ingat perangkat ini” dicentang, ponsel akan tersambung tanpa kata sandi lain kali.\n5. Cari host di Wi-Fi menemukan PC PocketHarness di jaringan lokal Anda. Untuk akses di luar Wi-Fi rumah, pasang Tailscale di PC dan ponsel (gratis).',
  'Scan QR code': 'Pindai kode QR',
  'Searching…': 'Mencari…',
  'Find hosts on Wi-Fi': 'Cari host di Wi-Fi',
  'Forget the QR code': 'Lupakan kode QR',
  'Found on this network ({0})': 'Ditemukan di jaringan ini ({0})',
  'Save to Quick connect': 'Simpan ke Sambungan cepat',
  'Quick connect': 'Sambungan cepat',
  'Add host': 'Tambah host',
  'No saved hosts yet. Type an address above and tap “Add host”.':
      'Belum ada host tersimpan. Ketik alamat di atas dan ketuk “Tambah host”.',
  'Remove from quick connect': 'Hapus dari sambungan cepat',
  'Saved hosts will appear here. Add the PC address you connect to most often for one-tap access.':
      'Host tersimpan akan muncul di sini. Tambahkan alamat PC yang paling sering Anda sambungkan untuk akses sekali ketuk.',
  'Enter the IP address or host name': 'Masukkan alamat IP atau nama host',
  'Port must be a number from 1 to 65535': 'Port harus berupa angka dari 1 hingga 65535',
  'IP address or host': 'Alamat IP atau host',
  'Name (optional)': 'Nama (opsional)',
  'Home PC': 'PC rumah',
  'Port': 'Port',
  'Enter the PC address (IP and port), e.g. 100.64.0.10:8787':
      'Masukkan alamat PC (IP dan port), mis. 100.64.0.10:8787',
  'Enter a valid address, e.g. 100.64.0.10:8787':
      'Masukkan alamat yang valid, mis. 100.64.0.10:8787',
  'Enter the remote-control password': 'Masukkan kata sandi kontrol jarak jauh',
  'No PocketHarness PCs found on this Wi-Fi. Check that the phone and the PC are on the same network and the gateway is running.':
      'Tidak ada PC PocketHarness yang ditemukan di Wi-Fi ini. Periksa bahwa ponsel dan PC berada di jaringan yang sama dan gateway berjalan.',
  'Saved “{0}” to Quick connect': '“{0}” disimpan ke Sambungan cepat',
  '{0} saved hosts': '{0} host tersimpan',
  '{0} saved host': '{0} host tersimpan',
  'Your AI agent harness in your pocket': 'Harness agen AI Anda di saku',
  'The PC does not remember this device yet. Enter the remote-control password set on the PC to send an access request.':
      'PC belum mengingat perangkat ini. Masukkan kata sandi kontrol jarak jauh yang diatur di PC untuk mengirim permintaan akses.',
  'Pairing code {0} from the QR will be used instead of the password':
      'Kode pemasangan {0} dari QR akan dipakai sebagai pengganti kata sandi',
  'Address from the QR code': 'Alamat dari kode QR',
  'Address from the QR code ({0})': 'Alamat dari kode QR ({0})',

  // ---- access pending ----
  'Access denied on the PC.': 'Akses ditolak di PC.',
  'The request expired after 5 minutes. Try again.':
      'Permintaan kedaluwarsa setelah 5 menit. Coba lagi.',
  'The request is no longer valid (the bridge may have restarted). Try again.':
      'Permintaan tidak lagi valid (gateway mungkin telah dimulai ulang). Coba lagi.',
  'Waiting for approval on the PC': 'Menunggu persetujuan di PC',
  'Device: {0} · bridge: {1}': 'Perangkat: {0} · gateway: {1}',
  'Approve this request on the PC': 'Setujui permintaan ini di PC',
  '1. Open http://127.0.0.1:8787/admin in a browser on the PC running the PocketHarness gateway.\n2. In “Access requests” choose permissions for this device: View, Control, Model (and Admin if needed).\n3. Tick “Remember this device” (stays approved until revoked) and press Approve.':
      '1. Buka http://127.0.0.1:8787/admin di peramban pada PC yang menjalankan gateway PocketHarness.\n2. Di “Permintaan akses”, pilih izin untuk perangkat ini: Lihat, Kontrol, Model (dan Admin jika perlu).\n3. Centang “Ingat perangkat ini” (tetap disetujui hingga dicabut) lalu tekan Setujui.',
  'Waiting… request expires in {0}': 'Menunggu… permintaan kedaluwarsa dalam {0}',
  'Connection lost, retrying: {0}': 'Koneksi terputus, mencoba lagi: {0}',
  'Request ID: {0}': 'ID permintaan: {0}',

  // ---- QR scanner ----
  'This is not a PocketHarness pairing QR code': 'Ini bukan kode QR pemasangan PocketHarness',
  'Scan pairing QR': 'Pindai QR pemasangan',
  'Torch': 'Senter',
  'Switch camera': 'Ganti kamera',
  'Camera permission is needed to scan the QR code. Allow the camera in Android settings, or type the PC address manually.':
      'Izin kamera diperlukan untuk memindai kode QR. Izinkan kamera di pengaturan Android atau ketik alamat PC secara manual.',
  'The camera is not available on this device. Type the PC address manually.':
      'Kamera tidak tersedia di perangkat ini. Ketik alamat PC secara manual.',
  'Enter address manually': 'Ketik alamat secara manual',
  'Point the camera at the QR code on the PC pairing page (http://127.0.0.1:8787/pair)':
      'Arahkan kamera ke kode QR di halaman pemasangan PC (http://127.0.0.1:8787/pair)',

  // ---- home / projects / sessions ----
  'Remote control was stopped on the PC. Tap Connect to sign in again.':
      'Kontrol jarak jauh dihentikan di PC. Ketuk Sambungkan untuk masuk lagi.',
  'Remote control was stopped on the PC. Tap Reconnect to sign in again.':
      'Kontrol jarak jauh dihentikan di PC. Ketuk Sambungkan ulang untuk masuk lagi.',
  'The PC still does not let this device in. If access was revoked on the PC, tap “Change connection” and request it again with the password.':
      'PC masih belum mengizinkan perangkat ini masuk. Jika akses dicabut di PC, ketuk “Ganti koneksi” dan minta lagi dengan kata sandi.',
  'The PC still does not let this device in. Wait for the PC to release it (✕ Keep) and tap Reconnect again. If access was revoked, go back and request it again with the password.':
      'PC masih belum mengizinkan perangkat ini masuk. Tunggu PC melepaskannya (✕ Pertahankan) lalu ketuk Sambungkan ulang lagi. Jika akses dicabut, kembali dan minta lagi dengan kata sandi.',
  'Cannot reconnect: {0}': 'Tidak dapat menyambung ulang: {0}',
  'Could not create a new chat': 'Tidak dapat membuat obrolan baru',
  'The new chat was created, but it is not in the list yet':
      'Obrolan baru sudah dibuat, tetapi belum ada di daftar',
  'New chat': 'Obrolan baru',
  'New Chat': 'Obrolan baru',
  'Projects': 'Proyek',
  'No projects yet': 'Belum ada proyek',
  'Chats': 'Obrolan',
  'No chats yet': 'Belum ada obrolan',
  'Disconnected on the PC': 'Terputus di PC',
  'Cannot reach the bridge': 'Tidak dapat menjangkau gateway',
  'Change connection': 'Ganti koneksi',
  'Update available: v{0}': 'Pembaruan tersedia: v{0}',
  'Update available: v{0} (you have {1})': 'Pembaruan tersedia: v{0} (Anda punya {1})',
  'Hide sub-sessions': 'Sembunyikan subsesi',
  'Sub-sessions ({0})': 'Subsesi ({0})',
  'No Project': 'Tanpa proyek',
  'PC admin': 'Admin PC',
  'Connection': 'Koneksi',

  // ---- session screen ----
  'Could not load older messages: {0}': 'Tidak dapat memuat pesan lama: {0}',
  'This device is not allowed to send tasks': 'Perangkat ini tidak diizinkan mengirim tugas',
  '{0} is open in Bionic on the PC — finish the choices there':
      '{0} terbuka di Bionic di PC — selesaikan pilihan di sana',
  '{0} is ready in the Bionic composer on the PC — finish and send it there':
      '{0} siap di composer Bionic di PC — selesaikan dan kirim di sana',
  'Renamed this chat to “{0}”': 'Obrolan diganti nama menjadi “{0}”',
  'Rename requested': 'Penggantian nama diminta',
  '{0}: command sent to Bionic': '{0}: perintah dikirim ke Bionic',
  'Could not run the command': 'Tidak dapat menjalankan perintah',
  'Add a {0} after {1} — e.g. {2} Project notes':
      'Tambahkan {0} setelah {1} — mis. {2} Catatan proyek',
  'Pick a command from the list above': 'Pilih perintah dari daftar di atas',
  'Added to send queue': 'Ditambahkan ke antrean kirim',
  'Could not send the message': 'Tidak dapat mengirim pesan',
  'This device is not allowed to manage the queue':
      'Perangkat ini tidak diizinkan mengelola antrean',
  'Sent, but a copy is still in the queue — remove it manually.':
      'Terkirim, tetapi salinannya masih di antrean — hapus secara manual.',
  'Could not update the queue': 'Tidak dapat memperbarui antrean',
  'Send now?': 'Kirim sekarang?',
  'This stops the current turn and sends this queued message right away. The rest of the queue stays queued.':
      'Ini menghentikan giliran saat ini dan langsung mengirim pesan antrean ini. Sisa antrean tetap menunggu.',
  'Stop and send': 'Hentikan dan kirim',
  'Edit queued message': 'Edit pesan antrean',
  'Message text': 'Teks pesan',
  'This device is not allowed to send attachments':
      'Perangkat ini tidak diizinkan mengirim lampiran',
  'Up to {0} attachments per message': 'Hingga {0} lampiran per pesan',
  'Speech recognition is not available on this device. Enable Google speech services or use the keyboard.':
      'Pengenalan suara tidak tersedia di perangkat ini. Aktifkan layanan suara Google atau gunakan keyboard.',
  'Speech recognition is not available on this device':
      'Pengenalan suara tidak tersedia di perangkat ini',
  'Voice input error: {0}': 'Galat input suara: {0}',
  'Auto-compact: on at {0} tokens': 'Auto-compact: aktif pada {0} token',
  'Auto-compact: off': 'Auto-compact: nonaktif',
  'This device is not allowed to change shell command settings':
      'Perangkat ini tidak diizinkan mengubah pengaturan perintah shell',
  'Shell mode: {0}': 'Mode shell: {0}',
  'Could not change the shell mode': 'Tidak dapat mengubah mode shell',
  'Could not stop the session': 'Tidak dapat menghentikan sesi',
  'Could not submit the answer': 'Tidak dapat mengirim jawaban',
  'Your answer': 'Jawaban Anda',
  'Tell the agent what to do instead…': 'Beri tahu agen apa yang harus dilakukan sebagai gantinya…',
  'This device is not allowed to change the model': 'Perangkat ini tidak diizinkan mengganti model',
  'Approval needed in another chat: {0}': 'Perlu persetujuan di obrolan lain: {0}',
  'Approval needed in another chat': 'Perlu persetujuan di obrolan lain',
  'Remote control offline — {0}': 'Kontrol jarak jauh offline — {0}',
  'Remote control is not available for this harness':
      'Kontrol jarak jauh tidak tersedia untuk harness ini',
  'Send a follow-up message': 'Kirim pesan lanjutan',
  'Ask the agent to do something': 'Minta agen melakukan sesuatu',
  'Disconnected — remote control was stopped on the PC.':
      'Terputus — kontrol jarak jauh dihentikan di PC.',
  'View only — this device is not allowed to send tasks or answer approvals':
      'Hanya lihat — perangkat ini tidak diizinkan mengirim tugas atau menjawab persetujuan',
  'Reconnecting…': 'Menyambung ulang…',
  'Reconnected': 'Tersambung ulang',
  'This session has no messages yet': 'Sesi ini belum memiliki pesan',
  'Loading…': 'Memuat…',
  'Load older messages': 'Muat pesan lama',
  '{0} new message': '{0} pesan baru',
  '{0} new messages': '{0} pesan baru',
  'Jump to latest': 'Ke terbaru',
  'The agent is waiting for your approval': 'Agen menunggu persetujuan Anda',
  '{0} queued': '{0} di antrean',
  '{0} entries': '{0} entri',
  'Live updates': 'Pembaruan langsung',
  'Polling': 'Polling',
  'Session': 'Sesi',

  // ---- native notifications ----
  'Disconnected from {0}': 'Terputus dari {0}',
  'Remote control was stopped on the PC. Tap to open PocketHarness and reconnect.':
      'Kontrol jarak jauh dihentikan di PC. Ketuk untuk membuka PocketHarness dan menyambung ulang.',
  'Agent error': 'Galat agen',
  'Agent stopped': 'Agen dihentikan',
  'Connected to {0}': 'Tersambung ke {0}',
  ' · approval needed': ' · perlu persetujuan',
  ' · agent is working': ' · agen sedang bekerja',
  'Approval not sent': 'Persetujuan tidak terkirim',
  'This approval needs a typed answer — open the chat.':
      'Persetujuan ini memerlukan jawaban tertulis — buka obrolan.',
  'Open PocketHarness to answer the approval.': 'Buka PocketHarness untuk menjawab persetujuan.',

  // ---- composer / queue ----
  'Approval request': 'Permintaan persetujuan',
  'Answer on the PC — this device is not allowed to answer.':
      'Jawab di PC — perangkat ini tidak diizinkan menjawab.',
  'Open the harness on the PC to answer this request.':
      'Buka harness di PC untuk menjawab permintaan ini.',
  'Attach files': 'Lampirkan file',
  'Stop dictation': 'Hentikan dikte',
  'Dictate a message': 'Dikte pesan',
  'Add to send queue': 'Tambah ke antrean kirim',
  'Uploading…': 'Mengunggah…',
  'Model': 'Model',
  'Queued · {0}': 'Antrean · {0}',
  'Sent after the current turn': 'Dikirim setelah giliran saat ini',
  '(attachments only)': '(hanya lampiran)',
  '(empty)': '(kosong)',
  'Steering': 'Pengarahan',
  'Scheduled': 'Dijadwalkan',
  'Send now': 'Kirim sekarang',
  'Cancel steering': 'Batalkan pengarahan',
  'Steer after tools': 'Arahkan setelah alat',
  'Edit from the PC (message has attachments)': 'Edit dari PC (pesan memiliki lampiran)',
  'Remove from queue': 'Hapus dari antrean',

  // ---- transcript / tool blocks ----
  'Worked': 'Bekerja',
  'Worked for {0}': 'Bekerja {0}',
  'Called {0} tool': '{0} alat dipanggil',
  'Called {0} tools': '{0} alat dipanggil',
  'read {0} file': 'membaca {0} file',
  'read {0} files': 'membaca {0} file',
  'edited {0} file': 'mengubah {0} file',
  'edited {0} files': 'mengubah {0} file',
  'Reasoned': 'Menalar',
  'Interrupted': 'Terganggu',
  'failed': 'gagal',
  'Image unavailable': 'Gambar tidak tersedia',
  'Waiting for result…': 'Menunggu hasil…',
  'Showing {0}k of {1}k characters': 'Menampilkan {0}k dari {1}k karakter',
  '(no output)': '(tidak ada keluaran)',
  'Waiting for an answer on the PC': 'Menunggu jawaban di PC',
  'Sub-session': 'Subsesi',

  // ---- attachments ----
  'Could not load the user storage': 'Tidak dapat memuat penyimpanan pengguna',
  'Could not list the folder on the PC': 'Tidak dapat menampilkan daftar folder di PC',
  'Upload to user storage': 'Unggah ke penyimpanan pengguna',
  'Could not open the file picker': 'Tidak dapat membuka pemilih file',
  '{0}: the file is empty': '{0}: file kosong',
  '{0}: larger than 25 MB': '{0}: lebih dari 25 MB',
  '{0}: upload failed': '{0}: unggahan gagal',
  'Could not delete the file from the user storage':
      'Tidak dapat menghapus file dari penyimpanan pengguna',
  '{0} of {1}': '{0} dari {1}',
  'User storage': 'Penyimpanan pengguna',
  'Host storage': 'Penyimpanan host',
  'Upload from this phone': 'Unggah dari ponsel ini',
  'Files stay on the PC for a week and can be attached to any task.':
      'File tetap di PC selama seminggu dan dapat dilampirkan ke tugas apa pun.',
  'User storage is empty': 'Penyimpanan pengguna kosong',
  'Upload a file from this phone — it will be attached to your next message and kept here.':
      'Unggah file dari ponsel ini — file akan dilampirkan ke pesan berikutnya dan disimpan di sini.',
  'Delete from storage': 'Hapus dari penyimpanan',
  'Up one folder': 'Naik satu folder',
  'Home': 'Beranda',
  'Folder': 'Folder',
  'This folder is empty': 'Folder ini kosong',
  'Pick another folder on the left or go up.': 'Pilih folder lain di kiri atau naik.',
  'Showing the first 500 entries — open a subfolder to see the rest.':
      'Menampilkan 500 entri pertama — buka subfolder untuk melihat sisanya.',
  'Attachments are off for this device': 'Lampiran mati untuk perangkat ini',
  'File access is a separate permission on the PC:\n• User files — upload from this phone and attach those files\n• Host files — browse folders on the PC and attach files from there\n\nOn the PC open http://127.0.0.1:8787/admin, find this device and tick the permissions you need. They apply immediately.':
      'Akses file adalah izin terpisah di PC:\n• File pengguna — unggah dari ponsel ini dan lampirkan file tersebut\n• File host — jelajahi folder di PC dan lampirkan file dari sana\n\nDi PC, buka http://127.0.0.1:8787/admin, temukan perangkat ini dan centang izin yang diperlukan. Izin berlaku segera.',

  // ---- auto-compact ----
  'Enter {0}–{1} tokens': 'Masukkan {0}–{1} token',
  'Auto-compact': 'Auto-compact',
  'Send /compact automatically when the context grows too large':
      'Kirim /compact otomatis saat konteks menjadi terlalu besar',
  'Auto-compact for this session': 'Auto-compact untuk sesi ini',
  'Runs /compact for this chat only, when the agent is idle.':
      'Menjalankan /compact hanya untuk obrolan ini, saat agen menganggur.',
  'Context limit (tokens)': 'Batas konteks (token)',
  'When the context reaches this many tokens, PocketHarness sends /compact to this chat.':
      'Saat konteks mencapai jumlah token ini, PocketHarness mengirim /compact ke obrolan ini.',
  'When the context reaches this many tokens, PocketHarness sends /compact to this chat. Now: {0} tokens.':
      'Saat konteks mencapai jumlah token ini, PocketHarness mengirim /compact ke obrolan ini. Sekarang: {0} token.',

  // ---- limits / billing ----
  '{0}% remaining': 'Tersisa {0}%',
  'Could not load the usage limits': 'Tidak dapat memuat batas penggunaan',
  'The usage limits come from the PC gateway (view permission).':
      'Batas penggunaan berasal dari gateway PC (izin lihat).',
  'No usage limits for this harness': 'Tidak ada batas penggunaan untuk harness ini',
  'This harness does not report a plan or weekly limits.':
      'Harness ini tidak melaporkan paket atau batas mingguan.',
  'No billing data yet': 'Belum ada data penagihan',
  'The harness has not cached the account usage. Open Billing once in the harness on the PC, then refresh.':
      'Harness belum menyimpan cache penggunaan akun. Buka Penagihan sekali di harness di PC, lalu segarkan.',
  'Billing': 'Penagihan',
  'Your plan': 'Paket Anda',
  'Usage limit': 'Batas penggunaan',
  'Updated {0}': 'Diperbarui {0}',
  'Billing account': 'Akun penagihan',
  'Cloud inference requests are billed to your account.':
      'Permintaan inferensi cloud ditagihkan ke akun Anda.',
  '5-hour usage limit': 'Batas penggunaan 5 jam',
  'Weekly usage limit': 'Batas penggunaan mingguan',
  'Resets {0}': 'Reset {0}',
  'Organization': 'Organisasi',
  'Personal': 'Pribadi',

  // ---- model sheet / shell modes / slash panel ----
  'Could not load the model list': 'Tidak dapat memuat daftar model',
  'Could not load the model list: {0}': 'Tidak dapat memuat daftar model: {0}',
  'Could not switch the model': 'Tidak dapat mengganti model',
  'Could not change reasoning': 'Tidak dapat mengubah penalaran',
  'Refresh models': 'Segarkan model',
  'Filter models': 'Saring model',
  'REASONING': 'PENALARAN',
  'No model list available': 'Tidak ada daftar model',
  'No models match': 'Tidak ada model yang cocok',
  'Max': 'Maks',
  'High': 'Tinggi',
  'Medium': 'Sedang',
  'Low': 'Rendah',
  'Minimal': 'Minimal',
  'Off': 'Nonaktif',
  'Don\'t allow shell commands': 'Jangan izinkan perintah shell',
  'Ask every time': 'Tanya setiap kali',
  'Get asked to review each command': 'Diminta meninjau setiap perintah',
  'Auto Review': 'Tinjau otomatis',
  'Agent reviews commands for you': 'Agen meninjau perintah untuk Anda',
  'Allow all': 'Izinkan semua',
  'Allow the agent to run any command': 'Izinkan agen menjalankan perintah apa pun',
  'Command approval settings': 'Pengaturan persetujuan perintah',
  'How the agent may run shell commands in this chat':
      'Cara agen menjalankan perintah shell di obrolan ini',
  'Loading commands…': 'Memuat perintah…',
  'Opens in the harness on the PC': 'Terbuka di harness di PC',
  'Type a {0} and tap Send — e.g. {1} Project notes':
      'Ketik {0} dan ketuk Kirim — mis. {1} Catatan proyek',
  'Tap Send to rename this chat to “{0}”':
      'Ketuk Kirim untuk mengganti nama obrolan ini menjadi “{0}”',
  'Opens {0} in the harness on the PC — tap Send to open it there':
      'Membuka {0} di harness di PC — ketuk Kirim untuk membukanya di sana',
  'Tap Send to run this command in the harness (it is not sent to the model)':
      'Ketuk Kirim untuk menjalankan perintah ini di harness (tidak dikirim ke model)',

  // ---- menu drawer / connection details ----
  'Disconnect from {0}?\n\nThis device is remembered on the PC, so you can reconnect without a password. “Revoke access” also removes this device on the PC: next time you will need the remote-control password and approval.':
      'Putuskan dari {0}?\n\nPerangkat ini diingat di PC, jadi Anda dapat menyambung ulang tanpa kata sandi. “Cabut akses” juga menghapus perangkat ini di PC: lain kali Anda memerlukan kata sandi kontrol jarak jauh dan persetujuan.',
  'Revoke access': 'Cabut akses',
  'Could not revoke access on the PC: {0}': 'Tidak dapat mencabut akses di PC: {0}',
  'Paired device': 'Perangkat terpasang',
  'View': 'Lihat',
  'Control': 'Kontrol',
  'Admin': 'Admin',
  'User files': 'File pengguna',
  'Host files': 'File host',
  'No permissions': 'Tanpa izin',
  'Bridge': 'Gateway',
  'PC': 'PC',
  'Device': 'Perangkat',
  'Access': 'Akses',
  'Connection & access': 'Koneksi & akses',
  'Change host / add host': 'Ganti host / tambah host',
  'Auto-reconnect after Stop: on': 'Sambung ulang otomatis setelah Stop: aktif',
  'Auto-reconnect after Stop: off': 'Sambung ulang otomatis setelah Stop: nonaktif',
  'QUICK CONNECT': 'SAMBUNGAN CEPAT',
  'Saved hosts appear here for one-tap switching. Open the connect screen to add one.':
      'Host tersimpan muncul di sini untuk beralih sekali ketuk. Buka layar koneksi untuk menambah.',
  'Usage limits': 'Batas penggunaan',
  'Plan and weekly limits': 'Paket dan batas mingguan',
  'PocketHarness {0} is available': 'PocketHarness {0} tersedia',
  'PocketHarness {0} is available · you have {1}': 'PocketHarness {0} tersedia · Anda punya {1}',

  // ---- settings ----
  'Notifications': 'Notifikasi',
  'Background connection': 'Koneksi latar belakang',
  'Auto-reconnect after Stop on the PC': 'Sambung ulang otomatis setelah Stop di PC',
  'Off: after the PC stops remote control and keeps this device remembered (✕), PocketHarness stays disconnected until you tap Reconnect. On: it signs back in by itself when the PC lets it.':
      'Nonaktif: setelah PC menghentikan kontrol jarak jauh dan tetap mengingat perangkat ini (✕), PocketHarness tetap terputus sampai Anda mengetuk Sambungkan ulang. Aktif: ia masuk kembali sendiri saat PC mengizinkan.',
  'Agent notifications': 'Notifikasi agen',
  'Local alerts on this phone: the agent is working, needs approval, finished or failed.':
      'Peringatan lokal di ponsel ini: agen sedang bekerja, butuh persetujuan, selesai, atau gagal.',
  'Agent is working': 'Agen sedang bekerja',
  'Shown while a turn runs in the background, with a Stop button.':
      'Ditampilkan saat giliran berjalan di latar belakang, dengan tombol Hentikan.',
  'Approval needed': 'Perlu persetujuan',
  'The approval choices (Approve / Deny) become notification buttons.':
      'Pilihan persetujuan (Setujui / Tolak) menjadi tombol notifikasi.',
  'Agent finished': 'Agen selesai',
  'Finished, stopped or hit an error. Tap the alert to open the chat.':
      'Selesai, dihentikan, atau galat. Ketuk peringatan untuk membuka obrolan.',
  'Only when the app is in the background': 'Hanya saat aplikasi di latar belakang',
  'Off: alerts also arrive while you are looking at PocketHarness.':
      'Nonaktif: peringatan juga datang saat Anda melihat PocketHarness.',
  'Keep the connection alive in the background': 'Jaga koneksi tetap hidup di latar belakang',
  'Android shows an ongoing "Connected to <PC>" notification (low importance) and keeps live updates and alerts coming while the app is not on screen. Off: the connection may pause when you leave the app.':
      'Android menampilkan notifikasi tetap “Tersambung ke <PC>” (kepentingan rendah) dan menjaga pembaruan langsung serta peringatan saat aplikasi tidak di layar. Nonaktif: koneksi dapat dijeda saat Anda meninggalkan aplikasi.',
  'System notifications are allowed': 'Notifikasi sistem diizinkan',
  'Android blocks notifications for PocketHarness, so alerts cannot appear yet.':
      'Android memblokir notifikasi untuk PocketHarness, jadi peringatan belum dapat muncul.',
  'Notifications work — alerts from your agent will appear here.':
      'Notifikasi berfungsi — peringatan dari agen Anda akan muncul di sini.',

  // ---- update dialog / updater ----
  'Checking for updates…': 'Memeriksa pembaruan…',
  'You have the latest version ({0})': 'Anda memiliki versi terbaru ({0})',
  'PocketHarness {0} is available. You have {1}.': 'PocketHarness {0} tersedia. Anda punya {1}.',
  'Download size: {0}': 'Ukuran unduhan: {0}',
  'This release has no APK attached. Open GitHub Releases to download it manually.':
      'Rilis ini tidak melampirkan APK. Buka GitHub Releases untuk mengunduhnya secara manual.',
  'What\'s new': 'Yang baru',
  'Allow app installs': 'Izinkan pemasangan aplikasi',
  'Android needs your permission to install updates for PocketHarness. Open the settings, enable "Allow from this source", come back and tap Update again — the APK is already downloaded.':
      'Android memerlukan izin Anda untuk memasang pembaruan PocketHarness. Buka pengaturan, aktifkan “Izinkan dari sumber ini”, kembali dan ketuk Perbarui lagi — APK sudah diunduh.',
  'Open settings': 'Buka pengaturan',
  'Download failed. Check the connection and try again.':
      'Unduhan gagal. Periksa koneksi dan coba lagi.',
  '{0} downloaded': '{0} diunduh',
  'Downloading {0}': 'Mengunduh {0}',
  'Update check failed. Check the internet connection.':
      'Pemeriksaan pembaruan gagal. Periksa koneksi internet.',
  'Update server did not respond. Check the internet connection.':
      'Server pembaruan tidak merespons. Periksa koneksi internet.',
  'No internet connection to check for updates.':
      'Tidak ada koneksi internet untuk memeriksa pembaruan.',
  'Update check failed: {0}': 'Pemeriksaan pembaruan gagal: {0}',
  'GitHub rate limit reached. Try again in a few minutes.':
      'Batas permintaan GitHub tercapai. Coba lagi dalam beberapa menit.',
  'Update check failed (HTTP {0}).': 'Pemeriksaan pembaruan gagal (HTTP {0}).',
  'Unexpected response from the update server.': 'Respons tak terduga dari server pembaruan.',
  'This release has no APK attached.': 'Rilis ini tidak melampirkan APK.',
  'The release APK link is not valid.': 'Tautan APK rilis tidak valid.',
  'Download server did not respond.': 'Server unduhan tidak merespons.',
  'No internet connection to download the update.':
      'Tidak ada koneksi internet untuk mengunduh pembaruan.',
  'Download failed: {0}': 'Unduhan gagal: {0}',
  'Download failed (HTTP {0}).': 'Unduhan gagal (HTTP {0}).',
  'Download cancelled.': 'Unduhan dibatalkan.',
  'Download interrupted. Check the connection and try again.':
      'Unduhan terganggu. Periksa koneksi dan coba lagi.',
  'The downloaded file is incomplete. Try again.': 'File yang diunduh tidak lengkap. Coba lagi.',
  'Could not save the update file.': 'Tidak dapat menyimpan file pembaruan.',

  // ---- voice problems ----
  'Microphone is still not allowed. Enable it in the app settings.':
      'Mikrofon masih belum diizinkan. Aktifkan di pengaturan aplikasi.',
  'Microphone permission is off': 'Izin mikrofon mati',
  'PocketHarness is not allowed to use the microphone right now. Allow Microphone for PocketHarness and tap the mic button again.':
      'PocketHarness tidak diizinkan menggunakan mikrofon saat ini. Izinkan Mikrofon untuk PocketHarness dan ketuk tombol mikrofon lagi.',
  'Allow microphone': 'Izinkan mikrofon',
  'App settings': 'Pengaturan aplikasi',
  'Microphone is blocked by the system': 'Mikrofon diblokir oleh sistem',
  'The permission is granted, but the system privacy switch (AppOps) still blocks the microphone for PocketHarness. Open the app settings and allow Microphone there; on Xiaomi/MIUI also check Privacy protection → Microphone access.':
      'Izin diberikan, tetapi sakelar privasi sistem (AppOps) masih memblokir mikrofon untuk PocketHarness. Buka pengaturan aplikasi dan izinkan Mikrofon di sana; di Xiaomi/MIUI periksa juga Perlindungan privasi → Akses mikrofon.',
  'Voice input settings': 'Pengaturan input suara',
  'Speech recognition is set up wrongly': 'Pengenalan suara salah dikonfigurasi',
  'PocketHarness is selected as the phone\'s speech recognition service, but it is not one. Choose another recognizer — for example Google speech services — in Voice input settings.':
      'PocketHarness dipilih sebagai layanan pengenalan suara ponsel, tetapi bukan. Pilih pengenal lain — misalnya layanan suara Google — di pengaturan input suara.',
  'Speech service has no microphone permission': 'Layanan suara tidak memiliki izin mikrofon',
  'PocketHarness has the microphone, but the phone\'s recognition service “{0}” is denied its own Microphone permission, so it refuses every request. Allow Microphone for it, or switch to another recognizer (for example Google speech services) in Voice input settings.':
      'PocketHarness memiliki mikrofon, tetapi layanan pengenalan ponsel “{0}” tidak memiliki izin Mikrofon sendiri, sehingga menolak setiap permintaan. Izinkan Mikrofon untuknya atau beralih ke pengenal lain (misalnya layanan suara Google) di pengaturan input suara.',
  'PocketHarness has the microphone, but the phone\'s recognition service “{0}” ({1}) is denied its own Microphone permission, so it refuses every request. Allow Microphone for it, or switch to another recognizer (for example Google speech services) in Voice input settings.':
      'PocketHarness memiliki mikrofon, tetapi layanan pengenalan ponsel “{0}” ({1}) tidak memiliki izin Mikrofon sendiri, sehingga menolak setiap permintaan. Izinkan Mikrofon untuknya atau beralih ke pengenal lain (misalnya layanan suara Google) di pengaturan input suara.',
  'Allow microphone for {0}': 'Izinkan mikrofon untuk {0}',
  'No speech recognition service': 'Tidak ada layanan pengenalan suara',
  'The phone has no speech recognition service selected. Install or enable Google speech services, then pick it in Voice input settings.':
      'Ponsel tidak memilih layanan pengenalan suara. Pasang atau aktifkan layanan suara Google, lalu pilih di pengaturan input suara.',
  'Voice input was refused': 'Input suara ditolak',
  'The recognition service “{0}” refused the microphone (error_permission). Grant Microphone access to it, or switch to another recognizer — for example Google speech services — in Voice input settings.':
      'Layanan pengenalan “{0}” menolak mikrofon (error_permission). Berikan akses mikrofon untuknya atau beralih ke pengenal lain — misalnya layanan suara Google — di pengaturan input suara.',
  '{0} settings': 'Pengaturan {0}',

  // ---- control errors ----
  'Something went wrong': 'Terjadi kesalahan',
  'This chat is not in the harness sidebar. Sub-sessions and hidden chats can only be controlled from the PC.':
      'Obrolan ini tidak ada di bilah samping harness. Subsesi dan obrolan tersembunyi hanya dapat dikontrol dari PC.',
  'The harness did not switch to this chat. Try again.':
      'Harness tidak beralih ke obrolan ini. Coba lagi.',
  'The harness switched chats while sending. Try again.':
      'Harness mengganti obrolan saat mengirim. Coba lagi.',
  'Could not type into the harness composer. Try again.':
      'Tidak dapat mengetik ke composer harness. Coba lagi.',
  'The Send button is not available right now.': 'Tombol Kirim tidak tersedia saat ini.',
  'Could not open the model picker in the harness.':
      'Tidak dapat membuka pemilih model di harness.',
  'Could not open the reasoning menu in the harness.':
      'Tidak dapat membuka menu penalaran di harness.',
  'This model is not available in the harness.': 'Model ini tidak tersedia di harness.',
  'This reasoning level is not available for the selected model.':
      'Tingkat penalaran ini tidak tersedia untuk model yang dipilih.',
  'This approval is no longer pending.': 'Persetujuan ini tidak lagi menunggu.',
  'The approval choice was not found in the harness.':
      'Pilihan persetujuan tidak ditemukan di harness.',
  'The session is not running.': 'Sesi tidak sedang berjalan.',
  'Could not find the New Chat button in the harness.':
      'Tidak dapat menemukan tombol Obrolan baru di harness.',
  'The harness did not open a new chat. Try again.':
      'Harness tidak membuka obrolan baru. Coba lagi.',
  'Remote control is not available.': 'Kontrol jarak jauh tidak tersedia.',
  'The harness composer is not ready. Try again.': 'Composer harness belum siap. Coba lagi.',
  'Session id is missing.': 'ID sesi hilang.',
  'This harness does not support this action.': 'Harness ini tidak mendukung tindakan ini.',
  'The harness on the PC is not reachable.': 'Harness di PC tidak dapat dijangkau.',
  'The session is still working. Wait for it to finish or stop it first.':
      'Sesi masih bekerja. Tunggu hingga selesai atau hentikan dulu.',
  'The session started working again. Try Send now once more.':
      'Sesi mulai bekerja lagi. Ketuk Kirim sekarang sekali lagi.',
  'This queued message is no longer in the queue.': 'Pesan antrean ini tidak lagi di antrean.',
  'Queued message id is missing.': 'ID pesan antrean hilang.',
  'The message text is empty.': 'Teks pesan kosong.',
  'Messages with attachments can only be removed from the queue; edit or send them from the PC.':
      'Pesan dengan lampiran hanya dapat dihapus dari antrean; edit atau kirim dari PC.',
  'Could not find that queued message in the harness. Refresh and try again.':
      'Tidak dapat menemukan pesan antrean itu di harness. Segarkan dan coba lagi.',
  'The harness did not remove the queued message in time. Try again.':
      'Harness tidak menghapus pesan antrean tepat waktu. Coba lagi.',
  'Unknown shell-command policy.': 'Kebijakan perintah shell tidak dikenal.',
  'The current turn did not stop in time. Try again.':
      'Giliran saat ini tidak berhenti tepat waktu. Coba lagi.',
  'This command is not supported by the harness.': 'Perintah ini tidak didukung harness.',
  'The harness menu does not have this command right now.':
      'Menu harness tidak memiliki perintah ini saat ini.',
  'Could not open the command menu in the harness. Try again.':
      'Tidak dapat membuka menu perintah di harness. Coba lagi.',
  'The harness did not run the command. Try again.':
      'Harness tidak menjalankan perintah. Coba lagi.',
  'This command does not take any text after it.': 'Perintah ini tidak menerima teks setelahnya.',
  'Could not fill the rename dialog in the harness. Try again.':
      'Tidak dapat mengisi dialog ganti nama di harness. Coba lagi.',
  'An attached file is no longer available. Attach it again.':
      'File yang dilampirkan tidak lagi tersedia. Lampirkan lagi.',
  'Too many attachments for one message (max 8).':
      'Terlalu banyak lampiran untuk satu pesan (maks. 8).',
  'Attachments are too large (max 30 MB per message).':
      'Lampiran terlalu besar (maks. 30 MB per pesan).',
  'The file is too large (max 25 MB).': 'File terlalu besar (maks. 25 MB).',
  'The file is no longer on the PC. Pick it again from host storage.':
      'File tidak lagi ada di PC. Pilih lagi dari penyimpanan host.',
  'That path on the PC is a folder, not a file.': 'Jalur itu di PC adalah folder, bukan file.',
  'The file on the PC is larger than 25 MB.': 'File di PC lebih dari 25 MB.',
  'The PC could not read that file.': 'PC tidak dapat membaca file itu.',
  'The PC denied access to that folder.': 'PC menolak akses ke folder itu.',
  'That path is outside the folders shared from the PC.':
      'Jalur itu di luar folder yang dibagikan dari PC.',
  'No host folders are shared on the PC.': 'Tidak ada folder host yang dibagikan di PC.',
  'Pick a file on the PC first.': 'Pilih file di PC dulu.',
  'Pick a model first.': 'Pilih model dulu.',
  'The CLI harness command failed. Check the gateway log on the PC.':
      'Perintah CLI harness gagal. Periksa log gateway di PC.',
  'The CLI harness command timed out.': 'Perintah CLI harness habis waktu.',
  'No CLI command is configured on the PC gateway (--cli-command).':
      'Tidak ada perintah CLI yang dikonfigurasi di gateway PC (--cli-command).',
  'The OpenAI-compatible server rejected the request (check the API key on the PC).':
      'Server kompatibel OpenAI menolak permintaan (periksa kunci API di PC).',
  'Remote control is offline. The harness must be running with its control interface enabled (for Bionic: --remote-debugging-port=9222, see scripts/start-bionic-debug.cmd).':
      'Kontrol jarak jauh offline. Harness harus berjalan dengan antarmuka kontrol aktif (untuk Bionic: --remote-debugging-port=9222, lihat scripts/start-bionic-debug.cmd).',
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
  'Light, dark, follow the phone or your own colours.': 'Terang, gelap, ikuti ponsel, atau warna Anda sendiri.',
  'Light': 'Terang',
  'Dark': 'Gelap',
  'Custom': 'Kustom',
  'Customise theme': 'Sesuaikan tema',
  'Custom theme': 'Tema kustom',
  'Background': 'Latar belakang',
  'Panel': 'Panel',
  'Text colour': 'Warna teks',
  'Messages, headings and labels. Secondary text follows automatically.': 'Pesan, judul, dan label. Teks sekunder menyesuaikan otomatis.',
  'Default': 'Bawaan',
  'White': 'Putih',
  'Soft grey': 'Abu lembut',
  'Warm': 'Hangat',
  'Blue tint': 'Sendu biru',
  'Pink tint': 'Sendu merah muda',
  'Agent reply in your colours': 'Balasan agen dalam warna Anda',
  'Message…': 'Pesan…',
  'The agent reply looks like this.': 'Balasan agen terlihat seperti ini.',
  'Secondary text follows the main colour.': 'Teks sekunder mengikuti warna utama.',
};
