import 'dart:math' as math;

import 'package:ludo_game/logic/board_coordinates.dart';
import 'package:ludo_game/models/token.dart';
import 'package:material_ui/material_ui.dart';

class CaptureCombatFx extends StatefulWidget {
  final CaptureBurstEvent burst;
  final double cellSize;

  const CaptureCombatFx({
    super.key,
    required this.burst,
    required this.cellSize,
  });

  @override
  State<CaptureCombatFx> createState() => _CaptureCombatFxState();
}

class _CaptureCombatFxState extends State<CaptureCombatFx>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double fxSize = widget.cellSize * 2.8;
    final double left =
        widget.burst.col * widget.cellSize +
        widget.cellSize * 0.5 -
        fxSize * 0.5;
    final double top =
        widget.burst.row * widget.cellSize +
        widget.cellSize * 0.5 -
        fxSize * 0.5;

    return Positioned(
      left: left,
      top: top,
      width: fxSize,
      height: fxSize,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              size: Size(fxSize, fxSize),
              painter: _CaptureCombatPainter(
                archetype: widget.burst.archetype,
                teamColor: BoardCoordinates.primaryColor(
                  widget.burst.attackerColor,
                ),
                progress: _controller.value,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _CaptureCombatPainter extends CustomPainter {
  final TokenArchetype archetype;
  final Color teamColor;
  final double progress;

  const _CaptureCombatPainter({
    required this.archetype,
    required this.teamColor,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double t = progress.clamp(0.0, 1.0);
    final double fade = t < 0.72 ? 1.0 : ((1.0 - t) / 0.28).clamp(0.0, 1.0);
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double r = size.width * 0.44;

    switch (archetype) {
      case TokenArchetype.dragon:
        _paintDragonFireBreath(canvas, center, r, t, fade);
      case TokenArchetype.runner:
        _paintSilentBladeTripleSlash(canvas, center, r, t, fade);
      case TokenArchetype.robot:
        _paintMechaOrbitalStrike(canvas, center, r, t, fade);
      case TokenArchetype.ufo:
        _paintUfoAbductionBeam(canvas, center, r, t, fade);
      case TokenArchetype.headless:
        _paintPumpkinTossAndBats(canvas, center, r, t, fade);
      case TokenArchetype.reaper:
        _paintReaperSoulVortex(canvas, center, r, t, fade);
      case TokenArchetype.brawler:
        _paintTimberLogSmash(canvas, center, r, t, fade);
      case TokenArchetype.starfish:
        _paintStarfishWhirlpool(canvas, center, r, t, fade);
      case TokenArchetype.classic:
        _paintRoyalStarSlam(canvas, center, r, t, fade);
    }
  }

  /// 1. Fire Drake: Sweeping fire-breath cone from above-left + rising embers.
  void _paintDragonFireBreath(
    Canvas canvas,
    Offset center,
    double r,
    double t,
    double fade,
  ) {
    final Offset mouthOrigin = center + Offset(-r * 0.55, -r * 0.65);
    final double coneLen =
        r * (0.4 + 1.05 * math.sin(math.min(t * 1.4, 1.0) * math.pi * 0.5));
    final Path cone = Path()
      ..moveTo(mouthOrigin.dx, mouthOrigin.dy)
      ..lineTo(center.dx + coneLen * 0.65, center.dy - r * 0.08)
      ..quadraticBezierTo(
        center.dx + r * 0.15,
        center.dy + coneLen * 0.52,
        center.dx - r * 0.25,
        center.dy + r * 0.35,
      )
      ..close();

    canvas.drawPath(
      cone,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFFFFFDE7).withValues(alpha: 0.96 * fade),
            const Color(0xFFFF9800).withValues(alpha: 0.90 * fade),
            const Color(0xFFD50000).withValues(alpha: 0.65 * fade),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: r))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    // Dancing flame tongues inside burn zone
    for (int i = 0; i < 6; i++) {
      final double a = (i * math.pi / 3) + math.sin(t * 18 + i) * 0.22;
      final double dist = r * (0.18 + 0.52 * t);
      final Offset tip =
          center +
          Offset(math.cos(a) * dist, math.sin(a) * dist - r * 0.28 * t);
      canvas.drawCircle(
        tip,
        r * 0.11 * (1.0 - t * 0.4),
        Paint()..color = const Color(0xFFFFCA28).withValues(alpha: 0.92 * fade),
      );
    }
  }

  /// 2. Silent Blades: Rapid triple ninja slash + smoke bomb puff!
  void _paintSilentBladeTripleSlash(
    Canvas canvas,
    Offset center,
    double r,
    double t,
    double fade,
  ) {
    // Ninja smoke cloud puff on impact
    for (int i = 0; i < 5; i++) {
      final double a = i * (2 * math.pi / 5) + 0.4;
      final double puffDist = r * 0.34 * t;
      canvas.drawCircle(
        center + Offset(math.cos(a) * puffDist, math.sin(a) * puffDist),
        r * (0.18 + 0.12 * t),
        Paint()
          ..color = const Color(0xFF94A3B8).withValues(alpha: 0.38 * fade)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
    }

    // 3 razor crescent blade slashes at different timings & angles
    const List<(double, double, Color)> slashes = [
      (0.0, -0.78, Color(0xFF38BDF8)),
      (0.16, 0.78, Color(0xFFFBBF24)),
      (0.32, 0.08, Color(0xFFF43F5E)),
    ];
    for (final (start, angle, glow) in slashes) {
      final double p = ((t - start) / 0.38).clamp(0.0, 1.0);
      if (p <= 0) continue;
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);
      final double len = r * 1.8 * math.sin(p * math.pi * 0.5);
      final Path blade = Path()
        ..moveTo(-len * 0.55, r * 0.10)
        ..quadraticBezierTo(0, -r * 0.25, len * 0.55, r * 0.06)
        ..quadraticBezierTo(0, -r * 0.07, -len * 0.55, r * 0.10)
        ..close();
      canvas.drawPath(
        blade,
        Paint()
          ..color = glow.withValues(alpha: 0.75 * fade)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      canvas.drawPath(
        blade,
        Paint()..color = Colors.white.withValues(alpha: 0.98 * fade),
      );
      canvas.restore();
    }
  }

  /// 3. Mecha Bot: Spinning targeting crosshair + twin orbital laser strike!
  void _paintMechaOrbitalStrike(
    Canvas canvas,
    Offset center,
    double r,
    double t,
    double fade,
  ) {
    // Rotating sci-fi target reticle
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(t * math.pi * 1.5);
    final Paint reticle = Paint()
      ..color = const Color(0xFF38BDF8).withValues(alpha: 0.90 * fade)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    final double retR = r * (0.65 - 0.18 * math.min(t * 2, 1.0));
    canvas.drawCircle(Offset.zero, retR, reticle);
    for (int i = 0; i < 4; i++) {
      final double a = i * (math.pi / 2);
      canvas.drawLine(
        Offset(math.cos(a) * retR * 0.65, math.sin(a) * retR * 0.65),
        Offset(math.cos(a) * retR * 1.25, math.sin(a) * retR * 1.25),
        reticle,
      );
    }
    canvas.restore();

    // Twin laser beams firing after lock-on (t >= 0.18)
    if (t >= 0.15) {
      final double beamT = ((t - 0.15) / 0.85).clamp(0.0, 1.0);
      for (final double ox in [-r * 0.25, r * 0.25]) {
        final Offset top = Offset(center.dx + ox, center.dy - r * 1.25);
        canvas.drawLine(
          top,
          center,
          Paint()
            ..color = const Color(0xFF0EA5E9).withValues(alpha: 0.65 * fade)
            ..strokeWidth = 8.0 * (1.0 - beamT * 0.4)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
        canvas.drawLine(
          top,
          center,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.96 * fade)
            ..strokeWidth = 2.5,
        );
      }
      // Jagged EMP arc flash
      final Paint emp = Paint()
        ..color = const Color(0xFF7DD3FC).withValues(alpha: 0.92 * fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8;
      for (int i = 0; i < 6; i++) {
        final double a = i * (math.pi / 3) + t * 7.0;
        final Path bolt = Path()
          ..moveTo(center.dx, center.dy)
          ..lineTo(
            center.dx + math.cos(a + 0.3) * r * 0.42,
            center.dy + math.sin(a + 0.3) * r * 0.42,
          )
          ..lineTo(
            center.dx + math.cos(a) * r * 0.82,
            center.dy + math.sin(a) * r * 0.82,
          );
        canvas.drawPath(bolt, emp);
      }
    }
  }

  /// 4. Alien UFO: Glowing abduction cone + rising rings + levitating orb.
  void _paintUfoAbductionBeam(
    Canvas canvas,
    Offset center,
    double r,
    double t,
    double fade,
  ) {
    final double topW = r * 0.32;
    final double botW = r * 0.92;
    final double topY = center.dy - r * 1.15;
    final double botY = center.dy + r * 0.36;

    final Path beam = Path()
      ..moveTo(center.dx - topW, topY)
      ..lineTo(center.dx + topW, topY)
      ..lineTo(center.dx + botW, botY)
      ..lineTo(center.dx - botW, botY)
      ..close();

    canvas.drawPath(
      beam,
      Paint()
        ..shader =
            LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0xFF22D3EE).withValues(alpha: 0.78 * fade),
                const Color(0xFF34D399).withValues(alpha: 0.25 * fade),
              ],
            ).createShader(
              Rect.fromLTRB(center.dx - botW, topY, center.dx + botW, botY),
            ),
    );

    // Rising tractor rings + tiny abducted silhouette orb floating up
    for (int i = 0; i < 3; i++) {
      final double cycle = (t * 1.8 + i * 0.33) % 1.0;
      final double y = botY - cycle * (botY - topY);
      final double w = botW - cycle * (botW - topW);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, y),
          width: w * 1.65,
          height: w * 0.40,
        ),
        Paint()
          ..color = const Color(
            0xFFA7F3D0,
          ).withValues(alpha: (1.0 - cycle) * fade)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
    }
    canvas.drawCircle(
      Offset(center.dx, botY - t * (botY - topY) * 0.85),
      r * 0.14 * (1.0 - t * 0.4),
      Paint()..color = const Color(0xFF6EE7B7).withValues(alpha: 0.9 * fade),
    );
  }

  /// 5. No-Head Ned: Spinning jack-o'-lantern bomb + swooping bat silhouettes!
  void _paintPumpkinTossAndBats(
    Canvas canvas,
    Offset center,
    double r,
    double t,
    double fade,
  ) {
    // 0.0..0.42: Spinning glowing pumpkin slams onto target; 0.42..1.0: fiery smash + bats!
    if (t < 0.45) {
      final double p = t / 0.45;
      final Offset pos = Offset(
        center.dx - r * 0.6 * (1.0 - p),
        center.dy - r * 0.85 * math.sin(p * math.pi * 0.5) * (1.0 - p * 0.6),
      );
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(p * math.pi * 3);
      canvas.drawCircle(
        Offset.zero,
        r * 0.24,
        Paint()..color = const Color(0xFFF97316),
      );
      canvas.drawCircle(
        Offset(-r * 0.07, -r * 0.04),
        r * 0.04,
        Paint()..color = const Color(0xFFFEF08A),
      );
      canvas.drawCircle(
        Offset(r * 0.07, -r * 0.04),
        r * 0.04,
        Paint()..color = const Color(0xFFFEF08A),
      );
      canvas.restore();
    } else {
      final double expT = (t - 0.45) / 0.55;
      canvas.drawCircle(
        center,
        r * (0.25 + 0.72 * expT),
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFEF08A).withValues(alpha: 0.92 * fade),
              const Color(0xFFEA580C).withValues(alpha: 0.75 * fade),
              Colors.transparent,
            ],
          ).createShader(Rect.fromCircle(center: center, radius: r)),
      );
      // 4 swooping black bats spiraling out
      for (int i = 0; i < 4; i++) {
        final double a = i * (math.pi / 2) + expT * 2.2;
        final double d = r * (0.22 + 0.72 * expT);
        final Offset batPos =
            center + Offset(math.cos(a) * d, math.sin(a) * d - r * 0.15 * expT);
        final Path bat = Path()
          ..moveTo(batPos.dx, batPos.dy)
          ..quadraticBezierTo(
            batPos.dx - 7,
            batPos.dy - 7,
            batPos.dx - 11,
            batPos.dy + 1,
          )
          ..quadraticBezierTo(
            batPos.dx - 4,
            batPos.dy + 3,
            batPos.dx,
            batPos.dy + 4,
          )
          ..quadraticBezierTo(
            batPos.dx + 4,
            batPos.dy + 3,
            batPos.dx + 11,
            batPos.dy + 1,
          )
          ..quadraticBezierTo(
            batPos.dx + 7,
            batPos.dy - 7,
            batPos.dx,
            batPos.dy,
          )
          ..close();
        canvas.drawPath(
          bat,
          Paint()
            ..color = const Color(0xFF0F172A).withValues(alpha: 0.95 * fade),
        );
      }
    }
  }

  /// 6. Scythe Guy: Dark spectral vortex + giant glowing scythe cleave + rising souls.
  void _paintReaperSoulVortex(
    Canvas canvas,
    Offset center,
    double r,
    double t,
    double fade,
  ) {
    // Swirling purple-black soul portal on ground
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-t * math.pi * 2.5);
    canvas.drawCircle(
      Offset.zero,
      r * 0.65 * math.sin(math.min(t * 1.3, 1.0) * math.pi),
      Paint()
        ..shader = SweepGradient(
          colors: [
            const Color(0xFF7C3AED).withValues(alpha: 0.55 * fade),
            const Color(0xFF0F172A).withValues(alpha: 0.75 * fade),
            const Color(0xFF22D3EE).withValues(alpha: 0.65 * fade),
            const Color(0xFF7C3AED).withValues(alpha: 0.55 * fade),
          ],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: r * 0.65)),
    );
    canvas.restore();

    // Giant cyan crescent scythe cleave
    final double sweep = (t / 0.55).clamp(0.0, 1.0);
    final Rect arcRect = Rect.fromCircle(center: center, radius: r * 0.84);
    canvas.drawArc(
      arcRect,
      -2.4,
      3.9 * sweep,
      false,
      Paint()
        ..color = const Color(0xFF22D3EE).withValues(alpha: 0.85 * fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9.0 * (1.0 - t * 0.45)
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawArc(
      arcRect,
      -2.4,
      3.9 * sweep,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.96 * fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    // Rising ghostly soul wisps
    for (int i = 0; i < 4; i++) {
      final double xOff = (i - 1.5) * r * 0.28 + math.sin(t * 9 + i) * 5;
      final double yOff = r * 0.25 - r * 1.15 * t;
      canvas.drawCircle(
        center + Offset(xOff, yOff),
        3.5,
        Paint()
          ..color = const Color(0xFF67E8F9).withValues(alpha: 0.9 * fade)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      );
    }
  }

  /// 7. Timber Cat: Heavy rotating wooden log slam + comic crack & flying stars!
  void _paintTimberLogSmash(
    Canvas canvas,
    Offset center,
    double r,
    double t,
    double fade,
  ) {
    // 0.0..0.38: Big wooden log swings down; 0.38..1.0: comic ground crack + flying stars!
    if (t < 0.42) {
      final double p = t / 0.42;
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(-1.2 + 1.5 * p);
      final RRect log = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(0, -r * 0.15 * (1 - p)),
          width: r * 1.25,
          height: r * 0.32,
        ),
        Radius.circular(r * 0.12),
      );
      canvas.drawRRect(log, Paint()..color = const Color(0xFF78350F));
      canvas.drawRRect(
        log,
        Paint()
          ..color = const Color(0xFFFDE047)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
      canvas.restore();
    }

    if (t >= 0.32) {
      final double imp = (t - 0.32) / 0.68;
      // Ground fracture cracks
      final Paint crack = Paint()
        ..color = const Color(0xFF451A03).withValues(alpha: 0.9 * fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;
      for (int i = 0; i < 6; i++) {
        final double a = i * (math.pi / 3) + 0.2;
        final Path p = Path()
          ..moveTo(center.dx, center.dy)
          ..lineTo(
            center.dx + math.cos(a + 0.15) * r * 0.45 * imp,
            center.dy + math.sin(a + 0.15) * r * 0.45 * imp,
          )
          ..lineTo(
            center.dx + math.cos(a - 0.1) * r * 0.85 * imp,
            center.dy + math.sin(a - 0.1) * r * 0.85 * imp,
          );
        canvas.drawPath(p, crack);
      }

      // Flying cartoon impact stars
      for (int i = 0; i < 5; i++) {
        final double a = i * (2 * math.pi / 5) - 0.3;
        final double d = r * (0.25 + 0.72 * imp);
        _drawMiniStar(
          canvas,
          center + Offset(math.cos(a) * d, math.sin(a) * d - r * 0.15 * imp),
          r * 0.14,
          const Color(0xFFFACC15).withValues(alpha: fade),
        );
      }
    }
  }

  /// 8. Reef Star: Swirling ocean whirlpool + splashing wave foam!
  void _paintStarfishWhirlpool(
    Canvas canvas,
    Offset center,
    double r,
    double t,
    double fade,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(t * math.pi * 3.0);
    for (int arm = 0; arm < 3; arm++) {
      canvas.rotate(2 * math.pi / 3);
      final Path swirl = Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(
          r * 0.42,
          -r * 0.35,
          r * 0.85 * (0.4 + 0.6 * t),
          r * 0.18,
        );
      canvas.drawPath(
        swirl,
        Paint()
          ..color = const Color(0xFF06B6D4).withValues(alpha: 0.82 * fade)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6.0 * (1.0 - t * 0.3)
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawPath(
        swirl,
        Paint()
          ..color = const Color(0xFFCFFAFE).withValues(alpha: 0.90 * fade)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.restore();

    // Floating soap/sea bubbles
    for (int i = 0; i < 8; i++) {
      final double a = i * (math.pi / 4) + t * 2.0;
      final double d = r * (0.28 + 0.68 * t);
      final Offset bPos =
          center + Offset(math.cos(a) * d, math.sin(a) * d - r * 0.25 * t);
      canvas.drawCircle(
        bPos,
        4.2 * (1.0 - t * 0.3),
        Paint()
          ..color = const Color(0xFFECFEFF).withValues(alpha: 0.85 * fade)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }
  }

  /// 9. Classic Pawn: golden star stamp + fanfare confetti!
  void _paintRoyalStarSlam(
    Canvas canvas,
    Offset center,
    double r,
    double t,
    double fade,
  ) {
    final double ringR = r * (0.22 + 0.85 * t);
    canvas.drawCircle(
      center,
      ringR,
      Paint()
        ..color = teamColor.withValues(alpha: 0.8 * fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.6,
    );
    // Golden star emblem pulsing at center (matches the pawn's badge)
    final double starScale = math.sin(math.min(t * 1.4, 1.0) * math.pi);
    final double starR = r * 0.52 * (0.5 + 0.5 * starScale);
    _drawMiniStar(
      canvas,
      center + Offset(0, starR * 0.1),
      starR,
      Colors.black.withValues(alpha: 0.32 * fade),
    );
    _drawMiniStar(
      canvas,
      center,
      starR,
      const Color(0xFFFACC15).withValues(alpha: 0.95 * fade),
    );
    _drawMiniStar(
      canvas,
      center - Offset(0, starR * 0.12),
      starR * 0.55,
      const Color(0xFFFFF3B0).withValues(alpha: 0.9 * fade),
    );
  }

  void _drawMiniStar(Canvas canvas, Offset center, double r, Color color) {
    final Path star = Path();
    for (int i = 0; i < 10; i++) {
      final double rad = i.isEven ? r : r * 0.45;
      final double a = (i * math.pi / 5) - math.pi / 2;
      final Offset p = center + Offset(math.cos(a) * rad, math.sin(a) * rad);
      if (i == 0) {
        star.moveTo(p.dx, p.dy);
      } else {
        star.lineTo(p.dx, p.dy);
      }
    }
    star.close();
    canvas.drawPath(star, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _CaptureCombatPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.archetype != archetype ||
        oldDelegate.teamColor != teamColor;
  }
}
