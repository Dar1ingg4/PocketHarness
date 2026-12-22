import 'package:flutter/material.dart';

/// Brand assets of the app (assets/branding/):
///   * logo.png            — square glowing emblem on a dark background
///   * logo_wide_blend.png — wide "POCKET HARNESS" lockup, pre-blended for
///                           dark surfaces (additive alpha, no visible box)

/// Square app emblem (splash, app bar, drawer).
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 32, this.radius});

  final double size;

  /// Corner radius; null -> a proportional rounded square (24% of [size]).
  final double? radius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius ?? size * 0.24),
      child: Image.asset(
        'assets/branding/logo.png',
        width: size,
        height: size,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
        semanticLabel: 'PocketHarness',
      ),
    );
  }
}

/// Wide logo with the "POCKET HARNESS" wordmark. The PNG is pre-blended for
/// dark backgrounds, so it sits on the app's dark surfaces without a visible
/// rectangle.
class BrandWideLogo extends StatelessWidget {
  const BrandWideLogo({super.key, this.height = 110, this.alignment = Alignment.center});

  final double height;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/branding/logo_wide_blend.png',
      height: height,
      fit: BoxFit.contain,
      alignment: alignment,
      filterQuality: FilterQuality.medium,
      semanticLabel: 'PocketHarness',
    );
  }
}
