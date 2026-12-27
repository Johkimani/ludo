import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// A ~9.2s theatrical opening intro showing the Ludo champions dueling with
/// signature attacks and K.O. knockbacks before revealing the live board.
class CinematicIntroOverlay extends StatefulWidget {
  final VoidCallback onComplete;

  const CinematicIntroOverlay({super.key, required this.onComplete});

  @override
  State<CinematicIntroOverlay> createState() => _CinematicIntroOverlayState();
}

class _CinematicIntroOverlayState extends State<CinematicIntroOverlay>
    with SingleTickerProviderStateMixin {
  static const Duration _duration = Duration(milliseconds: 9200);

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
          final double t = _controller.value; // 0.0 -> 1.0 over 9.2s

          final double exitFade =
              1.0 - Curves.easeInCubic.transform(_seg(t, 0.90, 1.0));

          // Widescreen cinema letterbox bars.
          final double barFactor =
              Curves.easeOutCubic.transform(_seg(t, 0.0, 0.08)) *
              (1.0 - Curves.easeInCubic.transform(_seg(t, 0.87, 0.97)));

          // --- ACT 1: Fire Drake vs. Silent Blades (0.00 -> 0.30) ---
          final double act1In =
              Curves.easeOutBack.transform(_seg(t, 0.02, 0.12));
          final double act1Fade =
              (_seg(t, 0.01, 0.06) * (1.0 - _seg(t, 0.25, 0.31)))
                  .clamp(0.0, 1.0);
          final double fireBeamT = _seg(t, 0.11, 0.22);
          final double slashT = _seg(t, 0.14, 0.24);
          final double act1Impact = _seg(t, 0.15, 0.28);

          // --- ACT 2: Mecha Bot vs. No-Head Ned (0.27 -> 0.57) ---
          final double act2In =
              Curves.easeOutBack.transform(_seg(t, 0.28, 0.37));
          final double act2Fade =
              (_seg(t, 0.27, 0.32) * (1.0 - _seg(t, 0.52, 0.58)))
                  .clamp(0.0, 1.0);
          final double laserT = _seg(t, 0.36, 0.48);
          final double act2Hit = _seg(t, 0.40, 0.55);

          // --- ACT 3: Scythe Guy vs. Timber Cat (0.53 -> 0.80) ---
          final double act3In =
              Curves.easeOutBack.transform(_seg(t, 0.54, 0.63));
          final double act3Fade =
              (_seg(t, 0.53, 0.58) * (1.0 - _seg(t, 0.75, 0.81)))
                  .clamp(0.0, 1.0);
          final double scytheSlashT = _seg(t, 0.62, 0.73);
          final double act3Hit = _seg(t, 0.65, 0.79);

          // --- ACT 4: Assemble + Hero Title Crest (0.74 -> 1.00) ---
          final double squadIn =
              Curves.easeOutBack.transform(_seg(t, 0.74, 0.86));
          final double squadFade =
              (_seg(t, 0.74, 0.80) * (1.0 - _seg(t, 0.92, 1.0)))
                  .clamp(0.0, 1.0);
          final double titleIn =
              Curves.easeOutBack.transform(_seg(t, 0.77, 0.88));
          final double titleOpacity =
              (_seg(t, 0.76, 0.82) * (1.0 - _seg(t, 0.92, 1.0)))
                  .clamp(0.0, 1.0);
          final double shimmerT = _seg(t, 0.82, 0.95);

          // Combined micro screen-shake on all three impacts.
          double shakeAmp = 0.0;
          double shakePhase = 0.0;
          if (act1Impact > 0 && act1Impact < 0.7) {
            shakeAmp = (1.0 - act1Impact / 0.7) * 9.0;
            shakePhase = act1Impact * math.pi * 12;
          } else if (act2Hit > 0 && act2Hit < 0.7) {
            shakeAmp = (1.0 - act2Hit / 0.7) * 10.0;
            shakePhase = act2Hit * math.pi * 14;
          } else if (act3Hit > 0 && act3Hit < 0.7) {
            shakeAmp = (1.0 - act3Hit / 0.7) * 11.0;
            shakePhase = act3Hit * math.pi * 12;
          }
          final double shakeX = shakeAmp * math.sin(shakePhase);
          final double shakeY = shakeAmp * math.cos(shakePhase * 0.85) * 0.6;

          return Opacity(
            opacity: exitFade,
            child: Material(
              color: Colors.transparent,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final double w = constraints.maxWidth;
                  final double h = constraints.maxHeight;
                  final double minDim = math.min(w, h);
                  final double barHeight =
                      (h * 0.08).clamp(22.0, 52.0) * barFactor;
                  final double heroSize = (minDim * 0.34).clamp(108.0, 182.0);
                  final double sideSize = (minDim * 0.23).clamp(72.0, 124.0);

                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      Transform.translate(
                        offset: Offset(shakeX, shakeY),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: RadialGradient(
                                  center: Alignment(0, -0.05),
                                  radius: 0.98,
                                  colors: [
                                    Color(0xFF1E3A8A),
                                    Color(0xFF0F172A),
                                    Color(0xFF040712),
                                  ],
                                ),
                              ),
                            ),
                            CustomPaint(
                              painter: _ArenaCombatFxPainter(
                                progress: t,
                                fireBeamT: fireBeamT * act1Fade,
                                slashT: slashT * act1Fade,
                                laserT: laserT * act2Fade,
                                scytheSlashT: scytheSlashT * act3Fade,
                                impact1: act1Impact,
                                impact2: act2Hit,
                                impact3: act3Hit,
                                squadFade: squadFade,
                              ),
                            ),

                            // ACT 1: Fire Drake breathes flame & Silent Blades slashes
                            if (act1Fade > 0.01)
                              Opacity(
                                opacity: act1Fade,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    // Fire Drake (attacker)
                                    Transform.translate(
                                      offset: Offset(
                                        (-w * 0.55) * (1.0 - act1In) -
                                            minDim * 0.24,
                                        -h * 0.03 * (1.0 - act1In),
                                      ),
                                      child: _fighterWithGlow(
                                        'assets/tokens/dragon.png',
                                        heroSize,
                                        const Color(0xFFFF6D00),
                                      ),
                                    ),
                                    // Silent Blades (struck & knocked back slightly)
                                    Transform.translate(
                                      offset: Offset(
                                        (w * 0.55) * (1.0 - act1In) +
                                            minDim * 0.24 +
                                            act1Impact * minDim * 0.16,
                                        -act1Impact * minDim * 0.06,
                                      ),
                                      child: Transform.rotate(
                                        angle: act1Impact * 0.42,
                                        child: Opacity(
                                          opacity:
                                              (1.0 - act1Impact * 0.45)
                                                  .clamp(0.0, 1.0),
                                          child: _fighterWithGlow(
                                            'assets/tokens/runner.png',
                                            heroSize * 0.92,
                                            const Color(0xFF38BDF8),
                                            flipX: true,
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (act1Impact > 0.12 && act1Impact < 0.85)
                                      _koBadge(
                                        label: 'BURN!',
                                        color: const Color(0xFFFF7043),
                                        offset: Offset(
                                          minDim * 0.22,
                                          -heroSize * 0.62,
                                        ),
                                        scale: Curves.elasticOut.transform(
                                          _seg(act1Impact, 0.12, 0.55),
                                        ),
                                      ),
                                  ],
                                ),
                              ),

                            // ACT 2: Mecha Bot fires twin laser & KOs No-Head Ned
                            if (act2Fade > 0.01)
                              Opacity(
                                opacity: act2Fade,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    // Mecha Bot (attacker)
                                    Transform.translate(
                                      offset: Offset(
                                        (-w * 0.55) * (1.0 - act2In) -
                                            minDim * 0.24,
                                        0,
                                      ),
                                      child: _fighterWithGlow(
                                        'assets/tokens/robot.png',
                                        heroSize,
                                        const Color(0xFF38BDF8),
                                      ),
                                    ),
                                    // No-Head Ned (hit & spun away)
                                    Transform.translate(
                                      offset: Offset(
                                        (w * 0.55) * (1.0 - act2In) +
                                            minDim * 0.24 +
                                            act2Hit * minDim * 0.22,
                                        -act2Hit * minDim * 0.09,
                                      ),
                                      child: Transform.rotate(
                                        angle: act2Hit * 0.65,
                                        child: Opacity(
                                          opacity:
                                              (1.0 - act2Hit * 0.6)
                                                  .clamp(0.0, 1.0),
                                          child: _fighterWithGlow(
                                            'assets/tokens/headless.png',
                                            heroSize * 0.94,
                                            const Color(0xFFFF9800),
                                            flipX: true,
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (act2Hit > 0.10 && act2Hit < 0.85)
                                      _koBadge(
                                        label: 'ZAP K.O.!',
                                        color: const Color(0xFF38BDF8),
                                        offset: Offset(
                                          minDim * 0.22,
                                          -heroSize * 0.60,
                                        ),
                                        scale: Curves.elasticOut.transform(
                                          _seg(act2Hit, 0.10, 0.55),
                                        ),
                                      ),
                                  ],
                                ),
                              ),

                            // ACT 3: Scythe Guy cleaves Timber Cat
                            if (act3Fade > 0.01)
                              Opacity(
                                opacity: act3Fade,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    // Scythe Guy gliding forward
                                    Transform.translate(
                                      offset: Offset(
                                        (-w * 0.52) * (1.0 - act3In) -
                                            minDim * 0.22 +
                                            scytheSlashT * minDim * 0.14,
                                        math.sin(scytheSlashT * math.pi) *
                                            -14.0,
                                      ),
                                      child: _fighterWithGlow(
                                        'assets/tokens/reaper.png',
                                        heroSize,
                                        const Color(0xFF818CF8),
                                        flipX: true,
                                      ),
                                    ),
                                    // Timber Cat knocked tumbling away
                                    Transform.translate(
                                      offset: Offset(
                                        (w * 0.52) * (1.0 - act3In) +
                                            minDim * 0.24 +
                                            act3Hit * minDim * 0.24,
                                        -math.sin(act3Hit * math.pi) *
                                            minDim *
                                            0.18,
                                      ),
                                      child: Transform.rotate(
                                        angle: act3Hit * 1.1,
                                        child: Opacity(
                                          opacity:
                                              (1.0 - act3Hit * 0.6)
                                                  .clamp(0.0, 1.0),
                                          child: _fighterWithGlow(
                                            'assets/tokens/brawler.png',
                                            heroSize * 0.90,
                                            const Color(0xFFFBBF24),
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (act3Hit > 0.10 && act3Hit < 0.85)
                                      _koBadge(
                                        label: 'SLASH!',
                                        color: const Color(0xFFA78BFA),
                                        offset: Offset(
                                          minDim * 0.20,
                                          -heroSize * 0.60,
                                        ),
                                        scale: Curves.elasticOut.transform(
                                          _seg(act3Hit, 0.10, 0.55),
                                        ),
                                      ),
                                  ],
                                ),
                              ),

                            // ACT 4: Champions assemble around the golden LUDO crest
                            if (squadFade > 0.01)
                              Opacity(
                                opacity: squadFade,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    _cornerFighter(
                                      asset: 'assets/tokens/dragon.png',
                                      size: sideSize,
                                      dx: -minDim * 0.30,
                                      dy: -minDim * 0.25,
                                      enter: squadIn,
                                      glow: const Color(0xFFFF7043),
                                    ),
                                    _cornerFighter(
                                      asset: 'assets/tokens/robot.png',
                                      size: sideSize,
                                      dx: minDim * 0.30,
                                      dy: -minDim * 0.25,
                                      enter: squadIn,
                                      glow: const Color(0xFF38BDF8),
                                    ),
                                    _cornerFighter(
                                      asset: 'assets/tokens/reaper.png',
                                      size: sideSize,
                                      dx: -minDim * 0.30,
                                      dy: minDim * 0.25,
                                      enter: squadIn,
                                      glow: const Color(0xFF818CF8),
                                    ),
                                    _cornerFighter(
                                      asset: 'assets/tokens/runner.png',
                                      size: sideSize,
                                      dx: minDim * 0.30,
                                      dy: minDim * 0.25,
                                      enter: squadIn,
                                      glow: const Color(0xFFFBBF24),
                                    ),
                                  ],
                                ),
                              ),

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
                                            final double slide =
                                                -0.4 + 1.8 * shimmerT;
                                            return LinearGradient(
                                              begin: Alignment(
                                                slide - 0.5,
                                                -0.3,
                                              ),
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
                                              fontSize: (minDim * 0.16)
                                                  .clamp(48.0, 82.0),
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
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            border: Border.all(
                                              color: const Color(0xFFFCD34D)
                                                  .withValues(alpha: 0.7),
                                            ),
                                            color: Colors.black
                                                .withValues(alpha: 0.35),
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

                      // Cinema letterbox bars.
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

                      // Skip button.
                      Positioned(
                        top: math.max(
                          12.0,
                          MediaQuery.paddingOf(context).top + 8,
                        ),
                        right: 14,
                        child: TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white70,
                            backgroundColor:
                                Colors.black.withValues(alpha: 0.45),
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

  Widget _fighterWithGlow(
    String asset,
    double size,
    Color glow, {
    bool flipX = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: glow.withValues(alpha: 0.52),
            blurRadius: 40,
            spreadRadius: 5,
          ),
        ],
      ),
      child: _fighterSprite(asset, size, flipX: flipX),
    );
  }

  Widget _koBadge({
    required String label,
    required Color color,
    required Offset offset,
    required double scale,
  }) {
    return Transform.translate(
      offset: offset,
      child: Transform.scale(
        scale: scale.clamp(0.0, 1.35),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.7),
                blurRadius: 16,
              ),
            ],
          ),
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.2,
            ),
          ),
        ),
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
        child: _fighterWithGlow(asset, size, glow),
      ),
    );
  }
}

class _ArenaCombatFxPainter extends CustomPainter {
  final double progress;
  final double fireBeamT;
  final double slashT;
  final double laserT;
  final double scytheSlashT;
  final double impact1;
  final double impact2;
  final double impact3;
  final double squadFade;

  const _ArenaCombatFxPainter({
    required this.progress,
    required this.fireBeamT,
    required this.slashT,
    required this.laserT,
    required this.scytheSlashT,
    required this.impact1,
    required this.impact2,
    required this.impact3,
    required this.squadFade,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double minDim = size.shortestSide;
    final double maxRadius = size.longestSide * 0.72;

    // Rotating cinematic sunburst rays.
    final Paint rayPaint = Paint()
      ..color = const Color(0xFFFCD34D).withValues(alpha: 0.04 + 0.045 * squadFade)
      ..style = PaintingStyle.fill;
    const int rayCount = 12;
    final double baseAngle = progress * 0.5;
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

    // Act 1: Fire Drake blazing flame stream.
    if (fireBeamT > 0 && fireBeamT < 1) {
      final double startX = center.dx - minDim * 0.16;
      final double endX = startX + (minDim * 0.44) * math.sin(fireBeamT * math.pi);
      final Rect beamRect = Rect.fromLTRB(
        startX,
        center.dy - 16,
        endX.clamp(startX + 4, size.width),
        center.dy + 16,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(beamRect, const Radius.circular(18)),
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xFFFFF176), Color(0xFFFF9800), Color(0xFFFF3D00)],
          ).createShader(beamRect)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(beamRect.deflate(5), const Radius.circular(12)),
        Paint()..color = const Color(0xFFFFFDE7).withValues(alpha: 0.9),
      );
    }

    // Act 1: Silent Blades silver slash arc.
    if (slashT > 0 && slashT < 1) {
      final Paint slashPaint = Paint()
        ..color = Colors.white.withValues(alpha: (1.0 - slashT).clamp(0.0, 1.0))
        ..strokeWidth = 6 * (1.0 - slashT * 0.5)
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      final Rect arcRect = Rect.fromCenter(
        center: Offset(center.dx + minDim * 0.08, center.dy),
        width: minDim * 0.42,
        height: minDim * 0.42,
      );
      canvas.drawArc(arcRect, -0.8, 1.7 * slashT, false, slashPaint);
    }

    // Act 2: Mecha Bot twin cyan laser beam.
    if (laserT > 0 && laserT < 1) {
      final double startX = center.dx - minDim * 0.16;
      final double endX = startX + (minDim * 0.56) * laserT;
      final Paint glowPaint = Paint()
        ..color = const Color(0xFF38BDF8)
            .withValues(alpha: (1.0 - laserT * 0.4).clamp(0.0, 1.0))
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round;
      final Paint corePaint = Paint()
        ..color = Colors.white
            .withValues(alpha: (1.0 - laserT * 0.3).clamp(0.0, 1.0))
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(startX, center.dy - 8),
        Offset(endX, center.dy - 8),
        glowPaint,
      );
      canvas.drawLine(
        Offset(startX, center.dy - 8),
        Offset(endX, center.dy - 8),
        corePaint,
      );
    }

    // Act 3: Scythe Guy glowing purple-silver crescent cleave.
    if (scytheSlashT > 0 && scytheSlashT < 1) {
      final Paint cleave = Paint()
        ..color = const Color(0xFFC4B5FD)
            .withValues(alpha: (1.0 - scytheSlashT).clamp(0.0, 1.0))
        ..strokeWidth = 12 * (1.0 - scytheSlashT * 0.55)
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      final Rect arcRect = Rect.fromCenter(
        center: Offset(center.dx + minDim * 0.12, center.dy),
        width: minDim * 0.56,
        height: minDim * 0.48,
      );
      canvas.drawArc(arcRect, -1.25, 2.5 * scytheSlashT, false, cleave);
    }

    // Reusable spark bursts for all 3 impacts.
    _paintSparks(
      canvas,
      Offset(center.dx + minDim * 0.22, center.dy),
      minDim,
      impact1,
      const Color(0xFFFF7043),
      const Color(0xFFFDE047),
    );
    _paintSparks(
      canvas,
      Offset(center.dx + minDim * 0.24, center.dy),
      minDim,
      impact2,
      const Color(0xFF38BDF8),
      Colors.white,
    );
    _paintSparks(
      canvas,
      Offset(center.dx + minDim * 0.20, center.dy),
      minDim,
      impact3,
      const Color(0xFFA78BFA),
      const Color(0xFFE9D5FF),
    );
  }

  void _paintSparks(
    Canvas canvas,
    Offset origin,
    double minDim,
    double t,
    Color c1,
    Color c2,
  ) {
    if (t <= 0 || t >= 1) return;
    final Paint ring = Paint()
      ..color = c2.withValues(alpha: (1.0 - t).clamp(0.0, 1.0))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0 * (1.0 - t * 0.6);
    canvas.drawCircle(origin, minDim * (0.06 + 0.28 * t), ring);

    final Paint spark = Paint()..style = PaintingStyle.fill;
    for (int i = 0; i < 14; i++) {
      final double a = (i * 2 * math.pi / 14) + 0.12;
      final double dist = (18 + (i % 3) * 12) + t * minDim * 0.30;
      spark.color = (i.isEven ? c1 : c2).withValues(alpha: (1.0 - t).clamp(0.0, 1.0));
      canvas.drawCircle(
        Offset(origin.dx + math.cos(a) * dist, origin.dy + math.sin(a) * dist),
        (4.5 - 2.6 * t).clamp(1.0, 4.5),
        spark,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ArenaCombatFxPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.fireBeamT != fireBeamT ||
        oldDelegate.slashT != slashT ||
        oldDelegate.laserT != laserT ||
        oldDelegate.scytheSlashT != scytheSlashT ||
        oldDelegate.impact1 != impact1 ||
        oldDelegate.impact2 != impact2 ||
        oldDelegate.impact3 != impact3 ||
        oldDelegate.squadFade != squadFade;
  }
}
