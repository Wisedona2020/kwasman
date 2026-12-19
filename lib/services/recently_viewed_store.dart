import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Remembers the listings a shopper opened, most recent first, on-device.
///
/// Same rationale as [FavouritesStore]: this is a browsing aid, not business
/// data, so it lives in `SharedPreferences` rather than Firestore and needs no
/// sign-in. The list is capped at [maxEntries] so it cannot grow without bound.
class RecentlyViewedStore extends ChangeNotifier {
  RecentlyViewedStore({SharedPreferences? prefs}) : _prefs = prefs;

  static const String _key = 'recently_viewed_car_ids';

  /// How many listings to remember. Beyond this the oldest is dropped — a
  /// shopper does not scroll back past a handful of cars.
  static const int maxEntries = 12;

  SharedPreferences? _prefs;
  List<String> _ids = <String>[];
  bool _loaded = false;

  bool get isLoaded => _loaded;

  /// Ids, most recently viewed first.
  List<String> get ids => List<String>.unmodifiable(_ids);

  int get count => _ids.length;

  bool contains(String id) => _ids.contains(id);

  /// Loads the history from disk. Safe to call more than once.
  Future<void> load() async {
    if (_loaded) return;
    try {
      _prefs ??= await SharedPreferences.getInstance();
      _ids = List<String>.of(_prefs!.getStringList(_key) ?? const <String>[]);
    } catch (_) {
      // Storage unavailable (restricted web context): start empty rather than
      // breaking the home screen.
      _ids = <String>[];
    }
    _loaded = true;
    notifyListeners();
  }

  /// Records that [id] was opened, moving it to the front if already present.
  Future<void> record(String id) async {
    if (id.trim().isEmpty) return;
    _ids.remove(id);
    _ids.insert(0, id);
    if (_ids.length > maxEntries) {
      _ids = _ids.sublist(0, maxEntries);
    }
    notifyListeners();
    await _persist();
  }

  Future<void> clear() async {
    _ids = <String>[];
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      await _prefs!.setStringList(_key, _ids);
    } catch (_) {
      // Keep the in-memory state; the user just loses persistence.
    }
  }
}
