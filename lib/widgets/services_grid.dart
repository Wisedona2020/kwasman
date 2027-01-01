import 'package:material_ui/material_ui.dart';

import '../data/sample_data.dart';
import '../models/car.dart';
import '../services/whatsapp.dart';
import '../theme/app_theme.dart';

/// Two-column grid of service tiles.
class ServicesGrid extends StatelessWidget {
  const ServicesGrid({super.key, this.whatsappNumber, this.cars = const <Car>[]});

  /// Admin-configured WhatsApp number; falls back to the built-in default.
  final String? whatsappNumber;

  /// Every listing currently loaded, used by the Rentals tile to offer the
  /// cars actually marked "for rent".
  final List<Car> cars;

  /// Label of the one tile that opens a car picker instead of going straight
  /// to WhatsApp.
  static const String _rentalsLabel = 'Rentals';

  /// Opens WhatsApp with the tile's pre-filled message.
  ///
  /// The Rentals tile is the exception: it first shows the cars marked for
  /// rent so the customer can pick the exact vehicle, and the chat opens
  /// pre-filled with that car's name so the admin knows what is wanted.
  Future<void> _onTap(
    BuildContext context,
    ({IconData icon, String label, String whatsappMessage}) s,
  ) async {
    if (s.label == _rentalsLabel) {
      await _openRentals(context, s.whatsappMessage);
      return;
    }
    await openWhatsApp(context, s.whatsappMessage, number: whatsappNumber);
  }

  /// Shows the rentable cars and opens WhatsApp for the one picked.
  Future<void> _openRentals(BuildContext context, String fallbackMessage) async {
    final rentable = cars
        .where((c) => c.forRent && !c.sold)
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    if (rentable.isEmpty) {
      // Nothing marked for rent yet — keep the generic enquiry so the tile
      // never dead-ends.
      await openWhatsApp(context, fallbackMessage, number: whatsappNumber);
      return;
    }

    final picked = await showModalBottomSheet<Car>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Choose a car to rent',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: 8),
                itemCount: rentable.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final car = rentable[i];
                  return ListTile(
                    leading: const Icon(
                      Icons.directions_car_outlined,
                      color: AppColors.brand,
                    ),
                    title: Text(car.name),
                    subtitle: car.price.trim().isEmpty
                        ? null
                        : Text(car.price),
                    trailing: const Icon(Icons.chat_outlined, size: 20),
                    onTap: () => Navigator.of(sheetContext).pop(car),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );

    if (picked == null) return;
    if (!context.mounted) return;

    await openWhatsApp(
      context,
      'Hello ${BusinessInfo.name}, I want to rent this car: '
      '${picked.name}${picked.price.trim().isEmpty ? '' : ' (${picked.price})'}.',
      number: whatsappNumber,
      carId: picked.id,
    );
  }

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: services.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        // Fixed height avoids the overflow that childAspectRatio causes on
        // narrow screens or with large text scaling.
        mainAxisExtent: 76,
      ),
      itemBuilder: (context, i) {
        final s = services[i];
        return Semantics(
          button: true,
          label: '${s.label}. Chat on WhatsApp.',
          child: Material(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _onTap(context, s),
              child: Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(s.icon, size: 22, color: AppColors.brand),
                    const SizedBox(height: 4),
                    Text(
                      s.label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
