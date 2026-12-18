import 'dart:async';
import 'dart:math' as math;

import 'package:ludo_game/logic/board_coordinates.dart';
import 'package:ludo_game/models/token.dart';
import 'package:material_ui/material_ui.dart';

enum _TrackHeading {
  right,
  down,
  left,
  up,
}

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
    duration: const Duration(milliseconds: 300),
  );

  late final AnimationController _turnController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 160),
    value: 1.0,
  );

  late final AnimationController _attackController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 820),
  );

  late final AnimationController _pulseController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
  );

  Timer? _stopLocomotionTimer;
  bool _isStepping = false;
  late _TrackHeading _heading;
  double _currentBankAngle = 0.0;
  double _targetBankAngle = 0.0;
  double _fromBankAngle = 0.0;

  @override
  void initState() {
    super.initState();
    _heading = _defaultHeadingForColor(widget.color);
    _updateHeadingFromStep(widget.stepIndex, animate: false);
    if (widget.isMovable) {
      _pulseController.repeat(reverse: true);
    }
  }

  _TrackHeading _defaultHeadingForColor(LudoColor color) {
    switch (color) {
      case LudoColor.red:
        return _TrackHeading.right;
      case LudoColor.green:
        return _TrackHeading.down;
      case LudoColor.yellow:
        return _TrackHeading.left;
      case LudoColor.blue:
        return _TrackHeading.up;
    }
  }

  _TrackHeading _headingBetweenSteps(int fromStep, int toStep) {
    final (r1, c1) = BoardCoordinates.gridPositionForToken(
      LudoToken(color: widget.color, id: 0, stepIndex: fromStep),
    );
    final (r2, c2) = BoardCoordinates.gridPositionForToken(
      LudoToken(color: widget.color, id: 0, stepIndex: toStep),
    );
    final int dr = r2 - r1;
    final int dc = c2 - c1;

    if (dc.abs() >= dr.abs()) {
      if (dc > 0) return _TrackHeading.right;
      if (dc < 0) return _TrackHeading.left;
    }
    if (dr > 0) return _TrackHeading.down;
    if (dr < 0) return _TrackHeading.up;
    return _heading;
  }

  double _bankAngleForHeading(_TrackHeading h) {
    final bool isMechOrDragon = widget.archetype == TokenArchetype.robot ||
        widget.archetype == TokenArchetype.dragon;
    final double turnMag = isMechOrDragon ? 0.68 : 0.58;
    switch (h) {
      case _TrackHeading.right:
      case _TrackHeading.left:
        return 0.0;
      case _TrackHeading.up:
        return -turnMag;
      case _TrackHeading.down:
        return turnMag;
    }
  }

  void _updateHeadingFromStep(int step, {int? prevStep, bool animate = true}) {
    _TrackHeading nextHeading;
    if (step < 0) {
      nextHeading = _defaultHeadingForColor(widget.color);
    } else if (prevStep != null && prevStep >= 0 && prevStep != step) {
      nextHeading = _headingBetweenSteps(prevStep, step);
    } else if (step < 56) {
      nextHeading = _headingBetweenSteps(step, step + 1);
    } else {
      nextHeading = _defaultHeadingForColor(widget.color);
    }

    if (nextHeading != _heading || !animate) {
      _heading = nextHeading;
      _fromBankAngle = _currentBankAngle;
      _targetBankAngle = _bankAngleForHeading(nextHeading);
      if (animate) {
        _turnController.forward(from: 0.0);
      } else {
        _currentBankAngle = _targetBankAngle;
        _turnController.value = 1.0;
      }
    }
  }

  @override
  void didUpdateWidget(covariant TokenFigurine oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.stepIndex != oldWidget.stepIndex) {
      _updateHeadingFromStep(
        widget.stepIndex,
        prevStep: oldWidget.stepIndex,
        animate: true,
      );

      if (widget.stepIndex >= 0) {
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
    _turnController.dispose();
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

  /// Contralateral forward-running rig: opposite arm and leg drive together!
  Widget _buildForwardRunnerRig({
    required String leftLegAsset,
    required String rightLegAsset,
    String? leftArmAsset,
    String? rightArmAsset,
    required String torsoAsset,
    required String fallbackAsset,
    required Alignment leftPivot,
    required Alignment rightPivot,
    Alignment leftArmPivot = const Alignment(-0.34, -0.20),
    Alignment rightArmPivot = const Alignment(0.34, -0.20),
    required Alignment torsoPivot,
    required double cycleT,
    required double attackT,
    required double pulseT,
    required Color teamColor,
    double strideLiftFactor = 0.11,
    double armSwingRad = 0.42,
    double armTwistFactor = 0.08,
    double attackLean = 0.24,
    bool isMech = false,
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
    double armLAngle = 0.0;
    double armRAngle = 0.0;
    Offset armLOffset = Offset.zero;
    Offset armROffset = Offset.zero;
    double torsoBobY = 0.0;
    double torsoTwist = 0.0;
    double torsoScale = 1.0;
    double stompPulse = 0.0;

    if (_isStepping) {
      final double phase = cycleT * math.pi * 2;
      final double raw = math.sin(phase);
      leftLift = math.max(0.0, raw);
      rightLift = math.max(0.0, -raw);

      leftScaleY = 1.0 - 0.22 * leftLift;
      leftScaleX = 1.0 + 0.09 * leftLift;
      rightScaleY = 1.0 - 0.22 * rightLift;
      rightScaleX = 1.0 + 0.09 * rightLift;

      leftAngle = 0.05 * leftLift;
      rightAngle = -0.05 * rightLift;

      // Opposite arm pumps up/forward as the opposite leg drives!
      armLAngle = armSwingRad * raw;
      armRAngle = armSwingRad * raw;
      armLOffset = Offset(0, -widget.size * 0.065 * rightLift);
      armROffset = Offset(0, -widget.size * 0.065 * leftLift);

      torsoBobY = -widget.size * 0.06 * math.sin(phase * 2).abs();
      torsoTwist = armTwistFactor * raw;
      torsoScale = 1.0 + 0.04 * math.sin(phase * 2).abs();
      stompPulse = math.pow(math.cos(phase).abs(), 4).toDouble();
    } else if (isAttacking) {
      final double strike = math.sin(attackT * math.pi * 2);
      torsoTwist = attackLean * strike;
      torsoScale = 1.0 + 0.14 * math.sin(attackT * math.pi);
      torsoBobY = -widget.size * 0.06 * math.sin(attackT * math.pi).abs();
      armLAngle = -0.58 * strike;
      armRAngle = 0.58 * strike;
    } else if (widget.isMovable) {
      torsoBobY = widget.size * 0.02 * pulseT;
      torsoScale = 1.0 + 0.04 * pulseT;
      armLAngle = -0.10 * pulseT;
      armRAngle = 0.10 * pulseT;
    }

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        // Mech boot-stomp plasma ring + jetpack thruster exhaust
        if (isMech && _isStepping) ...[
          Positioned(
            bottom: -widget.size * 0.02,
            child: IgnorePointer(
              child: Opacity(
                opacity: (0.65 * stompPulse).clamp(0.0, 0.7),
                child: Container(
                  width: widget.size * (0.45 + 0.25 * (1 - stompPulse)),
                  height: widget.size * 0.16,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: const Color(0xFF38BDF8),
                      width: 2.0,
                    ),
                    boxShadow: const [
                      BoxShadow(color: Color(0xFF38BDF8), blurRadius: 8),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: widget.size * 0.34,
            left: widget.size * 0.02,
            child: IgnorePointer(
              child: Container(
                width: widget.size * 0.22,
                height: widget.size * 0.14,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: const LinearGradient(
                    colors: [Color(0xFFE0F2FE), Color(0xFF0EA5E9)],
                  ),
                  boxShadow: const [
                    BoxShadow(color: Color(0xFF38BDF8), blurRadius: 10),
                  ],
                ),
              ),
            ),
          ),
        ],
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
        if (leftArmAsset != null)
          _buildArticulatedPart(
            assetPath: leftArmAsset,
            fallbackPath: fallbackAsset,
            size: widget.size,
            pivot: leftArmPivot,
            angle: armLAngle,
            offset: armLOffset + Offset(0, torsoBobY),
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
        if (rightArmAsset != null)
          _buildArticulatedPart(
            assetPath: rightArmAsset,
            fallbackPath: fallbackAsset,
            size: widget.size,
            pivot: rightArmPivot,
            angle: armRAngle,
            offset: armROffset + Offset(0, torsoBobY),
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
          leftArmAsset: 'assets/tokens/parts/runner_arm_l.png',
          rightArmAsset: 'assets/tokens/parts/runner_arm_r.png',
          torsoAsset: 'assets/tokens/parts/runner_torso.png',
          fallbackAsset: widget.archetype.assetPath!,
          leftPivot: const Alignment(-0.19, 0.25),
          rightPivot: const Alignment(0.20, 0.25),
          leftArmPivot: const Alignment(-0.33, -0.20),
          rightArmPivot: const Alignment(0.36, -0.18),
          torsoPivot: const Alignment(0.0, 0.25),
          cycleT: cycleT,
          attackT: attackT,
          pulseT: pulseT,
          teamColor: teamColor,
          strideLiftFactor: 0.12,
          armSwingRad: 0.44,
          armTwistFactor: 0.08,
          attackLean: 0.28,
        );

      case TokenArchetype.robot:
        return _buildForwardRunnerRig(
          leftLegAsset: 'assets/tokens/parts/robot_leg_l.png',
          rightLegAsset: 'assets/tokens/parts/robot_leg_r.png',
          leftArmAsset: 'assets/tokens/parts/robot_arm_l.png',
          rightArmAsset: 'assets/tokens/parts/robot_arm_r.png',
          torsoAsset: 'assets/tokens/parts/robot_torso.png',
          fallbackAsset: widget.archetype.assetPath!,
          leftPivot: const Alignment(-0.19, 0.17),
          rightPivot: const Alignment(0.20, 0.17),
          leftArmPivot: const Alignment(-0.36, -0.34),
          rightArmPivot: const Alignment(0.36, -0.34),
          torsoPivot: const Alignment(0.0, 0.15),
          cycleT: cycleT,
          attackT: attackT,
          pulseT: pulseT,
          teamColor: teamColor,
          strideLiftFactor: 0.125,
          armSwingRad: 0.46,
          armTwistFactor: 0.09,
          attackLean: -0.12,
          isMech: true,
        );

      case TokenArchetype.brawler:
        return _buildForwardRunnerRig(
          leftLegAsset: 'assets/tokens/parts/brawler_leg_l.png',
          rightLegAsset: 'assets/tokens/parts/brawler_leg_r.png',
          rightArmAsset: 'assets/tokens/parts/brawler_arm_r.png',
          torsoAsset: 'assets/tokens/parts/brawler_torso.png',
          fallbackAsset: widget.archetype.assetPath!,
          leftPivot: const Alignment(-0.16, 0.42),
          rightPivot: const Alignment(0.18, 0.42),
          rightArmPivot: const Alignment(0.35, -0.16),
          torsoPivot: const Alignment(0.0, 0.35),
          cycleT: cycleT,
          attackT: attackT,
          pulseT: pulseT,
          teamColor: teamColor,
          strideLiftFactor: 0.11,
          armSwingRad: 0.46,
          armTwistFactor: 0.09,
          attackLean: 0.30,
        );

      case TokenArchetype.starfish:
        return _buildForwardRunnerRig(
          leftLegAsset: 'assets/tokens/parts/starfish_leg_l.png',
          rightLegAsset: 'assets/tokens/parts/starfish_leg_r.png',
          leftArmAsset: 'assets/tokens/parts/starfish_arm_l.png',
          rightArmAsset: 'assets/tokens/parts/starfish_arm_r.png',
          torsoAsset: 'assets/tokens/parts/starfish_torso.png',
          fallbackAsset: widget.archetype.assetPath!,
          leftPivot: const Alignment(-0.22, 0.40),
          rightPivot: const Alignment(0.22, 0.40),
          leftArmPivot: const Alignment(-0.42, -0.08),
          rightArmPivot: const Alignment(0.42, -0.08),
          torsoPivot: const Alignment(0.0, 0.30),
          cycleT: cycleT,
          attackT: attackT,
          pulseT: pulseT,
          teamColor: teamColor,
          strideLiftFactor: 0.105,
          armSwingRad: 0.42,
          armTwistFactor: 0.09,
          attackLean: 0.25,
        );

      case TokenArchetype.headless:
        double frontAngle = 0.0;
        double hindAngle = 0.0;
        double bodyBobY = 0.0;
        double bodyTilt = 0.0;

        if (_isStepping) {
          final double phase = cycleT * math.pi * 2;
          frontAngle = -0.32 * math.sin(phase);
          hindAngle = 0.30 * math.sin(phase);
          bodyBobY = -widget.size * 0.08 * math.sin(phase).abs();
          bodyTilt = 0.09 * math.cos(phase);
        } else if (isAttacking) {
          final double rear = math.sin(attackT * math.pi);
          frontAngle = -0.38 * rear;
          bodyTilt = -0.20 * rear;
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
        double floatY = 0.0;
        double cloakTilt = 0.0;
        double scytheAngle = 0.0;

        if (_isStepping) {
          final double phase = cycleT * math.pi * 2;
          floatY = -widget.size * (0.06 + 0.04 * math.sin(phase));
          cloakTilt = 0.09;
          scytheAngle = -0.18 * math.sin(phase);
        } else if (isAttacking) {
          final double cleave = math.sin(attackT * math.pi * 1.5);
          scytheAngle = 0.72 * cleave;
          cloakTilt = 0.18 * cleave;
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
        // Dramatic airborne wing-flapping flight (power downstroke lifts dragon!)
        double flap = 0.0; // +1 = wings raised high; -1 = power downstroke
        double bodyBobY = 0.0;
        double bodyTilt = 0.0;

        if (_isStepping) {
          final double phase = cycleT * math.pi * 2;
          flap = math.sin(phase);
          bodyBobY = -widget.size * (0.16 + 0.11 * (-flap));
          bodyTilt = 0.12 + 0.08 * flap;
        } else if (isAttacking) {
          flap = math.sin(attackT * math.pi * 4);
          bodyTilt = attackT < 0.3 ? -0.22 : 0.22 * math.sin(attackT * math.pi);
          bodyBobY = -widget.size * 0.18 * math.sin(attackT * math.pi);
        } else if (widget.isMovable) {
          flap = math.sin(pulseT * math.pi);
          bodyBobY = -widget.size * (0.06 + 0.08 * (1.0 - flap));
        }

        // Dramatic 3D sweep: wings fold tall on upstroke, flatten wide on downstroke
        final double leftWingAngle = 0.64 * flap;
        final double rightWingAngle = -0.64 * flap;
        final double wingScaleY = (0.88 + 0.34 * flap).clamp(0.45, 1.25);
        final double wingScaleX = (1.04 - 0.16 * flap).clamp(0.84, 1.22);

        return Transform.translate(
          offset: Offset(0, bodyBobY),
          child: Transform.rotate(
            angle: bodyTilt,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                if (_isStepping)
                  Positioned(
                    bottom: -widget.size * 0.10,
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: (0.45 + 0.35 * (-flap).clamp(0.0, 1.0)),
                        child: Container(
                          width: widget.size * 0.64,
                          height: widget.size * 0.14,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            color: const Color(0xFFFF7043).withValues(alpha: 0.35),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0xFFFF9800),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                _buildArticulatedPart(
                  assetPath: 'assets/tokens/parts/dragon_wing_l.png',
                  fallbackPath: widget.archetype.assetPath!,
                  size: widget.size,
                  pivot: const Alignment(-0.24, -0.15),
                  angle: leftWingAngle,
                  scaleX: wingScaleX,
                  scaleY: wingScaleY,
                  offset: Offset(0, -widget.size * 0.04 * flap),
                  teamColor: teamColor,
                  isMovable: widget.isMovable,
                  pulseT: pulseT,
                ),
                _buildArticulatedPart(
                  assetPath: 'assets/tokens/parts/dragon_wing_r.png',
                  fallbackPath: widget.archetype.assetPath!,
                  size: widget.size,
                  pivot: const Alignment(0.29, -0.16),
                  angle: rightWingAngle,
                  scaleX: wingScaleX,
                  scaleY: wingScaleY,
                  offset: Offset(0, -widget.size * 0.04 * flap),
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
        _turnController,
        _attackController,
        _pulseController,
      ]),
      builder: (context, child) {
        final double cycleT = _locomotionController.value;
        final double turnT = Curves.easeOutCubic.transform(_turnController.value);
        _currentBankAngle =
            _fromBankAngle + (_targetBankAngle - _fromBankAngle) * turnT;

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
        final bool flipX = _heading == _TrackHeading.left;
        final double dirX = _heading == _TrackHeading.left
            ? -1.0
            : (_heading == _TrackHeading.right ? 1.0 : 0.0);
        final double dirY = _heading == _TrackHeading.up
            ? -1.0
            : (_heading == _TrackHeading.down ? 1.0 : 0.0);

        final double leanScale =
            widget.archetype == TokenArchetype.robot ? 0.20 : 0.14;
        final double sprintLeanZ = _isStepping
            ? (dirX * leanScale + _currentBankAngle)
            : _currentBankAngle * 0.60;
        final double perspectivePitchX =
            _heading == _TrackHeading.up ? 0.34 : (_heading == _TrackHeading.down ? -0.18 : 0.0);
        final double depthScale =
            _heading == _TrackHeading.up ? 0.93 : (_heading == _TrackHeading.down ? 1.04 : 1.0);

        double attackOffsetX = 0.0;
        double attackOffsetY = 0.0;
        if (isAttacking &&
            (widget.archetype == TokenArchetype.runner ||
                widget.archetype == TokenArchetype.dragon ||
                widget.archetype == TokenArchetype.headless ||
                widget.archetype == TokenArchetype.brawler)) {
          final double wave = math.sin(attackT * math.pi * 2);
          attackOffsetX = widget.size * 0.14 * dirX * wave;
          attackOffsetY = widget.size * 0.14 * dirY * wave;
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
              // Directional motion trail streaming behind the token along the track
              if (_isStepping && widget.stepIndex >= 0)
                Positioned(
                  left: widget.size * (0.5 - dirX * 0.42) - widget.size * 0.14,
                  top: widget.size * (0.55 - dirY * 0.42) - widget.size * 0.06,
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: (0.75 * (1.0 - (cycleT * 2 % 1.0))).clamp(0.15, 0.75),
                      child: Transform.rotate(
                        angle: math.atan2(dirY, dirX),
                        child: Container(
                          width: widget.size * 0.28,
                          height: widget.size * 0.10,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            color: teamColor.withValues(alpha: 0.72),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.white.withValues(alpha: 0.55),
                                blurRadius: 4,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              Transform.translate(
                offset: Offset(attackOffsetX, attackOffsetY),
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.0012)
                    ..rotateX(perspectivePitchX)
                    ..rotateZ(sprintLeanZ)
                    ..scaleByDouble(
                      (flipX ? -1.0 : 1.0) * depthScale,
                      depthScale,
                      1.0,
                      1.0,
                    ),
                  child: _buildCharacterBody(
                    cycleT: cycleT,
                    attackT: attackT,
                    pulseT: pulseT,
                    teamColor: teamColor,
                  ),
                ),
              ),
              // Forward heading chevron on track
              if (widget.stepIndex >= 0 && widget.stepIndex < 56)
                Positioned(
                  left: widget.size * (0.5 + dirX * 0.44) - 5,
                  top: widget.size * (0.5 + dirY * 0.44) - 5,
                  child: IgnorePointer(
                    child: Transform.rotate(
                      angle: math.atan2(dirY, dirX),
                      child: Icon(
                        Icons.play_arrow_rounded,
                        size: 11,
                        color: widget.isMovable
                            ? const Color(0xFFFDE047)
                            : Colors.white.withValues(alpha: 0.85),
                        shadows: const [
                          Shadow(color: Colors.black87, blurRadius: 3),
                        ],
                      ),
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
