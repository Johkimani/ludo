import 'package:flutter/foundation.dart';

enum OnlineRoomPhase {
  lobby,
  playing,
  finished;

  static OnlineRoomPhase tryParse(String? raw) {
    for (final value in OnlineRoomPhase.values) {
      if (value.name == raw) return value;
    }
    return OnlineRoomPhase.lobby;
  }
}

enum OnlineConnectionStatus {
  disconnected,
  connecting,
  connected,
  reconnecting,
}

class MultiplayerServerConfig {
  static const String _envWsUrl = String.fromEnvironment('LUDO_WS_URL');

  static String defaultWsUrl() {
    if (_envWsUrl.trim().isNotEmpty) {
      return _envWsUrl.trim();
    }

    if (kIsWeb) {
      final Uri base = Uri.base;
      final String? wsParam = base.queryParameters['ws']?.trim();
      if (wsParam != null && wsParam.isNotEmpty) {
        return wsParam;
      }

      if (base.host.isNotEmpty) {
        final bool isLocalDev =
            (base.host == 'localhost' || base.host == '127.0.0.1') &&
                base.port != 8080;
        if (isLocalDev) {
          return 'ws://${base.host}:8080/ws';
        }
        final String scheme = base.scheme == 'https' ? 'wss' : 'ws';
        final String portSuffix = base.hasPort &&
                !((scheme == 'ws' && base.port == 80) ||
                    (scheme == 'wss' && base.port == 443))
            ? ':${base.port}'
            : '';
        return '$scheme://${base.host}$portSuffix/ws';
      }
    }

    return 'ws://localhost:8080/ws';
  }

  static String? initialRoomCodeFromUrl() {
    if (!kIsWeb) return null;
    final String? room = Uri.base.queryParameters['room']?.trim().toUpperCase();
    if (room == null || room.isEmpty) return null;
    return room;
  }

  static String shareableInviteText({
    required String roomCode,
    required String wsUrl,
  }) {
    if (kIsWeb && Uri.base.host.isNotEmpty) {
      final Map<String, String> params = {'room': roomCode};
      if (wsUrl != defaultWsUrl()) {
        params['ws'] = wsUrl;
      }
      final Uri inviteUri = Uri.base.replace(queryParameters: params);
      return inviteUri.toString();
    }
    return 'Join my Ludo match! Room Code: $roomCode\nServer: $wsUrl';
  }

  static String? shareableInviteUrl({
    required String roomCode,
    required String wsUrl,
  }) {
    if (kIsWeb && Uri.base.host.isNotEmpty) {
      final Map<String, String> params = {'room': roomCode};
      if (wsUrl != defaultWsUrl()) {
        params['ws'] = wsUrl;
      }
      return Uri.base.replace(queryParameters: params).toString();
    }
    return null;
  }
}
