import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_game/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('LudoApp renders without crashing', (WidgetTester tester) async {
    await tester.pumpWidget(const LudoApp());
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.tune), findsOneWidget);
    expect(find.byIcon(Icons.refresh), findsOneWidget);
  });
}
