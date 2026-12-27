import 'package:flutter/material.dart';

import '../models/car.dart';

/// Business contact details for Kwasman Links Ventures.
class BusinessInfo {
  static const String name = 'KWASMAN LINKS VENTURES';
  static const String phonePrimary = '0244244216';
  static const String phoneSecondary = '0277226038';
  static const String address = 'Awoshie, Nii Bortey Junction';

  /// International format, digits only — required by wa.me links.
  ///
  /// This is the built-in default. The admin dashboard can override it at
  /// runtime via `settings/contact`; see [whatsappUri].
  static const String whatsappNumber = '233244244216';

  /// Builds a wa.me link. Pass [number] to use the admin-configured number;
  /// falls back to the built-in default when null or blank.
  static Uri whatsappUri(String message, {String? number}) {
    final n = (number == null || number.trim().isEmpty)
        ? whatsappNumber
        : number.trim();
    return Uri.parse(
      'https://wa.me/$n?text=${Uri.encodeComponent(message)}',
    );
  }

  /// Google Maps search for the shop address. Uses the official maps.google.com
  /// URL scheme so it opens the Maps app on mobile and Maps in the browser
  /// elsewhere, with no API key required.
  static Uri mapsUri() => Uri.parse(
        'https://www.google.com/maps/search/?api=1'
        '&query=${Uri.encodeComponent('$name, $address')}',
      );

  /// Keyless Google Maps embed URL, used for the in-app map preview on web.
  /// The `output=embed` endpoint needs no API key.
  static String get mapsEmbedUrl =>
      'https://www.google.com/maps?q='
      '${Uri.encodeComponent('$name, $address')}&output=embed';
}

/// Placeholder listings. Replace with data from Firestore once wired up.
const List<Car> sampleCars = <Car>[
  Car(
    id: 'corolla-2020',
    name: 'Toyota Corolla 2020',
    price: 'GHS 120,000',
    imageAsset: 'assets/images/corolla.jpg',
    whatsappMessage: 'Hello I want Toyota Corolla 2020',
    year: 2020,
    condition: 'Used',
    mileage: '48,000 km',
  ),
  Car(
    id: 'rangerover-sport',
    name: 'Range Rover Sport',
    price: 'GHS 350,000',
    imageAsset: 'assets/images/rangerover.jpg',
    whatsappMessage: 'Hello I am interested in Range Rover Sport',
    year: 2019,
    condition: 'Used',
    mileage: '62,000 km',
  ),
  Car(
    id: 'perfume-1',
    name: 'Perfume 1',
    price: 'GHS 250',
    imageAsset: 'assets/images/perfume1.jpg',
    whatsappMessage: 'Hello I am interested in Perfume 1',
    condition: 'New',
  ),
  Car(
    id: 'perfume-2',
    name: 'Perfume 2',
    price: 'GHS 250',
    imageAsset: 'assets/images/perfume2.jpg',
    whatsappMessage: 'Hello I am interested in Perfume 2',
    condition: 'New',
  ),
  Car(
    id: 'perfume-3',
    name: 'Perfume 3',
    price: 'GHS 250',
    imageAsset: 'assets/images/perfume3.jpg',
    whatsappMessage: 'Hello I am interested in Perfume 3',
    condition: 'New',
  ),
  Car(
    id: 'perfume-4',
    name: 'Perfume 4',
    price: 'GHS 250',
    imageAsset: 'assets/images/perfume4.jpg',
    whatsappMessage: 'Hello I am interested in Perfume 4',
    condition: 'New',
  ),
  Car(
    id: 'perfume-5',
    name: 'Perfume 5',
    price: 'GHS 250',
    imageAsset: 'assets/images/perfume5.jpg',
    whatsappMessage: 'Hello I am interested in Perfume 5',
    condition: 'New',
  ),
  Car(
    id: 'perfume-6',
    name: 'Perfume 6',
    price: 'GHS 250',
    imageAsset: 'assets/images/perfume6.jpg',
    whatsappMessage: 'Hello I am interested in Perfume 6',
    condition: 'New',
  ),
  Car(
    id: 'perfume-7',
    name: 'Perfume 7',
    price: 'GHS 250',
    imageAsset: 'assets/images/perfume7.jpg',
    whatsappMessage: 'Hello I am interested in Perfume 7',
    condition: 'New',
  ),
  Car(
    id: 'perfume-8',
    name: 'Perfume 8',
    price: 'GHS 250',
    imageAsset: 'assets/images/perfume8.jpg',
    whatsappMessage: 'Hello I am interested in Perfume 8',
    condition: 'New',
  ),
];

/// Banner images for the auto-scrolling carousel.
const List<String> bannerAssets = <String>[
  'assets/images/banner1.jpg',
  'assets/images/banner2.jpg',
  'assets/images/banner3.jpg',
];

/// Service tiles shown in the 2-column grid.
///
/// [whatsappMessage] is pre-filled into the chat so the customer only has to
/// add details (and optionally share their location) before sending.
///
/// [icon] is a Material [IconData] rather than an emoji: emoji render
/// differently on every platform (and as blank boxes on some Android builds),
/// and screen readers announce them as "car emoji" instead of the service.
const List<({IconData icon, String label, String whatsappMessage})> services =
    <({IconData icon, String label, String whatsappMessage})>[
  (
    icon: Icons.directions_car_outlined,
    label: 'Rentals',
    whatsappMessage: 'Hello Kwasman Links Ventures, I want to rent a car.',
  ),
  (
    icon: Icons.sell_outlined,
    label: 'Buy & Sell',
    whatsappMessage:
        'Hello Kwasman Links Ventures, I want to buy or sell a car.',
  ),
  (
    icon: Icons.swap_horiz,
    label: 'Swapping',
    whatsappMessage: 'Hello Kwasman Links Ventures, I want to swap my car.',
  ),
  (
    icon: Icons.build_outlined,
    label: 'Diagnosis',
    whatsappMessage:
        'Hello Kwasman Links Ventures, I need a car diagnosis. My location: ',
  ),
  (
    icon: Icons.vpn_key_outlined,
    label: 'Key Replacement',
    whatsappMessage:
        'Hello Kwasman Links Ventures, I need a key replacement. My location: ',
  ),
  (
    icon: Icons.description_outlined,
    label: 'DV Plate',
    whatsappMessage: 'Hello Kwasman Links Ventures, I need a DV plate.',
  ),
];
