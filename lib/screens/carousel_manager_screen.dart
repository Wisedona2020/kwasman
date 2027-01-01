import 'package:flutter/material.dart' hide Banner;

import '../models/banner.dart';
import '../models/car.dart';
import '../services/banner_repository.dart';
import '../services/photo_storage.dart';
import '../theme/app_theme.dart';
import 'banner_editor_dialog.dart';

/// Admin screen for the home-screen hero carousel.
///
/// Lets the admin upload a banner photo, give it a title, link it to a
/// listing, reorder the slides, and stage a slide as inactive before
/// publishing it. When no banners exist the home carousel falls back to
/// listing-derived slides, so this screen is additive, not required.
class CarouselManagerScreen extends StatefulWidget {
  const CarouselManagerScreen({
    super.key,
    required this.repository,
    required this.cars,
    required this.storage,
  });

  final BannerRepository repository;

  /// Listings available to link a banner to.
  final List<Car> cars;

  final PhotoStorage storage;

  @override
  State<CarouselManagerScreen> createState() => _CarouselManagerScreenState();
}

class _CarouselManagerScreenState extends State<CarouselManagerScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Carousel',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Text(
              'Slides on the home screen',
              style: TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editBanner(null),
        backgroundColor: AppColors.brand,
        foregroundColor: AppColors.textPrimary,
        icon: const Icon(Icons.add_photo_alternate_outlined),
        label: const Text('Add slide'),
      ),
      body: StreamBuilder<List<Banner>>(
        stream: widget.repository.watchBanners(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return _message('Could not load slides.\n${snap.error}');
          }
          final banners = snap.data ?? const <Banner>[];
          if (banners.isEmpty) return _emptyState();
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
            itemCount: banners.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) => _bannerTile(banners, i),
          );
        },
      ),
    );
  }

  Widget _emptyState() => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.view_carousel_outlined,
                size: 56,
                color: AppColors.textFaint,
              ),
              const SizedBox(height: 16),
              const Text(
                'No slides yet',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'The carousel is currently showing your listings. '
                'Add a slide to put your own photo on the home screen.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.textMuted),
              ),
            ],
          ),
        ),
      );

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

  Widget _bannerTile(List<Banner> banners, int index) {
    final banner = banners[index];
    final isFirst = index == 0;
    final isLast = index == banners.length - 1;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: banner.active
              ? AppColors.brand.withValues(alpha: 0.4)
              : AppColors.textFaint,
        ),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.horizontal(
              left: Radius.circular(11),
            ),
            child: SizedBox(
              width: 110,
              height: 78,
              child: _bannerImage(banner.imageUrl),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    banner.title.isEmpty ? 'Untitled slide' : banner.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    banner.active ? 'Live' : 'Hidden',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: banner.active
                          ? Colors.greenAccent
                          : AppColors.textFaint,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Reorder controls. Disabled at the ends so the admin cannot
          // reorder past the list bounds.
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.keyboard_arrow_up, size: 20),
                tooltip: 'Move up',
                onPressed: isFirst ? null : () => _move(banners, index, -1),
              ),
              IconButton(
                icon: const Icon(Icons.keyboard_arrow_down, size: 20),
                tooltip: 'Move down',
                onPressed: isLast ? null : () => _move(banners, index, 1),
              ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined, size: 20),
            tooltip: 'Edit slide',
            onPressed: () => _editBanner(banner),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, size: 20),
            tooltip: 'Delete slide',
            onPressed: () => _deleteBanner(banner),
          ),
        ],
      ),
    );
  }

  Widget _bannerImage(String url) {
    Widget placeholder() => Container(
          color: AppColors.background,
          alignment: Alignment.center,
          child: const Icon(
            Icons.image_not_supported_outlined,
            color: AppColors.textFaint,
            size: 28,
          ),
        );
    if (url.isEmpty) return placeholder();
    return Image.network(
      url,
      fit: BoxFit.cover,
      width: double.infinity,
      errorBuilder: (_, __, ___) => placeholder(),
    );
  }

  Future<void> _move(List<Banner> banners, int index, int delta) async {
    final target = index + delta;
    if (target < 0 || target >= banners.length) return;
    final reordered = List<Banner>.of(banners);
    final moved = reordered.removeAt(index);
    reordered.insert(target, moved);
    try {
      await widget.repository.reorder(reordered);
    } catch (e) {
      if (!mounted) return;
      _toast('Could not reorder: $e');
    }
  }

  Future<void> _deleteBanner(Banner banner) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Delete slide?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: double.infinity,
                height: 110,
                child: _bannerImage(banner.imageUrl),
              ),
            ),
            const SizedBox(height: 12),
            const Text('This slide will be removed from the home screen.'),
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
    if (ok != true) return;
    try {
      await widget.repository.deleteBanner(banner.id);
      await widget.storage.deleteBannerPhotos(banner.id);
      if (!mounted) return;
      _toast('Slide deleted.');
    } catch (e) {
      if (!mounted) return;
      _toast('Could not delete: $e');
    }
  }

  /// Opens the editor for [existing], or a blank one when null.
  Future<void> _editBanner(Banner? existing) async {
    final result = await showDialog<Banner>(
      context: context,
      builder: (_) => BannerEditorDialog(
        existing: existing,
        cars: widget.cars,
        storage: widget.storage,
      ),
    );
    if (result == null) return;
    try {
      if (existing == null) {
        await widget.repository.addBanner(result);
      } else {
        await widget.repository.updateBanner(result);
      }
      if (!mounted) return;
      _toast(existing == null ? 'Slide added.' : 'Slide updated.');
    } catch (e) {
      if (!mounted) return;
      _toast('Could not save: $e');
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}
