import 'package:material_ui/material_ui.dart';

import '../models/car.dart';
import '../services/favourites_store.dart';
import '../services/recently_viewed_store.dart';
import '../services/share_service.dart';
import '../services/whatsapp.dart';
import '../widgets/finance_calculator.dart';
import '../theme/app_theme.dart';
import '../widgets/action_button.dart';
import '../widgets/car_card.dart';
import '../widgets/car_image.dart';

/// Full-page view of one listing: photo gallery, spec table, and a sticky
/// "Chat on WhatsApp" bar.
///
/// Tapping a card used to jump straight to WhatsApp, which asked a shopper to
/// commit before they could see the mileage or the other photos. This screen
/// is the evaluation step in between.
class CarDetailScreen extends StatefulWidget {
  const CarDetailScreen({
    super.key,
    required this.car,
    this.favourites,
    this.recentlyViewed,
    this.whatsappNumber,
    this.similar = const <Car>[],
    this.similarFor,
  });

  final Car car;
  final FavouritesStore? favourites;
  final RecentlyViewedStore? recentlyViewed;
  final String? whatsappNumber;

  /// Other listings to suggest at the bottom, usually same make or body type.
  final List<Car> similar;

  /// Recomputes the suggestions for a listing opened from this screen, so a
  /// suggestion tapped here still gets suggestions of its own instead of
  /// landing on a dead end.
  final List<Car> Function(Car car)? similarFor;

  @override
  State<CarDetailScreen> createState() => _CarDetailScreenState();
}

class _CarDetailScreenState extends State<CarDetailScreen> {
  final PageController _pageController = PageController();
  int _page = 0;

  @override
  void initState() {
    super.initState();
    // Record the view once, after the first frame, so opening a listing from
    // the "recently viewed" row does not reorder that row mid-build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.recentlyViewed?.record(widget.car.id);
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final car = widget.car;
    final images = car.allImages;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(car.name, overflow: TextOverflow.ellipsis),
        actions: [
          Semantics(
            button: true,
            label: 'Share ${car.name}',
            child: IconButton(
              tooltip: 'Share this listing',
              icon: const Icon(Icons.share),
              onPressed: () =>
                  shareCarChooser(context, car, number: widget.whatsappNumber),
            ),
          ),
          if (widget.favourites != null)
            _FavouriteAction(store: widget.favourites!, car: car),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          _gallery(car, images),
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 15, 15, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  car.name,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  car.price,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: AppColors.brand,
                  ),
                ),
                if (car.sold) ...[
                  const SizedBox(height: 8),
                  const _SoldBadge(),
                ],
                const SizedBox(height: 16),
                _specTable(car),
                if (!car.sold &&
                    car.category == kDefaultCategory &&
                    (car.priceMinor ?? 0) > 0) ...[
                  const SizedBox(height: 16),
                  FinanceCalculator(priceMinor: car.priceMinor),
                ],
                if (widget.similar.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  const Text(
                    'Similar listings',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final other in widget.similar)
                    CarCard(
                      car: other,
                      favourites: widget.favourites,
                      recentlyViewed: widget.recentlyViewed,
                      whatsappNumber: widget.whatsappNumber,
                      similar: widget.similarFor?.call(other) ?? const <Car>[],
                    ),
                ],
                const SizedBox(height: 90),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: _stickyBar(car),
    );
  }

  /// Swipeable photo gallery. A single photo renders without the page
  /// indicator, and a listing with no photos falls back to [CarImage]'s
  /// placeholder so the layout never collapses.
  Widget _gallery(Car car, List<String> images) {
    if (images.length <= 1) {
      return AspectRatio(
        aspectRatio: 16 / 10,
        child: CarImage(car: car, width: double.infinity),
      );
    }
    return AspectRatio(
      aspectRatio: 16 / 10,
      child: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: images.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (context, i) => CarImage(
              car: car.copyWith(imageAsset: images[i], imageAssets: const []),
              width: double.infinity,
            ),
          ),
          Positioned(
            bottom: 10,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < images.length; i++)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    height: 7,
                    width: i == _page ? 18 : 7,
                    decoration: BoxDecoration(
                      color: i == _page ? AppColors.brand : Colors.white54,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _specTable(Car car) {
    // Vehicle attributes are only meaningful for the Cars section; a perfume
    // with a stray mileage value should not show a "Mileage" row.
    final isCar = car.category == kDefaultCategory;
    final rows = <MapEntry<String, String>>[
      MapEntry('Category', car.category),
      if (isCar && car.make != null) MapEntry('Make', car.make!),
      if (isCar && car.model != null) MapEntry('Model', car.model!),
      if (isCar && car.year != null) MapEntry('Year', '${car.year}'),
      MapEntry('Condition', car.condition),
      if (isCar && car.mileage != null) MapEntry('Mileage', car.mileage!),
      if (isCar && car.bodyType != null) MapEntry('Body type', car.bodyType!),
      if (isCar && car.transmission != null)
        MapEntry('Transmission', car.transmission!),
      if (isCar && car.fuel != null) MapEntry('Fuel', car.fuel!),
    ];

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Column(
        children: [
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 110,
                    child: Text(
                      row.key,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      row.value,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// Pinned to the bottom so the primary action is always reachable, however
  /// far the shopper has scrolled.
  Widget _stickyBar(Car car) {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(15, 10, 15, 10),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: Colors.white12)),
        ),
        child: ActionButton(
          label: car.sold ? 'Ask about similar cars' : 'Chat on WhatsApp',
          color: AppColors.whatsapp,
          icon: Icons.chat_bubble_outline,
          onPressed: () => openWhatsApp(
            context,
            car.whatsappMessage,
            number: widget.whatsappNumber,
            carId: car.id,
          ),
        ),
      ),
    );
  }
}

class _SoldBadge extends StatelessWidget {
  const _SoldBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.redAccent.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.5)),
      ),
      child: const Text(
        'SOLD',
        style: TextStyle(
          color: Colors.redAccent,
          fontSize: 12,
          fontWeight: FontWeight.bold,
          letterSpacing: 1,
        ),
      ),
    );
  }
}

/// Heart toggle in the app bar.
class _FavouriteAction extends StatelessWidget {
  const _FavouriteAction({required this.store, required this.car});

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
          child: IconButton(
            tooltip: saved ? 'Remove from saved' : 'Save this listing',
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
        );
      },
    );
  }
}
