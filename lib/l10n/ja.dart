// Japanese (ja) UI strings.
// Keys are the English source texts; {0}, {1} are placeholders filled at runtime.
const Map<String, String> l10nJa = {
  // ---- shared / common ----
  'Cancel': 'キャンセル',
  'Close': '閉じる',
  'Save': '保存',
  'Retry': '再試行',
  'Refresh': '更新',
  'Back': '戻る',
  'Menu': 'メニュー',
  'Connect': '接続',
  'Reconnect': '再接続',
  'Update': '更新',
  'Dismiss': '閉じる',
  'Submit': '送信',
  'Send': '送信',
  'Stop': '停止',
  'Remove': '削除',
  'Settings': '設定',
  'Language': '言語',
  'System': 'システム',
  'Test': 'テスト',
  'Allow': '許可',
  'Later': 'あとで',
  'Disconnect': '切断',
  'Copied': 'コピーしました',
  'Update available': 'アップデートがあります',
  'Check for updates': 'アップデートを確認',
  'now': 'たった今',
  'Jan': '1月',
  'Feb': '2月',
  'Mar': '3月',
  'Apr': '4月',
  'May': '5月',
  'Jun': '6月',
  'Jul': '7月',
  'Aug': '8月',
  'Sep': '9月',
  'Oct': '10月',
  'Nov': '11月',
  'Dec': '12月',

  // ---- connection / auth ----
  'Server did not respond': 'サーバーが応答しませんでした',
  'Cannot reach bridge ({0})': 'ゲートウェイに接続できません ({0})',
  'TLS handshake failed': 'TLS ハンドシェイクに失敗しました',
  'HTTP error: {0}': 'HTTP エラー: {0}',
  'Access denied: remote control was stopped on the PC or the token is invalid':
      'アクセス拒否: PC でリモート操作が停止されたか、トークンが無効です',
  'Not enough permissions for this action': 'この操作に必要な権限がありません',
  'Bridge error {0}': 'ゲートウェイエラー {0}',
  'Unexpected response from bridge': 'ゲートウェイから予期しない応答がありました',
  'Could not reach the PC ({0})': 'PC に接続できませんでした ({0})',
  'No remote-control password is set on the PC yet. On the PC open http://127.0.0.1:8787/admin (or run: node bridge/bridge.mjs --set-password).':
      'PC にリモート操作のパスワードがまだ設定されていません。PC で http://127.0.0.1:8787/admin を開くか、node bridge/bridge.mjs --set-password を実行してください。',
  'Wrong password': 'パスワードが正しくありません',
  'The pairing code is wrong or expired. Show a fresh QR code on the PC.':
      'ペアリングコードが正しくないか期限切れです。PC で新しい QR コードを表示してください。',
  'Too many wrong attempts. Try again in a few minutes.':
      '失敗回数が多すぎます。数分後にもう一度お試しください。',
  'Could not request access ({0})': 'アクセスをリクエストできませんでした ({0})',
  'Could not revoke access on the PC': 'PC でアクセスを取り消せませんでした',
  'Upload timed out': 'アップロードがタイムアウトしました',
  'The file is too large (max 25 MB)': 'ファイルが大きすぎます（最大 25 MB）',
  'This harness does not support attachments': 'このハーネスは添付ファイルに対応していません',
  'This device is not allowed to upload files (the "User files" permission is off)':
      'この端末はファイルをアップロードできません（「ユーザーファイル」権限がオフです）',
  'Upload failed ({0})': 'アップロードに失敗しました ({0})',

  // ---- connect screen ----
  'PC address': 'PC のアドレス',
  'IP or host:port — no http:// needed.': 'IP または host:port — http:// は不要です。',
  'Remote-control password': 'リモート操作のパスワード',
  'set on the PC': 'PC で設定したもの',
  'Show password': 'パスワードを表示',
  'Hide password': 'パスワードを隠す',
  'Device name': '端末名',
  'Shown on the PC in the approval request': 'PC の承認リクエストに表示されます',
  'Request access': 'アクセスをリクエスト',
  'How access works': 'アクセスの仕組み',
  '1. Enter the PC address and tap Connect — or tap Scan QR code and scan the pairing QR shown on the PC (http://127.0.0.1:8787/pair). The QR carries a one-time code that works instead of the password.\n2. If the PC remembers this device, you are in — no password needed.\n3. Otherwise enter the remote-control password (set on the PC: node bridge/bridge.mjs --set-password).\n4. On the PC open http://127.0.0.1:8787/admin, choose permissions and press Approve. With “Remember this device” ticked the phone connects without a password next time.\n5. Find hosts on Wi-Fi discovers PocketHarness PCs in your local network. For access outside home Wi-Fi install Tailscale on the PC and phone (free).':
      '1. PC のアドレスを入力して「接続」をタップします。または「QR コードをスキャン」をタップして、PC のペアリング画面 (http://127.0.0.1:8787/pair) に表示された QR コードを読み取ります。QR にはパスワードの代わりになるワンタイムコードが入っています。\n2. PC がこの端末を記憶している場合は、パスワードなしでそのまま入れます。\n3. 記憶していない場合は、リモート操作のパスワードを入力します（PC で設定: node bridge/bridge.mjs --set-password）。\n4. PC で http://127.0.0.1:8787/admin を開き、権限を選んで「承認」を押します。「この端末を記憶する」にチェックを入れると、次回からパスワードなしで接続できます。\n5. 「Wi-Fi 内のホストを検索」でローカルネットワーク内の PocketHarness の PC を見つけられます。自宅 Wi-Fi の外からアクセスするには、PC とスマホに Tailscale をインストールしてください（無料）。',
  'Scan QR code': 'QR コードをスキャン',
  'Searching…': '検索中…',
  'Find hosts on Wi-Fi': 'Wi-Fi 内のホストを検索',
  'Forget the QR code': 'QR コードを忘れる',
  'Found on this network ({0})': 'このネットワークで見つかったホスト ({0})',
  'Save to Quick connect': 'クイック接続に保存',
  'Quick connect': 'クイック接続',
  'Add host': 'ホストを追加',
  'No saved hosts yet. Type an address above and tap “Add host”.':
      '保存されたホストはまだありません。上にアドレスを入力して「ホストを追加」をタップしてください。',
  'Remove from quick connect': 'クイック接続から削除',
  'Saved hosts will appear here. Add the PC address you connect to most often for one-tap access.':
      '保存したホストがここに表示されます。よく接続する PC のアドレスを追加すると、ワンタップでアクセスできます。',
  'Enter the IP address or host name': 'IP アドレスまたはホスト名を入力してください',
  'Port must be a number from 1 to 65535': 'ポートは 1 から 65535 の数字で入力してください',
  'IP address or host': 'IP アドレスまたはホスト',
  'Name (optional)': '名前（任意）',
  'Home PC': '自宅の PC',
  'Port': 'ポート',
  'Enter the PC address (IP and port), e.g. 100.64.0.10:8787':
      'PC のアドレス（IP とポート）を入力してください。例: 100.64.0.10:8787',
  'Enter a valid address, e.g. 100.64.0.10:8787':
      '有効なアドレスを入力してください。例: 100.64.0.10:8787',
  'Enter the remote-control password': 'リモート操作のパスワードを入力してください',
  'No PocketHarness PCs found on this Wi-Fi. Check that the phone and the PC are on the same network and the gateway is running.':
      'この Wi-Fi に PocketHarness の PC は見つかりませんでした。スマホと PC が同じネットワークにあり、ゲートウェイが起動しているか確認してください。',
  'Saved “{0}” to Quick connect': '「{0}」をクイック接続に保存しました',
  '{0} saved hosts': '保存済みホスト {0} 件',
  '{0} saved host': '保存済みホスト {0} 件',
  'Your AI agent harness in your pocket': 'AI エージェントハーネスをポケットに',
  'The PC does not remember this device yet. Enter the remote-control password set on the PC to send an access request.':
      'PC はまだこの端末を記憶していません。PC で設定したリモート操作のパスワードを入力してアクセスをリクエストしてください。',
  'Pairing code {0} from the QR will be used instead of the password':
      'QR のペアリングコード {0} がパスワードの代わりに使われます',
  'Address from the QR code': 'QR コードのアドレス',
  'Address from the QR code ({0})': 'QR コードのアドレス ({0})',

  // ---- access pending ----
  'Access denied on the PC.': 'PC でアクセスが拒否されました。',
  'The request expired after 5 minutes. Try again.': 'リクエストは 5 分で期限切れになりました。もう一度お試しください。',
  'The request is no longer valid (the bridge may have restarted). Try again.':
      'リクエストは無効になりました（ゲートウェイが再起動した可能性があります）。もう一度お試しください。',
  'Waiting for approval on the PC': 'PC での承認待ちです',
  'Device: {0} · bridge: {1}': '端末: {0} · ゲートウェイ: {1}',
  'Approve this request on the PC': 'PC でこのリクエストを承認してください',
  '1. Open http://127.0.0.1:8787/admin in a browser on the PC running the PocketHarness gateway.\n2. In “Access requests” choose permissions for this device: View, Control, Model (and Admin if needed).\n3. Tick “Remember this device” (stays approved until revoked) and press Approve.':
      '1. PocketHarness ゲートウェイが動いている PC のブラウザーで http://127.0.0.1:8787/admin を開きます。\n2. 「アクセスリクエスト」でこの端末の権限（表示、操作、モデル、必要なら管理者）を選びます。\n3. 「この端末を記憶する」（取り消すまで承認を維持）にチェックを入れて「承認」を押します。',
  'Waiting… request expires in {0}': '待機中… リクエストの期限まで {0}',
  'Connection lost, retrying: {0}': '接続が切れました。再試行中: {0}',
  'Request ID: {0}': 'リクエスト ID: {0}',

  // ---- QR scanner ----
  'This is not a PocketHarness pairing QR code': 'これは PocketHarness のペアリング QR コードではありません',
  'Scan pairing QR': 'ペアリング QR をスキャン',
  'Torch': 'ライト',
  'Switch camera': 'カメラを切り替え',
  'Camera permission is needed to scan the QR code. Allow the camera in Android settings, or type the PC address manually.':
      'QR コードを読み取るにはカメラ権限が必要です。Android の設定でカメラを許可するか、PC のアドレスを手入力してください。',
  'The camera is not available on this device. Type the PC address manually.':
      'この端末ではカメラを利用できません。PC のアドレスを手入力してください。',
  'Enter address manually': 'アドレスを手入力',
  'Point the camera at the QR code on the PC pairing page (http://127.0.0.1:8787/pair)':
      'PC のペアリングページ (http://127.0.0.1:8787/pair) の QR コードにカメラを向けてください',

  // ---- home / projects / sessions ----
  'Remote control was stopped on the PC. Tap Connect to sign in again.':
      'PC でリモート操作が停止されました。「接続」をタップして再度サインインしてください。',
  'Remote control was stopped on the PC. Tap Reconnect to sign in again.':
      'PC でリモート操作が停止されました。「再接続」をタップして再度サインインしてください。',
  'The PC still does not let this device in. If access was revoked on the PC, tap “Change connection” and request it again with the password.':
      'PC はまだこの端末を許可していません。PC でアクセスが取り消された場合は「接続を変更」をタップし、パスワードでもう一度リクエストしてください。',
  'The PC still does not let this device in. Wait for the PC to release it (✕ Keep) and tap Reconnect again. If access was revoked, go back and request it again with the password.':
      'PC はまだこの端末を許可していません。PC で解放される（✕ Keep）のを待って、もう一度「再接続」をタップしてください。アクセスが取り消された場合は、戻ってパスワードでリクエストし直してください。',
  'Cannot reconnect: {0}': '再接続できません: {0}',
  'Could not create a new chat': '新しいチャットを作成できませんでした',
  'The new chat was created, but it is not in the list yet':
      '新しいチャットは作成されましたが、まだリストに表示されていません',
  'New chat': '新しいチャット',
  'New Chat': '新しいチャット',
  'Projects': 'プロジェクト',
  'No projects yet': 'プロジェクトはまだありません',
  'Chats': 'チャット',
  'No chats yet': 'チャットはまだありません',
  'Disconnected on the PC': 'PC で切断されました',
  'Cannot reach the bridge': 'ゲートウェイに接続できません',
  'Change connection': '接続を変更',
  'Update available: v{0}': 'アップデートがあります: v{0}',
  'Update available: v{0} (you have {1})': 'アップデートがあります: v{0}（現在 {1}）',
  'Hide sub-sessions': 'サブセッションを隠す',
  'Sub-sessions ({0})': 'サブセッション ({0})',
  'No Project': 'プロジェクトなし',
  'PC admin': 'PC 管理者',
  'Connection': '接続',

  // ---- session screen ----
  'Could not load older messages: {0}': '過去のメッセージを読み込めませんでした: {0}',
  'This device is not allowed to send tasks': 'この端末はタスクを送信できません',
  '{0} is open in Bionic on the PC — finish the choices there':
      '{0} は PC の Bionic で開いています — 選択はそちらで完了してください',
  '{0} is ready in the Bionic composer on the PC — finish and send it there':
      '{0} は PC の Bionic 入力欄に準備されています — そちらで仕上げて送信してください',
  'Renamed this chat to “{0}”': 'チャット名を「{0}」に変更しました',
  'Rename requested': '名前変更をリクエストしました',
  '{0}: command sent to Bionic': '{0}: Bionic にコマンドを送信しました',
  'Could not run the command': 'コマンドを実行できませんでした',
  'Add a {0} after {1} — e.g. {2} Project notes':
      '{1} の後に {0} を追加してください — 例: {2} プロジェクトメモ',
  'Pick a command from the list above': '上のリストからコマンドを選んでください',
  'Added to send queue': '送信キューに追加しました',
  'Could not send the message': 'メッセージを送信できませんでした',
  'This device is not allowed to manage the queue': 'この端末はキューを管理できません',
  'Sent, but a copy is still in the queue — remove it manually.':
      '送信しましたが、コピーがキューに残っています — 手動で削除してください。',
  'Could not update the queue': 'キューを更新できませんでした',
  'Send now?': '今すぐ送信しますか？',
  'This stops the current turn and sends this queued message right away. The rest of the queue stays queued.':
      '現在のターンを停止して、このキュー内のメッセージをすぐに送信します。残りのキューはそのまま残ります。',
  'Stop and send': '停止して送信',
  'Edit queued message': 'キューのメッセージを編集',
  'Message text': 'メッセージ本文',
  'This device is not allowed to send attachments': 'この端末は添付ファイルを送信できません',
  'Up to {0} attachments per message': '1 通につき最大 {0} 件の添付',
  'Speech recognition is not available on this device. Enable Google speech services or use the keyboard.':
      'この端末では音声認識を利用できません。Google の音声サービスを有効にするか、キーボードを使ってください。',
  'Speech recognition is not available on this device':
      'この端末では音声認識を利用できません',
  'Voice input error: {0}': '音声入力エラー: {0}',
  'Auto-compact: on at {0} tokens': 'Auto-compact: {0} トークンで有効',
  'Auto-compact: off': 'Auto-compact: オフ',
  'This device is not allowed to change shell command settings':
      'この端末はシェルコマンドの設定を変更できません',
  'Shell mode: {0}': 'シェルモード: {0}',
  'Could not change the shell mode': 'シェルモードを変更できませんでした',
  'Could not stop the session': 'セッションを停止できませんでした',
  'Could not submit the answer': '回答を送信できませんでした',
  'Your answer': 'あなたの回答',
  'Tell the agent what to do instead…': 'エージェントに代わりの指示を入力…',
  'This device is not allowed to change the model': 'この端末はモデルを変更できません',
  'Approval needed in another chat: {0}': '別のチャットで承認待ちです: {0}',
  'Approval needed in another chat': '別のチャットで承認待ちです',
  'Remote control offline — {0}': 'リモート操作オフライン — {0}',
  'Remote control is not available for this harness':
      'このハーネスではリモート操作を利用できません',
  'Send a follow-up message': '続けてメッセージを送信',
  'Ask the agent to do something': 'エージェントに指示を送る',
  'Disconnected — remote control was stopped on the PC.':
      '切断されました — PC でリモート操作が停止されました。',
  'View only — this device is not allowed to send tasks or answer approvals':
      '閲覧のみ — この端末はタスクの送信や承認の回答ができません',
  'Reconnecting…': '再接続中…',
  'Reconnected': '再接続しました',
  'This session has no messages yet': 'このセッションにはまだメッセージがありません',
  'Loading…': '読み込み中…',
  'Load older messages': '過去のメッセージを読み込む',
  '{0} new message': '新着メッセージ {0} 件',
  '{0} new messages': '新着メッセージ {0} 件',
  'Jump to latest': '最新へ移動',
  'The agent is waiting for your approval': 'エージェントが承認を待っています',
  '{0} queued': 'キュー {0} 件',
  '{0} entries': '{0} 件',
  'Live updates': 'リアルタイム更新',
  'Polling': 'ポーリング',
  'Session': 'セッション',

  // ---- native notifications ----
  'Disconnected from {0}': '{0} から切断されました',
  'Remote control was stopped on the PC. Tap to open PocketHarness and reconnect.':
      'PC でリモート操作が停止されました。タップして PocketHarness を開き、再接続します。',
  'Agent error': 'エージェントのエラー',
  'Agent stopped': 'エージェント停止',
  'Connected to {0}': '{0} に接続中',
  ' · approval needed': ' · 承認待ち',
  ' · agent is working': ' · エージェント作業中',
  'Approval not sent': '承認を送信できませんでした',
  'This approval needs a typed answer — open the chat.':
      'この承認には文字での回答が必要です — チャットを開いてください。',
  'Open PocketHarness to answer the approval.': 'PocketHarness を開いて承認に回答してください。',

  // ---- composer / queue ----
  'Approval request': '承認リクエスト',
  'Answer on the PC — this device is not allowed to answer.':
      'PC で回答してください — この端末は回答できません。',
  'Open the harness on the PC to answer this request.':
      'このリクエストに回答するには PC でハーネスを開いてください。',
  'Attach files': 'ファイルを添付',
  'Stop dictation': '音声入力を停止',
  'Dictate a message': '音声で入力',
  'Add to send queue': '送信キューに追加',
  'Uploading…': 'アップロード中…',
  'Model': 'モデル',
  'Queued · {0}': 'キュー · {0}',
  'Sent after the current turn': '現在のターンの後に送信',
  '(attachments only)': '（添付のみ）',
  '(empty)': '（空）',
  'Steering': 'ステアリング',
  'Scheduled': '予約',
  'Send now': '今すぐ送信',
  'Cancel steering': 'ステアリングを中止',
  'Steer after tools': 'ツール後にステアリング',
  'Edit from the PC (message has attachments)': 'PC で編集（添付ファイルあり）',
  'Remove from queue': 'キューから削除',

  // ---- transcript / tool blocks ----
  'Worked': '作業完了',
  'Worked for {0}': '{0} 作業',
  'Called {0} tool': 'ツール {0} 件を呼び出し',
  'Called {0} tools': 'ツール {0} 件を呼び出し',
  'read {0} file': '{0} ファイルを読み取り',
  'read {0} files': '{0} ファイルを読み取り',
  'edited {0} file': '{0} ファイルを編集',
  'edited {0} files': '{0} ファイルを編集',
  'Reasoned': '思考',
  'Interrupted': '中断',
  'failed': '失敗',
  'Image unavailable': '画像を表示できません',
  'Waiting for result…': '結果を待機中…',
  'Showing {0}k of {1}k characters': '{1}k 文字中 {0}k 文字を表示',
  '(no output)': '（出力なし）',
  'Waiting for an answer on the PC': 'PC での回答待ち',
  'Sub-session': 'サブセッション',

  // ---- attachments ----
  'Could not load the user storage': 'ユーザーストレージを読み込めませんでした',
  'Could not list the folder on the PC': 'PC のフォルダーを一覧できませんでした',
  'Upload to user storage': 'ユーザーストレージにアップロード',
  'Could not open the file picker': 'ファイル選択を開けませんでした',
  '{0}: the file is empty': '{0}: ファイルが空です',
  '{0}: larger than 25 MB': '{0}: 25 MB を超えています',
  '{0}: upload failed': '{0}: アップロードに失敗しました',
  'Could not delete the file from the user storage': 'ユーザーストレージからファイルを削除できませんでした',
  '{0} of {1}': '{0} / {1}',
  'User storage': 'ユーザーストレージ',
  'Host storage': 'ホストストレージ',
  'Upload from this phone': 'このスマホからアップロード',
  'Files stay on the PC for a week and can be attached to any task.':
      'ファイルは PC に 1 週間保存され、どのタスクにも添付できます。',
  'User storage is empty': 'ユーザーストレージは空です',
  'Upload a file from this phone — it will be attached to your next message and kept here.':
      'このスマホからファイルをアップロードすると、次のメッセージに添付され、ここに保存されます。',
  'Delete from storage': 'ストレージから削除',
  'Up one folder': '1 つ上のフォルダー',
  'Home': 'ホーム',
  'Folder': 'フォルダー',
  'This folder is empty': 'このフォルダーは空です',
  'Pick another folder on the left or go up.': '左で別のフォルダーを選ぶか、上へ移動してください。',
  'Showing the first 500 entries — open a subfolder to see the rest.':
      '先頭 500 件を表示しています — 残りはサブフォルダーを開いてください。',
  'Attachments are off for this device': 'この端末では添付がオフです',
  'File access is a separate permission on the PC:\n• User files — upload from this phone and attach those files\n• Host files — browse folders on the PC and attach files from there\n\nOn the PC open http://127.0.0.1:8787/admin, find this device and tick the permissions you need. They apply immediately.':
      'ファイルアクセスは PC の個別の権限です:\n• ユーザーファイル — このスマホからアップロードしてそのファイルを添付\n• ホストファイル — PC のフォルダーを閲覧してそこからファイルを添付\n\nPC で http://127.0.0.1:8787/admin を開き、この端末を見つけて必要な権限にチェックを入れてください。すぐに反映されます。',

  // ---- auto-compact ----
  'Enter {0}–{1} tokens': '{0}〜{1} トークンを入力してください',
  'Auto-compact': 'Auto-compact',
  'Send /compact automatically when the context grows too large':
      'コンテキストが大きくなりすぎたら自動で /compact を送信',
  'Auto-compact for this session': 'このセッションで Auto-compact',
  'Runs /compact for this chat only, when the agent is idle.':
      'エージェントが待機中のときだけ、このチャットで /compact を実行します。',
  'Context limit (tokens)': 'コンテキスト上限（トークン）',
  'When the context reaches this many tokens, PocketHarness sends /compact to this chat.':
      'コンテキストがこのトークン数に達したら、PocketHarness がこのチャットに /compact を送信します。',
  'When the context reaches this many tokens, PocketHarness sends /compact to this chat. Now: {0} tokens.':
      'コンテキストがこのトークン数に達したら、PocketHarness がこのチャットに /compact を送信します。現在: {0} トークン。',

  // ---- limits / billing ----
  '{0}% remaining': '残り {0}%',
  'Could not load the usage limits': '使用量の上限を読み込めませんでした',
  'The usage limits come from the PC gateway (view permission).':
      '使用量の上限は PC のゲートウェイから取得します（閲覧権限）。',
  'No usage limits for this harness': 'このハーネスには使用量の上限がありません',
  'This harness does not report a plan or weekly limits.':
      'このハーネスはプランや週間上限を報告しません。',
  'No billing data yet': '料金データはまだありません',
  'The harness has not cached the account usage. Open Billing once in the harness on the PC, then refresh.':
      'ハーネスがアカウントの使用量をまだキャッシュしていません。PC のハーネスで「料金」を一度開いてから更新してください。',
  'Billing': '料金',
  'Your plan': 'プラン',
  'Usage limit': '使用量の上限',
  'Updated {0}': '更新 {0}',
  'Billing account': '請求アカウント',
  'Cloud inference requests are billed to your account.':
      'クラウド推論のリクエストはお客様のアカウントに請求されます。',
  '5-hour usage limit': '5 時間の使用上限',
  'Weekly usage limit': '週間の使用上限',
  'Resets {0}': 'リセット {0}',
  'Organization': '組織',
  'Personal': '個人',

  // ---- model sheet / shell modes / slash panel ----
  'Could not load the model list': 'モデル一覧を読み込めませんでした',
  'Could not load the model list: {0}': 'モデル一覧を読み込めませんでした: {0}',
  'Could not switch the model': 'モデルを切り替えられませんでした',
  'Could not change reasoning': '推論レベルを変更できませんでした',
  'Refresh models': 'モデル一覧を更新',
  'Filter models': 'モデルを絞り込み',
  'REASONING': '推論',
  'No model list available': 'モデル一覧を利用できません',
  'No models match': '一致するモデルがありません',
  'Max': '最大',
  'High': '高',
  'Medium': '中',
  'Low': '低',
  'Minimal': '最小',
  'Off': 'オフ',
  "Don't allow shell commands": 'シェルコマンドを許可しない',
  'Ask every time': '毎回確認する',
  'Get asked to review each command': 'コマンドごとに確認を求める',
  'Auto Review': '自動レビュー',
  'Agent reviews commands for you': 'エージェントがコマンドを確認します',
  'Allow all': 'すべて許可',
  'Allow the agent to run any command': 'エージェントにすべてのコマンド実行を許可',
  'Command approval settings': 'コマンド承認の設定',
  'How the agent may run shell commands in this chat':
      'このチャットでエージェントがシェルコマンドを実行する方法',
  'Loading commands…': 'コマンドを読み込み中…',
  'Opens in the harness on the PC': 'PC のハーネスで開きます',
  'Type a {0} and tap Send — e.g. {1} Project notes':
      '{0} を入力して送信をタップ — 例: {1} プロジェクトメモ',
  'Tap Send to rename this chat to “{0}”':
      '送信をタップしてこのチャットの名前を「{0}」に変更',
  'Opens {0} in the harness on the PC — tap Send to open it there':
      'PC のハーネスで {0} を開きます — 送信をタップして開く',
  'Tap Send to run this command in the harness (it is not sent to the model)':
      '送信をタップしてハーネスでこのコマンドを実行（モデルには送られません）',

  // ---- menu drawer / connection details ----
  'Disconnect from {0}?\n\nThis device is remembered on the PC, so you can reconnect without a password. “Revoke access” also removes this device on the PC: next time you will need the remote-control password and approval.':
      '{0} から切断しますか？\n\nこの端末は PC に記憶されているため、パスワードなしで再接続できます。「アクセスを取り消す」を選ぶと PC からもこの端末を削除します。次回はリモート操作のパスワードと承認が必要になります。',
  'Revoke access': 'アクセスを取り消す',
  'Could not revoke access on the PC: {0}': 'PC でアクセスを取り消せませんでした: {0}',
  'Paired device': 'ペアリング済み端末',
  'View': '表示',
  'Control': '操作',
  'Admin': '管理者',
  'User files': 'ユーザーファイル',
  'Host files': 'ホストファイル',
  'No permissions': '権限なし',
  'Bridge': 'ゲートウェイ',
  'PC': 'PC',
  'Device': '端末',
  'Access': 'アクセス',
  'Connection & access': '接続とアクセス',
  'Change host / add host': 'ホストを変更 / 追加',
  'Auto-reconnect after Stop: on': '停止後の自動再接続: オン',
  'Auto-reconnect after Stop: off': '停止後の自動再接続: オフ',
  'QUICK CONNECT': 'クイック接続',
  'Saved hosts appear here for one-tap switching. Open the connect screen to add one.':
      '保存したホストがここに表示され、ワンタップで切り替えられます。追加するには接続画面を開いてください。',
  'Usage limits': '使用量の上限',
  'Plan and weekly limits': 'プランと週間上限',
  'PocketHarness {0} is available': 'PocketHarness {0} が利用可能です',
  'PocketHarness {0} is available · you have {1}': 'PocketHarness {0} が利用可能です · 現在 {1}',

  // ---- settings ----
  'Notifications': '通知',
  'Background connection': 'バックグラウンド接続',
  'Auto-reconnect after Stop on the PC': 'PC での停止後に自動再接続',
  'Off: after the PC stops remote control and keeps this device remembered (✕), PocketHarness stays disconnected until you tap Reconnect. On: it signs back in by itself when the PC lets it.':
      'オフ: PC がリモート操作を停止してこの端末を記憶したまま（✕）にすると、「再接続」をタップするまで切断されたままになります。オン: PC が許可すると自動で再接続します。',
  'Agent notifications': 'エージェントの通知',
  'Local alerts on this phone: the agent is working, needs approval, finished or failed.':
      'このスマホでのローカル通知: エージェントの作業中、承認待ち、完了、エラー。',
  'Agent is working': 'エージェントが作業中',
  'Shown while a turn runs in the background, with a Stop button.':
      'バックグラウンドでターンが実行されている間に表示され、停止ボタンがあります。',
  'Approval needed': '承認待ち',
  'The approval choices (Approve / Deny) become notification buttons.':
      '承認の選択肢（承認 / 拒否）が通知のボタンになります。',
  'Agent finished': 'エージェント完了',
  'Finished, stopped or hit an error. Tap the alert to open the chat.':
      '完了、停止、またはエラー。通知をタップしてチャットを開けます。',
  'Only when the app is in the background': 'アプリがバックグラウンドのときのみ',
  'Off: alerts also arrive while you are looking at PocketHarness.':
      'オフ: PocketHarness を見ている間にも通知が届きます。',
  'Keep the connection alive in the background': 'バックグラウンドで接続を維持',
  'Android shows an ongoing "Connected to <PC>" notification (low importance) and keeps live updates and alerts coming while the app is not on screen. Off: the connection may pause when you leave the app.':
      'Android は常駐通知「<PC> に接続中」（重要度低）を表示し、アプリが画面にない間もリアルタイム更新と通知を届けます。オフ: アプリを離れると接続が一時停止することがあります。',
  'System notifications are allowed': 'システム通知が許可されています',
  'Android blocks notifications for PocketHarness, so alerts cannot appear yet.':
      'Android が PocketHarness の通知をブロックしているため、まだ通知を表示できません。',
  'Notifications work — alerts from your agent will appear here.':
      '通知は動作しています — エージェントからの通知がここに表示されます。',

  // ---- update dialog / updater ----
  'Checking for updates…': 'アップデートを確認中…',
  'You have the latest version ({0})': '最新バージョンです ({0})',
  'PocketHarness {0} is available. You have {1}.': 'PocketHarness {0} が利用可能です。現在 {1} です。',
  'Download size: {0}': 'ダウンロードサイズ: {0}',
  'This release has no APK attached. Open GitHub Releases to download it manually.':
      'このリリースには APK が添付されていません。GitHub Releases を開いて手動でダウンロードしてください。',
  "What's new": '新着情報',
  'Allow app installs': 'アプリのインストールを許可',
  'Android needs your permission to install updates for PocketHarness. Open the settings, enable "Allow from this source", come back and tap Update again — the APK is already downloaded.':
      'PocketHarness のアップデートをインストールするには Android の許可が必要です。設定を開いて「この提供元のアプリを許可」を有効にし、戻ってもう一度「更新」をタップしてください — APK はすでにダウンロード済みです。',
  'Open settings': '設定を開く',
  'Download failed. Check the connection and try again.':
      'ダウンロードに失敗しました。接続を確認してもう一度お試しください。',
  '{0} downloaded': '{0} ダウンロード済み',
  'Downloading {0}': '{0} をダウンロード中',
  'Update check failed. Check the internet connection.':
      'アップデートの確認に失敗しました。インターネット接続を確認してください。',
  'Update server did not respond. Check the internet connection.':
      'アップデートサーバーが応答しませんでした。インターネット接続を確認してください。',
  'No internet connection to check for updates.':
      'アップデートの確認にはインターネット接続が必要です。',
  'Update check failed: {0}': 'アップデートの確認に失敗しました: {0}',
  'GitHub rate limit reached. Try again in a few minutes.':
      'GitHub のレート制限に達しました。数分後にもう一度お試しください。',
  'Update check failed (HTTP {0}).': 'アップデートの確認に失敗しました (HTTP {0})。',
  'Unexpected response from the update server.': 'アップデートサーバーから予期しない応答がありました。',
  'This release has no APK attached.': 'このリリースには APK が添付されていません。',
  'The release APK link is not valid.': 'リリースの APK リンクが無効です。',
  'Download server did not respond.': 'ダウンロードサーバーが応答しませんでした。',
  'No internet connection to download the update.':
      'アップデートのダウンロードにはインターネット接続が必要です。',
  'Download failed: {0}': 'ダウンロードに失敗しました: {0}',
  'Download failed (HTTP {0}).': 'ダウンロードに失敗しました (HTTP {0})。',
  'Download cancelled.': 'ダウンロードをキャンセルしました。',
  'Download interrupted. Check the connection and try again.':
      'ダウンロードが中断されました。接続を確認してもう一度お試しください。',
  'The downloaded file is incomplete. Try again.':
      'ダウンロードしたファイルが不完全です。もう一度お試しください。',
  'Could not save the update file.': 'アップデートファイルを保存できませんでした。',

  // ---- voice problems ----
  'Microphone is still not allowed. Enable it in the app settings.':
      'マイクがまだ許可されていません。アプリの設定で有効にしてください。',
  'Microphone permission is off': 'マイクの権限がオフです',
  'PocketHarness is not allowed to use the microphone right now. Allow Microphone for PocketHarness and tap the mic button again.':
      'PocketHarness は現在マイクを使用できません。PocketHarness にマイクを許可して、もう一度マイクボタンをタップしてください。',
  'Allow microphone': 'マイクを許可',
  'App settings': 'アプリの設定',
  'Microphone is blocked by the system': 'マイクがシステムによってブロックされています',
  'The permission is granted, but the system privacy switch (AppOps) still blocks the microphone for PocketHarness. Open the app settings and allow Microphone there; on Xiaomi/MIUI also check Privacy protection → Microphone access.':
      '権限は付与されていますが、システムのプライバシースイッチ（AppOps）が PocketHarness のマイクをブロックしています。アプリの設定を開いてマイクを許可してください。Xiaomi/MIUI では「プライバシー保護」→「マイクへのアクセス」も確認してください。',
  'Voice input settings': '音声入力の設定',
  'Speech recognition is set up wrongly': '音声認識の設定が誤っています',
  "PocketHarness is selected as the phone's speech recognition service, but it is not one. Choose another recognizer — for example Google speech services — in Voice input settings.":
      'PocketHarness がスマホの音声認識サービスとして選択されていますが、音声認識サービスではありません。音声入力の設定で別の認識エンジン（Google 音声サービスなど）を選択してください。',
  'Speech service has no microphone permission': '音声認識サービスにマイクの権限がありません',
  'PocketHarness has the microphone, but the phone\'s recognition service “{0}” is denied its own Microphone permission, so it refuses every request. Allow Microphone for it, or switch to another recognizer (for example Google speech services) in Voice input settings.':
      'PocketHarness にはマイク権限がありますが、スマホの認識サービス「{0}」に自身のマイク権限がないため、すべてのリクエストを拒否しています。それにマイクを許可するか、音声入力の設定で別の認識エンジン（Google 音声サービスなど）に切り替えてください。',
  'PocketHarness has the microphone, but the phone\'s recognition service “{0}” ({1}) is denied its own Microphone permission, so it refuses every request. Allow Microphone for it, or switch to another recognizer (for example Google speech services) in Voice input settings.':
      'PocketHarness にはマイク権限がありますが、スマホの認識サービス「{0}」({1}) に自身のマイク権限がないため、すべてのリクエストを拒否しています。それにマイクを許可するか、音声入力の設定で別の認識エンジン（Google 音声サービスなど）に切り替えてください。',
  'Allow microphone for {0}': '{0} にマイクを許可',
  'No speech recognition service': '音声認識サービスがありません',
  'The phone has no speech recognition service selected. Install or enable Google speech services, then pick it in Voice input settings.':
      'スマホに音声認識サービスが選択されていません。Google 音声サービスをインストールまたは有効にして、音声入力の設定で選択してください。',
  'Voice input was refused': '音声入力が拒否されました',
  'The recognition service “{0}” refused the microphone (error_permission). Grant Microphone access to it, or switch to another recognizer — for example Google speech services — in Voice input settings.':
      '認識サービス「{0}」がマイクを拒否しました（error_permission）。それにマイクへのアクセスを許可するか、音声入力の設定で別の認識エンジン（Google 音声サービスなど）に切り替えてください。',
  '{0} settings': '{0} の設定',

  // ---- control errors ----
  'Something went wrong': '問題が発生しました',
  'This chat is not in the harness sidebar. Sub-sessions and hidden chats can only be controlled from the PC.':
      'このチャットはハーネスのサイドバーにありません。サブセッションと非表示のチャットは PC からのみ操作できます。',
  'The harness did not switch to this chat. Try again.': 'ハーネスがこのチャットに切り替わりませんでした。もう一度お試しください。',
  'The harness switched chats while sending. Try again.': '送信中にハーネスがチャットを切り替えました。もう一度お試しください。',
  'Could not type into the harness composer. Try again.': 'ハーネスの入力欄に入力できませんでした。もう一度お試しください。',
  'The Send button is not available right now.': '送信ボタンが今は利用できません。',
  'Could not open the model picker in the harness.': 'ハーネスでモデル選択を開けませんでした。',
  'Could not open the reasoning menu in the harness.': 'ハーネスで推論メニューを開けませんでした。',
  'This model is not available in the harness.': 'このモデルはハーネスで利用できません。',
  'This reasoning level is not available for the selected model.': 'この推論レベルは選択したモデルで利用できません。',
  'This approval is no longer pending.': 'この承認はすでに保留中ではありません。',
  'The approval choice was not found in the harness.': 'ハーネスで承認の選択肢が見つかりませんでした。',
  'The session is not running.': 'セッションは実行されていません。',
  'Could not find the New Chat button in the harness.': 'ハーネスで新しいチャットのボタンが見つかりませんでした。',
  'The harness did not open a new chat. Try again.': 'ハーネスが新しいチャットを開きませんでした。もう一度お試しください。',
  'Remote control is not available.': 'リモート操作を利用できません。',
  'The harness composer is not ready. Try again.': 'ハーネスの入力欄の準備ができていません。もう一度お試しください。',
  'Session id is missing.': 'セッション ID がありません。',
  'This harness does not support this action.': 'このハーネスはこの操作に対応していません。',
  'The harness on the PC is not reachable.': 'PC のハーネスに接続できません。',
  'The session is still working. Wait for it to finish or stop it first.': 'セッションはまだ作業中です。完了を待つか、先に停止してください。',
  'The session started working again. Try Send now once more.': 'セッションが再び作業を始めました。「今すぐ送信」をもう一度押してください。',
  'This queued message is no longer in the queue.': 'このメッセージはもうキューにありません。',
  'Queued message id is missing.': 'キューのメッセージ ID がありません。',
  'The message text is empty.': 'メッセージ本文が空です。',
  'Messages with attachments can only be removed from the queue; edit or send them from the PC.':
      '添付ファイルのあるメッセージはキューから削除することしかできません。編集や送信は PC から行ってください。',
  'Could not find that queued message in the harness. Refresh and try again.':
      'ハーネスのキューでそのメッセージが見つかりませんでした。更新してもう一度お試しください。',
  'The harness did not remove the queued message in time. Try again.':
      'ハーネスが時間内にメッセージをキューから削除しませんでした。もう一度お試しください。',
  'Unknown shell-command policy.': '不明なシェルコマンドポリシーです。',
  'The current turn did not stop in time. Try again.': '現在のターンが時間内に停止しませんでした。もう一度お試しください。',
  'This command is not supported by the harness.': 'このコマンドはハーネスが対応していません。',
  'The harness menu does not have this command right now.': 'ハーネスのメニューに今はこのコマンドがありません。',
  'Could not open the command menu in the harness. Try again.':
      'ハーネスでコマンドメニューを開けませんでした。もう一度お試しください。',
  'The harness did not run the command. Try again.': 'ハーネスがコマンドを実行しませんでした。もう一度お試しください。',
  'This command does not take any text after it.': 'このコマンドは後ろにテキストを付けられません。',
  'Could not fill the rename dialog in the harness. Try again.':
      'ハーネスの名前変更ダイアログを埋められませんでした。もう一度お試しください。',
  'An attached file is no longer available. Attach it again.': '添付ファイルが利用できなくなりました。もう一度添付してください。',
  'Too many attachments for one message (max 8).': '1 通の添付が多すぎます（最大 8 件）。',
  'Attachments are too large (max 30 MB per message).': '添付ファイルが大きすぎます（1 通あたり最大 30 MB）。',
  'The file is too large (max 25 MB).': 'ファイルが大きすぎます（最大 25 MB）。',
  'The file is no longer on the PC. Pick it again from host storage.':
      'ファイルはもう PC にありません。ホストストレージからもう一度選んでください。',
  'That path on the PC is a folder, not a file.': 'PC のそのパスはファイルではなくフォルダーです。',
  'The file on the PC is larger than 25 MB.': 'PC のファイルは 25 MB を超えています。',
  'The PC could not read that file.': 'PC がそのファイルを読み取れませんでした。',
  'The PC denied access to that folder.': 'PC がそのフォルダーへのアクセスを拒否しました。',
  'That path is outside the folders shared from the PC.': 'そのパスは PC から共有されたフォルダーの外にあります。',
  'No host folders are shared on the PC.': 'PC で共有されているホストフォルダーがありません。',
  'Pick a file on the PC first.': '先に PC でファイルを選んでください。',
  'Pick a model first.': '先にモデルを選んでください。',
  'The CLI harness command failed. Check the gateway log on the PC.':
      'CLI ハーネスのコマンドが失敗しました。PC のゲートウェイのログを確認してください。',
  'The CLI harness command timed out.': 'CLI ハーネスのコマンドがタイムアウトしました。',
  'No CLI command is configured on the PC gateway (--cli-command).':
      'PC のゲートウェイに CLI コマンドが設定されていません（--cli-command）。',
  'The OpenAI-compatible server rejected the request (check the API key on the PC).':
      'OpenAI 互換サーバーがリクエストを拒否しました（PC の API キーを確認してください）。',
  'Remote control is offline. The harness must be running with its control interface enabled (for Bionic: --remote-debugging-port=9222, see scripts/start-bionic-debug.cmd).':
      'リモート操作はオフラインです。ハーネスは操作インターフェースを有効にして実行する必要があります（Bionic の場合: --remote-debugging-port=9222、scripts/start-bionic-debug.cmd を参照）。',
};
