import 'dart:async';
import 'dart:math';
import 'package:material_ui/material_ui.dart';

class DiceWidget extends StatefulWidget {
  final int? value;
  final int? secondaryValue;
  final List<int> remainingDice;
  final int? selectedDieIndex;
  final bool useDoubleDice;
  final String playerName;
  final Color activeColor;
  final bool canRoll;
  final bool canPickDie;
  final bool isBotTurn;
  final VoidCallback onRoll;
  final void Function(int index)? onSelectDie;

  const DiceWidget({
    super.key,
    required this.value,
    this.secondaryValue,
    this.remainingDice = const [],
    this.selectedDieIndex,
    this.useDoubleDice = false,
    required this.playerName,
    required this.activeColor,
    required this.canRoll,
    this.canPickDie = false,
    required this.isBotTurn,
    required this.onRoll,
    this.onSelectDie,
  });

  @override
  State<DiceWidget> createState() => _DiceWidgetState();
}

class _DiceWidgetState extends State<DiceWidget>
    with SingleTickerProviderStateMixin {
  final Random _rng = Random();
  late final AnimationController _bounceController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
  );

  Timer? _shuffleTimer;
  int _primaryFace = 6;
  int _secondaryFace = 6;
  bool _isShuffling = false;

  int get _resolvedPrimary {
    if (widget.value == null) return _primaryFace;
    if (widget.useDoubleDice && widget.secondaryValue != null) {
      final int diff = widget.value! - widget.secondaryValue!;
      if (diff >= 1 && diff <= 6) return diff;
    }
    return widget.value!.clamp(1, 6);
  }

  int get _resolvedSecondary =>
      (widget.secondaryValue ?? _secondaryFace).clamp(1, 6);

  @override
  void initState() {
    super.initState();
    _primaryFace = _resolvedPrimary;
    _secondaryFace = _resolvedSecondary;
  }

  @override
  void didUpdateWidget(covariant DiceWidget oldWidget) {
    super.didUpdateWidget(oldWidget);

    final bool changedRoll = widget.value != oldWidget.value ||
        widget.secondaryValue != oldWidget.secondaryValue ||
        widget.useDoubleDice != oldWidget.useDoubleDice;

    if (changedRoll && widget.value != null) {
      _startShuffle(_resolvedPrimary, _resolvedSecondary);
    } else if (!_isShuffling) {
      _primaryFace = _resolvedPrimary;
      _secondaryFace = _resolvedSecondary;
    }
  }

  void _startShuffle(int targetPrimary, int targetSecondary) {
    _shuffleTimer?.cancel();
    _isShuffling = true;
    _bounceController.forward(from: 0);

    int ticks = 0;
    const int maxTicks = 5;

    setState(() {
      _primaryFace = _rng.nextInt(6) + 1;
      _secondaryFace = _rng.nextInt(6) + 1;
    });

    _shuffleTimer = Timer.periodic(const Duration(milliseconds: 50), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      ticks++;
      if (ticks >= maxTicks) {
        timer.cancel();
        setState(() {
          _primaryFace = targetPrimary;
          _secondaryFace = targetSecondary;
          _isShuffling = false;
        });
      } else {
        setState(() {
          _primaryFace = _rng.nextInt(6) + 1;
          _secondaryFace = _rng.nextInt(6) + 1;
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
    if (!widget.useDoubleDice) return false;
    if (widget.canRoll || widget.remainingDice.isEmpty) return false;

    // Count how many times `face` appears in remainingDice vs total rolled faces.
    final int remCount = widget.remainingDice.where((v) => v == face).length;
    if (dieIndex == 0) {
      return remCount == 0;
    }
    final int sameAsFirst = (_resolvedPrimary == _resolvedSecondary) ? 1 : 0;
    return remCount <= sameAsFirst && _resolvedPrimary == _resolvedSecondary
        ? remCount == 0
        : remCount == 0;
  }

  Widget _buildDieBox({
    required int dieIndex,
    required int face,
  }) {
    final bool isSelected = widget.selectedDieIndex == dieIndex;
    final bool isSpent = _isDieSpent(dieIndex, face);

    return GestureDetector(
      onTap: () {
        if (widget.canRoll) {
          widget.onRoll();
        } else if (widget.canPickDie && !isSpent && widget.onSelectDie != null) {
          widget.onSelectDie!(dieIndex);
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        width: 72,
        height: 72,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isSpent ? const Color(0xFFF1F5F9) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF0F172A)
                : (isSpent ? Colors.black26 : widget.activeColor),
            width: isSelected ? 3.2 : (widget.canRoll ? 2.5 : 1.6),
          ),
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? widget.activeColor.withValues(alpha: 0.35)
                  : widget.activeColor.withValues(alpha: isSpent ? 0.06 : 0.22),
              blurRadius: isSelected ? 12 : 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Opacity(
          opacity: isSpent ? 0.35 : 1.0,
          child: _DicePips(
            value: face,
            pipColor: widget.activeColor,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final int d1 = _isShuffling ? _primaryFace : _resolvedPrimary;
    final int d2 = _isShuffling ? _secondaryFace : _resolvedSecondary;

    String caption;
    if (widget.isBotTurn) {
      caption = 'Bot playing...';
    } else if (_isShuffling) {
      caption = 'Rolling...';
    } else if (widget.canRoll) {
      caption = widget.useDoubleDice
          ? 'Tap dice to roll (2 dice)'
          : 'Tap dice to roll';
    } else if (widget.useDoubleDice && widget.remainingDice.isNotEmpty) {
      final int? chosen = widget.selectedDieIndex == 0
          ? d1
          : (widget.selectedDieIndex == 1 ? d2 : null);
      caption = chosen != null
          ? 'Selected $chosen — tap a token'
          : 'Remaining: ${widget.remainingDice.join(' & ')} (tap die or token)';
    } else if (widget.useDoubleDice && widget.value != null) {
      caption = 'Used $d1 & $d2';
    } else if (widget.value != null) {
      caption = 'Rolled $d1';
    } else {
      caption = 'Tap dice to roll';
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: widget.activeColor.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: widget.activeColor.withValues(alpha: 0.45),
            ),
          ),
          child: Text(
            widget.isBotTurn
                ? '${widget.playerName.toUpperCase()} (BOT)'
                : "${widget.playerName.toUpperCase()}'S TURN",
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
              color: widget.activeColor,
            ),
          ),
        ),
        const SizedBox(height: 10),
        AnimatedBuilder(
          animation: _bounceController,
          builder: (context, child) {
            final double v =
                Curves.easeOutBack.transform(_bounceController.value);
            final double scale = _isShuffling
                ? 1.0 + 0.10 * sin(v * pi)
                : 1.0 + 0.05 * sin(v * pi);
            final double angle = _isShuffling ? 0.10 * sin(v * pi * 2) : 0.0;

            return Transform.rotate(
              angle: angle,
              child: Transform.scale(
                scale: scale,
                child: child,
              ),
            );
          },
          child: widget.useDoubleDice
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildDieBox(dieIndex: 0, face: d1),
                    const SizedBox(width: 12),
                    _buildDieBox(dieIndex: 1, face: d2),
                  ],
                )
              : _buildDieBox(dieIndex: 0, face: d1),
        ),
        const SizedBox(height: 8),
        Text(
          caption,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.black54,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _DicePips extends StatelessWidget {
  final int value;
  final Color pipColor;

  const _DicePips({
    required this.value,
    required this.pipColor,
  });

  static const Map<int, List<(double, double)>> _layouts = {
    1: [(0.5, 0.5)],
    2: [(0.25, 0.25), (0.75, 0.75)],
    3: [(0.25, 0.25), (0.5, 0.5), (0.75, 0.75)],
    4: [(0.25, 0.25), (0.75, 0.25), (0.25, 0.75), (0.75, 0.75)],
    5: [
      (0.25, 0.25),
      (0.75, 0.25),
      (0.5, 0.5),
      (0.25, 0.75),
      (0.75, 0.75),
    ],
    6: [
      (0.25, 0.22),
      (0.75, 0.22),
      (0.25, 0.50),
      (0.75, 0.50),
      (0.25, 0.78),
      (0.75, 0.78),
    ],
  };

  @override
  Widget build(BuildContext context) {
    final List<(double, double)> pips =
        _layouts[value.clamp(1, 6)] ?? _layouts[6]!;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double pipSize = constraints.maxWidth * 0.21;
        return Stack(
          children: [
            for (final (px, py) in pips)
              Positioned(
                left: px * constraints.maxWidth - pipSize * 0.5,
                top: py * constraints.maxHeight - pipSize * 0.5,
                width: pipSize,
                height: pipSize,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: pipColor,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}