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
  headless,
  reaper,
  brawler,
  starfish;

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
      case TokenArchetype.headless:
        return 'No-Head Ned';
      case TokenArchetype.reaper:
        return 'Scythe Guy';
      case TokenArchetype.brawler:
        return 'Timber Cat';
      case TokenArchetype.starfish:
        return 'Reef Star';
    }
  }

  String get tagline {
    switch (this) {
      case TokenArchetype.classic:
        return '3D glossy Ludo crown';
      case TokenArchetype.runner:
        return 'Dual-dagger sprint & slash';
      case TokenArchetype.dragon:
        return 'Winged flight & fire breath';
      case TokenArchetype.robot:
        return 'Mech march & laser strike';
      case TokenArchetype.ufo:
        return 'Anti-gravity beam saucer';
      case TokenArchetype.headless:
        return 'Phantom gallop & pumpkin blast';
      case TokenArchetype.reaper:
        return 'Spectral glide & scythe cleave';
      case TokenArchetype.brawler:
        return 'Fierce dash & timber smash';
      case TokenArchetype.starfish:
        return 'Snorkel sprint & tidal splash';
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
      case TokenArchetype.headless:
        return 'assets/tokens/headless.png';
      case TokenArchetype.reaper:
        return 'assets/tokens/reaper.png';
      case TokenArchetype.brawler:
        return 'assets/tokens/brawler.png';
      case TokenArchetype.starfish:
        return 'assets/tokens/starfish.png';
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
