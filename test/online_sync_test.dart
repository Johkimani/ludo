import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_game/logic/game_controller.dart';
import 'package:ludo_game/models/token.dart';
import 'package:ludo_game/services/multiplayer_client.dart';
import 'package:ludo_game/widgets/online_room_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class _FakeWebSocketSink implements WebSocketSink {
  final StreamController<dynamic> _controller;

  _FakeWebSocketSink(this._controller);

  @override
  void add(dynamic data) => _controller.add(data);

  @override
  void addError(Object error, [StackTrace? stackTrace]) =>
      _controller.addError(error, stackTrace);

  @override
  Future<dynamic> addStream(Stream<dynamic> stream) =>
      _controller.addStream(stream);

  @override
  Future<dynamic> close([int? closeCode, String? closeReason]) =>
      _controller.close();

  @override
  Future<dynamic> get done => _controller.done;
}

class _FakeWebSocketChannel implements WebSocketChannel {
  final StreamController<dynamic> incoming = StreamController<dynamic>();
  final StreamController<dynamic> outgoing = StreamController<dynamic>();
  late final _FakeWebSocketSink _sink = _FakeWebSocketSink(outgoing);

  @override
  Stream<dynamic> get stream => incoming.stream;

  @override
  WebSocketSink get sink => _sink;

  @override
  Future<void> get ready => Future<void>.value();

  @override
  int? get closeCode => null;

  @override
  String? get closeReason => null;

  @override
  String? get protocol => null;

  @override
  void noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Map<String, dynamic> _sampleSnapshot({
  String phase = 'playing',
  String yourColor = 'green',
  String currentPlayerColor = 'red',
  bool hasRolledThisTurn = false,
  int? diceValue,
}) {
  return {
    'type': 'room_state',
    'roomCode': 'K7M9P2',
    'phase': phase,
    'hostClientId': 'host_1',
    'yourClientId': 'friend_1',
    'yourColor': yourColor,
    'players': [
      {
        'color': 'red',
        'name': 'Kim',
        'isBot': false,
        'isActive': true,
        'clientId': 'host_1',
        'connected': true,
        'archetype': 'dragon',
        'tokens': [
          {'id': 0, 'stepIndex': 0},
          {'id': 1, 'stepIndex': -1},
          {'id': 2, 'stepIndex': -1},
          {'id': 3, 'stepIndex': -1},
        ],
      },
      {
        'color': 'green',
        'name': 'Alex',
        'isBot': false,
        'isActive': true,
        'clientId': 'friend_1',
        'connected': true,
        'archetype': 'robot',
        'tokens': [
          {'id': 0, 'stepIndex': 4},
          {'id': 1, 'stepIndex': -1},
          {'id': 2, 'stepIndex': -1},
          {'id': 3, 'stepIndex': -1},
        ],
      },
      {
        'color': 'yellow',
        'name': 'Yellow',
        'isBot': false,
        'isActive': false,
        'clientId': null,
        'connected': false,
        'archetype': 'classic',
        'tokens': [
          {'id': 0, 'stepIndex': -1},
          {'id': 1, 'stepIndex': -1},
          {'id': 2, 'stepIndex': -1},
          {'id': 3, 'stepIndex': -1},
        ],
      },
      {
        'color': 'blue',
        'name': 'Blue',
        'isBot': true,
        'isActive': true,
        'clientId': null,
        'connected': false,
        'archetype': 'classic',
        'tokens': [
          {'id': 0, 'stepIndex': -1},
          {'id': 1, 'stepIndex': -1},
          {'id': 2, 'stepIndex': -1},
          {'id': 3, 'stepIndex': -1},
        ],
      },
    ],
    'currentPlayerColor': currentPlayerColor,
    'diceValue': diceValue,
    'dieOne': diceValue,
    'dieTwo': null,
    'remainingDice': diceValue == null ? <int>[] : <int>[diceValue],
    'selectedDieIndex': null,
    'hasRolledThisTurn': hasRolledThisTurn,
    'isAnimatingMove': false,
    'consecutiveDoubles': 0,
    'hasCapturedOpponent': {
      'red': false,
      'green': false,
      'yellow': false,
      'blue': false,
    },
    'settings': {
      'useDoubleDice': false,
      'requireCaptureBeforeHome': false,
      'bonusRollOnHomeEntry': false,
      'botDifficulty': 'medium',
      'gameSpeed': 'normal',
    },
    'winnerColor': null,
    'captureBurst': null,
  };
}

void main() {
  group('Online GameController sync & turn enforcement', () {
    test(
      'enforces turn ownership and sends actions via MultiplayerClient',
      () async {
        final fakeChannel = _FakeWebSocketChannel();
        final sentMessages = <Map<String, dynamic>>[];
        fakeChannel.outgoing.stream.listen((raw) {
          sentMessages.add(jsonDecode(raw as String) as Map<String, dynamic>);
        });

        final client = MultiplayerClient(channelFactory: (_) => fakeChannel);
        final controller = GameController(multiplayerClient: client);

        await controller.joinOnlineRoom(
          wsUrl: 'ws://localhost:8080/ws',
          roomCode: 'K7M9P2',
          playerName: 'Alex',
        );
        await Future<void>.delayed(Duration.zero);

        expect(sentMessages.first['type'], 'join_room');
        expect(sentMessages.first['roomCode'], 'K7M9P2');

        // Snapshot where it is Red's turn, local player is Green.
        fakeChannel.incoming.add(
          jsonEncode(
            _sampleSnapshot(yourColor: 'green', currentPlayerColor: 'red'),
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(controller.isOnline, isTrue);
        expect(controller.roomCode, 'K7M9P2');
        expect(controller.canLocalHumanInteract, isFalse);
        // Inactive Yellow seat tokens are hidden from allTokens (12 active tokens).
        expect(controller.allTokens.length, 12);
        expect(
          controller.archetypeForColor(LudoColor.red),
          TokenArchetype.dragon,
        );

        // Out-of-turn roll must not send roll_dice.
        final int countBefore = sentMessages.length;
        controller.rollDice();
        expect(sentMessages.length, countBefore);

        // Snapshot where it is Green's turn and Green can roll.
        fakeChannel.incoming.add(
          jsonEncode(
            _sampleSnapshot(
              yourColor: 'green',
              currentPlayerColor: 'green',
              hasRolledThisTurn: false,
            ),
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(controller.canLocalHumanInteract, isTrue);
        controller.rollDice();
        await Future<void>.delayed(Duration.zero);
        expect(sentMessages.last['type'], 'roll_dice');

        // Snapshot after rolling 4 -> Green taps token 0 -> sends move_token.
        fakeChannel.incoming.add(
          jsonEncode(
            _sampleSnapshot(
              yourColor: 'green',
              currentPlayerColor: 'green',
              hasRolledThisTurn: true,
              diceValue: 4,
            ),
          ),
        );
        await Future<void>.delayed(Duration.zero);

        final greenToken0 = controller.players
            .firstWhere((p) => p.color == LudoColor.green)
            .tokens
            .first;
        controller.selectToken(greenToken0);
        await Future<void>.delayed(Duration.zero);
        expect(sentMessages.last['type'], 'move_token');
        expect(sentMessages.last['tokenId'], 0);

        // Leaving room restores local offline mode cleanly.
        await controller.leaveOnlineRoom();
        expect(controller.isOnline, isFalse);
        expect(controller.allTokens.length, 16);

        controller.dispose();
      },
    );

    testWidgets(
      'OnlineRoomDialog renders create/join and pre-filled room code',
      (WidgetTester tester) async {
        final fakeChannel = _FakeWebSocketChannel();
        final client = MultiplayerClient(channelFactory: (_) => fakeChannel);
        final controller = GameController(multiplayerClient: client);
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: OnlineRoomDialog(
                controller: controller,
                initialRoomCode: 'ABC123',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('PLAY WITH FRIENDS'), findsOneWidget);
        expect(find.text('JOIN ROOM'), findsOneWidget);
        expect(find.text('ABC123'), findsOneWidget);
      },
    );

    testWidgets(
      'OnlineRoomDialog shows live taken-seat indicator from peek_room',
      (WidgetTester tester) async {
        final fakeChannel = _FakeWebSocketChannel();
        final client = MultiplayerClient(channelFactory: (_) => fakeChannel);
        final controller = GameController(multiplayerClient: client);
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: OnlineRoomDialog(
                controller: controller,
                initialRoomCode: 'ABC123',
              ),
            ),
          ),
        );
        await tester.pump();

        fakeChannel.incoming.add(
          jsonEncode({
            'type': 'room_preview',
            'roomCode': 'ABC123',
            'found': true,
            'phase': 'lobby',
            'seats': [
              {
                'color': 'red',
                'taken': false,
                'occupantName': 'Red',
                'isBot': true,
              },
              {
                'color': 'green',
                'taken': false,
                'occupantName': 'Green',
                'isBot': true,
              },
              {
                'color': 'yellow',
                'taken': false,
                'occupantName': 'Yellow',
                'isBot': true,
              },
              {
                'color': 'blue',
                'taken': true,
                'occupantName': 'Kim',
                'isBot': false,
              },
            ],
          }),
        );
        await tester.pumpAndSettle();

        expect(find.text('Live seat status'), findsOneWidget);
        expect(find.text('BLUE · Kim'), findsOneWidget);
        expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
      },
    );

    testWidgets('successful room join closes dialog back to the board', (
      WidgetTester tester,
    ) async {
      // The dialog first opens a short-lived peek connection, then a fresh
      // join connection. A single-subscription fake channel can't be reused.
      final channels = <_FakeWebSocketChannel>[];
      final client = MultiplayerClient(
        channelFactory: (_) {
          final channel = _FakeWebSocketChannel();
          channels.add(channel);
          return channel;
        },
      );
      final controller = GameController(multiplayerClient: client);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(0.75)),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => OnlineRoomDialog(
                      controller: controller,
                      // Four characters avoids the dialog's automatic
                      // six-character room peek in this isolated test.
                      initialRoomCode: 'ABC1',
                    ),
                  ),
                  child: const Text('OPEN LOBBY'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('OPEN LOBBY'));
      await tester.pumpAndSettle();
      expect(find.text('PLAY WITH FRIENDS'), findsOneWidget);

      await tester.ensureVisible(find.text('JOIN ROOM'));
      await tester.tap(find.text('JOIN ROOM'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(channels, isNotEmpty);
      channels.last.incoming.add(
        jsonEncode(_sampleSnapshot(phase: 'lobby', yourColor: 'green')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 350));

      expect(controller.isOnline, isTrue);
      expect(controller.localPlayerColor, LudoColor.green);
      expect(find.text('PLAY WITH FRIENDS'), findsNothing);
      expect(find.text('OPEN LOBBY'), findsOneWidget);
    });

    testWidgets('online host can choose bot difficulty in lobby', (
      WidgetTester tester,
    ) async {
      final fakeChannel = _FakeWebSocketChannel();
      final sentMessages = <Map<String, dynamic>>[];
      fakeChannel.outgoing.stream.listen((raw) {
        sentMessages.add(jsonDecode(raw as String) as Map<String, dynamic>);
      });

      final client = MultiplayerClient(channelFactory: (_) => fakeChannel);
      final controller = GameController(multiplayerClient: client);
      addTearDown(controller.dispose);

      await controller.joinOnlineRoom(
        wsUrl: 'ws://localhost:8080/ws',
        roomCode: 'K7M9P2',
        playerName: 'Alex',
      );
      await tester.pump();

      final String localClientId = controller.localClientId!;
      final Map<String, dynamic> hostSnapshot = _sampleSnapshot(
        phase: 'lobby',
        yourColor: 'red',
      );
      hostSnapshot['hostClientId'] = localClientId;
      hostSnapshot['yourClientId'] = localClientId;
      fakeChannel.incoming.add(jsonEncode(hostSnapshot));
      await tester.pump();
      expect(controller.isOnlineHost, isTrue);

      sentMessages.clear();
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(0.75)),
            child: child!,
          ),
          home: Scaffold(body: OnlineRoomDialog(controller: controller)),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Bot Difficulty'), findsOneWidget);
      await tester.ensureVisible(find.text('Expert'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Expert'));
      await tester.pump(const Duration(milliseconds: 50));

      expect(sentMessages, isNotEmpty);
      expect(sentMessages.last['type'], 'update_settings');
      expect(sentMessages.last['botDifficulty'], 'expert');
    });
  });
}
