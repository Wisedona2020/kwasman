import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';

/// Builds and parses the public URL for a listing.
///
/// A forwarded listing used to be plain text, so the recipient could read it
/// but not open it. A real URL (`https://kwasman-link.web.app/car/<id>`) opens
/// the app straight to that car on web, and on mobile is picked up by the
/// `intent-filter` in `AndroidManifest.xml`.
class DeepLink {
  const DeepLink._();

  /// Origin the app is deployed to. Kept in one place so a custom domain is a
  /// single-line change.
  ///
  /// Must match the Firebase Hosting site id in `.firebaserc` — a mismatch
  /// sends every shared listing to a domain that does not serve the app.
  static const String origin = 'https://kwasman-link.web.app';

  /// Path segment that marks a listing URL.
  static const String carSegment = 'car';

  /// The shareable URL for [carId].
  static String forCar(String carId) =>
      '$origin/$carSegment/${Uri.encodeComponent(carId)}';

  /// Extracts the listing id from a URL or a raw path, or null when the input
  /// is not a listing link.
  ///
  /// Accepts the full URL, a path-only form (`/car/toyota-corolla`), and the
  /// `#/car/<id>` hash form that Flutter web's default router produces.
  static String? carIdFrom(String? url) {
    if (url == null || url.trim().isEmpty) return null;
    final uri = Uri.tryParse(url.trim());
    if (uri == null) return null;

    // Flutter web's default hash strategy puts the route after '#'.
    final segments = <String>[
      ...uri.pathSegments,
      if (uri.fragment.isNotEmpty) ...Uri.parse(uri.fragment).pathSegments,
    ].where((s) => s.isNotEmpty).toList();

    final i = segments.indexOf(carSegment);
    if (i < 0 || i + 1 >= segments.length) return null;
    final id = Uri.decodeComponent(segments[i + 1]).trim();
    return id.isEmpty ? null : id;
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
