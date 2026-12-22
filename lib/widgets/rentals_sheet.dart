import 'package:flutter/material.dart';

import '../models/car.dart';
import '../services/whatsapp.dart';
import '../theme/app_theme.dart';
import 'car_image.dart';

/// Bottom sheet listing the cars actually marked "for rent".
///
/// The Rentals service tile used to open WhatsApp with a generic
/// "I want to rent a car" message, which left the shopper to describe what
/// they wanted in their own words. Instead we show the rentable fleet and let
/// them tap the one they mean, so the chat opens already naming the vehicle.
///
/// Returns the chosen [Car], or null if the sheet was dismissed.
Future<Car?> showRentalsSheet(
  BuildContext context, {
  required List<Car> cars,
  String? whatsappNumber,
}) {
  return showModalBottomSheet<Car>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (context) => _RentalsSheet(
      cars: cars,
      whatsappNumber: whatsappNumber,
    ),
  );
}

class _RentalsSheet extends StatelessWidget {
  const _RentalsSheet({required this.cars, this.whatsappNumber});

  final List<Car> cars;
  final String? whatsappNumber;

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.paddingOf(context);
    // Sold cars are not rentable, so they never appear here.
    final rentable = cars.where((c) => c.forRent && !c.sold).toList();

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: insets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.textMuted.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Row(
                children: [
                  const Icon(Icons.directions_car_outlined,
                      color: AppColors.brand, size: 22),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Cars for Rent',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            if (rentable.isEmpty)
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Text(
                  'No cars are listed for rent right now. Tap below to ask us '
                  'what is available.',
                  style: TextStyle(color: AppColors.textMuted),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                  itemCount: rentable.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) =>
                      _RentalTile(car: rentable[i]),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => openWhatsApp(
                    context,
                    'Hello Kwasman Links Ventures, I want to rent a car.',
                    number: whatsappNumber,
                  ),
                  icon: const Icon(Icons.chat_outlined, size: 18),
                  label: const Text('Ask about rentals on WhatsApp'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RentalTile extends StatelessWidget {
  const _RentalTile({required this.car});

  final Car car;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Rent ${car.name}. Chat on WhatsApp.',
      child: Material(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => Navigator.of(context).pop(car),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 64,
                    height: 48,
                    child: CarImage(car: car),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        car.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        car.price,
                        style: const TextStyle(
                          color: AppColors.brand,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chat_outlined,
                    color: AppColors.brand, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
