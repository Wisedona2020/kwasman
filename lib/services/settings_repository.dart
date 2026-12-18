import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/site_settings.dart';

/// Reads and writes the editable business links at `settings/contact`.
///
/// Reads are public (the shop is public); writes are admin-only, enforced by
/// `firestore.rules` — the client check is UX, not the security boundary.
class SettingsRepository {
  SettingsRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> get _doc =>
      _db.collection('settings').doc('contact');

  /// Live settings. Emits [SiteSettings.empty] when the doc does not exist yet
  /// so the UI never has to special-case a missing document.
  Stream<SiteSettings> watchSettings() => _doc.snapshots().map(
        (snap) => snap.exists
            ? SiteSettings.fromMap(snap.data() ?? const <String, dynamic>{})
            : SiteSettings.empty,
      );

  Future<SiteSettings> fetchSettings() async {
    final snap = await _doc.get();
    return snap.exists
        ? SiteSettings.fromMap(snap.data() ?? const <String, dynamic>{})
        : SiteSettings.empty;
  }

  Future<void> saveSettings(SiteSettings settings) =>
      _doc.set(settings.toMap(), SetOptions(merge: true));
}
