/// A vehicle listing shown on the home screen.
class Car {
  const Car({
    required this.id,
    required this.name,
    required this.price,
    required this.imageAsset,
    required this.whatsappMessage,
    this.year,
    this.condition = 'Used',
    this.mileage,
    this.priceMinor,
    this.make,
    this.model,
    this.bodyType,
    this.transmission,
    this.fuel,
  });

  final String id;
  final String name;
  final String price;
  final String imageAsset;

  /// Pre-filled text sent to WhatsApp when the user taps "Chat on WhatsApp".
  final String whatsappMessage;

  final int? year;
  final String condition;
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

  /// Everything a search query is matched against, lower-cased once.
  String get _haystack => [
        name,
        price,
        condition,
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
        'mileage': mileage,
        'priceMinor': priceMinor ?? parsePriceMinor(price),
        'make': make,
        'model': model,
        'bodyType': bodyType,
        'transmission': transmission,
        'fuel': fuel,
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
    String? mileage,
    int? priceMinor,
    String? make,
    String? model,
    String? bodyType,
    String? transmission,
    String? fuel,
  }) =>
      Car(
        id: id ?? this.id,
        name: name ?? this.name,
        price: price ?? this.price,
        imageAsset: imageAsset ?? this.imageAsset,
        whatsappMessage: whatsappMessage ?? this.whatsappMessage,
        year: year ?? this.year,
        condition: condition ?? this.condition,
        mileage: mileage ?? this.mileage,
        priceMinor: priceMinor ?? this.priceMinor,
        make: make ?? this.make,
        model: model ?? this.model,
        bodyType: bodyType ?? this.bodyType,
        transmission: transmission ?? this.transmission,
        fuel: fuel ?? this.fuel,
      );
}
