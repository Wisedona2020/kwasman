import 'package:flutter/material.dart';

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

    return Image.asset(
      car.imageAsset,
      height: height,
      width: width,
      fit: fit,
      errorBuilder: (_, __, ___) => _placeholder(),
    );
  }

  Widget _placeholder() => Container(
        height: height,
        width: width,
        color: AppColors.background,
        alignment: Alignment.center,
        child: Icon(
          Icons.directions_car_outlined,
          color: AppColors.textFaint,
          size: iconSize,
        ),
      );
}
