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
  ufo;

  String get displayName {
    switch (this) {
      case TokenArchetype.classic:
        return 'Classic Disc';
      case TokenArchetype.runner:
        return 'Silent Blades';
      case TokenArchetype.dragon:
        return 'Fire Drake';
      case TokenArchetype.robot:
        return 'Mecha Bot';
      case TokenArchetype.ufo:
        return 'Alien UFO';
    }
  }

  String get tagline {
    switch (this) {
      case TokenArchetype.classic:
        return '3D glossy Ludo crown';
      case TokenArchetype.runner:
        return 'Dual-dagger agile dash';
      case TokenArchetype.dragon:
        return 'Winged flame leap';
      case TokenArchetype.robot:
        return 'Armored power stomp';
      case TokenArchetype.ufo:
        return 'Anti-gravity saucer';
    }
  }

  String? get assetPath {
    switch (this) {
      case TokenArchetype.classic:
        return null;
      case TokenArchetype.runner:
        return 'assets/tokens/runner.png';
      case TokenArchetype.dragon:
        return 'assets/tokens/dragon.png';
      case TokenArchetype.robot:
        return 'assets/tokens/robot.png';
      case TokenArchetype.ufo:
        return 'assets/tokens/ufo.png';
    }
  }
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
