import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// A ~10.5s movie-style opening intro using the characters' actual articulated
/// sprite parts:
///  - Act 1: Scythe Guy rushes in, winds up his scythe, and cleaves the opponent
///           cleanly in two.
///  - Act 2: No-Head Ned gallops full speed across the arena and smashes the
///           opponent's top off before rearing up.
///  - Act 3: Timber Cat leaps in and whacks the opponent THREE times with his
///           wooden club before sending him flying.
///  - Act 4: Champions assemble behind the shimmering golden LUDO crest.
class CinematicIntroOverlay extends StatefulWidget {
  final VoidCallback onComplete;

  const CinematicIntroOverlay({super.key, required this.onComplete});

  @override
  State<CinematicIntroOverlay> createState() => _CinematicIntroOverlayState();
}

class _CinematicIntroOverlayState extends State<CinematicIntroOverlay>
    with SingleTickerProviderStateMixin {
  static const Duration _duration = Duration(milliseconds: 10500);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _duration,
  );

  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _finish();
      }
    });
    _controller.forward();
  }

  void _finish() {
    if (_finished || !mounted) return;
    _finished = true;
    widget.onComplete();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _seg(double t, double start, double end) {
    return ((t - start) / (end - start)).clamp(0.0, 1.0);
  }

  Widget _asset(String path, double size, {String? fallback}) {
    return Image.asset(
      path,
      width: size,
      height: size,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => fallback != null
          ? Image.asset(
              fallback,
              width: size,
              height: size,
              fit: BoxFit.contain,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => Icon(
                Icons.auto_awesome_rounded,
                size: size * 0.55,
                color: const Color(0xFFFCD34D),
              ),
            )
          : Icon(
              Icons.auto_awesome_rounded,
              size: size * 0.55,
              color: const Color(0xFFFCD34D),
            ),
    );
  }

  Widget _part({
    required String asset,
    required String fallback,
    required double size,
    required Alignment pivot,
    required double angle,
    Offset offset = Offset.zero,
  }) {
    return Transform.translate(
      offset: offset,
      child: Transform(
        alignment: pivot,
        transform: Matrix4.identity()..rotateZ(angle),
        child: _asset(asset, size, fallback: fallback),
      ),
    );
  }

  /// Splits an opponent sprite into a flying top half (head/shoulders) and
  /// falling/tilting bottom half for dramatic movie-style cleave/smash effects.
  Widget _splitOpponent({
    required String asset,
    required double size,
    required double splitT,
    required Offset topFlyOffset,
    required double topAngle,
    required Offset bottomOffset,
    required double bottomAngle,
    double flash = 0.0,
  }) {
    final Widget base = _asset(asset, size);
    if (splitT <= 0.001) return base;

    final Widget topHalf = Transform.translate(
      offset: topFlyOffset * splitT,
      child: Transform.rotate(
        angle: topAngle * splitT,
        child: ClipRect(
          clipper: const _VerticalHalfClipper(isTop: true),
          child: ColorFiltered(
            colorFilter: ColorFilter.mode(
              Colors.white.withValues(alpha: (flash * 0.7).clamp(0.0, 0.7)),
              BlendMode.srcATop,
            ),
            child: base,
          ),
        ),
      ),
    );

    final Widget bottomHalf = Transform.translate(
      offset: bottomOffset * splitT,
      child: Transform.rotate(
        angle: bottomAngle * splitT,
        child: ClipRect(
          clipper: const _VerticalHalfClipper(isTop: false),
          child: base,
        ),
      ),
    );

    return Opacity(
      opacity: (1.0 - _seg(splitT, 0.55, 1.0)).clamp(0.0, 1.0),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [bottomHalf, topHalf],
      ),
    );
  }

  Widget _articulatedReaper({
    required double size,
    required double scytheAngle,
    required double cloakTilt,
  }) {
    // Flip horizontally so the scythe blade points RIGHT toward the opponent.
    // In this flipped frame:
    //  - positive angle pulls the TOP blade BACK behind the hood (wind-up)
    //  - negative angle swings the TOP cutting edge FORWARD & DOWN through the foe!
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()..scaleByDouble(-1.0, 1.0, 1.0, 1.0),
      child: Transform.rotate(
        angle: cloakTilt,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            _asset(
              'assets/tokens/parts/reaper_body.png',
              size,
              fallback: 'assets/tokens/reaper.png',
            ),
            _part(
              asset: 'assets/tokens/parts/reaper_scythe.png',
              fallback: 'assets/tokens/reaper.png',
              size: size,
              pivot: const Alignment(-0.32, 0.05),
              angle: scytheAngle,
            ),
          ],
        ),
      ),
    );
  }

  Widget _articulatedHeadless({
    required double size,
    required double gallopPhase,
    required double rearUp,
  }) {
    final double frontAngle = rearUp > 0.1
        ? -0.45 * rearUp
        : -0.46 * math.sin(gallopPhase);
    final double hindAngle = rearUp > 0.1
        ? 0.12 * rearUp
        : 0.42 * math.sin(gallopPhase + 1.1);
    final double bodyTilt = rearUp > 0.1
        ? -0.28 * rearUp
        : 0.11 * math.cos(gallopPhase);
    final double bobY = rearUp > 0.1
        ? -size * 0.15 * rearUp
        : -size * 0.09 * (0.5 + 0.5 * math.cos(gallopPhase * 2));

    return Transform.translate(
      offset: Offset(0, bobY),
      child: Transform.rotate(
        angle: bodyTilt,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            _part(
              asset: 'assets/tokens/parts/headless_hind_legs.png',
              fallback: 'assets/tokens/headless.png',
              size: size,
              pivot: const Alignment(-0.22, 0.38),
              angle: hindAngle,
            ),
            _part(
              asset: 'assets/tokens/parts/headless_front_legs.png',
              fallback: 'assets/tokens/headless.png',
              size: size,
              pivot: const Alignment(0.25, 0.38),
              angle: frontAngle,
            ),
            _asset(
              'assets/tokens/parts/headless_body.png',
              size,
              fallback: 'assets/tokens/headless.png',
            ),
          ],
        ),
      ),
    );
  }

  Widget _articulatedBrawler({
    required double size,
    required double clubAngle,
    required double legPhase,
    required double bodyTilt,
  }) {
    // Flip horizontally so Timber Cat faces RIGHT toward Mecha Bot.
    // Because brawler_arm_r.png is his empty fist arm (the original club is
    // baked into the torso), overlay an animated wooden log club right in
    // front of his paw so every one of the 3 swings visibly slams the target!
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()..scaleByDouble(-1.0, 1.0, 1.0, 1.0),
      child: Transform.rotate(
        angle: bodyTilt,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            _part(
              asset: 'assets/tokens/parts/brawler_leg_l.png',
              fallback: 'assets/tokens/brawler.png',
              size: size,
              pivot: const Alignment(-0.16, 0.42),
              angle: -0.45 * math.sin(legPhase),
            ),
            _part(
              asset: 'assets/tokens/parts/brawler_leg_r.png',
              fallback: 'assets/tokens/brawler.png',
              size: size,
              pivot: const Alignment(0.18, 0.42),
              angle: 0.45 * math.sin(legPhase),
            ),
            _asset(
              'assets/tokens/parts/brawler_torso.png',
              size,
              fallback: 'assets/tokens/brawler.png',
            ),
            _part(
              asset: 'assets/tokens/parts/brawler_arm_r.png',
              fallback: 'assets/tokens/brawler.png',
              size: size,
              pivot: const Alignment(0.35, -0.16),
              angle: clubAngle * 0.45,
            ),
            // Animated wooden log club swinging forward onto the opponent.
            Positioned(
              left: size * 0.10,
              top: size * 0.18,
              width: size * 0.92,
              height: size * 0.24,
              child: Transform(
                alignment: const Alignment(-0.85, 0.5),
                transform: Matrix4.identity()
                  ..scaleByDouble(-1.0, 1.0, 1.0, 1.0)
                  ..rotateZ(clubAngle),
                child: const CustomPaint(painter: _WoodenClubPainter()),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Convincing two-stage KO collapse for Mecha Bot:
  ///  1) 0.00 -> 0.42: Drops onto his knees, head/torso slumping forward.
  ///  2) 0.42 -> 1.00: Tips forward from his knees and slams flat face-down.
  Widget _collapsingRobot({
    required double size,
    required double collapseT,
    required double hitFlash,
    required double stumbleX,
    required double stumbleRot,
  }) {
    final double kneelT = Curves.easeInCubic.transform(
      (collapseT / 0.42).clamp(0.0, 1.0),
    );
    final double flatT = Curves.bounceOut.transform(
      ((collapseT - 0.42) / 0.58).clamp(0.0, 1.0),
    );

    final double legSquashY = 1.0 - 0.42 * kneelT;
    final double dropToKneesY = size * 0.20 * kneelT;
    final double slumpRot = -0.22 * kneelT + 1.62 * flatT;
    final double dropFlatY = size * 0.14 * flatT;
    final double slideX = size * 0.16 * flatT;

    final Widget robot = ColorFiltered(
      colorFilter: ColorFilter.mode(
        Colors.white.withValues(alpha: (hitFlash * 0.7).clamp(0.0, 0.7)),
        BlendMode.srcATop,
      ),
      child: _asset('assets/tokens/robot.png', size),
    );

    return Transform.translate(
      offset: Offset(stumbleX + slideX, dropToKneesY + dropFlatY),
      child: Transform(
        alignment: Alignment.bottomCenter,
        transform: Matrix4.identity()
          ..rotateZ(stumbleRot + slumpRot)
          ..scaleByDouble(1.0 + 0.06 * kneelT, legSquashY, 1.0, 1.0),
        child: Opacity(
          opacity: (1.0 - _seg(flatT, 0.85, 1.0) * 0.18).clamp(0.0, 1.0),
          child: robot,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: _finished,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final double t = _controller.value; // 0.0 -> 1.0 over 10.5s
          final double exitFade =
              1.0 - Curves.easeInCubic.transform(_seg(t, 0.91, 1.0));
          final double barFactor =
              Curves.easeOutCubic.transform(_seg(t, 0.0, 0.07)) *
              (1.0 - Curves.easeInCubic.transform(_seg(t, 0.88, 0.98)));

          // --- ACT 1: Scythe Guy physically winds up & chops opponent (0.00 -> 0.29) ---
          final double a1Fade =
              (_seg(t, 0.00, 0.05) * (1.0 - _seg(t, 0.24, 0.30)))
                  .clamp(0.0, 1.0);
          final double a1Dash = Curves.easeOutCubic.transform(_seg(t, 0.02, 0.11));
          final double a1Wind = Curves.easeOut.transform(_seg(t, 0.07, 0.13));
          final double a1Swing = Curves.easeInOutCubic.transform(_seg(t, 0.13, 0.18));
          final double a1Chop = _seg(t, 0.155, 0.29);
          // Because _articulatedReaper is horizontally flipped, POSITIVE rotates
          // the TOP blade back behind the hood (wind-up) and NEGATIVE swings the
          // sharp cutting edge FORWARD & DOWN straight through Fire Drake!
          final double scytheAngle = 0.85 * a1Wind - 2.05 * a1Swing;
          final double reaperTilt = 0.14 * a1Wind - 0.28 * a1Swing;

          // --- ACT 2: No-Head Ned gallops & smashes head off (0.26 -> 0.56) ---
          final double a2Fade =
              (_seg(t, 0.26, 0.31) * (1.0 - _seg(t, 0.51, 0.57)))
                  .clamp(0.0, 1.0);
          final double a2Run = _seg(t, 0.27, 0.42);
          final double a2Smash = _seg(t, 0.405, 0.56);
          final double a2Rear = Curves.easeOutBack.transform(_seg(t, 0.42, 0.50));

          // --- ACT 3: Timber Cat leaps & swings wooden club 3 times (0.53 -> 0.82) ---
          final double a3Fade =
              (_seg(t, 0.53, 0.58) * (1.0 - _seg(t, 0.77, 0.83)))
                  .clamp(0.0, 1.0);
          final double a3Enter = Curves.easeOutCubic.transform(_seg(t, 0.54, 0.61));
          // Three distinct windup-and-smash beats!
          final double hit1 = _seg(t, 0.61, 0.66);
          final double hit2 = _seg(t, 0.66, 0.71);
          final double hit3 = _seg(t, 0.71, 0.78);

          double clubAngle = -0.55;
          double catLeapY = 0.0;
          double catTilt = 0.0;
          int hitCount = 0;
          double hitFlash = 0.0;
          double botStumbleX = 0.0;
          double botStumbleRot = 0.0;
          double botCollapseT = 0.0;

          if (hit1 > 0 && hit1 <= 1 && hit2 == 0) {
            // Strike 1: upward leap & hard overhead club smash
            final double s = math.sin(hit1 * math.pi);
            catLeapY = -s * 0.24;
            clubAngle = hit1 < 0.45
                ? -1.45 * (hit1 / 0.45)
                : -1.45 + 1.85 * ((hit1 - 0.45) / 0.55);
            catTilt = hit1 < 0.45 ? 0.16 : -0.22;
            if (hit1 > 0.55) {
              hitCount = 1;
              hitFlash = 1.0 - ((hit1 - 0.55) / 0.45);
              botStumbleX = 0.04;
              botStumbleRot = 0.14;
            }
          } else if (hit2 > 0 && hit2 <= 1 && hit3 == 0) {
            // Strike 2: fierce mid-air downward club whack
            final double s = math.sin(hit2 * math.pi);
            catLeapY = -s * 0.28;
            clubAngle = hit2 < 0.42
                ? -1.60 * (hit2 / 0.42)
                : -1.60 + 2.10 * ((hit2 - 0.42) / 0.58);
            catTilt = hit2 < 0.42 ? 0.20 : -0.26;
            if (hit2 > 0.52) {
              hitCount = 2;
              hitFlash = 1.0 - ((hit2 - 0.52) / 0.48);
              botStumbleX = 0.08;
              botStumbleRot = -0.18;
            }
          } else if (hit3 > 0) {
            // Strike 3: massive finishing club slam -> Mecha Bot drops to knees, then flat!
            final double s = math.sin(hit3.clamp(0.0, 0.55) / 0.55 * math.pi);
            catLeapY = -s * 0.34;
            clubAngle = hit3 < 0.30
                ? -1.75 * (hit3 / 0.30)
                : -1.75 + 2.35 * ((hit3 - 0.30) / 0.35).clamp(0.0, 1.0);
            catTilt = hit3 < 0.30 ? 0.26 : -0.32;
            if (hit3 > 0.38) {
              hitCount = 3;
              botCollapseT = ((hit3 - 0.38) / 0.62).clamp(0.0, 1.0);
              hitFlash = (1.0 - botCollapseT * 2.2).clamp(0.0, 1.0);
              botStumbleX = 0.10;
            }
          }

          // --- ACT 4: Champions Assemble + LUDO Title Crest (0.78 -> 1.00) ---
          final double squadIn =
              Curves.easeOutBack.transform(_seg(t, 0.78, 0.89));
          final double squadFade =
              (_seg(t, 0.78, 0.83) * (1.0 - _seg(t, 0.92, 1.0)))
                  .clamp(0.0, 1.0);
          final double titleIn =
              Curves.easeOutBack.transform(_seg(t, 0.80, 0.90));
          final double titleOpacity =
              (_seg(t, 0.79, 0.84) * (1.0 - _seg(t, 0.93, 1.0)))
                  .clamp(0.0, 1.0);
          final double shimmerT = _seg(t, 0.84, 0.96);

          // Micro screen shake synced to every physical hit!
          double shakeAmp = 0.0;
          double shakePhase = 0.0;
          if (a1Chop > 0 && a1Chop < 0.42) {
            shakeAmp = (1.0 - a1Chop / 0.42) * 11.0;
            shakePhase = a1Chop * math.pi * 16;
          } else if (a2Smash > 0 && a2Smash < 0.40) {
            shakeAmp = (1.0 - a2Smash / 0.40) * 12.0;
            shakePhase = a2Smash * math.pi * 18;
          } else if (hitFlash > 0.1) {
            shakeAmp = hitFlash * (hitCount == 3 ? 14.0 : 8.0);
            shakePhase = t * math.pi * 120;
          }
          final double shakeX = shakeAmp * math.sin(shakePhase);
          final double shakeY = shakeAmp * math.cos(shakePhase * 0.8) * 0.65;

          return Opacity(
            opacity: exitFade,
            child: Material(
              color: Colors.transparent,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final double w = constraints.maxWidth;
                  final double h = constraints.maxHeight;
                  final double minDim = math.min(w, h);
                  final double barHeight =
                      (h * 0.08).clamp(22.0, 52.0) * barFactor;
                  final double heroSize = (minDim * 0.35).clamp(112.0, 186.0);
                  final double sideSize = (minDim * 0.23).clamp(72.0, 124.0);

                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      Transform.translate(
                        offset: Offset(shakeX, shakeY),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: RadialGradient(
                                  center: Alignment(0, -0.05),
                                  radius: 0.98,
                                  colors: [
                                    Color(0xFF1E3A8A),
                                    Color(0xFF0F172A),
                                    Color(0xFF040712),
                                  ],
                                ),
                              ),
                            ),
                            CustomPaint(
                              painter: _MovieFxPainter(
                                progress: t,
                                cleaveT: a1Chop * a1Fade,
                                smashT: a2Smash * a2Fade,
                                catHitFlash: hitFlash * a3Fade,
                                catHitBig: hitCount == 3,
                                squadFade: squadFade,
                              ),
                            ),

                            // ACT 1: Scythe Guy rushes in & chops Dragon in half!
                            if (a1Fade > 0.01)
                              Opacity(
                                opacity: a1Fade,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    // Opponent on the right (split cleanly on chop)
                                    Transform.translate(
                                      offset: Offset(minDim * 0.16, 0),
                                      child: _splitOpponent(
                                        asset: 'assets/tokens/dragon.png',
                                        size: heroSize * 0.95,
                                        splitT: a1Chop,
                                        topFlyOffset: Offset(
                                          minDim * 0.26,
                                          -minDim * 0.28,
                                        ),
                                        topAngle: 1.4,
                                        bottomOffset: Offset(
                                          minDim * 0.05,
                                          minDim * 0.10,
                                        ),
                                        bottomAngle: -0.25,
                                        flash: (1.0 - a1Chop * 2.5).clamp(0, 1),
                                      ),
                                    ),
                                    // Scythe Guy rushes close & swings
                                    Transform.translate(
                                      offset: Offset(
                                        (-w * 0.50) * (1.0 - a1Dash) -
                                            minDim * 0.06,
                                        math.sin(a1Dash * math.pi) * -10.0,
                                      ),
                                      child: _articulatedReaper(
                                        size: heroSize * 1.04,
                                        scytheAngle: scytheAngle,
                                        cloakTilt: reaperTilt,
                                      ),
                                    ),
                                    if (a1Chop > 0.08 && a1Chop < 0.85)
                                      _actionBadge(
                                        label: 'CLEAVE!',
                                        color: const Color(0xFF7C3AED),
                                        offset: Offset(
                                          minDim * 0.18,
                                          -heroSize * 0.62,
                                        ),
                                        scale: Curves.elasticOut.transform(
                                          _seg(a1Chop, 0.08, 0.45),
                                        ),
                                      ),
                                  ],
                                ),
                              ),

                            // ACT 2: No-Head Ned gallops & smashes opponent's head off!
                            if (a2Fade > 0.01)
                              Opacity(
                                opacity: a2Fade,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    // Opponent waiting on right -> head flies off on impact
                                    Transform.translate(
                                      offset: Offset(minDim * 0.18, 0),
                                      child: _splitOpponent(
                                        asset: 'assets/tokens/runner.png',
                                        size: heroSize * 0.92,
                                        splitT: a2Smash,
                                        topFlyOffset: Offset(
                                          minDim * 0.42,
                                          -minDim * 0.34,
                                        ),
                                        topAngle: 3.4,
                                        bottomOffset: Offset(
                                          minDim * 0.08,
                                          minDim * 0.08,
                                        ),
                                        bottomAngle: 0.45,
                                        flash: (1.0 - a2Smash * 2.5).clamp(0, 1),
                                      ),
                                    ),
                                    // Galloping Horseman charges from far left into opponent
                                    Transform.translate(
                                      offset: Offset(
                                        (-w * 0.62) +
                                            (w * 0.62 - minDim * 0.01) * a2Run,
                                        0,
                                      ),
                                      child: _articulatedHeadless(
                                        size: heroSize * 1.05,
                                        gallopPhase: a2Run * math.pi * 8,
                                        rearUp: a2Rear,
                                      ),
                                    ),
                                    if (a2Smash > 0.08 && a2Smash < 0.85)
                                      _actionBadge(
                                        label: 'HEAD SHOT!',
                                        color: const Color(0xFFEA580C),
                                        offset: Offset(
                                          minDim * 0.18,
                                          -heroSize * 0.64,
                                        ),
                                        scale: Curves.elasticOut.transform(
                                          _seg(a2Smash, 0.08, 0.45),
                                        ),
                                      ),
                                  ],
                                ),
                              ),

                            // ACT 3: Timber Cat leaps & whacks opponent 3 times!
                            if (a3Fade > 0.01)
                              Opacity(
                                opacity: a3Fade,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    // Opponent (Mecha Bot): stumbles, drops to his knees, then falls flat!
                                    Transform.translate(
                                      offset: Offset(minDim * 0.18, 0),
                                      child: _collapsingRobot(
                                        size: heroSize * 0.94,
                                        collapseT: botCollapseT,
                                        hitFlash: hitFlash,
                                        stumbleX: minDim * botStumbleX,
                                        stumbleRot: botStumbleRot,
                                      ),
                                    ),
                                    // Timber Cat leaps in & swings wooden club thrice
                                    Transform.translate(
                                      offset: Offset(
                                        (-w * 0.46) * (1.0 - a3Enter) -
                                            minDim * 0.07,
                                        minDim * catLeapY,
                                      ),
                                      child: _articulatedBrawler(
                                        size: heroSize * 1.04,
                                        clubAngle: clubAngle,
                                        legPhase: t * math.pi * 16,
                                        bodyTilt: catTilt,
                                      ),
                                    ),
                                    if (hitCount > 0)
                                      _actionBadge(
                                        label: hitCount == 1
                                            ? 'WHACK! (1)'
                                            : (hitCount == 2
                                                  ? 'BONK! (2)'
                                                  : 'K.O.!! (3)'),
                                        color: hitCount == 3
                                            ? const Color(0xFFDC2626)
                                            : const Color(0xFFF59E0B),
                                        offset: Offset(
                                          minDim * 0.14,
                                          -heroSize * 0.62,
                                        ),
                                        scale: hitCount == 3 ? 1.2 : 1.0,
                                      ),
                                  ],
                                ),
                              ),

                            // ACT 4: Champions Assemble + Shimmering LUDO Crest
                            if (squadFade > 0.01)
                              Opacity(
                                opacity: squadFade,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    _cornerFighter(
                                      'assets/tokens/reaper.png',
                                      sideSize,
                                      -minDim * 0.30,
                                      -minDim * 0.25,
                                      squadIn,
                                    ),
                                    _cornerFighter(
                                      'assets/tokens/headless.png',
                                      sideSize,
                                      minDim * 0.30,
                                      -minDim * 0.25,
                                      squadIn,
                                    ),
                                    _cornerFighter(
                                      'assets/tokens/brawler.png',
                                      sideSize,
                                      -minDim * 0.30,
                                      minDim * 0.25,
                                      squadIn,
                                    ),
                                    _cornerFighter(
                                      'assets/tokens/dragon.png',
                                      sideSize,
                                      minDim * 0.30,
                                      minDim * 0.25,
                                      squadIn,
                                    ),
                                  ],
                                ),
                              ),

                            if (titleOpacity > 0.01)
                              Center(
                                child: Opacity(
                                  opacity: titleOpacity,
                                  child: Transform.scale(
                                    scale: 0.72 + 0.28 * titleIn,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        ShaderMask(
                                          shaderCallback: (bounds) {
                                            final double slide =
                                                -0.4 + 1.8 * shimmerT;
                                            return LinearGradient(
                                              begin: Alignment(
                                                slide - 0.5,
                                                -0.3,
                                              ),
                                              end: Alignment(slide + 0.5, 0.3),
                                              colors: const [
                                                Color(0xFFF59E0B),
                                                Color(0xFFFFFBEB),
                                                Color(0xFFFCD34D),
                                                Color(0xFFF59E0B),
                                              ],
                                            ).createShader(bounds);
                                          },
                                          child: Text(
                                            'LUDO',
                                            style: TextStyle(
                                              fontSize: (minDim * 0.16)
                                                  .clamp(48.0, 82.0),
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 10,
                                              color: Colors.white,
                                              shadows: const [
                                                Shadow(
                                                  color: Color(0xFFF59E0B),
                                                  blurRadius: 24,
                                                ),
                                                Shadow(
                                                  color: Colors.black,
                                                  blurRadius: 10,
                                                  offset: Offset(0, 4),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Container(
                                              width: (minDim * 0.08)
                                                  .clamp(18.0, 38.0),
                                              height: 2,
                                              decoration: const BoxDecoration(
                                                gradient: LinearGradient(
                                                  colors: [
                                                    Colors.transparent,
                                                    Color(0xFFFCD34D),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            ShaderMask(
                                              shaderCallback: (bounds) {
                                                return const LinearGradient(
                                                  colors: [
                                                    Color(0xFFFDE68A),
                                                    Colors.white,
                                                    Color(0xFFF59E0B),
                                                  ],
                                                ).createShader(bounds);
                                              },
                                              child: Text(
                                                'CLASH OF CHAMPIONS',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: (minDim * 0.052)
                                                      .clamp(15.0, 24.0),
                                                  fontWeight: FontWeight.w900,
                                                  fontStyle: FontStyle.italic,
                                                  letterSpacing: 3.6,
                                                  shadows: const [
                                                    Shadow(
                                                      color: Color(0xFFF59E0B),
                                                      blurRadius: 16,
                                                    ),
                                                    Shadow(
                                                      color: Colors.black,
                                                      blurRadius: 8,
                                                      offset: Offset(0, 3),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Container(
                                              width: (minDim * 0.08)
                                                  .clamp(18.0, 38.0),
                                              height: 2,
                                              decoration: const BoxDecoration(
                                                gradient: LinearGradient(
                                                  colors: [
                                                    Color(0xFFFCD34D),
                                                    Colors.transparent,
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),

                      // Cinema letterbox bars.
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: barHeight,
                        child: const ColoredBox(color: Colors.black),
                      ),
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        height: barHeight,
                        child: const ColoredBox(color: Colors.black),
                      ),

                      // Skip button.
                      Positioned(
                        top: math.max(
                          12.0,
                          MediaQuery.paddingOf(context).top + 8,
                        ),
                        right: 14,
                        child: TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white70,
                            backgroundColor:
                                Colors.black.withValues(alpha: 0.45),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                              side: const BorderSide(color: Colors.white24),
                            ),
                          ),
                          onPressed: _finish,
                          icon: const Icon(Icons.skip_next_rounded, size: 16),
                          label: const Text(
                            'Skip',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _actionBadge({
    required String label,
    required Color color,
    required Offset offset,
    required double scale,
  }) {
    return Transform.translate(
      offset: offset,
      child: Transform.scale(
        scale: scale.clamp(0.0, 1.35),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.7),
                blurRadius: 16,
              ),
            ],
          ),
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.0,
            ),
          ),
        ),
      ),
    );
  }

  Widget _cornerFighter(
    String asset,
    double size,
    double dx,
    double dy,
    double enter,
  ) {
    final double offsetFactor = 1.85 - 0.85 * enter;
    return Transform.translate(
      offset: Offset(dx * offsetFactor, dy * offsetFactor),
      child: Transform.scale(
        scale: 0.55 + 0.45 * enter,
        child: _asset(asset, size),
      ),
    );
  }
}

class _VerticalHalfClipper extends CustomClipper<Rect> {
  final bool isTop;
  const _VerticalHalfClipper({required this.isTop});

  @override
  Rect getClip(Size size) {
    return isTop
        ? Rect.fromLTWH(0, 0, size.width, size.height * 0.48)
        : Rect.fromLTWH(0, size.height * 0.48, size.width, size.height * 0.52);
  }

  @override
  bool shouldReclip(covariant _VerticalHalfClipper oldClipper) {
    return oldClipper.isTop != isTop;
  }
}

class _MovieFxPainter extends CustomPainter {
  final double progress;
  final double cleaveT;
  final double smashT;
  final double catHitFlash;
  final bool catHitBig;
  final double squadFade;

  const _MovieFxPainter({
    required this.progress,
    required this.cleaveT,
    required this.smashT,
    required this.catHitFlash,
    required this.catHitBig,
    required this.squadFade,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double minDim = size.shortestSide;
    final double maxRadius = size.longestSide * 0.72;

    // Subtle rotating sunburst rays.
    final Paint rayPaint = Paint()
      ..color = const Color(0xFFFCD34D).withValues(alpha: 0.04 + 0.04 * squadFade)
      ..style = PaintingStyle.fill;
    const int rayCount = 12;
    final double baseAngle = progress * 0.48;
    for (int i = 0; i < rayCount; i++) {
      final double a0 = baseAngle + (i * 2 * math.pi / rayCount);
      final double a1 = a0 + math.pi / (rayCount * 2.4);
      final Path path = Path()
        ..moveTo(center.dx, center.dy)
        ..lineTo(
          center.dx + math.cos(a0) * maxRadius,
          center.dy + math.sin(a0) * maxRadius,
        )
        ..lineTo(
          center.dx + math.cos(a1) * maxRadius,
          center.dy + math.sin(a1) * maxRadius,
        )
        ..close();
      canvas.drawPath(path, rayPaint);
    }

    // Physical cleave crescent arc for Scythe Guy.
    if (cleaveT > 0 && cleaveT < 1) {
      final double alpha = (1.0 - cleaveT).clamp(0.0, 1.0);
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(center.dx + minDim * 0.14, center.dy),
          width: minDim * 0.48,
          height: minDim * 0.46,
        ),
        -1.1,
        2.3 * math.min(1.0, cleaveT * 2.2),
        false,
        Paint()
          ..color = const Color(0xFFE9D5FF).withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10 * (1.0 - cleaveT * 0.6)
          ..strokeCap = StrokeCap.round,
      );
      _paintSparks(
        canvas,
        Offset(center.dx + minDim * 0.16, center.dy),
        minDim,
        cleaveT,
        const Color(0xFFA78BFA),
        Colors.white,
      );
    }

    // Impact ring & sparks for No-Head Ned horse smash.
    if (smashT > 0 && smashT < 1) {
      _paintSparks(
        canvas,
        Offset(center.dx + minDim * 0.16, center.dy - minDim * 0.04),
        minDim,
        smashT,
        const Color(0xFFFF9800),
        const Color(0xFFFDE047),
      );
    }

    // Impact ring & sparks for Timber Cat club strikes.
    if (catHitFlash > 0.05) {
      final double inv = (1.0 - catHitFlash).clamp(0.0, 1.0);
      _paintSparks(
        canvas,
        Offset(center.dx + minDim * 0.16, center.dy),
        minDim * (catHitBig ? 1.25 : 0.85),
        inv,
        catHitBig ? const Color(0xFFEF4444) : const Color(0xFFFBBF24),
        Colors.white,
      );
    }
  }

  void _paintSparks(
    Canvas canvas,
    Offset origin,
    double minDim,
    double t,
    Color c1,
    Color c2,
  ) {
    if (t <= 0 || t >= 1) return;
    canvas.drawCircle(
      origin,
      minDim * (0.06 + 0.25 * t),
      Paint()
        ..color = c2.withValues(alpha: (1.0 - t).clamp(0.0, 1.0))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.0 * (1.0 - t * 0.6),
    );
    final Paint spark = Paint()..style = PaintingStyle.fill;
    for (int i = 0; i < 12; i++) {
      final double a = (i * 2 * math.pi / 12) + 0.15;
      final double dist = (16 + (i % 3) * 10) + t * minDim * 0.28;
      spark.color = (i.isEven ? c1 : c2).withValues(alpha: (1.0 - t).clamp(0.0, 1.0));
      canvas.drawCircle(
        Offset(origin.dx + math.cos(a) * dist, origin.dy + math.sin(a) * dist),
        (4.2 - 2.4 * t).clamp(1.0, 4.2),
        spark,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MovieFxPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.cleaveT != cleaveT ||
        oldDelegate.smashT != smashT ||
        oldDelegate.catHitFlash != catHitFlash ||
        oldDelegate.catHitBig != catHitBig ||
        oldDelegate.squadFade != squadFade;
  }
}

/// Stylized wooden log club with rope-wrapped grip for Timber Cat's 3-hit
/// combo swing.
class _WoodenClubPainter extends CustomPainter {
  const _WoodenClubPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double h = size.height;
    final double w = size.width;

    final Path clubPath = Path()
      ..moveTo(0, h * 0.34)
      ..lineTo(w * 0.30, h * 0.28)
      ..quadraticBezierTo(w * 0.72, h * 0.04, w * 0.96, h * 0.14)
      ..quadraticBezierTo(w * 1.02, h * 0.50, w * 0.95, h * 0.86)
      ..quadraticBezierTo(w * 0.70, h * 0.96, w * 0.30, h * 0.72)
      ..lineTo(0, h * 0.66)
      ..close();

    final Rect bounds = Offset.zero & size;
    canvas.drawPath(
      clubPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFA16207), Color(0xFF78350F), Color(0xFF451A03)],
        ).createShader(bounds),
    );
    canvas.drawPath(
      clubPath,
      Paint()
        ..color = const Color(0xFF291407)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Rope-wrapped grip handle on the left end.
    final Paint rope = Paint()
      ..color = const Color(0xFFD6B27A)
      ..strokeWidth = 2.2;
    for (int i = 0; i < 4; i++) {
      final double x = w * (0.07 + i * 0.045);
      canvas.drawLine(Offset(x, h * 0.32), Offset(x, h * 0.68), rope);
    }

    // Wood knot highlight near the heavy hitting tip.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.76, h * 0.42),
        width: w * 0.14,
        height: h * 0.22,
      ),
      Paint()..color = const Color(0xFFB45309).withValues(alpha: 0.65),
    );
  }

  @override
  bool shouldRepaint(covariant _WoodenClubPainter oldDelegate) => false;
}
