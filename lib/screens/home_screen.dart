import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart' hide Banner;

import '../data/sample_data.dart';
import '../models/car.dart';
import '../services/admin_service.dart';
import '../services/auth_service.dart';
import '../models/site_settings.dart';
import '../models/banner.dart';
import '../services/banner_repository.dart';
import '../services/car_repository.dart';
import '../services/deep_link.dart';
import '../services/favourites_store.dart';
import '../services/recently_viewed_store.dart';
import '../services/settings_repository.dart';
import '../services/whatsapp.dart';
import '../theme/app_theme.dart';
import '../widgets/account_button.dart';
import '../widgets/action_button.dart';
import '../widgets/banner_carousel.dart';
import '../widgets/car_card.dart';
import '../widgets/car_image.dart';
import '../widgets/car_filter_bar.dart';
import '../widgets/fade_slide_in.dart';
import '../widgets/location_map.dart';
import '../widgets/shimmer.dart';
import '../widgets/services_grid.dart';
import '../widgets/social_links.dart';
import 'admin_dashboard.dart';
import 'car_detail_screen.dart';

/// Maximum number of slides in the hero carousel. Kept small so the page
/// indicator dots stay readable and the loop feels snappy.
const int _carouselMax = 6;

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final AuthService _authService = AuthService();
  final CarRepository _repository = CarRepository();
  final BannerRepository _bannerRepository = BannerRepository();
  final SettingsRepository _settingsRepository = SettingsRepository();
  final AdminService _adminService = const AdminService();
  final FavouritesStore _favourites = FavouritesStore();
  final RecentlyViewedStore _recentlyViewed = RecentlyViewedStore();
  String _query = '';
  CarSort _sort = CarSort.newest;
  String? _condition;

  /// Anchor for the listings section, so tapping a category button can scroll
  /// the shopper down to the results it just filtered.
  final GlobalKey _listingsKey = GlobalKey();

  /// Selected shop section, or null for "All".
  String? _category;
  PriceBand? _priceBand;
  bool _savedOnly = false;

  /// Streams are created once here, not inside `build`. Rebuilding a
  /// `StreamBuilder` with a fresh stream tears down and re-establishes the
  /// Firestore listener, re-reading every document on each rebuild.
  late final Stream<SiteSettings> _settingsStream =
      _settingsRepository.watchSettings();
  late final Stream<List<Car>> _carsStream = _repository.watchCars();

  /// Admin-authored carousel slides. Empty (or erroring) means the carousel
  /// falls back to slides derived from listings, so an unconfigured shop
  /// still has a working hero.
  late final Stream<List<Banner>> _bannersStream =
      _bannerRepository.watchActiveBanners();

  /// Extra pages loaded on demand via "Load more".
  final List<Car> _moreCars = <Car>[];
  bool _loadingMore = false;
  bool _noMoreCars = false;

  /// Subscription to links that arrive while the app is already running.
  StreamSubscription<String>? _linkSub;

  /// Latest settings seen by the stream, so a deep link opened before the
  /// first build still gets the configured WhatsApp number.
  String? _whatsappNumber;

  @override
  void initState() {
    super.initState();
    _favourites.load();
    _recentlyViewed.load();
    _listenForDeepLinks();
  }

  @override
  void dispose() {
    _linkSub?.cancel();
    _searchController.dispose();
    _favourites.dispose();
    _recentlyViewed.dispose();
    super.dispose();
  }

  /// Opens the listing a shared link points at, on cold start and on every
  /// link tapped afterwards.
  ///
  /// The listing is looked up by id once the first page has loaded, so a link
  /// to a car that is not on page one still resolves — [CarRepository.fetchCars]
  /// is the fallback when the live stream has not delivered it yet.
  void _listenForDeepLinks() {
    DeepLink.initialCarId().then((id) {
      if (id != null) _openCarById(id);
    });
    _linkSub = DeepLink.carIdStream().listen(_openCarById);
  }

  Future<void> _openCarById(String id) async {
    if (!mounted) return;
    var pool = _moreCars.isEmpty ? await _repository.fetchCars() : _moreCars;
    if (!mounted) return;
    final match = pool.where((c) => c.id == id).firstOrNull;
    if (match == null) {
      // The link may point at a listing outside the loaded page; ask the
      // repository for the whole set before giving up.
      pool = await _repository.fetchCars();
      if (!mounted) return;
    }
    final car = pool.where((c) => c.id == id).firstOrNull;
    if (car == null) {
      _toast('That listing is no longer available.');
      return;
    }
    _openCar(car, pool);
  }

  /// Pushes the detail screen for [car], suggesting others from [pool].
  /// Opens the listing a banner links to. Banners without a link (or whose
  /// listing has since been deleted) are inert rather than an error.
  void _openBanner(Banner banner, List<Car> pool) {
    final id = banner.linkCarId;
    if (id == null || id.isEmpty) return;
    for (final car in pool) {
      if (car.id == id) {
        _openCar(car, pool);
        return;
      }
    }
  }

  void _openCar(Car car, List<Car> pool) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CarDetailScreen(
          car: car,
          favourites: _favourites,
          recentlyViewed: _recentlyViewed,
          whatsappNumber: _whatsappNumber,
          similar: _similarTo(car, pool),
          // Tapping a suggestion inside the detail screen pushes another
          // detail screen; without the pool it could not suggest anything.
          similarFor: (c) => _similarTo(c, pool),
        ),
      ),
    );
  }

  /// Picks listings for the hero carousel, interleaved across categories so
  /// the slideshow shows the breadth of the shop instead of four cars in a
  /// row. Sold listings are skipped, and the result is capped so the dots
  /// stay readable.
  List<Car> _carouselListings(List<Car> all) {
    final byCategory = <String, List<Car>>{};
    for (final car in all) {
      if (car.sold) continue;
      byCategory.putIfAbsent(car.category, () => <Car>[]).add(car);
    }
    if (byCategory.isEmpty) return const <Car>[];

    // Round-robin across categories, taking one listing from each per pass.
    final out = <Car>[];
    var pass = 0;
    while (out.length < _carouselMax && pass < 100) {
      var added = false;
      for (final list in byCategory.values) {
        if (pass < list.length) {
          out.add(list[pass]);
          added = true;
          if (out.length >= _carouselMax) break;
        }
      }
      if (!added) break;
      pass++;
    }
    return out;
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Loads the next page after the last listing currently shown.
  Future<void> _loadMore(List<Car> shown) async {
    if (_loadingMore || _noMoreCars || shown.isEmpty) return;
    setState(() => _loadingMore = true);
    final next = await _repository.fetchMoreCars(afterName: shown.last.name);
    if (!mounted) return;
    setState(() {
      _loadingMore = false;
      if (next.isEmpty) {
        _noMoreCars = true;
      } else {
        _moreCars.addAll(next);
      }
    });
  }

  /// Applies the search query, the condition/price chips and the saved-only
  /// toggle, then orders the result. Filtering happens before sorting so the
  /// sort never has to consider hidden listings.
  List<Car> _visibleCars(List<Car> cars) {
    final filtered = cars.where((c) {
      // Sold vehicles stay in Firestore for their history but are not for
      // sale, so they never appear in the shopper's list.
      if (c.sold) return false;
      if (!c.matches(_query)) return false;
      if (_category != null && c.category != _category) return false;
      if (_condition != null && c.condition != _condition) return false;
      if (_priceBand != null && !_priceBand!.accepts(c.priceMinor)) {
        return false;
      }
      if (_savedOnly && !_favourites.contains(c.id)) return false;
      return true;
    }).toList();

    filtered.sort((a, b) {
      switch (_sort) {
        case CarSort.priceLow:
          // Listings without a numeric price sort last in both directions.
          return _compareNullable(a.priceMinor, b.priceMinor);
        case CarSort.priceHigh:
          return _compareNullable(b.priceMinor, a.priceMinor);
        case CarSort.name:
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case CarSort.newest:
          // Newest write first. Listings created before `createdAt` existed
          // fall back to their model year so cars still order sensibly.
          final byCreated = _compareNullable(b.createdAt, a.createdAt);
          if (byCreated != 0) return byCreated;
          return _compareNullable(b.year, a.year);
      }
    });
    return filtered;
  }

  /// Up to three other listings worth showing under [car] on its detail page.
  ///
  /// Ranked by how much they share with the car being viewed: same make first,
  /// then same body type, then same condition. Ties keep the caller's order so
  /// the suggestion list is stable between rebuilds.
  List<Car> _similarTo(Car car, List<Car> pool) {
    // Same section only: suggesting a perfume under a car (or vice versa)
    // reads as a bug to a shopper, and the shared-attribute scoring below
    // would never match them anyway.
    final candidates = pool
        .where((c) => c.id != car.id && !c.sold && c.category == car.category)
        .toList();
    if (candidates.isEmpty) return const <Car>[];

    int score(Car c) {
      var s = 0;
      if (car.make != null && c.make == car.make) s += 4;
      if (car.bodyType != null && c.bodyType == car.bodyType) s += 2;
      if (c.condition == car.condition) s += 1;
      return s;
    }

    final ranked = candidates.where((c) => score(c) > 0).toList()
      ..sort((a, b) => score(b).compareTo(score(a)));
    return ranked.take(3).toList();
  }

  /// Ascending compare that always pushes nulls to the end.
  static int _compareNullable(int? a, int? b) {
    if (a == null && b == null) return 0;
    if (a == null) return 1;
    if (b == null) return -1;
    return a.compareTo(b);
  }

  /// Conditions present in the listings, so the chips never offer a filter
  /// that matches nothing.
  List<String> _conditionsIn(List<Car> cars) {
    final seen = <String>{};
    for (final c in cars) {
      if (c.condition.trim().isNotEmpty) seen.add(c.condition);
    }
    final list = seen.toList()..sort();
    return list;
  }

  /// Sections present in the listings, in the canonical [kCategories] order so
  /// the chips never reshuffle between rebuilds.
  List<String> _categoriesIn(List<Car> cars) {
    final seen = <String>{};
    for (final c in cars) {
      final cat = c.category.trim();
      if (cat.isNotEmpty) seen.add(cat);
    }
    final ordered = kCategories.where(seen.contains).toList();
    // Any custom section an admin typed in that is not in the canonical list
    // still gets a chip, appended alphabetically.
    final extras = seen.where((c) => !kCategories.contains(c)).toList()
      ..sort();
    return [...ordered, ...extras];
  }

  Future<void> _openAdmin() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AdminDashboard(repository: _repository),
      ),
    );
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          BusinessInfo.name,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        actions: [
          // Admin entry point appears only for allowlisted accounts.
          StreamBuilder<User?>(
            stream: _authService.authStateChanges,
            builder: (context, snap) {
              if (!_adminService.isAdmin(snap.data)) {
                return const SizedBox.shrink();
              }
              return IconButton(
                icon: const Icon(Icons.admin_panel_settings_outlined),
                tooltip: 'Manage listings',
                onPressed: _openAdmin,
              );
            },
          ),
          AccountButton(authService: _authService),
        ],
      ),
      body: StreamBuilder<SiteSettings>(
        stream: _settingsStream,
        builder: (context, settingsSnap) {
          final settings = settingsSnap.data ?? SiteSettings.empty;
          // Remembered for deep links, which can fire before this build.
          _whatsappNumber = settings.whatsappNumber;
          return StreamBuilder<List<Car>>(
            stream: _carsStream,
            builder: (context, snap) {
              // Show skeletons on the very first load; once data arrives (or
              // the stream errors) fall back to the bundled sample data so the
              // shop is never blank.
              final loading = snap.connectionState == ConnectionState.waiting &&
                  !snap.hasData;
              final firstPage = snap.data ?? sampleCars;
              // De-dupe: a paged-in car may also appear in the first page if
              // the admin added listings between loads.
              final seen = firstPage.map((c) => c.id).toSet();
              final all = <Car>[
                ...firstPage,
                ..._moreCars.where((c) => seen.add(c.id)),
              ];
              // The shop is showing bundled sample listings rather than live
              // data. Shoppers deserve to know before they enquire about a car
              // that may no longer be in stock.
              final showingSamples = snap.hasError ||
                  (snap.hasData && snap.data!.isEmpty) ||
                  _repository.usingFallback;
              return ListenableBuilder(
                listenable: _favourites,
                builder: (context, _) => _body(
                  context,
                  _visibleCars(all),
                  settings,
                  all: all,
                  loading: loading,
                  showingSamples: showingSamples,
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _body(
    BuildContext context,
    List<Car> cars,
    SiteSettings settings, {
    required List<Car> all,
    bool loading = false,
    bool showingSamples = false,
  }) {
    // Keep content clear of the notch and the home indicator on phones and
    // installed PWAs (the web viewport is edge-to-edge).
    final insets = MediaQuery.paddingOf(context);
    return ListView(
        padding: EdgeInsets.only(top: insets.top, bottom: insets.bottom),
        children: [
          StreamBuilder<List<Banner>>(
            stream: _bannersStream,
            builder: (context, snap) {
              // A failed or empty banner stream just means "no admin slides",
              // which falls back to the listing-derived carousel.
              final banners = snap.data ?? const <Banner>[];
              return BannerCarousel(
                listings: _carouselListings(all),
                banners: banners,
                onTap: (car) => _openCar(car, all),
                onBannerTap: (banner) => _openBanner(banner, all),
              );
            },
          ),
          if (showingSamples) _sampleDataNotice(),
          _searchField(),
          _categoryBrowser(all),
          _recentlyViewedRow(all, settings.whatsappNumber),
          KeyedSubtree(
            key: _listingsKey,
            child: _sectionTitle(_category == null
                ? 'Featured Listings'
                : 'Featured ${_category!}'),
          ),
          CarFilterBar(
            sort: _sort,
            condition: _condition,
            priceBand: _priceBand,
            conditions: _conditionsIn(all),
            category: _category,
            categories: _categoriesIn(all),
            onCategoryChanged: (v) => setState(() {
              _category = v;
              _condition = null;
            }),
            onSortChanged: (v) => setState(() => _sort = v),
            onConditionChanged: (v) => setState(() => _condition = v),
            onPriceBandChanged: (v) => setState(() => _priceBand = v),
          ),
          if (_favourites.count > 0) _savedOnlyToggle(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15),
            child: loading
                ? const CarListSkeleton()
                : cars.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        _savedOnly
                            ? 'No saved listings match your search.'
                            : 'No listings match your search.',
                        style: const TextStyle(color: AppColors.textMuted),
                      ),
                    ),
                  )
                : Column(
                    children: [
                      for (var i = 0; i < cars.length; i++)
                        FadeSlideIn(
                          key: ValueKey(cars[i].id),
                          index: i,
                          child: CarCard(
                            car: cars[i],
                            favourites: _favourites,
                            recentlyViewed: _recentlyViewed,
                            whatsappNumber: settings.whatsappNumber,
                            similar: _similarTo(cars[i], all),
                          ),
                        ),
                    ],
                  ),
          ),
          // Paging is opt-in: each tap costs one more batch of reads, so we
          // only pay for it when the shopper actually asks for more.
          if (cars.isNotEmpty && !_noMoreCars)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Center(
                child: TextButton.icon(
                  onPressed: _loadingMore ? null : () => _loadMore(cars),
                  icon: _loadingMore
                      ? const SizedBox(
                          height: 16,
                          width: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.expand_more),
                  label: Text(_loadingMore ? 'Loading…' : 'Load more'),
                ),
              ),
            ),
          _sectionTitle('Our Services'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15),
            child: ServicesGrid(
              whatsappNumber: settings.whatsappNumber,
              cars: all,
            ),
          ),
          _sectionTitle('Contact'),
          _contactSection(settings),
          const SizedBox(height: 24),
        ],
      );
  }

  /// Horizontal strip of the cars this shopper opened most recently.
  ///
  /// Hidden until there is history, and silently drops ids that no longer
  /// resolve to a listing (a car the admin deleted) so the row never shows a
  /// dead tile.
  Widget _recentlyViewedRow(List<Car> all, String? whatsappNumber) {
    return ListenableBuilder(
      listenable: _recentlyViewed,
      builder: (context, _) {
        if (!_recentlyViewed.isLoaded) return const SizedBox.shrink();
        final byId = {for (final c in all) c.id: c};
        final cars = _recentlyViewed.ids
            .map((id) => byId[id])
            .whereType<Car>()
            .where((c) => !c.sold)
            .toList();
        if (cars.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle('Recently viewed'),
            SizedBox(
              height: 132,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 15),
                itemCount: cars.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, i) {
                  final car = cars[i];
                  return GestureDetector(
                    onTap: () => _openCar(car, all),
                    child: SizedBox(
                      width: 150,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: CarImage(
                              car: car,
                              height: 90,
                              width: 150,
                              iconSize: 28,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            car.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            car.price,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.brand,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  /// "Saved only" switch, shown once the shopper has saved at least one car.
  Widget _savedOnlyToggle() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 0, 15, 4),
      child: Row(
        children: [
          const Icon(Icons.favorite, size: 16, color: Colors.redAccent),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Saved listings (${_favourites.count})',
              style: const TextStyle(color: AppColors.textPrimary),
            ),
          ),
          Switch(
            value: _savedOnly,
            onChanged: (v) => setState(() => _savedOnly = v),
          ),
        ],
      ),
    );
  }

  /// Shown when the listings on screen are bundled samples rather than live
  /// Firestore data, so a shopper does not enquire about a car that may have
  /// been sold. Deliberately understated — the shop still works offline.
  Widget _sampleDataNotice() {
    return Container(
      margin: const EdgeInsets.fromLTRB(15, 10, 15, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.textFaint.withValues(alpha: 0.4)),
      ),
      child: const Row(
        children: [
          Icon(Icons.cloud_off, size: 18, color: AppColors.textMuted),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Showing sample listings — live stock is unavailable right now. '
              'Message us on WhatsApp to confirm availability.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _searchField() {
    return Padding(
      padding: const EdgeInsets.all(15),
      child: TextField(
        controller: _searchController,
        onChanged: (v) => setState(() => _query = v),
        textInputAction: TextInputAction.search,
        style: const TextStyle(color: Colors.black87),
        decoration: InputDecoration(
          hintText: 'Search listings...',
          hintStyle: const TextStyle(color: Colors.black45),
          prefixIcon: const Icon(Icons.search, color: Colors.black45),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.clear, color: Colors.black45),
                  tooltip: 'Clear search',
                  onPressed: _clearSearch,
                ),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 14,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  /// Icon shown on each category button, so a shopper can scan the strip at a
  /// glance instead of reading every label.
  IconData _categoryIcon(String category) {
    switch (category) {
      case 'Cars / Spare Parts':
        return Icons.directions_car_filled_outlined;
      case 'Perfumes':
        return Icons.spa_outlined;
      case 'Clothes':
        return Icons.checkroom_outlined;
      case 'Phones & Electronics':
        return Icons.smartphone_outlined;
      default:
        return Icons.category_outlined;
    }
  }

  /// Prominent section browser shown right under the search field, so a
  /// customer can pick a category without opening the filter bar.
  ///
  /// Buttons are built from the canonical [kCategories] list so every shop
  /// section is always reachable, even before it has listings — a customer
  /// should be able to see what the shop sells without scrolling the filter
  /// bar. Any custom section an admin typed in is appended after them.
  ///
  /// Tapping a button filters the list *and* scrolls down to it, so the tap
  /// always produces a visible result even when the shopper is at the top of
  /// the page.
  Widget _categoryBrowser(List<Car> all) {
    final categories = <String>[
      ...kCategories,
      ..._categoriesIn(all).where((c) => !kCategories.contains(c)),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 15),
        child: Row(
          children: [
            _categoryButton(
              label: 'All',
              icon: Icons.grid_view_outlined,
              selected: _category == null,
              onTap: () => _selectCategory(null),
            ),
            for (final c in categories)
              _categoryButton(
                label: c,
                icon: _categoryIcon(c),
                selected: _category == c,
                onTap: () => _selectCategory(c),
              ),
          ],
        ),
      ),
    );
  }

  /// Applies a category filter and brings the filtered listings into view.
  void _selectCategory(String? category) {
    setState(() {
      _category = category;
      // A condition chip from the previous section may not exist in the new
      // one, which would leave the shopper staring at an empty list with no
      // visible way to undo it.
      _condition = null;
    });
    final target = _listingsKey.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        alignment: 0.05,
      );
    }
  }

  /// One tappable category button in the strip under the search field.
  Widget _categoryButton({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: selected ? AppColors.brand : AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        elevation: selected ? 2 : 0,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected ? AppColors.brand : AppColors.textFaint,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: selected ? Colors.white : AppColors.brand,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.bold : FontWeight.w600,
                    color: selected ? Colors.white : AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 15, 15, 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }

  Widget _contactSection(SiteSettings settings) {
    // Admin-editable values, falling back to the built-in defaults when the
    // field has not been configured yet.
    final phonePrimary = settings.phonePrimary ?? BusinessInfo.phonePrimary;
    final phoneSecondary =
        settings.phoneSecondary ?? BusinessInfo.phoneSecondary;
    final address = settings.address ?? BusinessInfo.address;
    final phones = phoneSecondary.isEmpty
        ? phonePrimary
        : '$phonePrimary / $phoneSecondary';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '📞 $phones',
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '📍 $address',
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 12),
          const LocationMap(),
          const SizedBox(height: 12),
          ActionButton(
            label: 'Chat Business on WhatsApp',
            color: AppColors.whatsapp,
            icon: Icons.chat_bubble_outline,
            onPressed: () => openWhatsApp(
              context,
              'Hello Kwasman Links Ventures',
              number: settings.whatsappNumber,
            ),
          ),
          const SizedBox(height: 10),
          ActionButton(
            label: 'Open Location in Google Maps',
            color: AppColors.brand,
            icon: Icons.location_on_outlined,
            onPressed: () => openBusinessLocation(context, address: address),
          ),
          const SizedBox(height: 14),
          SocialLinks(settings: settings),
        ],
      ),
    );
  }
}
