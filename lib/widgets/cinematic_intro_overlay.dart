import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// A short (~4.4s), movie-style opening splash overlay featuring the Ludo
/// champions clashing in an arena before smoothly fading onto the live board.
///
/// Designed to sit on top of [GameScreen] inside a [Stack] so assets, sounds,
/// and online room sync load in the background while the intro plays.
class CinematicIntroOverlay extends StatefulWidget {
  final VoidCallback onComplete;

  const CinematicIntroOverlay({super.key, required this.onComplete});

  @override
  State<CinematicIntroOverlay> createState() => _CinematicIntroOverlayState();
}

class _CinematicIntroOverlayState extends State<CinematicIntroOverlay>
    with SingleTickerProviderStateMixin {
  static const Duration _duration = Duration(milliseconds: 4400);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _duration,
  );

  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _finish();
      }
    });
    _controller.forward();
  }

  void _finish() {
    if (_finished || !mounted) return;
    _finished = true;
    widget.onComplete();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _seg(double t, double start, double end) {
    return ((t - start) / (end - start)).clamp(0.0, 1.0);
  }

  Widget _fighterSprite(String assetPath, double size, {bool flipX = false}) {
    final Widget img = Image.asset(
      assetPath,
      width: size,
      height: size,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => Icon(
        Icons.auto_awesome_rounded,
        size: size * 0.55,
        color: const Color(0xFFFCD34D),
      ),
    );
    if (!flipX) return img;
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()..scaleByDouble(-1.0, 1.0, 1.0, 1.0),
      child: img,
    );
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: _finished,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final double t = _controller.value; // 0.0 -> 1.0 over 4.4s

          // Overall fade-out onto the live board during the final 0.7s.
          final double exitFade = 1.0 - Curves.easeInCubic.transform(_seg(t, 0.84, 1.0));

          // Micro screen shake right at the Fire Drake vs. Silent Blades clash.
          final double shakeT = _seg(t, 0.32, 0.44);
          final double shakeAmp = shakeT > 0 && shakeT < 1
              ? (1.0 - shakeT) * 9.0
              : 0.0;
          final double shakeX = shakeAmp * math.sin(shakeT * math.pi * 10);
          final double shakeY = shakeAmp * math.cos(shakeT * math.pi * 8) * 0.6;

          // Letterbox bars slide in for a theatrical widescreen feel.
          final double barFactor =
              Curves.easeOutCubic.transform(_seg(t, 0.0, 0.14)) *
              (1.0 - Curves.easeInCubic.transform(_seg(t, 0.78, 0.94)));

          // Scene 1: Fire Drake (left) vs Silent Blades (right) clash.
          final double clashIn = Curves.easeOutBack.transform(_seg(t, 0.14, 0.34));
          final double clashHold = 1.0 - Curves.easeInCubic.transform(_seg(t, 0.48, 0.60));
          final double clashOpacity = (_seg(t, 0.10, 0.18) * clashHold).clamp(0.0, 1.0);
          final double impactT = _seg(t, 0.32, 0.56);

          // Scene 2: Four champions assemble around the arena.
          final double squadIn = Curves.easeOutBack.transform(_seg(t, 0.46, 0.68));
          final double squadFade =
              (_seg(t, 0.44, 0.54) * (1.0 - _seg(t, 0.82, 0.92))).clamp(0.0, 1.0);

          // Scene 3: Hero LUDO emblem punch & shimmer.
          final double titleIn = Curves.easeOutBack.transform(_seg(t, 0.56, 0.74));
          final double titleOpacity =
              (_seg(t, 0.54, 0.64) * (1.0 - _seg(t, 0.88, 1.0))).clamp(0.0, 1.0);
          final double shimmerT = _seg(t, 0.66, 0.86);

          return Opacity(
            opacity: exitFade,
            child: Material(
              color: Colors.transparent,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final double w = constraints.maxWidth;
                  final double h = constraints.maxHeight;
                  final double minDim = math.min(w, h);
                  final double barHeight = (h * 0.085).clamp(24.0, 56.0) * barFactor;
                  final double heroSize = (minDim * 0.34).clamp(110.0, 185.0);
                  final double sideSize = (minDim * 0.24).clamp(76.0, 130.0);

                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      // Deep cinematic arena backdrop + speed rays + shockwave.
                      Transform.translate(
                        offset: Offset(shakeX, shakeY),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: RadialGradient(
                                  center: Alignment(0, -0.05),
                                  radius: 0.95,
                                  colors: [
                                    Color(0xFF1E3A8A),
                                    Color(0xFF111827),
                                    Color(0xFF050814),
                                  ],
                                ),
                              ),
                            ),
                            CustomPaint(
                              painter: _ArenaFxPainter(
                                progress: t,
                                impactT: impactT,
                                squadFade: squadFade,
                              ),
                            ),

                            // Scene 1: Fire Drake vs. Silent Blades clash.
                            if (clashOpacity > 0.01)
                              Opacity(
                                opacity: clashOpacity,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    // Fire Drake swoops in from the left.
                                    Transform.translate(
                                      offset: Offset(
                                        (-w * 0.55) * (1.0 - clashIn) - heroSize * 0.34,
                                        -h * 0.04 * (1.0 - clashIn),
                                      ),
                                      child: Transform.rotate(
                                        angle: 0.14 * (1.0 - impactT),
                                        child: Container(
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            boxShadow: [
                                              BoxShadow(
                                                color: const Color(0xFFFF6D00)
                                                    .withValues(alpha: 0.55),
                                                blurRadius: 42,
                                                spreadRadius: 6,
                                              ),
                                            ],
                                          ),
                                          child: _fighterSprite(
                                            'assets/tokens/dragon.png',
                                            heroSize,
                                          ),
                                        ),
                                      ),
                                    ),
                                    // Silent Blades dashes in from the right.
                                    Transform.translate(
                                      offset: Offset(
                                        (w * 0.55) * (1.0 - clashIn) + heroSize * 0.34,
                                        h * 0.04 * (1.0 - clashIn),
                                      ),
                                      child: Transform.rotate(
                                        angle: -0.14 * (1.0 - impactT),
                                        child: Container(
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            boxShadow: [
                                              BoxShadow(
                                                color: const Color(0xFF38BDF8)
                                                    .withValues(alpha: 0.55),
                                                blurRadius: 42,
                                                spreadRadius: 6,
                                              ),
                                            ],
                                          ),
                                          child: _fighterSprite(
                                            'assets/tokens/runner.png',
                                            heroSize * 0.94,
                                            flipX: true,
                                          ),
                                        ),
                                      ),
                                    ),
                                    // Clash flash & sparks burst at impact.
                                    if (impactT > 0 && impactT < 1)
                                      Container(
                                        width: minDim * (0.20 + 0.55 * impactT),
                                        height: minDim * (0.20 + 0.55 * impactT),
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: const Color(0xFFFDE047)
                                                .withValues(alpha: 1.0 - impactT),
                                            width: 4.5 * (1.0 - impactT * 0.6),
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: const Color(0xFFFF9800)
                                                  .withValues(alpha: 0.65 * (1.0 - impactT)),
                                              blurRadius: 30,
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ),

                            // Scene 2: Champions assemble from all 4 corners.
                            if (squadFade > 0.01)
                              Opacity(
                                opacity: squadFade,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    _cornerFighter(
                                      asset: 'assets/tokens/robot.png',
                                      size: sideSize,
                                      dx: -minDim * 0.30,
                                      dy: -minDim * 0.24,
                                      enter: squadIn,
                                      glow: const Color(0xFF38BDF8),
                                    ),
                                    _cornerFighter(
                                      asset: 'assets/tokens/reaper.png',
                                      size: sideSize,
                                      dx: minDim * 0.30,
                                      dy: -minDim * 0.24,
                                      enter: squadIn,
                                      glow: const Color(0xFF818CF8),
                                    ),
                                    _cornerFighter(
                                      asset: 'assets/tokens/headless.png',
                                      size: sideSize,
                                      dx: -minDim * 0.30,
                                      dy: minDim * 0.24,
                                      enter: squadIn,
                                      glow: const Color(0xFFFF9800),
                                    ),
                                    _cornerFighter(
                                      asset: 'assets/tokens/brawler.png',
                                      size: sideSize,
                                      dx: minDim * 0.30,
                                      dy: minDim * 0.24,
                                      enter: squadIn,
                                      glow: const Color(0xFFFBBF24),
                                    ),
                                  ],
                                ),
                              ),

                            // Scene 3: Theatrical Hero Title Crest.
                            if (titleOpacity > 0.01)
                              Center(
                                child: Opacity(
                                  opacity: titleOpacity,
                                  child: Transform.scale(
                                    scale: 0.72 + 0.28 * titleIn,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        ShaderMask(
                                          shaderCallback: (bounds) {
                                            final double slide = -0.4 + 1.8 * shimmerT;
                                            return LinearGradient(
                                              begin: Alignment(slide - 0.5, -0.3),
                                              end: Alignment(slide + 0.5, 0.3),
                                              colors: const [
                                                Color(0xFFF59E0B),
                                                Color(0xFFFFFBEB),
                                                Color(0xFFFCD34D),
                                                Color(0xFFF59E0B),
                                              ],
                                            ).createShader(bounds);
                                          },
                                          child: Text(
                                            'LUDO',
                                            style: TextStyle(
                                              fontSize: (minDim * 0.16).clamp(48.0, 82.0),
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 10,
                                              color: Colors.white,
                                              shadows: const [
                                                Shadow(
                                                  color: Color(0xFFF59E0B),
                                                  blurRadius: 24,
                                                ),
                                                Shadow(
                                                  color: Colors.black,
                                                  blurRadius: 10,
                                                  offset: Offset(0, 4),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(999),
                                            border: Border.all(
                                              color: const Color(0xFFFCD34D)
                                                  .withValues(alpha: 0.7),
                                            ),
                                            color: Colors.black.withValues(alpha: 0.35),
                                          ),
                                          child: const Text(
                                            'CLASH OF CHAMPIONS',
                                            style: TextStyle(
                                              color: Color(0xFFFDE68A),
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 3.2,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),

                      // Top & bottom cinema letterbox bars.
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: barHeight,
                        child: const ColoredBox(color: Colors.black),
                      ),
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        height: barHeight,
                        child: const ColoredBox(color: Colors.black),
                      ),

                      // Subtle Skip button so returning players can jump right in.
                      Positioned(
                        top: math.max(12.0, MediaQuery.paddingOf(context).top + 8),
                        right: 14,
                        child: TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white70,
                            backgroundColor: Colors.black.withValues(alpha: 0.45),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                              side: const BorderSide(color: Colors.white24),
                            ),
                          ),
                          onPressed: _finish,
                          icon: const Icon(Icons.skip_next_rounded, size: 16),
                          label: const Text(
                            'Skip',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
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
        },
      ),
    );
  }

  Widget _cornerFighter({
    required String asset,
    required double size,
    required double dx,
    required double dy,
    required double enter,
    required Color glow,
  }) {
    final double offsetFactor = 1.85 - 0.85 * enter;
    return Transform.translate(
      offset: Offset(dx * offsetFactor, dy * offsetFactor),
      child: Transform.scale(
        scale: 0.55 + 0.45 * enter,
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: glow.withValues(alpha: 0.42),
                blurRadius: 28,
                spreadRadius: 2,
              ),
            ],
          ),
          child: _fighterSprite(asset, size),
        ),
      ),
    );
  }
}

class _ArenaFxPainter extends CustomPainter {
  final double progress;
  final double impactT;
  final double squadFade;

  const _ArenaFxPainter({
    required this.progress,
    required this.impactT,
    required this.squadFade,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double maxRadius = size.longestSide * 0.72;

    // Rotating subtle cinematic sunburst rays.
    final Paint rayPaint = Paint()
      ..color = const Color(0xFFFCD34D).withValues(alpha: 0.045 + 0.04 * squadFade)
      ..style = PaintingStyle.fill;
    const int rayCount = 12;
    final double baseAngle = progress * 0.55;
    for (int i = 0; i < rayCount; i++) {
      final double a0 = baseAngle + (i * 2 * math.pi / rayCount);
      final double a1 = a0 + math.pi / (rayCount * 2.4);
      final Path path = Path()
        ..moveTo(center.dx, center.dy)
        ..lineTo(
          center.dx + math.cos(a0) * maxRadius,
          center.dy + math.sin(a0) * maxRadius,
        )
        ..lineTo(
          center.dx + math.cos(a1) * maxRadius,
          center.dy + math.sin(a1) * maxRadius,
        )
        ..close();
      canvas.drawPath(path, rayPaint);
    }

    // Golden sparks flying outward when Fire Drake and Silent Blades collide.
    if (impactT > 0 && impactT < 1) {
      final Paint sparkPaint = Paint()..style = PaintingStyle.fill;
      const int sparkCount = 18;
      for (int i = 0; i < sparkCount; i++) {
        final double angle = (i * 2 * math.pi / sparkCount) + (i.isEven ? 0.1 : -0.1);
        final double dist =
            (28 + (i % 3) * 18) + impactT * (size.shortestSide * (0.36 + (i % 4) * 0.06));
        final Offset pt = Offset(
          center.dx + math.cos(angle) * dist,
          center.dy + math.sin(angle) * dist,
        );
        sparkPaint.color = (i.isEven
                ? const Color(0xFFFDE047)
                : const Color(0xFFFF7043))
            .withValues(alpha: (1.0 - impactT).clamp(0.0, 1.0));
        canvas.drawCircle(pt, (4.5 - 2.5 * impactT).clamp(1.2, 5.0), sparkPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ArenaFxPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.impactT != impactT ||
        oldDelegate.squadFade != squadFade;
  }
}
