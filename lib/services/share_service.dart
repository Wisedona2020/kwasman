import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/sample_data.dart';
import '../models/car.dart';
import 'deep_link.dart';

/// Opens a chooser so the shopper picks where to send the listing.
///
/// The OS share sheet is the ideal path — it lists WhatsApp, Messenger, SMS,
/// email and anything else installed — but it does not exist on every
/// platform: desktop browsers have no Web Share API, and some mobile browsers
/// only expose it in secure contexts. Rather than silently copying to the
/// clipboard (which looks like the button did nothing), show an explicit
/// sheet with WhatsApp first and the system chooser second.
Future<void> shareCarChooser(
  BuildContext context,
  Car car, {
  String? number,
}) async {
  final action = await showModalBottomSheet<_ShareTarget>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Row(
              children: [
                const Icon(Icons.share, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Share ${car.name}',
                    style: Theme.of(sheetContext).textTheme.titleMedium,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.chat, color: Color(0xFF25D366)),
            title: const Text('Send on WhatsApp'),
            subtitle: const Text('Opens a chat with the listing text'),
            onTap: () => Navigator.of(sheetContext).pop(_ShareTarget.whatsapp),
          ),
          ListTile(
            leading: const Icon(Icons.apps),
            title: const Text('Other apps'),
            subtitle: const Text('Messenger, SMS, email and more'),
            onTap: () => Navigator.of(sheetContext).pop(_ShareTarget.system),
          ),
          ListTile(
            leading: const Icon(Icons.copy),
            title: const Text('Copy listing'),
            subtitle: const Text('Paste it anywhere yourself'),
            onTap: () => Navigator.of(sheetContext).pop(_ShareTarget.copy),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );

  if (action == null || !context.mounted) return;

  switch (action) {
    case _ShareTarget.whatsapp:
      await _shareViaWhatsApp(context, car, number: number);
    case _ShareTarget.system:
      await shareCar(context, car, number: number);
    case _ShareTarget.copy:
      await _copyListing(
        car,
        number: number,
        messenger: ScaffoldMessenger.of(context),
      );
  }
}

enum _ShareTarget { whatsapp, system, copy }

/// Hands the listing text straight to WhatsApp.
///
/// `wa.me` opens the WhatsApp app when installed and falls back to WhatsApp
/// Web otherwise, so this works on phones and desktops alike.
Future<void> _shareViaWhatsApp(
  BuildContext context,
  Car car, {
  String? number,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final uri = Uri.https('wa.me', '/', {'text': _shareText(car, number: number)});
  try {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (opened) return;
  } catch (_) {
    // Fall through to the clipboard.
  }
  await _copyListing(car, number: number, messenger: messenger);
}

Future<void> _copyListing(
  Car car, {
  String? number,
  required ScaffoldMessengerState messenger,
}) async {
  final target = messenger;
  try {
    await Clipboard.setData(
      ClipboardData(text: _shareText(car, number: number)),
    );
    target.showSnackBar(
      const SnackBar(content: Text('Listing copied — paste it to share.')),
    );
  } catch (_) {
    target.showSnackBar(
      const SnackBar(content: Text('Could not share this listing.')),
    );
  }
}

/// Lets a shopper forward a listing to a friend.
///
/// Word of mouth is the main sales channel for a small dealership, so the
/// shared text carries everything the recipient needs to act: the car, the
/// price, and a WhatsApp link that opens a chat with the business.
Future<void> shareCar(
  BuildContext context,
  Car car, {
  String? number,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final text = _shareText(car, number: number);

  // A forwarded listing without its photo is much weaker, so attach the image
  // when the listing has a remote one. Bundled assets are skipped: they are
  // placeholders and cannot be turned into a shareable file cheaply.
  final files = <XFile>[];
  if (car.hasRemoteImage) {
    files.add(XFile(car.imageAsset, mimeType: 'image/jpeg'));
  }

  try {
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: car.name,
        files: files.isEmpty ? null : files,
      ),
    );
  } catch (_) {
    // Some platforms (older web browsers, restricted contexts) have no share
    // sheet, and a remote image can fail to fetch. Retry text-only before
    // giving up, then fall back to the clipboard.
    if (files.isNotEmpty) {
      try {
        await SharePlus.instance.share(
          ShareParams(text: text, subject: car.name),
        );
        return;
      } catch (_) {
        // Fall through to the clipboard.
      }
    }
    try {
      await Clipboard.setData(ClipboardData(text: text));
      messenger.showSnackBar(
        const SnackBar(content: Text('Listing copied — paste it to share.')),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not share this listing.')),
      );
    }
  }
}

String _shareText(Car car, {String? number}) {
  final buffer = StringBuffer()
    ..writeln(car.name)
    ..writeln('Price: ${_displayPrice(car)}');
  if (car.year != null) buffer.writeln('Year: ${car.year}');
  if (car.mileage != null) buffer.writeln('Mileage: ${car.mileage}');
  if (car.make != null || car.model != null) {
    final mm = [car.make, car.model].whereType<String>().join(' ');
    if (mm.isNotEmpty) buffer.writeln('Model: $mm');
  }
  buffer
    ..writeln('Condition: ${car.condition}')
    ..writeln()
    ..writeln('View photos and details:')
    ..writeln(DeepLink.forCar(car.id))
    ..writeln()
    ..write('Chat with us on WhatsApp: ')
    ..write(BusinessInfo.whatsappUri(car.whatsappMessage, number: number));
  return buffer.toString();
}

/// The price to show in shared text.
///
/// [Car.price] is the human-readable string, but [Car.priceMinor] is what
/// sorting and filtering use. When the two disagree (an admin edited the
/// numeric price but not the label), prefer the numeric one so the forwarded
/// price matches what the shopper saw in the filtered list.
String _displayPrice(Car car) {
  final minor = car.priceMinor;
  if (minor == null) return car.price;
  final formatted = Car.formatPriceMinor(minor);
  return formatted.isEmpty ? car.price : formatted;
}
