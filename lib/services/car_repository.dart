import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../data/sample_data.dart';
import '../models/car.dart';

/// CRUD store for vehicle listings.
///
/// Backed by Firestore when available. If Firestore cannot be reached (rules
/// not configured, offline, emulator down) the repository falls back to an
/// in-memory list seeded with [sampleCars] so the app stays usable. The
/// [usingFallback] flag lets the admin UI warn that edits are not persisted.
class CarRepository extends ChangeNotifier {
  CarRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  static const String collection = 'cars';

  /// How many listings one page holds. Firestore bills one read per document
  /// returned, so an unbounded `snapshots()` on the whole collection costs a
  /// read for every car on every app open. Paging caps that at [pageSize].
  static const int pageSize = 20;

  final FirebaseFirestore _firestore;

  /// In-memory mirror used when Firestore is unavailable.
  final List<Car> _memory = List<Car>.of(sampleCars);

  bool _fallback = false;

  /// True when the last operation could not reach Firestore and the app is
  /// serving the in-memory [sampleCars] mirror instead. The admin UI watches
  /// this to warn that edits will not be saved.
  bool get usingFallback => _fallback;

  /// Sets [_fallback] and notifies listeners only when it actually changes,
  /// so a stream that keeps erroring does not rebuild the UI on every event.
  void _setFallback(bool value) {
    if (_fallback == value) return;
    _fallback = value;
    notifyListeners();
  }

  CollectionReference<Map<String, dynamic>> get _col =>
      _firestore.collection(collection);

  /// Cached first-page stream.
  ///
  /// Building a new `snapshots()` stream on every widget rebuild tears down and
  /// re-establishes the Firestore listener, which re-reads every document. The
  /// stream is created once and reused for the life of the repository.
  Stream<List<Car>>? _carsStream;

  /// Live list of the first [pageSize] listings, newest write wins.
  ///
  /// Bounded by [pageSize] so a shopper opening the app pays for at most that
  /// many reads instead of the whole collection. Use [fetchMoreCars] to page.
  Stream<List<Car>> watchCars() {
    return _carsStream ??= _col
        .orderBy('name')
        .limit(pageSize)
        .snapshots()
        .map((snap) {
          _setFallback(false);
          final cars = snap.docs.map((d) {
            final data = d.data();
            // Trust the document id over a stale `id` field.
            return Car.fromMap({...data, 'id': d.id});
          }).toList();
          cars.sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
          return cars;
        })
        .transform(
          StreamTransformer<List<Car>, List<Car>>.fromHandlers(
            handleError: (Object e, StackTrace s, EventSink<List<Car>> sink) {
              _setFallback(true);
              sink.add(List<Car>.unmodifiable(_memory));
            },
          ),
        );
  }

  /// Fetches the next page of listings after [afterName] (the last name from
  /// the previous page). Returns an empty list when there is nothing left.
  ///
  /// One-shot `.get()` rather than a stream: paging is a deliberate user
  /// action, so there is no reason to keep a listener open for it.
  Future<List<Car>> fetchMoreCars({required String afterName}) async {
    try {
      final snap = await _col
          .orderBy('name')
          .startAfter([afterName])
          .limit(pageSize)
          .get();
      _setFallback(false);
      final cars = snap.docs
          .map((d) => Car.fromMap({...d.data(), 'id': d.id}))
          .toList();
      cars.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return cars;
    } catch (_) {
      _setFallback(true);
      return const <Car>[];
    }
  }

  Future<List<Car>> fetchCars() async {
    try {
      final snap = await _col.orderBy('name').limit(pageSize).get();
      _setFallback(false);
      final cars = snap.docs
          .map((d) => Car.fromMap({...d.data(), 'id': d.id}))
          .toList();
      cars.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return cars;
    } catch (_) {
      _setFallback(true);
      return List<Car>.unmodifiable(_memory);
    }
  }

  Future<void> addCar(Car car) async {
    try {
      await _col.doc(car.id).set(car.toMap());
      _setFallback(false);
      _invalidate();
    } catch (_) {
      _setFallback(true);
      _memory.add(car);
    }
  }

  Future<void> updateCar(Car car) async {
    try {
      await _col.doc(car.id).set(car.toMap(), SetOptions(merge: true));
      _setFallback(false);
      _invalidate();
    } catch (_) {
      _setFallback(true);
      final i = _memory.indexWhere((c) => c.id == car.id);
      if (i >= 0) _memory[i] = car;
    }
  }

  Future<void> deleteCar(String id) async {
    try {
      await _col.doc(id).delete();
      _setFallback(false);
      _invalidate();
    } catch (_) {
      _setFallback(true);
      _memory.removeWhere((c) => c.id == id);
    }
  }

  /// Drops the cached stream so the next [watchCars] call re-subscribes and
  /// picks up a write the admin just made.
  void _invalidate() => _carsStream = null;

  /// Builds a URL-safe document id from a listing name, e.g.
  /// "Toyota Corolla 2020" -> "toyota-corolla-2020".
  static String slugFor(String name) {
    final slug = name
        .toLowerCase()
        .trim()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return slug.isEmpty ? 'car-${DateTime.now().millisecondsSinceEpoch}' : slug;
  }
}
