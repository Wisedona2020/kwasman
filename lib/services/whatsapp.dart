import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/sample_data.dart';

/// Opens a WhatsApp chat with the business, pre-filled with [message].
///
/// Centralised so the error handling lives in one place instead of being
/// copy-pasted into every widget that needs a WhatsApp button.
Future<void> openWhatsApp(
  BuildContext context,
  String message, {
  String? number,
}) async {
  final uri = BusinessInfo.whatsappUri(message, number: number);
  final messenger = ScaffoldMessenger.of(context);

  try {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not open WhatsApp.')),
      );
    }
  } catch (_) {
    messenger.showSnackBar(
      const SnackBar(content: Text('Could not open WhatsApp.')),
    );
  }
}

/// Opens Google Maps at the business location so the customer can see where
/// the shop is and get directions.
Future<void> openBusinessLocation(BuildContext context) async {
  final uri = BusinessInfo.mapsUri();
  final messenger = ScaffoldMessenger.of(context);

  try {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not open Google Maps.')),
      );
    }
  } catch (_) {
    messenger.showSnackBar(
      const SnackBar(content: Text('Could not open Google Maps.')),
    );
  }
}
