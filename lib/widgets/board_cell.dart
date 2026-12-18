import 'package:ludo_game/models/board_theme.dart';
import 'package:ludo_game/logic/board_coordinates.dart';
import 'package:ludo_game/models/token.dart';
import 'package:material_ui/material_ui.dart';

class BoardCell extends StatelessWidget {
  final int row;
  final int col;
  final BoardTheme boardTheme;

  const BoardCell({
    super.key,
    required this.row,
    required this.col,
    this.boardTheme = BoardTheme.classic,
  });

  static const Set<(int, int)> _safeStars = {(2, 6), (6, 12), (12, 8), (8, 2)};

  Color _resolveCellColor() {
    Color lane(LudoColor color, Color classicLane) => boardTheme.laneColor(
      boardTheme == BoardTheme.classic
          ? classicLane
          : BoardCoordinates.primaryColor(color),
    );
    Color yard(LudoColor color) =>
        boardTheme.yardColor(BoardCoordinates.primaryColor(color));

    // 6x6 corner home yards
    if (row < 6 && col < 6) return yard(LudoColor.red);
    if (row < 6 && col > 8) return yard(LudoColor.green);
    if (row > 8 && col < 6) return yard(LudoColor.blue);
    if (row > 8 && col > 8) return yard(LudoColor.yellow);

    // Center 3x3 finish block
    if (row >= 6 && row <= 8 && col >= 6 && col <= 8) {
      return boardTheme.centerColor;
    }

    // Colored home stretch lanes & start tiles
    if (row == 7 && col >= 1 && col <= 5) {
      return lane(LudoColor.red, const Color(0xFFEF9A9A));
    }
    if (row == 6 && col == 1) return yard(LudoColor.red);

    if (col == 7 && row >= 1 && row <= 5) {
      return lane(LudoColor.green, const Color(0xFFA5D6A7));
    }
    if (row == 1 && col == 8) return yard(LudoColor.green);

    if (col == 7 && row >= 9 && row <= 13) {
      return lane(LudoColor.blue, const Color(0xFF90CAF9));
    }
    if (row == 13 && col == 6) return yard(LudoColor.blue);

    if (row == 7 && col >= 9 && col <= 13) {
      return lane(LudoColor.yellow, const Color(0xFFFFF59D));
    }
    if (row == 8 && col == 13) return yard(LudoColor.yellow);

    return boardTheme.trackColor;
  }

  @override
  Widget build(BuildContext context) {
    final bool isCornerYard =
        (row < 6 && col < 6) ||
        (row < 6 && col > 8) ||
        (row > 8 && col < 6) ||
        (row > 8 && col > 8);

    if (isCornerYard) {
      return Container(color: _resolveCellColor());
    }

    final bool hasStar = _safeStars.contains((row, col));
    final Color color = _resolveCellColor();
    final bool isClassic = boardTheme == BoardTheme.classic;

    return Container(
      decoration: BoxDecoration(
        color: color,
        gradient: isClassic
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [color, Color.lerp(color, Colors.white, 0.10)!],
              ),
        border: Border.all(color: boardTheme.gridColor, width: 0.65),
      ),
      child: hasStar
          ? Center(
              child: Icon(
                boardTheme.safeMarkIcon,
                size: 15,
                color: boardTheme.safeMarkColor,
              ),
            )
          : null,
    );
  }
}
