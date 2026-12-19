import 'package:ludo_game/logic/board_coordinates.dart';
import 'package:ludo_game/models/board_theme.dart';
import 'package:ludo_game/models/token.dart';
import 'package:ludo_game/widgets/board_cell.dart';
import 'package:ludo_game/widgets/board_overlays.dart';
import 'package:ludo_game/widgets/capture_combat_fx.dart';
import 'package:ludo_game/widgets/token_figurine.dart';
import 'package:material_ui/material_ui.dart';

class LudoBoard extends StatelessWidget {
  final BoardTheme boardTheme;
  final List<LudoToken> tokens;
  final Set<LudoToken> movableTokens;
  final bool isMoving;
  final CaptureBurstEvent? captureBurst;
  final void Function(LudoToken token)? onTokenTap;

  const LudoBoard({
    super.key,
    this.boardTheme = BoardTheme.classic,
    this.tokens = const [],
    this.movableTokens = const {},
    this.isMoving = false,
    this.captureBurst,
    this.onTokenTap,
  });

  static const int gridSize = 15;

  static const List<(double, double)> _stackOffsets = [
    (-0.14, -0.14),
    (0.14, -0.14),
    (-0.14, 0.14),
    (0.14, 0.14),
  ];

  Widget _buildGridBackground() {
    return Stack(
      children: [
        GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          itemCount: gridSize * gridSize,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: gridSize,
          ),
          itemBuilder: (context, index) {
            final int row = index ~/ gridSize;
            final int col = index % gridSize;
            return BoardCell(row: row, col: col, boardTheme: boardTheme);
          },
        ),
        BoardOverlays(boardTheme: boardTheme),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final Map<(int, int), List<LudoToken>> cellGroups = {};
    for (final token in tokens) {
      if (token.isInYard) continue;
      final (r, c) = BoardCoordinates.gridPositionForToken(token);
      cellGroups.putIfAbsent((r, c), () => []).add(token);
    }

    final List<({int row, int col, LudoColor color})> barricades = [];
    for (final entry in cellGroups.entries) {
      final Map<LudoColor, List<LudoToken>> stacksByColor = {};
      for (final token in entry.value) {
        final int? trackIndex = BoardCoordinates.outerTrackIndexForToken(token);
        if (trackIndex == null ||
            BoardCoordinates.isSafeOuterTrackIndex(trackIndex)) {
          continue;
        }
        stacksByColor.putIfAbsent(token.color, () => []).add(token);
      }
      for (final stack in stacksByColor.entries) {
        if (stack.value.length >= 2) {
          barricades.add((
            row: entry.key.$1,
            col: entry.key.$2,
            color: stack.key,
          ));
        }
      }
    }

    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: boardTheme.frameColor,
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

            final List<
              ({
                LudoToken token,
                double left,
                double top,
                double size,
                double hitSize,
                bool isMovable,
                int? captureAttackId,
              })
            >
            laidOut = [];

            for (final token in tokens) {
              final bool isMovable = movableTokens.contains(token);
              final bool isFigurine = token.archetype != TokenArchetype.classic;

              double baseCenterX;
              double baseCenterY;
              double baseSize;
              int? captureAttackId;

              if (token.isInYard) {
                final (x, y, diameter) = BoardCoordinates.yardPixelSlot(
                  token,
                  constraints.maxWidth,
                );
                baseCenterX = x + diameter * 0.5;
                baseCenterY = y + diameter * 0.5;
                baseSize = diameter;
              } else {
                final (row, col) = BoardCoordinates.gridPositionForToken(token);
                if (captureBurst != null &&
                    captureBurst!.attackerColor == token.color &&
                    captureBurst!.row == row &&
                    captureBurst!.col == col) {
                  captureAttackId = captureBurst!.id;
                }

                final List<LudoToken> group = cellGroups[(row, col)] ?? [token];
                final int stackIndex = group.indexOf(token);
                final bool isStacked = group.length > 1;

                final double scale = isStacked ? 0.56 : 0.78;
                baseSize = cellSize * scale;

                final double cellCenterX = col * cellSize + cellSize * 0.5;
                final double cellCenterY = row * cellSize + cellSize * 0.5;

                if (isStacked) {
                  final (ox, oy) =
                      _stackOffsets[stackIndex.clamp(
                        0,
                        _stackOffsets.length - 1,
                      )];
                  baseCenterX = cellCenterX + ox * cellSize;
                  baseCenterY = cellCenterY + oy * cellSize;
                } else {
                  baseCenterX = cellCenterX;
                  baseCenterY = cellCenterY;
                }
              }

              final double size = isFigurine ? baseSize * 1.48 : baseSize;
              final double hitSize = isMovable
                  ? (size > cellSize * 1.35 ? size : cellSize * 1.35).clamp(
                      38.0,
                      76.0,
                    )
                  : size;
              final double left = baseCenterX - size * 0.5;
              final double top = isFigurine
                  ? baseCenterY + baseSize * 0.34 - size
                  : baseCenterY - size * 0.5;

              laidOut.add((
                token: token,
                left: left,
                top: top,
                size: size,
                hitSize: hitSize,
                isMovable: isMovable,
                captureAttackId: captureAttackId,
              ));
            }

            laidOut.sort((a, b) {
              if (a.isMovable != b.isMovable) {
                return a.isMovable ? 1 : -1;
              }
              if ((a.captureAttackId != null) != (b.captureAttackId != null)) {
                return a.captureAttackId != null ? 1 : -1;
              }
              final double ay = a.top + a.size;
              final double by = b.top + b.size;
              return ay.compareTo(by);
            });

            return Stack(
              clipBehavior: Clip.none,
              children: [
                if (boardTheme.artAssetPath == null)
                  _buildGridBackground()
                else
                  Positioned.fill(
                    child: Image.asset(
                      boardTheme.artAssetPath!,
                      fit: BoxFit.fill,
                      filterQuality: FilterQuality.high,
                      errorBuilder: (_, _, _) => _buildGridBackground(),
                    ),
                  ),
                ...laidOut.map((item) {
                  final LudoToken token = item.token;
                  final double pad = (item.hitSize - item.size) * 0.5;
                  final bool canTapNow = onTokenTap != null && item.isMovable;

                  return AnimatedPositioned(
                    key: ValueKey('token_${token.color.name}_${token.id}'),
                    duration: const Duration(milliseconds: 110),
                    curve: Curves.linear,
                    left: item.left - pad,
                    top: item.top - pad,
                    width: item.hitSize,
                    height: item.hitSize,
                    child: GestureDetector(
                      behavior: canTapNow
                          ? HitTestBehavior.opaque
                          : HitTestBehavior.deferToChild,
                      // Trigger immediately on touch/mouse down for zero-lag response
                      onTapDown: canTapNow ? (_) => onTokenTap!(token) : null,
                      child: MouseRegion(
                        cursor: canTapNow
                            ? SystemMouseCursors.click
                            : SystemMouseCursors.basic,
                        child: Center(
                          child: SizedBox(
                            width: item.size,
                            height: item.size,
                            child: TokenFigurine(
                              archetype: token.archetype,
                              color: token.color,
                              size: item.size,
                              stepIndex: token.stepIndex,
                              isMovable: item.isMovable,
                              isMoving: isMoving,
                              captureAttackId: item.captureAttackId,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
                ...barricades.map((barrier) {
                  final Color barrierColor = BoardCoordinates.primaryColor(
                    barrier.color,
                  );
                  return Positioned(
                    left: (barrier.col + 1) * cellSize - 20,
                    top: barrier.row * cellSize + 2,
                    child: IgnorePointer(
                      child: Container(
                        width: 18,
                        height: 15,
                        decoration: BoxDecoration(
                          color: barrierColor,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.white, width: 1),
                          boxShadow: const [
                            BoxShadow(color: Colors.black45, blurRadius: 3),
                          ],
                        ),
                        child: const Icon(
                          Icons.block_rounded,
                          size: 10,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  );
                }),
                if (captureBurst != null)
                  CaptureCombatFx(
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
