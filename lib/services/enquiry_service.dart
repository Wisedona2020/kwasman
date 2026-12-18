import 'package:cloud_firestore/cloud_firestore.dart';

/// Records that a shopper tapped "Chat on WhatsApp" on a listing.
///
/// Every enquiry currently disappears into WhatsApp and leaves the owner with
/// no idea which cars attract interest. One document per tap under
/// `enquiries/<carId>/taps/<autoId>` gives a per-listing count the admin
/// dashboard can rank, without needing a counter transaction on the car
/// document (which would contend on popular listings).
///
/// Writes are best-effort and never block the WhatsApp hand-off: a shopper
/// tapping "Chat" must reach the chat even if analytics is offline.
class EnquiryService {
  EnquiryService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  static const String collection = 'enquiries';

  final FirebaseFirestore _firestore;

  /// Fire-and-forget. Swallows every error by design.
  Future<void> recordTap(String carId) async {
    if (carId.isEmpty) return;
    try {
      await _firestore
          .collection(collection)
          .doc(carId)
          .collection('taps')
          .add(<String, dynamic>{
        'carId': carId,
        'at': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Analytics is not worth a failed user action.
    }
  }

  /// Tap counts per car id. Empty map when unavailable.
  ///
  /// Reads are admin-only in firestore.rules, so a signed-out caller gets an
  /// empty map rather than an error — the counts are a nice-to-have.
  ///
  /// One collection-group read of the tap documents, not one count query per
  /// car: the previous per-listing loop cost N round-trips on every dashboard
  /// open, which is fine at 5 listings and painful at 50. Taps are low-volume
  /// (one doc per shopper tap), so reading them directly is cheap and needs no
  /// denormalized counter to keep in sync.
  Future<Map<String, int>> tapCounts() async {
    try {
      final snap = await _firestore
          .collectionGroup('taps')
          .where('carId', isNotEqualTo: '')
          .get();
      final counts = <String, int>{};
      for (final doc in snap.docs) {
        final carId = doc.data()['carId'] as String?;
        if (carId == null || carId.isEmpty) continue;
        counts[carId] = (counts[carId] ?? 0) + 1;
      }
      return counts;
    } catch (_) {
      return <String, int>{};
    }
  }
}
