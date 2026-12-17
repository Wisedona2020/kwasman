import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/sample_data.dart';

/// Opens a WhatsApp chat with the business, pre-filled with [message].
///
/// Centralised so the error handling lives in one place instead of being
/// copy-pasted into every widget that needs a WhatsApp button.
Future<void> openWhatsApp(BuildContext context, String message) async {
  final uri = BusinessInfo.whatsappUri(message);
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
