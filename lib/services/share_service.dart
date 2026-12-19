import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../data/sample_data.dart';
import '../models/car.dart';
import 'deep_link.dart';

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
