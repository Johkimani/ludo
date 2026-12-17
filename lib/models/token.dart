enum LudoColor {
  red,
  green,
  yellow,
  blue,
}

enum TokenArchetype {
  classic,
  runner,
  dragon,
  robot,
  ufo,
}

class CaptureBurstEvent {
  final int id;
  final LudoColor attackerColor;
  final TokenArchetype archetype;
  final int row;
  final int col;

  const CaptureBurstEvent({
    required this.id,
    required this.attackerColor,
    required this.archetype,
    required this.row,
    required this.col,
  });
}

class LudoToken {
  final LudoColor color;
  final int id;
  TokenArchetype archetype;

  /// -1 means in home yard, 0..50 outer track, 51..55 home stretch, 56 finished.
  int stepIndex;

  LudoToken({
    required this.color,
    required this.id,
    this.archetype = TokenArchetype.classic,
    this.stepIndex = -1,
  });

  bool get isInYard => stepIndex < 0;
  bool get isFinished => stepIndex >= 56;
}