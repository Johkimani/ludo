import 'package:ludo_game/logic/board_coordinates.dart';
import 'package:ludo_game/models/board_theme.dart';
import 'package:ludo_game/models/token.dart';
import 'package:material_ui/material_ui.dart';

class BoardOverlays extends StatelessWidget {
  final BoardTheme boardTheme;

  const BoardOverlays({super.key, this.boardTheme = BoardTheme.classic});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double size = constraints.maxWidth;
          final double cell = size / 15.0;
          final double yardSize = cell * 6.0;
          final double centerStart = cell * 6.0;
          final double centerSize = cell * 3.0;

          Widget buildCornerYard({
            required LudoColor color,
            required double left,
            required double top,
          }) {
            final Color teamColor = BoardCoordinates.primaryColor(color);
            final Color primary = boardTheme.yardColor(teamColor);
            final double cardInset = cell * 0.85;
            final double cardSize = yardSize - cardInset * 2;
            final double slotDiameter = cell * 1.15;
            final double offsetA = cardSize * 0.28 - slotDiameter * 0.5;
            final double offsetB = cardSize * 0.72 - slotDiameter * 0.5;

            return Positioned(
              left: left,
              top: top,
              width: yardSize,
              height: yardSize,
              child: Stack(
                children: [
                  // Theme-tinted yard with a soft atmospheric motif.
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: boardTheme.yardGradient(teamColor),
                        ),
                      ),
                      child: Center(
                        child: Icon(
                          boardTheme.yardMotifIcon,
                          size: yardSize * 0.60,
                          color: Colors.white.withValues(alpha: 0.11),
                        ),
                      ),
                    ),
                  ),
                  // Rounded yard card, adapted to the selected board world.
                  Positioned(
                    left: cardInset,
                    top: cardInset,
                    width: cardSize,
                    height: cardSize,
                    child: Container(
                      decoration: BoxDecoration(
                        color: boardTheme.yardCardColor,
                        borderRadius: BorderRadius.circular(cell * 1.15),
                        border: Border.all(
                          color: boardTheme.gridColor,
                          width: 1.0,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black12,
                            blurRadius: 4,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Stack(
                        children: [
                          for (final (sx, sy) in [
                            (offsetA, offsetA),
                            (offsetB, offsetA),
                            (offsetA, offsetB),
                            (offsetB, offsetB),
                          ])
                            Positioned(
                              left: sx,
                              top: sy,
                              width: slotDiameter,
                              height: slotDiameter,
                              child: Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: primary.withValues(alpha: 0.14),
                                  border: Border.all(
                                    color: primary,
                                    width: 2.0,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          return Stack(
            children: [
              buildCornerYard(color: LudoColor.red, left: 0, top: 0),
              buildCornerYard(
                color: LudoColor.green,
                left: size - yardSize,
                top: 0,
              ),
              buildCornerYard(
                color: LudoColor.blue,
                left: 0,
                top: size - yardSize,
              ),
              buildCornerYard(
                color: LudoColor.yellow,
                left: size - yardSize,
                top: size - yardSize,
              ),
              Positioned(
                left: centerStart,
                top: centerStart,
                width: centerSize,
                height: centerSize,
                child: CustomPaint(
                  painter: _FinishTrianglesPainter(boardTheme),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FinishTrianglesPainter extends CustomPainter {
  final BoardTheme boardTheme;

  const _FinishTrianglesPainter(this.boardTheme);

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final Offset topLeft = Offset.zero;
    final Offset topRight = Offset(size.width, 0);
    final Offset bottomRight = Offset(size.width, size.height);
    final Offset bottomLeft = Offset(0, size.height);

    void drawTri(Offset a, Offset b, Color color) {
      final Path path = Path()
        ..moveTo(center.dx, center.dy)
        ..lineTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..close();
      canvas.drawPath(path, Paint()..color = color);
      canvas.drawPath(
        path,
        Paint()
          ..color = boardTheme.gridColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
    }

    drawTri(topLeft, bottomLeft, BoardCoordinates.primaryColor(LudoColor.red));
    drawTri(topLeft, topRight, BoardCoordinates.primaryColor(LudoColor.green));
    drawTri(
      topRight,
      bottomRight,
      BoardCoordinates.primaryColor(LudoColor.yellow),
    );
    drawTri(
      bottomLeft,
      bottomRight,
      BoardCoordinates.primaryColor(LudoColor.blue),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
