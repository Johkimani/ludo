import 'package:ludo_game/models/token.dart';

enum DiceStyle {
  classic,
  bluefire,
  sweetheart,
  moonlace,
  paw;

  String get displayName {
    switch (this) {
      case DiceStyle.classic:
        return 'Classic Ivory';
      case DiceStyle.bluefire:
        return 'Bluefire Ice';
      case DiceStyle.sweetheart:
        return 'Sweetheart Pink';
      case DiceStyle.moonlace:
        return 'Moonlace Silver';
      case DiceStyle.paw:
        return 'Ludo Paw';
    }
  }

  String get tagline {
    switch (this) {
      case DiceStyle.classic:
        return 'Crisp warm tabletop pips';
      case DiceStyle.bluefire:
        return 'Frosted crystal & blue flame';
      case DiceStyle.sweetheart:
        return 'Glossy rose with gold hearts';
      case DiceStyle.moonlace:
        return 'Silver filigree & teal gems';
      case DiceStyle.paw:
        return '4-color rim & gold paws';
    }
  }

  static DiceStyle tryParse(
    String? raw, {
    DiceStyle fallback = DiceStyle.classic,
  }) {
    if (raw == null) return fallback;
    for (final value in DiceStyle.values) {
      if (value.name == raw) return value;
    }
    return fallback;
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

  String get displayName {
    switch (this) {
      case PlayerAvatar.duskDuelist:
        return 'Dusk Duelist';
      case PlayerAvatar.stormRider:
        return 'Storm Rider';
      case PlayerAvatar.emberStriker:
        return 'Ember Striker';
      case PlayerAvatar.knight:
        return 'Royal Knight';
      case PlayerAvatar.ninja:
        return 'Shadow Rogue';
      case PlayerAvatar.cyber:
        return 'Cyber Mech';
      case PlayerAvatar.flame:
        return 'Fire Drake';
      case PlayerAvatar.cat:
        return 'Timber Cat';
      case PlayerAvatar.reaper:
        return 'Scythe Lord';
      case PlayerAvatar.star:
        return 'Reef Star';
      case PlayerAvatar.bot:
        return 'Auto Bot';
    }
  }

  bool get isFullPortraitAsset {
    switch (this) {
      case PlayerAvatar.duskDuelist:
      case PlayerAvatar.stormRider:
      case PlayerAvatar.emberStriker:
        return true;
      default:
        return false;
    }
  }

  String? get spriteAssetPath {
    switch (this) {
      case PlayerAvatar.duskDuelist:
        return 'assets/avatars/dusk_duelist.png';
      case PlayerAvatar.stormRider:
        return 'assets/avatars/storm_rider.png';
      case PlayerAvatar.emberStriker:
        return 'assets/avatars/ember_striker.png';
      case PlayerAvatar.knight:
      case PlayerAvatar.bot:
        return null;
      case PlayerAvatar.ninja:
        return 'assets/tokens/runner.png';
      case PlayerAvatar.cyber:
        return 'assets/tokens/robot.png';
      case PlayerAvatar.flame:
        return 'assets/tokens/dragon.png';
      case PlayerAvatar.cat:
        return 'assets/tokens/brawler.png';
      case PlayerAvatar.reaper:
        return 'assets/tokens/reaper.png';
      case PlayerAvatar.star:
        return 'assets/tokens/starfish.png';
    }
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

  static PlayerAvatar tryParse(
    String? raw, {
    required LudoColor color,
    bool isBot = false,
  }) {
    if (raw != null) {
      for (final value in PlayerAvatar.values) {
        if (value.name == raw) return value;
      }
    }
    return defaultForColor(color, isBot: isBot);
  }
}
