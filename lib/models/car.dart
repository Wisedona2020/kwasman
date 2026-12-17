/// A vehicle listing shown on the home screen.
class Car {
  const Car({
    required this.name,
    required this.price,
    required this.imageAsset,
    required this.whatsappMessage,
  });

  final String name;
  final String price;
  final String imageAsset;

  /// Pre-filled text sent to WhatsApp when the user taps "Chat on WhatsApp".
  final String whatsappMessage;

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return name.toLowerCase().contains(q) || price.toLowerCase().contains(q);
  }
}
