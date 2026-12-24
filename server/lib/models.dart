enum LudoColor {
  red,
  green,
  yellow,
  blue;

  static LudoColor? tryParse(String? raw) {
    if (raw == null) return null;
    for (final value in LudoColor.values) {
      if (value.name == raw) return value;
    }
    return null;
  }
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

  static TokenArchetype? tryParse(String? raw) {
    if (raw == null) return null;
    for (final value in TokenArchetype.values) {
      if (value.name == raw) return value;
    }
    return null;
  }
}

enum DiceStyle {
  classic,
  bluefire,
  sweetheart,
  moonlace,
  paw;

  static DiceStyle? tryParse(String? raw) {
    if (raw == null) return null;
    for (final value in DiceStyle.values) {
      if (value.name == raw) return value;
    }
    return null;
  }
}

enum PlayerAvatar {
  duskDuelist,
  stormRider,
  emberStriker,
  knight,
  ninja,
  cyber,
  flame,
  cat,
  reaper,
  star,
  bot;

  static PlayerAvatar? tryParse(String? raw) {
    if (raw == null) return null;
    for (final value in PlayerAvatar.values) {
      if (value.name == raw) return value;
    }
    return null;
  }

  static PlayerAvatar defaultForColor(LudoColor color, {bool isBot = false}) {
    if (isBot) {
      switch (color) {
        case LudoColor.red:
          return PlayerAvatar.duskDuelist;
        case LudoColor.green:
          return PlayerAvatar.duskDuelist;
        case LudoColor.yellow:
          return PlayerAvatar.stormRider;
        case LudoColor.blue:
          return PlayerAvatar.emberStriker;
      }
    }
    switch (color) {
      case LudoColor.red:
        return PlayerAvatar.knight;
      case LudoColor.green:
        return PlayerAvatar.ninja;
      case LudoColor.yellow:
        return PlayerAvatar.flame;
      case LudoColor.blue:
        return PlayerAvatar.cyber;
    }
  }
}

enum BotDifficulty {
  medium,
  hard,
  expert;

  static BotDifficulty? tryParse(String? raw) {
    if (raw == null) return null;
    // Legacy clients may still send beginner; use Medium for them.
    if (raw == 'beginner') return BotDifficulty.medium;
    for (final value in BotDifficulty.values) {
      if (value.name == raw) return value;
    }
    return null;
  }
}

enum GameSpeed {
  slow,
  normal;

  static GameSpeed? tryParse(String? raw) {
    if (raw == null) return null;
    // Legacy clients may still send fast; use Normal for them.
    if (raw == 'fast') return GameSpeed.normal;
    for (final value in GameSpeed.values) {
      if (value.name == raw) return value;
    }
    return null;
  }
}

enum RoomPhase { lobby, playing, finished }

class TokenState {
  final LudoColor color;
  final int id;
  TokenArchetype archetype;
  int stepIndex;

  TokenState({
    required this.color,
    required this.id,
    this.archetype = TokenArchetype.classic,
    this.stepIndex = -1,
  });

  bool get isInYard => stepIndex < 0;
  bool get isFinished => stepIndex >= 56;

  Map<String, dynamic> toJson() => {
    'id': id,
    'stepIndex': stepIndex,
    'archetype': archetype.name,
  };
}

class PlayerSeat {
  final LudoColor color;
  String name;
  bool isBot;
  bool isActive;
  String? clientId;
  bool connected;
  PlayerAvatar avatar;
  DiceStyle diceStyle;
  final List<TokenState> tokens;

  PlayerSeat({
    required this.color,
    required this.name,
    this.isBot = true,
    this.isActive = true,
    this.clientId,
    this.connected = false,
    PlayerAvatar? avatar,
    this.diceStyle = DiceStyle.classic,
  }) : avatar = avatar ?? PlayerAvatar.defaultForColor(color, isBot: isBot),
       tokens = List.generate(
         4,
         (index) => TokenState(id: index, color: color),
       );

  bool get isHuman => !isBot && isActive && clientId != null;
  bool get hasWon => isActive && tokens.every((t) => t.isFinished);

  TokenArchetype get archetype =>
      tokens.isNotEmpty ? tokens.first.archetype : TokenArchetype.classic;

  set archetype(TokenArchetype value) {
    for (final token in tokens) {
      token.archetype = value;
    }
  }

  Map<String, dynamic> toJson() => {
    'color': color.name,
    'name': name,
    'isBot': isBot,
    'isActive': isActive,
    'clientId': clientId,
    'connected': connected,
    'archetype': archetype.name,
    'avatar': avatar.name,
    'diceStyle': diceStyle.name,
    'tokens': tokens.map((t) => t.toJson()).toList(),
  };
}

class CaptureBurst {
  final int id;
  final LudoColor attackerColor;
  final TokenArchetype archetype;
  final int row;
  final int col;

  const CaptureBurst({
    required this.id,
    required this.attackerColor,
    required this.archetype,
    required this.row,
    required this.col,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'attackerColor': attackerColor.name,
    'archetype': archetype.name,
    'row': row,
    'col': col,
  };
}

class RoomSettings {
  bool useDoubleDice;
  bool requireCaptureBeforeHome;
  bool bonusRollOnHomeEntry;
  BotDifficulty botDifficulty;
  GameSpeed gameSpeed;
  DiceStyle diceStyle;

  RoomSettings({
    this.useDoubleDice = false,
    this.requireCaptureBeforeHome = false,
    this.bonusRollOnHomeEntry = false,
    this.botDifficulty = BotDifficulty.medium,
    this.gameSpeed = GameSpeed.normal,
    this.diceStyle = DiceStyle.classic,
  });

  Map<String, dynamic> toJson() => {
    'useDoubleDice': useDoubleDice,
    'requireCaptureBeforeHome': requireCaptureBeforeHome,
    'bonusRollOnHomeEntry': bonusRollOnHomeEntry,
    'botDifficulty': botDifficulty.name,
    'gameSpeed': gameSpeed.name,
    'diceStyle': diceStyle.name,
  };
}
