import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_firebase_app/models/car.dart';
import 'package:flutter_firebase_app/services/admin_service.dart';
import 'package:flutter_firebase_app/widgets/car_filter_bar.dart';

void main() {
  group('Car', () {
    const car = Car(
      id: 'c1',
      name: 'Toyota Corolla',
      price: 'KES 1,200,000',
      imageAsset: 'assets/cars/corolla.jpg',
      whatsappMessage: 'Hi, I am interested in the Toyota Corolla',
      year: 2018,
      condition: 'Used',
      mileage: '80,000 km',
    );

    test('matches on name, case-insensitively', () {
      expect(car.matches('corolla'), isTrue);
      expect(car.matches('TOYOTA'), isTrue);
    });

    test('matches on year and condition', () {
      expect(car.matches('2018'), isTrue);
      expect(car.matches('used'), isTrue);
    });

    test('requires every whitespace-separated term to match', () {
      expect(car.matches('toyota 2018'), isTrue);
      expect(car.matches('toyota 2020'), isFalse);
    });

    test('empty query matches everything', () {
      expect(car.matches(''), isTrue);
      expect(car.matches('   '), isTrue);
    });

    test('toMap/fromMap round-trips', () {
      final round = Car.fromMap(car.toMap());
      expect(round.id, car.id);
      expect(round.name, car.name);
      expect(round.price, car.price);
      expect(round.year, car.year);
      expect(round.condition, car.condition);
      expect(round.mileage, car.mileage);
    });

    test('fromMap tolerates missing fields', () {
      final empty = Car.fromMap(const {});
      expect(empty.id, '');
      expect(empty.name, '');
      expect(empty.condition, 'Used');
      expect(empty.year, isNull);
    });

    test('matches tolerates a one-character typo', () {
      expect(car.matches('corola'), isTrue); // missing letter
      expect(car.matches('corrolla'), isTrue); // extra letter
      expect(car.matches('corolal'), isTrue); // transposition
      expect(car.matches('korolla'), isTrue); // substitution
    });

    test('short terms are not fuzzy-matched', () {
      // Under 4 characters only exact substrings count, so "cor" still works
      // but a typo like "cir" does not.
      expect(car.matches('cor'), isTrue);
      expect(car.matches('cir'), isFalse);
    });

    test('matches structured attributes', () {
      const detailed = Car(
        id: 'c2',
        name: 'Toyota Corolla',
        price: 'GHS 120,000',
        imageAsset: '',
        whatsappMessage: '',
        make: 'Toyota',
        model: 'Corolla',
        bodyType: 'Sedan',
        transmission: 'Automatic',
        fuel: 'Petrol',
      );
      expect(detailed.matches('sedan'), isTrue);
      expect(detailed.matches('automatic'), isTrue);
      expect(detailed.matches('petrol'), isTrue);
    });

    test('parsePriceMinor reads a display price', () {
      expect(Car.parsePriceMinor('GHS 120,000'), 12000000);
      expect(Car.parsePriceMinor('120000'), 12000000);
      expect(Car.parsePriceMinor('GHS 12,500.50'), 1250050);
    });

    test('parsePriceMinor returns null when there is no number', () {
      expect(Car.parsePriceMinor('Call us'), isNull);
      expect(Car.parsePriceMinor(''), isNull);
    });

    test('formatPriceMinor is the inverse of parsePriceMinor', () {
      expect(Car.formatPriceMinor(12000000), 'GHS 120,000');
      expect(Car.formatPriceMinor(10000000), 'GHS 100,000');
      expect(Car.formatPriceMinor(100000000), 'GHS 1,000,000');
      expect(Car.formatPriceMinor(123456), 'GHS 1,234.56');
      // Whole cedi amounts drop the decimals, matching how listings are typed.
      expect(Car.formatPriceMinor(99900), 'GHS 999');
      expect(Car.formatPriceMinor(0), 'GHS 0');
      // Null means "no numeric price" — callers fall back to the display string.
      expect(Car.formatPriceMinor(null), '');
    });

    test('formatPriceMinor round-trips a parsed display price', () {
      // Only display-formatted prices round-trip. A bare digit string like
      // '120000' parses fine but formats back as 'GHS 120,000'.
      for (final raw in ['GHS 120,000', 'GHS 12,500.50']) {
        expect(Car.formatPriceMinor(Car.parsePriceMinor(raw)), raw);
      }
      expect(Car.formatPriceMinor(Car.parsePriceMinor('120000')), 'GHS 120,000');
    });

    test('fromMap derives priceMinor for legacy documents', () {
      final legacy = Car.fromMap(const {
        'id': 'c3',
        'name': 'Honda Civic',
        'price': 'GHS 90,000',
      });
      expect(legacy.priceMinor, 9000000);
    });
  });

  group('PriceBand', () {
    test('accepts prices inside the band', () {
      expect(PriceBand.under100k.accepts(5000000), isTrue);
      expect(PriceBand.under100k.accepts(10000000), isFalse); // exclusive max
      expect(PriceBand.from100kTo250k.accepts(10000000), isTrue);
      expect(PriceBand.from100kTo250k.accepts(25000000), isFalse);
      expect(PriceBand.over500k.accepts(50000000), isTrue);
    });

    test('never hides a listing with no parseable price', () {
      expect(PriceBand.under100k.accepts(null), isTrue);
      expect(PriceBand.over500k.accepts(null), isTrue);
    });
  });

  group('AdminService', () {
    test('rejects a signed-out user', () {
      expect(const AdminService().isAdmin(null), isFalse);
    });

    test('allowlist is not left as a placeholder', () {
      expect(AdminService.isUnconfigured, isFalse);
    });
  });
}
