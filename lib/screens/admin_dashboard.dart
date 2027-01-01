import 'package:material_ui/material_ui.dart';

import '../models/car.dart';
import '../models/site_settings.dart';
import '../services/banner_repository.dart';
import '../services/car_repository.dart';
import '../services/enquiry_service.dart';
import '../services/photo_storage.dart';
import '../services/settings_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/car_form_dialog.dart';
import '../widgets/car_image.dart';
import '../widgets/settings_dialog.dart';
import 'carousel_manager_screen.dart';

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

  /// Ids of listings ticked for a bulk action. Empty means selection mode is
  /// off — the list renders exactly as it did before, so nothing changes for
  /// an admin who never long-presses a row.
  final Set<String> _selected = <String>{};

  /// True while the bulk action bar is showing. Kept separate from
  /// [_selected] so entering selection mode with nothing ticked is possible
  /// (the bar explains what to do) and so cancelling clears both at once.
  bool _selecting = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _enterSelection([String? id]) {
    setState(() {
      _selecting = true;
      if (id != null) _selected.add(id);
    });
  }

  void _exitSelection() {
    setState(() {
      _selecting = false;
      _selected.clear();
    });
  }

  void _toggleSelected(String id) {
    setState(() {
      if (!_selected.remove(id)) _selected.add(id);
    });
  }

  /// Ticks every listing currently visible, or clears the selection when they
  /// are all already ticked. Operates on the filtered list, not the whole
  /// collection, so "select all" after a filter does what the admin expects.
  void _toggleSelectAll(List<Car> visible) {
    final ids = visible.map((c) => c.id).toSet();
    setState(() {
      if (ids.isNotEmpty && _selected.containsAll(ids)) {
        _selected.removeAll(ids);
      } else {
        _selected.addAll(ids);
      }
    });
  }

  /// Applies [transform] to every selected listing, then reloads once.
  ///
  /// Writes go out one at a time rather than in a Firestore batch: the
  /// repository owns the write path (including its offline fallback), and a
  /// batch would bypass that. The list is small enough that sequential writes
  /// are not a bottleneck, and a partial failure still leaves the successful
  /// writes applied.
  Future<void> _bulkUpdate(
    List<Car> cars,
    Car Function(Car) transform,
    String Function(int count) message,
  ) async {
    final targets =
        cars.where((c) => _selected.contains(c.id)).toList(growable: false);
    if (targets.isEmpty) return;
    for (final car in targets) {
      await widget.repository.updateCar(transform(car));
    }
    if (!mounted) return;
    _exitSelection();
    _reload();
    _toast(message(targets.length));
  }

  Future<void> _bulkDelete(List<Car> cars) async {
    final targets =
        cars.where((c) => _selected.contains(c.id)).toList(growable: false);
    if (targets.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${targets.length} listings?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Show the actual cars, not just a count: a picture of what is
            // about to disappear is unambiguous in a way a number is not.
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final car in targets.take(6))
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: CarImage(
                      car: car,
                      width: 56,
                      height: 42,
                      iconSize: 20,
                    ),
                  ),
                if (targets.length > 6)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      '+${targets.length - 6}',
                      style: const TextStyle(color: AppColors.textMuted),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '${targets.length == 1 ? 'This listing' : 'These listings'} will '
              'be removed permanently, along with their photos.',
            ),
          ],
        ),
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
    for (final car in targets) {
      await widget.repository.deleteCar(car.id);
      await _storage.deleteCarPhotos(car.id);
    }
    if (!mounted) return;
    _exitSelection();
    _reload();
    _toast('Deleted ${targets.length} '
        '${targets.length == 1 ? 'listing' : 'listings'}.');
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

  /// Opens the carousel manager. The listings are passed along so a slide can
  /// be linked to one; a failed load just means no linkable listings, which
  /// the manager handles.
  Future<void> _openCarouselManager() async {
    List<Car> cars;
    try {
      cars = await _future;
    } catch (_) {
      cars = const <Car>[];
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CarouselManagerScreen(
          repository: BannerRepository(),
          cars: cars,
          storage: _storage,
        ),
      ),
    );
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
          IconButton(
            icon: const Icon(Icons.view_carousel_outlined),
            tooltip: 'Edit home carousel',
            onPressed: _openCarouselManager,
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
                      if (_selecting)
                        _selectionBar(visible)
                      else ...[
                        _attentionStrip(cars),
                        _statsBar(cars),
                        _topPerformers(cars),
                        _filterBar(),
                      ],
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
      _kpi(
        '$onSale',
        'On sale',
        Icons.directions_car_outlined,
        AppColors.brand,
        active: _soldFilter == false,
        onTap: () => setState(
          () => _soldFilter = _soldFilter == false ? null : false,
        ),
      ),
      _kpi(
        '$sold',
        'Sold',
        Icons.sell_outlined,
        Colors.redAccent,
        active: _soldFilter == true,
        onTap: () => setState(
          () => _soldFilter = _soldFilter == true ? null : true,
        ),
      ),
      // Enquiries has no matching filter, so this tile stays a readout
      // rather than a shortcut that would lie about what it does.
      _kpi(
        '$taps',
        'Enquiries',
        Icons.chat_bubble_outline,
        AppColors.whatsapp,
      ),
      _kpi(
        '$withPhotos/${cars.length}',
        'With photos',
        Icons.photo_camera_outlined,
        Colors.lightBlueAccent,
      ),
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
  ///
  /// When [onTap] is given the tile doubles as a filter shortcut, so the
  /// admin can go from "3 sold" straight to those three listings instead of
  /// reading the number and then hunting for the matching chip. The tile is
  /// highlighted while its filter is the active one, so the top of the screen
  /// always shows which view you are looking at.
  Widget _kpi(
    String value,
    String label,
    IconData icon,
    Color accent, {
    VoidCallback? onTap,
    bool active = false,
  }) {
    final tile = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: active ? accent.withValues(alpha: 0.18) : AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: accent.withValues(alpha: active ? 0.9 : 0.25),
          width: active ? 2 : 1,
        ),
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
    if (onTap == null) return tile;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: tile,
    );
  }

  /// A single actionable line above the tiles, e.g. "3 listings have no
  /// photo". Statistics tell the admin what is true; this tells them what to
  /// do next, which is the one place a sentence earns its reading cost.
  /// Hidden when there is nothing to fix.
  Widget _attentionStrip(List<Car> cars) {
    final noPhoto = cars.where((c) => c.allImages.isEmpty).length;
    if (noPhoto == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() {
          // There is no "missing photo" filter, so the strip narrows the list
          // by clearing the other filters and searching nothing — the admin
          // then sees the whole inventory and can spot the empty thumbnails.
          _soldFilter = null;
          _rentFilter = null;
          _categoryFilter = null;
          _query = '';
          _searchController.clear();
        }),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.orange.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.orange.withValues(alpha: 0.5)),
          ),
          child: Row(
            children: [
              const Icon(Icons.photo_camera_outlined,
                  size: 18, color: Colors.orange),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$noPhoto ${noPhoto == 1 ? 'listing has' : 'listings have'} '
                  'no photo',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right, size: 18, color: Colors.orange),
            ],
          ),
        ),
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

  /// Replaces the stats/top-performers/filter block while listings are being
  /// selected. Shows the count, a select-all toggle, and the bulk actions.
  Widget _selectionBar(List<Car> visible) {
    final allTicked = visible.isNotEmpty &&
        _selected.containsAll(visible.map((c) => c.id).toSet());
    return Container(
      width: double.infinity,
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.close, color: AppColors.textMuted),
                tooltip: 'Cancel selection',
                onPressed: _exitSelection,
              ),
              Expanded(
                child: Text(
                  _selected.isEmpty
                      ? 'Tap listings to select'
                      : '${_selected.length} selected',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed:
                    visible.isEmpty ? null : () => _toggleSelectAll(visible),
                icon: Icon(
                  allTicked ? Icons.check_box : Icons.check_box_outline_blank,
                  size: 18,
                ),
                label: Text(allTicked ? 'Clear all' : 'Select all'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _bulkButton(
                icon: Icons.sell_outlined,
                label: 'Mark sold',
                onPressed: _selected.isEmpty
                    ? null
                    : () => _bulkUpdate(
                          visible,
                          (c) => c.copyWith(sold: true),
                          (n) => 'Marked $n ${n == 1 ? 'listing' : 'listings'} '
                              'as sold.',
                        ),
              ),
              _bulkButton(
                icon: Icons.undo,
                label: 'Back on sale',
                onPressed: _selected.isEmpty
                    ? null
                    : () => _bulkUpdate(
                          visible,
                          (c) => c.copyWith(sold: false),
                          (n) => 'Put $n ${n == 1 ? 'listing' : 'listings'} '
                              'back on sale.',
                        ),
              ),
              _bulkButton(
                icon: Icons.car_rental,
                label: 'List for rent',
                onPressed: _selected.isEmpty
                    ? null
                    : () => _bulkUpdate(
                          visible,
                          (c) => c.copyWith(forRent: true),
                          (n) => 'Listed $n ${n == 1 ? 'listing' : 'listings'} '
                              'for rent.',
                        ),
              ),
              _bulkButton(
                icon: Icons.car_rental_outlined,
                label: 'Remove from rent',
                onPressed: _selected.isEmpty
                    ? null
                    : () => _bulkUpdate(
                          visible,
                          (c) => c.copyWith(forRent: false),
                          (n) => 'Removed $n '
                              '${n == 1 ? 'listing' : 'listings'} from rentals.',
                        ),
              ),
              _bulkButton(
                icon: Icons.delete_outline,
                label: 'Delete',
                color: Colors.redAccent,
                onPressed: _selected.isEmpty ? null : () => _bulkDelete(visible),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// A compact outlined action button for the bulk bar. Disabled (greyed) when
  /// nothing is selected, so the bar stays a stable size instead of reflowing.
  Widget _bulkButton({
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
    Color color = AppColors.textPrimary,
  }) {
    final enabled = onPressed != null;
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 16),
      label: Text(label, style: const TextStyle(fontSize: 12)),
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        disabledForegroundColor: AppColors.textFaint,
        side: BorderSide(
          color: enabled
              ? color.withValues(alpha: 0.4)
              : AppColors.textFaint.withValues(alpha: 0.3),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        minimumSize: const Size(0, 34),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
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
    final ticked = _selected.contains(car.id);
    return GestureDetector(
      // Long-press starts selection mode with this listing ticked; once in
      // selection mode a plain tap toggles, so the row's action buttons stay
      // reachable only when not selecting.
      onLongPress: _selecting ? null : () => _enterSelection(car.id),
      onTap: _selecting ? () => _toggleSelected(car.id) : null,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: _selecting
              ? Border.all(
                  color: ticked
                      ? AppColors.brand
                      : AppColors.textFaint.withValues(alpha: 0.3),
                  width: ticked ? 2 : 1,
                )
              : null,
        ),
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            if (_selecting) ...[
              Icon(
                ticked ? Icons.check_circle : Icons.radio_button_unchecked,
                color: ticked ? AppColors.brand : AppColors.textMuted,
              ),
              const SizedBox(width: 10),
            ],
            ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: CarImage(
              car: car,
              width: 96,
              height: 72,
              iconSize: 32,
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
          // Per-row actions are hidden while selecting: a tap on the row now
          // means "toggle selection", and leaving live buttons next to it
          // would make a mis-tap destructive.
          if (!_selecting) ...[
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
        ],
      ),
      ),
    );
  }
}
