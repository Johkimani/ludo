import 'package:material_ui/material_ui.dart';

class BoardCell extends StatelessWidget {
  final int row;
  final int col;

  const BoardCell({
    super.key,
    required this.row,
    required this.col,
  });

  static const Set<(int, int)> _safeStars = {
    (2, 6),
    (6, 12),
    (12, 8),
    (8, 2),
  };

  Color _resolveCellColor() {
    // 6x6 corner home yards
    if (row < 6 && col < 6) return const Color(0xFFE53935); // Red
    if (row < 6 && col > 8) return const Color(0xFF43A047); // Green
    if (row > 8 && col < 6) return const Color(0xFF1E88E5); // Blue
    if (row > 8 && col > 8) return const Color(0xFFFDD835); // Yellow

    // Center 3x3 finish block
    if (row >= 6 && row <= 8 && col >= 6 && col <= 8) {
      return const Color(0xFF263238);
    }

    // Colored home stretch lanes & start tiles
    if (row == 7 && col >= 1 && col <= 5) return const Color(0xFFEF9A9A);
    if (row == 6 && col == 1) return const Color(0xFFE53935);

    if (col == 7 && row >= 1 && row <= 5) return const Color(0xFFA5D6A7);
    if (row == 1 && col == 8) return const Color(0xFF43A047);

    if (col == 7 && row >= 9 && row <= 13) return const Color(0xFF90CAF9);
    if (row == 13 && col == 6) return const Color(0xFF1E88E5);

    if (row == 7 && col >= 9 && col <= 13) return const Color(0xFFFFF59D);
    if (row == 8 && col == 13) return const Color(0xFFFDD835);

    return const Color(0xFFFAFAFA);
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

    return Container(
      decoration: BoxDecoration(
        color: _resolveCellColor(),
        border: Border.all(color: Colors.black26, width: 0.65),
      ),
      child: hasStar
          ? const Center(
              child: Icon(
                Icons.star_rounded,
                size: 15,
                color: Colors.black45,
              ),
            )
          : null,
    );
  }
}