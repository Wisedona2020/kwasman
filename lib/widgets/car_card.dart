import 'package:material_ui/material_ui.dart';

import '../models/car.dart';
import '../screens/car_detail_screen.dart';
import '../services/favourites_store.dart';
import '../services/recently_viewed_store.dart';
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
    this.recentlyViewed,
    this.similar = const <Car>[],
    this.similarFor,
  });

  final Car car;

  /// When supplied, a heart button lets the shopper save this listing.
  final FavouritesStore? favourites;

  /// Passed through to the detail screen so it can record the view.
  final RecentlyViewedStore? recentlyViewed;

  /// Suggestions shown at the bottom of the detail screen.
  final List<Car> similar;

  /// Recomputes suggestions for a listing opened from the detail screen, so a
  /// suggestion tapped there still gets suggestions of its own.
  final List<Car> Function(Car car)? similarFor;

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
                // 16:10 scales with the card width, so the photo keeps a
                // natural car-photo shape on every screen instead of being
                // cropped into a fixed-height strip.
                child: AspectRatio(
                  aspectRatio: 16 / 10,
                  child: CarImage(
                    car: car,
                    width: double.infinity,
                  ),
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

  /// Opens the full listing page. A dialog could not hold a photo gallery or
  /// a sticky action bar, so details moved to their own screen.
  void _showDetails(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CarDetailScreen(
          car: car,
          favourites: favourites,
          recentlyViewed: recentlyViewed,
          whatsappNumber: whatsappNumber,
          similar: similar,
          similarFor: similarFor,
        ),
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
          onPressed: () =>
              shareCarChooser(context, car, number: whatsappNumber),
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
