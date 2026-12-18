import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_game/logic/game_controller.dart';
import 'package:ludo_game/models/cosmetics.dart';
import 'package:ludo_game/models/token.dart';

class _FixedRandom implements Random {
  final List<int> nextInts;
  int _idx = 0;

  _FixedRandom(this.nextInts);

  @override
  int nextInt(int max) {
    final int value = nextInts[_idx % nextInts.length];
    _idx++;
    return value % max;
  }

  @override
  bool nextBool() => false;

  @override
  double nextDouble() => 0.0;
}

void main() {
  group('GameController rules and bot difficulty', () {
    test('requireCaptureBeforeHome blocks home stretch until captured', () {
      final GameController controller = GameController();
      controller.setRequireCaptureBeforeHome(true);

      final LudoToken redToken = controller.players.first.tokens.first;
      redToken.stepIndex = 48;

      expect(controller.requireCaptureBeforeHome, isTrue);
      expect(controller.hasPlayerCaptured(LudoColor.red), isFalse);
    });

    test('opponent stack on a non-safe square blocks crossing and landing', () {
      final GameController controller = GameController(rng: _FixedRandom([2]));
      addTearDown(controller.dispose);

      final LudoToken redRunner = controller.players
          .firstWhere((player) => player.color == LudoColor.red)
          .tokens
          .first;
      final List<LudoToken> greenTokens = controller.players
          .firstWhere((player) => player.color == LudoColor.green)
          .tokens;
      redRunner.stepIndex = 0;
      // Green's step 41 maps to outer-track square 2, in red's path.
      greenTokens[0].stepIndex = 41;
      greenTokens[1].stepIndex = 41;

      controller.rollDice(); // 3 steps would cross and land beyond the stack.

      expect(controller.validTokensForCurrentTurn, isEmpty);
    });

    test('opponent barricade cannot be landed on or captured', () {
      final GameController controller = GameController(rng: _FixedRandom([0]));
      addTearDown(controller.dispose);

      final LudoToken redRunner = controller.players
          .firstWhere((player) => player.color == LudoColor.red)
          .tokens
          .first;
      final List<LudoToken> greenTokens = controller.players
          .firstWhere((player) => player.color == LudoColor.green)
          .tokens;
      redRunner.stepIndex = 1;
      greenTokens[0].stepIndex = 41;
      greenTokens[1].stepIndex = 41;

      controller.rollDice(); // Red would land directly on track square 2.

      expect(controller.validTokensForCurrentTurn, isEmpty);
      expect(
        greenTokens.take(2).every((token) => token.stepIndex == 41),
        isTrue,
      );
    });

    test('opponent stacks on safe squares do not become barricades', () {
      final GameController controller = GameController(rng: _FixedRandom([4]));
      addTearDown(controller.dispose);

      final LudoToken redRunner = controller.players
          .firstWhere((player) => player.color == LudoColor.red)
          .tokens
          .first;
      final List<LudoToken> greenTokens = controller.players
          .firstWhere((player) => player.color == LudoColor.green)
          .tokens;
      redRunner.stepIndex = 5;
      // Green's step 47 maps to safe square 8, along red's five-step route.
      greenTokens[0].stepIndex = 47;
      greenTokens[1].stepIndex = 47;

      controller.rollDice(); // 5 steps passes across the safe-square stack.

      expect(controller.validTokensForCurrentTurn, contains(redRunner));
    });

    test('a player may move through their own non-safe stack', () {
      final GameController controller = GameController(rng: _FixedRandom([2]));
      addTearDown(controller.dispose);

      final List<LudoToken> redTokens = controller.players
          .firstWhere((player) => player.color == LudoColor.red)
          .tokens;
      redTokens[0].stepIndex = 0;
      redTokens[1].stepIndex = 2;
      redTokens[2].stepIndex = 2;

      controller.rollDice();

      expect(controller.validTokensForCurrentTurn, contains(redTokens[0]));
    });

    test('bonusRollOnHomeEntry toggle updates state cleanly', () {
      final GameController controller = GameController();
      expect(controller.bonusRollOnHomeEntry, isFalse);

      controller.setBonusRollOnHomeEntry(true);
      expect(controller.bonusRollOnHomeEntry, isTrue);
    });

    test(
      'bot difficulty can be switched between beginner, medium, and hard',
      () {
        final GameController controller = GameController();
        expect(controller.botDifficulty, BotDifficulty.medium);

        controller.setBotDifficulty(BotDifficulty.beginner);
        expect(controller.botDifficulty, BotDifficulty.beginner);

        controller.setBotDifficulty(BotDifficulty.hard);
        expect(controller.botDifficulty, BotDifficulty.hard);
      },
    );

    test('setEditingSettings pauses and resumes cleanly without crashing', () {
      final GameController controller = GameController();
      controller.setEditingSettings(true);
      expect(controller.isEditingSettings, isTrue);

      controller.setEditingSettings(false);
      expect(controller.isEditingSettings, isFalse);
    });

    test(
      'single-die mode grants a bonus roll on 6, while double-dice does not',
      () async {
        // Single-die mode: roll 6 (nextInt=5 -> +1=6), move token out of yard, keep turn!
        final singleCtrl = GameController(rng: _FixedRandom([5, 0]));
        singleCtrl.setGameSpeed(GameSpeed.fast);
        singleCtrl.rollDice();
        singleCtrl.selectToken(singleCtrl.validTokensForCurrentTurn.first);
        await Future<void>.delayed(const Duration(milliseconds: 120));

        expect(singleCtrl.currentPlayer.color, LudoColor.red);
        expect(singleCtrl.hasRolledThisTurn, isFalse);
        expect(singleCtrl.players.first.tokens.first.stepIndex, 0);

        // Next roll is 1 (nextInt=0 -> +1=1): 1 token on board -> auto-moves after 156ms + 60ms.
        singleCtrl.rollDice();
        await Future<void>.delayed(const Duration(milliseconds: 300));
        expect(singleCtrl.currentPlayer.color, LudoColor.green);
        singleCtrl.dispose();

        // Double-dice mode: roll 6 & 1 (not doubles) -> move with 6, then 1 -> turn passes!
        final doubleCtrl = GameController(rng: _FixedRandom([5, 0]));
        doubleCtrl.setGameSpeed(GameSpeed.fast);
        doubleCtrl.setUseDoubleDice(true);
        doubleCtrl.rollDice();
        doubleCtrl.selectToken(doubleCtrl.validTokensForCurrentTurn.first);
        await Future<void>.delayed(const Duration(milliseconds: 320));
        if (doubleCtrl.hasRolledThisTurn &&
            doubleCtrl.remainingDice.isNotEmpty) {
          doubleCtrl.selectToken(doubleCtrl.validTokensForCurrentTurn.first);
        }
        await Future<void>.delayed(const Duration(milliseconds: 320));
        expect(doubleCtrl.currentPlayer.color, LudoColor.green);
        doubleCtrl.dispose();
      },
    );

    test(
      'global diceStyle applies to all players and bots use screenshot avatars',
      () {
        final ctrl = GameController();
        addTearDown(ctrl.dispose);

        expect(ctrl.avatarForColor(LudoColor.green), PlayerAvatar.duskDuelist);
        expect(ctrl.avatarForColor(LudoColor.yellow), PlayerAvatar.stormRider);
        expect(ctrl.avatarForColor(LudoColor.blue), PlayerAvatar.emberStriker);

        ctrl.setDiceStyle(DiceStyle.moonlace);
        expect(ctrl.diceStyle, DiceStyle.moonlace);
        for (final p in ctrl.players) {
          expect(p.diceStyle, DiceStyle.moonlace);
        }
      },
    );
  });
}
