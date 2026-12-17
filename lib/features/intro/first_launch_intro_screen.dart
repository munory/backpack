import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../common/l10n.dart';
import '../../common/theme.dart';
import 'intro_audio.dart';

/// 8.6-second Twilight ("Сумерки") Warm Vintage Papercraft First-Launch Intro (V8.2).
/// Always renders in the atmospheric twilight palette so the unfolding vintage map,
/// glowing brass compass, 3D vortex, and cardboard cliff diorama feel rich and
/// cinematic regardless of system light/dark mode.
///
/// Performance architecture:
/// - Static vintage map, folded cover, brass compass dial, and sculpted cloud
///   cluster are rasterized ONCE into GPU `ui.Image` textures per viewport size.
/// - Heavy `CustomPainter` layers repaint directly off `Listenable.merge` inside
///   `RepaintBoundary` without rebuilding the Flutter widget tree per frame.
/// - Zero `canvas.drawShadow()` or `TextPainter.layout()` calls inside per-frame loops.
class FirstLaunchIntroScreen extends StatefulWidget {
  const FirstLaunchIntroScreen({
    super.key,
    required this.onComplete,
    this.finaleImage = const AssetImage('assets/intro/frame5_clean.jpg'),
    this.initialTimeSeconds,
    this.enableHaptics = true,
    this.enableAudio = true,
  });

  final VoidCallback onComplete;
  final ImageProvider? finaleImage;

  /// Optional fixed timeline position in seconds (0..8.6) for layout checks.
  final double? initialTimeSeconds;
  final bool enableHaptics;
  final bool enableAudio;

  @override
  State<FirstLaunchIntroScreen> createState() => _FirstLaunchIntroScreenState();
}

class _FirstLaunchIntroScreenState extends State<FirstLaunchIntroScreen> with TickerProviderStateMixin {
  static const _totalSeconds = 8.6;
  static const _v7Shift = 1.94;

  // Always Twilight ("Сумерки") palette for the intro film.
  static const _bg = Color(0xFF1D1815);
  static const _accent = Color(0xFFE38A63);
  static const _textPrimary = Color(0xFFEFE5CF);

  late final AnimationController _timeline;
  late final AnimationController _ambient;
  late final Listenable _paintClock;

  final _IntroTextureCache _textures = _IntroTextureCache();
  Size _lastBakedSize = Size.zero;

  bool _started = false;
  bool _precached = false;
  bool _audioStarted = false;
  bool _compassHaptic = false;
  bool _vortexHaptic = false;
  bool _emergeHaptic = false;

  // Discrete UI state so outer chrome only rebuilds on transitions, never 120x/sec.
  bool _showSkip = false;
  bool _showCta = false;
  bool _hideProgress = false;
  bool _actsFinished = false;

  @override
  void initState() {
    super.initState();
    _timeline = AnimationController(vsync: this, duration: const Duration(milliseconds: 8600))
      ..addListener(_onTimelineTick);
    _ambient = AnimationController(vsync: this, duration: const Duration(seconds: 60));
    _paintClock = Listenable.merge([_timeline, _ambient, _textures]);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precached && widget.finaleImage != null) {
      _precached = true;
      unawaited(precacheImage(widget.finaleImage!, context).catchError((_) {}));
    }
    if (_started) return;
    _started = true;

    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (widget.initialTimeSeconds != null) {
      _timeline.value = (widget.initialTimeSeconds! / _totalSeconds).clamp(0.0, 1.0);
      _syncDiscreteChrome(reduceMotion: reduceMotion, notify: false);
      return;
    }
    if (reduceMotion) {
      _timeline.value = 1.0;
      _syncDiscreteChrome(reduceMotion: true, notify: false);
      return;
    }
    _ambient.repeat();
    _timeline.forward();
    if (widget.enableAudio) {
      _audioStarted = true;
      unawaited(IntroAudioPlayer.play());
    }
  }

  void _syncDiscreteChrome({required bool reduceMotion, bool notify = true}) {
    final t = _timeline.value * _totalSeconds;
    final vt = t - _v7Shift;
    final nextSkip = !reduceMotion && t >= 0.55 && t < 7.15;
    final nextCta = reduceMotion || vt >= 5.45;
    final nextHideProg = t >= 7.85;
    final nextActsFinished = reduceMotion || vt >= 4.85;
    if (nextActsFinished && !_actsFinished) {
      // Act 0/I/II map, compass & cloud layers are gone — free their GPU textures early.
      _textures.releaseAll();
    }
    if (nextSkip != _showSkip ||
        nextCta != _showCta ||
        nextHideProg != _hideProgress ||
        nextActsFinished != _actsFinished) {
      if (notify && mounted) {
        setState(() {
          _showSkip = nextSkip;
          _showCta = nextCta;
          _hideProgress = nextHideProg;
          _actsFinished = nextActsFinished;
        });
      } else {
        _showSkip = nextSkip;
        _showCta = nextCta;
        _hideProgress = nextHideProg;
        _actsFinished = nextActsFinished;
      }
    }
  }

  void _onTimelineTick() {
    final t = _timeline.value * _totalSeconds;
    _syncDiscreteChrome(reduceMotion: false);
    if (!widget.enableHaptics) return;
    if (!_compassHaptic && t >= 1.22) {
      _compassHaptic = true;
      HapticFeedback.selectionClick();
    }
    if (!_vortexHaptic && t >= 3.80) {
      _vortexHaptic = true;
      HapticFeedback.lightImpact();
    }
    if (!_emergeHaptic && t >= 5.92) {
      _emergeHaptic = true;
      HapticFeedback.mediumImpact();
    }
  }

  void _ensureTextures(Size size, double dpr) {
    if (size.isEmpty || size == _lastBakedSize) return;
    _lastBakedSize = size;
    // Cap texture DPR to 2.0: crystal clear on 1440p screens while keeping GPU upload ultra-fast.
    final texDpr = dpr.clamp(1.0, 2.0);
    unawaited(_textures.bake(size, texDpr));
  }

  void _handleComplete() {
    if (_audioStarted) {
      _audioStarted = false;
      unawaited(IntroAudioPlayer.stop());
    }
    widget.onComplete();
  }

  @override
  void dispose() {
    if (_audioStarted) {
      _audioStarted = false;
      unawaited(IntroAudioPlayer.stop());
    }
    _timeline.dispose();
    _ambient.dispose();
    _textures.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final dpr = MediaQuery.devicePixelRatioOf(context);

    // Build static cliff image once so animations never rebuild it!
    final staticCliffBackground = RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (widget.finaleImage != null)
            Image(
              image: widget.finaleImage!,
              fit: BoxFit.cover,
              alignment: Alignment.bottomCenter,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => const CustomPaint(painter: _PapercraftFinaleFallbackPainter()),
            )
          else
            const CustomPaint(painter: _PapercraftFinaleFallbackPainter()),
          // Twilight ("Сумерки") cozy cocoa sky wash over the cliff diorama
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFF1D1714).withValues(alpha: 0.86),
                  const Color(0xFF261D18).withValues(alpha: 0.56),
                  const Color(0xFF201712).withValues(alpha: 0.34),
                ],
                stops: const [0.0, 0.45, 1.0],
              ),
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: _bg,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            final isWide = size.width > size.height * 0.92;
            if (!reduceMotion && !_actsFinished) {
              _ensureTextures(size, dpr);
            }

            Widget buildBrandLockup({required double wordmarkSize}) {
              return MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.35,
                child: AnimatedBuilder(
                  animation: _timeline,
                  builder: (context, _) {
                    final vt = _timeline.value * _totalSeconds - _v7Shift;
                    if (!reduceMotion && vt < 4.25) return const SizedBox.shrink();
                    final brandT = reduceMotion ? 1.0 : _easeOutQuart(_seg(vt, 4.30, 5.25));
                    final ruleT = reduceMotion ? 1.0 : _easeOutCubic(_seg(vt, 4.65, 5.32));
                    final tagT = reduceMotion ? 1.0 : _easeOutCubic(_seg(vt, 4.85, 5.65));
                    final sheenT = reduceMotion ? 0.0 : _seg(vt, 5.05, 6.05);

                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (brandT > 0.005)
                          Opacity(
                            opacity: brandT,
                            child: Transform.translate(
                              offset: Offset(0, (1 - brandT) * 14),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: _WordmarkWithSunriseSheen(
                                  text: 'Backpack',
                                  color: _textPrimary,
                                  fontSize: wordmarkSize,
                                  letterSpacing: _lerp(6.0, -0.4, brandT),
                                  sheenProgress: sheenT,
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(height: 10),
                        Opacity(
                          opacity: brandT,
                          child: Container(
                            width: 52.0 * ruleT,
                            height: 2.5,
                            decoration: BoxDecoration(
                              color: _accent,
                              borderRadius: BorderRadius.circular(1.25),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (tagT > 0.005)
                          Opacity(
                            opacity: tagT,
                            child: Transform.translate(
                              offset: Offset(0, (1 - tagT) * 10),
                              child: Text(
                                l.introPrompt,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontFamily: appFont,
                                  fontSize: 18.5,
                                  fontWeight: FontWeight.w500,
                                  color: _textPrimary,
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              );
            }

            Widget buildCtaButton({required double maxWidth}) {
              return AnimatedOpacity(
                opacity: _showCta ? 1.0 : 0.0,
                duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 450),
                curve: Curves.easeOutCubic,
                child: AnimatedSlide(
                  offset: _showCta ? Offset.zero : const Offset(0, 0.24),
                  duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 480),
                  curve: Curves.easeOutCubic,
                  child: IgnorePointer(
                    ignoring: !_showCta,
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.3,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: maxWidth),
                          child: SizedBox(
                            width: double.infinity,
                            height: 52,
                            child: FilledButton(
                              onPressed: _handleComplete,
                              style: FilledButton.styleFrom(
                                backgroundColor: _accent,
                                foregroundColor: Colors.white,
                                elevation: 6,
                                shadowColor: Colors.black.withValues(alpha: 0.35),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: Text(
                                      l.introAction,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: appFont,
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Icon(Icons.arrow_forward_rounded, size: 19),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }

            final wideDioramaCard = DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.45),
                    blurRadius: 34,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    staticCliffBackground,
                    RepaintBoundary(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _FinaleLivingOverlayPainter(
                            timeline: _timeline,
                            ambient: _ambient,
                            repaint: _paintClock,
                            totalSeconds: _totalSeconds,
                            v7Shift: _v7Shift,
                            reduceMotion: reduceMotion,
                            showSkyContours: false,
                          ),
                        ),
                      ),
                    ),
                    IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color: const Color(0xFFEFE5CF).withValues(alpha: 0.16),
                            width: 1.2,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );

            return Stack(
              fit: StackFit.expand,
              children: [
                // Layer 1: Act 0, I & II — Unfolding Twilight Map -> Brass Compass -> Trail -> 3D Vortex
                if (!reduceMotion && !_actsFinished)
                  RepaintBoundary(
                    child: CustomPaint(
                      painter: _VintageMapVortexPainter(
                        timeline: _timeline,
                        ambient: _ambient,
                        textures: _textures,
                        repaint: _paintClock,
                        totalSeconds: _totalSeconds,
                        v7Shift: _v7Shift,
                      ),
                    ),
                  ),

                // Layer 2 & 3 & 4 & 8: Act III Finale — Portrait full-bleed vs Landscape 2-column poster
                if (!isWide) ...[
                  // Portrait: Full-bleed Cardboard Cliff Diorama
                  AnimatedBuilder(
                    animation: _timeline,
                    child: staticCliffBackground,
                    builder: (context, child) {
                      final vt = _timeline.value * _totalSeconds - _v7Shift;
                      final emergeU = reduceMotion ? 1.0 : _easeOutCubic(_seg(vt, 3.78, 4.10));
                      if (emergeU <= 0.005) return const SizedBox.shrink();
                      final dropFlash = reduceMotion
                          ? 0.0
                          : (vt >= 4.08 && vt < 5.35 ? math.exp(-(vt - 4.08) * 3.0) : 0.0);
                      final settleScale = reduceMotion ? 1.0 : _lerp(1.13, 1.005, _easeOutQuart(_seg(vt, 3.85, 6.10)));
                      final settleY = reduceMotion ? 0.0 : _lerp(12.0, 0.0, _easeOutCubic(_seg(vt, 3.85, 6.10)));
                      return Opacity(
                        opacity: emergeU,
                        child: Transform.scale(
                          scale: settleScale * (1.0 + dropFlash * 0.015),
                          child: Transform.translate(
                            offset: Offset(0, settleY),
                            child: child,
                          ),
                        ),
                      );
                    },
                  ),
                  RepaintBoundary(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _FinaleLivingOverlayPainter(
                          timeline: _timeline,
                          ambient: _ambient,
                          repaint: _paintClock,
                          totalSeconds: _totalSeconds,
                          v7Shift: _v7Shift,
                          reduceMotion: reduceMotion,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: topInset + (size.height * 0.105).clamp(44.0, 96.0),
                    left: 24,
                    right: 24,
                    child: buildBrandLockup(wordmarkSize: 48),
                  ),
                  Positioned(
                    left: 24,
                    right: 24,
                    bottom: bottomInset + 24,
                    child: buildCtaButton(maxWidth: 360),
                  ),
                ] else ...[
                  // Landscape / wide tablet: Twilight ambient backdrop + intact portrait diorama on left + brand & CTA on right
                  AnimatedBuilder(
                    animation: _timeline,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFF201A16), Color(0xFF2C231D), Color(0xFF1A1512)],
                            ),
                          ),
                        ),
                        RepaintBoundary(
                          child: IgnorePointer(
                            child: CustomPaint(
                              painter: _FinaleLivingOverlayPainter(
                                timeline: _timeline,
                                ambient: _ambient,
                                repaint: _paintClock,
                                totalSeconds: _totalSeconds,
                                v7Shift: _v7Shift,
                                reduceMotion: reduceMotion,
                                skyContoursOnly: true,
                              ),
                            ),
                          ),
                        ),
                        SafeArea(
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 920),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: size.width >= 760 ? 36 : 20,
                                  vertical: size.height >= 500 ? 28 : 14,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Expanded(
                                      flex: 11,
                                      child: Center(
                                        child: AspectRatio(
                                          aspectRatio: 0.62,
                                          child: wideDioramaCard,
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: size.width >= 760 ? 36 : 20),
                                    Expanded(
                                      flex: 12,
                                      child: Center(
                                        child: SingleChildScrollView(
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              buildBrandLockup(wordmarkSize: size.height >= 500 ? 52 : 44),
                                              SizedBox(height: size.height >= 500 ? 32 : 20),
                                              buildCtaButton(maxWidth: 300),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    builder: (context, child) {
                      final vt = _timeline.value * _totalSeconds - _v7Shift;
                      final emergeU = reduceMotion ? 1.0 : _easeOutCubic(_seg(vt, 3.78, 4.10));
                      if (emergeU <= 0.005) return const SizedBox.shrink();
                      final settleScale = reduceMotion ? 1.0 : _lerp(1.04, 1.0, _easeOutQuart(_seg(vt, 3.85, 6.10)));
                      return Opacity(
                        opacity: emergeU,
                        child: Transform.scale(scale: settleScale, child: child),
                      );
                    },
                  ),
                ],

                // Layer 5: Volumetric Twilight Cotton-Wool Cloud Flythrough (GPU textured!)
                if (!reduceMotion && !_actsFinished)
                  RepaintBoundary(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _CloudPartingPainter(
                          timeline: _timeline,
                          textures: _textures,
                          repaint: Listenable.merge([_timeline, _textures]),
                          totalSeconds: _totalSeconds,
                          v7Shift: _v7Shift,
                        ),
                      ),
                    ),
                  ),

                // Layer 6: Top Hairline Progress Bar (tiny isolated AnimatedBuilder)
                if (!reduceMotion)
                  Positioned(
                    top: topInset + 10,
                    left: 22,
                    right: 22,
                    child: AnimatedOpacity(
                      opacity: _hideProgress ? 0 : 1,
                      duration: const Duration(milliseconds: 300),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: SizedBox(
                          height: 2.5,
                          child: AnimatedBuilder(
                            animation: _timeline,
                            builder: (context, _) => LinearProgressIndicator(
                              value: _timeline.value.clamp(0.0, 1.0),
                              backgroundColor: const Color(0xFFFAF2E1).withValues(alpha: 0.20),
                              valueColor: const AlwaysStoppedAnimation(_accent),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                // Layer 7: Top-Right Skip Pill
                Positioned(
                  top: topInset + 22,
                  right: 18,
                  child: AnimatedOpacity(
                    opacity: _showSkip ? 0.90 : 0.0,
                    duration: const Duration(milliseconds: 260),
                    child: IgnorePointer(
                      ignoring: !_showSkip,
                      child: MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.25,
                        child: TextButton(
                          onPressed: _handleComplete,
                          style: TextButton.styleFrom(
                            backgroundColor: const Color(0xFF26201B).withValues(alpha: 0.72),
                            foregroundColor: const Color(0xFFFAF2E1),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          ),
                          child: Text(
                            l.introSkip,
                            style: const TextStyle(fontFamily: appFont, fontSize: 12.5, fontWeight: FontWeight.w500),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _WordmarkWithSunriseSheen extends StatelessWidget {
  const _WordmarkWithSunriseSheen({
    required this.text,
    required this.color,
    required this.fontSize,
    required this.letterSpacing,
    required this.sheenProgress,
  });

  final String text;
  final Color color;
  final double fontSize;
  final double letterSpacing;
  final double sheenProgress;

  @override
  Widget build(BuildContext context) {
    final child = Text(
      text,
      maxLines: 1,
      style: TextStyle(
        fontFamily: accentFont,
        fontSize: fontSize,
        height: 1.12,
        fontWeight: FontWeight.w500,
        letterSpacing: letterSpacing,
        color: color,
      ),
    );
    if (sheenProgress <= 0.01 || sheenProgress >= 0.99) return child;
    final pos = _lerp(-0.4, 1.4, _easeInOutCubic(sheenProgress));
    final sheenColor = Color.lerp(color, const Color(0xFFFDE1BE), 0.78)!;
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [color, sheenColor, color],
        stops: [(pos - 0.22).clamp(0.0, 1.0), pos.clamp(0.0, 1.0), (pos + 0.22).clamp(0.0, 1.0)],
      ).createShader(bounds),
      child: child,
    );
  }
}

// =============================================================================
// PRE-BAKED GPU TEXTURE CACHE (Zero per-frame blurs, gradients, or TextPainters!)
// =============================================================================
class _IntroTextureCache extends ChangeNotifier {
  ui.Image? mapImage;
  ui.Image? coverImage;
  ui.Image? compassDialImage;
  ui.Image? cloudClusterImage;
  double compassPadding = 24.0;
  double compassRadius = 50.0;
  Size bakedSize = Size.zero;
  double bakedDpr = 1.0;

  bool _disposed = false;
  int _generation = 0;

  Future<void> bake(Size size, double dpr) async {
    final gen = ++_generation;
    final w = size.width;
    final h = size.height;
    final pxW = math.max(1, (w * dpr).round());
    final pxH = math.max(1, (h * dpr).round());
    final coverPxW = math.max(1, (w * 0.5 * dpr).round());
    final coverPxH = math.max(1, (h * 0.34 * dpr).round());
    final compassSpan = (compassRadius + compassPadding) * 2;
    final compassPx = math.max(1, (compassSpan * dpr).round());

    // 1. Bake Twilight Vintage Map
    final mapRec = ui.PictureRecorder();
    final mapCanvas = Canvas(mapRec, Rect.fromLTWH(0, 0, pxW.toDouble(), pxH.toDouble()));
    mapCanvas.scale(dpr);
    _drawTwilightVintageMap(mapCanvas, w, h);
    final mapPic = mapRec.endRecording();
    final nextMap = await mapPic.toImage(pxW, pxH);
    mapPic.dispose();

    // 2. Bake Weathered Vintage Folded Cover
    final coverRec = ui.PictureRecorder();
    final coverCanvas = Canvas(coverRec, Rect.fromLTWH(0, 0, coverPxW.toDouble(), coverPxH.toDouble()));
    coverCanvas.scale(dpr);
    _drawTwilightFoldedCover(coverCanvas, w * 0.5, h * 0.34);
    final coverPic = coverRec.endRecording();
    final nextCover = await coverPic.toImage(coverPxW, coverPxH);
    coverPic.dispose();

    // 3. Bake Antique Brass Pocket Compass Dial (everything except the moving needle!)
    final compRec = ui.PictureRecorder();
    final compCanvas = Canvas(compRec, Rect.fromLTWH(0, 0, compassPx.toDouble(), compassPx.toDouble()));
    compCanvas.scale(dpr);
    _drawAntiqueBrassCompassDial(compCanvas, compassSpan * 0.5, compassSpan * 0.5, compassRadius);
    final compPic = compRec.endRecording();
    final nextComp = await compPic.toImage(compassPx, compassPx);
    compPic.dispose();

    // 4. Bake Sculpted Twilight Cotton-Wool Cloud Cluster (reused 4× per frame at 0.1ms!)
    const cloudW = 280;
    const cloudH = 180;
    final cloudRec = ui.PictureRecorder();
    final cloudCanvas = Canvas(cloudRec, Rect.fromLTWH(0, 0, cloudW.toDouble(), cloudH.toDouble()));
    _drawTwilightCloudClusterTexture(cloudCanvas, cloudW.toDouble(), cloudH.toDouble());
    final cloudPic = cloudRec.endRecording();
    final nextCloud = await cloudPic.toImage(cloudW, cloudH);
    cloudPic.dispose();

    if (_disposed || gen != _generation) {
      nextMap.dispose();
      nextCover.dispose();
      nextComp.dispose();
      nextCloud.dispose();
      return;
    }

    mapImage?.dispose();
    coverImage?.dispose();
    compassDialImage?.dispose();
    cloudClusterImage?.dispose();

    mapImage = nextMap;
    coverImage = nextCover;
    compassDialImage = nextComp;
    cloudClusterImage = nextCloud;
    bakedSize = size;
    bakedDpr = dpr;
    notifyListeners();
  }

  void releaseAll() {
    _generation++;
    mapImage?.dispose();
    coverImage?.dispose();
    compassDialImage?.dispose();
    cloudClusterImage?.dispose();
    mapImage = null;
    coverImage = null;
    compassDialImage = null;
    cloudClusterImage = null;
    bakedSize = Size.zero;
  }

  @override
  void dispose() {
    _disposed = true;
    releaseAll();
    super.dispose();
  }
}

// =============================================================================
// MATH, EASING & PRECOMPUTED TRIG LOOKUPS
// =============================================================================
double _seg(double v, double t0, double t1) => ((v - t0) / (t1 - t0)).clamp(0.0, 1.0);
double _lerp(double a, double b, double k) => a + (b - a) * k;
double _easeOutCubic(double x) => 1 - math.pow(1 - x, 3).toDouble();
double _easeInCubic(double x) => x * x * x;
double _easeOutQuart(double x) => 1 - math.pow(1 - x, 4).toDouble();
double _easeInOutCubic(double x) => x < 0.5 ? 4 * x * x * x : 1 - math.pow(-2 * x + 2, 3).toDouble() / 2;
double _easeInOutSine(double x) => -(math.cos(math.pi * x) - 1) / 2;
double _windowFade(double t, double t0, double t1, double t2, double t3) =>
    (_easeOutCubic(_seg(t, t0, t1)) * (1 - _easeInCubic(_seg(t, t2, t3)))).clamp(0.0, 1.0);
double _easeOutBack(double x, [double s = 1.65]) {
  if (x <= 0) return 0;
  if (x >= 1) return 1;
  final c3 = s + 1;
  return 1 + c3 * math.pow(x - 1, 3).toDouble() + s * math.pow(x - 1, 2).toDouble();
}

const _vortexSteps = 36;
final Float64List _vortexAngles = Float64List.fromList(
  List.generate(_vortexSteps + 1, (s) => (s / _vortexSteps) * math.pi * 2),
);
final Float64List _vortexCos = Float64List.fromList(List.generate(_vortexSteps + 1, (s) => math.cos(_vortexAngles[s])));
final Float64List _vortexSin = Float64List.fromList(List.generate(_vortexSteps + 1, (s) => math.sin(_vortexAngles[s])));

Path _fastOrganicContour(double cx, double cy, double rx, double ry, double seed, double rot) {
  final p = Path();
  final s1 = seed * 1.15 + rot;
  final s2 = -seed * 0.85 - rot * 0.7;
  final s3 = seed * 0.4;
  for (var s = 0; s <= _vortexSteps; s++) {
    final a = _vortexAngles[s];
    final wave = 1 + 0.15 * math.sin(2 * a + s1) + 0.08 * math.cos(3 * a + s2) + 0.04 * math.sin(5 * a + s3);
    final px = cx + _vortexCos[s] * rx * wave;
    final py = cy + _vortexSin[s] * ry * wave;
    if (s == 0) {
      p.moveTo(px, py);
    } else {
      p.lineTo(px, py);
    }
  }
  p.close();
  return p;
}

Offset _trailPoint(double u, double w, double h) {
  final startX = w * 0.44;
  final startY = h * 0.650;
  final endX = w * 0.54;
  final endY = h * 0.195;
  final curve = math.sin(u * math.pi * 2.15) * (w * 0.12) * math.sin(u * math.pi);
  return Offset(_lerp(startX, endX, u) + curve, _lerp(startY, endY, u));
}

void _drawMapPine(Canvas canvas, double x, double y, double s, Color color) {
  final paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.05
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = color;
  canvas.drawPath(
    Path()
      ..moveTo(x, y - 9 * s)
      ..lineTo(x, y + 3 * s)
      ..moveTo(x - 4.2 * s, y - 3.5 * s)
      ..lineTo(x, y - 9 * s)
      ..lineTo(x + 4.2 * s, y - 3.5 * s)
      ..moveTo(x - 5.4 * s, y + 0.5 * s)
      ..lineTo(x, y - 5.2 * s)
      ..lineTo(x + 5.4 * s, y + 0.5 * s),
    paint,
  );
}

void _paintBakedText(
  Canvas canvas,
  String text,
  Offset pos,
  TextStyle style, {
  TextAlign align = TextAlign.center,
}) {
  final tp = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout();
  final dx = switch (align) {
    TextAlign.left => pos.dx,
    TextAlign.right => pos.dx - tp.width,
    _ => pos.dx - tp.width / 2,
  };
  tp.paint(canvas, Offset(dx, pos.dy - tp.height / 2));
}

// =============================================================================
// ONE-TIME BAKED ARTWORK GENERATORS (Twilight "Сумерки" Palette)
// =============================================================================
void _drawTwilightVintageMap(Canvas canvas, double w, double h) {
  const paperBase = Color(0xFF2B241F);
  const paperLight = Color(0xFF362D26);
  const paperDeep = Color(0xFF221C18);
  const mapInk = Color(0xFFEFE5CF);
  const accent = Color(0xFFE38A63);
  const pineBase = Color(0xFFA6B88F);
  const layers = [Color(0xFF312822), Color(0xFF382E27), Color(0xFF3F342B), Color(0xFF473A30)];

  final rect = Rect.fromLTWH(0, 0, w, h);
  canvas.drawRect(
    rect,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment(-1.1, -1.1),
        end: Alignment(1.1, 1.1),
        colors: [paperLight, paperBase, paperDeep],
        stops: [0.0, 0.55, 1.0],
      ).createShader(rect),
  );

  // Subtle dark border patina
  canvas.drawRect(
    rect,
    Paint()
      ..shader = RadialGradient(
        radius: 0.78,
        colors: [Colors.transparent, const Color(0xFF0C0806).withValues(alpha: 0.30)],
      ).createShader(rect),
  );

  // Folded-map creases matching exact unfold hinges (y=0.33h, y=0.67h, x=0.50w)
  for (final fy in [h * 0.33, h * 0.67]) {
    final r = Rect.fromLTWH(0, fy - 14, w, 30);
    canvas.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            Colors.black.withValues(alpha: 0.26),
            const Color(0xFFFFF4E0).withValues(alpha: 0.075),
            Colors.transparent,
          ],
          stops: const [0.0, 0.47, 0.51, 1.0],
        ).createShader(r),
    );
  }
  final vr = Rect.fromLTWH(w * 0.5 - 12, 0, 26, h);
  canvas.drawRect(
    vr,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          Colors.transparent,
          Colors.black.withValues(alpha: 0.22),
          const Color(0xFFFFF4E0).withValues(alpha: 0.065),
          Colors.transparent,
        ],
        stops: const [0.0, 0.47, 0.52, 1.0],
      ).createShader(vr),
  );

  // Cartographic grid
  final gridPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.75
    ..color = mapInk.withValues(alpha: 0.052);
  for (var gx = 22.0; gx <= w; gx += 44) {
    canvas.drawLine(Offset(gx, 0), Offset(gx, h), gridPaint);
  }
  for (var gy = 22.0; gy <= h; gy += 44) {
    canvas.drawLine(Offset(0, gy), Offset(w, gy), gridPaint);
  }

  // Expedition double border rule
  canvas.drawRect(
    Rect.fromLTWH(11, 11, w - 22, h - 22),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = mapInk.withValues(alpha: 0.16),
  );
  canvas.drawRect(
    Rect.fromLTWH(14.5, 14.5, w - 29, h - 29),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.65
      ..color = mapInk.withValues(alpha: 0.08),
  );

  // Mid-pass papercraft contours + pines + 2100 m
  final softShadow = Paint()..color = Colors.black.withValues(alpha: 0.22);
  for (var i = 0; i < 3; i++) {
    final r = _lerp(128, 44, i / 2.0);
    final p = _fastOrganicContour(w * 0.24, h * 0.455, r * 0.92, r * 1.04, 1.9 + i * 0.48, 0);
    canvas.drawPath(p.shift(const Offset(2.5, 4.0)), softShadow);
    canvas.drawPath(p, Paint()..color = layers[i]);
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.85
        ..color = mapInk.withValues(alpha: 0.14),
    );
  }
  for (var i = 0; i < 3; i++) {
    final r = _lerp(108, 38, i / 2.0);
    canvas.drawPath(
      _fastOrganicContour(w * 0.82, h * 0.56, r * 0.88, r * 1.06, 3.1 + i * 0.45, 0),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = mapInk.withValues(alpha: 0.11),
    );
  }

  final pineCol = pineBase.withValues(alpha: 0.60);
  _drawMapPine(canvas, w * 0.30, h * 0.47, 0.95, pineCol);
  _drawMapPine(canvas, w * 0.34, h * 0.495, 0.78, pineCol);
  _drawMapPine(canvas, w * 0.68, h * 0.365, 0.85, pineCol);
  _drawMapPine(canvas, w * 0.72, h * 0.385, 0.70, pineCol);
  _paintBakedText(
    canvas,
    '2100 m',
    Offset(w * 0.25, h * 0.422),
    TextStyle(fontFamily: appFont, fontSize: 9.5, fontWeight: FontWeight.w500, color: mapInk.withValues(alpha: 0.54)),
  );

  // Summit papercraft plateaus around 2480 m
  final peakX = w * 0.54;
  final peakY = h * 0.195;
  for (var i = 0; i < 4; i++) {
    final r = _lerp(156, 44, i / 3.0);
    final p = _fastOrganicContour(peakX, peakY, r * 0.94, r * 1.08, 0.7 + i * 0.55, 0);
    canvas.drawPath(p.shift(const Offset(2.5, 4.5)), softShadow);
    canvas.drawPath(p, Paint()..color = layers[i]);
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.95
        ..color = mapInk.withValues(alpha: 0.17),
    );
  }
  for (var i = 0; i < 6; i++) {
    final r = _lerp(178, 26, i / 5.0);
    canvas.drawPath(
      _fastOrganicContour(peakX, peakY, r * 0.95, r * 1.09, 0.5 + i * 0.32, 0),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = i.isEven ? 1.0 : 0.65
        ..color = mapInk.withValues(alpha: i.isEven ? 0.14 : 0.08),
    );
  }

  // Faint pre-printed trail dashes
  final guidePaint = Paint()
    ..strokeWidth = 2.0
    ..strokeCap = StrokeCap.round
    ..color = accent.withValues(alpha: 0.24);
  for (var i = 0; i < 56; i += 2) {
    canvas.drawLine(_trailPoint(i / 56.0, w, h), _trailPoint(math.min(1.0, (i + 1.0) / 56.0), w, h), guidePaint);
  }
  canvas.drawCircle(
    Offset(peakX, peakY),
    7.5,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = accent.withValues(alpha: 0.38),
  );

  // Summit peak marker baked onto map
  canvas.drawPath(
    Path()
      ..moveTo(peakX, peakY - 19)
      ..lineTo(peakX + 4.8, peakY - 10)
      ..lineTo(peakX - 4.8, peakY - 10)
      ..close(),
    Paint()..color = accent,
  );
  _paintBakedText(
    canvas,
    '2480 m',
    Offset(peakX, peakY - 28),
    TextStyle(fontFamily: appFont, fontSize: 10.5, fontWeight: FontWeight.w600, color: mapInk.withValues(alpha: 0.80)),
  );

  // Scale bar & coordinates
  final sbY = h * 0.878;
  canvas.drawPath(
    Path()
      ..moveTo(26, sbY - 4)
      ..lineTo(26, sbY)
      ..lineTo(86, sbY)
      ..lineTo(86, sbY - 4)
      ..moveTo(56, sbY - 3)
      ..lineTo(56, sbY),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = mapInk.withValues(alpha: 0.56),
  );
  final coordStyle = TextStyle(
    fontFamily: appFont,
    fontSize: 9.5,
    fontWeight: FontWeight.w500,
    color: mapInk.withValues(alpha: 0.56),
  );
  _paintBakedText(canvas, '0', Offset(24, sbY + 10), coordStyle, align: TextAlign.left);
  _paintBakedText(canvas, '5', Offset(53, sbY + 10), coordStyle, align: TextAlign.left);
  _paintBakedText(canvas, '10 km', Offset(74, sbY + 10), coordStyle, align: TextAlign.left);
  _paintBakedText(canvas, "61°47'N · 34°20'E", Offset(w - 24, sbY + 10), coordStyle, align: TextAlign.right);
}

void _drawTwilightFoldedCover(Canvas canvas, double panelW, double panelH) {
  final rect = Rect.fromLTWH(0, 0, panelW, panelH);
  canvas.drawRect(
    rect,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF3E3229), Color(0xFF30261F), Color(0xFF241D17)],
        stops: [0.0, 0.55, 1.0],
      ).createShader(rect),
  );
  canvas.drawRect(
    rect,
    Paint()
      ..shader = RadialGradient(
        radius: 0.78,
        colors: [Colors.transparent, const Color(0xFF0A0705).withValues(alpha: 0.36)],
      ).createShader(rect),
  );

  const ink = Color(0xFFEFE5CF);
  const accent = Color(0xFFE38A63);

  canvas.save();
  canvas.clipRect(rect);
  for (var i = 0; i < 4; i++) {
    canvas.drawPath(
      _fastOrganicContour(panelW * 0.5, panelH * 0.54, 34.0 + i * 24, 28.0 + i * 21, 1.3 + i * 0.6, 0.2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.85
        ..color = ink.withValues(alpha: 0.11),
    );
  }
  canvas.restore();

  canvas.drawRect(
    Rect.fromLTWH(10, 10, panelW - 20, panelH - 20),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = ink.withValues(alpha: 0.36),
  );
  canvas.drawRect(
    Rect.fromLTWH(14, 14, panelW - 28, panelH - 28),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = ink.withValues(alpha: 0.17),
  );

  // Vintage compass rose emblem
  canvas.save();
  canvas.translate(panelW * 0.5, panelH * 0.43);
  final ringP = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.9
    ..color = ink.withValues(alpha: 0.36);
  canvas.drawCircle(Offset.zero, 24, ringP);
  canvas.drawCircle(Offset.zero, 20, ringP);
  canvas.drawPath(
    Path()
      ..moveTo(0, -18)
      ..lineTo(4.5, 0)
      ..lineTo(-4.5, 0)
      ..close(),
    Paint()..color = accent.withValues(alpha: 0.90),
  );
  final starDark = Paint()..color = ink.withValues(alpha: 0.68);
  canvas.drawPath(
    Path()
      ..moveTo(0, 18)
      ..lineTo(4.5, 0)
      ..lineTo(-4.5, 0)
      ..close(),
    starDark,
  );
  canvas.drawPath(
    Path()
      ..moveTo(-16, 0)
      ..lineTo(0, -3.5)
      ..lineTo(0, 3.5)
      ..close(),
    starDark,
  );
  canvas.drawPath(
    Path()
      ..moveTo(16, 0)
      ..lineTo(0, -3.5)
      ..lineTo(0, 3.5)
      ..close(),
    starDark,
  );
  canvas.restore();

  _paintBakedText(
    canvas,
    'TOPO · 1:50 000',
    Offset(panelW * 0.5, panelH * 0.70),
    TextStyle(fontFamily: appFont, fontSize: 9.5, fontWeight: FontWeight.w600, color: ink.withValues(alpha: 0.82)),
  );
  canvas.drawRect(
    Rect.fromLTWH(panelW * 0.5 - 16, panelH * 0.745, 32, 1.6),
    Paint()..color = accent.withValues(alpha: 0.88),
  );
  _paintBakedText(
    canvas,
    '2480 m',
    Offset(panelW * 0.5, panelH * 0.815),
    TextStyle(fontFamily: appFont, fontSize: 8.5, fontWeight: FontWeight.w500, color: ink.withValues(alpha: 0.58)),
  );
}

void _drawAntiqueBrassCompassDial(Canvas canvas, double cx, double cy, double compassR) {
  const mapInk = Color(0xFFEFE5CF);
  const accent = Color(0xFFE38A63);

  canvas.save();
  canvas.translate(cx, cy);

  // Soft baked radial drop shadow (zero runtime drawShadow cost!)
  canvas.drawCircle(
    const Offset(3, 7),
    compassR + 10,
    Paint()
      ..shader = RadialGradient(
        colors: [Colors.black.withValues(alpha: 0.50), Colors.black.withValues(alpha: 0.16), Colors.transparent],
        stops: const [0.55, 0.82, 1.0],
      ).createShader(Rect.fromCircle(center: const Offset(3, 7), radius: compassR + 10)),
  );

  // Warm dark dial face
  canvas.drawCircle(
    Offset.zero,
    compassR - 2.0,
    Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.24, -0.26),
        radius: 1.05,
        colors: [Color(0xFF45392F), Color(0xFF2B231C)],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: compassR)),
  );

  // Subtle 4-point compass rose
  final rosePaint = Paint()..color = mapInk.withValues(alpha: 0.09);
  for (var k = 0; k < 4; k++) {
    canvas.save();
    canvas.rotate(k * math.pi * 0.5 + math.pi * 0.25);
    canvas.drawPath(
      Path()
        ..moveTo(0, -(compassR - 20))
        ..lineTo(3.5, 0)
        ..lineTo(0, compassR - 20)
        ..lineTo(-3.5, 0)
        ..close(),
      rosePaint,
    );
    canvas.restore();
  }
  canvas.drawCircle(
    Offset.zero,
    compassR - 15,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = mapInk.withValues(alpha: 0.16),
  );

  // 36 degree ticks
  for (var k = 0; k < 36; k++) {
    final ang = (k / 36.0) * math.pi * 2;
    final major = k % 9 == 0;
    final r0 = compassR - (major ? 11.5 : 8.0);
    final r1 = compassR - 4.0;
    canvas.drawLine(
      Offset(math.cos(ang) * r0, math.sin(ang) * r0),
      Offset(math.cos(ang) * r1, math.sin(ang) * r1),
      Paint()
        ..strokeWidth = major ? 1.45 : 0.8
        ..color = mapInk.withValues(alpha: 0.32),
    );
  }

  // N / S / E / W
  _paintBakedText(
    canvas,
    'N',
    Offset(0, -compassR + 18.5),
    const TextStyle(fontFamily: appFont, fontSize: 9.5, fontWeight: FontWeight.w700, color: accent),
  );
  final cardStyle = TextStyle(
    fontFamily: appFont,
    fontSize: 9.0,
    fontWeight: FontWeight.w700,
    color: mapInk.withValues(alpha: 0.72),
  );
  _paintBakedText(canvas, 'S', Offset(0, compassR - 18), cardStyle);
  _paintBakedText(canvas, 'E', Offset(compassR - 18, 0.5), cardStyle);
  _paintBakedText(canvas, 'W', Offset(-compassR + 18, 0.5), cardStyle);

  // Subtle convex glass glint
  canvas.save();
  canvas.clipPath(Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: compassR - 4.5)));
  canvas.save();
  canvas.translate(-compassR * 0.24, -compassR * 0.30);
  canvas.rotate(-0.45);
  canvas.drawOval(
    Rect.fromCenter(center: Offset.zero, width: compassR * 1.44, height: compassR * 0.88),
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          const Color(0xFFFFFCF4).withValues(alpha: 0.26),
          const Color(0xFFFFFCF4).withValues(alpha: 0.04),
          Colors.transparent,
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(Rect.fromCenter(center: Offset.zero, width: compassR * 1.44, height: compassR * 0.88)),
  );
  canvas.restore();
  canvas.restore();

  // Top brass pocket-compass stem & hanging ring
  canvas.drawRRect(
    RRect.fromRectAndRadius(Rect.fromLTWH(-4.2, -compassR - 4.2, 8.4, 5.2), const Radius.circular(2)),
    Paint()..color = const Color(0xFFA67947),
  );
  canvas.drawCircle(
    Offset(0, -compassR - 8.2),
    6.4,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.6
      ..color = const Color(0xFFC69760),
  );

  // Sculpted brass bezel
  canvas.drawCircle(
    Offset.zero,
    compassR,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.2
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFE4C494), Color(0xFFBA8C56), Color(0xFF7A552F)],
        stops: [0.0, 0.45, 1.0],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: compassR)),
  );
  canvas.drawCircle(
    Offset.zero,
    compassR - 3.1,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = const Color(0xFFFFF5E0).withValues(alpha: 0.48),
  );
  canvas.restore();
}

void _drawTwilightCloudClusterTexture(Canvas canvas, double w, double h) {
  final cx = w * 0.5;
  final cy = h * 0.5;
  final sx = w * 0.55;
  final sy = h * 0.55;
  const light = Color(0xFFCAB09A);
  const warm = Color(0xFF7A6254);
  const shade = Color(0xFF30251F);
  const puffs = [
    (-0.44, 0.22, 0.34, shade, 0.62),
    (0.38, 0.24, 0.32, shade, 0.58),
    (-0.04, 0.26, 0.40, shade, 0.54),
    (-0.34, 0.04, 0.36, warm, 0.84),
    (0.32, 0.06, 0.34, warm, 0.82),
    (0.02, 0.08, 0.42, warm, 0.86),
    (-0.22, -0.14, 0.34, light, 0.94),
    (0.20, -0.12, 0.30, light, 0.92),
    (0.00, -0.22, 0.38, light, 0.95),
  ];
  for (final (ox, oy, r, col, op) in puffs) {
    final px = cx + ox * sx;
    final py = cy + oy * sy;
    final rx = r * sx;
    final ry = r * sy;
    canvas.save();
    canvas.translate(px, py);
    canvas.scale(1.0, ry / rx);
    canvas.drawCircle(
      Offset.zero,
      rx,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.12),
          colors: [
            col.withValues(alpha: op),
            col.withValues(alpha: op * 0.68),
            col.withValues(alpha: 0),
          ],
          stops: const [0.0, 0.62, 1.0],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: rx)),
    );
    canvas.restore();
  }
}

// =============================================================================
// FAST GPU-TEXTURED ACT 0, I & II PAINTER
// =============================================================================
class _VintageMapVortexPainter extends CustomPainter {
  _VintageMapVortexPainter({
    required this.timeline,
    required this.ambient,
    required this.textures,
    required super.repaint,
    required this.totalSeconds,
    required this.v7Shift,
  });

  final Animation<double> timeline;
  final Animation<double> ambient;
  final _IntroTextureCache textures;
  final double totalSeconds;
  final double v7Shift;

  static const _accent = Color(0xFFE38A63);
  static const _mapInk = Color(0xFFEFE5CF);
  static const _paperBase = Color(0xFF2B241F);

  void _blitMapRect(Canvas canvas, Rect dst, Size fullSize, {double alpha = 1.0}) {
    final img = textures.mapImage;
    if (img == null) {
      canvas.save();
      canvas.clipRect(dst);
      _drawTwilightVintageMap(canvas, fullSize.width, fullSize.height);
      canvas.restore();
      return;
    }
    final dpr = textures.bakedDpr;
    final src = Rect.fromLTWH(dst.left * dpr, dst.top * dpr, dst.width * dpr, dst.height * dpr);
    canvas.drawImageRect(
      img,
      src,
      dst,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Colors.white.withValues(alpha: alpha),
    );
  }

  void _paintCompass(Canvas canvas, double compX, double compY, double t, double ambientTime, double alpha) {
    final dropU = _easeOutCubic(_seg(t, 1.12, 1.42));
    if (dropU <= 0.005 || alpha <= 0.005) return;

    final effA = (dropU * 1.45).clamp(0.0, 1.0) * alpha;
    final liftScale = _lerp(1.16, 1.0, _easeOutBack(dropU, 0.85));

    canvas.save();
    canvas.translate(compX, compY);
    canvas.scale(liftScale);

    // 1. Single GPU texture blit for the entire detailed antique brass pocket compass!
    final dial = textures.compassDialImage;
    final half = textures.compassRadius + textures.compassPadding;
    if (dial != null) {
      canvas.drawImageRect(
        dial,
        Rect.fromLTWH(0, 0, dial.width.toDouble(), dial.height.toDouble()),
        Rect.fromLTRB(-half, -half, half, half),
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Colors.white.withValues(alpha: effA),
      );
    } else {
      canvas.drawCircle(Offset.zero, 48, Paint()..color = const Color(0xFF352C24).withValues(alpha: effA));
      canvas.drawCircle(
        Offset.zero,
        50,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..color = const Color(0xFFBA8C56).withValues(alpha: effA),
      );
    }

    // 2. Dynamic magnetic needle locking crisply onto North (only 2 tiny triangles!)
    final snapU = _seg(t, 1.16, 1.72);
    final needleAng = _lerp(0.95, 0.0, _easeOutBack(snapU, 1.75)) + math.sin(ambientTime * 3.2) * 0.014;
    canvas.rotate(needleAng);
    canvas.drawPath(
      Path()
        ..moveTo(1.5, -27)
        ..lineTo(6.2, 2)
        ..lineTo(1.5, 27)
        ..lineTo(-3.2, 2)
        ..close(),
      Paint()..color = Colors.black.withValues(alpha: 0.18 * effA),
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, -28)
        ..lineTo(5.0, 0)
        ..lineTo(-5.0, 0)
        ..close(),
      Paint()..color = _accent.withValues(alpha: effA),
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, 28)
        ..lineTo(5.0, 0)
        ..lineTo(-5.0, 0)
        ..close(),
      Paint()..color = _mapInk.withValues(alpha: 0.84 * effA),
    );
    canvas.drawCircle(Offset.zero, 4.0, Paint()..color = const Color(0xFFD8AE76).withValues(alpha: effA));
    canvas.drawCircle(Offset.zero, 1.6, Paint()..color = const Color(0xFF75532E).withValues(alpha: effA));
    canvas.restore();
  }

  void _paintUnfoldingMap(Canvas canvas, double w, double h, double t) {
    final midX = w * 0.50;
    final yTop = h * 0.33;
    final yBot = h * 0.67;
    final midH = yBot - yTop;
    final midCenterY = yTop + midH * 0.5;

    // Warm dark twilight expedition desk backdrop
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.16, -0.28),
          radius: 0.95,
          colors: [Color(0xFF28201B), Color(0xFF120E0C)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    final openH = _easeInOutCubic(_seg(t, 0.06, 0.56));
    final thetaH = math.pi * (1 - openH);
    final openTop = _easeOutQuart(_seg(t, 0.54, 1.12));
    final openBot = _easeOutQuart(_seg(t, 0.60, 1.18));
    final thetaTop = (math.pi * 0.495) * (1 - openTop);
    final thetaBot = (math.pi * 0.495) * (1 - openBot);

    final packetCenterX = _lerp(midX * 0.50, w * 0.50, _easeOutCubic(_seg(t, 0.06, 0.60)));
    final packetZoom = _lerp(1.36, 1.0, _easeInOutCubic(_seg(t, 0.12, 1.16)));
    final packetTilt = _lerp(-0.045, 0.0, _easeOutCubic(_seg(t, 0.06, 1.12)));

    canvas.save();
    canvas.translate(w * 0.5, h * 0.5);
    canvas.rotate(packetTilt);
    canvas.scale(packetZoom);
    canvas.translate(-packetCenterX, -h * 0.5);

    // Lightweight tabletop contact shadow (no drawShadow blur!)
    final curRight = thetaH < math.pi * 0.5 ? midX + midX * math.cos(thetaH) : midX;
    final curTop = yTop - (openTop > 0.005 ? yTop * math.cos(thetaTop) : 0.0);
    final curBot = yBot + (openBot > 0.005 ? (h - yBot) * math.cos(thetaBot) : 0.0);
    canvas.drawRect(
      Rect.fromLTRB(5, curTop + 10, math.max(10, curRight + 6), math.max(curTop + 14, curBot + 12)),
      Paint()..color = Colors.black.withValues(alpha: 0.42),
    );

    // Subtle stacked parchment layers visible under the closed packet
    final stackVis = 1 - _easeOutCubic(_seg(t, 0.52, 0.90));
    if (stackVis > 0.01) {
      final sw = math.max(midX, curRight);
      canvas.drawRect(Rect.fromLTWH(2, yBot, sw - 2, 4.5), Paint()..color = const Color(0xFF42362C).withValues(alpha: stackVis));
      canvas.drawRect(Rect.fromLTWH(4, yBot + 4.5, sw - 4, 3.0), Paint()..color = const Color(0xFF2F261F).withValues(alpha: stackVis));
      canvas.drawRect(Rect.fromLTWH(2, yTop - 3.5, sw - 2, 3.5), Paint()..color = const Color(0xFF3B3027).withValues(alpha: stackVis));
    }

    // 1. Top accordion flap (1 GPU texture quad!)
    if (openTop > 0.005) {
      final sinT = math.sin(thetaTop);
      canvas.save();
      canvas.translate(w * 0.5, yTop);
      final m = Matrix4.identity()
        ..setEntry(3, 2, 0.0011)
        ..rotateX(thetaTop);
      canvas.transform(m.storage);
      canvas.translate(-w * 0.5, -yTop);
      _blitMapRect(canvas, Rect.fromLTWH(0, 0, w, yTop + 0.6), Size(w, h));
      if (sinT > 0.01) {
        canvas.drawRect(
          Rect.fromLTWH(0, 0, w, yTop),
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [
                const Color(0xFF140E0A).withValues(alpha: sinT * 0.42),
                const Color(0xFFFFF8E8).withValues(alpha: sinT * 0.10),
              ],
            ).createShader(Rect.fromLTWH(0, 0, w, yTop)),
        );
      }
      canvas.restore();
    }

    // 2. Bottom accordion flap (1 GPU texture quad!)
    if (openBot > 0.005) {
      final sinB = math.sin(thetaBot);
      canvas.save();
      canvas.translate(w * 0.5, yBot);
      final m = Matrix4.identity()
        ..setEntry(3, 2, 0.0011)
        ..rotateX(-thetaBot);
      canvas.transform(m.storage);
      canvas.translate(-w * 0.5, -yBot);
      _blitMapRect(canvas, Rect.fromLTWH(0, yBot - 0.6, w, h - yBot + 0.6), Size(w, h));
      if (sinB > 0.01) {
        canvas.drawRect(
          Rect.fromLTWH(0, yBot, w, h - yBot),
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0xFF140E0A).withValues(alpha: sinB * 0.44),
                const Color(0xFF140E0A).withValues(alpha: sinB * 0.16),
              ],
            ).createShader(Rect.fromLTWH(0, yBot, w, h - yBot)),
        );
      }
      canvas.restore();
    }

    // 3. Anchor base panel: Middle-Left (1 GPU texture quad!)
    _blitMapRect(canvas, Rect.fromLTWH(0, yTop - 0.4, midX + 0.6, midH + 0.8), Size(w, h));

    final sinH = math.sin(thetaH);
    if (sinH > 0.01) {
      final shadW = midX * (0.28 + 0.72 * sinH);
      final sRect = Rect.fromLTWH(midX - shadW, yTop, shadW, midH);
      canvas.drawRect(
        sRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerRight,
            end: Alignment.centerLeft,
            colors: [const Color(0xFF120C08).withValues(alpha: sinH * 0.46), Colors.transparent],
          ).createShader(sRect),
      );
    }

    // 4. Horizontal Book-Open Flap (1 GPU texture quad!)
    final showingCover = thetaH > math.pi * 0.5;
    canvas.save();
    canvas.translate(midX, midCenterY);
    final mH = Matrix4.identity()
      ..setEntry(3, 2, 0.0011)
      ..rotateY(thetaH);
    canvas.transform(mH.storage);
    if (showingCover) {
      canvas.scale(-1.0, 1.0);
      canvas.translate(-midX, -midH * 0.5);
      final cover = textures.coverImage;
      if (cover != null) {
        canvas.drawImageRect(
          cover,
          Rect.fromLTWH(0, 0, cover.width.toDouble(), cover.height.toDouble()),
          Rect.fromLTWH(0, 0, midX, midH),
          Paint()..filterQuality = FilterQuality.medium,
        );
      } else {
        _drawTwilightFoldedCover(canvas, midX, midH);
      }
      if (sinH > 0.01) {
        canvas.drawRect(Rect.fromLTWH(0, 0, midX, midH), Paint()..color = const Color(0xFF16100B).withValues(alpha: sinH * 0.30));
      }
    } else {
      canvas.translate(-midX, -midCenterY);
      _blitMapRect(canvas, Rect.fromLTWH(midX - 0.5, yTop - 0.4, w - midX + 0.5, midH + 0.8), Size(w, h));
      if (sinH > 0.01) {
        final rRect = Rect.fromLTWH(midX, yTop, w - midX, midH);
        canvas.drawRect(
          rRect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                const Color(0xFF16100B).withValues(alpha: sinH * 0.30),
                const Color(0xFFFFF8E8).withValues(alpha: sinH * 0.14),
                Colors.transparent,
              ],
              stops: const [0.0, 0.55, 1.0],
            ).createShader(rRect),
        );
        canvas.drawLine(
          Offset(w - 0.8, yTop),
          Offset(w - 0.8, yBot),
          Paint()
            ..strokeWidth = 1.5
            ..color = const Color(0xFFFFFAEE).withValues(alpha: sinH * 0.55),
        );
      }
    }
    canvas.restore();
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = timeline.value * totalSeconds;
    final vt = t - v7Shift;
    if (vt >= 4.45) return;

    final ambientTime = ambient.value * 60.0;
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;
    final cy = h * 0.5;

    // 1. 3D PAPERCRAFT VORTEX TUNNEL
    final vortexA = _easeOutCubic(_seg(vt, 1.92, 2.38)) * (1 - _easeInOutCubic(_seg(vt, 3.88, 4.38)));
    if (vortexA > 0.005) {
      final w1 = vt >= 1.98 && vt < 2.95 ? math.exp(-math.pow((vt - 2.38) / 0.24, 2)) : 0.0;
      final w2 = vt >= 3.38 && vt < 4.18 ? math.exp(-math.pow((vt - 3.84) / 0.22, 2)) : 0.0;
      final beatPulse = math.max(w1 * 0.8, w2);

      final warmCore = _easeInCubic(_seg(vt, 3.22, 4.12));
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = RadialGradient(
            radius: 0.78,
            colors: [
              (warmCore > 0.04
                  ? const Color(0xFFFCE5BA).withValues(alpha: (0.35 + warmCore * 0.65) * vortexA)
                  : const Color(0xFF2C241E).withValues(alpha: vortexA)),
              const Color(0xFF1D1815).withValues(alpha: vortexA),
              const Color(0xFF14100D).withValues(alpha: vortexA),
            ],
            stops: const [0.0, 0.38, 1.0],
          ).createShader(Offset.zero & size),
      );

      const ringPalette = [
        Color(0xFFE38A63),
        Color(0xFFE9E0C9),
        Color(0xFF61795C),
        Color(0xFFD5BFA0),
        Color(0xFF88A29E),
        Color(0xFFF5E8CE),
      ];
      final u = _seg(vt, 1.92, 4.20);
      final w1Boost = _easeInOutCubic(_seg(vt, 1.98, 2.85)) * 7.4;
      final w2Boost = math.pow(_easeInOutCubic(_seg(vt, 3.30, 4.18)), 1.25).toDouble() * 13.0;
      final zTravel = u * 4.5 + w1Boost + w2Boost;
      final focal = w * 0.90;
      final emergeU = _easeInOutCubic(_seg(vt, 3.88, 4.38));

      final ringPaint = Paint()..style = PaintingStyle.stroke;
      for (var i = 0; i < 12; i++) {
        final z = (((i * (16.0 / 12.0) - zTravel) % 16.0) + 16.0) % 16.0 + 0.24;
        final rad = 1.24 * (focal / z) * (1 + emergeU * 0.58);
        if (rad < 6 || rad > math.max(w, h) * 2.1) continue;
        final fz = _windowFade(z, 0.24, 1.25, 11.5, 16.0);
        if (fz <= 0.01) continue;
        final twist = (i.isEven ? 1 : -1) * (u * 2.8 + i * 0.35);
        ringPaint
          ..strokeWidth = (_lerp(5.8, 1.0, (z / 14).clamp(0.0, 1.0)) * (1 + beatPulse * 0.16)).clamp(0.9, 9.2)
          ..color = ringPalette[i % ringPalette.length].withValues(alpha: fz * vortexA);
        canvas.drawPath(_fastOrganicContour(cx, cy, rad * 0.94, rad * 1.06, i * 0.85, twist), ringPaint);
      }

      // Golden paper-dust speed streaks
      final streakPaint = Paint()..strokeCap = StrokeCap.round;
      for (var m = 0; m < 24; m++) {
        final z = (((m * 0.62 - zTravel * 1.38) % 14.0) + 14.0) % 14.0 + 0.28;
        final ang = (m / 24.0) * math.pi * 2 + u * 1.5;
        final dist = 0.52 + (m % 4) * 0.38;
        final cosA = math.cos(ang);
        final sinA = math.sin(ang);
        final sc1 = focal / math.max(0.12, z);
        final sc2 = focal / math.max(0.12, z + 0.62);
        final ma = _windowFade(z, 0.28, 1.2, 9.5, 14.0) * vortexA * (0.62 + beatPulse * 0.32);
        if (ma <= 0.01) continue;
        streakPaint
          ..strokeWidth = _lerp(2.7, 0.7, (z / 12.0).clamp(0.0, 1.0))
          ..color = (m % 3 == 0 ? _accent : const Color(0xFFFCE5BA)).withValues(alpha: ma.clamp(0.0, 1.0));
        canvas.drawLine(
          Offset(cx + cosA * dist * sc1, cy + sinA * dist * 1.15 * sc1),
          Offset(cx + cosA * dist * sc2, cy + sinA * dist * 1.15 * sc2),
          streakPaint,
        );
      }
    }

    // 2. ACT 0 (0.00 - 1.24s): 3D UNFOLDING PAPER MAP
    if (t < 1.24) {
      _paintUnfoldingMap(canvas, w, h, t);
      if (t >= 1.12) {
        _paintCompass(canvas, w * 0.44, h * 0.725, t, ambientTime, 1.0);
      }
      return;
    }

    // 3. ACT I (1.24 - 4.86s): WALKING THE TRAIL TOGETHER -> ORGANIC RABBIT-HOLE DIVE!
    final diveT = _seg(t, 3.62, 4.86);
    if (diveT >= 0.998) return;

    final compX = w * 0.44;
    final compY = h * 0.725;
    final peakX = w * 0.54;
    final peakY = h * 0.195;

    final trailU = _easeInOutSine(_seg(t, 1.48, 3.68));
    final routeDrawU = _easeInOutSine(_seg(t, 1.44, 3.64));
    final ptNow = _trailPoint(trailU, w, h);
    final ptAhead = _trailPoint(math.min(1.0, trailU + 0.03), w, h);
    final slopeDx = ptAhead.dx - ptNow.dx;

    final lockEase = _easeInOutCubic(_seg(t, 3.62, 4.09));
    final plungeEase = _easeInCubic(_seg(t, 3.76, 4.86));

    final camX = _lerp(w * 0.50, peakX, trailU) + (ptNow.dx - _lerp(compX, peakX, trailU)) * 0.58 * (1 - lockEase);
    final camY = _lerp(h * 0.50, peakY, trailU);

    final glideZoom = _lerp(1.0, 1.72, _easeInOutSine(_seg(t, 1.44, 3.68)));
    final approachZoom = _lerp(1.0, 2.15, _easeInOutCubic(_seg(t, 3.62, 4.16)));
    final plungeZoom = _lerp(1.0, 6.2, math.pow(plungeEase, 1.55).toDouble());
    final zoom = glideZoom * approachZoom * plungeZoom;

    final bankTilt = (-slopeDx * 0.0024).clamp(-0.055, 0.055) * _windowFade(trailU, 0.02, 0.18, 0.80, 1.0);
    final spiralPull = math.pow(_easeInCubic(_seg(t, 3.86, 4.86)), 1.2).toDouble() * 0.34;
    final camRot = bankTilt + spiralPull;

    final mapFade = 1 - _easeOutCubic(_seg(diveT, 0.66, 1.0));
    final dotR = _lerp(4.4, 26.0, _easeInOutCubic(_seg(t, 3.64, 4.42)));
    final holeR = math.max(0.0, (dotR - 2.4) * _easeOutCubic(_seg(t, 3.92, 4.34)));

    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(camRot);
    canvas.scale(zoom);
    canvas.translate(-camX, -camY);

    canvas.save();
    if (holeR > 0.6) {
      final mapCut = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Rect.fromLTWH(-w * 2.5, -h * 2.5, w * 6, h * 6))
        ..addOval(Rect.fromCircle(center: Offset(peakX, peakY), radius: holeR));
      canvas.clipPath(mapCut);
    }

    // Overfill backdrop + SINGLE GPU texture blit of the entire vintage map!
    canvas.drawRect(Rect.fromLTWH(-w * 2, -h * 2, w * 5, h * 5), Paint()..color = _paperBase.withValues(alpha: mapFade));
    _blitMapRect(canvas, Rect.fromLTWH(0, 0, w, h), Size(w, h), alpha: mapFade);

    // Active terracotta dashed trail
    if (routeDrawU > 0.008) {
      const steps = 60;
      final drawN = math.max(2, (routeDrawU * steps).floor());
      final dashPaint = Paint()
        ..strokeWidth = 3.1
        ..strokeCap = StrokeCap.round
        ..color = _accent.withValues(alpha: mapFade);
      for (var i = 0; i < drawN; i += 2) {
        canvas.drawLine(_trailPoint(i / steps, w, h), _trailPoint(math.min(1.0, (i + 1.15) / steps), w, h), dashPaint);
      }
    }

    // Antique brass pocket compass (single GPU blit + 2 needle triangles!)
    _paintCompass(canvas, compX, compY, t, ambientTime, mapFade);

    // Traveling terracotta dot -> swells & becomes rabbit-hole mouth
    if (routeDrawU > 0.005) {
      final headPt = routeDrawU >= 0.995 ? Offset(peakX, peakY) : _trailPoint(routeDrawU, w, h);
      final deepen = _easeInOutCubic(_seg(t, 3.66, 4.22));
      final rippleP = _seg(t, 3.64, 4.49);
      if (rippleP > 0.01) {
        for (var k = 0; k < 2; k++) {
          final rp = ((rippleP - k * 0.16) / 0.84).clamp(0.0, 1.0);
          if (rp <= 0.01) continue;
          final rr = _lerp(dotR + 3, dotR + 34, _easeOutCubic(rp));
          canvas.drawCircle(
            headPt,
            rr,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = _lerp(2.2, 0.6, rp)
              ..color = _accent.withValues(alpha: (1 - rp) * 0.42 * mapFade),
          );
        }
      }
      canvas.drawCircle(
        headPt,
        dotR * 1.95 + math.sin(ambientTime * 8) * (1 - deepen) * 1.4,
        Paint()..color = _accent.withValues(alpha: _lerp(0.24, 0.18, deepen) * mapFade),
      );
      canvas.drawCircle(headPt, dotR + 2.4, Paint()..color = _paperBase.withValues(alpha: mapFade));
      canvas.drawCircle(
        headPt,
        dotR,
        Paint()
          ..shader = RadialGradient(
            colors: deepen > 0.01
                ? [
                    Color.lerp(_accent, const Color(0xFF19130F), (deepen * 1.15).clamp(0.0, 1.0))!
                        .withValues(alpha: mapFade),
                    Color.lerp(_accent, const Color(0xFF4B261C), (deepen * 0.95).clamp(0.0, 1.0))!
                        .withValues(alpha: mapFade),
                    _accent.withValues(alpha: mapFade),
                  ]
                : [_accent.withValues(alpha: mapFade), _accent.withValues(alpha: mapFade)],
            stops: deepen > 0.01 ? [0.0, _lerp(0.15, 0.72, deepen), 1.0] : const [0.0, 1.0],
          ).createShader(Rect.fromCircle(center: headPt, radius: dotR)),
      );
    }

    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _VintageMapVortexPainter oldDelegate) => false;
}

// =============================================================================
// FAST GPU-TEXTURED TWILIGHT CLOUD PARTING FLYTHROUGH (4 drawImageRect calls!)
// =============================================================================
class _CloudPartingPainter extends CustomPainter {
  _CloudPartingPainter({
    required this.timeline,
    required this.textures,
    required super.repaint,
    required this.totalSeconds,
    required this.v7Shift,
  });

  final Animation<double> timeline;
  final _IntroTextureCache textures;
  final double totalSeconds;
  final double v7Shift;

  void _drawCluster(Canvas canvas, double cx, double cy, double rx, double ry, double alpha) {
    if (alpha <= 0.005) return;
    final img = textures.cloudClusterImage;
    if (img != null) {
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        Rect.fromCenter(center: Offset(cx, cy), width: rx * 2.1, height: ry * 2.1),
        Paint()
          ..filterQuality = FilterQuality.low
          ..color = Colors.white.withValues(alpha: alpha.clamp(0.0, 1.0)),
      );
    } else {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cx, cy), width: rx * 1.8, height: ry * 1.6),
        Paint()..color = const Color(0xFF7A6254).withValues(alpha: alpha * 0.6),
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final vt = timeline.value * totalSeconds - v7Shift;
    if (vt < 3.40 || vt > 4.74) return;

    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;
    final cy = h * 0.5;
    final approach = _easeInCubic(_seg(vt, 3.42, 3.92));
    final part = _easeOutQuart(_seg(vt, 3.86, 4.64));
    final fadeIn = _easeOutCubic(_seg(vt, 3.42, 3.72));
    final fadeOut = 1 - _easeInCubic(_seg(vt, 4.18, 4.68));

    final veilA = _windowFade(vt, 3.60, 3.86, 3.92, 4.16) * 0.56;
    if (veilA > 0.005) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0, -0.08),
            radius: 0.85,
            colors: [
              const Color(0xFF786254).withValues(alpha: veilA),
              const Color(0xFF43352D).withValues(alpha: veilA * 0.78),
              const Color(0xFF2B221D).withValues(alpha: veilA * 0.38),
            ],
            stops: const [0.0, 0.60, 1.0],
          ).createShader(Offset.zero & size),
      );
    }

    final upperScale = _lerp(0.32, 0.98, approach) * _lerp(1.0, 1.24, part);
    final upperAlpha = fadeIn * (1 - _easeInCubic(_seg(vt, 4.02, 4.52))) * 0.86;
    if (upperAlpha > 0.005) {
      final spreadX = w * _lerp(0.10, 0.95, part);
      final liftY = h * _lerp(0.06, 0.42, part);
      _drawCluster(canvas, cx - spreadX, cy - liftY, w * 0.52 * upperScale, h * 0.21 * upperScale, upperAlpha);
      _drawCluster(canvas, cx + spreadX, cy - liftY * 0.92, w * 0.54 * upperScale, h * 0.22 * upperScale, upperAlpha);
    }

    final fgScale = _lerp(0.30, 1.04, approach) * _lerp(1.0, 1.26, part);
    final fgAlpha = fadeIn * fadeOut * 0.96;
    if (fgAlpha > 0.005) {
      final partX = w * _lerp(0.06, 1.08, part);
      final dropY = h * _lerp(0.02, 0.20, part);
      _drawCluster(canvas, cx - partX, cy + dropY * 0.70, w * 0.58 * fgScale, h * 0.28 * fgScale, fgAlpha);
      _drawCluster(canvas, cx + partX, cy + dropY * 0.82, w * 0.60 * fgScale, h * 0.29 * fgScale, fgAlpha);
    }
  }

  @override
  bool shouldRepaint(covariant _CloudPartingPainter oldDelegate) => false;
}

class _PapercraftFinaleFallbackPainter extends CustomPainter {
  const _PapercraftFinaleFallbackPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1D181A), Color(0xFF2D231F), Color(0xFF5B3A2E)],
        ).createShader(Offset.zero & size),
    );
    const ridgeColors = [Color(0xFF465959), Color(0xFF3C4D3B), Color(0xFF2B3829)];
    for (var i = 0; i < 3; i++) {
      final y = h * (0.62 + i * 0.11);
      final p = Path()
        ..moveTo(0, h)
        ..lineTo(0, y)
        ..quadraticBezierTo(w * 0.25, y - 55 + i * 12, w * 0.52, y - 10)
        ..quadraticBezierTo(w * 0.80, y - 48 + i * 8, w, y + 8)
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(p, Paint()..color = ridgeColors[i]);
    }
  }

  @override
  bool shouldRepaint(covariant _PapercraftFinaleFallbackPainter oldDelegate) => false;
}

// =============================================================================
// ACT III LIVING TWILIGHT OVERLAY (Sky Contours + Mist + Mug Steam + 16fps Birds)
// =============================================================================
class _FinaleLivingOverlayPainter extends CustomPainter {
  _FinaleLivingOverlayPainter({
    required this.timeline,
    required this.ambient,
    required super.repaint,
    required this.totalSeconds,
    required this.v7Shift,
    required this.reduceMotion,
    this.showSkyContours = true,
    this.skyContoursOnly = false,
  });

  final Animation<double> timeline;
  final Animation<double> ambient;
  final double totalSeconds;
  final double v7Shift;
  final bool reduceMotion;
  final bool showSkyContours;
  final bool skyContoursOnly;

  @override
  void paint(Canvas canvas, Size size) {
    final vt = timeline.value * totalSeconds - v7Shift;
    final emergeU = reduceMotion ? 1.0 : _easeOutCubic(_seg(vt, 3.78, 4.10));
    if (emergeU <= 0.005) return;

    final ambientTime = reduceMotion ? 0.0 : ambient.value * 60.0;
    final w = size.width;
    final h = size.height;

    // 1. Subtle animated topographic sky contours behind the header lockup
    final skyTopoA = (reduceMotion ? 1.0 : _easeOutCubic(_seg(vt, 4.20, 5.20))) * 0.62 * emergeU;
    if (showSkyContours && skyTopoA > 0.01) {
      final cx = skyContoursOnly ? w * 0.72 : w * 0.5;
      final cy = skyContoursOnly ? h * 0.42 : h * 0.168;
      final maxR = math.max(w, h) * 0.30;
      final rot = reduceMotion ? 0.0 : ambientTime * 0.14;
      final pStroke = Paint()..style = PaintingStyle.stroke;
      for (var i = 0; i < 5; i++) {
        final r = _lerp(36, maxR, i / 4.0);
        pStroke
          ..strokeWidth = i.isEven ? 1.1 : 0.7
          ..color = const Color(0xFFEFE5CF).withValues(alpha: 0.085 * skyTopoA);
        canvas.drawPath(_fastOrganicContour(cx, cy, r * 0.94, r * 1.08, i * 0.55, rot), pStroke);
      }
    }
    if (skyContoursOnly) return;

    // 2. Soft breathing cotton-wool valley clouds drifting below the cliff
    if (!reduceMotion) {
      const puffs = [
        (0.48, 0.89, 0.30, 0.085, 0.014, 0.1, 0.08),
        (0.78, 0.83, 0.28, 0.075, 0.011, 1.7, 0.07),
        (0.62, 0.74, 0.26, 0.065, 0.009, 3.1, 0.06),
      ];
      for (final (u0, v, rxF, ryF, spd, ph, op) in puffs) {
        final drift = ((u0 + ambientTime * spd) % 1.35) - 0.12;
        final px = w * drift;
        final py = h * v + math.sin(ambientTime * 0.65 + ph) * 4.0;
        final rx = w * rxF;
        final ry = h * ryF;
        final a = op * (0.78 + 0.22 * math.sin(ambientTime * 0.85 + ph)) * emergeU;
        canvas.save();
        canvas.translate(px, py);
        canvas.scale(1.0, ry / rx);
        canvas.drawCircle(
          Offset.zero,
          rx,
          Paint()
            ..shader = RadialGradient(
              colors: [const Color(0xFFE0C6AE).withValues(alpha: a), Colors.transparent],
            ).createShader(Rect.fromCircle(center: Offset.zero, radius: rx)),
        );
        canvas.restore();
      }

      // 3. Calm rising steam curling upward from the dark mug resting on the cliff ledge
      final mugX = w * 0.445;
      final mugY = h * 0.752;
      for (var i = 0; i < 3; i++) {
        final phase = (ambientTime * 0.48 + i * 0.33) % 1.0;
        final y = mugY - phase * 48.0;
        final x = mugX + math.sin(phase * math.pi * 2.1 + i * 1.6) * 7.5;
        final r = _lerp(3.0, 12.5, phase);
        final a = math.sin(phase * math.pi) * 0.30 * emergeU;
        canvas.drawCircle(
          Offset(x, y),
          r,
          Paint()
            ..shader = RadialGradient(
              colors: [const Color(0xFFFFF8EA).withValues(alpha: a), Colors.transparent],
            ).createShader(Rect.fromCircle(center: Offset(x, y), radius: r)),
        );
      }
    }

    // 4. Two sculpted 16fps hanging origami paper swallows swaying on threads
    final birdsA = (reduceMotion ? 1.0 : _easeOutCubic(_seg(vt, 3.85, 4.45))) * emergeU;
    if (birdsA > 0.01) {
      final sinceReveal = math.max(0.0, vt - 3.92);
      final entryGust = reduceMotion ? 0.0 : math.exp(-sinceReveal * 1.30);
      final stWing = reduceMotion ? 0.5 : (ambientTime * 16).floor() / 16.0;

      final threadPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.85
        ..color = const Color(0xFFE8DAC4).withValues(alpha: 0.24 * birdsA);
      final knotCol = const Color(0xFF8C6C50).withValues(alpha: birdsA);
      final farWingCol = const Color(0xFF4E3828).withValues(alpha: birdsA);
      final farRimCol = const Color(0xFF7E5E43).withValues(alpha: birdsA);
      final bodyDark = const Color(0xFF58402E).withValues(alpha: birdsA);
      final bodyLight = const Color(0xFF8E6D50).withValues(alpha: birdsA);
      final nearLit = const Color(0xFF9E7B5A).withValues(alpha: birdsA);
      final nearEdge = const Color(0xFFC5A37F).withValues(alpha: birdsA);
      final nearDark = const Color(0xFF644732).withValues(alpha: birdsA);
      final creaseInk = const Color(0xFF22160E).withValues(alpha: 0.30 * birdsA);

      const specs = [
        (0.706, 0.698, 0.452, 1.16, 0.40, 1.40, 0.00),
        (0.818, 0.812, 0.400, 1.30, 2.35, 1.18, 1.55),
      ];
      for (final (au, hu, hv, sc, ph, fr, bo) in specs) {
        final anchorX = w * au;
        final sway = reduceMotion
            ? 0.0
            : math.sin(ambientTime * fr + ph) * (5.2 + entryGust * 10.5) +
                math.sin(ambientTime * (fr * 1.85) + ph * 1.7) * 1.6;
        final bob = reduceMotion ? 0.0 : math.sin(ambientTime * (fr * 1.42) + ph + 0.9) * (3.0 + entryGust * 4.2);
        final bx = w * hu + sway;
        final by = h * hv + bob;
        final burst = math.pow(math.max(0.0, math.sin(stWing * 1.15 + bo)), 1.9).toDouble();
        final flutterAmt = 0.22 + 0.78 * math.max(burst, entryGust * 0.85);
        final flap = reduceMotion
            ? 0.48
            : (0.34 + math.sin(stWing * 2.3 + ph) * 0.16 + math.sin(stWing * 11.6 + ph * 2.7) * flutterAmt * 0.78)
                .clamp(-0.78, 1.05);
        final uFlap = (flap + 0.82) / 1.9;
        final s = (w / 400.0).clamp(0.82, 1.35) * sc;

        canvas.drawPath(
          Path()
            ..moveTo(anchorX, -12)
            ..quadraticBezierTo(_lerp(anchorX, bx, 0.55) + sway * 0.24, by * 0.55, bx + 0.8 * s, by - 1.6 * s),
          threadPaint,
        );

        canvas.save();
        canvas.translate(bx, by);
        canvas.rotate(-0.11 + sway * 0.011 - flap * 0.08);
        canvas.scale(s);

        final farTipX = _lerp(12.5, 18.2, uFlap);
        final farTipY = _lerp(6.8, -15.8, uFlap);
        final farCtrlX = _lerp(9.5, 11.2, uFlap);
        final farCtrlY = _lerp(-0.5, -11.5, uFlap);
        canvas.drawPath(
          Path()
            ..moveTo(2.0, -0.8)
            ..quadraticBezierTo(farCtrlX, farCtrlY, farTipX, farTipY)
            ..quadraticBezierTo(_lerp(10.8, 12.6, uFlap), _lerp(4.2, -5.2, uFlap), 7.4, 1.2)
            ..close(),
          Paint()..color = farWingCol,
        );
        canvas.drawPath(
          Path()
            ..moveTo(2.0, -0.8)
            ..quadraticBezierTo(farCtrlX, farCtrlY, farTipX, farTipY),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.85
            ..color = farRimCol,
        );

        canvas.drawPath(
          Path()
            ..moveTo(-15.8, 3.6)
            ..quadraticBezierTo(-7.0, 3.6, 4.8, 3.4)
            ..quadraticBezierTo(9.8, 2.8, 12.8, 0.6)
            ..quadraticBezierTo(8.8, -2.2, 4.5, -1.8)
            ..quadraticBezierTo(-4.0, -1.2, -16.6, 0.2)
            ..lineTo(-12.2, 1.8)
            ..close(),
          Paint()..color = bodyDark,
        );
        canvas.drawPath(
          Path()
            ..moveTo(-16.2, 0.4)
            ..quadraticBezierTo(-4.0, -1.5, 4.6, -2.0)
            ..quadraticBezierTo(9.0, -2.1, 12.6, 0.4)
            ..quadraticBezierTo(6.2, 1.1, -6.5, 1.5)
            ..close(),
          Paint()..color = bodyLight,
        );

        final nearTipX = _lerp(-13.8, -19.2, uFlap);
        final nearTipY = _lerp(11.4, -15.2, uFlap);
        final nearLeadX = _lerp(-5.0, -7.8, uFlap);
        final nearLeadY = _lerp(3.4, -10.8, uFlap);
        final nearTrailX = _lerp(-9.8, -12.8, uFlap);
        final nearTrailY = _lerp(7.8, -4.5, uFlap);

        canvas.drawPath(
          Path()
            ..moveTo(2.4, -0.3)
            ..quadraticBezierTo(nearLeadX, nearLeadY, nearTipX, nearTipY)
            ..quadraticBezierTo(nearTrailX, nearTrailY, -7.8, 2.0)
            ..close(),
          Paint()..color = flap < 0.05 ? nearDark : nearLit,
        );
        canvas.drawPath(
          Path()
            ..moveTo(2.4, -0.3)
            ..quadraticBezierTo(nearLeadX + 1.2, nearLeadY - 1.2, nearTipX, nearTipY)
            ..quadraticBezierTo(nearLeadX - 0.6, nearLeadY + 1.4, -2.4, 0.9)
            ..close(),
          Paint()..color = flap < 0.05 ? nearLit : nearEdge,
        );
        canvas.drawPath(
          Path()
            ..moveTo(1.8, -0.1)
            ..quadraticBezierTo(nearLeadX - 0.4, nearLeadY + 1.3, nearTipX * 0.94, nearTipY * 0.94),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.65
            ..color = creaseInk,
        );
        canvas.drawCircle(const Offset(0.8, -1.5), 0.95, Paint()..color = knotCol);
        canvas.restore();
      }
    }

    // 5. Warm twilight emergence glow
    final dropFlash = reduceMotion ? 0.0 : (vt >= 4.08 && vt < 5.35 ? math.exp(-(vt - 4.08) * 3.0) : 0.0);
    if (dropFlash > 0.01) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(
            radius: 0.78,
            colors: [
              const Color(0xFFFFF4D9).withValues(alpha: dropFlash * 0.28),
              const Color(0xFFE38A63).withValues(alpha: dropFlash * 0.16),
              Colors.transparent,
            ],
            stops: const [0.0, 0.55, 1.0],
          ).createShader(Offset.zero & size),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FinaleLivingOverlayPainter oldDelegate) =>
      oldDelegate.reduceMotion != reduceMotion;
}
