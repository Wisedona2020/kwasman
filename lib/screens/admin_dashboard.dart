import 'package:flutter/material.dart';

import '../models/car.dart';
import '../models/site_settings.dart';
import '../services/car_repository.dart';
import '../services/enquiry_service.dart';
import '../services/photo_storage.dart';
import '../services/settings_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/car_form_dialog.dart';
import '../widgets/car_image.dart';
import '../widgets/settings_dialog.dart';

/// Admin-only screen for managing vehicle listings (create / read / update /
/// delete). Access is gated by [AdminService] before this screen is pushed.
class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key, required this.repository});

  final CarRepository repository;

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  final _storage = PhotoStorage();
  final _settingsRepository = SettingsRepository();
  final _enquiries = EnquiryService();
  late Future<List<Car>> _future;

  /// WhatsApp taps per car id. Empty until loaded, and empty on failure —
  /// the counts are a nice-to-have, never a reason to block the list.
  Map<String, int> _taps = const <String, int>{};

  /// Free-text filter over name / price / description.
  final _searchController = TextEditingController();
  String _query = '';

  /// null = show everything, false = on sale only, true = sold only.
  bool? _soldFilter;

  /// null = show everything, true = rentable only. Rentals are a separate
  /// axis from sold/on-sale, so this is its own filter rather than a fourth
  /// value of [_soldFilter].
  bool? _rentFilter;

  /// null = every section, otherwise the section being managed.
  String? _categoryFilter;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Applies the search box and the sold filter to the loaded list. Reuses
  /// [Car.matches] so the admin gets the same typo-tolerant search shoppers do.
  List<Car> _visible(List<Car> cars) {
    final q = _query.trim();
    return cars.where((car) {
      if (_soldFilter != null && car.sold != _soldFilter) return false;
      if (_rentFilter != null && car.forRent != _rentFilter) return false;
      if (_categoryFilter != null && car.category != _categoryFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return car.matches(q);
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    _reload();
    _loadTaps();
  }

  Future<void> _loadTaps() async {
    final counts = await _enquiries.tapCounts();
    if (!mounted) return;
    setState(() => _taps = counts);
  }

  void _reload() => setState(() => _future = widget.repository.fetchCars());

  Future<void> _create() async {
    final car = await showCarFormDialog(context);
    if (car == null) return;
    await widget.repository.addCar(car);
    if (!mounted) return;
    _reload();
    _toast('Added "${car.name}".');
  }

  Future<void> _edit(Car car) async {
    final updated = await showCarFormDialog(context, existing: car);
    if (updated == null) return;
    await widget.repository.updateCar(updated);
    if (!mounted) return;
    _reload();
    _toast('Updated "${updated.name}".');
  }

  /// Flips the sold flag without opening the full form. Sold listings stay in
  /// Firestore so their enquiry history survives, but vanish from the shopper
  /// list — which is why this is offered as a one-tap action next to Delete.
  Future<void> _toggleSold(Car car) async {
    final updated = car.copyWith(sold: !car.sold);
    await widget.repository.updateCar(updated);
    if (!mounted) return;
    _reload();
    _toast(updated.sold
        ? 'Marked "${car.name}" as sold.'
        : '"${car.name}" is back on sale.');
  }

  /// Flips the rent flag without opening the full form, mirroring
  /// [_toggleSold]. Rentable cars appear in the shopper-facing Rentals sheet,
  /// so this is the fastest way to publish or pull a vehicle from it.
  Future<void> _toggleRent(Car car) async {
    final updated = car.copyWith(forRent: !car.forRent);
    await widget.repository.updateCar(updated);
    if (!mounted) return;
    _reload();
    _toast(updated.forRent
        ? '"${car.name}" is now available for rent.'
        : '"${car.name}" is no longer listed for rent.');
  }

  Future<void> _delete(Car car) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete listing?'),
        content: Text('"${car.name}" will be removed permanently.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await widget.repository.deleteCar(car.id);
    // Sweep the listing's photos so storage does not accumulate orphans.
    // Best-effort: a failure here must not undo the delete.
    await _storage.deleteCarPhotos(car.id);
    if (!mounted) return;
    _reload();
    _toast('Deleted "${car.name}".');
  }

  Future<void> _editSettings() async {
    SiteSettings current;
    try {
      current = await _settingsRepository.fetchSettings();
    } catch (_) {
      current = SiteSettings.empty;
    }
    if (!mounted) return;
    final updated = await showSettingsDialog(context, initial: current);
    if (updated == null) return;
    try {
      await _settingsRepository.saveSettings(updated);
      if (!mounted) return;
      _toast('Business links updated.');
    } catch (e) {
      if (!mounted) return;
      _toast('Could not save links: $e');
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Admin Dashboard',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Text(
              'Manage listings',
              style: TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Reload listings',
            onPressed: () {
              _reload();
              _loadTaps();
            },
          ),
          IconButton(
            icon: const Icon(Icons.link),
            tooltip: 'Edit business links',
            onPressed: _editSettings,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        backgroundColor: AppColors.brand,
        foregroundColor: AppColors.textPrimary,
        icon: const Icon(Icons.add),
        label: const Text('Add listing'),
      ),
      body: ListenableBuilder(
        listenable: widget.repository,
        builder: (context, _) => Column(
          children: [
            if (widget.repository.usingFallback) _offlineBanner(),
            Expanded(
              child: FutureBuilder<List<Car>>(
                future: _future,
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snap.hasError) {
                    return _message(
                      'Could not load listings.\n${snap.error}',
                    );
                  }
                  final cars = snap.data ?? const <Car>[];
                  if (cars.isEmpty) {
                    return _message(
                      'No listings yet. Tap "Add listing" to create one.',
                    );
                  }
                  final visible = _visible(cars);
                  return Column(
                    children: [
                      _statsBar(cars),
                      _topPerformers(cars),
                      _filterBar(),
                      Expanded(
                        child: visible.isEmpty
                            ? _message('No listings match your filters.')
                            : ListView.separated(
                                padding:
                                    const EdgeInsets.fromLTRB(12, 4, 12, 88),
                                itemCount: visible.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, i) => _row(visible[i]),
                              ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Shown when Firestore is unreachable and the repository is serving the
  /// in-memory sample mirror. Without this the admin would add a car, see it
  /// appear, and lose it on the next reload with no explanation.
  Widget _offlineBanner() => Container(
        width: double.infinity,
        color: Colors.orange.shade900,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: const Row(
          children: [
            Icon(Icons.cloud_off, size: 18, color: Colors.white),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Offline: changes are not being saved to the server.',
                style: TextStyle(color: Colors.white, fontSize: 13),
              ),
            ),
          ],
        ),
      );

  /// At-a-glance KPI cards so the admin can read the health of the inventory
  /// without scrolling the whole list. Laid out as a responsive grid: two
  /// columns on a phone, four on a wide screen.
  Widget _statsBar(List<Car> cars) {
    final sold = cars.where((c) => c.sold).length;
    final onSale = cars.length - sold;
    final taps = _taps.values.fold<int>(0, (a, b) => a + b);
    final withPhotos = cars.where((c) => c.allImages.isNotEmpty).length;
    final cards = <Widget>[
      _kpi('$onSale', 'On sale', Icons.directions_car_outlined, AppColors.brand),
      _kpi('$sold', 'Sold', Icons.sell_outlined, Colors.redAccent),
      _kpi('$taps', 'Enquiries', Icons.chat_bubble_outline,
          AppColors.whatsapp),
      _kpi('$withPhotos/${cars.length}', 'With photos',
          Icons.photo_camera_outlined, Colors.lightBlueAccent),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Four across once there is room; two across on a phone.
          final columns = constraints.maxWidth >= 720 ? 4 : 2;
          const gap = 10.0;
          final width =
              (constraints.maxWidth - gap * (columns - 1)) / columns;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final card in cards)
                SizedBox(width: width, child: card),
            ],
          );
        },
      ),
    );
  }

  /// A single KPI tile: icon, big number, muted label.
  Widget _kpi(String value, String label, IconData icon, Color accent) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.bold,
              fontSize: 22,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }

  /// The listings shoppers are actually tapping, ranked. Hidden entirely when
  /// there is no enquiry data — an empty "top performers" box is noise.
  Widget _topPerformers(List<Car> cars) {
    final ranked = cars.where((c) => (_taps[c.id] ?? 0) > 0).toList()
      ..sort((a, b) => (_taps[b.id] ?? 0).compareTo(_taps[a.id] ?? 0));
    if (ranked.isEmpty) return const SizedBox.shrink();
    final top = ranked.take(3).toList();
    final maxTaps = _taps[top.first.id] ?? 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.trending_up, size: 16, color: AppColors.brand),
                SizedBox(width: 6),
                Text(
                  'Most enquired',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final car in top) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      car.name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${_taps[car.id]}',
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: (_taps[car.id] ?? 0) / maxTaps,
                  minHeight: 5,
                  backgroundColor: AppColors.background,
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(AppColors.brand),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }

  /// Search box plus sold/on-sale/all chips.
  Widget _filterBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Column(
        children: [
          TextField(
            controller: _searchController,
            onChanged: (v) => setState(() => _query = v),
            style: const TextStyle(color: AppColors.textPrimary),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Search listings',
              hintStyle: const TextStyle(color: AppColors.textFaint),
              prefixIcon: const Icon(Icons.search, color: AppColors.textMuted),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear, color: AppColors.textMuted),
                      tooltip: 'Clear search',
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                    ),
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _chip('All', null),
              const SizedBox(width: 8),
              _chip('On sale', false),
              const SizedBox(width: 8),
              _chip('Sold', true),
              const SizedBox(width: 8),
              _rentChip(),
            ],
          ),
          const SizedBox(height: 8),
          // Section chips, so the admin can work one category at a time
          // instead of scrolling a mixed list of cars and perfumes.
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _categoryChip('All sections', null),
                for (final c in kCategories) _categoryChip(c, c),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _categoryChip(String label, String? value) {
    final selected = _categoryFilter == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => setState(() => _categoryFilter = value),
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.brand,
        labelStyle: TextStyle(
          color: selected ? AppColors.textPrimary : AppColors.textMuted,
          fontSize: 12,
        ),
        side: BorderSide.none,
        showCheckmark: false,
      ),
    );
  }

  Widget _chip(String label, bool? value) {
    final selected = _soldFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _soldFilter = value),
      backgroundColor: AppColors.surface,
      selectedColor: AppColors.brand,
      labelStyle: TextStyle(
        color: selected ? AppColors.textPrimary : AppColors.textMuted,
        fontSize: 13,
      ),
      side: BorderSide.none,
      showCheckmark: false,
    );
  }

  /// Toggles the rentable-only view. Unlike [_chip] this is a two-state
  /// filter (off / rentable only) because "not for rent" is not a useful
  /// view for the admin.
  Widget _rentChip() {
    final selected = _rentFilter == true;
    return ChoiceChip(
      label: const Text('For rent'),
      selected: selected,
      onSelected: (_) => setState(() => _rentFilter = selected ? null : true),
      backgroundColor: AppColors.surface,
      selectedColor: AppColors.brand,
      labelStyle: TextStyle(
        color: selected ? AppColors.textPrimary : AppColors.textMuted,
        fontSize: 13,
      ),
      side: BorderSide.none,
      showCheckmark: false,
    );
  }

  Widget _message(String text) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textMuted),
          ),
        ),
      );

  Widget _row(Car car) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: CarImage(
              car: car,
              width: 64,
              height: 48,
              iconSize: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        car.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (car.sold) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.redAccent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'SOLD',
                          style: TextStyle(
                            color: Colors.redAccent,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                    if (car.forRent) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.brand.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'RENT',
                          style: TextStyle(
                            color: AppColors.brand,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  car.price,
                  style: const TextStyle(color: AppColors.textMuted),
                ),
                if ((_taps[car.id] ?? 0) > 0) ...[
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      const Icon(
                        Icons.chat_bubble_outline,
                        size: 12,
                        color: AppColors.textFaint,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${_taps[car.id]} WhatsApp '
                        '${_taps[car.id] == 1 ? 'enquiry' : 'enquiries'}',
                        style: const TextStyle(
                          color: AppColors.textFaint,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            icon: Icon(
              car.sold ? Icons.undo : Icons.sell_outlined,
              color: AppColors.textMuted,
            ),
            tooltip: car.sold
                ? 'Put ${car.name} back on sale'
                : 'Mark ${car.name} as sold',
            onPressed: () => _toggleSold(car),
          ),
          IconButton(
            icon: Icon(
              car.forRent ? Icons.car_rental : Icons.car_rental_outlined,
              color: car.forRent ? AppColors.brand : AppColors.textMuted,
            ),
            tooltip: car.forRent
                ? 'Remove ${car.name} from rentals'
                : 'List ${car.name} for rent',
            onPressed: () => _toggleRent(car),
          ),
          IconButton(
            icon: const Icon(Icons.edit, color: AppColors.textMuted),
            tooltip: 'Edit ${car.name}',
            onPressed: () => _edit(car),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
            tooltip: 'Delete ${car.name}',
            onPressed: () => _delete(car),
          ),
        ],
      ),
    );
  }
}
