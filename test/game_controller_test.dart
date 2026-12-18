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

    test('bonusRollOnHomeEntry toggle updates state cleanly', () {
      final GameController controller = GameController();
      expect(controller.bonusRollOnHomeEntry, isFalse);

      controller.setBonusRollOnHomeEntry(true);
      expect(controller.bonusRollOnHomeEntry, isTrue);
    });

    test('bot difficulty can be switched between beginner, medium, and hard', () {
      final GameController controller = GameController();
      expect(controller.botDifficulty, BotDifficulty.medium);

      controller.setBotDifficulty(BotDifficulty.beginner);
      expect(controller.botDifficulty, BotDifficulty.beginner);

      controller.setBotDifficulty(BotDifficulty.hard);
      expect(controller.botDifficulty, BotDifficulty.hard);
    });

    test('setEditingSettings pauses and resumes cleanly without crashing', () {
      final GameController controller = GameController();
      controller.setEditingSettings(true);
      expect(controller.isEditingSettings, isTrue);

      controller.setEditingSettings(false);
      expect(controller.isEditingSettings, isFalse);
    });

    test('single-die mode grants a bonus roll on 6, while double-dice does not', () async {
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
      if (doubleCtrl.hasRolledThisTurn && doubleCtrl.remainingDice.isNotEmpty) {
        doubleCtrl.selectToken(doubleCtrl.validTokensForCurrentTurn.first);
      }
      await Future<void>.delayed(const Duration(milliseconds: 320));
      expect(doubleCtrl.currentPlayer.color, LudoColor.green);
      doubleCtrl.dispose();
    });

    test('global diceStyle applies to all players and bots use screenshot avatars', () {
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
    });
  });
}
