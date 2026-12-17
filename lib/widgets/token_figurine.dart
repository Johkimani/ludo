import 'dart:math' as math;

import 'package:ludo_game/logic/board_coordinates.dart';
import 'package:ludo_game/models/token.dart';
import 'package:material_ui/material_ui.dart';

class TokenFigurine extends StatefulWidget {
  final TokenArchetype archetype;
  final LudoColor color;
  final double size;
  final int stepIndex;
  final bool isMovable;
  final bool isMoving;
  final bool showPedestal;

  const TokenFigurine({
    super.key,
    required this.archetype,
    required this.color,
    required this.size,
    this.stepIndex = -1,
    this.isMovable = false,
    this.isMoving = false,
    this.showPedestal = true,
  });

  @override
  State<TokenFigurine> createState() => _TokenFigurineState();
}

class _TokenFigurineState extends State<TokenFigurine>
    with TickerProviderStateMixin {
  late final AnimationController _hopController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );

  late final AnimationController _pulseController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (widget.isMovable) {
      _pulseController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant TokenFigurine oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.stepIndex != oldWidget.stepIndex && widget.stepIndex >= 0) {
      _hopController.forward(from: 0);
    }

    if (widget.isMovable != oldWidget.isMovable) {
      if (widget.isMovable) {
        _pulseController.repeat(reverse: true);
      } else {
        _pulseController.stop();
        _pulseController.reset();
      }
    }
  }

  @override
  void dispose() {
    _hopController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color teamColor = BoardCoordinates.primaryColor(widget.color);
    final bool isClassic = widget.archetype == TokenArchetype.classic;

    return AnimatedBuilder(
      animation: Listenable.merge([_hopController, _pulseController]),
      builder: (context, child) {
        final double hopT = _hopController.value;
        final double hopArc = math.sin(hopT * math.pi);
        final double pulseT = _pulseController.value;

        // Archetype-specific kinetic personality on hop + selection pulse.
        double liftY = 0;
        double scaleX = 1.0;
        double scaleY = 1.0;
        double tilt = 0.0;

        if (hopT > 0 && hopT < 1) {
          switch (widget.archetype) {
            case TokenArchetype.dragon:
              liftY = -widget.size * 0.34 * hopArc;
              scaleX = 1.0 + 0.14 * hopArc;
              scaleY = 1.0 + 0.14 * hopArc;
              tilt = 0.07 * math.sin(hopT * math.pi * 2);
            case TokenArchetype.ufo:
              liftY = -widget.size * 0.28 * hopArc;
              scaleX = 1.0 + 0.08 * hopArc;
              scaleY = 1.0 + 0.08 * hopArc;
              tilt = 0.11 * math.sin(hopT * math.pi * 2);
            case TokenArchetype.runner:
              liftY = -widget.size * 0.26 * hopArc;
              scaleX = 1.0 + 0.08 * hopArc;
              scaleY = 1.0 - 0.05 * hopArc;
              tilt = 0.13 * hopArc;
            case TokenArchetype.robot:
              liftY = -widget.size * 0.20 * hopArc;
              final double stomp = hopT > 0.78 ? 0.10 : 0.0;
              scaleX = 1.0 + stomp;
              scaleY = 1.0 - stomp * 0.6;
            case TokenArchetype.classic:
              liftY = -widget.size * 0.22 * hopArc;
              scaleX = 1.0 + 0.10 * hopArc;
              scaleY = 1.0 + 0.10 * hopArc;
          }
        } else if (widget.isMovable) {
          final double bob = widget.archetype == TokenArchetype.ufo ? 0.11 : 0.07;
          liftY = -widget.size * bob * pulseT;
          final double pulseScale = 1.0 + 0.06 * pulseT;
          scaleX = pulseScale;
          scaleY = pulseScale;
        }

        if (isClassic) {
          return Transform.translate(
            offset: Offset(0, liftY),
            child: Transform.scale(
              scaleX: scaleX,
              scaleY: scaleY,
              child: _Classic3DDisc(
                color: teamColor,
                size: widget.size,
                isMovable: widget.isMovable,
                pulseT: pulseT,
              ),
            ),
          );
        }

        final String assetPath = widget.archetype.assetPath!;
        final double pedestalW = widget.size * 0.86;
        final double pedestalH = widget.size * 0.28;
        final double glowAlpha = widget.isMovable
            ? (0.55 + 0.35 * pulseT)
            : (hopT > 0 && hopT < 1 ? 0.75 : 0.45);

        return SizedBox(
          width: widget.size,
          height: widget.size,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              if (widget.showPedestal)
                Positioned(
                  bottom: -pedestalH * 0.16,
                  child: Container(
                    width: pedestalW,
                    height: pedestalH,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(pedestalW),
                      gradient: RadialGradient(
                        colors: [
                          teamColor.withValues(alpha: 0.92),
                          teamColor.withValues(alpha: 0.55),
                        ],
                      ),
                      border: Border.all(
                        color: widget.isMovable
                            ? const Color(0xFFFFF176)
                            : Colors.white.withValues(alpha: 0.92),
                        width: widget.isMovable ? 2.1 : 1.4,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (widget.isMovable
                                  ? const Color(0xFFFACC15)
                                  : teamColor)
                              .withValues(alpha: glowAlpha),
                          blurRadius: widget.isMovable ? 10 : 6,
                          spreadRadius: widget.isMovable ? 1.5 : 0.5,
                        ),
                      ],
                    ),
                  ),
                ),
              Transform.translate(
                offset: Offset(
                  0,
                  liftY - (widget.archetype == TokenArchetype.ufo ? widget.size * 0.08 : 0),
                ),
                child: Transform.rotate(
                  angle: tilt,
                  child: Transform.scale(
                    scaleX: scaleX,
                    scaleY: scaleY,
                    alignment: Alignment.bottomCenter,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Subtle colored halo behind figurine so team color always pops
                        Container(
                          width: widget.size * 0.72,
                          height: widget.size * 0.72,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: (widget.isMovable
                                        ? const Color(0xFFFDE047)
                                        : teamColor)
                                    .withValues(alpha: widget.isMovable ? 0.55 : 0.25),
                                blurRadius: widget.isMovable ? 11 : 5,
                              ),
                            ],
                          ),
                        ),
                        Image.asset(
                          assetPath,
                          width: widget.size,
                          height: widget.size,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.medium,
                          errorBuilder: (_, _, _) => _Classic3DDisc(
                            color: teamColor,
                            size: widget.size * 0.78,
                            isMovable: widget.isMovable,
                            pulseT: pulseT,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Classic3DDisc extends StatelessWidget {
  final Color color;
  final double size;
  final bool isMovable;
  final double pulseT;

  const _Classic3DDisc({
    required this.color,
    required this.size,
    required this.isMovable,
    required this.pulseT,
  });

  @override
  Widget build(BuildContext context) {
    final Color lighter = Color.lerp(color, Colors.white, 0.36)!;
    final Color darker = Color.lerp(color, Colors.black, 0.34)!;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        border: Border.all(
          color: isMovable ? const Color(0xFFFACC15) : const Color(0xFF0F172A),
          width: isMovable ? 2.2 : 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: (isMovable ? const Color(0xFFFACC15) : Colors.black)
                .withValues(alpha: isMovable ? (0.45 + 0.3 * pulseT) : 0.32),
            blurRadius: isMovable ? 9 : 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: EdgeInsets.all(size * 0.11),
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            center: const Alignment(-0.32, -0.36),
            radius: 0.9,
            colors: [lighter, color, darker],
            stops: const [0.0, 0.55, 1.0],
          ),
          border: Border.all(
            color: darker.withValues(alpha: 0.65),
            width: 0.9,
          ),
        ),
        child: Align(
          alignment: const Alignment(-0.35, -0.38),
          child: Container(
            width: size * 0.24,
            height: size * 0.15,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size),
              color: Colors.white.withValues(alpha: 0.55),
            ),
          ),
        ),
      ),
    );
  }
}
