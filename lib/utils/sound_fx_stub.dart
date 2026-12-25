import 'package:ludo_game/models/token.dart';

class SoundFx {
  static bool _muted = false;

  static bool get isMuted => _muted;

  static void init() {}

  static void toggleMute() {
    _muted = !_muted;
  }

  static void setMuted(bool muted) {
    _muted = muted;
  }

  static void playDiceRoll() {}
  static void playStep() {}
  static void playSafeStar() {}
  static void playHomeEntry() {}
  static void playVictory() {}
  static void playEmote() {}
  static void playCapture(TokenArchetype archetype) {}
}
