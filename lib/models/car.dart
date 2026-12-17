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
}
