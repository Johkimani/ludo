import 'dart:convert';
import 'dart:math';

import 'models.dart';
import 'room_engine.dart';

abstract class ClientConnection {
  String get connectionId;
  void sendJson(Map<String, dynamic> payload);
}

class ClientSession {
  final ClientConnection connection;
  String? clientId;
  String? roomCode;

  ClientSession(this.connection);
}

class RoomManager {
  static const String _codeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final Random _rng;
  final Map<String, LudoRoom> _rooms = {};
  final Map<String, ClientSession> _sessions = {};
  final Map<String, Set<String>> _roomCallMembers = {}; // roomCode -> clientIds

  RoomManager({Random? rng}) : _rng = rng ?? Random();

  int get roomCount => _rooms.length;
  int get connectionCount => _sessions.length;

  LudoRoom? getRoom(String roomCode) => _rooms[roomCode.trim().toUpperCase()];

  void registerConnection(ClientConnection connection) {
    _sessions[connection.connectionId] = ClientSession(connection);
  }

  void handleDisconnect(ClientConnection connection) {
    final session = _sessions.remove(connection.connectionId);
    if (session == null) return;
    final String? roomCode = session.roomCode;
    final String? clientId = session.clientId;
    if (roomCode == null || clientId == null) return;

    // Only mark disconnected if no newer active session took over this clientId.
    final bool hasNewerSession = _sessions.values.any(
      (other) => other.roomCode == roomCode && other.clientId == clientId,
    );
    if (!hasNewerSession) {
      _removeCallMember(roomCode, clientId, notify: true);
      _rooms[roomCode]?.handleDisconnect(clientId);
    }
  }

  void handleRawMessage(ClientConnection connection, String rawText) {
    final ClientSession? session = _sessions[connection.connectionId];
    if (session == null) return;

    Map<String, dynamic> msg;
    try {
      final decoded = jsonDecode(rawText);
      if (decoded is! Map<String, dynamic>) {
        _sendError(
          connection,
          'INVALID_JSON',
          'Message must be a JSON object.',
        );
        return;
      }
      msg = decoded;
    } catch (_) {
      _sendError(connection, 'INVALID_JSON', 'Malformed JSON payload.');
      return;
    }

    final String? type = msg['type'] as String?;
    if (type == null || type.isEmpty) {
      _sendError(connection, 'MISSING_TYPE', 'Message missing "type".');
      return;
    }

    switch (type) {
      case 'ping':
        connection.sendJson({'type': 'pong'});
        return;
      case 'peek_room':
        _handlePeekRoom(connection, msg);
        return;
      case 'create_room':
        _handleCreateRoom(session, msg);
        return;
      case 'join_room':
        _handleJoinRoom(session, msg);
        return;
      case 'leave_room':
        _handleLeaveRoom(session);
        return;
      case 'call_join':
        _handleCallJoin(session);
        return;
      case 'call_leave':
        _handleCallLeave(session);
        return;
      case 'call_mute':
        _handleCallMute(session, msg);
        return;
      case 'rtc_offer':
      case 'rtc_answer':
      case 'rtc_ice':
      case 'rtc_restart_request':
        _handleRtcRelay(session, type, msg);
        return;
      default:
        _handleRoomAction(session, type, msg);
    }
  }

  void _handlePeekRoom(ClientConnection connection, Map<String, dynamic> msg) {
    final String roomCode = ((msg['roomCode'] as String?) ?? '')
        .trim()
        .toUpperCase();
    if (roomCode.isEmpty) {
      connection.sendJson({
        'type': 'room_preview',
        'roomCode': roomCode,
        'found': false,
      });
      return;
    }
    final LudoRoom? room = _rooms[roomCode];
    if (room == null) {
      connection.sendJson({
        'type': 'room_preview',
        'roomCode': roomCode,
        'found': false,
      });
      return;
    }
    connection.sendJson(room.toPreviewJson());
  }

  void _handleCreateRoom(ClientSession session, Map<String, dynamic> msg) {
    _detachFromCurrentRoom(session);

    final String clientId = _resolveClientId(session, msg);
    final String playerName = (msg['playerName'] as String?) ?? 'Host';
    final LudoColor? preferredColor = LudoColor.tryParse(
      msg['preferredColor'] as String?,
    );
    final TokenArchetype? archetype = TokenArchetype.tryParse(
      msg['archetype'] as String?,
    );
    final PlayerAvatar? avatar = PlayerAvatar.tryParse(
      msg['avatar'] as String?,
    );
    final DiceStyle? diceStyle = DiceStyle.tryParse(
      msg['diceStyle'] as String?,
    );

    final String roomCode = _generateUniqueRoomCode();
    final LudoRoom room = LudoRoom(
      roomCode: roomCode,
      hostClientId: clientId,
      onStateChanged: _broadcastRoomState,
      rng: _rng,
    );
    room.assignHostSeat(
      clientId: clientId,
      playerName: playerName,
      preferredColor: preferredColor,
      archetype: archetype,
      avatar: avatar,
      diceStyle: diceStyle,
    );

    _rooms[roomCode] = room;
    session.clientId = clientId;
    session.roomCode = roomCode;
    _broadcastRoomState(room);
  }

  void _handleJoinRoom(ClientSession session, Map<String, dynamic> msg) {
    final String roomCode = ((msg['roomCode'] as String?) ?? '')
        .trim()
        .toUpperCase();
    if (roomCode.isEmpty) {
      _sendError(session.connection, 'MISSING_ROOM_CODE', 'Enter a room code.');
      return;
    }

    final LudoRoom? room = _rooms[roomCode];
    if (room == null) {
      _sendError(
        session.connection,
        'ROOM_NOT_FOUND',
        'Room "$roomCode" was not found.',
      );
      return;
    }

    if (session.roomCode != null && session.roomCode != roomCode) {
      _detachFromCurrentRoom(session);
    }

    final String clientId = _resolveClientId(session, msg);
    final String playerName = (msg['playerName'] as String?) ?? 'Player';
    final LudoColor? preferredColor = LudoColor.tryParse(
      msg['preferredColor'] as String?,
    );
    final TokenArchetype? archetype = TokenArchetype.tryParse(
      msg['archetype'] as String?,
    );
    final PlayerAvatar? avatar = PlayerAvatar.tryParse(
      msg['avatar'] as String?,
    );
    final DiceStyle? diceStyle = DiceStyle.tryParse(
      msg['diceStyle'] as String?,
    );

    session.clientId = clientId;
    session.roomCode = roomCode;

    final (_, String? notice) = room.joinOrReconnect(
      clientId: clientId,
      playerName: playerName,
      preferredColor: preferredColor,
      archetype: archetype,
      avatar: avatar,
      diceStyle: diceStyle,
    );
    if (notice != null) {
      session.connection.sendJson({'type': 'notice', 'message': notice});
    }
  }

  void _handleLeaveRoom(ClientSession session) {
    _detachFromCurrentRoom(session);
    session.connection.sendJson({'type': 'left_room'});
  }

  void _detachFromCurrentRoom(ClientSession session) {
    final String? roomCode = session.roomCode;
    final String? clientId = session.clientId;
    session.roomCode = null;
    if (roomCode == null || clientId == null) return;

    _removeCallMember(roomCode, clientId, notify: true);
    final LudoRoom? room = _rooms[roomCode];
    if (room == null) return;

    room.removeClient(clientId);
    if (room.activeHumanSeats.isEmpty) {
      room.dispose();
      _rooms.remove(roomCode);
      _roomCallMembers.remove(roomCode);
    }
  }

  void _handleCallJoin(ClientSession session) {
    final String? roomCode = session.roomCode;
    final String? clientId = session.clientId;
    if (roomCode == null || clientId == null) return;
    final members = _roomCallMembers.putIfAbsent(roomCode, () => <String>{});
    final List<String> existing = members
        .where((id) => id != clientId)
        .toList();
    members.add(clientId);

    session.connection.sendJson({
      'type': 'call_joined',
      'roomCode': roomCode,
      'clientId': clientId,
      'peers': existing,
    });
    _broadcastToCallMembers(roomCode, {
      'type': 'call_peer_joined',
      'roomCode': roomCode,
      'clientId': clientId,
    }, exceptClientId: clientId);
  }

  void _handleCallLeave(ClientSession session) {
    final String? roomCode = session.roomCode;
    final String? clientId = session.clientId;
    if (roomCode == null || clientId == null) return;
    _removeCallMember(roomCode, clientId, notify: true);
  }

  void _handleCallMute(ClientSession session, Map<String, dynamic> msg) {
    final String? roomCode = session.roomCode;
    final String? clientId = session.clientId;
    if (roomCode == null || clientId == null) return;
    final bool muted = msg['muted'] == true;
    _broadcastToCallMembers(roomCode, {
      'type': 'call_peer_muted',
      'roomCode': roomCode,
      'clientId': clientId,
      'muted': muted,
    }, exceptClientId: clientId);
  }

  void _handleRtcRelay(
    ClientSession session,
    String type,
    Map<String, dynamic> msg,
  ) {
    final String? roomCode = session.roomCode;
    final String? clientId = session.clientId;
    final String? toClientId = (msg['toClientId'] as String?)?.trim();
    if (roomCode == null ||
        clientId == null ||
        toClientId == null ||
        toClientId.isEmpty) {
      return;
    }
    final Set<String>? members = _roomCallMembers[roomCode];
    if (members == null ||
        !members.contains(clientId) ||
        !members.contains(toClientId)) {
      return;
    }

    for (final entry in _sessions.entries) {
      final s = entry.value;
      if (s.roomCode == roomCode && s.clientId == toClientId) {
        s.connection.sendJson({
          'type': type,
          'roomCode': roomCode,
          'fromClientId': clientId,
          'toClientId': toClientId,
          if (msg['sdp'] != null) 'sdp': msg['sdp'],
          if (msg['candidate'] != null) 'candidate': msg['candidate'],
        });
      }
    }
  }

  void _removeCallMember(
    String roomCode,
    String clientId, {
    required bool notify,
  }) {
    final Set<String>? members = _roomCallMembers[roomCode];
    if (members == null) return;
    final bool removed = members.remove(clientId);
    if (members.isEmpty) _roomCallMembers.remove(roomCode);
    if (removed && notify) {
      _broadcastToCallMembers(roomCode, {
        'type': 'call_peer_left',
        'roomCode': roomCode,
        'clientId': clientId,
      });
    }
  }

  void _broadcastToCallMembers(
    String roomCode,
    Map<String, dynamic> payload, {
    String? exceptClientId,
  }) {
    final Set<String>? members = _roomCallMembers[roomCode];
    if (members == null || members.isEmpty) return;
    for (final session in _sessions.values) {
      final String? cid = session.clientId;
      if (session.roomCode == roomCode &&
          cid != null &&
          members.contains(cid) &&
          cid != exceptClientId) {
        session.connection.sendJson(payload);
      }
    }
  }

  void _handleRoomAction(
    ClientSession session,
    String type,
    Map<String, dynamic> msg,
  ) {
    final String? roomCode = session.roomCode;
    final String? clientId = session.clientId;
    if (roomCode == null || clientId == null) {
      _sendError(
        session.connection,
        'NOT_IN_ROOM',
        'Join or create a room first.',
      );
      return;
    }

    final LudoRoom? room = _rooms[roomCode];
    if (room == null) {
      session.roomCode = null;
      _sendError(
        session.connection,
        'ROOM_NOT_FOUND',
        'This room is no longer active.',
      );
      return;
    }

    String? error;
    switch (type) {
      case 'claim_seat':
        final color = LudoColor.tryParse(msg['color'] as String?);
        if (color == null) {
          error = 'Invalid seat color.';
        } else {
          error = room.claimSeat(
            clientId,
            color,
            (msg['playerName'] as String?) ?? 'Player',
          );
        }
        break;
      case 'take_over_bot':
        final color = LudoColor.tryParse(msg['color'] as String?);
        if (color == null) {
          error = 'Invalid seat color.';
        } else {
          error = room.takeOverBot(
            clientId,
            color,
            (msg['playerName'] as String?) ?? 'Player',
          );
        }
        break;
      case 'set_archetype':
        final color = LudoColor.tryParse(msg['color'] as String?);
        final archetype = TokenArchetype.tryParse(msg['archetype'] as String?);
        if (color == null || archetype == null) {
          error = 'Invalid token style selection.';
        } else {
          error = room.setArchetype(clientId, color, archetype);
        }
        break;
      case 'set_avatar':
        final color = LudoColor.tryParse(msg['color'] as String?);
        final avatar = PlayerAvatar.tryParse(msg['avatar'] as String?);
        if (color == null || avatar == null) {
          error = 'Invalid avatar selection.';
        } else {
          error = room.setAvatar(clientId, color, avatar);
        }
        break;
      case 'set_dice_style':
        final diceStyle = DiceStyle.tryParse(msg['diceStyle'] as String?);
        if (diceStyle == null) {
          error = 'Invalid dice style selection.';
        } else {
          error = room.setDiceStyle(clientId, diceStyle);
        }
        break;
      case 'update_settings':
        error = room.updateSettings(
          clientId,
          useDoubleDice: msg['useDoubleDice'] as bool?,
          requireCaptureBeforeHome: msg['requireCaptureBeforeHome'] as bool?,
          bonusRollOnHomeEntry: msg['bonusRollOnHomeEntry'] as bool?,
          botDifficulty: BotDifficulty.tryParse(
            msg['botDifficulty'] as String?,
          ),
          gameSpeed: GameSpeed.tryParse(msg['gameSpeed'] as String?),
          diceStyle: DiceStyle.tryParse(msg['diceStyle'] as String?),
          seatModes: msg['seatModes'] is Map<String, dynamic>
              ? msg['seatModes'] as Map<String, dynamic>
              : null,
        );
        break;
      case 'start_game':
        error = room.startGame(clientId);
        break;
      case 'reset_game':
        error = room.resetGame(clientId);
        break;
      case 'rematch_ready':
        error = room.toggleRematchReady(clientId);
        break;
      case 'roll_dice':
        error = room.rollDice(clientId: clientId);
        break;
      case 'select_die':
        final int? index = msg['index'] as int?;
        if (index != null) {
          error = room.selectDie(clientId, index);
        }
        break;
      case 'move_token':
        final int? tokenId = msg['tokenId'] as int?;
        if (tokenId == null) {
          error = 'Missing tokenId.';
        } else {
          error = room.moveToken(tokenId: tokenId, clientId: clientId);
        }
        break;
      case 'emote':
        final String rawText = ((msg['text'] as String?) ?? '').trim();
        if (rawText.isEmpty || rawText.length > 24) {
          error = 'Invalid emote.';
          break;
        }
        final seat = room.seats.where((s) => s.clientId == clientId).firstOrNull;
        if (seat == null) {
          error = 'Only seated players can send emotes.';
          break;
        }
        final payload = {
          'type': 'emote',
          'color': seat.color.name,
          'text': rawText,
          'clientId': clientId,
        };
        for (final other in _sessions.values) {
          if (other.roomCode == room.roomCode) {
            other.connection.sendJson(payload);
          }
        }
        return;
      default:
        error = 'Unknown action "$type".';
    }

    if (error != null) {
      _sendError(session.connection, 'ACTION_REJECTED', error);
    }
  }

  void _broadcastRoomState(LudoRoom room) {
    for (final session in _sessions.values) {
      if (session.roomCode == room.roomCode && session.clientId != null) {
        session.connection.sendJson(room.toSnapshotFor(session.clientId!));
      }
    }
  }

  void pruneIdleRooms({Duration maxIdle = const Duration(minutes: 45)}) {
    final DateTime cutoff = DateTime.now().subtract(maxIdle);
    final List<String> expired = [];
    for (final entry in _rooms.entries) {
      final bool hasConnected = entry.value.seats.any((s) => s.connected);
      if (!hasConnected && entry.value.lastActivityAt.isBefore(cutoff)) {
        expired.add(entry.key);
      }
    }
    for (final code in expired) {
      _rooms[code]?.dispose();
      _rooms.remove(code);
    }
  }

  String _resolveClientId(ClientSession session, Map<String, dynamic> msg) {
    final raw = (msg['clientId'] as String?)?.trim();
    if (raw != null && raw.isNotEmpty) return raw;
    return session.clientId ?? 'c_${_rng.nextInt(1 << 30).toRadixString(36)}';
  }

  String _generateUniqueRoomCode() {
    for (int attempt = 0; attempt < 25; attempt++) {
      final code = List.generate(
        6,
        (_) => _codeAlphabet[_rng.nextInt(_codeAlphabet.length)],
      ).join();
      if (!_rooms.containsKey(code)) return code;
    }
    return 'LUDO${_rng.nextInt(9999).toString().padLeft(4, '0')}';
  }

  void _sendError(ClientConnection connection, String code, String message) {
    connection.sendJson({'type': 'error', 'code': code, 'message': message});
  }

  void dispose() {
    for (final room in _rooms.values) {
      room.dispose();
    }
    _rooms.clear();
  }
}
