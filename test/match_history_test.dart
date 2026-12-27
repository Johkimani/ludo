import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_game/services/client_identity.dart';
import 'package:ludo_game/services/match_history_store.dart';
import 'package:ludo_game/widgets/match_history_dialog.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('MatchHistoryStore tracks wins and losses per username and opponent', () {
    MatchHistoryStore.clearFor('Kim');
    MatchHistoryStore.recordMatch(
      username: 'Kim',
      opponentName: 'Alex',
      won: true,
      isBot: false,
    );
    MatchHistoryStore.recordMatch(
      username: 'Kim',
      opponentName: 'Alex',
      won: false,
      isBot: false,
    );
    MatchHistoryStore.recordMatch(
      username: 'Kim',
      opponentName: 'Green',
      won: true,
      isBot: true,
    );

    final totals = MatchHistoryStore.totalsFor('Kim');
    expect(totals.wins, 2);
    expect(totals.losses, 1);

    final records = MatchHistoryStore.recordsFor('Kim');
    expect(records.length, 2);
    expect(records.first.name, 'Alex');
    expect(records.first.wins, 1);
    expect(records.first.losses, 1);

    MatchHistoryStore.clearFor('Kim');
    expect(MatchHistoryStore.recordsFor('Kim'), isEmpty);
  });

  testWidgets('MatchHistoryDialog displays username editor and opponent rows', (
    WidgetTester tester,
  ) async {
    ClientIdentityStore.setPlayerName('Kim');
    MatchHistoryStore.clearFor('Kim');
    MatchHistoryStore.recordMatch(
      username: 'Kim',
      opponentName: 'Jordan',
      won: true,
      isBot: false,
    );

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: MatchHistoryDialog())),
    );
    await tester.pumpAndSettle();

    expect(find.text('Match Record'), findsOneWidget);
    expect(find.text('Jordan'), findsOneWidget);
    expect(find.text('1W – 0L'), findsOneWidget);
    expect(find.text('FRIEND'), findsOneWidget);
    expect(find.text('100%'), findsWidgets);

    MatchHistoryStore.clearFor('Kim');
  });
}
