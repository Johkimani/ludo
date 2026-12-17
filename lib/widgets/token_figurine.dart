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
  final int? captureAttackId;

  const TokenFigurine({
    super.key,
    required this.archetype,
    required this.color,
    required this.size,
    this.stepIndex = -1,
    this.isMovable = false,
    this.isMoving = false,
    this.showPedestal = true,
    this.captureAttackId,
  });

  @override
  State<TokenFigurine> createState() => _TokenFigurineState();
}

class _TokenFigurineState extends State<TokenFigurine>
    with TickerProviderStateMixin {
  late final AnimationController _stepController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );

  late final AnimationController _attackController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 780),
  );

  late final AnimationController _pulseController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  bool _facingLeft = false;

  @override
  void initState() {
    super.initState();
    _facingLeft = _defaultFacingLeftForColor(widget.color);
    if (widget.isMovable) {
      _pulseController.repeat(reverse: true);
    }
  }

  bool _defaultFacingLeftForColor(LudoColor color) {
    return color == LudoColor.yellow || color == LudoColor.green;
  }

  @override
  void didUpdateWidget(covariant TokenFigurine oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.stepIndex != oldWidget.stepIndex && widget.stepIndex >= 0) {
      if (oldWidget.stepIndex >= 0) {
        final (_, oldCol) = BoardCoordinates.gridPositionForToken(
          LudoToken(color: widget.color, id: 0, stepIndex: oldWidget.stepIndex),
        );
        final (_, newCol) = BoardCoordinates.gridPositionForToken(
          LudoToken(color: widget.color, id: 0, stepIndex: widget.stepIndex),
        );
        if (newCol < oldCol) {
          _facingLeft = true;
        } else if (newCol > oldCol) {
          _facingLeft = false;
        }
      } else {
        _facingLeft = _defaultFacingLeftForColor(widget.color);
      }
      _stepController.forward(from: 0);
    }

    if (widget.captureAttackId != null &&
        widget.captureAttackId != oldWidget.captureAttackId) {
      _attackController.forward(from: 0);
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
    _stepController.dispose();
    _attackController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color teamColor = BoardCoordinates.primaryColor(widget.color);
    final bool isClassic = widget.archetype == TokenArchetype.classic;

    return AnimatedBuilder(
      animation: Listenable.merge([
        _stepController,
        _attackController,
        _pulseController,
      ]),
      builder: (context, child) {
        final double stepT = _stepController.value;
        final double attackT = _attackController.value;
        final double pulseT = _pulseController.value;

        final double strideSign = widget.stepIndex.isEven ? 1.0 : -1.0;
        final double dirSign = _facingLeft ? -1.0 : 1.0;

        double offsetX = 0.0;
        double liftY = 0.0;
        double scaleX = 1.0;
        double scaleY = 1.0;
        double tilt = 0.0;

        // 1. Capture attack performance takes priority when striking an opponent!
        if (attackT > 0 && attackT < 1) {
          switch (widget.archetype) {
            case TokenArchetype.dragon:
              // Rears up early, then lunges forward breathing fire!
              if (attackT < 0.30) {
                final double p = attackT / 0.30;
                liftY = -widget.size * 0.18 * p;
                tilt = -0.18 * dirSign * p;
                scaleX = 1.0 + 0.14 * p;
                scaleY = 1.0 + 0.16 * p;
              } else {
                final double p = (attackT - 0.30) / 0.70;
                final double lunge = math.sin(p * math.pi);
                offsetX = widget.size * 0.14 * dirSign * lunge;
                liftY = -widget.size * 0.12 * (1.0 - p);
                tilt = 0.22 * dirSign * lunge;
                scaleX = 1.0 + 0.20 * lunge;
                scaleY = 1.0 + 0.14 * lunge;
              }
            case TokenArchetype.runner:
              // Rapid ninja dash-slash across the target!
              final double slashWave = math.sin(attackT * math.pi * 2);
              offsetX = widget.size * 0.20 * dirSign * slashWave;
              liftY = -widget.size * 0.08 * math.sin(attackT * math.pi).abs();
              tilt = 0.28 * dirSign * slashWave;
              scaleX = 1.0 + 0.16 * math.sin(attackT * math.pi);
              scaleY = 1.0 - 0.05 * math.sin(attackT * math.pi);
            case TokenArchetype.robot:
              // Heavy power-core brace + laser recoil kickback
              final double fireWave = math.sin(attackT * math.pi * 3);
              offsetX = -widget.size * 0.08 * dirSign * fireWave.abs();
              scaleX = 1.0 + 0.15 * math.sin(attackT * math.pi);
              scaleY = 1.0 - 0.04 * fireWave.abs();
              tilt = -0.10 * dirSign * fireWave.abs();
            case TokenArchetype.ufo:
              // Hovers high above target while beaming tractor ray down
              final double hover = math.sin(attackT * math.pi);
              liftY = -widget.size * 0.28 * hover;
              tilt = 0.12 * math.sin(attackT * math.pi * 4);
              scaleX = 1.0 + 0.10 * hover;
              scaleY = 1.0 + 0.10 * hover;
            case TokenArchetype.classic:
              final double slam = math.sin(attackT * math.pi);
              liftY = -widget.size * 0.20 * slam;
              scaleX = 1.0 + 0.22 * slam;
              scaleY = 1.0 + 0.22 * slam;
          }
        } else if (stepT > 0 && stepT < 1) {
          // 2. Distinct archetype locomotion (no universal bunny-hopping!).
          final double arc = math.sin(stepT * math.pi);
          final double doubleWave = math.sin(stepT * math.pi * 2);

          switch (widget.archetype) {
            case TokenArchetype.runner:
              // Humanoid running stride: forward sprint lean, crisp alternating
              // left/right foot cadence & tiny ground-skimming stride bob.
              liftY = -widget.size * 0.055 * doubleWave.abs();
              offsetX = widget.size * 0.05 * strideSign * arc;
              tilt = (0.20 * dirSign) + (0.10 * strideSign * arc);
              scaleX = 1.0 + 0.04 * doubleWave;
              scaleY = 1.0 - 0.04 * doubleWave;
            case TokenArchetype.robot:
              // Bipedal mech march: alternating heavy hip sway + boot stomp.
              final double stomp = stepT > 0.72 ? (1.0 - stepT) / 0.28 : 0.0;
              liftY = -widget.size * 0.04 * arc;
              offsetX = widget.size * 0.04 * strideSign * arc;
              tilt = 0.14 * strideSign * arc;
              scaleX = 1.0 + 0.08 * stomp;
              scaleY = 1.0 - 0.07 * stomp;
            case TokenArchetype.dragon:
              // Continuous soaring wing-beat glide across tiles.
              liftY = -widget.size * 0.22 * (0.45 + 0.55 * arc);
              tilt = 0.11 * dirSign + 0.07 * doubleWave;
              scaleX = 1.0 + 0.12 * doubleWave;
              scaleY = 1.0 - 0.06 * doubleWave;
            case TokenArchetype.ufo:
              // Smooth zero-bounce anti-gravity bank & glide.
              liftY = -widget.size * 0.12;
              tilt = 0.18 * dirSign * arc;
              scaleX = 1.0 + 0.05 * arc;
              scaleY = 1.0 + 0.05 * arc;
            case TokenArchetype.classic:
              // Classic tabletop pawn hop.
              liftY = -widget.size * 0.28 * arc;
              scaleX = 1.0 + 0.10 * arc;
              scaleY = 1.0 + 0.10 * arc;
          }
        } else if (widget.isMovable) {
          // 3. Ready-to-move idle stance per character.
          switch (widget.archetype) {
            case TokenArchetype.runner:
              // Ready battle crouch sway
              tilt = 0.07 * dirSign * (0.5 + 0.5 * pulseT);
              scaleY = 1.0 - 0.04 * pulseT;
              scaleX = 1.0 + 0.04 * pulseT;
            case TokenArchetype.robot:
              // Power-core pulse
              scaleX = 1.0 + 0.05 * pulseT;
              scaleY = 1.0 + 0.05 * pulseT;
            case TokenArchetype.dragon:
              // Wing-hover breathe
              liftY = -widget.size * 0.09 * pulseT;
              scaleX = 1.0 + 0.06 * pulseT;
              scaleY = 1.0 + 0.06 * pulseT;
            case TokenArchetype.ufo:
              // Smooth floating hover
              liftY = -widget.size * 0.14 * pulseT;
              tilt = 0.06 * (pulseT - 0.5);
            case TokenArchetype.classic:
              liftY = -widget.size * 0.09 * pulseT;
              scaleX = 1.0 + 0.06 * pulseT;
              scaleY = 1.0 + 0.06 * pulseT;
          }
        }

        if (isClassic) {
          return Transform.translate(
            offset: Offset(offsetX, liftY),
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
        final bool isStepping = stepT > 0 && stepT < 1;
        final bool isAttacking = attackT > 0 && attackT < 1;
        final double glowAlpha = isAttacking
            ? 0.90
            : (widget.isMovable
                ? (0.55 + 0.35 * pulseT)
                : (isStepping ? 0.72 : 0.45));

        final double baseHoverOffset =
            widget.archetype == TokenArchetype.ufo ? -widget.size * 0.08 : 0.0;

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
                          blurRadius: widget.isMovable || isAttacking ? 11 : 6,
                          spreadRadius: widget.isMovable ? 1.5 : 0.5,
                        ),
                      ],
                    ),
                  ),
                ),
              // Footstep dust / thruster flare behind moving character
              if (isStepping &&
                  (widget.archetype == TokenArchetype.runner ||
                      widget.archetype == TokenArchetype.robot ||
                      widget.archetype == TokenArchetype.ufo))
                Positioned(
                  bottom: widget.size * 0.02,
                  left: _facingLeft ? widget.size * 0.58 : widget.size * 0.06,
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: (1.0 - stepT).clamp(0.0, 0.8),
                      child: Container(
                        width: widget.size * 0.30,
                        height: widget.size * 0.14,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          color: widget.archetype == TokenArchetype.runner
                              ? Colors.white.withValues(alpha: 0.65)
                              : const Color(0xFF38BDF8).withValues(alpha: 0.7),
                          boxShadow: [
                            BoxShadow(
                              color: widget.archetype == TokenArchetype.runner
                                  ? Colors.white38
                                  : const Color(0xFF38BDF8),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              Transform.translate(
                offset: Offset(offsetX, liftY + baseHoverOffset),
                child: Transform.rotate(
                  angle: tilt,
                  child: Transform.scale(
                    scaleX: scaleX * (_facingLeft ? -1.0 : 1.0),
                    scaleY: scaleY,
                    alignment: Alignment.bottomCenter,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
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
                                    .withValues(
                                        alpha: widget.isMovable ? 0.55 : 0.25),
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
