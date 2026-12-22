import 'package:flutter/material.dart';

import '../data/sample_data.dart';
import '../models/car.dart';
import '../services/whatsapp.dart';
import '../theme/app_theme.dart';
import 'rentals_sheet.dart';

/// Two-column grid of service tiles.
class ServicesGrid extends StatelessWidget {
  const ServicesGrid({super.key, this.whatsappNumber, this.cars = const []});

  /// Admin-configured WhatsApp number; falls back to the built-in default.
  final String? whatsappNumber;

  /// All known listings. Used by the Rentals tile to show the cars that are
  /// actually marked for rent instead of sending a generic message.
  final List<Car> cars;

  /// Rentals opens a picker of the cars actually marked for rent, so the
  /// WhatsApp chat opens naming the vehicle. Every other tile keeps the
  /// generic pre-filled message.
  Future<void> _onTap(
    BuildContext context,
    ({IconData icon, String label, String whatsappMessage}) s,
  ) async {
    if (s.label == 'Rentals') {
      final chosen = await showRentalsSheet(
        context,
        cars: cars,
        whatsappNumber: whatsappNumber,
      );
      if (chosen == null) return;
      if (!context.mounted) return;
      await openWhatsApp(
        context,
        'Hello Kwasman Links Ventures, I want to rent ${chosen.name}.',
        number: whatsappNumber,
      );
      return;
    }
    await openWhatsApp(context, s.whatsappMessage, number: whatsappNumber);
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
