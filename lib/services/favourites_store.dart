import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Remembers which listings a shopper saved, on-device.
///
/// Deliberately local rather than Firestore: favourites are a browsing aid,
/// not business data, and requiring a sign-in to save a car would kill the
/// feature. A [ValueNotifier] so any widget can rebuild on change without
/// threading callbacks through the tree.
class FavouritesStore extends ChangeNotifier {
  FavouritesStore({SharedPreferences? prefs}) : _prefs = prefs;

  static const String _key = 'favourite_car_ids';

  SharedPreferences? _prefs;
  Set<String> _ids = <String>{};
  bool _loaded = false;

  bool get isLoaded => _loaded;
  Set<String> get ids => Set<String>.unmodifiable(_ids);
  int get count => _ids.length;

  bool contains(String id) => _ids.contains(id);

  /// Loads saved ids from disk. Safe to call more than once.
  Future<void> load() async {
    if (_loaded) return;
    try {
      _prefs ??= await SharedPreferences.getInstance();
      _ids = (_prefs!.getStringList(_key) ?? const <String>[]).toSet();
    } catch (_) {
      // Storage unavailable (e.g. restricted web context): start empty rather
      // than breaking the home screen.
      _ids = <String>{};
    }
    _loaded = true;
    notifyListeners();
  }

  /// Adds or removes [id]. Returns true when the listing is now saved.
  Future<bool> toggle(String id) async {
    final nowSaved = !_ids.contains(id);
    if (nowSaved) {
      _ids.add(id);
    } else {
      _ids.remove(id);
    }
    notifyListeners();
    await _persist();
    return nowSaved;
  }

  Future<void> clear() async {
    _ids = <String>{};
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      await _prefs!.setStringList(_key, _ids.toList());
    } catch (_) {
      // Keep the in-memory state; the user just loses persistence.
    }
  }
}
