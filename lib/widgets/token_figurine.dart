import 'dart:async';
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
  late final AnimationController _locomotionController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
  );

  late final AnimationController _attackController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 780),
  );

  late final AnimationController _pulseController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
  );

  Timer? _stopLocomotionTimer;
  bool _isStepping = false;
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

  bool get _supportsHorizontalFlip =>
      widget.archetype == TokenArchetype.headless ||
      widget.archetype == TokenArchetype.dragon;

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

      if (!_isStepping) {
        _isStepping = true;
        _locomotionController.repeat();
      }
      _stopLocomotionTimer?.cancel();
      _stopLocomotionTimer = Timer(const Duration(milliseconds: 240), () {
        if (!mounted) return;
        _isStepping = false;
        _locomotionController.stop();
        _locomotionController.value = 0.0;
      });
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
    _stopLocomotionTimer?.cancel();
    _locomotionController.dispose();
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

  /// Forward-perspective bipedal running stride (no sideways splay!).
  Widget _buildForwardRunnerRig({
    required String leftLegAsset,
    required String rightLegAsset,
    required String torsoAsset,
    required String fallbackAsset,
    required Alignment leftPivot,
    required Alignment rightPivot,
    required Alignment torsoPivot,
    required double cycleT,
    required double attackT,
    required double pulseT,
    required Color teamColor,
    double strideLiftFactor = 0.095,
    double armTwistFactor = 0.06,
    double attackLean = 0.22,
  }) {
    final bool isAttacking = attackT > 0 && attackT < 1;

    double leftLift = 0.0;
    double rightLift = 0.0;
    double leftScaleX = 1.0;
    double leftScaleY = 1.0;
    double rightScaleX = 1.0;
    double rightScaleY = 1.0;
    double leftAngle = 0.0;
    double rightAngle = 0.0;
    double torsoBobY = 0.0;
    double torsoTwist = 0.0;
    double torsoScale = 1.0;

    if (_isStepping) {
      // Smooth continuous 0..2pi running cycle: alternating knee drives forward!
      final double phase = cycleT * math.pi * 2;
      final double raw = math.sin(phase);
      leftLift = math.max(0.0, raw);
      rightLift = math.max(0.0, -raw);

      // Raised knee foreshortens in Y and projects slightly forward (scaleX > 1)
      leftScaleY = 1.0 - 0.18 * leftLift;
      leftScaleX = 1.0 + 0.07 * leftLift;
      rightScaleY = 1.0 - 0.18 * rightLift;
      rightScaleX = 1.0 + 0.07 * rightLift;

      // Very slight natural hip tuck inward (no wide sideways splay!)
      leftAngle = 0.05 * leftLift;
      rightAngle = -0.05 * rightLift;

      // Double-frequency vertical run cadence & subtle shoulder twist
      torsoBobY = -widget.size * 0.05 * math.sin(phase * 2).abs();
      torsoTwist = armTwistFactor * raw;
      torsoScale = 1.0 + 0.03 * math.sin(phase * 2).abs();
    } else if (isAttacking) {
      final double strike = math.sin(attackT * math.pi * 2);
      torsoTwist = attackLean * strike;
      torsoScale = 1.0 + 0.12 * math.sin(attackT * math.pi);
      torsoBobY = -widget.size * 0.05 * math.sin(attackT * math.pi).abs();
    } else if (widget.isMovable) {
      torsoBobY = widget.size * 0.02 * pulseT;
      torsoScale = 1.0 + 0.04 * pulseT;
    }

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        _buildArticulatedPart(
          assetPath: leftLegAsset,
          fallbackPath: fallbackAsset,
          size: widget.size,
          pivot: leftPivot,
          angle: leftAngle,
          scaleX: leftScaleX,
          scaleY: leftScaleY,
          offset: Offset(
            widget.size * 0.015 * leftLift,
            -widget.size * strideLiftFactor * leftLift,
          ),
          teamColor: teamColor,
          isMovable: widget.isMovable,
          pulseT: pulseT,
        ),
        _buildArticulatedPart(
          assetPath: rightLegAsset,
          fallbackPath: fallbackAsset,
          size: widget.size,
          pivot: rightPivot,
          angle: rightAngle,
          scaleX: rightScaleX,
          scaleY: rightScaleY,
          offset: Offset(
            -widget.size * 0.015 * rightLift,
            -widget.size * strideLiftFactor * rightLift,
          ),
          teamColor: teamColor,
          isMovable: widget.isMovable,
          pulseT: pulseT,
        ),
        _buildArticulatedPart(
          assetPath: torsoAsset,
          fallbackPath: fallbackAsset,
          size: widget.size,
          pivot: torsoPivot,
          angle: torsoTwist,
          scaleX: torsoScale,
          scaleY: torsoScale,
          offset: Offset(0, torsoBobY),
          teamColor: teamColor,
          isMovable: widget.isMovable,
          pulseT: pulseT,
        ),
      ],
    );
  }

  Widget _buildCharacterBody({
    required double cycleT,
    required double attackT,
    required double pulseT,
    required Color teamColor,
  }) {
    final bool isAttacking = attackT > 0 && attackT < 1;

    switch (widget.archetype) {
      case TokenArchetype.runner:
        return _buildForwardRunnerRig(
          leftLegAsset: 'assets/tokens/parts/runner_leg_l.png',
          rightLegAsset: 'assets/tokens/parts/runner_leg_r.png',
          torsoAsset: 'assets/tokens/parts/runner_torso.png',
          fallbackAsset: widget.archetype.assetPath!,
          leftPivot: const Alignment(-0.19, 0.25),
          rightPivot: const Alignment(0.20, 0.25),
          torsoPivot: const Alignment(0.0, 0.25),
          cycleT: cycleT,
          attackT: attackT,
          pulseT: pulseT,
          teamColor: teamColor,
          strideLiftFactor: 0.10,
          armTwistFactor: 0.065,
          attackLean: 0.26,
        );

      case TokenArchetype.robot:
        return _buildForwardRunnerRig(
          leftLegAsset: 'assets/tokens/parts/robot_leg_l.png',
          rightLegAsset: 'assets/tokens/parts/robot_leg_r.png',
          torsoAsset: 'assets/tokens/parts/robot_torso.png',
          fallbackAsset: widget.archetype.assetPath!,
          leftPivot: const Alignment(-0.19, 0.17),
          rightPivot: const Alignment(0.20, 0.17),
          torsoPivot: const Alignment(0.0, 0.15),
          cycleT: cycleT,
          attackT: attackT,
          pulseT: pulseT,
          teamColor: teamColor,
          strideLiftFactor: 0.08,
          armTwistFactor: 0.045,
          attackLean: -0.10,
        );

      case TokenArchetype.brawler:
        return _buildForwardRunnerRig(
          leftLegAsset: 'assets/tokens/parts/brawler_leg_l.png',
          rightLegAsset: 'assets/tokens/parts/brawler_leg_r.png',
          torsoAsset: 'assets/tokens/parts/brawler_torso.png',
          fallbackAsset: widget.archetype.assetPath!,
          leftPivot: const Alignment(-0.16, 0.42),
          rightPivot: const Alignment(0.18, 0.42),
          torsoPivot: const Alignment(0.0, 0.35),
          cycleT: cycleT,
          attackT: attackT,
          pulseT: pulseT,
          teamColor: teamColor,
          strideLiftFactor: 0.095,
          armTwistFactor: 0.075,
          attackLean: 0.28,
        );

      case TokenArchetype.starfish:
        return _buildForwardRunnerRig(
          leftLegAsset: 'assets/tokens/parts/starfish_leg_l.png',
          rightLegAsset: 'assets/tokens/parts/starfish_leg_r.png',
          torsoAsset: 'assets/tokens/parts/starfish_torso.png',
          fallbackAsset: widget.archetype.assetPath!,
          leftPivot: const Alignment(-0.22, 0.40),
          rightPivot: const Alignment(0.22, 0.40),
          torsoPivot: const Alignment(0.0, 0.30),
          cycleT: cycleT,
          attackT: attackT,
          pulseT: pulseT,
          teamColor: teamColor,
          strideLiftFactor: 0.09,
          armTwistFactor: 0.085,
          attackLean: 0.22,
        );

      case TokenArchetype.headless:
        // Horse gallop cycle: front & hind hooves alternate with forward lunge!
        double frontAngle = 0.0;
        double hindAngle = 0.0;
        double bodyBobY = 0.0;
        double bodyTilt = 0.0;

        if (_isStepping) {
          final double phase = cycleT * math.pi * 2;
          frontAngle = -0.26 * math.sin(phase);
          hindAngle = 0.24 * math.sin(phase);
          bodyBobY = -widget.size * 0.07 * math.sin(phase).abs();
          bodyTilt = 0.08 * math.cos(phase);
        } else if (isAttacking) {
          final double rear = math.sin(attackT * math.pi);
          frontAngle = -0.35 * rear;
          bodyTilt = -0.18 * rear;
          bodyBobY = -widget.size * 0.14 * rear;
        } else if (widget.isMovable) {
          frontAngle = -0.10 * pulseT;
          bodyBobY = -widget.size * 0.04 * pulseT;
        }

        return Transform.translate(
          offset: Offset(0, bodyBobY),
          child: Transform.rotate(
            angle: bodyTilt,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                _buildArticulatedPart(
                  assetPath: 'assets/tokens/parts/headless_hind_legs.png',
                  fallbackPath: widget.archetype.assetPath!,
                  size: widget.size,
                  pivot: const Alignment(-0.22, 0.38),
                  angle: hindAngle,
                  teamColor: teamColor,
                  isMovable: widget.isMovable,
                  pulseT: pulseT,
                ),
                _buildArticulatedPart(
                  assetPath: 'assets/tokens/parts/headless_front_legs.png',
                  fallbackPath: widget.archetype.assetPath!,
                  size: widget.size,
                  pivot: const Alignment(0.25, 0.38),
                  angle: frontAngle,
                  teamColor: teamColor,
                  isMovable: widget.isMovable,
                  pulseT: pulseT,
                ),
                _buildArticulatedPart(
                  assetPath: 'assets/tokens/parts/headless_body.png',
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

      case TokenArchetype.reaper:
        // Spectral hover + scythe swing!
        double floatY = 0.0;
        double cloakTilt = 0.0;
        double scytheAngle = 0.0;

        if (_isStepping) {
          final double phase = cycleT * math.pi * 2;
          floatY = -widget.size * (0.06 + 0.04 * math.sin(phase));
          cloakTilt = 0.07;
          scytheAngle = -0.14 * math.sin(phase);
        } else if (isAttacking) {
          final double cleave = math.sin(attackT * math.pi * 1.5);
          scytheAngle = 0.65 * cleave;
          cloakTilt = 0.16 * cleave;
          floatY = -widget.size * 0.10 * math.sin(attackT * math.pi);
        } else if (widget.isMovable) {
          floatY = -widget.size * 0.07 * pulseT;
          scytheAngle = -0.08 * pulseT;
        }

        return Transform.translate(
          offset: Offset(0, floatY),
          child: Transform.rotate(
            angle: cloakTilt,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                _buildArticulatedPart(
                  assetPath: 'assets/tokens/parts/reaper_body.png',
                  fallbackPath: widget.archetype.assetPath!,
                  size: widget.size,
                  pivot: Alignment.center,
                  angle: 0,
                  teamColor: teamColor,
                  isMovable: widget.isMovable,
                  pulseT: pulseT,
                ),
                _buildArticulatedPart(
                  assetPath: 'assets/tokens/parts/reaper_scythe.png',
                  fallbackPath: widget.archetype.assetPath!,
                  size: widget.size,
                  pivot: const Alignment(-0.32, 0.05),
                  angle: scytheAngle,
                  teamColor: teamColor,
                  isMovable: widget.isMovable,
                  pulseT: pulseT,
                ),
              ],
            ),
          ),
        );

      case TokenArchetype.dragon:
        // Continuous articulated wing-flapping cycle!
        double flap = 0.0;
        double bodyBobY = 0.0;
        double bodyTilt = 0.0;

        if (_isStepping) {
          final double phase = cycleT * math.pi * 2;
          flap = math.sin(phase);
          bodyBobY = -widget.size * (0.12 + 0.07 * (-flap));
          bodyTilt = 0.08;
        } else if (isAttacking) {
          flap = math.sin(attackT * math.pi * 4);
          bodyTilt = attackT < 0.3 ? -0.18 : 0.20 * math.sin(attackT * math.pi);
          bodyBobY = -widget.size * 0.14 * math.sin(attackT * math.pi);
        } else if (widget.isMovable) {
          flap = math.sin(pulseT * math.pi) * 0.75;
          bodyBobY = -widget.size * 0.06 * pulseT;
        }

        final double leftWingAngle = -0.48 * flap;
        final double rightWingAngle = 0.48 * flap;
        final double wingScaleY = 1.0 - 0.18 * flap.abs();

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
        if (_isStepping) {
          hoverY = -widget.size * 0.12;
          bankTilt = 0.12 * math.sin(cycleT * math.pi * 2);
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
        _locomotionController,
        _attackController,
        _pulseController,
      ]),
      builder: (context, child) {
        final double cycleT = _locomotionController.value;
        final double attackT = _attackController.value;
        final double pulseT = _pulseController.value;

        if (isClassic) {
          final double arc = _isStepping ? math.sin(cycleT * math.pi * 2).abs() : 0.0;
          final double slam = (attackT > 0 && attackT < 1)
              ? math.sin(attackT * math.pi)
              : 0.0;
          final double liftY = -widget.size *
              (0.24 * arc + 0.20 * slam + (widget.isMovable ? 0.09 * pulseT : 0.0));
          final double sc =
              1.0 + 0.10 * arc + 0.20 * slam + (widget.isMovable ? 0.06 * pulseT : 0.0);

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

        final bool isAttacking = attackT > 0 && attackT < 1;
        final bool flipX = _supportsHorizontalFlip && _facingLeft;
        final double dirSign = flipX ? -1.0 : 1.0;

        double attackOffsetX = 0.0;
        if (isAttacking &&
            (widget.archetype == TokenArchetype.runner ||
                widget.archetype == TokenArchetype.dragon ||
                widget.archetype == TokenArchetype.headless ||
                widget.archetype == TokenArchetype.brawler)) {
          attackOffsetX =
              widget.size * 0.14 * dirSign * math.sin(attackT * math.pi * 2);
        }

        return SizedBox(
          width: widget.size,
          height: widget.size,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              // Soft, borderless team-color aura behind the figurine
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
                              : (isAttacking || _isStepping ? 0.42 : 0.28),
                        ),
                        blurRadius: widget.isMovable ? 12 : 7,
                        spreadRadius: widget.isMovable ? 2 : 0,
                      ),
                    ],
                  ),
                ),
              ),
              Transform.translate(
                offset: Offset(attackOffsetX, 0),
                child: Transform.scale(
                  scaleX: flipX ? -1.0 : 1.0,
                  scaleY: 1.0,
                  alignment: Alignment.center,
                  child: _buildCharacterBody(
                    cycleT: cycleT,
                    attackT: attackT,
                    pulseT: pulseT,
                    teamColor: teamColor,
                  ),
                ),
              ),
              // Team-color crown gem badge so matching styles stay distinguishable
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
