import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/sample_data.dart';
import 'enquiry_service.dart';

/// Opens a WhatsApp chat with the business, pre-filled with [message].
///
/// Centralised so the error handling lives in one place instead of being
/// copy-pasted into every widget that needs a WhatsApp button.
///
/// Pass [carId] when the tap came from a listing: the enquiry is logged first
/// (fire-and-forget) so the owner can see which cars actually generate
/// interest. Logging never delays or blocks the chat.
Future<void> openWhatsApp(
  BuildContext context,
  String message, {
  String? number,
  String? carId,
}) async {
  final uri = BusinessInfo.whatsappUri(message, number: number);
  final messenger = ScaffoldMessenger.of(context);

  if (carId != null) {
    // Not awaited: the chat must open immediately.
    unawaited(EnquiryService().recordTap(carId));
  }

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
Future<void> openBusinessLocation(BuildContext context,
    {String? address}) async {
  final uri = BusinessInfo.mapsUri(address: address);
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
