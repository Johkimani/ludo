import 'dart:async';
import 'dart:math' as math;

import 'package:ludo_game/logic/board_coordinates.dart';
import 'package:ludo_game/models/token.dart';
import 'package:material_ui/material_ui.dart';

enum _TrackHeading { right, down, left, up }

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
  /// Every style moves with its own gait tempo: a heavy mech march, an
  /// agile ninja sprint, a slow spectral drift, a wing-beat cycle...
  static Duration _locomotionDurationFor(TokenArchetype archetype) {
    switch (archetype) {
      case TokenArchetype.runner:
        return const Duration(milliseconds: 230);
      case TokenArchetype.robot:
        return const Duration(milliseconds: 310);
      case TokenArchetype.brawler:
        return const Duration(milliseconds: 265);
      case TokenArchetype.headless:
        return const Duration(milliseconds: 195);
      case TokenArchetype.reaper:
        return const Duration(milliseconds: 520);
      case TokenArchetype.dragon:
        return const Duration(milliseconds: 420);
      case TokenArchetype.classic:
      case TokenArchetype.ufo:
      case TokenArchetype.starfish:
        return const Duration(milliseconds: 300);
    }
  }

  late final AnimationController _locomotionController = AnimationController(
    vsync: this,
    duration: _locomotionDurationFor(widget.archetype),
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

  late final AnimationController _homeController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  Timer? _stopLocomotionTimer;
  bool _isStepping = false;
  bool _isRepeating = false;
  late _TrackHeading _heading;

  /// +1 = the token is rounding a clockwise corner, -1 = counter-clockwise.
  /// Drives the "lean into the turn" banking while the corner is animated.
  int _turnSign = 0;

  /// Track orientation for side-view art: rotate the figurine along the path
  /// and mirror leftward travel so the head never points at the floor.
  /// Front-facing art uses the eased pitch/depth values below instead.
  double _fromTheta = 0.0;
  double _targetTheta = 0.0;
  double _currentTheta = 0.0;
  double _fromFlip = 0.0;
  double _targetFlip = 0.0;
  double _currentFlip = 0.0;
  double _fromPerspectivePitch = 0.0;
  double _targetPerspectivePitch = 0.0;
  double _currentPerspectivePitch = 0.0;
  double _fromPerspectiveYaw = 0.0;
  double _targetPerspectiveYaw = 0.0;
  double _currentPerspectiveYaw = 0.0;
  double _fromDepthScale = 1.0;
  double _targetDepthScale = 1.0;
  double _currentDepthScale = 1.0;

  @override
  void initState() {
    super.initState();
    _heading = _defaultHeadingForColor(widget.color);
    _updateHeadingFromStep(widget.stepIndex, animate: false);
    if (widget.isMovable) {
      _pulseController.repeat(reverse: true);
    }
    if (widget.stepIndex >= 56) {
      _homeController.repeat();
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

  String? get _backAssetPath {
    switch (widget.archetype) {
      case TokenArchetype.runner:
        return 'assets/tokens/back/runner_back.png';
      case TokenArchetype.robot:
        return 'assets/tokens/back/robot_back.png';
      case TokenArchetype.reaper:
        return 'assets/tokens/back/reaper_back.png';
      case TokenArchetype.brawler:
        return 'assets/tokens/back/brawler_back.png';
      case TokenArchetype.dragon:
        return 'assets/tokens/back/dragon_back.png';
      case TokenArchetype.headless:
        return 'assets/tokens/back/headless_back.png';
      case TokenArchetype.starfish:
        return 'assets/tokens/back/starfish_back.png';
      case TokenArchetype.classic:
      case TokenArchetype.ufo:
        return null;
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

  /// Angle the sprite is rotated to look like it travels along the track.
  /// Up rotates counter-clockwise (negative angle) so the sprite's head/body
  /// lean into the upward direction, mirroring down's clockwise rotation.
  double _headingThetaFor(_TrackHeading h) {
    switch (h) {
      case _TrackHeading.right:
      case _TrackHeading.left:
        return 0.0;
      case _TrackHeading.down:
        return math.pi / 2;
      case _TrackHeading.up:
        return -math.pi / 2;
    }
  }

  /// 1 = pivoted horizontally: for leftward travel on side-view art.
  double _headingFlipFor(_TrackHeading h) {
    if (h == _TrackHeading.left) return 1.0;
    return 0.0;
  }

  double _headingPitchFor(_TrackHeading h) {
    // With Flutter's perspective entry (3, 2) = +0.0015, negative rotateX
    // pushes the top (head) away into the screen for a true forward lean when
    // traveling up; positive rotateX brings the top toward the camera when
    // traveling down.
    switch (h) {
      case _TrackHeading.up:
        return _backAssetPath != null ? -0.18 : -0.34;
      case _TrackHeading.down:
        return 0.16;
      case _TrackHeading.right:
      case _TrackHeading.left:
        return 0.0;
    }
  }

  double _headingDepthScaleFor(_TrackHeading h) {
    if (widget.archetype == TokenArchetype.brawler) return 1.0;
    switch (h) {
      case _TrackHeading.up:
        return 0.90;
      case _TrackHeading.down:
        return 1.08;
      case _TrackHeading.right:
      case _TrackHeading.left:
        return 1.0;
    }
  }

  double _headingYawFor(_TrackHeading h) {
    final double yawAmount = _frontFacingYawAmount;
    switch (h) {
      case _TrackHeading.right:
        return yawAmount;
      case _TrackHeading.left:
        return -yawAmount;
      case _TrackHeading.up:
      case _TrackHeading.down:
        return 0.0;
    }
  }

  /// Sign of the corner currently being rounded (+1 clockwise, -1 else).
  int _turnSignBetween(_TrackHeading from, _TrackHeading to) {
    const List<_TrackHeading> order = [
      _TrackHeading.right,
      _TrackHeading.down,
      _TrackHeading.left,
      _TrackHeading.up,
    ];
    final int a = order.indexOf(from);
    final int b = order.indexOf(to);
    if (a < 0 || b < 0 || a == b) return 0;
    final int diff = (b - a) % order.length;
    if (diff == 1) return 1;
    if (diff == order.length - 1) return -1;
    return 0;
  }

  /// A runner leans forward in the direction of travel. For the side-view
  /// sprites that is a world-space tilt: + for right/down, - for left/up.
  double get _forwardLeanSign {
    switch (_heading) {
      case _TrackHeading.right:
      case _TrackHeading.down:
        return 1.0;
      case _TrackHeading.left:
      case _TrackHeading.up:
        return -1.0;
    }
  }

  double get _forwardLeanAmount {
    switch (widget.archetype) {
      case TokenArchetype.runner:
        return 0.13;
      case TokenArchetype.brawler:
        return 0.12;
      case TokenArchetype.headless:
        return 0.12;
      case TokenArchetype.robot:
        return 0.10;
      case TokenArchetype.dragon:
        return 0.07;
      case TokenArchetype.reaper:
        return 0.05;
      case TokenArchetype.classic:
      case TokenArchetype.ufo:
      case TokenArchetype.starfish:
        return 0.0;
    }
  }

  double get _turnBankAmount {
    switch (widget.archetype) {
      case TokenArchetype.runner:
        return 0.17;
      case TokenArchetype.brawler:
        return 0.16;
      case TokenArchetype.headless:
        return 0.15;
      case TokenArchetype.robot:
        return 0.13;
      case TokenArchetype.dragon:
        return 0.14;
      case TokenArchetype.reaper:
        return 0.09;
      case TokenArchetype.classic:
      case TokenArchetype.ufo:
      case TokenArchetype.starfish:
        return 0.0;
    }
  }

  /// Every character stays upright on vertical tracks using perspective pitch
  /// and dedicated back-view sprites — none rotate 90° sideways.
  bool get _followsTrackHeading => false;

  /// Upright art uses eased perspective pitch for vertical travel and yaw/lean
  /// for horizontal travel.
  bool get _usesFrontFacingHeading =>
      widget.archetype == TokenArchetype.runner ||
      widget.archetype == TokenArchetype.robot ||
      widget.archetype == TokenArchetype.reaper ||
      widget.archetype == TokenArchetype.brawler ||
      widget.archetype == TokenArchetype.dragon ||
      widget.archetype == TokenArchetype.headless ||
      widget.archetype == TokenArchetype.starfish;

  double get _frontFacingYawAmount => _usesFrontFacingHeading ? 0.56 : 0.0;

  double get _frontFacingLeanAmount {
    switch (widget.archetype) {
      case TokenArchetype.robot:
        return 0.20;
      case TokenArchetype.reaper:
        return 0.16;
      case TokenArchetype.brawler:
        return 0.20;
      case TokenArchetype.runner:
        return 0.20;
      case TokenArchetype.headless:
      case TokenArchetype.dragon:
      case TokenArchetype.classic:
      case TokenArchetype.ufo:
      case TokenArchetype.starfish:
        return 0.0;
    }
  }

  static bool _isDiagonalStep(int fromStep, int toStep, LudoColor color) {
    final (r1, c1) = BoardCoordinates.gridPositionForToken(
      LudoToken(color: color, id: 0, stepIndex: fromStep),
    );
    final (r2, c2) = BoardCoordinates.gridPositionForToken(
      LudoToken(color: color, id: 0, stepIndex: toStep),
    );
    final int dr = (r2 - r1).abs();
    final int dc = (c2 - c1).abs();
    return dr == 1 && dc == 1;
  }

  void _updateHeadingFromStep(int step, {int? prevStep, bool animate = true}) {
    _TrackHeading nextHeading;
    if (step < 0) {
      nextHeading = _defaultHeadingForColor(widget.color);
    } else if (prevStep != null && prevStep >= 0 && prevStep != step) {
      // Corner-cut steps move diagonally: face the exit of the corner right
      // away instead of waiting for the next cell, so the turn reads on time.
      if (step < 55 && _isDiagonalStep(prevStep, step, widget.color)) {
        nextHeading = _headingBetweenSteps(step, step + 1);
      } else {
        nextHeading = _headingBetweenSteps(prevStep, step);
      }
    } else if (step < 56) {
      nextHeading = _headingBetweenSteps(step, step + 1);
    } else {
      nextHeading = _defaultHeadingForColor(widget.color);
    }

    if (nextHeading != _heading || !animate) {
      _turnSign = animate ? _turnSignBetween(_heading, nextHeading) : 0;
      _heading = nextHeading;
      _fromTheta = _currentTheta;
      _targetTheta = _headingThetaFor(nextHeading);
      _fromFlip = _currentFlip;
      _targetFlip = _headingFlipFor(nextHeading);
      _fromPerspectivePitch = _currentPerspectivePitch;
      _targetPerspectivePitch = _headingPitchFor(nextHeading);
      _fromPerspectiveYaw = _currentPerspectiveYaw;
      _targetPerspectiveYaw = _headingYawFor(nextHeading);
      _fromDepthScale = _currentDepthScale;
      _targetDepthScale = _headingDepthScaleFor(nextHeading);
      if (animate) {
        _turnController.forward(from: 0.0);
      } else {
        _currentTheta = _targetTheta;
        _currentFlip = _targetFlip;
        _currentPerspectivePitch = _targetPerspectivePitch;
        _currentPerspectiveYaw = _targetPerspectiveYaw;
        _currentDepthScale = _targetDepthScale;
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

      if (widget.stepIndex >= 0 && widget.stepIndex < 56) {
        _startLocomotion();
        _stopLocomotionTimer?.cancel();
        _stopLocomotionTimer = Timer(const Duration(milliseconds: 130), () {
          if (!mounted) return;
          _settleLocomotion();
        });
      }

      if (widget.stepIndex >= 56 && !_homeController.isAnimating) {
        _stopLocomotionTimer?.cancel();
        _isStepping = false;
        _isRepeating = false;
        _locomotionController.stop();
        _homeController.repeat();
      } else if (widget.stepIndex < 56 && _homeController.isAnimating) {
        _homeController.stop();
        _homeController.reset();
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

  /// Starts (or resumes) the gait cycle as soon as the token changes cell.
  void _startLocomotion() {
    _isStepping = true;
    if (!_isRepeating) {
      _isRepeating = true;
      _locomotionController.repeat();
    }
  }

  /// Lets the figurine finish its current stride before standing still,
  /// instead of snapping the limbs back to the rest pose mid-cycle.
  void _settleLocomotion() {
    if (!_isStepping) return;
    _isRepeating = false;
    final double value = _locomotionController.value;
    final double target = value < 0.5 ? 0.0 : 1.0;
    _locomotionController.stop();
    _locomotionController
        .animateTo(
          target,
          duration: const Duration(milliseconds: 170),
          curve: Curves.easeOutSine,
        )
        .whenComplete(() {
          if (!mounted || _isRepeating) return;
          _isStepping = false;
        });
  }

  @override
  void dispose() {
    _stopLocomotionTimer?.cancel();
    _locomotionController.dispose();
    _turnController.dispose();
    _attackController.dispose();
    _pulseController.dispose();
    _homeController.dispose();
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
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, _, _) => Image.asset(
            fallbackPath,
            width: size,
            height: size,
            fit: BoxFit.contain,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => _ClassicPawn(
              color: teamColor,
              size: size * 0.9,
              isMovable: isMovable,
              pulseT: pulseT,
            ),
          ),
        ),
      ),
    );
  }

  /// Screen-space lift for the styles that leave the ground. It is applied
  /// outside the heading rotation, so "up" always means up on the board no
  /// matter which way the figurine happens to be facing. Keep in sync with
  /// the hover/glide poses inside [_buildCharacterBody].
  double _airLiftY(double cycleT, double attackT, double pulseT) {
    switch (widget.archetype) {
      case TokenArchetype.dragon:
        if (_isStepping) {
          final double flap = math.sin(cycleT * math.pi * 2);
          return -widget.size * (0.32 + 0.09 * (-flap));
        }
        if (attackT > 0 && attackT < 1) {
          return -widget.size * 0.20 * math.sin(attackT * math.pi);
        }
        if (widget.isMovable) {
          return -widget.size * 0.012 * pulseT;
        }
        return 0.0;
      case TokenArchetype.reaper:
        if (_isStepping) {
          return -widget.size * (0.16 + 0.05 * math.sin(cycleT * math.pi * 2));
        }
        if (attackT > 0 && attackT < 1) {
          return -widget.size * 0.10 * math.sin(attackT * math.pi);
        }
        if (widget.isMovable) {
          return -widget.size * 0.07 * pulseT;
        }
        return 0.0;
      case TokenArchetype.classic:
      case TokenArchetype.runner:
      case TokenArchetype.robot:
      case TokenArchetype.ufo:
      case TokenArchetype.headless:
      case TokenArchetype.brawler:
      case TokenArchetype.starfish:
        return 0.0;
    }
  }

  /// Ground-aligned effects (a mech stomp ring) must not rotate with the
  /// figurine, so they are drawn outside the heading matrix while still riding
  /// the token's world-space lift.
  Widget? _screenAlignedFx({required double cycleT}) {
    switch (widget.archetype) {
      case TokenArchetype.robot:
        if (!_isStepping) return null;
        final double stomp = math
            .pow(math.sin(cycleT * math.pi * 2).abs(), 8)
            .toDouble();
        return Positioned(
          bottom: -widget.size * 0.02,
          child: IgnorePointer(
            child: Opacity(
              opacity: (0.65 * stomp).clamp(0.0, 0.7),
              child: Container(
                width: widget.size * (0.45 + 0.25 * (1 - stomp)),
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
        );
      case TokenArchetype.dragon:
      case TokenArchetype.classic:
      case TokenArchetype.runner:
      case TokenArchetype.ufo:
      case TokenArchetype.headless:
      case TokenArchetype.reaper:
      case TokenArchetype.brawler:
      case TokenArchetype.starfish:
        return null;
    }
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
    double strideSwing = 0.58,
    double bobAmp = 0.05,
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

    if (_isStepping) {
      final double phase = cycleT * math.pi * 2;
      final double swing = math.sin(phase);

      // Hip-driven stride: the leading leg swings through to the plant, the
      // trailing leg pushes off. Positive angle = foot dragged backwards.
      leftAngle = -strideSwing * swing;
      rightAngle = strideSwing * swing;

      // A foot is only on the ground around the middle of its own half-cycle,
      // so the other leg stays tucked up while it recovers through the air.
      leftLift = math.max(0.0, math.cos(phase));
      rightLift = math.max(0.0, -math.cos(phase));

      leftScaleY = 1.0 - 0.18 * leftLift;
      leftScaleX = 1.0 + 0.06 * leftLift;
      rightScaleY = 1.0 - 0.18 * rightLift;
      rightScaleX = 1.0 + 0.06 * rightLift;

      // Contralateral arm drive: each arm swings opposite its own leg, so the
      // left arm is forward exactly when the right leg is.
      armLAngle = armSwingRad * swing;
      armRAngle = -armSwingRad * swing;
      armLOffset = Offset(
        0,
        -widget.size * (isMech ? 0.08 : 0.05) * math.max(0.0, -swing),
      );
      armROffset = Offset(
        0,
        -widget.size * (isMech ? 0.08 : 0.05) * math.max(0.0, swing),
      );

      // Two body rises per stride: the chest floats over the gathered legs
      // and drops as a foot plants.
      torsoBobY = -widget.size * bobAmp * (0.5 + 0.5 * math.cos(phase * 2));
      torsoTwist = armTwistFactor * swing;
      torsoScale = 1.0 + 0.03 * (0.5 + 0.5 * math.cos(phase * 2));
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
        // Mech jetpack thruster exhaust (rides the body; the boot-stomp ring
        // is drawn screen-aligned by [_screenAlignedFx]).
        if (isMech && _isStepping) ...[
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

  Widget _buildBackViewSprite({
    required String assetPath,
    required double cycleT,
    required double attackT,
    required double pulseT,
    required Color teamColor,
  }) {
    final bool isAttacking = attackT > 0 && attackT < 1;
    final bool isReaper = widget.archetype == TokenArchetype.reaper;
    final bool isMech = widget.archetype == TokenArchetype.robot;
    final bool isDragon = widget.archetype == TokenArchetype.dragon;

    double bobY = 0.0;
    double swayAngle = 0.0;
    double scaleX = 1.0;
    double scaleY = 1.0;

    if (_isStepping) {
      final double phase = cycleT * math.pi * 2;
      final double swing = math.sin(phase);
      final double bounce = 0.5 + 0.5 * math.cos(phase * 2);
      if (isReaper) {
        swayAngle = 0.065 * swing;
        bobY = -widget.size * 0.025 * bounce;
      } else if (isDragon) {
        // Wing-beat pulse from behind: wings stretch wide on downstroke, lift narrow on upstroke
        swayAngle = 0.045 * swing;
        scaleX = 1.0 + 0.10 * (-swing);
        scaleY = 1.0 - 0.06 * (-swing);
      } else {
        // Distinct left-right weight transfer and vertical stride bob from behind
        swayAngle = (isMech ? 0.085 : 0.11) * swing;
        bobY = -widget.size * (isMech ? 0.055 : 0.08) * bounce;
        scaleY = 1.0 + 0.05 * bounce - 0.03 * (1.0 - bounce);
        scaleX = 1.0 - 0.03 * bounce + 0.02 * (1.0 - bounce);
      }
    } else if (isAttacking) {
      final double strike = math.sin(attackT * math.pi);
      bobY = -widget.size * 0.08 * strike;
      swayAngle = 0.18 * math.sin(attackT * math.pi * 2);
      scaleX = 1.0 + 0.14 * strike;
      scaleY = 1.0 + 0.14 * strike;
    } else if (widget.isMovable) {
      bobY = -widget.size * 0.025 * pulseT;
      scaleX = 1.0 + 0.04 * pulseT;
      scaleY = 1.0 + 0.04 * pulseT;
    }

    return Transform.translate(
      offset: Offset(0, bobY),
      child: Transform(
        alignment: Alignment.bottomCenter,
        transform: Matrix4.identity()
          ..rotateZ(swayAngle)
          ..scaleByDouble(scaleX, scaleY, 1.0, 1.0),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Image.asset(
              assetPath,
              width: widget.size,
              height: widget.size,
              fit: BoxFit.contain,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
              frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                if (wasSynchronouslyLoaded || frame != null) {
                  return child;
                }
                // Show the already-loaded front sprite while the rear-view PNG
                // finishes decoding so the token never vanishes to just its dot.
                return Image.asset(
                  widget.archetype.assetPath!,
                  width: widget.size,
                  height: widget.size,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (_, _, _) => _ClassicPawn(
                    color: teamColor,
                    size: widget.size * 0.9,
                    isMovable: widget.isMovable,
                    pulseT: pulseT,
                  ),
                );
              },
              errorBuilder: (_, _, _) => Image.asset(
                widget.archetype.assetPath!,
                width: widget.size,
                height: widget.size,
                fit: BoxFit.contain,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => _ClassicPawn(
                  color: teamColor,
                  size: widget.size * 0.9,
                  isMovable: widget.isMovable,
                  pulseT: pulseT,
                ),
              ),
            ),
            if (isMech && _isStepping)
              Positioned(
                top: widget.size * 0.36,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: (0.65 + 0.3 * math.sin(cycleT * math.pi * 4))
                        .clamp(0.0, 1.0),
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
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCharacterBody({
    required double cycleT,
    required double attackT,
    required double pulseT,
    required Color teamColor,
  }) {
    final bool isAttacking = attackT > 0 && attackT < 1;

    // On upward vertical tracks (Blue's arm & Red's side), show dedicated
    // rear-view artwork so humanoid tokens literally face away/upward.
    final String? backAsset = _backAssetPath;
    if (_heading == _TrackHeading.up && backAsset != null) {
      return _buildBackViewSprite(
        assetPath: backAsset,
        cycleT: cycleT,
        attackT: attackT,
        pulseT: pulseT,
        teamColor: teamColor,
      );
    }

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
          strideSwing: 0.66,
          bobAmp: 0.055,
          armSwingRad: 0.55,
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
          strideLiftFactor: 0.115,
          strideSwing: 0.46,
          bobAmp: 0.04,
          armSwingRad: 0.68,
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
          strideLiftFactor: 0.115,
          strideSwing: 0.46,
          bobAmp: 0.04,
          armSwingRad: 0.68,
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
          strideSwing: 0.52,
          bobAmp: 0.05,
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
          // Transverse gallop: hind legs fire a beat ahead of the front pair
          // while the body pitches and floats over the stride.
          final double phase = cycleT * math.pi * 2;
          frontAngle = -0.36 * math.sin(phase);
          hindAngle = 0.32 * math.sin(phase + 1.1);
          bodyBobY = -widget.size * 0.085 * (0.5 + 0.5 * math.cos(phase * 2));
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
        // Spectral glide: it never touches the ground, just drifts along the
        // track. The height of the glide is applied in world space by
        // [_airLiftY]; only the sway stays in the figurine's own frame.
        double cloakTilt = 0.0;
        double scytheAngle = 0.0;

        if (_isStepping) {
          final double phase = cycleT * math.pi * 2;
          cloakTilt = 0.07 * math.sin(phase);
          scytheAngle = -0.16 * math.sin(phase + 0.6);
        } else if (isAttacking) {
          final double cleave = math.sin(attackT * math.pi * 1.5);
          scytheAngle = 0.72 * cleave;
          cloakTilt = 0.18 * cleave;
        } else if (widget.isMovable) {
          scytheAngle = -0.08 * pulseT;
        }

        return Transform.rotate(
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
        );

      case TokenArchetype.dragon:
        // Fire Drake flies. While it travels it never touches the ground, so
        // there is no leg drive at all - just wing-beat powered flight. The
        // legs are only ever "used" while it stands still. The height of the
        // flight is applied in world space by [_airLiftY].
        double flap = 0.0; // +1 = wings raised high; -1 = power downstroke
        double bodyTilt = 0.0;

        if (_isStepping) {
          final double phase = cycleT * math.pi * 2;
          flap = math.sin(phase);
          // High, level hover: the lift comes from the downstroke, never from
          // a running bob.
          bodyTilt = 0.04 * flap;
        } else if (isAttacking) {
          flap = math.sin(attackT * math.pi * 4);
          bodyTilt = attackT < 0.3 ? -0.22 : 0.22 * math.sin(attackT * math.pi);
        } else if (widget.isMovable) {
          // Grounded: weight on its legs with only a breath of wing.
          flap = 0.16 * math.sin(pulseT * math.pi);
        }

        // Dramatic 3D sweep: wings fold tall on upstroke, flatten wide on downstroke
        final double leftWingAngle = 0.70 * flap;
        final double rightWingAngle = -0.70 * flap;
        final double wingScaleY = (0.86 + 0.38 * flap).clamp(0.45, 1.30);
        final double wingScaleX = (1.06 - 0.18 * flap).clamp(0.84, 1.24);

        return Transform.rotate(
          angle: bodyTilt,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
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
        );

      case TokenArchetype.ufo:
        double hoverY = -widget.size * 0.05;
        double bankTilt = 0.0;
        if (_isStepping) {
          // A smooth anti-gravity glide: subtle continuous bob and no gait-like
          // rocking or trailing streaks.
          final double glide = math.sin(cycleT * math.pi * 2);
          hoverY = -widget.size * (0.15 + 0.025 * glide);
          bankTilt = 0.025 * glide;
        } else if (isAttacking) {
          hoverY = -widget.size * 0.24 * math.sin(attackT * math.pi);
          bankTilt = 0.08 * math.sin(attackT * math.pi * 4);
        } else if (widget.isMovable) {
          hoverY = -widget.size * (0.06 + 0.08 * pulseT);
          bankTilt = 0.035 * (pulseT - 0.5);
        }

        return Transform.translate(
          offset: Offset(0, hoverY),
          child: Transform.rotate(
            angle: bankTilt,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                if (_isStepping)
                  Positioned(
                    bottom: widget.size * 0.12,
                    child: IgnorePointer(
                      child: Container(
                        width: widget.size * 0.44,
                        height: widget.size * 0.14,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          color: const Color(0xFF38BDF8).withValues(alpha: 0.42),
                          boxShadow: const [
                            BoxShadow(color: Color(0xFF38BDF8), blurRadius: 8),
                          ],
                        ),
                      ),
                    ),
                  ),
                Image.asset(
                  widget.archetype.assetPath!,
                  width: widget.size,
                  height: widget.size,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (_, _, _) => _ClassicPawn(
                    color: teamColor,
                    size: widget.size,
                    isMovable: widget.isMovable,
                    pulseT: pulseT,
                  ),
                ),
              ],
            ),
          ),
        );

      case TokenArchetype.classic:
        return _ClassicPawn(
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
        _homeController,
      ]),
      builder: (context, child) {
        final bool isFinishedHome = widget.stepIndex >= 56;
        final double homeT = _homeController.value;
        final double homePhase = homeT * math.pi * 2;
        final double cycleT = _locomotionController.value;
        final double turnT = Curves.easeOutCubic.transform(
          _turnController.value,
        );
        _currentTheta = _fromTheta + (_targetTheta - _fromTheta) * turnT;
        _currentFlip = _fromFlip + (_targetFlip - _fromFlip) * turnT;
        _currentPerspectivePitch =
            _fromPerspectivePitch +
            (_targetPerspectivePitch - _fromPerspectivePitch) * turnT;
        _currentPerspectiveYaw =
            _fromPerspectiveYaw +
            (_targetPerspectiveYaw - _fromPerspectiveYaw) * turnT;
        _currentDepthScale =
            _fromDepthScale + (_targetDepthScale - _fromDepthScale) * turnT;
        // Ease of the current corner, used to bank into the turn.
        final double turnArc = math.sin(math.pi * turnT);

        final double attackT = _attackController.value;
        final double pulseT = _pulseController.value;

        if (isClassic) {
          final double arc = _isStepping
              ? math.sin(cycleT * math.pi * 2).abs()
              : 0.0;
          final double slam = (attackT > 0 && attackT < 1)
              ? math.sin(attackT * math.pi)
              : 0.0;
          final double liftY =
              -widget.size *
              (0.24 * arc +
                  0.20 * slam +
                  (isFinishedHome
                      ? 0.14 * math.sin(homePhase * 2).abs()
                      : 0.0) +
                  (widget.isMovable ? 0.09 * pulseT : 0.0));
          final double sc =
              1.0 +
              0.10 * arc +
              0.20 * slam +
              (isFinishedHome ? 0.06 * math.sin(homePhase * 2).abs() : 0.0) +
              (widget.isMovable ? 0.06 * pulseT : 0.0);

          // The pawn hops in place; its contact shadow stays pinned to the
          // board inside the painter instead of riding along with the hop.
          return SizedBox(
            width: widget.size,
            height: widget.size,
            child: Transform.rotate(
              angle: isFinishedHome ? 0.16 * math.sin(homePhase) : 0.0,
              child: _ClassicPawn(
                color: teamColor,
                size: widget.size,
                isMovable: widget.isMovable,
                pulseT: pulseT,
                lift: liftY,
                scale: sc,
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

        // The figurine faces the way it travels: it rotates onto the track
        // heading, leans forward while it runs and banks into every corner.
        final bool followsTrack = _followsTrackHeading;
        final double runLean = _isStepping
            ? _forwardLeanSign * _forwardLeanAmount
            : 0.0;
        final double turnBank = _turnSign * _turnBankAmount * turnArc;

        Matrix4 bodyTransform = Matrix4.identity()..setEntry(3, 2, 0.0015);
        if (followsTrack) {
          // Rotate cleanly onto the exact track heading so No-Head Ned's nose
          // always points forward (up on vertical upward tracks, down on
          // downward tracks). Use a clean 2D scaleX mirror for leftward travel
          // instead of rotateY so corner turns never invert or collapse.
          final double mirrorX = _heading == _TrackHeading.left ? -1.0 : 1.0;
          bodyTransform
            ..rotateZ(_currentTheta + runLean + turnBank)
            ..scaleByDouble(mirrorX, 1.0, 1.0, 1.0);
        } else if (_usesFrontFacingHeading) {
          // Keep upright characters grounded. Timber Cat's artwork has an
          // inherent left gaze, so mirror on right. No-Head Ned's side-view
          // horse faces right, so mirror on left.
          final double directionLean =
              (_currentPerspectiveYaw / _frontFacingYawAmount) *
                  _frontFacingLeanAmount +
              turnBank;
          final bool mirrorBrawler =
              widget.archetype == TokenArchetype.brawler &&
              _heading == _TrackHeading.right;
          final bool mirrorHeadless =
              widget.archetype == TokenArchetype.headless &&
              _heading == _TrackHeading.left;
          final double facingScale =
              (mirrorBrawler || mirrorHeadless ? -1.0 : 1.0) *
              _currentDepthScale;
          bodyTransform
            ..rotateX(_currentPerspectivePitch)
            ..rotateY(_currentPerspectiveYaw)
            ..rotateZ(directionLean)
            ..scaleByDouble(facingScale, _currentDepthScale, 1.0, 1.0);
        } else {
          // Saucer / reef star: keep the old pseudo-3D hover (mirror for the
          // leftward run, perspective pitch for the vertical headings).
          final double legacyBank = _turnSign * 0.30 * turnArc;
          final double sprintLeanZ = _isStepping
              ? (dirX * 0.14 + legacyBank)
              : legacyBank * 0.60;
          final double perspectivePitchX = _heading == _TrackHeading.up
              ? -0.22
              : (_heading == _TrackHeading.down ? 0.16 : 0.0);
          final double depthScale = _heading == _TrackHeading.up
              ? 0.93
              : (_heading == _TrackHeading.down ? 1.04 : 1.0);
          final bool shouldMirrorX =
              flipX && widget.archetype != TokenArchetype.ufo;
          bodyTransform
            ..rotateX(perspectivePitchX)
            ..rotateZ(sprintLeanZ)
            ..scaleByDouble(
              (shouldMirrorX ? -1.0 : 1.0) * depthScale,
              depthScale,
              1.0,
              1.0,
            );
        }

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

        final Widget bodyLayer = Transform(
          alignment: Alignment.center,
          transform: bodyTransform,
          child: _buildCharacterBody(
            cycleT: cycleT,
            attackT: attackT,
            pulseT: pulseT,
            teamColor: teamColor,
          ),
        );
        final Widget celebratoryBody = isFinishedHome
            ? _applyHomeCelebration(
                bodyLayer,
                homePhase: homePhase,
                archetype: widget.archetype,
              )
            : bodyLayer;
        final Widget? screenFx = _screenAlignedFx(cycleT: cycleT);

        return SizedBox(
          width: widget.size,
          height: widget.size,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              // Highlight glow only when the token is selectable on the current turn
              if (widget.isMovable)
                IgnorePointer(
                  child: Container(
                    width: widget.size * 0.66,
                    height: widget.size * 0.66,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFFDE047).withValues(
                            alpha: 0.50 + 0.28 * pulseT,
                          ),
                          blurRadius: 12,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                  ),
                ),
              Transform.translate(
                offset: Offset(
                  attackOffsetX,
                  attackOffsetY + _airLiftY(cycleT, attackT, pulseT),
                ),
                child: screenFx == null
                    ? celebratoryBody
                    : Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [screenFx, celebratoryBody],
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

  /// Continuous, character-specific victory dance/hover once a token reaches
  /// the home triangle so finished pieces stay lively instead of freezing.
  Widget _applyHomeCelebration(
    Widget child, {
    required double homePhase,
    required TokenArchetype archetype,
  }) {
    final double cycle = (homePhase / (math.pi * 2)) % 1.0;
    double dx = 0.0;
    double dy = 0.0;
    double rot = 0.0;
    double flipY = 0.0;
    double scaleX = 1.0;
    double scaleY = 1.0;
    Widget? flair;

    switch (archetype) {
      case TokenArchetype.reaper:
        // Beloved eerie floating spectral sway — leave as-is!
        dx = widget.size * 0.05 * math.sin(homePhase);
        dy = -widget.size * (0.08 + 0.05 * math.sin(homePhase));
        rot = 0.12 * math.cos(homePhase);

      case TokenArchetype.runner:
        // Ninja double-jump spin flip with a crisp silver blade glint at apex
        if (cycle < 0.55) {
          final double t = cycle / 0.55;
          final double arc = math.sin(t * math.pi);
          dy = -widget.size * 0.24 * arc;
          flipY = t * math.pi * 2;
          rot = 0.24 * math.sin(t * math.pi * 2);
          scaleX = 1.0 + 0.10 * arc;
          scaleY = 1.0 + 0.10 * arc;
          if (arc > 0.65) {
            flair = Positioned(
              top: widget.size * 0.14,
              right: widget.size * 0.08,
              child: Icon(
                Icons.auto_awesome_rounded,
                size: (widget.size * 0.30).clamp(10.0, 20.0),
                color: Colors.white.withValues(alpha: arc),
              ),
            );
          }
        } else {
          // Grounded crouch anticipation before next flip
          final double settle = math.sin(((cycle - 0.55) / 0.45) * math.pi);
          scaleX = 1.0 + 0.08 * settle;
          scaleY = 1.0 - 0.07 * settle;
        }

      case TokenArchetype.dragon:
        // Proud banking figure-8 soar with dramatic wing-beat pulse & ember glow
        dx = widget.size * 0.11 * math.sin(homePhase);
        dy = -widget.size * (0.14 + 0.10 * math.sin(homePhase * 2));
        rot = 0.18 * math.cos(homePhase);
        final double beat = math.sin(homePhase * 3);
        scaleX = 1.0 + 0.15 * beat;
        scaleY = 1.0 - 0.08 * beat;
        flair = Positioned(
          bottom: widget.size * 0.06,
          child: Opacity(
            opacity: (0.45 + 0.45 * beat.abs()).clamp(0.0, 0.9),
            child: Container(
              width: widget.size * (0.36 + 0.18 * beat.abs()),
              height: widget.size * 0.14,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                color: const Color(0xFFFF7043),
                boxShadow: const [
                  BoxShadow(color: Color(0xFFFFAB40), blurRadius: 8),
                ],
              ),
            ),
          ),
        );

      case TokenArchetype.robot:
        // Jet-thruster hover lift + heroic salute power-pump with cyan glow
        final double lift = 0.5 + 0.5 * math.sin(homePhase);
        final double pump = math.pow(math.sin(homePhase * 2).abs(), 2).toDouble();
        dy = -widget.size * (0.10 * lift + 0.10 * pump);
        rot = 0.12 * math.sin(homePhase);
        scaleX = 1.0 + 0.12 * pump;
        scaleY = 1.0 + 0.12 * pump;
        flair = Positioned(
          bottom: -widget.size * 0.02,
          child: Opacity(
            opacity: (0.45 + 0.50 * lift).clamp(0.0, 0.95),
            child: Container(
              width: widget.size * 0.34,
              height: widget.size * (0.14 + 0.10 * pump),
              decoration: const BoxDecoration(
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(4),
                  bottom: Radius.circular(999),
                ),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFE0F2FE), Color(0xFF0EA5E9)],
                ),
                boxShadow: [
                  BoxShadow(color: Color(0xFF38BDF8), blurRadius: 8),
                ],
              ),
            ),
          ),
        );

      case TokenArchetype.ufo:
        // Wide saucer orbit with tilted banking & pulsing cyan tractor beam
        dx = widget.size * 0.13 * math.sin(homePhase);
        dy = -widget.size * (0.12 + 0.08 * math.cos(homePhase * 2));
        rot = 0.22 * math.sin(homePhase);
        final double beam = 0.5 + 0.5 * math.sin(homePhase * 3);
        flair = Positioned(
          bottom: -widget.size * 0.10,
          child: Opacity(
            opacity: 0.35 + 0.45 * beam,
            child: Container(
              width: widget.size * (0.38 + 0.16 * beam),
              height: widget.size * 0.24,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xFF67E8F9).withValues(alpha: 0.85),
                    const Color(0xFF06B6D4).withValues(alpha: 0.05),
                  ],
                ),
              ),
            ),
          ),
        );

      case TokenArchetype.headless:
        // Dramatic horse rear-up pause & gallop stamp with glowing pumpkin pulse
        final double rear = cycle < 0.5
            ? math.sin((cycle / 0.5) * math.pi)
            : 0.25 * math.sin(((cycle - 0.5) / 0.5) * math.pi * 2).abs();
        dy = -widget.size * 0.20 * rear;
        rot = -0.34 * rear + 0.08 * math.sin(homePhase * 2);
        scaleX = 1.0 + 0.06 * rear;
        scaleY = 1.0 + 0.10 * rear;
        if (rear > 0.3) {
          flair = Positioned(
            top: widget.size * 0.04,
            right: widget.size * 0.08,
            child: Opacity(
              opacity: rear.clamp(0.0, 0.9),
              child: Icon(
                Icons.local_fire_department_rounded,
                size: (widget.size * 0.28).clamp(9.0, 18.0),
                color: const Color(0xFFFF9800),
              ),
            ),
          );
        }

      case TokenArchetype.brawler:
        // Joyful double-jump victory spin with golden star burst
        final double hop = math.sin(homePhase * 2).abs();
        dy = -widget.size * 0.20 * hop;
        rot = 0.26 * math.sin(homePhase * 2);
        flipY = cycle < 0.5 ? 0.0 : ((cycle - 0.5) / 0.5) * math.pi * 2;
        scaleX = 1.0 + 0.08 * hop;
        scaleY = 1.0 + 0.12 * hop - 0.06 * (1.0 - hop);
        if (hop > 0.65) {
          flair = Positioned(
            top: widget.size * 0.04,
            left: widget.size * 0.10,
            child: Icon(
              Icons.star_rounded,
              size: (widget.size * 0.28).clamp(9.0, 18.0),
              color: const Color(0xFFFDE047),
            ),
          );
        }

      case TokenArchetype.starfish:
        // Energetic full starfish cartwheel sway & bouncy splash hops
        final double hop = math.sin(homePhase * 2).abs();
        dy = -widget.size * 0.18 * hop;
        rot = 0.42 * math.sin(homePhase);
        scaleX = 1.0 + 0.12 * math.cos(homePhase * 2);
        scaleY = 1.0 + 0.12 * math.sin(homePhase * 2);
        flair = Positioned(
          top: widget.size * (0.16 - 0.14 * hop),
          right: widget.size * 0.08,
          child: Opacity(
            opacity: (0.4 + 0.55 * hop).clamp(0.0, 0.95),
            child: Container(
              width: (widget.size * 0.15).clamp(5.0, 10.0),
              height: (widget.size * 0.15).clamp(5.0, 10.0),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF67E8F9).withValues(alpha: 0.75),
                border: Border.all(color: Colors.white, width: 1.0),
              ),
            ),
          ),
        );

      case TokenArchetype.classic:
        break;
    }

    final Widget transformed = Transform.translate(
      offset: Offset(dx, dy),
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0015)
          ..rotateY(flipY)
          ..rotateZ(rot)
          ..scaleByDouble(scaleX, scaleY, 1.0, 1.0),
        child: child,
      ),
    );

    if (flair == null) return transformed;
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [flair, transformed],
    );
  }
}

/// The default Ludo piece: a glossy standing pawn with a golden star on
/// its head — spherical head, gold collar, flared body and gold-rimmed
/// base, matching the classic tabletop token.
class _ClassicPawn extends StatelessWidget {
  final Color color;
  final double size;
  final bool isMovable;
  final double pulseT;

  /// Screen-space hop offset (negative = airborne) and base-anchored
  /// scale, animated by the caller. The contact shadow stays pinned.
  final double lift;
  final double scale;

  const _ClassicPawn({
    required this.color,
    required this.size,
    required this.isMovable,
    required this.pulseT,
    this.lift = 0.0,
    this.scale = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ClassicPawnPainter(
          color: color,
          isMovable: isMovable,
          pulseT: pulseT,
          lift: lift,
          scale: scale,
        ),
      ),
    );
  }
}

class _ClassicPawnPainter extends CustomPainter {
  final Color color;
  final bool isMovable;
  final double pulseT;
  final double lift;
  final double scale;

  const _ClassicPawnPainter({
    required this.color,
    required this.isMovable,
    required this.pulseT,
    required this.lift,
    required this.scale,
  });

  static const Color _goldLight = Color(0xFFFFF0BC);
  static const Color _gold = Color(0xFFF2A81D);
  static const Color _goldDeep = Color(0xFF9A5F08);
  static const Color _goldEdge = Color(0xFF8A5A00);

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.shortestSide;
    final double cx = size.width / 2;
    final double groundY = s * 0.965;

    final Color lighter = Color.lerp(color, Colors.white, 0.42)!;
    final Color darker = Color.lerp(color, Colors.black, 0.42)!;

    // Contact shadow stays on the board while the pawn hops above it.
    final double shadowStrength = (1.0 + lift / (s * 0.30)).clamp(0.25, 1.0);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, groundY - s * 0.012),
        width: s * 0.64,
        height: s * 0.10,
      ),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.42 * shadowStrength)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.035),
    );

    // Golden halo under a selectable pawn.
    if (isMovable) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, groundY - s * 0.03),
          width: s * 0.74,
          height: s * 0.24,
        ),
        Paint()
          ..color = const Color(
            0xFFFDE047,
          ).withValues(alpha: 0.26 + 0.30 * pulseT)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.08),
      );
    }

    canvas.save();
    canvas.translate(cx, groundY + lift);
    canvas.scale(scale);
    canvas.translate(-cx, -groundY);

    _paintBody(canvas, s, cx, lighter, darker);
    _paintCollar(canvas, s, cx);
    _paintHead(canvas, s, cx, lighter, darker);

    canvas.restore();
  }

  void _paintBody(
    Canvas canvas,
    double s,
    double cx,
    Color lighter,
    Color darker,
  ) {
    final Path body = Path()
      ..moveTo(cx - 0.115 * s, 0.445 * s)
      ..cubicTo(
        cx - 0.118 * s,
        0.520 * s,
        cx - 0.135 * s,
        0.575 * s,
        cx - 0.165 * s,
        0.645 * s,
      )
      ..cubicTo(
        cx - 0.200 * s,
        0.720 * s,
        cx - 0.300 * s,
        0.795 * s,
        cx - 0.300 * s,
        0.895 * s,
      )
      ..quadraticBezierTo(cx - 0.300 * s, 0.965 * s, cx - 0.235 * s, 0.965 * s)
      ..lineTo(cx + 0.235 * s, 0.965 * s)
      ..quadraticBezierTo(cx + 0.300 * s, 0.965 * s, cx + 0.300 * s, 0.895 * s)
      ..cubicTo(
        cx + 0.300 * s,
        0.795 * s,
        cx + 0.200 * s,
        0.720 * s,
        cx + 0.165 * s,
        0.645 * s,
      )
      ..cubicTo(
        cx + 0.135 * s,
        0.575 * s,
        cx + 0.118 * s,
        0.520 * s,
        cx + 0.115 * s,
        0.445 * s,
      )
      ..close();

    final Rect bodyBounds = Rect.fromLTRB(
      cx - 0.32 * s,
      0.44 * s,
      cx + 0.32 * s,
      0.97 * s,
    );
    canvas.drawPath(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [lighter, color, darker],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(bodyBounds),
    );

    canvas.save();
    canvas.clipPath(body);
    // Left-flank gloss and right-side shade for roundness.
    canvas.drawRect(
      bodyBounds,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Color(0x52FFFFFF),
            Color(0x00FFFFFF),
            Color(0x00000000),
            Color(0x2E000000),
          ],
          stops: [0.0, 0.45, 0.7, 1.0],
        ).createShader(bodyBounds),
    );
    // Gold rim band wrapped around the base.
    final Rect band = Rect.fromLTRB(
      cx - 0.33 * s,
      0.893 * s,
      cx + 0.33 * s,
      0.975 * s,
    );
    canvas.drawRect(
      band,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFE7A6), _gold, _goldDeep],
          stops: [0.0, 0.45, 1.0],
        ).createShader(band),
    );
    canvas.drawLine(
      Offset(cx - 0.30 * s, 0.896 * s),
      Offset(cx + 0.30 * s, 0.896 * s),
      Paint()
        ..color = const Color(0xFFFFF6D2)
        ..strokeWidth = s * 0.010,
    );
    canvas.restore();

    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.008
        ..color = darker.withValues(alpha: 0.55),
    );
  }

  void _paintCollar(Canvas canvas, double s, double cx) {
    final Rect outer = Rect.fromCenter(
      center: Offset(cx, 0.437 * s),
      width: 0.415 * s,
      height: 0.118 * s,
    );
    canvas.drawOval(
      outer,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_goldLight, _gold, _goldDeep],
          stops: [0.0, 0.5, 1.0],
        ).createShader(outer),
    );
    canvas.drawOval(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.010
        ..color = _goldEdge,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, 0.414 * s),
        width: 0.32 * s,
        height: 0.046 * s,
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.5),
    );
  }

  void _paintHead(
    Canvas canvas,
    double s,
    double cx,
    Color lighter,
    Color darker,
  ) {
    final Offset c = Offset(cx, 0.245 * s);
    final double r = 0.17 * s;

    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.34, -0.40),
          radius: 0.95,
          colors: [lighter, color, darker],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    // Cool rim light along the lower-right edge.
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r * 0.92),
      0.12 * math.pi,
      0.72 * math.pi,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.28)
        ..strokeWidth = s * 0.016
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );

    // Golden star emblem with a soft drop shadow for depth.
    canvas.drawPath(
      _starPath(c + Offset(0, s * 0.006), r * 0.58, r * 0.27),
      Paint()..color = Colors.black.withValues(alpha: 0.30),
    );
    final Path star = _starPath(c, r * 0.58, r * 0.27);
    canvas.drawPath(
      star,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF3C4), Color(0xFFF7C34A), Color(0xFFD08A0B)],
        ).createShader(Rect.fromCircle(center: c, radius: r * 0.6)),
    );
    canvas.drawPath(
      star,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.007
        ..color = const Color(0xFF9A6100),
    );

    // Glossy specular highlight on the upper-left of the sphere.
    canvas.save();
    canvas.translate(c.dx - r * 0.44, c.dy - r * 0.52);
    canvas.rotate(-0.7);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: r * 0.62, height: r * 0.30),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.6)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.10),
    );
    canvas.restore();
  }

  static Path _starPath(Offset center, double outer, double inner) {
    final Path p = Path();
    for (int i = 0; i < 10; i++) {
      final double a = -math.pi / 2 + i * math.pi / 5;
      final double rad = i.isEven ? outer : inner;
      final Offset o = center + Offset(math.cos(a) * rad, math.sin(a) * rad);
      if (i == 0) {
        p.moveTo(o.dx, o.dy);
      } else {
        p.lineTo(o.dx, o.dy);
      }
    }
    p.close();
    return p;
  }

  @override
  bool shouldRepaint(covariant _ClassicPawnPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.isMovable != isMovable ||
        oldDelegate.pulseT != pulseT ||
        oldDelegate.lift != lift ||
        oldDelegate.scale != scale;
  }
}
