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
  final int? captureAttackId;

  const TokenFigurine({
    super.key,
    required this.archetype,
    required this.color,
    required this.size,
    this.stepIndex = -1,
    this.isMovable = false,
    this.isMoving = false,
    this.captureAttackId,
  });

  @override
  State<TokenFigurine> createState() => _TokenFigurineState();
}

class _TokenFigurineState extends State<TokenFigurine>
    with TickerProviderStateMixin {
  late final AnimationController _stepController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
  );

  late final AnimationController _attackController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 780),
  );

  late final AnimationController _pulseController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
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

  Widget _buildArticulatedPart({
    required String assetPath,
    required String fallbackPath,
    required double size,
    required Alignment pivot,
    required double angle,
    Offset offset = Offset.zero,
    double scaleX = 1.0,
    double scaleY = 1.0,
    required Color teamColor,
    required bool isMovable,
    required double pulseT,
  }) {
    return Transform.translate(
      offset: offset,
      child: Transform(
        alignment: pivot,
        transform: Matrix4.identity()
          ..rotateZ(angle)
          ..scaleByDouble(scaleX, scaleY, 1.0, 1.0),
        child: Image.asset(
          assetPath,
          width: size,
          height: size,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, _, _) => Image.asset(
            fallbackPath,
            width: size,
            height: size,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => _Classic3DDisc(
              color: teamColor,
              size: size * 0.78,
              isMovable: isMovable,
              pulseT: pulseT,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCharacterBody({
    required double stepT,
    required double attackT,
    required double pulseT,
    required Color teamColor,
  }) {
    final bool isStepping = stepT > 0 && stepT < 1;
    final bool isAttacking = attackT > 0 && attackT < 1;
    final double strideSign = widget.stepIndex.isOdd ? 1.0 : -1.0;

    switch (widget.archetype) {
      case TokenArchetype.runner:
        // Alternating left/right leg running stride!
        double legLAngle = 0.0;
        double legRAngle = 0.0;
        Offset legLOffset = Offset.zero;
        Offset legROffset = Offset.zero;
        double torsoTilt = 0.0;
        double torsoBobY = 0.0;

        if (isStepping) {
          final double s = math.sin(stepT * math.pi) * strideSign;
          final double kneeLiftL = math.max(0.0, s);
          final double kneeLiftR = math.max(0.0, -s);

          legLAngle = -0.52 * s;
          legRAngle = 0.52 * s;
          legLOffset = Offset(
            widget.size * 0.04 * s,
            -widget.size * 0.06 * kneeLiftL,
          );
          legROffset = Offset(
            -widget.size * 0.04 * s,
            -widget.size * 0.06 * kneeLiftR,
          );
          torsoTilt = 0.14 + 0.06 * s.abs();
          torsoBobY = -widget.size * 0.045 * math.sin(stepT * math.pi * 2).abs();
        } else if (isAttacking) {
          final double slash = math.sin(attackT * math.pi * 2);
          legLAngle = -0.35 * slash;
          legRAngle = 0.35 * slash;
          torsoTilt = 0.24 * slash;
        } else if (widget.isMovable) {
          torsoBobY = widget.size * 0.025 * pulseT;
          torsoTilt = 0.06 * pulseT;
        }

        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            _buildArticulatedPart(
              assetPath: 'assets/tokens/parts/runner_leg_l.png',
              fallbackPath: widget.archetype.assetPath!,
              size: widget.size,
              pivot: const Alignment(-0.19, 0.25),
              angle: legLAngle,
              offset: legLOffset,
              teamColor: teamColor,
              isMovable: widget.isMovable,
              pulseT: pulseT,
            ),
            _buildArticulatedPart(
              assetPath: 'assets/tokens/parts/runner_leg_r.png',
              fallbackPath: widget.archetype.assetPath!,
              size: widget.size,
              pivot: const Alignment(0.20, 0.25),
              angle: legRAngle,
              offset: legROffset,
              teamColor: teamColor,
              isMovable: widget.isMovable,
              pulseT: pulseT,
            ),
            _buildArticulatedPart(
              assetPath: 'assets/tokens/parts/runner_torso.png',
              fallbackPath: widget.archetype.assetPath!,
              size: widget.size,
              pivot: const Alignment(0.0, 0.25),
              angle: torsoTilt,
              offset: Offset(0, torsoBobY),
              teamColor: teamColor,
              isMovable: widget.isMovable,
              pulseT: pulseT,
            ),
          ],
        );

      case TokenArchetype.robot:
        // Alternating mechanical bipedal walk!
        double legLAngle = 0.0;
        double legRAngle = 0.0;
        Offset legLOffset = Offset.zero;
        Offset legROffset = Offset.zero;
        double torsoTilt = 0.0;
        double torsoBobY = 0.0;

        if (isStepping) {
          final double s = math.sin(stepT * math.pi) * strideSign;
          final double liftL = math.max(0.0, s);
          final double liftR = math.max(0.0, -s);

          legLAngle = -0.38 * s;
          legRAngle = 0.38 * s;
          legLOffset = Offset(
            widget.size * 0.03 * s,
            -widget.size * 0.055 * liftL,
          );
          legROffset = Offset(
            -widget.size * 0.03 * s,
            -widget.size * 0.055 * liftR,
          );
          torsoTilt = 0.08 * s;
          torsoBobY = -widget.size * 0.035 * s.abs();
        } else if (isAttacking) {
          final double recoil = math.sin(attackT * math.pi * 3).abs();
          torsoTilt = -0.10 * recoil;
        } else if (widget.isMovable) {
          torsoBobY = -widget.size * 0.02 * pulseT;
        }

        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            _buildArticulatedPart(
              assetPath: 'assets/tokens/parts/robot_leg_l.png',
              fallbackPath: widget.archetype.assetPath!,
              size: widget.size,
              pivot: const Alignment(-0.19, 0.17),
              angle: legLAngle,
              offset: legLOffset,
              teamColor: teamColor,
              isMovable: widget.isMovable,
              pulseT: pulseT,
            ),
            _buildArticulatedPart(
              assetPath: 'assets/tokens/parts/robot_leg_r.png',
              fallbackPath: widget.archetype.assetPath!,
              size: widget.size,
              pivot: const Alignment(0.20, 0.17),
              angle: legRAngle,
              offset: legROffset,
              teamColor: teamColor,
              isMovable: widget.isMovable,
              pulseT: pulseT,
            ),
            _buildArticulatedPart(
              assetPath: 'assets/tokens/parts/robot_torso.png',
              fallbackPath: widget.archetype.assetPath!,
              size: widget.size,
              pivot: const Alignment(0.0, 0.15),
              angle: torsoTilt,
              offset: Offset(0, torsoBobY),
              teamColor: teamColor,
              isMovable: widget.isMovable,
              pulseT: pulseT,
            ),
          ],
        );

      case TokenArchetype.dragon:
        // Articulated wing-flapping cycle!
        double flap = 0.0;
        double bodyBobY = 0.0;
        double bodyTilt = 0.0;

        if (isStepping) {
          flap = math.sin(stepT * math.pi * 2);
          bodyBobY = -widget.size * (0.12 + 0.08 * (-flap));
          bodyTilt = 0.08;
        } else if (isAttacking) {
          flap = math.sin(attackT * math.pi * 4);
          bodyTilt = attackT < 0.3 ? -0.18 : 0.20 * math.sin(attackT * math.pi);
          bodyBobY = -widget.size * 0.14 * math.sin(attackT * math.pi);
        } else if (widget.isMovable) {
          flap = math.sin(pulseT * math.pi) * 0.75;
          bodyBobY = -widget.size * 0.06 * pulseT;
        }

        final double leftWingAngle = -0.46 * flap;
        final double rightWingAngle = 0.46 * flap;
        final double wingScaleY = 1.0 - 0.16 * flap.abs();

        return Transform.translate(
          offset: Offset(0, bodyBobY),
          child: Transform.rotate(
            angle: bodyTilt,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                _buildArticulatedPart(
                  assetPath: 'assets/tokens/parts/dragon_wing_l.png',
                  fallbackPath: widget.archetype.assetPath!,
                  size: widget.size,
                  pivot: const Alignment(-0.25, -0.16),
                  angle: leftWingAngle,
                  scaleY: wingScaleY,
                  teamColor: teamColor,
                  isMovable: widget.isMovable,
                  pulseT: pulseT,
                ),
                _buildArticulatedPart(
                  assetPath: 'assets/tokens/parts/dragon_wing_r.png',
                  fallbackPath: widget.archetype.assetPath!,
                  size: widget.size,
                  pivot: const Alignment(0.30, -0.17),
                  angle: rightWingAngle,
                  scaleY: wingScaleY,
                  teamColor: teamColor,
                  isMovable: widget.isMovable,
                  pulseT: pulseT,
                ),
                _buildArticulatedPart(
                  assetPath: 'assets/tokens/parts/dragon_body.png',
                  fallbackPath: widget.archetype.assetPath!,
                  size: widget.size,
                  pivot: Alignment.center,
                  angle: 0,
                  teamColor: teamColor,
                  isMovable: widget.isMovable,
                  pulseT: pulseT,
                ),
              ],
            ),
          ),
        );

      case TokenArchetype.ufo:
        double hoverY = -widget.size * 0.05;
        double bankTilt = 0.0;
        if (isStepping) {
          hoverY = -widget.size * 0.12;
          bankTilt = 0.18 * math.sin(stepT * math.pi);
        } else if (isAttacking) {
          hoverY = -widget.size * 0.24 * math.sin(attackT * math.pi);
          bankTilt = 0.12 * math.sin(attackT * math.pi * 4);
        } else if (widget.isMovable) {
          hoverY = -widget.size * (0.06 + 0.08 * pulseT);
          bankTilt = 0.06 * (pulseT - 0.5);
        }

        return Transform.translate(
          offset: Offset(0, hoverY),
          child: Transform.rotate(
            angle: bankTilt,
            child: Image.asset(
              widget.archetype.assetPath!,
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
          ),
        );

      case TokenArchetype.classic:
        return _Classic3DDisc(
          color: teamColor,
          size: widget.size,
          isMovable: widget.isMovable,
          pulseT: pulseT,
        );
    }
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

        if (isClassic) {
          final double arc = (stepT > 0 && stepT < 1)
              ? math.sin(stepT * math.pi)
              : 0.0;
          final double slam = (attackT > 0 && attackT < 1)
              ? math.sin(attackT * math.pi)
              : 0.0;
          final double liftY = -widget.size * (0.28 * arc + 0.20 * slam + (widget.isMovable ? 0.09 * pulseT : 0.0));
          final double sc = 1.0 + 0.10 * arc + 0.20 * slam + (widget.isMovable ? 0.06 * pulseT : 0.0);

          return Transform.translate(
            offset: Offset(0, liftY),
            child: Transform.scale(
              scale: sc,
              child: _Classic3DDisc(
                color: teamColor,
                size: widget.size,
                isMovable: widget.isMovable,
                pulseT: pulseT,
              ),
            ),
          );
        }

        final bool isStepping = stepT > 0 && stepT < 1;
        final bool isAttacking = attackT > 0 && attackT < 1;
        final double dirSign = _facingLeft ? -1.0 : 1.0;

        double attackOffsetX = 0.0;
        if (isAttacking &&
            (widget.archetype == TokenArchetype.runner ||
                widget.archetype == TokenArchetype.dragon)) {
          attackOffsetX = widget.size * 0.14 * dirSign * math.sin(attackT * math.pi * 2);
        }

        return SizedBox(
          width: widget.size,
          height: widget.size,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              // Soft, borderless team-color aura behind the figurine (no circle over feet!)
              IgnorePointer(
                child: Container(
                  width: widget.size * 0.66,
                  height: widget.size * 0.66,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: (widget.isMovable
                                ? const Color(0xFFFDE047)
                                : teamColor)
                            .withValues(
                          alpha: widget.isMovable
                              ? (0.50 + 0.28 * pulseT)
                              : (isAttacking || isStepping ? 0.42 : 0.28),
                        ),
                        blurRadius: widget.isMovable ? 12 : 7,
                        spreadRadius: widget.isMovable ? 2 : 0,
                      ),
                    ],
                  ),
                ),
              ),
              // Motion speed streak / thruster exhaust behind moving character
              if (isStepping &&
                  (widget.archetype == TokenArchetype.runner ||
                      widget.archetype == TokenArchetype.robot ||
                      widget.archetype == TokenArchetype.ufo))
                Positioned(
                  bottom: widget.size * 0.06,
                  left: _facingLeft ? widget.size * 0.62 : widget.size * 0.04,
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: (1.0 - stepT).clamp(0.0, 0.75),
                      child: Container(
                        width: widget.size * 0.26,
                        height: widget.size * 0.10,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          color: widget.archetype == TokenArchetype.runner
                              ? Colors.white.withValues(alpha: 0.65)
                              : const Color(0xFF38BDF8).withValues(alpha: 0.72),
                          boxShadow: [
                            BoxShadow(
                              color: widget.archetype == TokenArchetype.runner
                                  ? Colors.white38
                                  : const Color(0xFF38BDF8),
                              blurRadius: 5,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              Transform.translate(
                offset: Offset(attackOffsetX, 0),
                child: Transform.scale(
                  scaleX: _facingLeft ? -1.0 : 1.0,
                  scaleY: 1.0,
                  alignment: Alignment.center,
                  child: _buildCharacterBody(
                    stepT: stepT,
                    attackT: attackT,
                    pulseT: pulseT,
                    teamColor: teamColor,
                  ),
                ),
              ),
              // Tiny team-color shoulder/crown gem dot so two players using the
              // same character style remain easy to distinguish without blocking feet
              Positioned(
                top: widget.size * 0.04,
                right: widget.size * 0.06,
                child: IgnorePointer(
                  child: Container(
                    width: (widget.size * 0.18).clamp(5.0, 11.0),
                    height: (widget.size * 0.18).clamp(5.0, 11.0),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: teamColor,
                      border: Border.all(
                        color: widget.isMovable
                            ? const Color(0xFFFFF176)
                            : Colors.white,
                        width: 1.2,
                      ),
                      boxShadow: const [
                        BoxShadow(color: Colors.black38, blurRadius: 2),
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
