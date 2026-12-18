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
      ].join(' ').toLowerCase();

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    // Every whitespace-separated term must appear somewhere in the listing.
    return q.split(RegExp(r'\s+')).every(_haystack.contains);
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
      };

  factory Car.fromMap(Map<String, dynamic> map) => Car(
        id: (map['id'] ?? '') as String,
        name: (map['name'] ?? '') as String,
        price: (map['price'] ?? '') as String,
        imageAsset: (map['imageAsset'] ?? '') as String,
        whatsappMessage: (map['whatsappMessage'] ?? '') as String,
        year: (map['year'] as num?)?.toInt(),
        condition: (map['condition'] ?? 'Used') as String,
        mileage: map['mileage'] as String?,
      );

  Car copyWith({
    String? id,
    String? name,
    String? price,
    String? imageAsset,
    String? whatsappMessage,
    int? year,
    String? condition,
    String? mileage,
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
      );
}
