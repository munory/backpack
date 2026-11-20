import 'package:flutter/material.dart';

import 'theme.dart';

/// How long the whole effect lasts; the light crosses in the first part.
const revealGlowDuration = Duration(milliseconds: 2400);
const _sweepShare = 0.55;

/// Marks a just-added row: a soft band of light passes across it once, like
/// a glint on glass, and leaves a faint warmth that melts away. Plays when
/// [play] turns true (or the row first appears with it on). With "reduce
/// motion" on in the phone's settings, only the warmth fades, no movement.
class RevealGlow extends StatefulWidget {
  const RevealGlow({super.key, required this.play, required this.child});

  final bool play;
  final Widget child;

  @override
  State<RevealGlow> createState() => _RevealGlowState();
}

class _RevealGlowState extends State<RevealGlow> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: revealGlowDuration);

  @override
  void initState() {
    super.initState();
    if (widget.play) _controller.forward();
  }

  @override
  void didUpdateWidget(RevealGlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.play && !oldWidget.play) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = _controller.value;
        if (!_controller.isAnimating || t == 0) return child!;
        final sweep = still ? null : _sweep(t);
        return DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.accent.withValues(alpha: _warmth(t)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: sweep == null
              ? child
              : DecoratedBox(
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), gradient: sweep),
                  child: child,
                ),
        );
      },
    );
  }

  /// A faint tint that holds for the first third, then melts away.
  static double _warmth(double t) => t < 0.35 ? 0.09 : 0.09 * (1 - (t - 0.35) / 0.65);

  /// The band of light, left to right over the first part of the effect,
  /// fading out as it reaches the far edge.
  static Gradient? _sweep(double t) {
    if (t >= _sweepShare) return null;
    final s = Curves.easeOutCubic.transform(t / _sweepShare);
    final strength = s < 0.8 ? 0.26 : 0.26 * (1 - (s - 0.8) / 0.2);
    final glint = AppColors.accent.withValues(alpha: strength);
    final clear = AppColors.accent.withValues(alpha: 0);
    return LinearGradient(
      begin: const Alignment(-1, -0.3),
      end: const Alignment(1, 0.3),
      colors: [clear, glint, clear],
      stops: const [0.32, 0.5, 0.68],
      transform: _Slide(-0.9 + 1.8 * s),
    );
  }
}

/// Moves a gradient sideways by a share of the box's width.
class _Slide extends GradientTransform {
  const _Slide(this.share);

  final double share;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * share, 0, 0);
}
