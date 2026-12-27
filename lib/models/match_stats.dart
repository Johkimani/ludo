import 'package:ludo_game/models/token.dart';

class PlayerMatchStats {
  int captures;
  int timesCaptured;
  int sixesRolled;
  int doublesRolled;
  int safeLandings;

  PlayerMatchStats({
    this.captures = 0,
    this.timesCaptured = 0,
    this.sixesRolled = 0,
    this.doublesRolled = 0,
    this.safeLandings = 0,
  });

  void reset() {
    captures = 0;
    timesCaptured = 0;
    sixesRolled = 0;
    doublesRolled = 0;
    safeLandings = 0;
  }

  PlayerMatchStats copy() => PlayerMatchStats(
        captures: captures,
        timesCaptured: timesCaptured,
        sixesRolled: sixesRolled,
        doublesRolled: doublesRolled,
        safeLandings: safeLandings,
      );
}

class EmoteEvent {
  final int id;
  final LudoColor color;
  final String text;
  final DateTime timestamp;

  const EmoteEvent({
    required this.id,
    required this.color,
    required this.text,
    required this.timestamp,
  });

  static const List<String> quickOptions = [
    '🔥',
    '😂',
    '👏',
    '😱',
    'Kua Mpole!',
    'Watch out!',
    'Nice One!',
    'Ala😂!',
  ];
}
