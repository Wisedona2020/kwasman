import 'package:material_ui/material_ui.dart';

import '../models/car.dart';
import '../theme/app_theme.dart';

/// How the listing grid is ordered.
enum CarSort {
  newest('Newest first'),
  priceLow('Price: low to high'),
  priceHigh('Price: high to low'),
  name('Name A–Z');

  const CarSort(this.label);
  final String label;

  /// Label to show for this sort in [category].
  ///
  /// "Newest first" orders by model year, which only Cars have — for perfumes,
  /// clothes and phones every year is null, so the label would promise an
  /// ordering the list cannot deliver. Those sections get a plain label.
  String labelFor(String? category) =>
      this == CarSort.newest &&
      category != null &&
      category != kDefaultCategory
          ? 'Default order'
          : label;
}

/// Price bands offered as filter chips. [maxMinor] is exclusive.
enum PriceBand {
  under100k('Under 100k', null, 10000000),
  from100kTo250k('100k – 250k', 10000000, 25000000),
  from250kTo500k('250k – 500k', 25000000, 50000000),
  over500k('Over 500k', 50000000, null);

  const PriceBand(this.label, this.minMinor, this.maxMinor);
  final String label;
  final int? minMinor;
  final int? maxMinor;

  bool accepts(int? priceMinor) {
    // A listing with no parseable price is never hidden by a price filter —
    // "Call us" listings would otherwise silently vanish.
    if (priceMinor == null) return true;
    if (minMinor != null && priceMinor < minMinor!) return false;
    if (maxMinor != null && priceMinor >= maxMinor!) return false;
    return true;
  }
}

/// Sort dropdown plus condition and price chips, shown above the listings.
class CarFilterBar extends StatelessWidget {
  const CarFilterBar({
    super.key,
    required this.sort,
    required this.condition,
    required this.priceBand,
    required this.conditions,
    required this.onSortChanged,
    required this.onConditionChanged,
    required this.onPriceBandChanged,
    this.category,
    this.categories = const <String>[],
    this.onCategoryChanged,
  });

  final CarSort sort;
  final String? condition;
  final PriceBand? priceBand;

  /// Selected shop section, or null for "All".
  final String? category;

  /// Sections actually present in the current listings, so the chips never
  /// offer a section that matches nothing.
  final List<String> categories;

  final ValueChanged<String?>? onCategoryChanged;

  /// Conditions actually present in the current listings, so the chips never
  /// offer a filter that matches nothing.
  final List<String> conditions;

  final ValueChanged<CarSort> onSortChanged;
  final ValueChanged<String?> onConditionChanged;
  final ValueChanged<PriceBand?> onPriceBandChanged;

  bool get _hasActiveFilter =>
      condition != null || priceBand != null || category != null;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 0, 15, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.sort, size: 18, color: AppColors.textMuted),
              const SizedBox(width: 6),
              Expanded(
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<CarSort>(
                    value: sort,
                    isExpanded: true,
                    isDense: true,
                    dropdownColor: AppColors.surface,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                    ),
                    items: [
                      for (final s in CarSort.values)
                        DropdownMenuItem(
                          value: s,
                          child: Text(s.labelFor(category)),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) onSortChanged(v);
                    },
                  ),
                ),
              ),
              if (_hasActiveFilter)
                TextButton(
                  onPressed: () {
                    onConditionChanged(null);
                    onPriceBandChanged(null);
                    onCategoryChanged?.call(null);
                  },
                  child: const Text('Clear'),
                ),
            ],
          ),
          if (categories.length > 1)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: const Text('All'),
                      selected: category == null,
                      onSelected: (_) => onCategoryChanged?.call(null),
                    ),
                  ),
                  for (final c in categories)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: FilterChip(
                        label: Text(c),
                        selected: category == c,
                        onSelected: (on) =>
                            onCategoryChanged?.call(on ? c : null),
                      ),
                    ),
                ],
              ),
            ),
          if (conditions.length > 1)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final c in conditions)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: FilterChip(
                        label: Text(c),
                        selected: condition == c,
                        onSelected: (on) =>
                            onConditionChanged(on ? c : null),
                      ),
                    ),
                ],
              ),
            ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final band in PriceBand.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(band.label),
                      selected: priceBand == band,
                      onSelected: (on) =>
                          onPriceBandChanged(on ? band : null),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
