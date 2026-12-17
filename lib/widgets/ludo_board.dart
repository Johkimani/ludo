import 'dart:math' as math;
import 'package:ludo_game/logic/board_coordinates.dart';
import 'package:ludo_game/models/token.dart';
import 'package:ludo_game/widgets/board_cell.dart';
import 'package:ludo_game/widgets/board_overlays.dart';
import 'package:ludo_game/widgets/token_figurine.dart';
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
    (-0.14, -0.14),
    (0.14, -0.14),
    (-0.14, 0.14),
    (0.14, 0.14),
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

            // Depth-sort tokens so figurines lower on the board and movable
            // tokens render cleanly on top.
            final List<({LudoToken token, double left, double top, double size, bool isMovable})>
                laidOut = [];

            for (final token in tokens) {
              final bool isMovable = movableTokens.contains(token);
              final bool isFigurine = token.archetype != TokenArchetype.classic;

              double baseCenterX;
              double baseCenterY;
              double baseSize;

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
                final List<LudoToken> group = cellGroups[(row, col)] ?? [token];
                final int stackIndex = group.indexOf(token);
                final bool isStacked = group.length > 1;

                final double scale = isStacked ? 0.56 : 0.78;
                baseSize = cellSize * scale;

                final double cellCenterX = col * cellSize + cellSize * 0.5;
                final double cellCenterY = row * cellSize + cellSize * 0.5;

                if (isStacked) {
                  final (ox, oy) = _stackOffsets[
                      stackIndex.clamp(0, _stackOffsets.length - 1)];
                  baseCenterX = cellCenterX + ox * cellSize;
                  baseCenterY = cellCenterY + oy * cellSize;
                } else {
                  baseCenterX = cellCenterX;
                  baseCenterY = cellCenterY;
                }
              }

              final double size = isFigurine ? baseSize * 1.48 : baseSize;
              final double left = baseCenterX - size * 0.5;
              final double top = isFigurine
                  ? baseCenterY + baseSize * 0.34 - size
                  : baseCenterY - size * 0.5;

              laidOut.add((
                token: token,
                left: left,
                top: top,
                size: size,
                isMovable: isMovable,
              ));
            }

            laidOut.sort((a, b) {
              if (a.isMovable != b.isMovable) {
                return a.isMovable ? 1 : -1;
              }
              final double ay = a.top + a.size;
              final double by = b.top + b.size;
              return ay.compareTo(by);
            });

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
                ...laidOut.map((item) {
                  final LudoToken token = item.token;
                  final bool isMovable = item.isMovable;
                  final bool isDragonFlying = isMoving &&
                      isMovable &&
                      token.archetype == TokenArchetype.dragon;
                  final double flightLift =
                      isDragonFlying ? -cellSize * 0.18 : 0.0;

                  return AnimatedPositioned(
                    key: ValueKey('token_${token.color.name}_${token.id}'),
                    duration: const Duration(milliseconds: 95),
                    curve: Curves.easeOutCubic,
                    left: item.left,
                    top: item.top + flightLift,
                    width: item.size,
                    height: item.size,
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTap: onTokenTap == null
                          ? null
                          : () => onTokenTap!(token),
                      child: TokenFigurine(
                        archetype: token.archetype,
                        color: token.color,
                        size: item.size,
                        stepIndex: token.stepIndex,
                        isMovable: isMovable,
                        isMoving: isMoving,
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
    duration: const Duration(milliseconds: 780),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double burstSize = widget.cellSize * 1.9;
    final double left = widget.burst.col * widget.cellSize +
        widget.cellSize * 0.5 -
        burstSize * 0.5;
    final double top = widget.burst.row * widget.cellSize +
        widget.cellSize * 0.5 -
        burstSize * 0.5;

    final Color primaryBurst = switch (widget.burst.archetype) {
      TokenArchetype.dragon => const Color(0xFFFF5722),
      TokenArchetype.runner => const Color(0xFFF59E0B),
      TokenArchetype.robot => const Color(0xFF38BDF8),
      TokenArchetype.ufo => const Color(0xFF22D3EE),
      TokenArchetype.classic =>
        BoardCoordinates.primaryColor(widget.burst.attackerColor),
    };

    final IconData burstIcon = switch (widget.burst.archetype) {
      TokenArchetype.dragon => Icons.local_fire_department_rounded,
      TokenArchetype.runner => Icons.flash_on_rounded,
      TokenArchetype.robot => Icons.bolt_rounded,
      TokenArchetype.ufo => Icons.auto_awesome_rounded,
      TokenArchetype.classic => Icons.star_rounded,
    };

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
            final double scale = 0.55 + (0.95 * math.sin(t * math.pi * 0.85));

            return Opacity(
              opacity: opacity,
              child: Transform.scale(
                scale: scale,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            primaryBurst.withValues(alpha: 0.48),
                            primaryBurst.withValues(alpha: 0.08),
                          ],
                        ),
                        border: Border.all(
                          color: primaryBurst,
                          width: 2.6,
                        ),
                      ),
                    ),
                    Icon(
                      burstIcon,
                      color: Colors.white,
                      size: burstSize * 0.48,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
