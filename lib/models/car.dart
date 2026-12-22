/// Shop sections a listing can belong to, in the order they appear in the
/// category picker. `Cars` is first and is the default for every listing
/// created before multi-category support.
const List<String> kCategories = <String>[
  'Cars / Spare Parts',
  'Perfumes',
  'Clothes',
  'Phones & Electronics',
];

/// The default section — also the section that carries vehicle attributes.
const String kDefaultCategory = 'Cars / Spare Parts';

/// Section names written by earlier versions of the app, mapped to the name
/// they have now. Documents are read through this so a rename does not orphan
/// existing listings into a phantom section.
const Map<String, String> _kLegacyCategories = <String, String>{
  'Cars': kDefaultCategory,
};

String _normalizeCategory(String? raw) {
  if (raw == null || raw.isEmpty) return kDefaultCategory;
  return _kLegacyCategories[raw] ?? raw;
}

/// A listing shown on the home screen — a vehicle, or any other item the shop
/// sells (perfumes, clothes, phones and electronics).
class Car {
  const Car({
    required this.id,
    required this.name,
    required this.price,
    required this.imageAsset,
    required this.whatsappMessage,
    this.year,
    this.condition = 'Used',
    this.category = kDefaultCategory,
    this.description,
    this.mileage,
    this.priceMinor,
    this.make,
    this.model,
    this.bodyType,
    this.transmission,
    this.fuel,
    this.imageAssets = const <String>[],
    this.sold = false,
    this.forRent = false,
    this.createdAt,
  });

  final String id;
  final String name;
  final String price;
  final String imageAsset;

  /// Additional photos beyond [imageAsset], in display order.
  ///
  /// [imageAsset] stays the cover photo so every existing call site (cards,
  /// share, admin form) keeps working; this list holds the rest of the
  /// gallery. Empty for listings created before multi-photo support.
  final List<String> imageAssets;

  /// True once the vehicle has been sold. Sold listings stay in Firestore so
  /// their enquiry history survives, but are hidden from shoppers by default.
  final bool sold;

  /// True when this vehicle is available to rent rather than to buy.
  ///
  /// Drives the "Rentals" service tile: instead of a generic "I want to rent a
  /// car" message, the shopper picks from the cars actually marked for rent and
  /// the chat opens pre-filled with that specific vehicle. Defaults to false so
  /// every listing created before this field existed stays a sale listing.
  final bool forRent;

  /// When this listing was first written, in milliseconds since the epoch.
  ///
  /// Drives the "Newest first" sort, which previously ordered by [year] — a
  /// field that is null for perfumes, clothes and phones, leaving those
  /// sections in arbitrary order. Null for listings created before this field
  /// existed; those sort last rather than being dropped.
  final int? createdAt;

  /// Every photo for this listing, cover first, with blanks and duplicates
  /// removed. Never empty for a listing that has at least one image.
  List<String> get allImages {
    final out = <String>[];
    for (final img in [imageAsset, ...imageAssets]) {
      final trimmed = img.trim();
      if (trimmed.isNotEmpty && !out.contains(trimmed)) out.add(trimmed);
    }
    return out;
  }

  /// Pre-filled text sent to WhatsApp when the user taps "Chat on WhatsApp".
  final String whatsappMessage;

  final int? year;
  final String condition;

  /// Top-level shop section this listing belongs to, e.g. `Cars`, `Perfumes`,
  /// `Clothes`, `Phones & Electronics`. Defaults to `Cars` so every listing
  /// created before multi-category support keeps showing under Cars.
  final String category;

  /// Free-text detail written by the admin — colour, size, storage, condition
  /// notes, anything a shopper might type into the search box. Optional so
  /// listings created before this field existed keep loading.
  final String? description;

  final String? mileage;

  /// Price in minor units (pesewas), e.g. `GHS 120,000` -> `12000000`.
  ///
  /// [price] stays the human-readable string shown on the card; this numeric
  /// twin is what sorting and price-range filtering use. Null when the price
  /// could not be parsed, in which case the listing sorts last.
  final int? priceMinor;

  /// Structured attributes. Optional so existing Firestore documents (which
  /// only carry [name]) keep loading without a migration.
  final String? make;
  final String? model;
  final String? bodyType;
  final String? transmission;
  final String? fuel;

  /// True when [imageAsset] is an http(s) URL (a photo uploaded to Firebase
  /// Storage) rather than a path into the bundled `assets/` folder.
  bool get hasRemoteImage =>
      imageAsset.startsWith('http://') || imageAsset.startsWith('https://');

  /// True when any photo in the gallery is a Storage URL.
  bool get hasAnyRemoteImage =>
      allImages.any((i) => i.startsWith('http://') || i.startsWith('https://'));

  /// Everything a search query is matched against, lower-cased once.
  String get _haystack => [
        name,
        price,
        condition,
        category,
        if (description != null) description!,
        if (year != null) '$year',
        if (mileage != null) mileage!,
        if (make != null) make!,
        if (model != null) model!,
        if (bodyType != null) bodyType!,
        if (transmission != null) transmission!,
        if (fuel != null) fuel!,
      ].join(' ').toLowerCase();

  /// True when [query] matches this listing.
  ///
  /// Every whitespace-separated term must match. A term matches when it is a
  /// substring of the listing, or — for terms of 4+ characters — within one
  /// edit of a word in the listing, so "corola" still finds "Corolla" on a
  /// phone keyboard.
  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final haystack = _haystack;
    final words = haystack.split(RegExp(r'\s+'));
    return q.split(RegExp(r'\s+')).every((term) {
      if (haystack.contains(term)) return true;
      if (term.length < 4) return false;
      return words.any((w) => _withinOneEdit(term, w));
    });
  }

  /// True when [a] and [b] differ by at most one insertion, deletion,
  /// substitution or adjacent transposition.
  static bool _withinOneEdit(String a, String b) {
    if (a == b) return true;
    final la = a.length, lb = b.length;
    if ((la - lb).abs() > 1) return false;

    // Same length: one substitution, or one adjacent transposition.
    if (la == lb) {
      final diffs = <int>[];
      for (var i = 0; i < la; i++) {
        if (a[i] != b[i]) diffs.add(i);
        if (diffs.length > 2) return false;
      }
      if (diffs.length == 1) return true;
      if (diffs.length == 2) {
        final i = diffs[0], j = diffs[1];
        return j == i + 1 && a[i] == b[j] && a[j] == b[i];
      }
      return false;
    }

    // Different length: one insertion/deletion.
    final short = la < lb ? a : b;
    final long = la < lb ? b : a;
    var i = 0, j = 0;
    var skipped = false;
    while (i < short.length && j < long.length) {
      if (short[i] == long[j]) {
        i++;
        j++;
      } else {
        if (skipped) return false;
        skipped = true;
        j++;
      }
    }
    return true;
  }

  /// Parses a display price like `GHS 120,000` or `120000` into minor units.
  ///
  /// Returns null when no digits are present, so a listing priced "Call us"
  /// simply has no numeric price rather than a bogus zero.
  static int? parsePriceMinor(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9.]'), '');
    if (digits.isEmpty) return null;
    final value = double.tryParse(digits);
    if (value == null) return null;
    return (value * 100).round();
  }

  /// Inverse of [parsePriceMinor]: `12000000` -> `GHS 120,000`.
  ///
  /// Whole cedi amounts drop the decimals, matching how listings are written
  /// by hand. Returns an empty string for a null input so callers can fall
  /// back to the stored display price.
  static String formatPriceMinor(int? minor) {
    if (minor == null) return '';
    final cedis = minor ~/ 100;
    final pesewas = minor.remainder(100).abs();
    final grouped = cedis.toString().replaceAllMapped(
          RegExp(r'(\d)(?=(\d{3})+$)'),
          (m) => '${m[1]},',
        );
    return pesewas == 0
        ? 'GHS $grouped'
        : 'GHS $grouped.${pesewas.toString().padLeft(2, '0')}';
  }

  /// Firestore representation. `id` is stored in the document too so a
  /// round-trip through `fromMap` does not need the document snapshot.
  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'price': price,
        'imageAsset': imageAsset,
        'whatsappMessage': whatsappMessage,
        'year': year,
        'condition': condition,
        'category': category,
        'description': description,
        'mileage': mileage,
        'priceMinor': priceMinor ?? parsePriceMinor(price),
        'make': make,
        'model': model,
        'bodyType': bodyType,
        'transmission': transmission,
        'fuel': fuel,
        'imageAssets': imageAssets,
        'sold': sold,
        'forRent': forRent,
        'createdAt': createdAt,
      };

  factory Car.fromMap(Map<String, dynamic> map) {
    final price = (map['price'] ?? '') as String;
    return Car(
      id: (map['id'] ?? '') as String,
      name: (map['name'] ?? '') as String,
      price: price,
      imageAsset: (map['imageAsset'] ?? '') as String,
      whatsappMessage: (map['whatsappMessage'] ?? '') as String,
      year: (map['year'] as num?)?.toInt(),
      condition: (map['condition'] ?? 'Used') as String,
      category: _normalizeCategory(map['category'] as String?),
      description: map['description'] as String?,
      mileage: map['mileage'] as String?,
      // Older documents have no priceMinor; derive it from the display price
      // so sorting works without a data migration.
      priceMinor: (map['priceMinor'] as num?)?.toInt() ??
          parsePriceMinor(price),
      make: map['make'] as String?,
      model: map['model'] as String?,
      bodyType: map['bodyType'] as String?,
      transmission: map['transmission'] as String?,
      fuel: map['fuel'] as String?,
      // Older documents have no gallery; an absent or malformed value must
      // not throw, so anything that is not a list becomes an empty gallery.
      imageAssets: (map['imageAssets'] is List)
          ? (map['imageAssets'] as List)
              .whereType<String>()
              .where((s) => s.trim().isNotEmpty)
              .toList()
          : const <String>[],
      sold: map['sold'] == true,
      // Older documents predate this field; absent means "for sale".
      forRent: map['forRent'] == true,
      // Older documents predate this field; they sort last under "Newest".
      createdAt: (map['createdAt'] as num?)?.toInt(),
    );
  }

  Car copyWith({
    String? id,
    String? name,
    String? price,
    String? imageAsset,
    String? whatsappMessage,
    int? year,
    String? condition,
    String? category,
    String? description,
    String? mileage,
    int? priceMinor,
    String? make,
    String? model,
    String? bodyType,
    String? transmission,
    String? fuel,
    List<String>? imageAssets,
    bool? sold,
    bool? forRent,
    int? createdAt,
  }) =>
      Car(
        id: id ?? this.id,
        name: name ?? this.name,
        price: price ?? this.price,
        imageAsset: imageAsset ?? this.imageAsset,
        whatsappMessage: whatsappMessage ?? this.whatsappMessage,
        year: year ?? this.year,
        condition: condition ?? this.condition,
        category: category ?? this.category,
        description: description ?? this.description,
        mileage: mileage ?? this.mileage,
        priceMinor: priceMinor ?? this.priceMinor,
        make: make ?? this.make,
        model: model ?? this.model,
        bodyType: bodyType ?? this.bodyType,
        transmission: transmission ?? this.transmission,
        fuel: fuel ?? this.fuel,
        imageAssets: imageAssets ?? this.imageAssets,
        sold: sold ?? this.sold,
        forRent: forRent ?? this.forRent,
        createdAt: createdAt ?? this.createdAt,
      );
}
