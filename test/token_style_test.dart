import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_game/models/token.dart';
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

    expect(find.byType(TokenFigurine), findsNWidgets(TokenArchetype.values.length));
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

    expect(find.text('Classic Disc'), findsOneWidget);
    await tester.tap(find.byType(TokenStyleButton));
    await tester.pumpAndSettle();

    expect(find.text('GREEN TOKEN STYLE'), findsOneWidget);
    expect(find.text('Silent Blades'), findsOneWidget);
    expect(find.text('Fire Drake'), findsOneWidget);
    expect(find.text('Mecha Bot'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Alien UFO'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(find.text('Alien UFO'));
    await tester.pumpAndSettle();
    expect(find.text('Alien UFO'), findsOneWidget);

    await tester.tap(find.text('Alien UFO'));
    await tester.pumpAndSettle();

    expect(selected, TokenArchetype.ufo);
    expect(find.text('Alien UFO'), findsOneWidget);
  });
}
