import 'dart:math';

import 'package:test/test.dart';

import 'package:ludo_server/models.dart';
import 'package:ludo_server/room_engine.dart';
import 'package:ludo_server/room_manager.dart';

class _FakeConnection implements ClientConnection {
  @override
  final String connectionId;
  final List<Map<String, dynamic>> sent = [];

  _FakeConnection(this.connectionId);

  @override
  void sendJson(Map<String, dynamic> payload) {
    sent.add(payload);
  }

  Map<String, dynamic>? get latestState {
    for (int i = sent.length - 1; i >= 0; i--) {
      if (sent[i]['type'] == 'room_state') return sent[i];
    }
    return null;
  }

  Map<String, dynamic>? get latestError {
    for (int i = sent.length - 1; i >= 0; i--) {
      if (sent[i]['type'] == 'error') return sent[i];
    }
    return null;
  }
}

class _FixedRandom implements Random {
  final List<int> nextInts;
  int _idx = 0;

  _FixedRandom(this.nextInts);

  @override
  int nextInt(int max) {
    final value = nextInts[_idx % nextInts.length];
    _idx++;
    return value % max;
  }

  @override
  bool nextBool() => false;

  @override
  double nextDouble() => 0.0;
}

void main() {
  group('RoomManager & LudoRoom multiplayer flow', () {
    test(
      'difficulty and speed expose current choices and map legacy values',
      () {
        expect(BotDifficulty.values.map((difficulty) => difficulty.name), [
          'medium',
          'hard',
          'expert',
        ]);
        expect(GameSpeed.values.map((speed) => speed.name), ['slow', 'normal']);
        expect(BotDifficulty.tryParse('beginner'), BotDifficulty.medium);
        expect(BotDifficulty.tryParse('expert'), BotDifficulty.expert);
        expect(GameSpeed.tryParse('fast'), GameSpeed.normal);
      },
    );

    test(
      'create_room, join_room, claim_seat, and start_game sync both players',
      () {
        final manager = RoomManager();
        final hostConn = _FakeConnection('conn_1');
        final friendConn = _FakeConnection('conn_2');
        manager.registerConnection(hostConn);
        manager.registerConnection(friendConn);

        manager.handleRawMessage(hostConn, '''
      {"type":"create_room","clientId":"host_1","playerName":"Kim"}
      ''');

        final hostState = hostConn.latestState!;
        final String roomCode = hostState['roomCode'] as String;
        expect(roomCode.length, 6);
        expect(hostState['phase'], 'lobby');
        expect(hostState['yourColor'], 'red');

        manager.handleRawMessage(friendConn, '''
      {"type":"join_room","roomCode":"$roomCode","clientId":"friend_1","playerName":"Alex"}
      ''');

        final friendState = friendConn.latestState!;
        expect(friendState['roomCode'], roomCode);
        expect(friendState['yourColor'], 'green');

        // Friend switches to blue seat in lobby.
        manager.handleRawMessage(friendConn, '''
      {"type":"claim_seat","color":"blue","playerName":"Alex"}
      ''');
        expect(friendConn.latestState!['yourColor'], 'blue');

        // Friend cannot start game (only host can).
        manager.handleRawMessage(friendConn, '{"type":"start_game"}');
        expect(friendConn.latestError?['code'], 'ACTION_REJECTED');

        // Host disables bots on green/yellow for a 2-player human duel and starts.
        manager.handleRawMessage(hostConn, '''
      {"type":"update_settings","seatModes":{"green":"off","yellow":"off"}}
      ''');
        manager.handleRawMessage(hostConn, '{"type":"start_game"}');

        expect(hostConn.latestState!['phase'], 'playing');
        expect(friendConn.latestState!['phase'], 'playing');
        expect(hostConn.latestState!['currentPlayerColor'], 'red');

        manager.dispose();
      },
    );

    test('enforces turn ownership and reconnects by clientId', () {
      // Roll 2 (nextInt -> 1 => +1 = 2), no moves out of yard.
      final manager = RoomManager(rng: _FixedRandom([1]));
      final hostConn = _FakeConnection('conn_1');
      final friendConn = _FakeConnection('conn_2');
      manager.registerConnection(hostConn);
      manager.registerConnection(friendConn);

      manager.handleRawMessage(hostConn, '''
      {"type":"create_room","clientId":"host_1","playerName":"Kim"}
      ''');
      final code = hostConn.latestState!['roomCode'] as String;

      manager.handleRawMessage(friendConn, '''
      {"type":"join_room","roomCode":"$code","clientId":"friend_1","playerName":"Alex"}
      ''');
      manager.handleRawMessage(hostConn, '{"type":"start_game"}');

      // Friend tries to roll out of turn.
      manager.handleRawMessage(friendConn, '{"type":"roll_dice"}');
      expect(friendConn.latestError?['code'], 'ACTION_REJECTED');

      // Friend disconnects, then reconnects with a new connection and same clientId.
      manager.handleDisconnect(friendConn);
      final friendAfterDisconnect = hostConn.latestState!['players'] as List;
      final greenDisconnected = friendAfterDisconnect.firstWhere(
        (p) => p['color'] == 'green',
      );
      expect(greenDisconnected['connected'], isFalse);

      final friendReconnectedConn = _FakeConnection('conn_3');
      manager.registerConnection(friendReconnectedConn);
      manager.handleRawMessage(friendReconnectedConn, '''
      {"type":"join_room","roomCode":"$code","clientId":"friend_1","playerName":"Alex"}
      ''');

      expect(friendReconnectedConn.latestState!['yourColor'], 'green');
      expect(friendReconnectedConn.latestState!['phase'], 'playing');

      manager.dispose();
    });

    test(
      'authoritative roll and move advances token and captures opponent',
      () async {
        final states = <LudoRoom>[];
        // Sequence:
        // 0 -> +1 = 1? No: _FixedRandom([5, 0]) -> 5+1=6, then 0+1=1
        final room = LudoRoom(
          roomCode: 'TEST01',
          hostClientId: 'c1',
          onStateChanged: states.add,
          rng: _FixedRandom([5, 0]),
        );
        room.assignHostSeat(clientId: 'c1', playerName: 'Kim');
        room.joinOrReconnect(clientId: 'c2', playerName: 'Alex');
        room.updateSettings(
          'c1',
          gameSpeed: GameSpeed.normal,
          seatModes: {'yellow': 'off', 'blue': 'off'},
        );
        room.startGame('c1');

        // Put green token 0 on Red's start+1 (outer index 1, which is not safe; Green step 40 -> (13+40)%52 = 1).
        room.seatForColor(LudoColor.green).tokens[0].stepIndex = 40;
        // Put red token 0 on step 0 (outer index 0).
        room.seatForColor(LudoColor.red).tokens[0].stepIndex = 0;

        // Roll 6? Wait: _FixedRandom([5, 0]) -> first roll is 6, second roll is 1? Let's consume 6 first or use 0 -> 1.
        // Let's test directly with _FixedRandom([0]): Red rolls 1 and moves from step 0 -> step 1, capturing Green!
        final captureRoom = LudoRoom(
          roomCode: 'TEST02',
          hostClientId: 'c1',
          onStateChanged: (_) {},
          rng: _FixedRandom([0]),
        );
        captureRoom.assignHostSeat(clientId: 'c1', playerName: 'Kim');
        captureRoom.joinOrReconnect(clientId: 'c2', playerName: 'Alex');
        captureRoom.updateSettings(
          'c1',
          gameSpeed: GameSpeed.normal,
          seatModes: {'yellow': 'off', 'blue': 'off'},
        );
        captureRoom.startGame('c1');
        captureRoom.seatForColor(LudoColor.red).tokens[0].stepIndex = 0;
        captureRoom.seatForColor(LudoColor.green).tokens[0].stepIndex = 40;

        captureRoom.rollDice(clientId: 'c1');
        // Wait for normal-speed auto-move (botDelayMs*0.6 = 312ms).
        await Future<void>.delayed(const Duration(milliseconds: 650));

        expect(captureRoom.seatForColor(LudoColor.red).tokens[0].stepIndex, 1);
        // Green token was captured back to yard (-1)!
        expect(
          captureRoom.seatForColor(LudoColor.green).tokens[0].stepIndex,
          -1,
        );
        // Red earned bonus roll for capture, so it's still Red's turn!
        expect(captureRoom.currentPlayer.color, LudoColor.red);

        room.dispose();
        captureRoom.dispose();
      },
    );

    test(
      'single-die roll of 6 grants bonus roll and supports new archetypes',
      () async {
        final room = LudoRoom(
          roomCode: 'TEST03',
          hostClientId: 'c1',
          onStateChanged: (_) {},
          rng: _FixedRandom([5, 1]),
        );
        room.assignHostSeat(
          clientId: 'c1',
          playerName: 'Kim',
          archetype: TokenArchetype.headless,
        );
        room.joinOrReconnect(
          clientId: 'c2',
          playerName: 'Alex',
          archetype: TokenArchetype.starfish,
        );
        room.updateSettings(
          'c1',
          gameSpeed: GameSpeed.normal,
          seatModes: {'yellow': 'off', 'blue': 'off'},
        );
        room.startGame('c1');

        expect(
          room.seatForColor(LudoColor.red).archetype,
          TokenArchetype.headless,
        );
        expect(
          room.seatForColor(LudoColor.green).archetype,
          TokenArchetype.starfish,
        );

        // Red rolls 6 -> token leaves yard -> keeps turn!
        room.rollDice(clientId: 'c1');
        room.moveToken(tokenId: 0, clientId: 'c1');
        await Future<void>.delayed(const Duration(milliseconds: 120));
        expect(room.seatForColor(LudoColor.red).tokens[0].stepIndex, 0);
        expect(room.currentPlayer.color, LudoColor.red);

        // Red rolls 2 -> 1 token on board -> auto-moves to step 2 -> turn passes to Green.
        room.rollDice(clientId: 'c1');
        await Future<void>.delayed(const Duration(milliseconds: 800));
        expect(room.seatForColor(LudoColor.red).tokens[0].stepIndex, 2);
        expect(room.currentPlayer.color, LudoColor.green);

        room.dispose();
      },
    );

    test(
      'peek_room reports taken seats and notifies joiner if preferred seat is taken',
      () {
        final manager = RoomManager();
        final hostConn = _FakeConnection('conn_1');
        final friendConn = _FakeConnection('conn_2');
        manager.registerConnection(hostConn);
        manager.registerConnection(friendConn);

        // Host picks Blue seat
        manager.handleRawMessage(hostConn, '''
      {"type":"create_room","clientId":"host_1","playerName":"Kim","preferredColor":"blue","avatar":"cyber","diceStyle":"bluefire"}
      ''');
        final code = hostConn.latestState!['roomCode'] as String;

        // Friend peeks room before joining -> sees blue taken by Kim
        manager.handleRawMessage(friendConn, '''
      {"type":"peek_room","roomCode":"$code"}
      ''');
        final preview = friendConn.sent.last;
        expect(preview['type'], 'room_preview');
        expect(preview['found'], isTrue);
        final blueSeat = (preview['seats'] as List).firstWhere(
          (s) => s['color'] == 'blue',
        );
        expect(blueSeat['taken'], isTrue);
        expect(blueSeat['occupantName'], 'Kim');

        // Friend attempts to join with preferredColor=blue -> reassigned & notified
        manager.handleRawMessage(friendConn, '''
      {"type":"join_room","roomCode":"$code","clientId":"friend_1","playerName":"Alex","preferredColor":"blue","avatar":"ninja","diceStyle":"paw"}
      ''');
        final notice = friendConn.sent.firstWhere((m) => m['type'] == 'notice');
        expect((notice['message'] as String), contains('already taken by Kim'));
        expect(friendConn.latestState!['yourColor'], 'red');

        manager.dispose();
      },
    );

    test(
      'four-player voice call signaling joins, relays, and leaves peers',
      () {
        final manager = RoomManager();
        final hostConn = _FakeConnection('conn_host');
        final connA = _FakeConnection('conn_a');
        final connB = _FakeConnection('conn_b');
        final connC = _FakeConnection('conn_c');
        for (final conn in [hostConn, connA, connB, connC]) {
          manager.registerConnection(conn);
        }

        manager.handleRawMessage(
          hostConn,
          '{"type":"create_room","clientId":"host_1","playerName":"Kim"}',
        );
        final String code = hostConn.latestState!['roomCode'] as String;

        void joinRoom(_FakeConnection conn, String clientId, String color) {
          manager.handleRawMessage(
            conn,
            '{"type":"join_room","roomCode":"$code","clientId":"$clientId",'
            '"playerName":"$clientId","preferredColor":"$color"}',
          );
        }

        joinRoom(connA, 'p_a', 'green');
        joinRoom(connB, 'p_b', 'yellow');
        joinRoom(connC, 'p_c', 'blue');

        // Each caller joins the call one after another.
        for (final conn in [hostConn, connA, connB, connC]) {
          manager.handleRawMessage(conn, '{"type":"call_join"}');
        }

        // The fourth joiner is told about all three existing call peers.
        final joinedC = connC.sent.lastWhere((m) => m['type'] == 'call_joined');
        expect(joinedC['peers'], containsAll(<String>['host_1', 'p_a', 'p_b']));
        expect(joinedC['peers'], hasLength(3));

        // Earlier callers are each notified about later joiners.
        final hostPeerJoined = hostConn.sent
            .where((m) => m['type'] == 'call_peer_joined')
            .map((m) => m['clientId'])
            .toList();
        expect(hostPeerJoined, containsAll(<String>['p_a', 'p_b', 'p_c']));

        // Offers are relayed only to their intended peer, never broadcast.
        int offersTo(_FakeConnection conn, String from) => conn.sent
            .where((m) => m['type'] == 'rtc_offer' && m['fromClientId'] == from)
            .length;
        final int hostOffersBefore = offersTo(hostConn, 'p_c');
        manager.handleRawMessage(
          connC,
          '{"type":"rtc_offer","toClientId":"host_1",'
          '"sdp":{"type":"offer","sdp":"fake-sdp"}}',
        );
        expect(offersTo(hostConn, 'p_c'), hostOffersBefore + 1);
        expect(offersTo(connA, 'p_c'), 0);
        expect(offersTo(connB, 'p_c'), 0);
        final relayedOffer = hostConn.sent.lastWhere(
          (m) => m['type'] == 'rtc_offer' && m['fromClientId'] == 'p_c',
        );
        expect(relayedOffer['toClientId'], 'host_1');

        // Mute state is broadcast to the other call members.
        manager.handleRawMessage(connB, '{"type":"call_mute","muted":true}');
        final muteNotices = hostConn.sent
            .where(
              (m) => m['type'] == 'call_peer_muted' && m['clientId'] == 'p_b',
            )
            .toList();
        expect(muteNotices, hasLength(1));
        expect(muteNotices.single['muted'], isTrue);

        // Leaving notifies the remaining three, not the leaver.
        manager.handleRawMessage(connB, '{"type":"call_leave"}');
        bool sawLeft(_FakeConnection conn) => conn.sent.any(
          (m) => m['type'] == 'call_peer_left' && m['clientId'] == 'p_b',
        );
        expect(sawLeft(hostConn), isTrue);
        expect(sawLeft(connA), isTrue);
        expect(sawLeft(connC), isTrue);
        expect(sawLeft(connB), isFalse);

        manager.dispose();
      },
    );

    test(
      'joining a started match takes over chosen bot seat with chosen style',
      () {
        final room = LudoRoom(
          roomCode: 'TESTT1',
          hostClientId: 'host_1',
          onStateChanged: (_) {},
        );
        room.assignHostSeat(clientId: 'host_1', playerName: 'Kim');
        room.startGame('host_1');

        final (seat, _) = room.joinOrReconnect(
          clientId: 'friend_1',
          playerName: 'Alex',
          preferredColor: LudoColor.blue,
          archetype: TokenArchetype.brawler,
          avatar: PlayerAvatar.ninja,
        );

        expect(seat, isNotNull);
        expect(seat!.color, LudoColor.blue);
        expect(seat.isBot, isFalse);
        expect(seat.clientId, 'friend_1');
        expect(seat.archetype, TokenArchetype.brawler);
        expect(seat.avatar, PlayerAvatar.ninja);
        expect(room.toSnapshotFor('friend_1')['yourColor'], 'blue');

        room.dispose();
      },
    );

    test(
      'reconnecting in lobby honors newly preferred color and human seat',
      () {
        final room = LudoRoom(
          roomCode: 'TESTT2',
          hostClientId: 'host_1',
          onStateChanged: (_) {},
        );
        room.assignHostSeat(clientId: 'host_1', playerName: 'Kim');

        final (firstSeat, _) = room.joinOrReconnect(
          clientId: 'friend_1',
          playerName: 'Alex',
          preferredColor: LudoColor.green,
        );
        expect(firstSeat!.color, LudoColor.green);
        expect(firstSeat.isBot, isFalse);

        // Simulate the seat being flagged as a bot while away.
        room.seatForColor(LudoColor.green).isBot = true;
        room.seatForColor(LudoColor.green).connected = false;

        final (reconnectedSeat, _) = room.joinOrReconnect(
          clientId: 'friend_1',
          playerName: 'Alex',
          preferredColor: LudoColor.blue,
          archetype: TokenArchetype.brawler,
        );

        expect(reconnectedSeat!.color, LudoColor.blue);
        expect(reconnectedSeat.isBot, isFalse);
        expect(reconnectedSeat.archetype, TokenArchetype.brawler);
        expect(room.seatForColor(LudoColor.green).clientId, isNull);
        expect(room.seatForColor(LudoColor.green).isBot, isTrue);

        room.dispose();
      },
    );
  });
}
