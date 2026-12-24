import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// Full-screen brand launcher: the app logo with a shimmer sweep that runs
/// once when the app starts, then fades out to reveal the app underneath.
///
/// [BrandSplashGate] sits above the whole navigator in `MaterialApp.builder`
/// so the splash shows on the first frame, while services keep loading
/// behind it. Total time on screen is under one second.
class BrandSplashGate extends StatefulWidget {
  final Widget child;

  const BrandSplashGate({super.key, required this.child});

  @override
  State<BrandSplashGate> createState() => _BrandSplashGateState();
}

class _BrandSplashGateState extends State<BrandSplashGate> {
  bool _showSplash = true;
  bool _fading = false;

  void _dismiss() {
    if (!mounted || _fading) return;
    setState(() => _fading = true);
    Future.delayed(const Duration(milliseconds: 160), () {
      if (mounted) setState(() => _showSplash = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (_showSplash)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _fading ? 0 : 1,
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOut,
                child: BrandSplash(onFinished: _dismiss),
              ),
            ),
          ),
      ],
    );
  }
}

class BrandSplash extends StatefulWidget {
  final VoidCallback? onFinished;

  const BrandSplash({super.key, this.onFinished});

  @override
  State<BrandSplash> createState() => _BrandSplashState();
}

class _BrandSplashState extends State<BrandSplash>
    with SingleTickerProviderStateMixin {
  static const String _logoAsset = 'assets/images/logo/logo.png';

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 720),
  );

  late final Animation<double> _scale = Tween<double>(begin: 0.88, end: 1)
      .animate(
        CurvedAnimation(
          parent: _controller,
          curve: const Interval(0, 0.5, curve: Curves.easeOutBack),
        ),
      );

  late final Animation<double> _sweep = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.18, 0.92, curve: Curves.easeInOut),
  );

  @override
  void initState() {
    super.initState();
    // Only report a natural finish. A cancel happens in dispose(), when the
    // parent may already be tearing down.
    _controller.forward().then((_) {
      widget.onFinished?.call();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _logoWithShimmer() {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = _sweep.value;
        const band = 0.24;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              Colors.white.withValues(alpha: 0),
              Colors.white.withValues(alpha: 0.92),
              Colors.white.withValues(alpha: 0),
            ],
            stops: [
              (t - band).clamp(0.0, 1.0),
              t.clamp(0.0, 1.0),
              (t + band).clamp(0.0, 1.0),
            ],
          ).createShader(bounds),
          child: child,
        );
      },
      child: Image.asset(
        _logoAsset,
        width: 132,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => const Icon(
          Icons.shopping_bag_rounded,
          size: 110,
          color: AppColors.primary,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.white,
      child: Center(
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.primary.withValues(alpha: 0.14),
                    AppColors.primary.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
            ScaleTransition(scale: _scale, child: _logoWithShimmer()),
          ],
        ),
      ),
    );
  }
}
