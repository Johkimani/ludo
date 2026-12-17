import 'dart:math' as math;
import 'package:ludo_game/logic/board_coordinates.dart';
import 'package:ludo_game/models/token.dart';
import 'package:ludo_game/widgets/board_cell.dart';
import 'package:ludo_game/widgets/board_overlays.dart';
import 'package:material_ui/material_ui.dart';

class LudoBoard extends StatelessWidget {
  final List<LudoToken> tokens;
  final Set<LudoToken> movableTokens;
  final bool isMoving;
  final CaptureBurstEvent? captureBurst;
  final void Function(LudoToken token)? onTokenTap;

  const LudoBoard({
    super.key,
    this.tokens = const [],
    this.movableTokens = const {},
    this.isMoving = false,
    this.captureBurst,
    this.onTokenTap,
  });

  static const int gridSize = 15;

  static const List<(double, double)> _stackOffsets = [
    (-0.13, -0.13),
    (0.13, -0.13),
    (-0.13, 0.13),
    (0.13, 0.13),
  ];

  @override
  Widget build(BuildContext context) {
    final Map<(int, int), List<LudoToken>> cellGroups = {};
    for (final token in tokens) {
      if (token.isInYard) continue;
      final (r, c) = BoardCoordinates.gridPositionForToken(token);
      cellGroups.putIfAbsent((r, c), () => []).add(token);
    }

    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 12,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final double cellSize = constraints.maxWidth / gridSize;

            return Stack(
              clipBehavior: Clip.none,
              children: [
                GridView.builder(
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: gridSize * gridSize,
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: gridSize,
                  ),
                  itemBuilder: (context, index) {
                    final int row = index ~/ gridSize;
                    final int col = index % gridSize;
                    return BoardCell(row: row, col: col);
                  },
                ),
                const BoardOverlays(),
                ...tokens.map((token) {
                  final Color baseColor =
                      BoardCoordinates.primaryColor(token.color);
                  final bool isMovable = movableTokens.contains(token);
                  final bool isDragonFlying =
                      isMoving &&
                      isMovable &&
                      token.archetype == TokenArchetype.dragon;

                  double left;
                  double top;
                  double size;

                  if (token.isInYard) {
                    final (x, y, diameter) = BoardCoordinates.yardPixelSlot(
                      token,
                      constraints.maxWidth,
                    );
                    left = x;
                    top = y;
                    size = diameter;
                  } else {
                    final (row, col) =
                        BoardCoordinates.gridPositionForToken(token);
                    final List<LudoToken> group =
                        cellGroups[(row, col)] ?? [token];
                    final int stackIndex = group.indexOf(token);
                    final bool isStacked = group.length > 1;

                    final double scale = isStacked ? 0.50 : 0.72;
                    size = cellSize * scale;

                    final double baseCenterX =
                        col * cellSize + cellSize * 0.5;
                    final double baseCenterY =
                        row * cellSize + cellSize * 0.5;

                    if (isStacked) {
                      final (ox, oy) = _stackOffsets[
                          stackIndex.clamp(0, _stackOffsets.length - 1)];
                      left = baseCenterX + ox * cellSize - size * 0.5;
                      top = baseCenterY + oy * cellSize - size * 0.5;
                    } else {
                      left = baseCenterX - size * 0.5;
                      top = baseCenterY - size * 0.5;
                    }
                  }

                  final double flightLift =
                      isDragonFlying ? -cellSize * 0.24 : 0.0;

                  return AnimatedPositioned(
                    key: ValueKey('token_${token.color.name}_${token.id}'),
                    duration: const Duration(milliseconds: 95),
                    curve: Curves.easeOutCubic,
                    left: left,
                    top: top + flightLift,
                    width: size,
                    height: size,
                    child: GestureDetector(
                      onTap: onTokenTap == null
                          ? null
                          : () => onTokenTap!(token),
                      child: Transform.scale(
                        scale: isDragonFlying ? 1.18 : 1.0,
                        child: _ArchetypeTokenBody(
                          archetype: token.archetype,
                          baseColor: baseColor,
                          size: size,
                          isMovable: isMovable,
                          isDragonFlying: isDragonFlying,
                        ),
                      ),
                    ),
                  );
                }),
                if (captureBurst != null)
                  _CaptureBurstWidget(
                    key: ValueKey('burst_${captureBurst!.id}'),
                    burst: captureBurst!,
                    cellSize: cellSize,
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ArchetypeTokenBody extends StatelessWidget {
  final TokenArchetype archetype;
  final Color baseColor;
  final double size;
  final bool isMovable;
  final bool isDragonFlying;

  const _ArchetypeTokenBody({
    required this.archetype,
    required this.baseColor,
    required this.size,
    required this.isMovable,
    required this.isDragonFlying,
  });

  @override
  Widget build(BuildContext context) {
    final Color strokeColor =
        isMovable ? const Color(0xFFFFF176) : Colors.white;
    final double strokeWidth = isMovable ? 2.6 : 1.8;

    return CustomPaint(
      size: Size(size, size),
      painter: _ArchetypeSilhouettePainter(
        archetype: archetype,
        baseColor: baseColor,
        strokeColor: strokeColor,
        strokeWidth: strokeWidth,
        isMovable: isMovable,
        isDragonFlying: isDragonFlying,
      ),
    );
  }
}

class _ArchetypeSilhouettePainter extends CustomPainter {
  final TokenArchetype archetype;
  final Color baseColor;
  final Color strokeColor;
  final double strokeWidth;
  final bool isMovable;
  final bool isDragonFlying;

  const _ArchetypeSilhouettePainter({
    required this.archetype,
    required this.baseColor,
    required this.strokeColor,
    required this.strokeWidth,
    required this.isMovable,
    required this.isDragonFlying,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    final Paint fillPaint = Paint()
      ..color = baseColor
      ..style = PaintingStyle.fill;

    final Paint accentPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.92)
      ..style = PaintingStyle.fill;

    final Paint borderPaint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeJoin = StrokeJoin.round;

    final Paint shadowPaint = Paint()
      ..color = (isDragonFlying
              ? Colors.deepOrangeAccent
              : isMovable
                  ? Colors.amberAccent
                  : Colors.black)
          .withValues(alpha: isDragonFlying ? 0.55 : 0.28)
      ..maskFilter = MaskFilter.blur(
        BlurStyle.normal,
        isDragonFlying ? 7.0 : 3.5,
      );

    switch (archetype) {
      case TokenArchetype.dragon:
        final Path dragonPath = Path()
          // Left wing spike
          ..moveTo(w * 0.12, h * 0.54)
          ..lineTo(w * 0.04, h * 0.22)
          ..lineTo(w * 0.30, h * 0.36)
          // Head & horns
          ..lineTo(w * 0.42, h * 0.12)
          ..lineTo(w * 0.52, h * 0.28)
          ..lineTo(w * 0.64, h * 0.12)
          ..lineTo(w * 0.72, h * 0.34)
          // Right wing spike
          ..lineTo(w * 0.96, h * 0.22)
          ..lineTo(w * 0.88, h * 0.56)
          // Tail & body base
          ..lineTo(w * 0.95, h * 0.86)
          ..lineTo(w * 0.50, h * 0.92)
          ..lineTo(w * 0.08, h * 0.84)
          ..close();

        canvas.drawPath(dragonPath.shift(const Offset(0, 2)), shadowPaint);
        canvas.drawPath(
          dragonPath,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [const Color(0xFFFF7043), baseColor],
            ).createShader(Rect.fromLTWH(0, 0, w, h)),
        );
        canvas.drawPath(dragonPath, borderPaint);

        // Glowing dragon eye
        canvas.drawCircle(
          Offset(w * 0.54, h * 0.42),
          w * 0.065,
          Paint()..color = const Color(0xFFFFF59D),
        );
        break;

      case TokenArchetype.runner:
        // Head
        final Offset headCenter = Offset(w * 0.56, h * 0.20);
        final double headR = w * 0.13;
        canvas.drawCircle(headCenter.translate(0, 2), headR, shadowPaint);
        canvas.drawCircle(headCenter, headR, fillPaint);
        canvas.drawCircle(headCenter, headR, borderPaint);

        // Torso & running stride limbs
        final Path bodyPath = Path()
          ..moveTo(w * 0.44, h * 0.36)
          ..lineTo(w * 0.64, h * 0.40)
          ..lineTo(w * 0.56, h * 0.64)
          // Front & back legs in stride
          ..lineTo(w * 0.84, h * 0.84)
          ..lineTo(w * 0.74, h * 0.92)
          ..lineTo(w * 0.48, h * 0.72)
          ..lineTo(w * 0.24, h * 0.92)
          ..lineTo(w * 0.16, h * 0.84)
          ..lineTo(w * 0.40, h * 0.62)
          // Pumping arms
          ..lineTo(w * 0.20, h * 0.48)
          ..lineTo(w * 0.26, h * 0.39)
          ..lineTo(w * 0.46, h * 0.44)
          ..lineTo(w * 0.78, h * 0.54)
          ..lineTo(w * 0.74, h * 0.63)
          ..close();

        canvas.drawPath(bodyPath.shift(const Offset(0, 2)), shadowPaint);
        canvas.drawPath(bodyPath, fillPaint);
        canvas.drawPath(bodyPath, borderPaint);
        break;

      case TokenArchetype.robot:
        // Antenna
        canvas.drawLine(
          Offset(w * 0.5, h * 0.22),
          Offset(w * 0.5, h * 0.08),
          Paint()
            ..color = strokeColor
            ..strokeWidth = strokeWidth
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawCircle(Offset(w * 0.5, h * 0.07), w * 0.06, accentPaint);

        // Boxy robot chassis
        final RRect botBox = RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.14, h * 0.22, w * 0.72, h * 0.68),
          Radius.circular(w * 0.18),
        );
        canvas.drawRRect(botBox.shift(const Offset(0, 2)), shadowPaint);
        canvas.drawRRect(botBox, fillPaint);
        canvas.drawRRect(botBox, borderPaint);

        // Visor bar + eyes
        final RRect visor = RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.24, h * 0.38, w * 0.52, h * 0.22),
          Radius.circular(w * 0.06),
        );
        canvas.drawRRect(visor, Paint()..color = const Color(0xFF0F172A));
        canvas.drawCircle(
          Offset(w * 0.38, h * 0.49),
          w * 0.055,
          Paint()..color = const Color(0xFF38BDF8),
        );
        canvas.drawCircle(
          Offset(w * 0.62, h * 0.49),
          w * 0.055,
          Paint()..color = const Color(0xFF38BDF8),
        );
        break;

      case TokenArchetype.ufo:
        // Glass dome
        final Path dome = Path()
          ..addArc(
            Rect.fromLTWH(w * 0.26, h * 0.20, w * 0.48, h * 0.44),
            math.pi,
            math.pi,
          );
        canvas.drawPath(
          dome,
          Paint()..color = const Color(0xFFBAE6FD).withValues(alpha: 0.85),
        );
        canvas.drawPath(dome, borderPaint);

        // Flying saucer disc
        final RRect saucer = RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.08, h * 0.46, w * 0.84, h * 0.26),
          Radius.circular(w * 0.2),
        );
        canvas.drawRRect(saucer.shift(const Offset(0, 2)), shadowPaint);
        canvas.drawRRect(saucer, fillPaint);
        canvas.drawRRect(saucer, borderPaint);

        // Saucer lights
        for (final double lx in [0.25, 0.50, 0.75]) {
          canvas.drawCircle(
            Offset(w * lx, h * 0.59),
            w * 0.045,
            accentPaint,
          );
        }
        break;

      case TokenArchetype.classic:
        // Classic Ludo pawn silhouette
        final Offset head = Offset(w * 0.5, h * 0.26);
        canvas.drawCircle(head.translate(0, 2), w * 0.18, shadowPaint);

        final Path pawnBase = Path()
          ..moveTo(w * 0.22, h * 0.86)
          ..quadraticBezierTo(w * 0.32, h * 0.52, w * 0.42, h * 0.42)
          ..lineTo(w * 0.58, h * 0.42)
          ..quadraticBezierTo(w * 0.68, h * 0.52, w * 0.78, h * 0.86)
          ..close();

        canvas.drawPath(pawnBase.shift(const Offset(0, 2)), shadowPaint);
        canvas.drawPath(pawnBase, fillPaint);
        canvas.drawPath(pawnBase, borderPaint);

        canvas.drawCircle(head, w * 0.18, fillPaint);
        canvas.drawCircle(head, w * 0.18, borderPaint);

        if (isMovable) {
          canvas.drawCircle(
            Offset(w * 0.5, h * 0.66),
            w * 0.08,
            accentPaint,
          );
        }
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _ArchetypeSilhouettePainter oldDelegate) {
    return oldDelegate.archetype != archetype ||
        oldDelegate.baseColor != baseColor ||
        oldDelegate.strokeColor != strokeColor ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.isMovable != isMovable ||
        oldDelegate.isDragonFlying != isDragonFlying;
  }
}
class _CaptureBurstWidget extends StatefulWidget {
  final CaptureBurstEvent burst;
  final double cellSize;

  const _CaptureBurstWidget({
    super.key,
    required this.burst,
    required this.cellSize,
  });

  @override
  State<_CaptureBurstWidget> createState() => _CaptureBurstWidgetState();
}

class _CaptureBurstWidgetState extends State<_CaptureBurstWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double burstSize = widget.cellSize * 1.45;
    final double left = widget.burst.col * widget.cellSize +
        widget.cellSize * 0.5 -
        burstSize * 0.5;
    final double top = widget.burst.row * widget.cellSize +
        widget.cellSize * 0.5 -
        burstSize * 0.5;

    final bool isDragon = widget.burst.archetype == TokenArchetype.dragon;
    final bool isRunner = widget.burst.archetype == TokenArchetype.runner;

    final Color primaryBurst = isDragon
        ? const Color(0xFFFF5722)
        : isRunner
            ? const Color(0xFFFFC107)
            : const Color(0xFF00E5FF);

    final IconData burstIcon = isDragon
        ? Icons.local_fire_department_rounded
        : isRunner
            ? Icons.sports_mma_rounded
            : Icons.bolt_rounded;

    return Positioned(
      left: left,
      top: top,
      width: burstSize,
      height: burstSize,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final double t = _controller.value;
            final double opacity = (1.0 - t).clamp(0.0, 1.0);
            final double scale = 0.65 + (0.85 * math.sin(t * math.pi * 0.85));

            return Opacity(
              opacity: opacity,
              child: Transform.scale(
                scale: scale,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: primaryBurst.withValues(alpha: 0.28),
                    border: Border.all(
                      color: primaryBurst,
                      width: 2.5,
                    ),
                  ),
                  child: Icon(
                    burstIcon,
                    color: primaryBurst,
                    size: burstSize * 0.55,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}