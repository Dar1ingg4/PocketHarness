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
    case 'harness_unavailable':
      return 'The harness on the PC is not reachable.';
    case 'session_busy':
      return 'The session is still working. Wait for it to finish or stop it first.';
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
