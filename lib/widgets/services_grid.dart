import 'package:flutter/material.dart';

import '../data/sample_data.dart';
import '../services/whatsapp.dart';
import '../theme/app_theme.dart';

/// Two-column grid of service tiles.
class ServicesGrid extends StatelessWidget {
  const ServicesGrid({super.key, this.whatsappNumber});

  /// Admin-configured WhatsApp number; falls back to the built-in default.
  final String? whatsappNumber;

  /// Every tile opens WhatsApp in one tap with its pre-filled message.
  ///
  /// Rentals used to open a picker sheet first, which added a step between
  /// the tap and the chat. It now behaves like every other tile.
  Future<void> _onTap(
    BuildContext context,
    ({IconData icon, String label, String whatsappMessage}) s,
  ) async {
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
