import 'package:material_ui/material_ui.dart';

import '../models/car.dart';
import '../theme/app_theme.dart';

/// Renders a listing's photo, whether it is a bundled asset or a URL uploaded
/// to Firebase Storage. Both paths share the same placeholder so a missing
/// image never leaves a hole in the layout.
class CarImage extends StatelessWidget {
  const CarImage({
    super.key,
    required this.car,
    this.height,
    this.width,
    this.fit = BoxFit.cover,
    this.iconSize = 40,
  });

  final Car car;
  final double? height;
  final double? width;
  final BoxFit fit;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    if (car.hasRemoteImage) {
      return Image.network(
        car.imageAsset,
        height: height,
        width: width,
        fit: fit,
        // Decode at display size instead of full resolution. A 4000px phone
        // photo decoded into a 300px card wastes ~95% of the memory and CPU.
        // `width` is often `double.infinity` (fill the parent), which cannot
        // be used as a cache hint, so only finite widths are passed through.
        cacheWidth: (width != null && width!.isFinite)
            ? (width! * 2).round()
            : null,
        // Storage URLs are immutable per upload, so caching is safe.
        errorBuilder: (_, __, ___) => _placeholder(),
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return SizedBox(
            height: height,
            width: width,
            child: const Center(
              child: SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        },
      );
    }

    // No photo yet (a listing saved before a photo was picked). Skip
    // Image.asset entirely: an empty path throws inside the asset bundle
    // and logs a noisy error before errorBuilder can recover.
    if (car.imageAsset.isEmpty) return _placeholder();

    return Image.asset(
      car.imageAsset,
      height: height,
      width: width,
      fit: fit,
      errorBuilder: (_, __, ___) => _placeholder(),
    );
  }

  /// Shown when a listing has no photo, or the photo fails to load. A soft
  /// gradient plus a vehicle silhouette reads as "photo coming soon" rather
  /// than a broken image.
  Widget _placeholder() => Container(
        height: height,
        width: width,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.surface, AppColors.background],
          ),
        ),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.directions_car_outlined,
              color: AppColors.textFaint,
              size: iconSize,
            ),
            if (height != null && height! >= 110) ...[
              const SizedBox(height: 6),
              const Text(
                'Photo coming soon',
                style: TextStyle(
                  color: AppColors.textFaint,
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ),
      );
}
