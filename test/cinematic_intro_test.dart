import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_game/widgets/cinematic_intro_overlay.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('CinematicIntroOverlay plays all combat acts and completes', (
    WidgetTester tester,
  ) async {
    bool completed = false;

    await tester.pumpWidget(
      MaterialApp(
        home: CinematicIntroOverlay(onComplete: () => completed = true),
      ),
    );

    // Act 1: Fire Drake vs. Silent Blades (BURN!)
    await tester.pump(const Duration(milliseconds: 1900));
    expect(completed, isFalse);
    expect(find.text('BURN!'), findsOneWidget);

    // Act 2: Mecha Bot vs. No-Head Ned (ZAP K.O.!)
    await tester.pump(const Duration(milliseconds: 2400));
    expect(find.text('ZAP K.O.!'), findsOneWidget);

    // Act 3: Scythe Guy vs. Timber Cat (SLASH!)
    await tester.pump(const Duration(milliseconds: 2300));
    expect(find.text('SLASH!'), findsOneWidget);

    // Act 4: Title crest
    await tester.pump(const Duration(milliseconds: 1200));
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
