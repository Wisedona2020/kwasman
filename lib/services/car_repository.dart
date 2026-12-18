import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../data/sample_data.dart';
import '../models/car.dart';

/// CRUD store for vehicle listings.
///
/// Backed by Firestore when available. If Firestore cannot be reached (rules
/// not configured, offline, emulator down) the repository falls back to an
/// in-memory list seeded with [sampleCars] so the app stays usable. The
/// [usingFallback] flag lets the admin UI warn that edits are not persisted.
class CarRepository {
  CarRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  static const String collection = 'cars';

  final FirebaseFirestore _firestore;

  /// In-memory mirror used when Firestore is unavailable.
  final List<Car> _memory = List<Car>.of(sampleCars);

  bool _fallback = false;
  bool get usingFallback => _fallback;

  CollectionReference<Map<String, dynamic>> get _col =>
      _firestore.collection(collection);

  /// Live list of listings, newest write wins.
  Stream<List<Car>> watchCars() {
    return _col.snapshots().map((snap) {
      _fallback = false;
      final cars = snap.docs.map((d) {
        final data = d.data();
        // Trust the document id over a stale `id` field.
        return Car.fromMap({...data, 'id': d.id});
      }).toList();
      cars.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return cars;
    }).transform(
      StreamTransformer<List<Car>, List<Car>>.fromHandlers(
        handleError: (Object e, StackTrace s, EventSink<List<Car>> sink) {
          _fallback = true;
          sink.add(List<Car>.unmodifiable(_memory));
        },
      ),
    );
  }

  Future<List<Car>> fetchCars() async {
    try {
      final snap = await _col.get();
      _fallback = false;
      final cars = snap.docs
          .map((d) => Car.fromMap({...d.data(), 'id': d.id}))
          .toList();
      cars.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return cars;
    } catch (_) {
      _fallback = true;
      return List<Car>.unmodifiable(_memory);
    }
  }

  Future<void> addCar(Car car) async {
    try {
      await _col.doc(car.id).set(car.toMap());
      _fallback = false;
    } catch (_) {
      _fallback = true;
      _memory.add(car);
    }
  }

  Future<void> updateCar(Car car) async {
    try {
      await _col.doc(car.id).set(car.toMap(), SetOptions(merge: true));
      _fallback = false;
    } catch (_) {
      _fallback = true;
      final i = _memory.indexWhere((c) => c.id == car.id);
      if (i >= 0) _memory[i] = car;
    }
  }

  Future<void> deleteCar(String id) async {
    try {
      await _col.doc(id).delete();
      _fallback = false;
    } catch (_) {
      _fallback = true;
      _memory.removeWhere((c) => c.id == id);
    }
  }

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
