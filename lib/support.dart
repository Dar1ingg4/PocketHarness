// Voluntary support for the project: donation channels and thank-you actions.
//
// Donation links live in docs/support.json in the repository, so the author
// can add or change a platform without shipping a new app build. The built-in
// list below is the offline fallback.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

/// Public repository of the project.
const String kRepoUrl = 'https://github.com/Dar1ingg4/PocketHarness';

/// Issue tracker (bug reports and ideas).
const String kIssuesUrl = 'https://github.com/Dar1ingg4/PocketHarness/issues';

/// Donation channels list, editable in the repository (docs/support.json).
const String kSupportFeedUrl =
    'https://raw.githubusercontent.com/Dar1ingg4/PocketHarness/main/docs/support.json';

/// One way to support the author: a donation page or any other link.
class SupportChannel {
  const SupportChannel({
    required this.id,
    required this.title,
    required this.url,
    this.subtitle = '',
    this.icon = 'heart',
  });

  final String id;
  final String title;
  final String subtitle;
  final String url;

  /// Icon key resolved by [supportIcon]; unknown keys fall back to a heart.
  final String icon;

  /// Parses one entry; returns null for anything that is not a usable link.
  static SupportChannel? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final url = '${raw['url'] ?? ''}'.trim();
    if (!url.startsWith('https://') && !url.startsWith('http://')) return null;
    final title = '${raw['title'] ?? ''}'.trim();
    if (title.isEmpty) return null;
    return SupportChannel(
      id: '${raw['id'] ?? title}',
      title: title,
      subtitle: '${raw['subtitle'] ?? ''}'.trim(),
      url: url,
      icon: '${raw['icon'] ?? 'heart'}',
    );
  }
}

/// Channels compiled into the app as the offline fallback. The live list is
/// read from docs/support.json on every open; this one is shown when GitHub is
/// unreachable.
const List<SupportChannel> kDonationChannels = <SupportChannel>[
  SupportChannel(
    id: 'boosty',
    title: 'Support on Boosty',
    subtitle: 'One-time or monthly · cards in RUB, USD and EUR',
    url: 'https://boosty.to/dar1ingg/donate',
    icon: 'favorite',
  ),
];

IconData supportIcon(String key) {
  switch (key) {
    case 'favorite':
      return Icons.favorite_rounded;
    case 'star':
      return Icons.star_rounded;
    case 'card':
      return Icons.credit_card_rounded;
    case 'crypto':
      return Icons.currency_bitcoin_rounded;
    case 'coffee':
      return Icons.local_cafe_rounded;
    case 'telegram':
      return Icons.send_rounded;
    case 'bolt':
      return Icons.bolt_rounded;
    default:
      return Icons.volunteer_activism_rounded;
  }
}

/// Parses the docs/support.json body: `{"channels": [...]}` or a bare array.
List<SupportChannel> parseSupportChannels(String body) {
  try {
    final decoded = jsonDecode(body);
    final list = decoded is Map ? decoded['channels'] : decoded;
    if (list is! List) return const <SupportChannel>[];
    return <SupportChannel>[
      for (final raw in list) ?SupportChannel.fromJson(raw),
    ];
  } catch (_) {
    return const <SupportChannel>[];
  }
}

/// Loads the channel list from the repository when the network allows it and
/// falls back to the built-in list (offline, old feed, timeout).
Future<List<SupportChannel>> loadSupportChannels({http.Client? client}) async {
  final owned = client == null;
  final c = client ?? http.Client();
  try {
    final res = await c.get(Uri.parse(kSupportFeedUrl)).timeout(const Duration(seconds: 4));
    if (res.statusCode == 200) {
      final remote = parseSupportChannels(res.body);
      if (remote.isNotEmpty) return remote;
    }
  } catch (_) {
    // Offline or blocked: the built-in list is still usable.
  } finally {
    if (owned) c.close();
  }
  return kDonationChannels;
}
