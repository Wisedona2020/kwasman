import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Auto-advancing banner carousel, replacing the CSS `@keyframes slide` loop.
///
/// The timer pauses while the user is dragging so manual swipes are not
/// fought by the animation, and resumes afterwards.
class BannerCarousel extends StatefulWidget {
  const BannerCarousel({
    super.key,
    required this.assets,
    this.height = 180,
    this.interval = const Duration(seconds: 4),
  });

  final List<String> assets;
  final double height;
  final Duration interval;

  @override
  State<BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends State<BannerCarousel> {
  late final PageController _controller;
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _controller = PageController();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    if (widget.assets.length < 2) return;
    _timer = Timer.periodic(widget.interval, (_) {
      if (!mounted || !_controller.hasClients) return;
      final next = (_index + 1) % widget.assets.length;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOut,
      );
    });
  }

  void _pause() => _timer?.cancel();
  void _resume() => _startTimer();

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.assets.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: widget.height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n is ScrollStartNotification) _pause();
              if (n is ScrollEndNotification) _resume();
              return false;
            },
            child: PageView.builder(
              controller: _controller,
              itemCount: widget.assets.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (context, i) => Image.asset(
                widget.assets[i],
                fit: BoxFit.cover,
                width: double.infinity,
                // Keeps the layout stable if an asset is missing.
                errorBuilder: (context, error, stack) => Container(
                  color: AppColors.surface,
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.image_not_supported_outlined,
                    color: AppColors.textFaint,
                    size: 40,
                  ),
                ),
              ),
            ),
          ),
          if (widget.assets.length > 1)
            Positioned(
              bottom: 10,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < widget.assets.length; i++)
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
        ],
      ),
    );
  }
}
