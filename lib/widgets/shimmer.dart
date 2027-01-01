import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// A lightweight shimmer effect. Drives a single [AnimationController] and
/// paints a moving highlight across its child, so loading states feel alive
/// without pulling in a third-party package.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});

  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            // Sweep the highlight from left to right, off-screen at both ends
            // so the band never pops in or out.
            final slide = _controller.value * 2 - 1;
            return LinearGradient(
              begin: Alignment(slide - 0.4, 0),
              end: Alignment(slide + 0.4, 0),
              colors: const [
                Color(0x00FFFFFF),
                Color(0x33FFFFFF),
                Color(0x00FFFFFF),
              ],
            ).createShader(bounds);
          },
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// A single grey block used to sketch out content that is still loading.
class ShimmerBox extends StatelessWidget {
  const ShimmerBox({
    super.key,
    this.height = 16,
    this.width = double.infinity,
    this.radius = 8,
  });

  final double height;
  final double width;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// The skeleton shown in place of a [CarCard] while listings load.
class CarCardSkeleton extends StatelessWidget {
  const CarCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Shimmer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Matches CarCard's 16:10 photo box so the skeleton and the
            // loaded card are the same height.
            AspectRatio(
              aspectRatio: 16 / 10,
              child: ShimmerBox(height: double.infinity, radius: 10),
            ),
            SizedBox(height: 10),
            ShimmerBox(height: 18, width: 180),
            SizedBox(height: 8),
            ShimmerBox(height: 14, width: 110),
            SizedBox(height: 12),
            ShimmerBox(height: 40, radius: 10),
            SizedBox(height: 8),
            ShimmerBox(height: 40, radius: 10),
          ],
        ),
      ),
    );
  }
}

/// A stack of [CarCardSkeleton]s for the initial load.
class CarListSkeleton extends StatelessWidget {
  const CarListSkeleton({super.key, this.count = 3});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [for (var i = 0; i < count; i++) const CarCardSkeleton()],
    );
  }
}
