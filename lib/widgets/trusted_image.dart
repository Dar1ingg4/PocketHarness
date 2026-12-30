import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:http/http.dart' as http;

import '../tls_pins.dart';

/// Image provider that fetches bytes through the app's own HTTP transport
/// (auth headers + TOFU TLS pins). `Image.network` uses its own HttpClient
/// that rejects self-signed certificates, so images from an HTTPS gateway
/// would show "Image unavailable".
@immutable
class TrustedNetworkImage extends ImageProvider<TrustedNetworkImage> {
  const TrustedNetworkImage(this.url, {this.headers = const {}, this.client});

  final String url;
  final Map<String, String> headers;

  /// Shared transport of the signed-in client; null -> a one-shot trusted client.
  final http.Client? client;

  @override
  Future<TrustedNetworkImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<TrustedNetworkImage>(this);

  @override
  ImageStreamCompleter loadImage(TrustedNetworkImage key, ImageDecoderCallback decode) {
    return MultiFrameImageStreamCompleter(
      codec: _load(key, decode),
      scale: 1.0,
      debugLabel: url,
    );
  }

  Future<ui.Codec> _load(TrustedNetworkImage key, ImageDecoderCallback decode) async {
    final transport = client ?? createTrustedHttpClient();
    final http.Response res;
    try {
      res = await transport.get(Uri.parse(url), headers: headers);
    } finally {
      if (client == null) transport.close();
    }
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    final buffer = await ui.ImmutableBuffer.fromUint8List(res.bodyBytes);
    return decode(buffer);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TrustedNetworkImage &&
        other.url == url &&
        mapEquals(other.headers, headers) &&
        identical(other.client, client);
  }

  @override
  int get hashCode => Object.hash(url, Object.hashAllUnordered(headers.entries.map((e) => Object.hash(e.key, e.value))), client);
}
