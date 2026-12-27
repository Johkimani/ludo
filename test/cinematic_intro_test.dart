import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_game/widgets/cinematic_intro_overlay.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('CinematicIntroOverlay animates and invokes onComplete', (
    WidgetTester tester,
  ) async {
    bool completed = false;

    await tester.pumpWidget(
      MaterialApp(
        home: CinematicIntroOverlay(onComplete: () => completed = true),
      ),
    );

    // Mid-clash frame
    await tester.pump(const Duration(milliseconds: 1600));
    expect(completed, isFalse);
    expect(find.text('Skip'), findsOneWidget);

    // Title assemble frame
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.text('LUDO'), findsOneWidget);
    expect(find.text('CLASH OF CHAMPIONS'), findsOneWidget);

    // Finish cleanly within 5s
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
