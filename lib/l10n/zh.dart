// Simplified Chinese (zh) UI strings.
// Keys are the English source texts; {0}, {1} are placeholders filled at runtime.
const Map<String, String> l10nZh = {
  // ---- shared / common ----
  'Cancel': '取消',
  'Close': '关闭',
  'Save': '保存',
  'Retry': '重试',
  'Refresh': '刷新',
  'Back': '返回',
  'Menu': '菜单',
  'Connect': '连接',
  'Reconnect': '重新连接',
  'Update': '更新',
  'Dismiss': '关闭',
  'Submit': '提交',
  'Send': '发送',
  'Stop': '停止',
  'Remove': '移除',
  'Settings': '设置',
  'Language': '语言',
  'System': '系统',
  'Test': '测试',
  'Allow': '允许',
  'Later': '稍后',
  'Disconnect': '断开连接',
  'Copied': '已复制',
  'Update available': '有可用更新',
  'Check for updates': '检查更新',
  'now': '刚刚',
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
  'Server did not respond': '服务器没有响应',
  'Cannot reach bridge ({0})': '无法连接网关（{0}）',
  'TLS handshake failed': 'TLS 握手失败',
  'HTTP error: {0}': 'HTTP 错误：{0}',
  'Access denied: remote control was stopped on the PC or the token is invalid':
      '访问被拒绝：PC 上的远程控制已停止，或令牌无效',
  'Not enough permissions for this action': '权限不足以执行此操作',
  'Bridge error {0}': '网关错误 {0}',
  'Unexpected response from bridge': '网关返回了意外的响应',
  'Could not reach the PC ({0})': '无法连接到 PC（{0}）',
  'No remote-control password is set on the PC yet. On the PC open http://127.0.0.1:8787/admin (or run: node bridge/bridge.mjs --set-password).':
      'PC 上尚未设置远程控制密码。请在 PC 上打开 http://127.0.0.1:8787/admin（或运行：node bridge/bridge.mjs --set-password）。',
  'Wrong password': '密码错误',
  'The pairing code is wrong or expired. Show a fresh QR code on the PC.':
      '配对码错误或已过期。请在 PC 上显示新的二维码。',
  'Too many wrong attempts. Try again in a few minutes.':
      '错误尝试次数过多。请几分钟后重试。',
  'Could not request access ({0})': '无法请求访问（{0}）',
  'Could not revoke access on the PC': '无法在 PC 上撤销访问',
  'Upload timed out': '上传超时',
  'The file is too large (max 25 MB)': '文件太大（最大 25 MB）',
  'This harness does not support attachments': '此 harness 不支持附件',
  'This device is not allowed to upload files (the "User files" permission is off)':
      '此设备不允许上传文件（“用户文件”权限已关闭）',
  'Upload failed ({0})': '上传失败（{0}）',

  // ---- connect screen ----
  'PC address': 'PC 地址',
  'IP or host:port — no http:// needed.': 'IP 或 主机:端口 — 无需 http://。',
  'Remote-control password': '远程控制密码',
  'set on the PC': '在 PC 上设置',
  'Show password': '显示密码',
  'Hide password': '隐藏密码',
  'Device name': '设备名称',
  'Shown on the PC in the approval request': '会在 PC 的审批请求中显示',
  'Request access': '请求访问',
  'How access works': '访问方式说明',
  '1. Enter the PC address and tap Connect — or tap Scan QR code and scan the pairing QR shown on the PC (http://127.0.0.1:8787/pair). The QR carries a one-time code that works instead of the password.\n2. If the PC remembers this device, you are in — no password needed.\n3. Otherwise enter the remote-control password (set on the PC: node bridge/bridge.mjs --set-password).\n4. On the PC open http://127.0.0.1:8787/admin, choose permissions and press Approve. With “Remember this device” ticked the phone connects without a password next time.\n5. Find hosts on Wi-Fi discovers PocketHarness PCs in your local network. For access outside home Wi-Fi install Tailscale on the PC and phone (free).':
      '1. 输入 PC 地址并点击“连接”——或点击“扫描二维码”，扫描 PC 上显示的配对二维码（http://127.0.0.1:8787/pair）。二维码中包含一次性代码，可代替密码。\n2. 如果 PC 记住了此设备，即可直接进入——无需密码。\n3. 否则请输入远程控制密码（在 PC 上设置：node bridge/bridge.mjs --set-password）。\n4. 在 PC 上打开 http://127.0.0.1:8787/admin，选择权限并点击“批准”。勾选“记住此设备”后，下次手机无需密码即可连接。\n5. “在 Wi-Fi 中查找主机”可发现本地网络中的 PocketHarness PC。如需在家用 Wi-Fi 之外访问，请在 PC 和手机上安装 Tailscale（免费）。',
  'Scan QR code': '扫描二维码',
  'Searching…': '搜索中…',
  'Find hosts on Wi-Fi': '在 Wi-Fi 中查找主机',
  'Forget the QR code': '忘记二维码',
  'Found on this network ({0})': '在此网络中发现（{0}）',
  'Save to Quick connect': '保存到快速连接',
  'Quick connect': '快速连接',
  'Add host': '添加主机',
  'No saved hosts yet. Type an address above and tap “Add host”.':
      '还没有保存的主机。请在上方输入地址并点击“添加主机”。',
  'Remove from quick connect': '从快速连接中移除',
  'Saved hosts will appear here. Add the PC address you connect to most often for one-tap access.':
      '已保存的主机会显示在这里。添加你最常连接的 PC 地址，即可一键访问。',
  'Enter the IP address or host name': '请输入 IP 地址或主机名',
  'Port must be a number from 1 to 65535': '端口必须是 1 到 65535 的数字',
  'IP address or host': 'IP 地址或主机',
  'Name (optional)': '名称（可选）',
  'Home PC': '家里的 PC',
  'Port': '端口',
  'Enter the PC address (IP and port), e.g. 100.64.0.10:8787':
      '请输入 PC 地址（IP 和端口），例如 100.64.0.10:8787',
  'Enter a valid address, e.g. 100.64.0.10:8787':
      '请输入有效的地址，例如 100.64.0.10:8787',
  'Enter the remote-control password': '请输入远程控制密码',
  'No PocketHarness PCs found on this Wi-Fi. Check that the phone and the PC are on the same network and the gateway is running.':
      '此 Wi-Fi 中未找到 PocketHarness PC。请检查手机和 PC 是否在同一网络，以及网关是否正在运行。',
  'Saved “{0}” to Quick connect': '已将“{0}”保存到快速连接',
  '{0} saved hosts': '{0} 个已保存的主机',
  '{0} saved host': '{0} 个已保存的主机',
  'Your AI agent harness in your pocket': '把 AI 智能体 harness 装进口袋',
  'The PC does not remember this device yet. Enter the remote-control password set on the PC to send an access request.':
      'PC 尚未记住此设备。请输入在 PC 上设置的远程控制密码以发送访问请求。',
  'Pairing code {0} from the QR will be used instead of the password':
      '将使用二维码中的配对码 {0} 代替密码',
  'Address from the QR code': '来自二维码的地址',
  'Address from the QR code ({0})': '来自二维码的地址（{0}）',

  // ---- access pending ----
  'Access denied on the PC.': 'PC 上已拒绝访问。',
  'The request expired after 5 minutes. Try again.': '请求在 5 分钟后已过期。请重试。',
  'The request is no longer valid (the bridge may have restarted). Try again.':
      '请求已失效（网关可能已重启）。请重试。',
  'Waiting for approval on the PC': '正在等待 PC 批准',
  'Device: {0} · bridge: {1}': '设备：{0} · 网关：{1}',
  'Approve this request on the PC': '请在 PC 上批准此请求',
  '1. Open http://127.0.0.1:8787/admin in a browser on the PC running the PocketHarness gateway.\n2. In “Access requests” choose permissions for this device: View, Control, Model (and Admin if needed).\n3. Tick “Remember this device” (stays approved until revoked) and press Approve.':
      '1. 在运行 PocketHarness 网关的 PC 上，用浏览器打开 http://127.0.0.1:8787/admin。\n2. 在“访问请求”中为此设备选择权限：查看、控制、模型（如需则为管理员）。\n3. 勾选“记住此设备”（在撤销前保持已批准），然后点击“批准”。',
  'Waiting… request expires in {0}': '等待中… 请求将在 {0} 后过期',
  'Connection lost, retrying: {0}': '连接丢失，正在重试：{0}',
  'Request ID: {0}': '请求 ID：{0}',

  // ---- QR scanner ----
  'This is not a PocketHarness pairing QR code': '这不是 PocketHarness 配对二维码',
  'Scan pairing QR': '扫描配对二维码',
  'Torch': '手电筒',
  'Switch camera': '切换摄像头',
  'Camera permission is needed to scan the QR code. Allow the camera in Android settings, or type the PC address manually.':
      '扫描二维码需要相机权限。请在 Android 设置中允许相机，或手动输入 PC 地址。',
  'The camera is not available on this device. Type the PC address manually.':
      '此设备上没有可用的相机。请手动输入 PC 地址。',
  'Enter address manually': '手动输入地址',
  'Point the camera at the QR code on the PC pairing page (http://127.0.0.1:8787/pair)':
      '将摄像头对准 PC 配对页面上的二维码（http://127.0.0.1:8787/pair）',

  // ---- home / projects / sessions ----
  'Remote control was stopped on the PC. Tap Connect to sign in again.':
      'PC 上的远程控制已停止。点击“连接”重新登录。',
  'Remote control was stopped on the PC. Tap Reconnect to sign in again.':
      'PC 上的远程控制已停止。点击“重新连接”重新登录。',
  'The PC still does not let this device in. If access was revoked on the PC, tap “Change connection” and request it again with the password.':
      'PC 仍不允许此设备进入。如果访问权限已在 PC 上撤销，请点击“更改连接”，用密码重新请求。',
  'The PC still does not let this device in. Wait for the PC to release it (✕ Keep) and tap Reconnect again. If access was revoked, go back and request it again with the password.':
      'PC 仍不允许此设备进入。请等待 PC 释放（✕ Keep）后再次点击“重新连接”。如果访问权限已被撤销，请返回并用密码重新请求。',
  'Cannot reconnect: {0}': '无法重新连接：{0}',
  'Could not create a new chat': '无法创建新聊天',
  'The new chat was created, but it is not in the list yet':
      '新聊天已创建，但尚未出现在列表中',
  'New chat': '新聊天',
  'New Chat': '新聊天',
  'Projects': '项目',
  'No projects yet': '还没有项目',
  'Chats': '聊天',
  'No chats yet': '还没有聊天',
  'Disconnected on the PC': '已在 PC 上断开',
  'Cannot reach the bridge': '无法连接网关',
  'Change connection': '更改连接',
  'Update available: v{0}': '有可用更新：v{0}',
  'Update available: v{0} (you have {1})': '有可用更新：v{0}（当前为 {1}）',
  'Hide sub-sessions': '隐藏子会话',
  'Sub-sessions ({0})': '子会话（{0}）',
  'No Project': '无项目',
  'PC admin': 'PC 管理员',
  'Connection': '连接',

  // ---- session screen ----
  'Could not load older messages: {0}': '无法加载更早的消息：{0}',
  'This device is not allowed to send tasks': '此设备不允许发送任务',
  '{0} is open in Bionic on the PC — finish the choices there':
      '{0} 已在 PC 的 Bionic 中打开——请在那里完成选择',
  '{0} is ready in the Bionic composer on the PC — finish and send it there':
      '{0} 已在 PC 的 Bionic 输入框中准备好——请在那里完成并发送',
  'Renamed this chat to “{0}”': '已将聊天重命名为“{0}”',
  'Rename requested': '已请求重命名',
  '{0}: command sent to Bionic': '{0}：命令已发送到 Bionic',
  'Could not run the command': '无法执行该命令',
  'Add a {0} after {1} — e.g. {2} Project notes':
      '在 {1} 后添加 {0}——例如 {2} 项目笔记',
  'Pick a command from the list above': '请从上方列表中选择一个命令',
  'Added to send queue': '已添加到发送队列',
  'Could not send the message': '无法发送消息',
  'This device is not allowed to manage the queue': '此设备不允许管理队列',
  'Sent, but a copy is still in the queue — remove it manually.':
      '已发送，但队列中仍有一份副本——请手动移除。',
  'Could not update the queue': '无法更新队列',
  'Send now?': '立即发送？',
  'This stops the current turn and sends this queued message right away. The rest of the queue stays queued.':
      '这会停止当前回合并立即发送这条排队消息。队列中的其余消息保持不变。',
  'Stop and send': '停止并发送',
  'Edit queued message': '编辑排队消息',
  'Message text': '消息文本',
  'This device is not allowed to send attachments': '此设备不允许发送附件',
  'Up to {0} attachments per message': '每条消息最多 {0} 个附件',
  'Speech recognition is not available on this device. Enable Google speech services or use the keyboard.':
      '此设备不支持语音识别。请启用 Google 语音服务或使用键盘。',
  'Speech recognition is not available on this device':
      '此设备不支持语音识别',
  'Voice input error: {0}': '语音输入错误：{0}',
  'Auto-compact: on at {0} tokens': 'Auto-compact：达到 {0} tokens 时开启',
  'Auto-compact: off': 'Auto-compact：关闭',
  'This device is not allowed to change shell command settings':
      '此设备不允许更改 shell 命令设置',
  'Shell mode: {0}': 'Shell 模式：{0}',
  'Could not change the shell mode': '无法更改 shell 模式',
  'Could not stop the session': '无法停止会话',
  'Could not submit the answer': '无法提交回答',
  'Your answer': '你的回答',
  'Tell the agent what to do instead…': '告诉智能体改为做什么…',
  'This device is not allowed to change the model': '此设备不允许更改模型',
  'Approval needed in another chat: {0}': '另一个聊天需要批准：{0}',
  'Approval needed in another chat': '另一个聊天需要批准',
  'Remote control offline — {0}': '远程控制离线——{0}',
  'Remote control is not available for this harness':
      '此 harness 不支持远程控制',
  'Send a follow-up message': '发送后续消息',
  'Ask the agent to do something': '让智能体做点什么',
  'Disconnected — remote control was stopped on the PC.':
      '已断开——PC 上的远程控制已停止。',
  'View only — this device is not allowed to send tasks or answer approvals':
      '仅查看——此设备不允许发送任务或回答审批',
  'Reconnecting…': '正在重新连接…',
  'Reconnected': '已重新连接',
  'This session has no messages yet': '此会话还没有消息',
  'Loading…': '加载中…',
  'Load older messages': '加载更早的消息',
  '{0} new message': '{0} 条新消息',
  '{0} new messages': '{0} 条新消息',
  'Jump to latest': '跳到最新',
  'The agent is waiting for your approval': '智能体正在等待你的批准',
  '{0} queued': '{0} 条排队',
  '{0} entries': '{0} 条记录',
  'Live updates': '实时更新',
  'Polling': '轮询',
  'Session': '会话',

  // ---- native notifications ----
  'Disconnected from {0}': '已断开与 {0} 的连接',
  'Remote control was stopped on the PC. Tap to open PocketHarness and reconnect.':
      'PC 上的远程控制已停止。点击打开 PocketHarness 并重新连接。',
  'Agent error': '智能体出错',
  'Agent stopped': '智能体已停止',
  'Connected to {0}': '已连接到 {0}',
  ' · approval needed': ' · 需要批准',
  ' · agent is working': ' · 智能体正在工作',
  'Approval not sent': '批准未发送',
  'This approval needs a typed answer — open the chat.':
      '此审批需要输入文字回答——请打开聊天。',
  'Open PocketHarness to answer the approval.': '打开 PocketHarness 以回答审批。',

  // ---- composer / queue ----
  'Approval request': '审批请求',
  'Answer on the PC — this device is not allowed to answer.':
      '请在 PC 上回答——此设备不允许回答。',
  'Open the harness on the PC to answer this request.':
      '请打开 PC 上的 harness 以回答此请求。',
  'Attach files': '添加附件',
  'Stop dictation': '停止听写',
  'Dictate a message': '语音输入消息',
  'Add to send queue': '添加到发送队列',
  'Uploading…': '上传中…',
  'Model': '模型',
  'Queued · {0}': '排队中 · {0}',
  'Sent after the current turn': '在当前回合之后发送',
  '(attachments only)': '（仅附件）',
  '(empty)': '（空）',
  'Steering': '转向',
  'Scheduled': '已计划',
  'Send now': '立即发送',
  'Cancel steering': '取消转向',
  'Steer after tools': '工具之后转向',
  'Edit from the PC (message has attachments)': '在 PC 上编辑（消息带附件）',
  'Remove from queue': '从队列中移除',

  // ---- transcript / tool blocks ----
  'Worked': '已工作',
  'Worked for {0}': '工作了 {0}',
  'Called {0} tool': '调用了 {0} 个工具',
  'Called {0} tools': '调用了 {0} 个工具',
  'read {0} file': '读取了 {0} 个文件',
  'read {0} files': '读取了 {0} 个文件',
  'edited {0} file': '编辑了 {0} 个文件',
  'edited {0} files': '编辑了 {0} 个文件',
  'Reasoned': '思考',
  'Interrupted': '已中断',
  'failed': '失败',
  'Image unavailable': '图片不可用',
  'Waiting for result…': '等待结果…',
  'Showing {0}k of {1}k characters': '显示 {1}k 个字符中的 {0}k 个',
  '(no output)': '（无输出）',
  'Waiting for an answer on the PC': '正在等待 PC 上的回答',
  'Sub-session': '子会话',

  // ---- attachments ----
  'Could not load the user storage': '无法加载用户存储',
  'Could not list the folder on the PC': '无法列出 PC 上的文件夹',
  'Upload to user storage': '上传到用户存储',
  'Could not open the file picker': '无法打开文件选择器',
  '{0}: the file is empty': '{0}：文件为空',
  '{0}: larger than 25 MB': '{0}：超过 25 MB',
  '{0}: upload failed': '{0}：上传失败',
  'Could not delete the file from the user storage': '无法从用户存储中删除文件',
  '{0} of {1}': '{0} / {1}',
  'User storage': '用户存储',
  'Host storage': '主机存储',
  'Upload from this phone': '从此手机上传',
  'Files stay on the PC for a week and can be attached to any task.':
      '文件会在 PC 上保留一周，并可附加到任何任务。',
  'User storage is empty': '用户存储为空',
  'Upload a file from this phone — it will be attached to your next message and kept here.':
      '从此手机上传文件——它会附加到你的下一条消息并保存在这里。',
  'Delete from storage': '从存储中删除',
  'Up one folder': '上一级文件夹',
  'Home': '主页',
  'Folder': '文件夹',
  'This folder is empty': '此文件夹为空',
  'Pick another folder on the left or go up.': '请在左侧选择其他文件夹或返回上一级。',
  'Showing the first 500 entries — open a subfolder to see the rest.':
      '显示前 500 个条目——打开子文件夹以查看其余内容。',
  'Attachments are off for this device': '此设备已关闭附件功能',
  'File access is a separate permission on the PC:\n• User files — upload from this phone and attach those files\n• Host files — browse folders on the PC and attach files from there\n\nOn the PC open http://127.0.0.1:8787/admin, find this device and tick the permissions you need. They apply immediately.':
      '文件访问是 PC 上的独立权限：\n• 用户文件——从此手机上传并附加这些文件\n• 主机文件——浏览 PC 上的文件夹并从那里附加文件\n\n在 PC 上打开 http://127.0.0.1:8787/admin，找到此设备并勾选所需权限。权限立即生效。',

  // ---- auto-compact ----
  'Enter {0}–{1} tokens': '请输入 {0}–{1} tokens',
  'Auto-compact': 'Auto-compact',
  'Send /compact automatically when the context grows too large':
      '当上下文变得过大时自动发送 /compact',
  'Auto-compact for this session': '为此会话启用 Auto-compact',
  'Runs /compact for this chat only, when the agent is idle.':
      '仅在此聊天中、智能体空闲时运行 /compact。',
  'Context limit (tokens)': '上下文上限（tokens）',
  'When the context reaches this many tokens, PocketHarness sends /compact to this chat.':
      '当上下文达到这么多 tokens 时，PocketHarness 会向此聊天发送 /compact。',
  'When the context reaches this many tokens, PocketHarness sends /compact to this chat. Now: {0} tokens.':
      '当上下文达到这么多 tokens 时，PocketHarness 会向此聊天发送 /compact。当前：{0} tokens。',

  // ---- limits / billing ----
  '{0}% remaining': '剩余 {0}%',
  'Could not load the usage limits': '无法加载用量限制',
  'The usage limits come from the PC gateway (view permission).':
      '用量限制来自 PC 网关（查看权限）。',
  'No usage limits for this harness': '此 harness 没有用量限制',
  'This harness does not report a plan or weekly limits.':
      '此 harness 不报告计划或每周限制。',
  'No billing data yet': '暂无账单数据',
  'The harness has not cached the account usage. Open Billing once in the harness on the PC, then refresh.':
      'harness 尚未缓存账户用量。请在 PC 的 harness 中打开一次“账单”，然后刷新。',
  'Billing': '账单',
  'Your plan': '你的计划',
  'Usage limit': '用量限制',
  'Updated {0}': '已更新 {0}',
  'Billing account': '账单账户',
  'Cloud inference requests are billed to your account.':
      '云端推理请求会计入你的账户账单。',
  '5-hour usage limit': '5 小时用量限制',
  'Weekly usage limit': '每周用量限制',
  'Resets {0}': '重置 {0}',
  'Organization': '组织',
  'Personal': '个人',

  // ---- model sheet / shell modes / slash panel ----
  'Could not load the model list': '无法加载模型列表',
  'Could not load the model list: {0}': '无法加载模型列表：{0}',
  'Could not switch the model': '无法切换模型',
  'Could not change reasoning': '无法更改推理级别',
  'Refresh models': '刷新模型',
  'Filter models': '筛选模型',
  'REASONING': '推理',
  'No model list available': '模型列表不可用',
  'No models match': '没有匹配的模型',
  'Max': '最大',
  'High': '高',
  'Medium': '中',
  'Low': '低',
  'Minimal': '最小',
  'Off': '关闭',
  "Don't allow shell commands": '不允许 shell 命令',
  'Ask every time': '每次都询问',
  'Get asked to review each command': '每条命令都请求审核',
  'Auto Review': '自动审核',
  'Agent reviews commands for you': '智能体替你审核命令',
  'Allow all': '全部允许',
  'Allow the agent to run any command': '允许智能体运行任何命令',
  'Command approval settings': '命令批准设置',
  'How the agent may run shell commands in this chat':
      '智能体在此聊天中可以如何运行 shell 命令',
  'Loading commands…': '正在加载命令…',
  'Opens in the harness on the PC': '在 PC 的 harness 中打开',
  'Type a {0} and tap Send — e.g. {1} Project notes':
      '输入 {0} 并点击“发送”——例如 {1} 项目笔记',
  'Tap Send to rename this chat to “{0}”':
      '点击“发送”将此聊天重命名为“{0}”',
  'Opens {0} in the harness on the PC — tap Send to open it there':
      '在 PC 的 harness 中打开 {0}——点击“发送”即可打开',
  'Tap Send to run this command in the harness (it is not sent to the model)':
      '点击“发送”在 harness 中运行此命令（不会发送给模型）',

  // ---- menu drawer / connection details ----
  'Disconnect from {0}?\n\nThis device is remembered on the PC, so you can reconnect without a password. “Revoke access” also removes this device on the PC: next time you will need the remote-control password and approval.':
      '断开与 {0} 的连接？\n\n此设备已在 PC 上被记住，因此可以无密码重新连接。“撤销访问”还会在 PC 上移除此设备：下次需要远程控制密码和批准。',
  'Revoke access': '撤销访问',
  'Could not revoke access on the PC: {0}': '无法在 PC 上撤销访问：{0}',
  'Paired device': '已配对设备',
  'View': '查看',
  'Control': '控制',
  'Admin': '管理员',
  'User files': '用户文件',
  'Host files': '主机文件',
  'No permissions': '无权限',
  'Bridge': '网关',
  'PC': 'PC',
  'Device': '设备',
  'Access': '访问',
  'Connection & access': '连接与访问',
  'Change host / add host': '更改主机 / 添加主机',
  'Auto-reconnect after Stop: on': '停止后自动重连：开',
  'Auto-reconnect after Stop: off': '停止后自动重连：关',
  'QUICK CONNECT': '快速连接',
  'Saved hosts appear here for one-tap switching. Open the connect screen to add one.':
      '已保存的主机会显示在这里，一键切换。打开连接页面即可添加。',
  'Usage limits': '用量限制',
  'Plan and weekly limits': '计划和每周限制',
  'PocketHarness {0} is available': 'PocketHarness {0} 可用',
  'PocketHarness {0} is available · you have {1}': 'PocketHarness {0} 可用 · 当前为 {1}',

  // ---- settings ----
  'Notifications': '通知',
  'Background connection': '后台连接',
  'Auto-reconnect after Stop on the PC': 'PC 上停止后自动重连',
  'Off: after the PC stops remote control and keeps this device remembered (✕), PocketHarness stays disconnected until you tap Reconnect. On: it signs back in by itself when the PC lets it.':
      '关：PC 停止远程控制但保留此设备记忆（✕）后，PocketHarness 会保持断开，直到你点击“重新连接”。开：当 PC 允许时会自动重新登录。',
  'Agent notifications': '智能体通知',
  'Local alerts on this phone: the agent is working, needs approval, finished or failed.':
      '手机上的本地提醒：智能体正在工作、需要批准、已完成或出错。',
  'Agent is working': '智能体正在工作',
  'Shown while a turn runs in the background, with a Stop button.':
      '当回合在后台运行时显示，带有“停止”按钮。',
  'Approval needed': '需要批准',
  'The approval choices (Approve / Deny) become notification buttons.':
      '批准选项（批准 / 拒绝）会变成通知按钮。',
  'Agent finished': '智能体已完成',
  'Finished, stopped or hit an error. Tap the alert to open the chat.':
      '已完成、已停止或出错。点击提醒打开聊天。',
  'Only when the app is in the background': '仅当应用在后台时',
  'Off: alerts also arrive while you are looking at PocketHarness.':
      '关：当你正在查看 PocketHarness 时也会收到提醒。',
  'Keep the connection alive in the background': '在后台保持连接',
  'Android shows an ongoing "Connected to <PC>" notification (low importance) and keeps live updates and alerts coming while the app is not on screen. Off: the connection may pause when you leave the app.':
      'Android 会显示常驻通知“已连接到 <PC>”（低重要性），并在应用不在屏幕上时保持实时更新和提醒。关：离开应用时连接可能会暂停。',
  'System notifications are allowed': '系统通知已允许',
  'Android blocks notifications for PocketHarness, so alerts cannot appear yet.':
      'Android 阻止了 PocketHarness 的通知，因此暂时无法显示提醒。',
  'Notifications work — alerts from your agent will appear here.':
      '通知正常工作——来自智能体的提醒会显示在这里。',

  // ---- update dialog / updater ----
  'Checking for updates…': '正在检查更新…',
  'You have the latest version ({0})': '已是最新版本（{0}）',
  'PocketHarness {0} is available. You have {1}.': 'PocketHarness {0} 可用。当前为 {1}。',
  'Download size: {0}': '下载大小：{0}',
  'This release has no APK attached. Open GitHub Releases to download it manually.':
      '此版本没有附带 APK。请打开 GitHub Releases 手动下载。',
  "What's new": '新功能',
  'Allow app installs': '允许安装应用',
  'Android needs your permission to install updates for PocketHarness. Open the settings, enable "Allow from this source", come back and tap Update again — the APK is already downloaded.':
      'Android 需要你的许可才能安装 PocketHarness 的更新。打开设置，启用“允许来自此来源”，返回后再次点击“更新”——APK 已经下载好了。',
  'Open settings': '打开设置',
  'Download failed. Check the connection and try again.':
      '下载失败。请检查连接后重试。',
  '{0} downloaded': '已下载 {0}',
  'Downloading {0}': '正在下载 {0}',
  'Update check failed. Check the internet connection.':
      '检查更新失败。请检查互联网连接。',
  'Update server did not respond. Check the internet connection.':
      '更新服务器没有响应。请检查互联网连接。',
  'No internet connection to check for updates.':
      '没有互联网连接，无法检查更新。',
  'Update check failed: {0}': '检查更新失败：{0}',
  'GitHub rate limit reached. Try again in a few minutes.':
      '已达到 GitHub 请求限制。请几分钟后重试。',
  'Update check failed (HTTP {0}).': '检查更新失败（HTTP {0}）。',
  'Unexpected response from the update server.': '更新服务器返回了意外的响应。',
  'This release has no APK attached.': '此版本没有附带 APK。',
  'The release APK link is not valid.': '此版本的 APK 链接无效。',
  'Download server did not respond.': '下载服务器没有响应。',
  'No internet connection to download the update.':
      '没有互联网连接，无法下载更新。',
  'Download failed: {0}': '下载失败：{0}',
  'Download failed (HTTP {0}).': '下载失败（HTTP {0}）。',
  'Download cancelled.': '下载已取消。',
  'Download interrupted. Check the connection and try again.':
      '下载中断。请检查连接后重试。',
  'The downloaded file is incomplete. Try again.':
      '下载的文件不完整。请重试。',
  'Could not save the update file.': '无法保存更新文件。',

  // ---- voice problems ----
  'Microphone is still not allowed. Enable it in the app settings.':
      '麦克风仍未获允许。请在应用设置中启用。',
  'Microphone permission is off': '麦克风权限已关闭',
  'PocketHarness is not allowed to use the microphone right now. Allow Microphone for PocketHarness and tap the mic button again.':
      'PocketHarness 目前无法使用麦克风。请为 PocketHarness 允许麦克风，然后再次点击麦克风按钮。',
  'Allow microphone': '允许麦克风',
  'App settings': '应用设置',
  'Microphone is blocked by the system': '麦克风被系统阻止',
  'The permission is granted, but the system privacy switch (AppOps) still blocks the microphone for PocketHarness. Open the app settings and allow Microphone there; on Xiaomi/MIUI also check Privacy protection → Microphone access.':
      '权限已授予，但系统隐私开关（AppOps）仍然阻止 PocketHarness 使用麦克风。请打开应用设置并在其中允许麦克风；在小米/MIUI 上也请检查“隐私保护”→“麦克风访问”。',
  'Voice input settings': '语音输入设置',
  'Speech recognition is set up wrongly': '语音识别设置不正确',
  "PocketHarness is selected as the phone's speech recognition service, but it is not one. Choose another recognizer — for example Google speech services — in Voice input settings.":
      'PocketHarness 被选为手机的语音识别服务，但它并不是。请在语音输入设置中选择其他识别器——例如 Google 语音服务。',
  'Speech service has no microphone permission': '语音服务没有麦克风权限',
  'PocketHarness has the microphone, but the phone\'s recognition service “{0}” is denied its own Microphone permission, so it refuses every request. Allow Microphone for it, or switch to another recognizer (for example Google speech services) in Voice input settings.':
      'PocketHarness 有麦克风权限，但手机的识别服务“{0}”被拒绝了它自己的麦克风权限，因此拒绝所有请求。请为它允许麦克风，或在语音输入设置中改用其他识别器（例如 Google 语音服务）。',
  'PocketHarness has the microphone, but the phone\'s recognition service “{0}” ({1}) is denied its own Microphone permission, so it refuses every request. Allow Microphone for it, or switch to another recognizer (for example Google speech services) in Voice input settings.':
      'PocketHarness 有麦克风权限，但手机的识别服务“{0}”（{1}）被拒绝了它自己的麦克风权限，因此拒绝所有请求。请为它允许麦克风，或在语音输入设置中改用其他识别器（例如 Google 语音服务）。',
  'Allow microphone for {0}': '为 {0} 允许麦克风',
  'No speech recognition service': '没有语音识别服务',
  'The phone has no speech recognition service selected. Install or enable Google speech services, then pick it in Voice input settings.':
      '手机没有选择语音识别服务。请安装或启用 Google 语音服务，然后在语音输入设置中选择它。',
  'Voice input was refused': '语音输入被拒绝',
  'The recognition service “{0}” refused the microphone (error_permission). Grant Microphone access to it, or switch to another recognizer — for example Google speech services — in Voice input settings.':
      '识别服务“{0}”拒绝了麦克风（error_permission）。请授予它麦克风访问权限，或在语音输入设置中改用其他识别器——例如 Google 语音服务。',
  '{0} settings': '{0} 设置',

  // ---- control errors ----
  'Something went wrong': '出了点问题',
  'This chat is not in the harness sidebar. Sub-sessions and hidden chats can only be controlled from the PC.':
      '此聊天不在 harness 侧边栏中。子会话和隐藏的聊天只能在 PC 上控制。',
  'The harness did not switch to this chat. Try again.': 'harness 没有切换到此聊天。请重试。',
  'The harness switched chats while sending. Try again.': '发送时 harness 切换了聊天。请重试。',
  'Could not type into the harness composer. Try again.': '无法在 harness 输入框中输入。请重试。',
  'The Send button is not available right now.': '“发送”按钮目前不可用。',
  'Could not open the model picker in the harness.': '无法在 harness 中打开模型选择器。',
  'Could not open the reasoning menu in the harness.': '无法在 harness 中打开推理菜单。',
  'This model is not available in the harness.': '此模型在 harness 中不可用。',
  'This reasoning level is not available for the selected model.': '所选模型没有此推理级别。',
  'This approval is no longer pending.': '此审批已不再待处理。',
  'The approval choice was not found in the harness.': '在 harness 中找不到该审批选项。',
  'The session is not running.': '会话未在运行。',
  'Could not find the New Chat button in the harness.': '在 harness 中找不到“新聊天”按钮。',
  'The harness did not open a new chat. Try again.': 'harness 没有打开新聊天。请重试。',
  'Remote control is not available.': '远程控制不可用。',
  'The harness composer is not ready. Try again.': 'harness 输入框尚未就绪。请重试。',
  'Session id is missing.': '缺少会话 ID。',
  'This harness does not support this action.': '此 harness 不支持此操作。',
  'The harness on the PC is not reachable.': '无法连接到 PC 上的 harness。',
  'The session is still working. Wait for it to finish or stop it first.': '会话仍在工作。请等待其完成或先停止它。',
  'The session started working again. Try Send now once more.': '会话又开始工作了。请再次点击“立即发送”。',
  'This queued message is no longer in the queue.': '这条排队消息已不在队列中。',
  'Queued message id is missing.': '缺少排队消息 ID。',
  'The message text is empty.': '消息文本为空。',
  'Messages with attachments can only be removed from the queue; edit or send them from the PC.':
      '带附件的消息只能从队列中移除；请在 PC 上编辑或发送。',
  'Could not find that queued message in the harness. Refresh and try again.':
      '在 harness 的队列中找不到该消息。请刷新后重试。',
  'The harness did not remove the queued message in time. Try again.':
      'harness 没有及时从队列中移除该消息。请重试。',
  'Unknown shell-command policy.': '未知的 shell 命令策略。',
  'The current turn did not stop in time. Try again.': '当前回合没有及时停止。请重试。',
  'This command is not supported by the harness.': '此 harness 不支持该命令。',
  'The harness menu does not have this command right now.': 'harness 菜单中目前没有该命令。',
  'Could not open the command menu in the harness. Try again.':
      '无法在 harness 中打开命令菜单。请重试。',
  'The harness did not run the command. Try again.': 'harness 没有执行该命令。请重试。',
  'This command does not take any text after it.': '此命令后面不能带任何文本。',
  'Could not fill the rename dialog in the harness. Try again.':
      '无法填写 harness 中的重命名对话框。请重试。',
  'An attached file is no longer available. Attach it again.': '某个附件已不可用。请重新添加。',
  'Too many attachments for one message (max 8).': '一条消息的附件太多（最多 8 个）。',
  'Attachments are too large (max 30 MB per message).': '附件太大（每条消息最多 30 MB）。',
  'The file is too large (max 25 MB).': '文件太大（最大 25 MB）。',
  'The file is no longer on the PC. Pick it again from host storage.':
      '该文件已不在 PC 上。请从主机存储中重新选择。',
  'That path on the PC is a folder, not a file.': 'PC 上的该路径是文件夹，不是文件。',
  'The file on the PC is larger than 25 MB.': 'PC 上的文件超过 25 MB。',
  'The PC could not read that file.': 'PC 无法读取该文件。',
  'The PC denied access to that folder.': 'PC 拒绝访问该文件夹。',
  'That path is outside the folders shared from the PC.': '该路径在 PC 共享的文件夹之外。',
  'No host folders are shared on the PC.': 'PC 上没有共享的主机文件夹。',
  'Pick a file on the PC first.': '请先在 PC 上选择文件。',
  'Pick a model first.': '请先选择模型。',
  'The CLI harness command failed. Check the gateway log on the PC.':
      'CLI harness 命令失败。请检查 PC 上的网关日志。',
  'The CLI harness command timed out.': 'CLI harness 命令超时。',
  'No CLI command is configured on the PC gateway (--cli-command).':
      'PC 网关上未配置 CLI 命令（--cli-command）。',
  'The OpenAI-compatible server rejected the request (check the API key on the PC).':
      'OpenAI 兼容服务器拒绝了请求（请检查 PC 上的 API 密钥）。',
  'Remote control is offline. The harness must be running with its control interface enabled (for Bionic: --remote-debugging-port=9222, see scripts/start-bionic-debug.cmd).':
      '远程控制离线。harness 必须在启用控制接口的情况下运行（对于 Bionic：--remote-debugging-port=9222，请参阅 scripts/start-bionic-debug.cmd）。',
};
