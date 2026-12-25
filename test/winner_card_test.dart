import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_game/models/match_stats.dart';
import 'package:ludo_game/models/player.dart';
import 'package:ludo_game/models/token.dart';
import 'package:ludo_game/widgets/winner_card_dialog.dart';
import 'package:material_ui/material_ui.dart';

List<Player> _makeSamplePlayers() {
  final red = Player(color: LudoColor.red, name: 'Red', isBot: false);
  for (final token in red.tokens) {
    token.stepIndex = 56;
  }

  final blue = Player(color: LudoColor.blue, name: 'Blue', isBot: false);
  blue.tokens[0].stepIndex = 56;
  blue.tokens[1].stepIndex = 56;
  blue.tokens[2].stepIndex = 40;
  blue.tokens[3].stepIndex = 10;

  final green = Player(color: LudoColor.green, name: 'Green', isBot: true);
  green.tokens[0].stepIndex = 56;
  green.tokens[1].stepIndex = 12;

  final yellow = Player(color: LudoColor.yellow, name: 'Yellow', isBot: true);
  yellow.tokens[0].stepIndex = 5;

  return [red, green, yellow, blue];
}

void main() {
  testWidgets('WinnerCardDialog renders winner, standings, and actions for host',
      (WidgetTester tester) async {
    final players = _makeSamplePlayers();
    final winner = players.first;
    bool viewedBoard = false;
    bool playedAgain = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WinnerCardDialog(
            winner: winner,
            players: players,
            canRestart: true,
            isOnline: true,
            localPlayerColor: LudoColor.red,
            onViewBoard: () => viewedBoard = true,
            onPlayAgain: () => playedAgain = true,
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('VICTORY! YOU WON!'), findsOneWidget);
    expect(find.text('Red'), findsWidgets);
    expect(find.text('MATCH STANDINGS'), findsOneWidget);
    expect(find.text('YOU'), findsOneWidget);
    expect(find.text('4/4 home'), findsOneWidget);
    expect(find.text('2/4 home'), findsOneWidget);
    expect(find.text('View Board'), findsOneWidget);
    expect(find.text('Play Again'), findsOneWidget);

    await tester.tap(find.text('View Board'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(viewedBoard, isTrue);

    await tester.tap(find.text('Play Again'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(playedAgain, isTrue);
  });

  testWidgets('WinnerCardDialog hides Play Again when guest cannot restart',
      (WidgetTester tester) async {
    final players = _makeSamplePlayers();
    final winner = players.first;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WinnerCardDialog(
            winner: winner,
            players: players,
            canRestart: false,
            isOnline: true,
            localPlayerColor: LudoColor.blue,
            onViewBoard: () {},
            onPlayAgain: () {},
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('CHAMPION CROWNED'), findsOneWidget);
    expect(find.text('View Board'), findsOneWidget);
    expect(find.text('Play Again'), findsNothing);
  });

  testWidgets('WinnerCardDialog shows BOT VICTORY badge for bot winner',
      (WidgetTester tester) async {
    final players = _makeSamplePlayers();
    final botWinner = players[1]; // Green (bot)
    for (final token in botWinner.tokens) {
      token.stepIndex = 56;
    }

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WinnerCardDialog(
            winner: botWinner,
            players: players,
            canRestart: true,
            isOnline: false,
            onViewBoard: () {},
            onPlayAgain: () {},
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('BOT VICTORY'), findsOneWidget);
    expect(find.text('Play Again'), findsOneWidget);
  });

  testWidgets('WinnerCardDialog displays match stat badges and counters',
      (WidgetTester tester) async {
    final players = _makeSamplePlayers();
    final stats = {
      LudoColor.red: PlayerMatchStats(captures: 3, sixesRolled: 2),
      LudoColor.blue: PlayerMatchStats(captures: 1, sixesRolled: 5),
      LudoColor.green: PlayerMatchStats(),
      LudoColor.yellow: PlayerMatchStats(),
    };

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WinnerCardDialog(
            winner: players.first,
            players: players,
            canRestart: true,
            isOnline: false,
            matchStats: stats,
            onViewBoard: () {},
            onPlayAgain: () {},
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('Bounty Hunter'), findsOneWidget);
    expect(find.text('Lucky Six'), findsOneWidget);
    expect(find.text('3 KO · 2×6'), findsOneWidget);
    expect(find.text('1 KO · 5×6'), findsOneWidget);
  });

  testWidgets('WinnerCardDialog renders Rematch ready pills and guest toggle',
      (WidgetTester tester) async {
    final players = _makeSamplePlayers();
    bool toggled = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WinnerCardDialog(
            winner: players.first,
            players: players,
            canRestart: false,
            isOnline: true,
            localPlayerColor: LudoColor.blue,
            rematchReadyColors: const {LudoColor.red},
            onToggleRematchReady: () => toggled = true,
            onViewBoard: () {},
            onPlayAgain: () {},
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('READY'), findsOneWidget);
    expect(find.text('Rematch?'), findsOneWidget);

    await tester.tap(find.text('Rematch?'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(toggled, isTrue);
  });
}
