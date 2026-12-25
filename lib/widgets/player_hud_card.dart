import 'dart:async';
import 'dart:math';
import 'package:ludo_game/logic/board_coordinates.dart';
import 'package:ludo_game/models/match_stats.dart';
import 'package:ludo_game/models/player.dart';
import 'package:ludo_game/widgets/player_avatar_widget.dart';
import 'package:ludo_game/widgets/styled_dice_face.dart';
import 'package:material_ui/material_ui.dart';

class PlayerHudCard extends StatefulWidget {
  final Player player;
  final bool isCurrentTurn;
  final bool alignRight;
  final bool useDoubleDice;
  final int? diceValue;
  final int? dieOne;
  final int? dieTwo;
  final List<int> remainingDice;
  final int? selectedDieIndex;
  final bool canRoll;
  final bool canPickDie;
  final bool isLocalPlayer;
  final bool isOnlineMode;
  final EmoteEvent? activeEmote;
  final VoidCallback onRoll;
  final void Function(int index)? onSelectDie;

  const PlayerHudCard({
    super.key,
    required this.player,
    required this.isCurrentTurn,
    required this.alignRight,
    required this.useDoubleDice,
    required this.diceValue,
    required this.dieOne,
    required this.dieTwo,
    required this.remainingDice,
    required this.selectedDieIndex,
    required this.canRoll,
    required this.canPickDie,
    this.isLocalPlayer = false,
    this.isOnlineMode = false,
    this.activeEmote,
    required this.onRoll,
    this.onSelectDie,
  });

  @override
  State<PlayerHudCard> createState() => _PlayerHudCardState();
}

class _PlayerHudCardState extends State<PlayerHudCard>
    with SingleTickerProviderStateMixin {
  final Random _rng = Random();
  late final AnimationController _bounceController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );

  Timer? _shuffleTimer;
  int _animDieOne = 6;
  int _animDieTwo = 6;
  bool _isShuffling = false;

  int get _resolvedDieOne => (widget.dieOne ?? widget.diceValue ?? 6).clamp(1, 6);
  int get _resolvedDieTwo => (widget.dieTwo ?? 6).clamp(1, 6);

  int get _finishedCount =>
      widget.player.tokens.where((t) => t.isFinished).length;

  @override
  void initState() {
    super.initState();
    _animDieOne = _resolvedDieOne;
    _animDieTwo = _resolvedDieTwo;
  }

  @override
  void didUpdateWidget(covariant PlayerHudCard oldWidget) {
    super.didUpdateWidget(oldWidget);

    final bool startedNewRoll = widget.isCurrentTurn &&
        widget.diceValue != null &&
        (widget.dieOne != oldWidget.dieOne ||
            widget.dieTwo != oldWidget.dieTwo ||
            widget.diceValue != oldWidget.diceValue);

    if (startedNewRoll) {
      _startShuffle(_resolvedDieOne, _resolvedDieTwo);
    } else if (!_isShuffling) {
      _animDieOne = _resolvedDieOne;
      _animDieTwo = _resolvedDieTwo;
    }
  }

  void _startShuffle(int targetOne, int targetTwo) {
    _shuffleTimer?.cancel();
    _isShuffling = true;
    _bounceController.forward(from: 0);

    int ticks = 0;
    const int maxTicks = 4;

    setState(() {
      _animDieOne = _rng.nextInt(6) + 1;
      _animDieTwo = _rng.nextInt(6) + 1;
    });

    _shuffleTimer = Timer.periodic(const Duration(milliseconds: 45), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      ticks++;
      if (ticks >= maxTicks) {
        timer.cancel();
        setState(() {
          _animDieOne = targetOne;
          _animDieTwo = targetTwo;
          _isShuffling = false;
        });
      } else {
        setState(() {
          _animDieOne = _rng.nextInt(6) + 1;
          _animDieTwo = _rng.nextInt(6) + 1;
        });
      }
    });
  }

  @override
  void dispose() {
    _shuffleTimer?.cancel();
    _bounceController.dispose();
    super.dispose();
  }

  bool _isDieSpent(int dieIndex, int face) {
    if (!widget.isCurrentTurn || !widget.useDoubleDice) return false;
    if (widget.canRoll || widget.remainingDice.isEmpty) return false;
    return !widget.remainingDice.contains(face);
  }

  String _headerStatusText() {
    if (!widget.player.isActive) return 'OFF';
    if (widget.player.isBot) {
      return widget.canRoll ? 'BOT ROLL' : 'BOT MOVE';
    }
    if (widget.isOnlineMode && !widget.isLocalPlayer) {
      return widget.canRoll ? 'WAIT' : 'TURN';
    }
    if (widget.canRoll) return 'ROLL';
    if (widget.remainingDice.isNotEmpty) return 'PICK';
    return 'TURN';
  }

  Widget _buildAvatar() {
    return PlayerAvatarBadge(
      avatar: widget.player.avatar,
      color: widget.player.color,
      size: 32,
      isCurrentTurn: widget.isCurrentTurn,
      isBot: widget.player.isBot,
    );
  }

  Widget _buildDieSlot({
    required int dieIndex,
    required int face,
  }) {
    if (!widget.isCurrentTurn) {
      return Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: const Color(0xFF1E3A8A).withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.14),
          ),
        ),
      );
    }

    final bool isSelected = widget.selectedDieIndex == dieIndex;
    final bool isSpent = _isDieSpent(dieIndex, face);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) {
        if (widget.canRoll) {
          widget.onRoll();
        } else if (widget.canPickDie && !isSpent && widget.onSelectDie != null) {
          widget.onSelectDie!(dieIndex);
        }
      },
      child: AnimatedBuilder(
        animation: _bounceController,
        builder: (context, child) {
          final double v =
              Curves.easeOutBack.transform(_bounceController.value);
          final double scale = _isShuffling ? 1.0 + 0.08 * sin(v * pi) : 1.0;
          return Transform.scale(scale: scale, child: child);
        },
        child: StyledDiceFace(
          value: face,
          style: widget.player.diceStyle,
          size: 30,
          isSelected: isSelected,
          isSpent: isSpent,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Color playerColor = BoardCoordinates.primaryColor(widget.player.color);
    final int d1 = _isShuffling ? _animDieOne : _resolvedDieOne;
    final int d2 = _isShuffling ? _animDieTwo : _resolvedDieTwo;

    final Widget topLine = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: playerColor,
            border: Border.all(color: Colors.white, width: 1),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          widget.isLocalPlayer
              ? '${widget.player.name.toUpperCase()} (YOU)'
              : widget.player.name.toUpperCase(),
          style: const TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.4,
            color: Colors.white,
          ),
        ),
        if (widget.isOnlineMode && !widget.player.isBot && widget.player.isActive) ...[
          const SizedBox(width: 4),
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.player.isConnected
                  ? const Color(0xFF4ADE80)
                  : const Color(0xFFF59E0B),
            ),
          ),
        ],
        const SizedBox(width: 6),
        if (!widget.player.isActive)
          const Text(
            'OFF',
            style: TextStyle(
              fontSize: 8.5,
              fontWeight: FontWeight.w700,
              color: Colors.white54,
            ),
          )
        else if (widget.isCurrentTurn)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: const Color(0xFFFBBF24),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              _headerStatusText(),
              style: const TextStyle(
                fontSize: 8.5,
                fontWeight: FontWeight.w900,
                color: Color(0xFF0F172A),
              ),
            ),
          )
        else
          Text(
            '$_finishedCount/4',
            style: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: Colors.white70,
            ),
          ),
      ],
    );

    final Widget diceGroup = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildDieSlot(dieIndex: 0, face: d1),
        if (widget.useDoubleDice) ...[
          const SizedBox(width: 4),
          _buildDieSlot(dieIndex: 1, face: d2),
        ],
      ],
    );

    final Widget bottomRow = widget.alignRight
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              diceGroup,
              const SizedBox(width: 6),
              _buildAvatar(),
            ],
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildAvatar(),
              const SizedBox(width: 6),
              diceGroup,
            ],
          );

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: widget.player.isActive ? 1.0 : 0.42,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: widget.isCurrentTurn
                ? [const Color(0xFF2563EB), const Color(0xFF1E3A8A)]
                : [
                    const Color(0xFF1D4ED8).withValues(alpha: 0.75),
                    const Color(0xFF172554).withValues(alpha: 0.88),
                  ],
          ),
          border: Border.all(
            color: widget.isCurrentTurn
                ? const Color(0xFFFCD34D)
                : Colors.white.withValues(alpha: 0.25),
            width: widget.isCurrentTurn ? 1.8 : 1.0,
          ),
          boxShadow: widget.isCurrentTurn
              ? [
                  BoxShadow(
                    color: const Color(0xFFFBBF24).withValues(alpha: 0.35),
                    blurRadius: 8,
                  ),
                ]
              : null,
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: widget.alignRight
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                topLine,
                const SizedBox(height: 4),
                bottomRow,
              ],
            ),
            if (widget.activeEmote != null)
              Positioned(
                top: -22,
                left: widget.alignRight ? null : 0,
                right: widget.alignRight ? 0 : null,
                child: IgnorePointer(
                  child: Container(
                    key: ValueKey('emote_${widget.activeEmote!.id}'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: const Color(0xFFFCD34D),
                        width: 1.4,
                      ),
                      boxShadow: const [
                        BoxShadow(color: Colors.black45, blurRadius: 6),
                      ],
                    ),
                    child: Text(
                      widget.activeEmote!.text,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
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
}