import 'dart:math' as math;

import 'package:ludo_game/logic/board_coordinates.dart';
import 'package:ludo_game/models/match_stats.dart';
import 'package:ludo_game/models/player.dart';
import 'package:ludo_game/models/token.dart';
import 'package:ludo_game/widgets/player_avatar_widget.dart';
import 'package:ludo_game/widgets/token_figurine.dart';
import 'package:material_ui/material_ui.dart';

class WinnerCardDialog extends StatefulWidget {
  final Player winner;
  final List<Player> players;
  final bool canRestart;
  final bool isOnline;
  final LudoColor? localPlayerColor;
  final Map<LudoColor, PlayerMatchStats>? matchStats;
  final Set<LudoColor> rematchReadyColors;
  final VoidCallback? onToggleRematchReady;
  final VoidCallback onViewBoard;
  final VoidCallback onPlayAgain;

  const WinnerCardDialog({
    super.key,
    required this.winner,
    required this.players,
    required this.canRestart,
    required this.isOnline,
    this.localPlayerColor,
    this.matchStats,
    this.rematchReadyColors = const {},
    this.onToggleRematchReady,
    required this.onViewBoard,
    required this.onPlayAgain,
  });

  @override
  State<WinnerCardDialog> createState() => _WinnerCardDialogState();
}

class _WinnerCardDialogState extends State<WinnerCardDialog>
    with TickerProviderStateMixin {
  late final AnimationController _confettiController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
  )..repeat();

  late final AnimationController _entranceController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  )..forward();

  late final AnimationController _glowController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _confettiController.dispose();
    _entranceController.dispose();
    _glowController.dispose();
    super.dispose();
  }

  List<Player> _rankedStandings() {
    final List<Player> active =
        widget.players.where((p) => p.isActive).toList();
    active.sort((a, b) {
      if (a.color == widget.winner.color) return -1;
      if (b.color == widget.winner.color) return 1;

      final int aHome = a.tokens.where((t) => t.isFinished).length;
      final int bHome = b.tokens.where((t) => t.isFinished).length;
      if (aHome != bHome) return bHome.compareTo(aHome);

      final int aProgress = _totalProgress(a);
      final int bProgress = _totalProgress(b);
      return bProgress.compareTo(aProgress);
    });
    return active;
  }

  int _totalProgress(Player player) {
    int sum = 0;
    for (final token in player.tokens) {
      sum += token.stepIndex < 0 ? 0 : (token.stepIndex + 1).clamp(0, 57);
    }
    return sum;
  }

  @override
  Widget build(BuildContext context) {
    final Color winnerColor = BoardCoordinates.primaryColor(widget.winner.color);
    final TokenArchetype winnerStyle = widget.winner.tokens.isNotEmpty
        ? widget.winner.tokens.first.archetype
        : TokenArchetype.classic;
    final bool isLocalWin = widget.isOnline &&
        widget.localPlayerColor == widget.winner.color;
    final List<Player> standings = _rankedStandings();
    final double maxHeight =
        (MediaQuery.of(context).size.height * 0.86).clamp(360.0, 660.0);

    final String bannerTitle = isLocalWin
        ? 'VICTORY! YOU WON!'
        : (widget.winner.isBot ? 'BOT VICTORY' : 'CHAMPION CROWNED');

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      child: ScaleTransition(
        scale: CurvedAnimation(
          parent: _entranceController,
          curve: Curves.easeOutBack,
        ),
        child: Container(
          constraints: BoxConstraints(maxWidth: 440, maxHeight: maxHeight),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF1E1B4B),
                Color(0xFF1E3A8A),
                Color(0xFF0F172A),
              ],
            ),
            border: Border.all(
              color: const Color(0xFFFCD34D),
              width: 2.5,
            ),
            boxShadow: [
              BoxShadow(
                color: winnerColor.withValues(alpha: 0.45),
                blurRadius: 28,
                spreadRadius: 2,
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.55),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Stack(
              children: [
                // Background sunburst & drifting confetti
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: Listenable.merge([
                        _confettiController,
                        _glowController,
                      ]),
                      builder: (context, _) {
                        return CustomPaint(
                          painter: _VictoryBackdropPainter(
                            confettiProgress: _confettiController.value,
                            glowPulse: _glowController.value,
                            winnerColor: winnerColor,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Top Champion Banner
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            winnerColor.withValues(alpha: 0.34),
                            Colors.transparent,
                          ],
                        ),
                      ),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [
                                  Color(0xFFF59E0B),
                                  Color(0xFFFDE047),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(999),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFFBBF24)
                                      .withValues(alpha: 0.45),
                                  blurRadius: 10,
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.emoji_events_rounded,
                                  size: 15,
                                  color: Color(0xFF0F172A),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  bannerTitle,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.0,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          // Winner Avatar + Character Showcase
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Stack(
                                clipBehavior: Clip.none,
                                alignment: Alignment.topCenter,
                                children: [
                                  AnimatedBuilder(
                                    animation: _glowController,
                                    builder: (context, child) {
                                      final double scale =
                                          1.0 + 0.04 * _glowController.value;
                                      return Transform.scale(
                                        scale: scale,
                                        child: child,
                                      );
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(3),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(22),
                                        gradient: const LinearGradient(
                                          colors: [
                                            Color(0xFFFDE047),
                                            Color(0xFFF59E0B),
                                          ],
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: const Color(0xFFFBBF24)
                                                .withValues(alpha: 0.5),
                                            blurRadius: 16,
                                          ),
                                        ],
                                      ),
                                      child: PlayerAvatarBadge(
                                        avatar: widget.winner.avatar,
                                        color: widget.winner.color,
                                        size: 68,
                                        isCurrentTurn: true,
                                        isBot: widget.winner.isBot,
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    top: -14,
                                    child: Transform.rotate(
                                      angle: -0.08,
                                      child: const Icon(
                                        Icons.workspace_premium_rounded,
                                        color: Color(0xFFFDE047),
                                        size: 26,
                                        shadows: [
                                          Shadow(
                                            color: Colors.black54,
                                            blurRadius: 6,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 14),
                              Container(
                                width: 76,
                                height: 76,
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  color: const Color(0xFF0F172A)
                                      .withValues(alpha: 0.55),
                                  border: Border.all(
                                    color: winnerColor.withValues(alpha: 0.8),
                                    width: 1.6,
                                  ),
                                ),
                                child: TokenFigurine(
                                  archetype: winnerStyle,
                                  color: widget.winner.color,
                                  size: 62,
                                  isMovable: true,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            '${widget.winner.name} Wins!',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: 0.3,
                              shadows: [
                                Shadow(color: Colors.black45, blurRadius: 8),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'All 4 ${winnerStyle.displayName} tokens reached home!',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Colors.white70,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Standings Leaderboard
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F172A)
                                .withValues(alpha: 0.58),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.14),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(bottom: 8),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.leaderboard_rounded,
                                      size: 15,
                                      color: Color(0xFFFCD34D),
                                    ),
                                    SizedBox(width: 6),
                                    Text(
                                      'MATCH STANDINGS',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.8,
                                        color: Color(0xFFFCD34D),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              for (int i = 0; i < standings.length; i++)
                                _StandingRow(
                                  rank: i + 1,
                                  player: standings[i],
                                  isWinner: standings[i].color ==
                                      widget.winner.color,
                                  isYou: widget.isOnline &&
                                      widget.localPlayerColor ==
                                          standings[i].color,
                                  progressFraction:
                                      _totalProgress(standings[i]) / 228.0,
                                  stats: widget.matchStats?[standings[i].color],
                                  badgeLabel: _badgeFor(standings[i].color, standings),
                                  isRematchReady: widget.isOnline &&
                                      widget.rematchReadyColors
                                          .contains(standings[i].color),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const Divider(height: 1, color: Colors.white12),
                    // Action Buttons
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.3),
                                ),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: widget.onViewBoard,
                              icon: const Icon(
                                Icons.visibility_rounded,
                                size: 18,
                              ),
                              label: const Text(
                                'View Board',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                          if (widget.canRestart) ...[
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFFFBBF24),
                                  foregroundColor: const Color(0xFF0F172A),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: widget.onPlayAgain,
                                icon: const Icon(
                                  Icons.replay_rounded,
                                  size: 18,
                                ),
                                label: Text(
                                  widget.isOnline &&
                                          widget.rematchReadyColors.isNotEmpty
                                      ? 'Play Again (${widget.rematchReadyColors.length} ready)'
                                      : 'Play Again',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ),
                          ] else if (widget.isOnline &&
                              widget.localPlayerColor != null &&
                              widget.onToggleRematchReady != null) ...[
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: widget.rematchReadyColors
                                          .contains(widget.localPlayerColor)
                                      ? const Color(0xFF22C55E)
                                      : const Color(0xFFFBBF24),
                                  foregroundColor: const Color(0xFF0F172A),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: widget.onToggleRematchReady,
                                icon: Icon(
                                  widget.rematchReadyColors
                                          .contains(widget.localPlayerColor)
                                      ? Icons.check_circle_rounded
                                      : Icons.how_to_vote_rounded,
                                  size: 18,
                                ),
                                label: Text(
                                  widget.rematchReadyColors
                                          .contains(widget.localPlayerColor)
                                      ? 'Ready!'
                                      : 'Rematch?',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (!widget.canRestart)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: Text(
                          'Waiting for host to start another round...',
                          style: TextStyle(
                            color: Colors.white60,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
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
    );
  }
  String? _badgeFor(LudoColor color, List<Player> standings) {
    final map = widget.matchStats;
    if (map == null) return null;
    final mine = map[color];
    if (mine == null) return null;

    int maxCaptures = 0;
    int maxSixes = 0;
    for (final p in standings) {
      final s = map[p.color];
      if (s == null) continue;
      if (s.captures > maxCaptures) maxCaptures = s.captures;
      if (s.sixesRolled > maxSixes) maxSixes = s.sixesRolled;
    }

    if (maxCaptures > 0 && mine.captures == maxCaptures) {
      return 'Bounty Hunter';
    }
    if (maxSixes > 0 && mine.sixesRolled == maxSixes) {
      return 'Lucky Six';
    }
    return null;
  }
}

class _StandingRow extends StatelessWidget {
  final int rank;
  final Player player;
  final bool isWinner;
  final bool isYou;
  final double progressFraction;
  final PlayerMatchStats? stats;
  final String? badgeLabel;
  final bool isRematchReady;

  const _StandingRow({
    required this.rank,
    required this.player,
    required this.isWinner,
    required this.isYou,
    required this.progressFraction,
    this.stats,
    this.badgeLabel,
    this.isRematchReady = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color teamColor = BoardCoordinates.primaryColor(player.color);
    final int homeCount = player.tokens.where((t) => t.isFinished).length;
    final int percent = (progressFraction.clamp(0.0, 1.0) * 100).round();

    final (String rankLabel, Color rankBg, Color rankFg) = switch (rank) {
      1 => ('1st', const Color(0xFFFBBF24), const Color(0xFF0F172A)),
      2 => ('2nd', const Color(0xFFE2E8F0), const Color(0xFF0F172A)),
      3 => ('3rd', const Color(0xFFD97706), Colors.white),
      _ => ('${rank}th', Colors.white12, Colors.white70),
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: BoxDecoration(
        color: isWinner
            ? teamColor.withValues(alpha: 0.18)
            : Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isWinner
              ? const Color(0xFFFBBF24).withValues(alpha: 0.7)
              : Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: rankBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              rankLabel,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
                color: rankFg,
              ),
            ),
          ),
          const SizedBox(width: 8),
          PlayerAvatarBadge(
            avatar: player.avatar,
            color: player.color,
            size: 30,
            isCurrentTurn: isWinner,
            isBot: player.isBot,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        player.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (isYou) ...[
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFBBF24),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'YOU',
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                    ],
                    if (badgeLabel != null) ...[
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: badgeLabel == 'Bounty Hunter'
                              ? const Color(0xFFEF4444).withValues(alpha: 0.85)
                              : const Color(0xFF38BDF8).withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          badgeLabel!,
                          style: const TextStyle(
                            fontSize: 8,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                    if (isRematchReady) ...[
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF22C55E),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'READY',
                          style: TextStyle(
                            fontSize: 8,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progressFraction.clamp(0.0, 1.0),
                    minHeight: 5,
                    backgroundColor: Colors.white12,
                    valueColor: AlwaysStoppedAnimation<Color>(teamColor),
                  ),
                ),
                if (stats != null &&
                    (stats!.captures > 0 ||
                        stats!.sixesRolled > 0 ||
                        stats!.doublesRolled > 0)) ...[
                  const SizedBox(height: 3),
                  Text(
                    [
                      if (stats!.captures > 0) '${stats!.captures} KO',
                      if (stats!.sixesRolled > 0) '${stats!.sixesRolled}×6',
                      if (stats!.doublesRolled > 0)
                        '${stats!.doublesRolled} dbl',
                    ].join(' · '),
                    style: const TextStyle(
                      fontSize: 9.5,
                      color: Colors.white60,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$homeCount/4 home',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: isWinner ? const Color(0xFFFDE047) : Colors.white,
                ),
              ),
              Text(
                '$percent%',
                style: const TextStyle(
                  fontSize: 10,
                  color: Colors.white60,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VictoryBackdropPainter extends CustomPainter {
  final double confettiProgress;
  final double glowPulse;
  final Color winnerColor;

  const _VictoryBackdropPainter({
    required this.confettiProgress,
    required this.glowPulse,
    required this.winnerColor,
  });

  static const List<Color> _confettiPalette = [
    Color(0xFFFDE047),
    Color(0xFF38BDF8),
    Color(0xFFF472B6),
    Color(0xFF4ADE80),
    Color(0xFFFB923C),
    Color(0xFFFFFFFF),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    // Rotating soft radial rays behind champion avatar
    final Offset haloCenter = Offset(size.width * 0.5, 112);
    final Paint rayPaint = Paint()
      ..color = const Color(0xFFFDE047)
          .withValues(alpha: 0.06 + 0.04 * glowPulse);
    canvas.save();
    canvas.translate(haloCenter.dx, haloCenter.dy);
    canvas.rotate(confettiProgress * math.pi * 2);
    for (int i = 0; i < 12; i++) {
      final double a = i * (math.pi / 6);
      final Path ray = Path()
        ..moveTo(0, 0)
        ..lineTo(math.cos(a - 0.11) * 180, math.sin(a - 0.11) * 180)
        ..lineTo(math.cos(a + 0.11) * 180, math.sin(a + 0.11) * 180)
        ..close();
      canvas.drawPath(ray, rayPaint);
    }
    canvas.restore();

    // Subtle winner-colored halo
    canvas.drawCircle(
      haloCenter,
      90,
      Paint()
        ..shader = RadialGradient(
          colors: [
            winnerColor.withValues(alpha: 0.22 + 0.08 * glowPulse),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: haloCenter, radius: 90)),
    );

    // 28 deterministic drifting confetti ribbons
    for (int i = 0; i < 28; i++) {
      final double seedX = ((i * 73) % 100) / 100.0;
      final double seedY = ((i * 41) % 100) / 100.0;
      final double speed = 1.0 + (i % 3) * 0.35;
      final double yFrac = (seedY + confettiProgress * speed) % 1.0;
      final double x = seedX * size.width +
          math.sin(confettiProgress * math.pi * 2 + i) * 12;
      final double y = yFrac * size.height;

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(confettiProgress * math.pi * 4 + i * 0.7);
      final Color c = _confettiPalette[i % _confettiPalette.length]
          .withValues(alpha: 0.62);
      if (i % 3 == 0) {
        canvas.drawCircle(Offset.zero, 2.8, Paint()..color = c);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-4, -2, 8, 4),
            const Radius.circular(1.5),
          ),
          Paint()..color = c,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _VictoryBackdropPainter oldDelegate) {
    return oldDelegate.confettiProgress != confettiProgress ||
        oldDelegate.glowPulse != glowPulse ||
        oldDelegate.winnerColor != winnerColor;
  }
}
