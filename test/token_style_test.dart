import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_game/models/board_theme.dart';
import 'package:ludo_game/models/cosmetics.dart';
import 'package:ludo_game/models/token.dart';
import 'package:ludo_game/widgets/capture_combat_fx.dart';
import 'package:ludo_game/widgets/dice_style_picker.dart';
import 'package:ludo_game/widgets/ludo_board.dart';
import 'package:ludo_game/widgets/player_avatar_widget.dart';
import 'package:ludo_game/widgets/token_figurine.dart';
import 'package:ludo_game/widgets/token_style_picker.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('TokenFigurine renders all 5 archetypes without errors', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              for (final style in TokenArchetype.values)
                TokenFigurine(
                  archetype: style,
                  color: LudoColor.blue,
                  size: 48,
                ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byType(TokenFigurine),
      findsNWidgets(TokenArchetype.values.length),
    );
  });

  testWidgets('all selectable board themes render without errors', (
    WidgetTester tester,
  ) async {
    for (final theme in BoardTheme.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                height: 360,
                child: LudoBoard(boardTheme: theme),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull, reason: theme.displayName);
    }
  });

  testWidgets('TokenStyleButton opens gallery and updates selected style', (
    WidgetTester tester,
  ) async {
    TokenArchetype selected = TokenArchetype.classic;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return TokenStyleButton(
                color: LudoColor.green,
                selected: selected,
                onSelected: (value) => setState(() => selected = value),
              );
            },
          ),
        ),
      ),
    );

    expect(find.text('Classic Pawn'), findsOneWidget);
    await tester.tap(find.byType(TokenStyleButton));
    await tester.pumpAndSettle();

    expect(find.text('GREEN TOKEN STYLE'), findsOneWidget);
    expect(find.text('Silent Blades'), findsOneWidget);
    expect(find.text('Fire Drake'), findsOneWidget);
    expect(find.text('Mecha Bot'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('No-Head Ned'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(find.text('No-Head Ned'));
    await tester.pumpAndSettle();
    expect(find.text('No-Head Ned'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Reef Star'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(find.text('Reef Star'));
    await tester.pumpAndSettle();
    expect(find.text('Reef Star'), findsOneWidget);

    await tester.tap(find.text('Reef Star'));
    await tester.pumpAndSettle();

    expect(selected, TokenArchetype.starfish);
    expect(find.text('Reef Star'), findsOneWidget);
  });

  testWidgets('LudoBoard triggers onTokenTap immediately on pointer down', (
    WidgetTester tester,
  ) async {
    LudoToken? tapped;
    final token = LudoToken(
      color: LudoColor.red,
      id: 0,
      archetype: TokenArchetype.runner,
      stepIndex: 2,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            height: 300,
            child: LudoBoard(
              tokens: [token],
              movableTokens: {token},
              onTokenTap: (t) => tapped = t,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(TokenFigurine));
    expect(tapped, token);
  });

  testWidgets(
    'TokenFigurine step locomotion and CaptureCombatFx animate cleanly',
    (WidgetTester tester) async {
      for (final style in TokenArchetype.values) {
        final token = LudoToken(
          color: LudoColor.red,
          id: 0,
          archetype: style,
          stepIndex: 0,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 300,
                height: 300,
                child: LudoBoard(tokens: [token], isMoving: true),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        // Advance one step and trigger character-specific capture burst
        token.stepIndex = 1;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 300,
                height: 300,
                child: LudoBoard(
                  tokens: [token],
                  isMoving: false,
                  captureBurst: CaptureBurstEvent(
                    id: style.index + 1,
                    attackerColor: LudoColor.red,
                    archetype: style,
                    row: 6,
                    col: 2,
                  ),
                ),
              ),
            ),
          ),
        );

        expect(find.byType(CaptureCombatFx), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets(
    'DiceStyleButton and AvatarStyleButton open galleries and select items',
    (WidgetTester tester) async {
      DiceStyle dice = DiceStyle.classic;
      PlayerAvatar avatar = PlayerAvatar.knight;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return Column(
                  children: [
                    DiceStyleButton(
                      selected: dice,
                      onSelected: (v) => setState(() => dice = v),
                    ),
                    AvatarStyleButton(
                      color: LudoColor.blue,
                      selected: avatar,
                      onSelected: (v) => setState(() => avatar = v),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.byType(DiceStyleButton));
      await tester.pumpAndSettle();
      expect(find.text('MATCH DICE THEME'), findsOneWidget);
      await tester.tap(find.text('Bluefire Ice'));
      await tester.pumpAndSettle();
      expect(dice, DiceStyle.bluefire);

      await tester.tap(find.byType(AvatarStyleButton));
      await tester.pumpAndSettle();
      expect(find.text('BLUE PLAYER AVATAR'), findsOneWidget);
      expect(find.text('Dusk Duelist'), findsOneWidget);
      expect(find.text('Storm Rider'), findsOneWidget);
      await tester.tap(find.text('Storm Rider'));
      await tester.pumpAndSettle();
      expect(avatar, PlayerAvatar.stormRider);
    },
  );

  testWidgets(
    'Humanoid tokens use dedicated back-view sprites on upward tracks',
    (WidgetTester tester) async {
      final expectedBackAssets = {
        TokenArchetype.runner: 'assets/tokens/back/runner_back.png',
        TokenArchetype.robot: 'assets/tokens/back/robot_back.png',
        TokenArchetype.reaper: 'assets/tokens/back/reaper_back.png',
        TokenArchetype.brawler: 'assets/tokens/back/brawler_back.png',
        TokenArchetype.dragon: 'assets/tokens/back/dragon_back.png',
        TokenArchetype.headless: 'assets/tokens/back/headless_back.png',
        TokenArchetype.starfish: 'assets/tokens/back/starfish_back.png',
      };

      for (final entry in expectedBackAssets.entries) {
        // Red stepIndex 6 is (4,6) -> (3,6): upward vertical track.
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: TokenFigurine(
                archetype: entry.key,
                color: LudoColor.red,
                size: 64,
                stepIndex: 6,
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        final images = tester.widgetList<Image>(find.byType(Image));
        final usesBackAsset = images.any(
          (img) =>
              img.image is AssetImage &&
              (img.image as AssetImage).assetName == entry.value,
        );
        expect(
          usesBackAsset,
          isTrue,
          reason: '${entry.key.name} should render ${entry.value} when moving up',
        );
      }
    },
  );

  testWidgets(
    'Finished home tokens animate cleanly for every archetype',
    (WidgetTester tester) async {
      for (final style in TokenArchetype.values) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: TokenFigurine(
                archetype: style,
                color: LudoColor.blue,
                size: 64,
                stepIndex: 56,
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump(const Duration(milliseconds: 450));
      }
    },
  );
}
