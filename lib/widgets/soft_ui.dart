import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

// ======================================================
// LATAR BELAKANG LEMBUT DENGAN BLOB BERGERAK
// ======================================================

class SoftPageBackground extends StatefulWidget {
  final Widget child;
  final bool showBlobs;

  const SoftPageBackground({
    super.key,
    required this.child,
    this.showBlobs = true,
  });

  @override
  State<SoftPageBackground> createState() => _SoftPageBackgroundState();
}

class _SoftPageBackgroundState extends State<SoftPageBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 16),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _blob(double size, Color color, double opacity) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: opacity),
            color.withValues(alpha: 0),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(gradient: AppTheme.softGradient),
        ),
        if (widget.showBlobs)
          AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = _controller.value * math.pi * 2;
              return IgnorePointer(
                child: Stack(
                  children: [
                    Positioned(
                      top: -90 + math.sin(t) * 18,
                      right: -70 + math.cos(t) * 14,
                      child: _blob(260, AppTheme.primaryBlue, 0.10),
                    ),
                    Positioned(
                      bottom: -110 + math.cos(t) * 16,
                      left: -90 + math.sin(t) * 12,
                      child: _blob(320, const Color(0xFF9BC4FF), 0.16),
                    ),
                  ],
                ),
              );
            },
          ),
        widget.child,
      ],
    );
  }
}

// ======================================================
// ANIMASI MASUK (FADE + SLIDE) DENGAN DELAY
// ======================================================

class FadeSlideIn extends StatefulWidget {
  final Widget child;
  final Duration delay;
  final Duration duration;
  final double offsetY;
  final Curve curve;

  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 520),
    this.offsetY = 0.06,
    this.curve = Curves.easeOutCubic,
  });

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );

    final curved = CurvedAnimation(
      parent: _controller,
      curve: widget.curve,
    );

    _fade = curved;
    _slide = Tween<Offset>(
      begin: Offset(0, widget.offsetY),
      end: Offset.zero,
    ).animate(curved);

    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      Future<void>.delayed(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(
        position: _slide,
        child: widget.child,
      ),
    );
  }
}

// ======================================================
// EFEK TEKAN LEMBUT (TANPA MENGAMBIL GESTUR)
// ======================================================

class PressableScale extends StatefulWidget {
  final Widget child;
  final double pressedScale;
  final Duration duration;

  const PressableScale({
    super.key,
    required this.child,
    this.pressedScale = 0.97,
    this.duration = const Duration(milliseconds: 140),
  });

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1,
        duration: widget.duration,
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

// ======================================================
// ANGKA YANG BERGERAK SAAT NILAI BERUBAH
// ======================================================

class AnimatedCounter extends StatelessWidget {
  final num value;
  final String suffix;
  final TextStyle? style;
  final Duration duration;
  final Curve curve;

  const AnimatedCounter({
    super.key,
    required this.value,
    this.suffix = '',
    this.style,
    this.duration = const Duration(milliseconds: 800),
    this.curve = Curves.easeOutCubic,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: value.toDouble()),
      duration: duration,
      curve: curve,
      builder: (context, current, _) {
        return Text(
          '${current.round()}$suffix',
          style: style,
        );
      },
    );
  }
}

// ======================================================
// PROGRESS BAR DENGAN ANIMASI
// ======================================================

class SoftProgressBar extends StatelessWidget {
  final double value;
  final Color? color;
  final Color? backgroundColor;
  final double height;
  final Duration duration;

  const SoftProgressBar({
    super.key,
    required this.value,
    this.color,
    this.backgroundColor,
    this.height = 8,
    this.duration = const Duration(milliseconds: 900),
  });

  @override
  Widget build(BuildContext context) {
    final target = value.clamp(0.0, 1.0);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: target),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, current, _) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(height),
          child: LinearProgressIndicator(
            value: current,
            minHeight: height,
            backgroundColor: backgroundColor ?? AppTheme.softBlue,
            valueColor: AlwaysStoppedAnimation<Color>(
              color ?? AppTheme.primaryBlue,
            ),
          ),
        );
      },
    );
  }
}

// ======================================================
// SHIMMER UNTUK LOADING
// ======================================================

class SoftShimmer extends StatefulWidget {
  final double height;
  final double? width;
  final BorderRadius? borderRadius;

  const SoftShimmer({
    super.key,
    required this.height,
    this.width,
    this.borderRadius,
  });

  @override
  State<SoftShimmer> createState() => _SoftShimmerState();
}

class _SoftShimmerState extends State<SoftShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final shift = _controller.value * 4 - 2;

        return Container(
          width: widget.width ?? double.infinity,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: widget.borderRadius ?? BorderRadius.circular(14),
            gradient: LinearGradient(
              begin: Alignment(shift - 1, 0),
              end: Alignment(shift + 1, 0),
              colors: const [
                Color(0xFFEDF3FC),
                Color(0xFFF9FBFF),
                Color(0xFFEDF3FC),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ======================================================
// INDEKS TAB DENGAN TRANSISI FADE + SLIDE
// ======================================================

class AnimatedIndexedStack extends StatefulWidget {
  final int index;
  final List<Widget> children;
  final Duration duration;

  const AnimatedIndexedStack({
    super.key,
    required this.index,
    required this.children,
    this.duration = const Duration(milliseconds: 240),
  });

  @override
  State<AnimatedIndexedStack> createState() => _AnimatedIndexedStackState();
}

class _AnimatedIndexedStackState extends State<AnimatedIndexedStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  late int _currentIndex = widget.index;
  late int _targetIndex = widget.index;
  bool _switching = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: 1,
    );

    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );

    _fade = curved;
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.018),
      end: Offset.zero,
    ).animate(curved);
  }

  @override
  void didUpdateWidget(covariant AnimatedIndexedStack oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.index != widget.index) {
      _targetIndex = widget.index;
      _runSwitch();
    }
  }

  Future<void> _runSwitch() async {
    if (_switching) return;

    _switching = true;

    while (mounted && _currentIndex != _targetIndex) {
      await _controller.reverse();

      if (!mounted) return;

      setState(() => _currentIndex = _targetIndex);

      await _controller.forward();
    }

    _switching = false;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(
        position: _slide,
        child: IndexedStack(
          index: _currentIndex,
          children: widget.children,
        ),
      ),
    );
  }
}

// ======================================================
// KARTU GRADIENT SERAGAM
// ======================================================

class SoftGradientCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Gradient gradient;
  final double radius;

  const SoftGradientCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(22),
    this.gradient = AppTheme.primaryGradient,
    this.radius = 22,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: AppTheme.softShadow,
      ),
      child: child,
    );
  }
}
