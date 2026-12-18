import 'package:ludo_game/models/cosmetics.dart';
import 'token.dart';

class Player {
  final LudoColor color;
  String name;
  final List<LudoToken> tokens;
  bool isBot;
  bool isActive;
  bool isConnected;
  String? clientId;
  PlayerAvatar avatar;
  DiceStyle diceStyle;

  Player({
    required this.color,
    required this.name,
    this.isBot = false,
    this.isActive = true,
    this.isConnected = true,
    this.clientId,
    PlayerAvatar? avatar,
    this.diceStyle = DiceStyle.classic,
  })  : avatar = avatar ?? PlayerAvatar.defaultForColor(color, isBot: isBot),
        tokens = List.generate(
          4,
          (index) => LudoToken(id: index, color: color),
        );

  bool get hasWon => isActive && tokens.every((token) => token.isFinished);
}
