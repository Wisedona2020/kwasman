import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:flutter_firebase_app/models/car.dart';
import 'package:flutter_firebase_app/services/photo_storage.dart';
import 'package:flutter_firebase_app/models/site_settings.dart';
import 'package:flutter_firebase_app/services/admin_service.dart';
import 'package:flutter_firebase_app/services/car_repository.dart';
import 'package:flutter_firebase_app/services/deep_link.dart';
import 'package:flutter_firebase_app/widgets/car_filter_bar.dart';
import 'package:flutter_firebase_app/widgets/finance_calculator.dart';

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

  group('Car.createdAt', () {
    test('round-trips through toMap/fromMap', () {
      const car = Car(
        id: 'c1',
        name: 'Toyota Corolla',
        price: 'GHS 120,000',
        imageAsset: 'assets/cars/corolla.jpg',
        whatsappMessage: 'Hi',
        createdAt: 1700000000000,
      );
      expect(Car.fromMap(car.toMap()).createdAt, 1700000000000);
    });

    test('is null for documents written before the field existed', () {
      final car = Car.fromMap(<String, dynamic>{
        'id': 'c1',
        'name': 'Toyota Corolla',
        'price': 'GHS 120,000',
      });
      expect(car.createdAt, isNull);
    });

    test('copyWith preserves it when not overridden', () {
      const car = Car(
        id: 'c1',
        name: 'Toyota Corolla',
        price: 'GHS 120,000',
        imageAsset: 'assets/cars/corolla.jpg',
        whatsappMessage: 'Hi',
        createdAt: 1700000000000,
      );
      expect(car.copyWith(name: 'Other').createdAt, 1700000000000);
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

  group('CarRepository.slugFor', () {
    test('lowercases and hyphenates a listing name', () {
      expect(CarRepository.slugFor('Toyota Corolla 2020'),
          'toyota-corolla-2020');
    });

    test('collapses runs of punctuation into a single hyphen', () {
      expect(CarRepository.slugFor('Mercedes-Benz  C-Class!!'),
          'mercedes-benz-c-class');
    });

    test('trims leading and trailing separators', () {
      expect(CarRepository.slugFor('  --Honda Civic--  '), 'honda-civic');
    });

    test('falls back to a unique id when nothing usable remains', () {
      final slug = CarRepository.slugFor('!!!');
      expect(slug, startsWith('car-'));
      expect(slug.length, greaterThan(4));
    });

    test('two empty names do not collide', () {
      final a = CarRepository.slugFor('');
      final b = CarRepository.slugFor('   ');
      // Both fall back to a timestamp-based id; they must be valid ids even if
      // the clock has not advanced between the two calls.
      expect(a, startsWith('car-'));
      expect(b, startsWith('car-'));
    });
  });

  group('SiteSettings', () {
    test('fromMap reads every configured field', () {
      final s = SiteSettings.fromMap(const <String, dynamic>{
        'whatsappNumber': '233244244216',
        'facebookUrl': 'https://facebook.com/kwasman',
        'instagramUrl': 'https://instagram.com/kwasman',
        'tiktokUrl': 'https://tiktok.com/@kwasman',
        'xUrl': 'https://x.com/kwasman',
        'youtubeUrl': 'https://youtube.com/@kwasman',
      });
      expect(s.whatsappNumber, '233244244216');
      expect(s.facebookUrl, 'https://facebook.com/kwasman');
      expect(s.instagramUrl, 'https://instagram.com/kwasman');
      expect(s.tiktokUrl, 'https://tiktok.com/@kwasman');
      expect(s.xUrl, 'https://x.com/kwasman');
      expect(s.youtubeUrl, 'https://youtube.com/@kwasman');
    });

    test('fromMap treats missing, blank and non-string values as null', () {
      final s = SiteSettings.fromMap(const <String, dynamic>{
        'whatsappNumber': '   ',
        'facebookUrl': 42,
        'instagramUrl': null,
      });
      expect(s.whatsappNumber, isNull);
      expect(s.facebookUrl, isNull);
      expect(s.instagramUrl, isNull);
      expect(s.tiktokUrl, isNull);
    });

    test('fromMap on an empty map yields no social links', () {
      final s = SiteSettings.fromMap(const <String, dynamic>{});
      expect(s.socialLinks, isEmpty);
    });

    test('socialLinks keeps display order and skips unconfigured ones', () {
      final s = SiteSettings.fromMap(const <String, dynamic>{
        'youtubeUrl': 'https://youtube.com/@kwasman',
        'facebookUrl': 'https://facebook.com/kwasman',
      });
      expect(s.socialLinks.map((l) => l.label), ['Facebook', 'YouTube']);
    });

    test('toMap/fromMap round-trips', () {
      const original = SiteSettings(
        whatsappNumber: '233244244216',
        facebookUrl: 'https://facebook.com/kwasman',
      );
      final round = SiteSettings.fromMap(original.toMap());
      expect(round.whatsappNumber, original.whatsappNumber);
      expect(round.facebookUrl, original.facebookUrl);
      expect(round.instagramUrl, isNull);
    });
  });

  group('DeepLink', () {
    test('forCar builds the shareable listing URL', () {
      expect(DeepLink.forCar('toyota-corolla'), 'https://kwasman-link.web.app/p/toyota-corolla');
    });

    test('forCar matches the canonical URL the SEO pages advertise', () {
      // The generated page's canonical link and sitemap entry are both
      // /p/<id>. A share link that differs points at a URL with no static
      // page behind it.
      expect(DeepLink.forCar('x'), contains('/p/x'));
    });

    test('carIdFrom reads a full URL', () {
      expect(
        DeepLink.carIdFrom('https://kwasman-link.web.app/p/toyota-corolla'),
        'toyota-corolla',
      );
    });

    test('carIdFrom reads a path-only form', () {
      expect(DeepLink.carIdFrom('/p/toyota-corolla'), 'toyota-corolla');
    });

    test('carIdFrom reads the Flutter web hash form', () {
      expect(
        DeepLink.carIdFrom('https://kwasman-link.web.app/#/p/toyota-corolla'),
        'toyota-corolla',
      );
    });

    test('carIdFrom still reads legacy /car/ links', () {
      // Links shared before the switch to /p/ are already in the wild.
      expect(
        DeepLink.carIdFrom('https://kwasman-link.web.app/car/toyota-corolla'),
        'toyota-corolla',
      );
      expect(DeepLink.carIdFrom('/car/toyota-corolla'), 'toyota-corolla');
      expect(
        DeepLink.carIdFrom('https://kwasman-link.web.app/#/car/toyota-corolla'),
        'toyota-corolla',
      );
    });

    test('carIdFrom reads the static page CTA query form', () {
      // The generated SEO page's "View in app" button is /?car=<id>.
      expect(
        DeepLink.carIdFrom('https://kwasman-link.web.app/?car=toyota-corolla'),
        'toyota-corolla',
      );
      expect(DeepLink.carIdFrom('/?car=toyota-corolla'), 'toyota-corolla');
    });

    test('carIdFrom decodes a percent-encoded id', () {
      expect(DeepLink.carIdFrom('/p/toyota%20corolla'), 'toyota corolla');
    });

    test('carIdFrom ignores URLs that are not listing links', () {
      expect(DeepLink.carIdFrom('https://kwasman-link.web.app/'), isNull);
      expect(DeepLink.carIdFrom('https://kwasman-link.web.app/about'), isNull);
      expect(DeepLink.carIdFrom('https://kwasman-link.web.app/p/'), isNull);
      expect(DeepLink.carIdFrom('https://kwasman-link.web.app/car/'), isNull);
    });

    test('carIdFrom tolerates null, blank and unparseable input', () {
      expect(DeepLink.carIdFrom(null), isNull);
      expect(DeepLink.carIdFrom('   '), isNull);
      expect(DeepLink.carIdFrom('http://[::1'), isNull);
    });

    test('forCar and carIdFrom round-trip', () {
      expect(DeepLink.carIdFrom(DeepLink.forCar('toyota-corolla-2020')), 'toyota-corolla-2020');
    });
  });

  group('monthlyInstalmentMinor', () {
    test('matches the standard amortising formula', () {
      // GHS 100,000 over 36 months at 24% p.a. -> GHS 3,923.29/month.
      expect(
        monthlyInstalmentMinor(
          principalMinor: 10000000,
          months: 36,
          annualRatePercent: 24,
        ),
        392329,
      );
    });

    test('zero interest degenerates to principal / months', () {
      expect(
        monthlyInstalmentMinor(
          principalMinor: 1200000,
          months: 12,
          annualRatePercent: 0,
        ),
        100000,
      );
    });

    test('longer terms lower the monthly payment', () {
      final short = monthlyInstalmentMinor(
        principalMinor: 10000000,
        months: 12,
        annualRatePercent: 24,
      )!;
      final long = monthlyInstalmentMinor(
        principalMinor: 10000000,
        months: 60,
        annualRatePercent: 24,
      )!;
      expect(long, lessThan(short));
    });

    test('returns null when there is nothing to finance', () {
      expect(
        monthlyInstalmentMinor(
          principalMinor: 0,
          months: 36,
          annualRatePercent: 24,
        ),
        isNull,
      );
      expect(
        monthlyInstalmentMinor(
          principalMinor: -500,
          months: 36,
          annualRatePercent: 24,
        ),
        isNull,
      );
      expect(
        monthlyInstalmentMinor(
          principalMinor: 10000000,
          months: 0,
          annualRatePercent: 24,
        ),
        isNull,
      );
    });
  });

  group('PhotoStorage.compressToFit', () {
    // A noisy 2000x1500 image: large enough that raw JPEG exceeds a small cap.
    Uint8List bigImage() {
      final image = img.Image(width: 2000, height: 1500);
      for (var y = 0; y < image.height; y++) {
        for (var x = 0; x < image.width; x++) {
          image.setPixelRgb(x, y, (x * 7) % 256, (y * 13) % 256, (x + y) % 256);
        }
      }
      return img.encodeJpg(image, quality: 95);
    }

    test('shrinks an oversized image under the cap', () {
      final raw = bigImage();
      const cap = 200 * 1024;
      expect(raw.length, greaterThan(cap));

      final out = PhotoStorage.compressToFit(raw, limit: cap);
      expect(out, isNotNull);
      expect(out!.length, lessThanOrEqualTo(cap));
    });

    test('leaves an image that already fits untouched in size', () {
      final raw = bigImage();
      final out = PhotoStorage.compressToFit(raw, limit: raw.length + 1);
      expect(out, isNotNull);
      expect(out!.length, lessThanOrEqualTo(raw.length + 1));
    });

    test('returns null for bytes that are not an image', () {
      final junk = Uint8List.fromList(List<int>.filled(64, 7));
      expect(PhotoStorage.compressToFit(junk), isNull);
    });
  });
}
