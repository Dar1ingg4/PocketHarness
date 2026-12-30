import 'package:url_launcher/url_launcher.dart';

/// Opens an external link (a web page, mail, ...) in another app — the
/// browser for http(s) links. Returns false when no app could take the link.
Future<bool> openExternalLink(Uri uri) async {
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}
