import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';

/// Builds and parses the public URL for a listing.
///
/// A forwarded listing used to be plain text, so the recipient could read it
/// but not open it. A real URL (`https://kwasmanlinks.com/p/<id>`) opens
/// the app straight to that car on web, and on mobile is picked up by the
/// `intent-filter` in `AndroidManifest.xml`.
///
/// `/p/<id>` is the one canonical shape: it is what the generated SEO pages
/// use for their canonical link, what `sitemap.xml` advertises, and therefore
/// what search engines index. Share links must use the same shape or a shared
/// listing points at a URL with no static page behind it.
class DeepLink {
  const DeepLink._();

  /// Origin the app is deployed to. Kept in one place so a custom domain is a
  /// single-line change.
  ///
  /// The custom domain is attached to the Firebase Hosting site, so it serves
  /// the same content as `kwasmanlink.web.app`. A mismatch sends every shared
  /// listing to a domain that does not serve the app.
  static const String origin = 'https://kwasmanlinks.com';

  /// Path segment that marks a listing URL. Canonical, and what we emit.
  static const String carSegment = 'p';

  /// Legacy segment still accepted on input. Links shared before the switch to
  /// `/p/` are in the wild (and in chat threads), so they must keep resolving.
  static const String legacyCarSegment = 'car';

  /// Query parameter the static SEO page's CTA uses to hand off to the app.
  static const String carQueryParam = 'car';

  /// The shareable URL for [carId].
  static String forCar(String carId) =>
      '$origin/$carSegment/${Uri.encodeComponent(carId)}';

  /// Extracts the listing id from a URL or a raw path, or null when the input
  /// is not a listing link.
  ///
  /// Accepts the canonical `/p/<id>`, the legacy `/car/<id>` that older share
  /// links use, the `#/p/<id>` hash form Flutter web's default router produces,
  /// and the `?car=<id>` query the static SEO page's CTA hands off with.
  static String? carIdFrom(String? url) {
    if (url == null || url.trim().isEmpty) return null;
    final uri = Uri.tryParse(url.trim());
    if (uri == null) return null;

    // The static page's CTA is `/?car=<id>`, which carries the id in the query
    // rather than the path. Check it first: it is unambiguous.
    final queryId = uri.queryParameters[carQueryParam]?.trim();
    if (queryId != null && queryId.isNotEmpty) return queryId;

    // Flutter web's default hash strategy puts the route after '#'.
    final segments = <String>[
      ...uri.pathSegments,
      if (uri.fragment.isNotEmpty) ...Uri.parse(uri.fragment).pathSegments,
    ].where((s) => s.isNotEmpty).toList();

    // Canonical segment first, then the legacy one.
    for (final segment in const [carSegment, legacyCarSegment]) {
      final i = segments.indexOf(segment);
      if (i < 0 || i + 1 >= segments.length) continue;
      final id = Uri.decodeComponent(segments[i + 1]).trim();
      if (id.isNotEmpty) return id;
    }
    return null;
  }

  /// The listing id the app was launched with, if any. Null on a normal open.
  ///
  /// On web this reads the browser URL. On Android/iOS it asks the platform
  /// for the intent/URL that started the activity, which is what the
  /// `intent-filter` in `AndroidManifest.xml` delivers.
  static Future<String?> initialCarId() async {
    if (kIsWeb) {
      // `Uri.base` is the browser's current URL on web.
      return carIdFrom(Uri.base.toString());
    }
    try {
      final link = await AppLinks().getInitialLink();
      return carIdFrom(link?.toString());
    } catch (_) {
      // No platform support (desktop, tests) or a malformed intent: treat as
      // a normal open rather than crashing the launch.
      return null;
    }
  }

  /// Listing ids arriving while the app is already running.
  ///
  /// Android reuses the single `MainActivity` (`launchMode="singleTop"`), so a
  /// link tapped from a notification or another app is delivered as a new
  /// intent instead of a cold start. Emits nothing on web, where navigation is
  /// handled by the browser.
  static Stream<String> carIdStream() {
    if (kIsWeb) return const Stream<String>.empty();
    return AppLinks()
        .uriLinkStream
        .map((uri) => carIdFrom(uri.toString()))
        .where((id) => id != null)
        .cast<String>();
  }
}
