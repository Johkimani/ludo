import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_game/widgets/cinematic_intro_overlay.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('CinematicIntroOverlay plays Scythe, Horseman, and Timber Cat duels', (
    WidgetTester tester,
  ) async {
    bool completed = false;

    await tester.pumpWidget(
      MaterialApp(
        home: CinematicIntroOverlay(onComplete: () => completed = true),
      ),
    );

    // Act 1: Scythe Guy cleaves opponent
    await tester.pump(const Duration(milliseconds: 2100));
    expect(completed, isFalse);
    expect(find.text('CLEAVE!'), findsOneWidget);

    // Act 2: No-Head Ned gallops & smashes head off
    await tester.pump(const Duration(milliseconds: 2700));
    expect(find.text('HEAD SHOT!'), findsOneWidget);

    // Act 3: Timber Cat leaps & lands 3 club hits
    await tester.pump(const Duration(milliseconds: 2050));
    expect(find.text('WHACK! (1)'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 520));
    expect(find.text('BONK! (2)'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('K.O.!! (3)'), findsOneWidget);

    // Act 4: Title crest
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.text('LUDO'), findsOneWidget);
    expect(find.text('CLASH OF CHAMPIONS'), findsOneWidget);

    // Finish cleanly
    await tester.pumpAndSettle();
    expect(completed, isTrue);
  });

  testWidgets('CinematicIntroOverlay Skip button finishes immediately', (
    WidgetTester tester,
  ) async {
    bool completed = false;

    await tester.pumpWidget(
      MaterialApp(
        home: CinematicIntroOverlay(onComplete: () => completed = true),
      ),
    );

    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Skip'));
    await tester.pump();
    expect(completed, isTrue);
  });
}
