import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../data/sample_data.dart';
import '../services/whatsapp.dart';
import '../theme/app_theme.dart';

/// A tappable map preview for the business location.
///
/// On web this embeds the official Google Maps embed (no API key required for
/// the `output=embed` endpoint). On mobile it renders a lightweight static
/// card, because embedding a web view would pull in a heavy dependency; the
/// whole card is tappable and opens the Maps app via [openBusinessLocation].
class LocationMap extends StatelessWidget {
  const LocationMap({super.key, this.height = 180});

  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Material(
        color: AppColors.surface,
        child: InkWell(
          onTap: () => openBusinessLocation(context),
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (kIsWeb)
                  Image.network(
                    BusinessInfo.mapsEmbedUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const _MapFallback(),
                    loadingBuilder: (context, child, progress) =>
                        progress == null ? child : const _MapFallback(),
                  )
                else
                  const _MapFallback(),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    color: const Color(0x8C000000),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.location_on,
                          color: Colors.white,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            BusinessInfo.address,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.open_in_new,
                          color: Colors.white,
                          size: 16,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MapFallback extends StatelessWidget {
  const _MapFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0x14F97316),
      alignment: Alignment.center,
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.map_outlined, size: 40, color: AppColors.brand),
          SizedBox(height: 8),
          Text(
            'Tap to open in Google Maps',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
