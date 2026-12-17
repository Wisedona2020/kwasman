import '../models/car.dart';

/// Business contact details for Kwasman Links Ventures.
class BusinessInfo {
  static const String name = 'KWASMAN LINKS VENTURES';
  static const String phonePrimary = '0244244216';
  static const String phoneSecondary = '0277226038';
  static const String address = 'Awoshie, Nii Bortey Junction';

  /// International format, digits only — required by wa.me links.
  static const String whatsappNumber = '233244244216';

  static Uri whatsappUri(String message) => Uri.parse(
        'https://wa.me/$whatsappNumber?text=${Uri.encodeComponent(message)}',
      );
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
];

/// Banner images for the auto-scrolling carousel.
const List<String> bannerAssets = <String>[
  'assets/images/banner1.jpg',
  'assets/images/banner2.jpg',
  'assets/images/banner3.jpg',
];

/// Service tiles shown in the 2-column grid.
const List<({String icon, String label})> services = <({
  String icon,
  String label
})>[
  (icon: '🚗', label: 'Rentals'),
  (icon: '💰', label: 'Buy & Sell'),
  (icon: '🔁', label: 'Swapping'),
  (icon: '🛠', label: 'Diagnosis'),
  (icon: '🔑', label: 'Key Replacement'),
  (icon: '📄', label: 'DV Plate'),
];
