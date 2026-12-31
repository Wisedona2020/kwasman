import 'dart:async';

import 'package:flutter/material.dart';

import '../models/car.dart';
import '../theme/app_theme.dart';

/// Auto-advancing carousel that showcases real listings across every
/// category, replacing the static banner images.
///
/// The timer pauses while the user is dragging so manual swipes are not
/// fought by the animation, and resumes afterwards.
class BannerCarousel extends StatefulWidget {
  const BannerCarousel({
    super.key,
    required this.listings,
    this.onTap,
    this.height = 180,
    this.interval = const Duration(seconds: 4),
  });

  /// Listings to showcase. Should already be interleaved across categories so
  /// the carousel does not show four cars in a row.
  final List<Car> listings;

  /// Called when a slide is tapped, so the home screen can open the listing.
  final ValueChanged<Car>? onTap;

  final double height;
  final Duration interval;

  @override
  State<BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends State<BannerCarousel> {
  late final PageController _controller;
  Timer? _timer;
  int _index = 0;

  /// True while the user is dragging, so the timer does not fight the gesture.
  bool _userScrolling = false;

  /// True while a programmatic page animation is in flight, so a tick that
  /// lands mid-animation does not stack a second animation on top.
  bool _animating = false;

  @override
  void initState() {
    super.initState();
    _controller = PageController();
    _startTimer();
  }

  @override
  void didUpdateWidget(covariant BannerCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Listings arrive asynchronously and may be replaced by a refresh with the
    // same count but different content, so compare identity, not just length.
    final changed = !_sameListings(oldWidget.listings, widget.listings);
    if (!changed) return;

    // The list may have shrunk below the current page. Clamp the index and
    // move the controller with it, otherwise the next animateToPage starts
    // from a page that no longer exists and PageView asserts.
    final maxIndex = widget.listings.isEmpty ? 0 : widget.listings.length - 1;
    if (_index > maxIndex) {
      _index = maxIndex;
      if (_controller.hasClients) {
        // Jump after the frame so the new itemCount is laid out first.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !_controller.hasClients) return;
          _controller.jumpToPage(_index);
        });
      }
    }
    _startTimer();
  }

  /// Element-wise identity comparison of two listing lists.
  bool _sameListings(List<Car> a, List<Car> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = null;
    if (widget.listings.length < 2) return;
    _timer = Timer.periodic(widget.interval, (_) => _tick());
  }

  void _tick() {
    if (!mounted || _userScrolling || _animating) return;
    if (!_controller.hasClients) return;
    final count = widget.listings.length;
    if (count < 2) return;

    // Derive the current page from the controller rather than trusting
    // _index, which can lag behind a swipe that has not settled yet.
    final page = _controller.page;
    final current = page == null ? _index : page.round();
    final next = (current + 1) % count;

    _animating = true;
    _controller
        .animateToPage(
          next,
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeInOut,
        )
        .whenComplete(() => _animating = false);
  }

  void _pause() {
    _userScrolling = true;
    _timer?.cancel();
    _timer = null;
  }

  void _resume() {
    _userScrolling = false;
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.listings.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: widget.height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          NotificationListener<ScrollNotification>(
            onNotification: (n) {
              // Only react to the PageView's own scroll. Nested scrollables
              // also bubble notifications up here and would restart the timer
              // spuriously.
              if (n.depth != 0) return false;
              if (n is ScrollStartNotification) {
                // A drag by the user pauses; a programmatic animation does not.
                if (n.dragDetails != null) _pause();
              } else if (n is ScrollEndNotification) {
                if (_userScrolling) _resume();
              }
              return false;
            },
            child: PageView.builder(
              controller: _controller,
              itemCount: widget.listings.length,
              onPageChanged: (i) {
                if (i != _index) setState(() => _index = i);
              },
              itemBuilder: (context, i) => _slide(widget.listings[i]),
            ),
          ),
          if (widget.listings.length > 1)
            Positioned(
              bottom: 10,
              left: 0,
              right: 0,
              // The dots are decorative: let taps fall through to the slide
              // underneath instead of being swallowed by this overlay.
              child: IgnorePointer(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < widget.listings.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == _index ? 18 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: i == _index ? AppColors.brand : Colors.white54,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// A single listing slide: photo, category badge, name and price.
  Widget _slide(Car car) {
    final images = car.allImages;
    final image = images.isEmpty ? '' : images.first;
    return GestureDetector(
      onTap: widget.onTap == null ? null : () => widget.onTap!(car),
      child: Stack(
        fit: StackFit.expand,
        children: [
          _listingImage(image),
          // Scrim so the overlaid text stays readable on bright photos.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.black87],
                stops: [0.45, 1.0],
              ),
            ),
          ),
          Positioned(
            left: 15,
            right: 15,
            bottom: 24,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.brand,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    car.category,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  car.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  car.price,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Renders a listing photo from either a bundled asset path or an http(s)
  /// URL. A failed load falls back to a neutral placeholder.
  Widget _listingImage(String source) {
    Widget placeholder(BuildContext context, Object error, StackTrace? stack) =>
        Container(
          color: AppColors.surface,
          alignment: Alignment.center,
          child: const Icon(
            Icons.image_not_supported_outlined,
            color: AppColors.textFaint,
            size: 40,
          ),
        );
    if (source.isEmpty) {
      return Container(
        color: AppColors.surface,
        alignment: Alignment.center,
        child: const Icon(
          Icons.image_not_supported_outlined,
          color: AppColors.textFaint,
          size: 40,
        ),
      );
    }
    final isRemote =
        source.startsWith('http://') || source.startsWith('https://');
    if (isRemote) {
      return Image.network(
        source,
        fit: BoxFit.cover,
        width: double.infinity,
        errorBuilder: placeholder,
      );
    }
    return Image.asset(
      source,
      fit: BoxFit.cover,
      width: double.infinity,
      errorBuilder: placeholder,
    );
  }
}
