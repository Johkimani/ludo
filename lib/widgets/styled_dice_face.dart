import 'dart:math' as math;

import 'package:ludo_game/models/cosmetics.dart';
import 'package:material_ui/material_ui.dart';

class StyledDiceFace extends StatelessWidget {
  final int value;
  final DiceStyle style;
  final double size;
  final bool isSelected;
  final bool isSpent;

  const StyledDiceFace({
    super.key,
    required this.value,
    required this.style,
    this.size = 30,
    this.isSelected = false,
    this.isSpent = false,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: isSpent ? 0.35 : 1.0,
      child: CustomPaint(
        size: Size(size, size),
        painter: _StyledDicePainter(
          value: value.clamp(1, 6),
          style: style,
          isSelected: isSelected,
        ),
      ),
    );
  }
}

class _StyledDicePainter extends CustomPainter {
  final int value;
  final DiceStyle style;
  final bool isSelected;

  const _StyledDicePainter({
    required this.value,
    required this.style,
    required this.isSelected,
  });

  static const Map<int, List<(double, double)>> _layouts = {
    1: [(0.5, 0.5)],
    2: [(0.27, 0.27), (0.73, 0.73)],
    3: [(0.26, 0.26), (0.5, 0.5), (0.74, 0.74)],
    4: [(0.27, 0.27), (0.73, 0.27), (0.27, 0.73), (0.73, 0.73)],
    5: [
      (0.26, 0.26),
      (0.74, 0.26),
      (0.5, 0.5),
      (0.26, 0.74),
      (0.74, 0.74),
    ],
    6: [
      (0.28, 0.23),
      (0.72, 0.23),
      (0.28, 0.50),
      (0.72, 0.50),
      (0.28, 0.77),
      (0.72, 0.77),
    ],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Rect rect = Offset.zero & size;
    final RRect rrect = RRect.fromRectAndRadius(rect, Radius.circular(w * 0.22));

    switch (style) {
      case DiceStyle.classic:
        _paintClassicBase(canvas, rect, rrect, w);
      case DiceStyle.bluefire:
        _paintBluefireBase(canvas, rect, rrect, w, h);
      case DiceStyle.sweetheart:
        _paintSweetheartBase(canvas, rect, rrect, w);
      case DiceStyle.moonlace:
        _paintMoonlaceBase(canvas, rect, rrect, w, h);
      case DiceStyle.paw:
        _paintPawBase(canvas, rect, rrect, w, h);
    }

    // Selection border highlight
    if (isSelected) {
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = const Color(0xFFFACC15)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (w * 0.09).clamp(2.0, 3.5),
      );
    }

    final List<(double, double)> pips = _layouts[value] ?? _layouts[6]!;
    final double pipRadius = w * (value == 1 ? 0.13 : 0.095);

    for (final (px, py) in pips) {
      final Offset center = Offset(px * w, py * h);
      switch (style) {
        case DiceStyle.classic:
          canvas.drawCircle(
            center,
            pipRadius,
            Paint()..color = const Color(0xFF0F172A),
          );
        case DiceStyle.bluefire:
          _paintSapphireOrb(canvas, center, pipRadius);
        case DiceStyle.sweetheart:
          _paintGoldHeart(canvas, center, pipRadius * 1.25);
        case DiceStyle.moonlace:
          _paintTealJewel(canvas, center, pipRadius * 1.10);
        case DiceStyle.paw:
          _paintGoldPaw(canvas, center, pipRadius * 1.32);
      }
    }
  }

  void _paintClassicBase(Canvas canvas, Rect rect, RRect rrect, double w) {
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFBEB), Color(0xFFFEF3C7)],
        ).createShader(rect),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = const Color(0xFFF59E0B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (w * 0.055).clamp(1.2, 2.2),
    );
  }

  void _paintBluefireBase(
    Canvas canvas,
    Rect rect,
    RRect rrect,
    double w,
    double h,
  ) {
    canvas.save();
    canvas.clipRRect(rrect);

    canvas.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, 0.1),
          radius: 0.9,
          colors: [
            Color(0xFF38BDF8),
            Color(0xFF0284C7),
            Color(0xFF0C4A6E),
          ],
        ).createShader(rect),
    );

    // Swirling inner ice-flame wisps
    final Path flame = Path()
      ..moveTo(w * 0.18, h * 0.95)
      ..quadraticBezierTo(w * 0.40, h * 0.55, w * 0.28, h * 0.22)
      ..quadraticBezierTo(w * 0.55, h * 0.45, w * 0.58, h * 0.15)
      ..quadraticBezierTo(w * 0.72, h * 0.52, w * 0.84, h * 0.92)
      ..close();
    canvas.drawPath(
      flame,
      Paint()
        ..color = const Color(0xFF7DD3FC).withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
    );

    // Frosted crystalline corner spikes
    final Paint frost = Paint()
      ..color = const Color(0xFFE0F2FE).withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.035).clamp(0.9, 1.8);
    for (final (cx, cy, dx, dy) in [
      (0.06, 0.06, 1.0, 1.0),
      (0.94, 0.06, -1.0, 1.0),
      (0.06, 0.94, 1.0, -1.0),
      (0.94, 0.94, -1.0, -1.0),
    ]) {
      canvas.drawLine(
        Offset(w * cx, h * cy),
        Offset(w * (cx + 0.16 * dx), h * (cy + 0.16 * dy)),
        frost,
      );
      canvas.drawLine(
        Offset(w * cx, h * cy),
        Offset(w * (cx + 0.18 * dx), h * (cy + 0.05 * dy)),
        frost,
      );
      canvas.drawLine(
        Offset(w * cx, h * cy),
        Offset(w * (cx + 0.05 * dx), h * (cy + 0.18 * dy)),
        frost,
      );
    }

    canvas.restore();
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = const Color(0xFFBAE6FD)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (w * 0.055).clamp(1.2, 2.2),
    );
  }

  void _paintSweetheartBase(Canvas canvas, Rect rect, RRect rrect, double w) {
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFF472B6),
            Color(0xFFEC4899),
            Color(0xFFDB2777),
          ],
        ).createShader(rect),
    );
    // Soft glossy top sheen
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.08, w * 0.06, w * 0.84, w * 0.35),
        Radius.circular(w * 0.14),
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.20),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = const Color(0xFFFBCFE8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (w * 0.045).clamp(1.0, 2.0),
    );
  }

  void _paintMoonlaceBase(
    Canvas canvas,
    Rect rect,
    RRect rrect,
    double w,
    double h,
  ) {
    canvas.save();
    canvas.clipRRect(rrect);

    canvas.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF475569), Color(0xFF1E293B)],
        ).createShader(rect),
    );

    // Silver filigree scrollwork cross + corner arcs
    final Paint silver = Paint()
      ..color = const Color(0xFFCBD5E1).withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.036).clamp(0.9, 1.8);

    canvas.drawLine(Offset(w * 0.5, 0), Offset(w * 0.5, h), silver);
    canvas.drawLine(Offset(0, h * 0.5), Offset(w, h * 0.5), silver);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, h * 0.5), width: w * 0.56, height: h * 0.56),
      silver,
    );
    for (final (cx, cy) in [
      (0.0, 0.0),
      (w, 0.0),
      (0.0, h),
      (w, h),
    ]) {
      canvas.drawCircle(Offset(cx, cy), w * 0.28, silver);
    }

    canvas.restore();
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = const Color(0xFFE2E8F0)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (w * 0.06).clamp(1.2, 2.2),
    );
  }

  void _paintPawBase(
    Canvas canvas,
    Rect rect,
    RRect rrect,
    double w,
    double h,
  ) {
    // Dark obsidian core
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1E293B), Color(0xFF090D16)],
        ).createShader(rect),
    );

    // 4-color Ludo neon border (Red TL, Green TR, Yellow BR, Blue BL)
    final double strokeW = (w * 0.085).clamp(2.0, 3.8);
    final RRect innerBorder = RRect.fromRectAndRadius(
      rect.deflate(strokeW * 0.45),
      Radius.circular(w * 0.18),
    );
    final Paint rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW;

    final List<(Alignment, Color)> quadrants = [
      (Alignment.topLeft, const Color(0xFFEF4444)),
      (Alignment.topRight, const Color(0xFF22C55E)),
      (Alignment.bottomRight, const Color(0xFFFACC15)),
      (Alignment.bottomLeft, const Color(0xFF3B82F6)),
    ];

    for (int i = 0; i < quadrants.length; i++) {
      final double startAngle = -math.pi + (i * math.pi / 2);
      canvas.save();
      final Path quadClip = Path()
        ..moveTo(w * 0.5, h * 0.5)
        ..arcTo(
          Rect.fromCircle(center: Offset(w * 0.5, h * 0.5), radius: w),
          startAngle,
          math.pi / 2,
          false,
        )
        ..close();
      canvas.clipPath(quadClip);
      canvas.drawRRect(innerBorder, rimPaint..color = quadrants[i].$2);
      canvas.restore();
    }
  }

  void _paintSapphireOrb(Canvas canvas, Offset center, double radius) {
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.35),
          colors: const [
            Color(0xFF93C5FD),
            Color(0xFF1D4ED8),
            Color(0xFF1E3A8A),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = const Color(0xFFBAE6FD)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
  }

  void _paintGoldHeart(Canvas canvas, Offset center, double r) {
    final Path heart = Path()
      ..moveTo(center.dx, center.dy + r * 0.72)
      ..cubicTo(
        center.dx - r * 1.15,
        center.dy + r * 0.05,
        center.dx - r * 0.95,
        center.dy - r * 0.92,
        center.dx,
        center.dy - r * 0.30,
      )
      ..cubicTo(
        center.dx + r * 0.95,
        center.dy - r * 0.92,
        center.dx + r * 1.15,
        center.dy + r * 0.05,
        center.dx,
        center.dy + r * 0.72,
      )
      ..close();

    canvas.drawPath(
      heart,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFEF08A), Color(0xFFF59E0B)],
        ).createShader(Rect.fromCircle(center: center, radius: r)),
    );
  }

  void _paintTealJewel(Canvas canvas, Offset center, double radius) {
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.35),
          colors: [
            Color(0xFFA5F3FC),
            Color(0xFF06B6D4),
            Color(0xFF0E7490),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = const Color(0xFFE2E8F0)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );
  }

  void _paintGoldPaw(Canvas canvas, Offset center, double r) {
    final Paint pawPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFEF08A), Color(0xFFF59E0B)],
      ).createShader(Rect.fromCircle(center: center, radius: r));

    // Main palm pad
    canvas.drawOval(
      Rect.fromCenter(
        center: center + Offset(0, r * 0.22),
        width: r * 1.05,
        height: r * 0.80,
      ),
      pawPaint,
    );
    // 3 toe beans
    for (final (dx, dy) in [(-0.46, -0.25), (0.0, -0.45), (0.46, -0.25)]) {
      canvas.drawCircle(
        center + Offset(r * dx, r * dy),
        r * 0.24,
        pawPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StyledDicePainter oldDelegate) {
    return oldDelegate.value != value ||
        oldDelegate.style != style ||
        oldDelegate.isSelected != isSelected;
  }
}
