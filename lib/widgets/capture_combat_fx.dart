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
    duration: const Duration(milliseconds: 820),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double fxSize = widget.cellSize * 2.5;
    final double left = widget.burst.col * widget.cellSize +
        widget.cellSize * 0.5 -
        fxSize * 0.5;
    final double top = widget.burst.row * widget.cellSize +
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
    final double fade = t < 0.7 ? 1.0 : ((1.0 - t) / 0.3).clamp(0.0, 1.0);
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double r = size.width * 0.44;

    switch (archetype) {
      case TokenArchetype.dragon:
        _paintDragonInferno(canvas, center, r, t, fade);
      case TokenArchetype.runner:
        _paintBladeSlashes(canvas, center, r, t, fade);
      case TokenArchetype.robot:
        _paintRobotLaserStrike(canvas, center, r, t, fade);
      case TokenArchetype.ufo:
        _paintUfoAbductionBeam(canvas, center, r, t, fade);
      case TokenArchetype.headless:
        _paintPumpkinBlast(canvas, center, r, t, fade);
      case TokenArchetype.reaper:
        _paintScytheCleave(canvas, center, r, t, fade);
      case TokenArchetype.brawler:
        _paintTimberSmash(canvas, center, r, t, fade);
      case TokenArchetype.starfish:
        _paintTidalSplash(canvas, center, r, t, fade);
      case TokenArchetype.classic:
        _paintClassicImpact(canvas, center, r, t, fade);
    }
  }

  void _paintDragonInferno(
    Canvas canvas,
    Offset center,
    double r,
    double t,
    double fade,
  ) {
    final double ringR = r * (0.25 + 0.85 * t);
    canvas.drawCircle(
      center,
      ringR,
      Paint()
        ..color = const Color(0xFFFF5722).withValues(alpha: 0.42 * fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2 * (1.0 - t * 0.5),
    );

    final double burstScale = math.sin(math.min(t * 1.35, 1.0) * math.pi);
    const int tongues = 7;
    for (int i = 0; i < tongues; i++) {
      final double angle =
          (i * (2 * math.pi / tongues)) + math.sin(t * 16 + i) * 0.16;
      final double len = r * (0.55 + 0.42 * burstScale) * (i.isEven ? 1.0 : 0.8);
      final Offset tip = center +
          Offset(math.cos(angle) * len, math.sin(angle) * len - r * 0.18 * t);
      final Offset sideA = center +
          Offset(
            math.cos(angle - 0.34) * r * 0.22,
            math.sin(angle - 0.34) * r * 0.22,
          );
      final Offset sideB = center +
          Offset(
            math.cos(angle + 0.34) * r * 0.22,
            math.sin(angle + 0.34) * r * 0.22,
          );

      final Path flame = Path()
        ..moveTo(sideA.dx, sideA.dy)
        ..quadraticBezierTo(center.dx, center.dy, tip.dx, tip.dy)
        ..quadraticBezierTo(center.dx, center.dy, sideB.dx, sideB.dy)
        ..close();

      canvas.drawPath(
        flame,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFFF59D).withValues(alpha: 0.95 * fade),
              const Color(0xFFFF9800).withValues(alpha: 0.88 * fade),
              const Color(0xFFDD2C00).withValues(alpha: 0.72 * fade),
            ],
          ).createShader(Rect.fromCircle(center: center, radius: len)),
      );
    }

    canvas.drawCircle(
      center,
      r * 0.30 * (0.6 + 0.5 * burstScale),
      Paint()
        ..color = const Color(0xFFFFFDE7).withValues(alpha: 0.92 * fade)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );

    for (int i = 0; i < 10; i++) {
      final double angle = i * 0.63 + t * 2.2;
      final double dist = r * (0.25 + 0.95 * t);
      final Offset ember = center +
          Offset(
            math.cos(angle) * dist * 0.75,
            math.sin(angle) * dist * 0.55 - r * 0.45 * t,
          );
      canvas.drawCircle(
        ember,
        2.4 * (1.0 - t * 0.5),
        Paint()..color = const Color(0xFFFFCA28).withValues(alpha: 0.95 * fade),
      );
    }
  }

  void _paintBladeSlashes(
    Canvas canvas,
    Offset center,
    double r,
    double t,
    double fade,
  ) {
    final double slash1 = (t / 0.45).clamp(0.0, 1.0);
    final double slash2 = ((t - 0.18) / 0.45).clamp(0.0, 1.0);

    void drawCurvedSlash(double progress, double angle, Color bladeGlow) {
      if (progress <= 0) return;
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);

      final double sweepLen = r * 1.65 * math.sin(progress * math.pi * 0.5);
      final Path arc = Path()
        ..moveTo(-sweepLen * 0.55, r * 0.14)
        ..quadraticBezierTo(0, -r * 0.24, sweepLen * 0.55, r * 0.10)
        ..quadraticBezierTo(0, -r * 0.04, -sweepLen * 0.55, r * 0.14)
        ..close();

      canvas.drawPath(
        arc,
        Paint()
          ..color = bladeGlow.withValues(alpha: 0.65 * fade)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawPath(
        arc,
        Paint()
          ..shader = LinearGradient(
            colors: [
              Colors.white.withValues(alpha: 0.98 * fade),
              const Color(0xFFE2E8F0).withValues(alpha: 0.95 * fade),
              bladeGlow.withValues(alpha: 0.85 * fade),
            ],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: r)),
      );
      canvas.restore();
    }

    drawCurvedSlash(slash1, -0.72, const Color(0xFF38BDF8));
    drawCurvedSlash(slash2, 0.72, const Color(0xFFFBBF24));

    for (int i = 0; i < 8; i++) {
      final double angle = i * (math.pi / 4) + 0.35;
      final double dist = r * (0.2 + 0.9 * t);
      final Offset p1 =
          center + Offset(math.cos(angle) * dist, math.sin(angle) * dist);
      final Offset p2 = center +
          Offset(
            math.cos(angle) * (dist + 6 * (1 - t)),
            math.sin(angle) * (dist + 6 * (1 - t)),
          );
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = const Color(0xFFFEF08A).withValues(alpha: 0.95 * fade)
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _paintRobotLaserStrike(
    Canvas canvas,
    Offset center,
    double r,
    double t,
    double fade,
  ) {
    final double beamAlpha = t < 0.65 ? 1.0 : fade;
    for (final double offsetX in [-r * 0.28, r * 0.28]) {
      final Offset start = Offset(center.dx + offsetX, center.dy - r * 1.15);
      canvas.drawLine(
        start,
        center,
        Paint()
          ..color = const Color(0xFF0EA5E9).withValues(alpha: 0.55 * beamAlpha)
          ..strokeWidth = 7.5 * (1.0 - t * 0.4)
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawLine(
        start,
        center,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.95 * beamAlpha)
          ..strokeWidth = 2.5 * (1.0 - t * 0.3)
          ..strokeCap = StrokeCap.round,
      );
    }

    final double ringR = r * (0.20 + 0.90 * t);
    canvas.drawCircle(
      center,
      ringR,
      Paint()
        ..color = const Color(0xFF38BDF8).withValues(alpha: 0.85 * fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0,
    );
    canvas.drawCircle(
      center,
      r * 0.26 * (1.0 - t * 0.4),
      Paint()
        ..color = const Color(0xFFE0F2FE).withValues(alpha: 0.92 * fade)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    final Paint arcPaint = Paint()
      ..color = const Color(0xFF7DD3FC).withValues(alpha: 0.92 * fade)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < 6; i++) {
      final double a = i * (math.pi / 3) + t * 5.0;
      final Offset mid = center +
          Offset(math.cos(a + 0.25) * r * 0.45, math.sin(a + 0.25) * r * 0.45);
      final Offset end =
          center + Offset(math.cos(a) * r * 0.88, math.sin(a) * r * 0.88);
      final Path bolt = Path()
        ..moveTo(center.dx, center.dy)
        ..lineTo(mid.dx, mid.dy)
        ..lineTo(end.dx, end.dy);
      canvas.drawPath(bolt, arcPaint);
    }
  }

  void _paintUfoAbductionBeam(
    Canvas canvas,
    Offset center,
    double r,
    double t,
    double fade,
  ) {
    final double topW = r * 0.34;
    final double botW = r * 0.95;
    final double topY = center.dy - r * 1.10;
    final double botY = center.dy + r * 0.32;

    final Path beam = Path()
      ..moveTo(center.dx - topW, topY)
      ..lineTo(center.dx + topW, topY)
      ..lineTo(center.dx + botW, botY)
      ..lineTo(center.dx - botW, botY)
      ..close();

    canvas.drawPath(
      beam,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF22D3EE).withValues(alpha: 0.72 * fade),
            const Color(0xFF34D399).withValues(alpha: 0.24 * fade),
          ],
        ).createShader(Rect.fromLTRB(
          center.dx - botW,
          topY,
          center.dx + botW,
          botY,
        )),
    );

    for (int i = 0; i < 3; i++) {
      final double cycle = (t * 1.6 + i * 0.33) % 1.0;
      final double y = botY - cycle * (botY - topY);
      final double w = botW - cycle * (botW - topW);
      canvas.drawOval(
        Rect.fromCenter(
            center: Offset(center.dx, y), width: w * 1.7, height: w * 0.42),
        Paint()
          ..color = const Color(0xFFA7F3D0).withValues(alpha: (1.0 - cycle) * fade)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    }
  }

  void _paintPumpkinBlast(
    Canvas canvas,
    Offset center,
    double r,
    double t,
    double fade,
  ) {
    // Fiery Halloween pumpkin shockwave + spectral bats/sparks
    final double burstR = r * (0.3 + 0.8 * t);
    canvas.drawCircle(
      center,
      burstR,
      Paint()
        ..color = const Color(0xFFF97316).withValues(alpha: 0.65 * fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.0 * (1.0 - t * 0.4),
    );
    canvas.drawCircle(
      center,
      r * 0.42 * math.sin(math.min(t * 1.2, 1.0) * math.pi),
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFEF08A).withValues(alpha: 0.95 * fade),
            const Color(0xFFEA580C).withValues(alpha: 0.78 * fade),
            const Color(0xFF7C2D12).withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: r * 0.5)),
    );
    for (int i = 0; i < 8; i++) {
      final double a = i * (math.pi / 4) + t * 2.5;
      final double d = r * (0.25 + 0.75 * t);
      canvas.drawCircle(
        center + Offset(math.cos(a) * d, math.sin(a) * d),
        3.0 * (1.0 - t * 0.5),
        Paint()..color = const Color(0xFFFB923C).withValues(alpha: 0.95 * fade),
      );
    }
  }

  void _paintScytheCleave(
    Canvas canvas,
    Offset center,
    double r,
    double t,
    double fade,
  ) {
    // Wide ghostly cyan & shadow crescent scythe sweep
    final double sweep = (t / 0.6).clamp(0.0, 1.0);
    final Rect arcRect = Rect.fromCircle(center: center, radius: r * 0.78);
    canvas.drawArc(
      arcRect,
      -2.3,
      3.5 * sweep,
      false,
      Paint()
        ..color = const Color(0xFF22D3EE).withValues(alpha: 0.75 * fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8.0 * (1.0 - t * 0.4)
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawArc(
      arcRect,
      -2.3,
      3.5 * sweep,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.95 * fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
  }

  void _paintTimberSmash(
    Canvas canvas,
    Offset center,
    double r,
    double t,
    double fade,
  ) {
    // Heavy impact rings + wood/gold burst lines
    for (final double factor in [0.65, 1.0]) {
      canvas.drawCircle(
        center,
        r * factor * (0.2 + 0.85 * t),
        Paint()
          ..color = const Color(0xFFF59E0B).withValues(alpha: 0.75 * fade)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2,
      );
    }
    for (int i = 0; i < 10; i++) {
      final double a = i * (2 * math.pi / 10);
      final double d1 = r * (0.18 + 0.35 * t);
      final double d2 = r * (0.42 + 0.65 * t);
      canvas.drawLine(
        center + Offset(math.cos(a) * d1, math.sin(a) * d1),
        center + Offset(math.cos(a) * d2, math.sin(a) * d2),
        Paint()
          ..color = const Color(0xFFFDE047).withValues(alpha: 0.95 * fade)
          ..strokeWidth = 2.8
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _paintTidalSplash(
    Canvas canvas,
    Offset center,
    double r,
    double t,
    double fade,
  ) {
    // Aqua water burst + foam droplets
    canvas.drawCircle(
      center,
      r * (0.25 + 0.85 * t),
      Paint()
        ..color = const Color(0xFF06B6D4).withValues(alpha: 0.75 * fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.6,
    );
    for (int i = 0; i < 10; i++) {
      final double a = i * (2 * math.pi / 10) + t;
      final double d = r * (0.22 + 0.75 * t);
      canvas.drawCircle(
        center + Offset(math.cos(a) * d, math.sin(a) * d - r * 0.18 * t),
        3.2 * (1.0 - t * 0.4),
        Paint()..color = const Color(0xFFA5F3FC).withValues(alpha: 0.92 * fade),
      );
    }
  }

  void _paintClassicImpact(
    Canvas canvas,
    Offset center,
    double r,
    double t,
    double fade,
  ) {
    final double ringR = r * (0.25 + 0.85 * t);
    canvas.drawCircle(
      center,
      ringR,
      Paint()
        ..color = teamColor.withValues(alpha: 0.75 * fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2,
    );
    for (int i = 0; i < 8; i++) {
      final double a = i * (math.pi / 4);
      final Offset p1 =
          center + Offset(math.cos(a) * r * 0.2, math.sin(a) * r * 0.2);
      final Offset p2 = center +
          Offset(
            math.cos(a) * r * (0.35 + 0.55 * t),
            math.sin(a) * r * (0.35 + 0.55 * t),
          );
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = const Color(0xFFFACC15).withValues(alpha: 0.9 * fade)
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CaptureCombatPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.archetype != archetype ||
        oldDelegate.teamColor != teamColor;
  }
}
