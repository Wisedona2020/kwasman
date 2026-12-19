import 'package:flutter/material.dart';

import '../data/sample_data.dart';
import '../models/car.dart';
import '../services/favourites_store.dart';
import '../services/share_service.dart';
import '../services/whatsapp.dart';
import '../theme/app_theme.dart';
import 'action_button.dart';
import 'car_image.dart';

/// A single vehicle listing with "View Details" and WhatsApp actions.
class CarCard extends StatelessWidget {
  const CarCard({
    super.key,
    required this.car,
    this.favourites,
    this.whatsappNumber,
  });

  final Car car;

  /// When supplied, a heart button lets the shopper save this listing.
  final FavouritesStore? favourites;

  /// Admin-configured WhatsApp number; falls back to the built-in default.
  final String? whatsappNumber;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: CarImage(
                  car: car,
                  height: 140,
                  width: double.infinity,
                ),
              ),
              Positioned(
                top: 4,
                right: 4,
                child: Row(
                  children: [
                    _ShareButton(car: car, whatsappNumber: whatsappNumber),
                    if (favourites != null)
                      _FavouriteButton(
                        store: favourites!,
                        car: car,
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            car.name,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Price: ${car.price}',
            style: const TextStyle(color: AppColors.textMuted),
          ),
          const SizedBox(height: 6),
          ActionButton(
            label: 'View Details',
            color: AppColors.brand,
            icon: Icons.info_outline,
            onPressed: () => _showDetails(context),
          ),
          const SizedBox(height: 6),
          ActionButton(
            label: 'Chat on WhatsApp',
            color: AppColors.whatsapp,
            icon: Icons.chat_bubble_outline,
            onPressed: () => openWhatsApp(
              context,
              car.whatsappMessage,
              number: whatsappNumber,
              carId: car.id,
            ),
          ),
        ],
      ),
    );
  }

  void _showDetails(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          car.name,
          style: const TextStyle(color: AppColors.textPrimary),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _detailRow('Price', car.price),
              if (car.year != null) _detailRow('Year', '${car.year}'),
              _detailRow('Condition', car.condition),
              if (car.mileage != null) _detailRow('Mileage', car.mileage!),
              if (car.make != null) _detailRow('Make', car.make!),
              if (car.model != null) _detailRow('Model', car.model!),
              if (car.bodyType != null) _detailRow('Body', car.bodyType!),
              if (car.transmission != null)
                _detailRow('Gearbox', car.transmission!),
              if (car.fuel != null) _detailRow('Fuel', car.fuel!),
              const SizedBox(height: 12),
              const Text(
                'Contact ${BusinessInfo.phonePrimary} for full details.',
                style: TextStyle(color: AppColors.textMuted),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 84,
            child: Text(
              label,
              style: const TextStyle(color: AppColors.textMuted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(color: AppColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

/// Share button overlaid on the listing photo.
class _ShareButton extends StatelessWidget {
  const _ShareButton({required this.car, this.whatsappNumber});

  final Car car;
  final String? whatsappNumber;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Share ${car.name}',
      child: Material(
        color: Colors.black38,
        shape: const CircleBorder(),
        child: IconButton(
          iconSize: 20,
          visualDensity: VisualDensity.compact,
          tooltip: 'Share this car',
          icon: const Icon(Icons.share, color: Colors.white),
          onPressed: () => shareCar(context, car, number: whatsappNumber),
        ),
      ),
    );
  }
}

/// Heart toggle overlaid on the listing photo.
class _FavouriteButton extends StatelessWidget {
  const _FavouriteButton({required this.store, required this.car});

  final FavouritesStore store;
  final Car car;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final saved = store.contains(car.id);
        return Semantics(
          button: true,
          toggled: saved,
          label: saved
              ? 'Remove ${car.name} from saved'
              : 'Save ${car.name}',
          child: Material(
            color: Colors.black38,
            shape: const CircleBorder(),
            child: IconButton(
              iconSize: 20,
              visualDensity: VisualDensity.compact,
              tooltip: saved ? 'Remove from saved' : 'Save this car',
              icon: Icon(
                saved ? Icons.favorite : Icons.favorite_border,
                color: saved ? Colors.redAccent : Colors.white,
              ),
              onPressed: () async {
                final nowSaved = await store.toggle(car.id);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    duration: const Duration(seconds: 2),
                    content: Text(
                      nowSaved
                          ? 'Saved ${car.name}'
                          : 'Removed ${car.name} from saved',
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}
