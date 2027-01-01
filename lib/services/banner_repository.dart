import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/banner.dart';

/// CRUD store for the home-screen carousel banners at `banners`.
///
/// Reads are public (the shop is public); writes are admin-only, enforced by
/// `firestore.rules` — the client check is UX, not the security boundary.
///
/// Unlike [CarRepository] there is no in-memory fallback: banners are a small,
/// admin-only collection, and silently serving stale sample slides would be
/// worse than showing the listing-derived carousel the home screen already
/// falls back to when this stream is empty or errors.
class BannerRepository {
  BannerRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  static const String collection = 'banners';

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection(collection);

  /// Live banners, ordered for display. Emits an empty list on error so the
  /// home screen falls back to listing-derived slides instead of crashing.
  Stream<List<Banner>> watchBanners() => _col
      .orderBy('order')
      .snapshots()
      .map(_sortAndMap)
      .handleError((Object _) => const <Banner>[]);

  /// One-shot fetch, used by the admin manager screen.
  Future<List<Banner>> fetchBanners() async {
    final snap = await _col.orderBy('order').get();
    return _sortAndMap(snap);
  }

  /// Only the banners a shopper should see.
  Stream<List<Banner>> watchActiveBanners() =>
      watchBanners().map((list) => list.where((b) => b.active).toList());

  List<Banner> _sortAndMap(QuerySnapshot<Map<String, dynamic>> snap) {
    final out = snap.docs
        .map((d) => Banner.fromMap(d.id, d.data()))
        .where((b) => b.imageUrl.isNotEmpty)
        .toList();
    // Firestore already ordered by `order`, but ties are unordered; a stable
    // secondary sort on createdAt keeps the admin's list from shuffling.
    out.sort((a, b) {
      final byOrder = a.order.compareTo(b.order);
      if (byOrder != 0) return byOrder;
      return (a.createdAt ?? 0).compareTo(b.createdAt ?? 0);
    });
    return out;
  }

  Future<void> addBanner(Banner banner) =>
      _col.doc(banner.id).set(banner.toMap());

  Future<void> updateBanner(Banner banner) =>
      _col.doc(banner.id).set(banner.toMap(), SetOptions(merge: true));

  Future<void> deleteBanner(String id) => _col.doc(id).delete();

  /// Writes a new [order] for each banner in [ordered], in one batch so a
  /// reorder is atomic — a half-applied reorder would leave duplicate orders.
  Future<void> reorder(List<Banner> ordered) async {
    final batch = _db.batch();
    for (var i = 0; i < ordered.length; i++) {
      batch.update(_col.doc(ordered[i].id), <String, dynamic>{'order': i});
    }
    await batch.commit();
  }

  /// A URL-safe document id for a new banner.
  static String newId() => 'banner-${DateTime.now().millisecondsSinceEpoch}';
}
