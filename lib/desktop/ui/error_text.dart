import 'package:flutter/widgets.dart';

import '../../l10n.dart';
import '../desktop_api.dart';

/// Turns a gateway error (or a desktop transport error) into a short sentence
/// the user can act on. Unknown errors keep the gateway's own message.
String dError(BuildContext context, Object error) {
  if (error is DesktopApiException) {
    switch (error.code) {
      case 'scopes_required':
        return tr(context, 'Pick at least one permission');
      case 'password_too_short':
        return tr(context, 'Password must be at least 6 characters');
      case 'password_too_long':
        return tr(context, 'Password is too long');
      case 'unknown_request':
      case 'unknown_device':
        return tr(context, 'This item no longer exists on the PC');
      case 'master_unavailable':
        return tr(context, 'The master key is not available on this gateway');
      case 'firewall_unavailable':
        return tr(context, 'Windows Firewall is only available on Windows');
      case 'legacy_bind':
        return tr(context, 'The gateway was started with --host; restart it without --host to switch connections here');
      case 'host_not_connected':
        return tr(context, 'No phone is connected as a host');
      case 'timeout':
        return tr(context, 'The gateway did not answer in time');
      case 'unreachable':
      case 'stopped':
        return tr(context, 'Could not reach the gateway. Is it running?');
      case 'host_disconnected':
        return tr(context, 'The host phone disconnected');
      case 'host_timeout':
        return tr(context, 'The host phone did not answer in time');
    }
    return error.message;
  }
  return '$error';
}
