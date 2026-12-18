import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_firebase_app/models/car.dart';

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
  });
}
