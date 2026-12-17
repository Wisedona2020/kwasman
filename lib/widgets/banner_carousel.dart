import 'dart:async';

import 'package:flutter/material.dart';

/// Auto-advancing banner carousel, replacing the CSS `@keyframes slide` loop.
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
            color: const Color(0xFF1E293B),
            alignment: Alignment.center,
            child: const Icon(Icons.image_not_supported_outlined,
                color: Colors.white38, size: 40),
          ),
        ),
      ),
    );
  }
}
