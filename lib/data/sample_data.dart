import 'package:material_ui/material_ui.dart';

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
  /// Pass [address] to use the admin-configured address; falls back to the
  /// built-in default when null or blank.
  static Uri mapsUri({String? address}) {
    final a = (address == null || address.trim().isEmpty)
        ? BusinessInfo.address
        : address.trim();
    return Uri.parse(
      'https://www.google.com/maps/search/?api=1'
      '&query=${Uri.encodeComponent('$name, $a')}',
    );
  }

  /// Keyless Google Maps embed URL, used for the in-app map preview on web.
  /// The `output=embed` endpoint needs no API key.
  static String get mapsEmbedUrl =>
      'https://www.google.com/maps?q='
      '${Uri.encodeComponent('$name, $address')}&output=embed';
}

/// Placeholder listings shown when Firestore is empty or unreachable.
///
/// Photos are remote URLs (Unsplash CDN) rather than bundled assets so the
/// shop looks populated on first launch without shipping megabytes of JPEGs
/// in the app bundle. [CarImage] renders http(s) URLs through
/// `Image.network`, and falls back to the "photo coming soon" placeholder if
/// a URL ever fails to load.
const List<Car> sampleCars = <Car>[
  Car(
    id: 'corolla-2020',
    name: 'Toyota Corolla 2020',
    price: 'GHS 120,000',
    imageAsset:
        'https://images.unsplash.com/photo-1503376780353-7e6692767b70?auto=format&fit=crop&w=1200&q=80',
    imageAssets: <String>[
      'https://images.unsplash.com/photo-1552519507-da3b142c6e3d?auto=format&fit=crop&w=1200&q=80',
      'https://images.unsplash.com/photo-1494976388531-d1058494cdd8?auto=format&fit=crop&w=1200&q=80',
    ],
    whatsappMessage: 'Hello I want Toyota Corolla 2020',
    year: 2020,
    condition: 'Used',
    mileage: '48,000 km',
    priceMinor: 12000000,
    make: 'Toyota',
    model: 'Corolla',
    bodyType: 'Sedan',
    transmission: 'Automatic',
    fuel: 'Petrol',
  ),
  Car(
    id: 'rangerover-sport',
    name: 'Range Rover Sport',
    price: 'GHS 350,000',
    imageAsset:
        'https://images.unsplash.com/photo-1519641471654-76ce0107ad1b?auto=format&fit=crop&w=1200&q=80',
    imageAssets: <String>[
      'https://images.unsplash.com/photo-1606664515524-ed2f786a0bd6?auto=format&fit=crop&w=1200&q=80',
      'https://images.unsplash.com/photo-1533473359331-0135ef1b58bf?auto=format&fit=crop&w=1200&q=80',
    ],
    whatsappMessage: 'Hello I am interested in Range Rover Sport',
    year: 2019,
    condition: 'Used',
    mileage: '62,000 km',
    priceMinor: 35000000,
    make: 'Land Rover',
    model: 'Range Rover Sport',
    bodyType: 'SUV',
    transmission: 'Automatic',
    fuel: 'Petrol',
  ),
  Car(
    id: 'hyundai-elantra-2021',
    name: 'Hyundai Elantra 2021',
    price: 'GHS 145,000',
    imageAsset:
        'https://images.unsplash.com/photo-1550355291-bbee04a92027?auto=format&fit=crop&w=1200&q=80',
    imageAssets: <String>[
      'https://images.unsplash.com/photo-1502877338535-766e1452684a?auto=format&fit=crop&w=1200&q=80',
    ],
    whatsappMessage: 'Hello I am interested in Hyundai Elantra 2021',
    year: 2021,
    condition: 'Used',
    mileage: '31,000 km',
    priceMinor: 14500000,
    make: 'Hyundai',
    model: 'Elantra',
    bodyType: 'Sedan',
    transmission: 'Automatic',
    fuel: 'Petrol',
  ),
  Car(
    id: 'honda-crv-2019',
    name: 'Honda CR-V 2019',
    price: 'GHS 168,000',
    imageAsset:
        'https://images.unsplash.com/photo-1568844293986-8d0400bd4745?auto=format&fit=crop&w=1200&q=80',
    imageAssets: <String>[
      'https://images.unsplash.com/photo-1583121274602-3e2820c69888?auto=format&fit=crop&w=1200&q=80',
    ],
    whatsappMessage: 'Hello I am interested in Honda CR-V 2019',
    year: 2019,
    condition: 'Used',
    mileage: '55,000 km',
    priceMinor: 16800000,
    make: 'Honda',
    model: 'CR-V',
    bodyType: 'SUV',
    transmission: 'Automatic',
    fuel: 'Petrol',
  ),
  Car(
    id: 'toyota-hilux-2020',
    name: 'Toyota Hilux 2020',
    price: 'GHS 210,000',
    imageAsset:
        'https://images.unsplash.com/photo-1594502184342-2e12f877aa73?auto=format&fit=crop&w=1200&q=80',
    imageAssets: <String>[
      'https://images.unsplash.com/photo-1605893477799-b99e3b8b93fe?auto=format&fit=crop&w=1200&q=80',
    ],
    whatsappMessage: 'Hello I am interested in Toyota Hilux 2020',
    year: 2020,
    condition: 'Used',
    mileage: '40,000 km',
    priceMinor: 21000000,
    make: 'Toyota',
    model: 'Hilux',
    bodyType: 'Pickup',
    transmission: 'Manual',
    fuel: 'Diesel',
  ),
  Car(
    id: 'mercedes-c300-2018',
    name: 'Mercedes-Benz C300 2018',
    price: 'GHS 285,000',
    imageAsset:
        'https://images.unsplash.com/photo-1618843479313-40f8afb4b4d8?auto=format&fit=crop&w=1200&q=80',
    imageAssets: <String>[
      'https://images.unsplash.com/photo-1553440569-bcc63803a83d?auto=format&fit=crop&w=1200&q=80',
    ],
    whatsappMessage: 'Hello I am interested in Mercedes-Benz C300 2018',
    year: 2018,
    condition: 'Used',
    mileage: '68,000 km',
    priceMinor: 28500000,
    make: 'Mercedes-Benz',
    model: 'C300',
    bodyType: 'Sedan',
    transmission: 'Automatic',
    fuel: 'Petrol',
  ),

  // --- Perfumes -----------------------------------------------------------
  Car(
    id: 'perfume-oud-royale',
    name: 'Oud Royale Eau de Parfum 100ml',
    price: 'GHS 480',
    category: 'Perfumes',
    imageAsset:
        'https://images.unsplash.com/photo-1541643600914-78b084683601?auto=format&fit=crop&w=1200&q=80',
    imageAssets: <String>[
      'https://images.unsplash.com/photo-1594035910387-fea47794261f?auto=format&fit=crop&w=1200&q=80',
      'https://images.unsplash.com/photo-1587017539504-67cfbddac569?auto=format&fit=crop&w=1200&q=80',
    ],
    whatsappMessage: 'Hello I am interested in Oud Royale Eau de Parfum 100ml',
    condition: 'New',
    description:
        'Long-lasting oriental oud with warm amber and sandalwood notes. '
        'Unisex, 100ml sealed bottle.',
    priceMinor: 48000,
  ),
  Car(
    id: 'perfume-rose-blossom',
    name: 'Rose Blossom Body Mist 250ml',
    price: 'GHS 180',
    category: 'Perfumes',
    imageAsset:
        'https://images.unsplash.com/photo-1592945403244-b3fbafd7f539?auto=format&fit=crop&w=1200&q=80',
    imageAssets: <String>[
      'https://images.unsplash.com/photo-1615634260167-c8cdede054de?auto=format&fit=crop&w=1200&q=80',
    ],
    whatsappMessage: 'Hello I am interested in Rose Blossom Body Mist 250ml',
    condition: 'New',
    description: 'Light everyday mist with fresh rose and vanilla.',
    priceMinor: 18000,
  ),

  // --- Clothes ------------------------------------------------------------
  Car(
    id: 'clothes-ankara-dress',
    name: 'Ankara Print Maxi Dress',
    price: 'GHS 320',
    category: 'Clothes',
    imageAsset:
        'https://images.unsplash.com/photo-1595777457583-95e059d581b8?auto=format&fit=crop&w=1200&q=80',
    imageAssets: <String>[
      'https://images.unsplash.com/photo-1539008835657-9e8e9680c956?auto=format&fit=crop&w=1200&q=80',
    ],
    whatsappMessage: 'Hello I am interested in Ankara Print Maxi Dress',
    condition: 'New',
    description:
        'Handmade Ankara maxi dress, sizes S–XL available. Made in Ghana.',
    priceMinor: 32000,
  ),
  Car(
    id: 'clothes-denim-jacket',
    name: 'Classic Denim Jacket',
    price: 'GHS 260',
    category: 'Clothes',
    imageAsset:
        'https://images.unsplash.com/photo-1544022613-e87ca75a784a?auto=format&fit=crop&w=1200&q=80',
    imageAssets: <String>[
      'https://images.unsplash.com/photo-1523205771623-e0faa4d2813d?auto=format&fit=crop&w=1200&q=80',
    ],
    whatsappMessage: 'Hello I am interested in Classic Denim Jacket',
    condition: 'New',
    description: 'Unisex washed denim jacket, medium weight.',
    priceMinor: 26000,
  ),

  // --- Phones & Electronics ----------------------------------------------
  Car(
    id: 'phone-iphone-13',
    name: 'iPhone 13 128GB',
    price: 'GHS 5,800',
    category: 'Phones & Electronics',
    imageAsset:
        'https://images.unsplash.com/photo-1592750475338-74b7b21085ab?auto=format&fit=crop&w=1200&q=80',
    imageAssets: <String>[
      'https://images.unsplash.com/photo-1510557880182-3d4d3cba35a5?auto=format&fit=crop&w=1200&q=80',
    ],
    whatsappMessage: 'Hello I am interested in iPhone 13 128GB',
    condition: 'Used',
    description: 'Clean UK-used iPhone 13, 128GB, battery health 89%.',
    priceMinor: 580000,
  ),
  Car(
    id: 'electronics-bluetooth-speaker',
    name: 'Portable Bluetooth Speaker',
    price: 'GHS 450',
    category: 'Phones & Electronics',
    imageAsset:
        'https://images.unsplash.com/photo-1608043152269-423dbba4e7e1?auto=format&fit=crop&w=1200&q=80',
    imageAssets: <String>[
      'https://images.unsplash.com/photo-1589003077984-894e133dabab?auto=format&fit=crop&w=1200&q=80',
    ],
    whatsappMessage: 'Hello I am interested in Portable Bluetooth Speaker',
    condition: 'New',
    description: 'Waterproof 20W speaker with 12-hour battery life.',
    priceMinor: 45000,
  ),
];

/// Banner images for the auto-scrolling carousel.
///
/// Remote URLs (Unsplash CDN) keep the app bundle small while still giving
/// the shop a populated, real-looking hero. [BannerCarousel] renders both
/// http(s) URLs and bundled asset paths.
const List<String> bannerAssets = <String>[
  'https://images.unsplash.com/photo-1492144534655-ae79c964c9d7?auto=format&fit=crop&w=1400&q=80',
  'https://images.unsplash.com/photo-1503376780353-7e6692767b70?auto=format&fit=crop&w=1400&q=80',
  'https://images.unsplash.com/photo-1449965408869-eaa3f722e40d?auto=format&fit=crop&w=1400&q=80',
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
