// Human-readable text helpers for the remote-control parts of the app.

/// Turns a stored reasoning level ("xhigh", "low", …) into the label Bionic
/// shows in its UI ("Max", "Low", …).
String reasoningDisplayLabel(String? stored) {
  switch ((stored ?? '').trim().toLowerCase()) {
    case 'xhigh':
    case 'max':
      return 'Max';
    case 'high':
      return 'High';
    case 'medium':
    case 'med':
      return 'Medium';
    case 'low':
      return 'Low';
    case 'minimal':
      return 'Minimal';
    case 'off':
    case 'none':
      return 'Off';
    default:
      final s = (stored ?? '').trim();
      if (s.isEmpty) return '';
      return s[0].toUpperCase() + s.substring(1);
  }
}

/// "DeepSeek-V4.1-Flash-1214" -> "DeepSeek V4.1 Flash 1214", like Bionic's UI.
String prettyModelName(String? raw) {
  var s = (raw ?? '').trim();
  if (s.isEmpty) return '';
  if (s.contains('/')) s = s.split('/').last;
  return s.replaceAll('-', ' ');
}

/// Maps a bridge control error code (or a raw error string) to a message that
/// makes sense to a person holding the phone.
String controlErrorText(String? code, {String fallback = 'Something went wrong'}) {
  final c = (code ?? '').trim();
  if (c.isEmpty) return fallback;
  switch (c) {
    case 'session_not_in_sidebar':
      return 'This chat is not in the harness sidebar. Sub-sessions and hidden chats can only be controlled from the PC.';
    case 'switch_timeout':
      return 'The harness did not switch to this chat. Try again.';
    case 'wrong_active_session':
    case 'active_changed_before_send':
      return 'The harness switched chats while sending. Try again.';
    case 'insert_failed':
    case 'text_mismatch':
      return 'Could not type into the harness composer. Try again.';
    case 'send_button_not_ready':
      return 'The Send button is not available right now.';
    case 'dialog_not_opened':
      return 'Could not open the model picker in the harness.';
    case 'reasoning_menu_not_opened':
      return 'Could not open the reasoning menu in the harness.';
    case 'model_not_found':
      return 'This model is not available in the harness.';
    case 'level_not_found':
      return 'This reasoning level is not available for the selected model.';
    case 'no_pending_elicitation':
      return 'This approval is no longer pending.';
    case 'choice_not_found':
      return 'The approval choice was not found in the harness.';
    case 'not_working':
      return 'The session is not running.';
    case 'new_chat_button_not_found':
      return 'Could not find the New Chat button in the harness.';
    case 'new_chat_timeout':
      return 'The harness did not open a new chat. Try again.';
    case 'control_unavailable':
      return 'Remote control is not available.';
    case 'no_composer':
    case 'no_editor':
    case 'no_primary_button':
      return 'The harness composer is not ready. Try again.';
    case 'sessionId_required':
      return 'Session id is missing.';
    case 'not_supported':
      return 'This harness does not support this action.';
    case 'same_project':
      return 'The chat is already in this project.';
    case 'move_failed':
      return 'Could not move the chat. Try again.';
    case 'destination_not_found':
      return 'The destination project was not found on the PC.';
    case 'project_not_found':
      return 'The project was not found on the PC.';
    case 'session_not_found':
      return 'The chat was not found on the PC. Refresh the list.';
    case 'create_project_failed':
      return 'Could not create the project.';
    case 'name_required':
      return 'Enter a project name.';
    case 'project_name_too_long':
      return 'The project name is too long.';
    case 'rpc_timeout':
    case 'move_timeout':
      return 'The harness did not respond in time. Try again.';
    case 'rpc_unavailable':
      return 'Remote control is not available.';
    case 'harness_unavailable':
      return 'The harness on the PC is not reachable.';
    case 'session_busy':
      return 'The session is still working. Wait for it to finish or stop it first.';
    case 'session_became_busy':
      return 'The session started working again. Try Send now once more.';
    case 'queue_move_attachments':
      return 'Messages with attachments cannot be moved on the phone — reorder them on the PC.';
    case 'session_not_queueing':
      return 'The queue can only be reordered while the agent is still working on a turn.';
    case 'queue_item_gone':
      return 'This queued message is no longer in the queue.';
    case 'queuedUserTurnId_required':
      return 'Queued message id is missing.';
    case 'text_required':
    case 'queue_item_empty':
      return 'The message text is empty.';
    case 'queue_item_has_attachments':
      return 'Messages with attachments can only be removed from the queue; edit or send them from the PC.';
    case 'queue_item_not_found':
    case 'remove_button_not_found':
    case 'edit_button_not_found':
    case 'steer_button_not_found':
      return 'Could not find that queued message in the harness. Refresh and try again.';
    case 'remove_timeout':
      return 'The harness did not remove the queued message in time. Try again.';
    case 'bad_shell_mode':
      return 'Unknown shell-command policy.';
    case 'interrupt_timeout':
      return 'The current turn did not stop in time. Try again.';
    case 'unknown_slash_command':
      return 'This command is not supported by the harness.';
    case 'slash_command_not_found':
      return 'The harness menu does not have this command right now.';
    case 'slash_menu_not_opened':
      return 'Could not open the command menu in the harness. Try again.';
    case 'slash_command_failed':
      return 'The harness did not run the command. Try again.';
    case 'unexpected_arguments':
      return 'This command does not take any text after it.';
    case 'rename_input_not_found':
    case 'save_button_not_found':
      return 'Could not fill the rename dialog in the harness. Try again.';
    case 'attachment_not_found':
    case 'attachment_missing':
      return 'An attached file is no longer available. Attach it again.';
    case 'too_many_attachments':
      return 'Too many attachments for one message (max 8).';
    case 'attachments_too_large':
      return 'Attachments are too large (max 30 MB per message).';
    case 'too_large':
      return 'The file is too large (max 25 MB).';
    case 'host_file_not_found':
    case 'host_path_not_found':
      return 'The file is no longer on the PC. Pick it again from host storage.';
    case 'host_file_not_a_file':
      return 'That path on the PC is a folder, not a file.';
    case 'host_file_too_large':
      return 'The file on the PC is larger than 25 MB.';
    case 'host_file_unreadable':
      return 'The PC could not read that file.';
    case 'host_path_denied':
      return 'The PC denied access to that folder.';
    case 'outside_roots':
      return 'That path is outside the folders shared from the PC.';
    case 'host_roots_unavailable':
      return 'No host folders are shared on the PC.';
    case 'path_required':
      return 'Pick a file on the PC first.';
    case 'model_required':
      return 'Pick a model first.';
    case 'command_failed':
      return 'The CLI harness command failed. Check the gateway log on the PC.';
    case 'command_timeout':
      return 'The CLI harness command timed out.';
    case 'cli_not_configured':
      return 'No CLI command is configured on the PC gateway (--cli-command).';
    case 'no_api_key':
      return 'The OpenAI-compatible server rejected the request (check the API key on the PC).';
    default:
      final low = c.toLowerCase();
      if (low.startsWith('cdp') ||
          low.contains('fetch failed') ||
          low.contains('econnrefused') ||
          low.contains('not running with') ||
          low.contains('websocket')) {
        return 'Remote control is offline. The harness must be running with its control interface enabled (for Bionic: --remote-debugging-port=9222, see scripts/start-bionic-debug.cmd).';
      }
      return c;
  }
}

/// Shell-command approval policies, in the order Bionic shows them.
class ShellModeInfo {
  const ShellModeInfo(this.id, this.label, this.description);

  final String id;
  final String label;
  final String description;
}

const List<ShellModeInfo> kShellModes = [
  ShellModeInfo('off', 'Off', "Don't allow shell commands"),
  ShellModeInfo('manualReview', 'Ask every time', 'Get asked to review each command'),
  ShellModeInfo('autoReview', 'Auto Review', 'Agent reviews commands for you'),
  ShellModeInfo('allowAll', 'Allow all', 'Allow the agent to run any command'),
];

ShellModeInfo shellModeInfo(String? id) {
  for (final m in kShellModes) {
    if (m.id == id) return m;
  }
  return kShellModes[2]; // autoReview is Bionic's default
}

/// Best-effort MIME type by file extension for uploads.
String mimeTypeForName(String name) {
  final dot = name.lastIndexOf('.');
  final ext = dot >= 0 ? name.substring(dot + 1).toLowerCase() : '';
  switch (ext) {
    case 'png':
      return 'image/png';
    case 'jpg':
    case 'jpeg':
      return 'image/jpeg';
    case 'gif':
      return 'image/gif';
    case 'webp':
      return 'image/webp';
    case 'heic':
      return 'image/heic';
    case 'bmp':
      return 'image/bmp';
    case 'svg':
      return 'image/svg+xml';
    case 'pdf':
      return 'application/pdf';
    case 'json':
      return 'application/json';
    case 'xml':
      return 'application/xml';
    case 'csv':
      return 'text/csv';
    case 'txt':
    case 'md':
    case 'log':
    case 'yaml':
    case 'yml':
    case 'ini':
    case 'py':
    case 'js':
    case 'ts':
    case 'dart':
    case 'java':
    case 'kt':
    case 'c':
    case 'h':
    case 'cpp':
    case 'cs':
    case 'go':
    case 'rs':
    case 'sh':
    case 'html':
    case 'css':
    case 'sql':
      return 'text/plain';
    case 'zip':
      return 'application/zip';
    case 'mp3':
      return 'audio/mpeg';
    case 'mp4':
      return 'video/mp4';
    default:
      return 'application/octet-stream';
  }
}

/// "12.3 KB" style size for attachment chips.
String formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(bytes < 10240 ? 1 : 0)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}
