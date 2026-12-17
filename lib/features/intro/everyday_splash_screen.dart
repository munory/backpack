import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../common/theme.dart';

/// Everyday cold-launch splash for returning launches.
/// Starts pixel-locked on the centered 84dp patch icon (matching Android 12+
/// and iOS native launch screens), gently lifts to reveal `Backpack` and the
/// terracotta dashed trail micro-loader, then fades cleanly into [child].
class EverydaySplashScreen extends StatefulWidget {
  const EverydaySplashScreen({
    super.key,
    required this.child,
    this.initialize,
    this.minDisplayDuration = const Duration(milliseconds: 900),
    this.wordmark = 'Backpack',
  });

  final Widget child;
  final Future<void> Function()? initialize;
  final Duration minDisplayDuration;
  final String wordmark;

  @override
  State<EverydaySplashScreen> createState() => _EverydaySplashScreenState();
}

class _EverydaySplashScreenState extends State<EverydaySplashScreen> with TickerProviderStateMixin {
  late final AnimationController _entrance;
  late final AnimationController _exit;
  bool _dismissed = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
    _exit = AnimationController(vsync: this, duration: const Duration(milliseconds: 280));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _entrance.value = 1.0;
    } else {
      _entrance.forward();
    }
    unawaited(_runBootstrap(reduceMotion: reduceMotion));
  }

  Future<void> _runBootstrap({required bool reduceMotion}) async {
    final hold = reduceMotion
        ? (widget.minDisplayDuration < const Duration(milliseconds: 300)
            ? widget.minDisplayDuration
            : const Duration(milliseconds: 300))
        : widget.minDisplayDuration;
    await Future.wait([
      if (hold > Duration.zero) Future<void>.delayed(hold),
      if (widget.initialize != null) widget.initialize!(),
    ]);
    if (!mounted) return;
    if (!reduceMotion) {
      await _exit.forward();
    }
    if (mounted) {
      setState(() => _dismissed = true);
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    _exit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark;
    final bg = AppColors.background;
    final ink = AppColors.textPrimary;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (!_dismissed)
          AnimatedBuilder(
            animation: Listenable.merge([_entrance, _exit]),
            builder: (context, _) {
              final lift = reduceMotion ? 0.0 : Curves.easeOutQuart.transform(_entrance.value);
              final fadeOut = reduceMotion ? 1.0 : 1.0 - Curves.easeOutCubic.transform(_exit.value);
              final wordmarkOpacity = reduceMotion
                  ? 1.0
                  : Curves.easeOutCubic.transform(((_entrance.value - 0.12) / 0.88).clamp(0.0, 1.0));
              final loaderOpacity = reduceMotion
                  ? 1.0
                  : Curves.easeOutCubic.transform(((_entrance.value - 0.24) / 0.76).clamp(0.0, 1.0));

              return AnnotatedRegion<SystemUiOverlayStyle>(
                value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
                child: Opacity(
                  opacity: fadeOut,
                  child: ColoredBox(
                    color: bg,
                    child: SafeArea(
                      child: MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.4,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Transform.translate(
                              offset: Offset(0, -18 * lift - 14 * _exit.value),
                              child: Transform.scale(
                                scale: 1.0 - 0.05 * _exit.value,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    BackpackPatchIcon(size: 84, isDark: isDark),
                                    const SizedBox(height: 18),
                                    Opacity(
                                      opacity: wordmarkOpacity,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          widget.wordmark,
                                          maxLines: 1,
                                          style: TextStyle(
                                            fontFamily: accentFont,
                                            fontSize: 28,
                                            fontWeight: FontWeight.w500,
                                            letterSpacing: -0.3,
                                            color: ink,
                                            decoration: TextDecoration.none,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 18),
                                    Opacity(
                                      opacity: loaderOpacity,
                                      child: BackpackTrailLoader(isDark: isDark),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

/// Vector-rendered 5Б Roll-Top backpack emblem.
/// With [showTile] = true (default, used on EverydaySplashScreen) it renders on
/// the fresh Warm Parchment app-icon tile; with [showTile] = false (used on the
/// dark Twilight intro) it floats directly over the sky with no square box.
class BackpackPatchIcon extends StatelessWidget {
  const BackpackPatchIcon({
    super.key,
    this.size = 80,
    this.isDark,
    this.showTile = true,
  });

  final double size;
  final bool? isDark;
  final bool showTile;

  @override
  Widget build(BuildContext context) {
    final dark = isDark ?? AppColors.isDark;
    if (!showTile) {
      return CustomPaint(
        size: Size.square(size),
        painter: _BackpackPatchPainter(isDark: dark, showTile: false),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.235),
        boxShadow: [
          BoxShadow(
            color: dark ? Colors.black.withValues(alpha: 0.45) : const Color(0xFF423A2A).withValues(alpha: 0.22),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.235),
        child: CustomPaint(
          size: Size.square(size),
          painter: _BackpackPatchPainter(isDark: dark, showTile: true),
        ),
      ),
    );
  }
}

class _BackpackPatchPainter extends CustomPainter {
  const _BackpackPatchPainter({required this.isDark, this.showTile = true});
  final bool isDark;
  final bool showTile;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 100.0;
    canvas.save();
    canvas.scale(s);
    paintWarmParchmentPatch(
      canvas,
      isDark: isDark,
      includeBackground: showTile,
      floatingOnDark: !showTile && isDark,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BackpackPatchPainter oldDelegate) =>
      oldDelegate.isDark != isDark || oldDelegate.showTile != showTile;
}

/// Renders the approved 5Б "Ролл-топ с горами в кармане" icon on clean Warm
/// Parchment (#F3EBD9 → #D9CBB0) — or as a floating tile-free Twilight emblem
/// when [includeBackground] is false and [floatingOnDark] is true.
void paintWarmParchmentPatch(
  Canvas canvas, {
  required bool isDark,
  bool includeBackground = true,
  bool includeStitch = false,
  bool floatingOnDark = false,
  double sunScale = 1.0,
}) {
  if (includeBackground) {
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 100, 100),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFFF5EEDD), Color(0xFFDBCDB2)]
              : const [Color(0xFFF3EBD9), Color(0xFFD9CBB0)],
        ).createShader(const Rect.fromLTWH(0, 0, 100, 100)),
    );
  }

  final terracotta = floatingOnDark ? const Color(0xFFD6704C) : const Color(0xFFC96846);
  const collarCrease = Color(0xFF9A472B);
  final pineBody = floatingOnDark ? const Color(0xFF547252) : const Color(0xFF3B533B);
  const skyCream = Color(0xFFF5EFE2);
  const mtnBack = Color(0xFF86A19C);
  const mtnFront = Color(0xFF3B523A);
  const snowWhite = Color(0xFFFAF6EC);

  // Soft dusk drop shadow when floating tile-free over the Twilight intro sky
  if (floatingOnDark) {
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.42)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5.5);
    canvas.save();
    canvas.translate(0, 3.5);
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(21, 15, 58, 15.5), const Radius.circular(7.5)),
      shadowPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(27, 28.5)
        ..lineTo(73, 28.5)
        ..lineTo(75.5, 74)
        ..cubicTo(75.5, 80.5, 71, 84.5, 64.5, 84.5)
        ..lineTo(35.5, 84.5)
        ..cubicTo(29, 84.5, 24.5, 80.5, 24.5, 74)
        ..close(),
      shadowPaint,
    );
    canvas.restore();
  }

  // Draw the roll-top backpack inside a saveLayer so negative-space cutouts
  // around the collar and center compression strap punch clean transparency
  // down to the live Warm Parchment gradient (or Twilight sky when floating).
  canvas.saveLayer(const Rect.fromLTWH(0, 0, 100, 100), Paint());

  // Hip-belt wings flaring cleanly on both sides
  final leftWing = Path()
    ..moveTo(26, 59)
    ..lineTo(15.5, 63.5)
    ..cubicTo(13.5, 64.5, 13.5, 74, 16.5, 76)
    ..lineTo(27, 78)
    ..close();
  final rightWing = Path()
    ..moveTo(74, 59)
    ..lineTo(84.5, 63.5)
    ..cubicTo(86.5, 64.5, 86.5, 74, 83.5, 76)
    ..lineTo(73, 78)
    ..close();
  final wingPaint = Paint()..color = terracotta;
  canvas.drawPath(leftWing, wingPaint);
  canvas.drawPath(rightWing, wingPaint);

  // Structured alpine trekking pack body
  final bodyPath = Path()
    ..moveTo(27, 28.5)
    ..lineTo(73, 28.5)
    ..lineTo(75.5, 74)
    ..cubicTo(75.5, 80.5, 71, 84.5, 64.5, 84.5)
    ..lineTo(35.5, 84.5)
    ..cubicTo(29, 84.5, 24.5, 80.5, 24.5, 74)
    ..close();
  canvas.drawPath(bodyPath, Paint()..color = pineBody);

  // Rolled-top collar with crisp negative-space separation
  final collarRRect = RRect.fromRectAndRadius(
    const Rect.fromLTWH(21, 15, 58, 15.5),
    const Radius.circular(7.5),
  );
  canvas.drawRRect(
    collarRRect,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..blendMode = BlendMode.clear,
  );
  canvas.drawRRect(collarRRect, Paint()..color = terracotta);
  canvas.drawLine(
    const Offset(28, 22.5),
    const Offset(72, 22.5),
    Paint()
      ..color = collarCrease.withValues(alpha: 0.45)
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round,
  );

  // Center compression strap & buckle coming down from roll-top
  final strapRRect = RRect.fromRectAndRadius(
    const Rect.fromLTWH(45.8, 24, 8.4, 19.5),
    const Radius.circular(4.2),
  );
  canvas.drawRRect(
    strapRRect,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..blendMode = BlendMode.clear,
  );
  canvas.drawRRect(strapRRect, Paint()..color = skyCream);
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(47.6, 33, 4.8, 4.0),
      const Radius.circular(1.4),
    ),
    Paint()..color = terracotta,
  );

  // Front pocket with Backpack's signature mountains, snow cap & terracotta sun
  final pocketRRect = RRect.fromRectAndRadius(
    const Rect.fromLTWH(31, 47.5, 38, 31.5),
    const Radius.circular(6.5),
  );
  canvas.save();
  canvas.clipRRect(pocketRRect);

  canvas.drawRect(const Rect.fromLTWH(31, 47.5, 38, 31.5), Paint()..color = skyCream);

  final sr = (4.4 * sunScale).clamp(0.0, 6.5);
  if (sr > 0.1) {
    canvas.drawCircle(const Offset(60, 55.5), sr, Paint()..color = terracotta);
  }

  // Far misty mountain peak
  canvas.drawPath(
    Path()
      ..moveTo(44, 80)
      ..lineTo(58.5, 60)
      ..lineTo(71, 80)
      ..close(),
    Paint()..color = mtnBack,
  );

  // Foreground pine mountain + zero-fringe snow cap: draw the snow triangle
  // first extending slightly under the snowline, then draw the lower pine
  // silhouette on top so no dark antialiasing fringe leaks along the white peak.
  canvas.drawPath(
    Path()
      ..moveTo(45.5, 55.5)
      ..lineTo(37.08, 68.0)
      ..lineTo(53.92, 68.0)
      ..close(),
    Paint()..color = snowWhite,
  );
  canvas.drawPath(
    Path()
      ..moveTo(29, 80)
      ..lineTo(38.56, 65.8)
      ..lineTo(42.2, 63.6)
      ..lineTo(45.5, 66.5)
      ..lineTo(48.8, 63.6)
      ..lineTo(52.44, 65.8)
      ..lineTo(62, 80)
      ..close(),
    Paint()..color = mtnFront,
  );

  canvas.restore(); // pocket clip
  canvas.restore(); // saveLayer
}

/// Reusable terracotta dashed hiking-trail micro-loader.
/// Respects system "Reduce motion" by holding a calm static trail state.
class BackpackTrailLoader extends StatefulWidget {
  const BackpackTrailLoader({super.key, this.width = 132, this.isDark});

  final double width;
  final bool? isDark;

  @override
  State<BackpackTrailLoader> createState() => _BackpackTrailLoaderState();
}

class _BackpackTrailLoaderState extends State<BackpackTrailLoader> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 950));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextReduce = MediaQuery.disableAnimationsOf(context);
    if (nextReduce != _reduceMotion || (!_reduceMotion && !_ctrl.isAnimating)) {
      _reduceMotion = nextReduce;
      if (_reduceMotion) {
        _ctrl.stop();
        _ctrl.value = 0.72;
      } else {
        _ctrl.repeat();
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = widget.isDark ?? AppColors.isDark;
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) => CustomPaint(
        size: Size(widget.width, 26),
        painter: _TrailLoaderPainter(
          progress: _reduceMotion ? 0.72 : Curves.easeInOutCubic.transform(_ctrl.value),
          isDark: dark,
        ),
      ),
    );
  }
}

class _TrailLoaderPainter extends CustomPainter {
  const _TrailLoaderPainter({required this.progress, required this.isDark});
  final double progress;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final trackW = size.width - 18;
    final baseY = size.height * 0.66;
    final accent = isDark ? const Color(0xFFE38A63) : const Color(0xFFC86848);
    final guideCol = isDark
        ? const Color(0xFFEFE5CF).withValues(alpha: 0.16)
        : const Color(0xFF423A2A).withValues(alpha: 0.16);
    final peakIdle = isDark
        ? const Color(0xFFEFE5CF).withValues(alpha: 0.42)
        : const Color(0xFF423A2A).withValues(alpha: 0.42);

    Offset pt(double u) =>
        Offset(4 + u * trackW, baseY - math.sin(u * math.pi) * 6.5 - math.sin(u * math.pi * 2) * 3.2);

    // Faint guide dashes
    final guidePaint = Paint()
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..color = guideCol;
    for (var i = 0; i < 24; i += 2) {
      canvas.drawLine(pt(i / 24.0), pt((i + 1) / 24.0), guidePaint);
    }

    // Active stitching terracotta dashes
    final activeN = math.max(1, (progress * 24).floor());
    final activePaint = Paint()
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = accent;
    for (var i = 0; i < activeN; i += 2) {
      canvas.drawLine(pt(i / 24.0), pt(math.min(1.0, (i + 1.1) / 24.0)), activePaint);
    }

    // Miniature mountain peak triangle at the end of the trail
    final endP = pt(1.0);
    canvas.drawPath(
      Path()
        ..moveTo(endP.dx + 8, endP.dy - 5.5)
        ..lineTo(endP.dx + 13, endP.dy + 3.5)
        ..lineTo(endP.dx + 3, endP.dy + 3.5)
        ..close(),
      Paint()..color = progress > 0.90 ? accent : peakIdle,
    );

    // Glowing terracotta dot gliding along the mini-trail
    final dot = pt(progress);
    canvas.drawCircle(dot, 7.0, Paint()..color = accent.withValues(alpha: 0.25));
    canvas.drawCircle(dot, 3.4, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant _TrailLoaderPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.isDark != isDark;
}
