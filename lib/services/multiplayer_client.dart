import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:ludo_game/models/online_models.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

typedef ChannelFactory = WebSocketChannel Function(Uri uri);

class MultiplayerClient extends ChangeNotifier {
  final ChannelFactory _channelFactory;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _reconnectTimer;
  Timer? _pingTimer;

  OnlineConnectionStatus _status = OnlineConnectionStatus.disconnected;
  String? _serverUrl;
  String? _activeRoomCode;
  String? _activeClientId;
  String? _activePlayerName;
  String? _lastError;
  bool _manualDisconnect = false;
  int _reconnectAttempts = 0;

  final StreamController<Map<String, dynamic>> _roomStateController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _roomPreviewController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<String> _noticeController =
      StreamController<String>.broadcast();
  final StreamController<String> _errorController =
      StreamController<String>.broadcast();
  final StreamController<void> _leftRoomController =
      StreamController<void>.broadcast();
  final StreamController<Map<String, dynamic>> _callEventController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _emoteController =
      StreamController<Map<String, dynamic>>.broadcast();

  MultiplayerClient({ChannelFactory? channelFactory})
    : _channelFactory = channelFactory ?? WebSocketChannel.connect;

  OnlineConnectionStatus get status => _status;
  String? get serverUrl => _serverUrl;
  String? get activeRoomCode => _activeRoomCode;
  String? get lastError => _lastError;
  bool get isConnected => _status == OnlineConnectionStatus.connected;

  Stream<Map<String, dynamic>> get onRoomState => _roomStateController.stream;
  Stream<Map<String, dynamic>> get onRoomPreview =>
      _roomPreviewController.stream;
  Stream<String> get onNotice => _noticeController.stream;
  Stream<String> get onError => _errorController.stream;
  Stream<void> get onLeftRoom => _leftRoomController.stream;
  Stream<Map<String, dynamic>> get onCallEvent => _callEventController.stream;
  Stream<Map<String, dynamic>> get onEmote => _emoteController.stream;

  Future<void> peekRoom({
    required String wsUrl,
    required String roomCode,
  }) async {
    final String normalizedCode = roomCode.trim().toUpperCase();
    if (normalizedCode.isEmpty) return;

    if (_status == OnlineConnectionStatus.connected &&
        _serverUrl == wsUrl.trim()) {
      send({'type': 'peek_room', 'roomCode': normalizedCode});
      return;
    }

    _manualDisconnect = false;
    _serverUrl = wsUrl.trim();
    await _openSocket(
      initialMessage: {'type': 'peek_room', 'roomCode': normalizedCode},
    );
  }

  Future<void> connectAndSend({
    required String wsUrl,
    required Map<String, dynamic> initialMessage,
    String? clientId,
    String? playerName,
  }) async {
    _manualDisconnect = false;
    _reconnectTimer?.cancel();
    _reconnectAttempts = 0;
    _lastError = null;
    _serverUrl = wsUrl.trim();
    _activeClientId = clientId;
    _activePlayerName = playerName;
    // A cold Render instance may reject the first WebSocket attempt before
    // room_state arrives. Remember the requested room immediately so the
    // reconnect loop can retry the join while the service wakes.
    if (initialMessage['type'] == 'join_room') {
      _activeRoomCode =
          (initialMessage['roomCode'] as String?)?.trim().toUpperCase();
    } else {
      _activeRoomCode = null;
    }

    await _openSocket(initialMessage: initialMessage);
  }

  Future<void> _openSocket({Map<String, dynamic>? initialMessage}) async {
    final String? url = _serverUrl;
    if (url == null || url.isEmpty) {
      _emitError('Server WebSocket URL is empty.');
      return;
    }

    Uri uri;
    try {
      uri = Uri.parse(url);
      if (uri.scheme != 'ws' && uri.scheme != 'wss') {
        _emitError('Server URL must start with ws:// or wss://');
        return;
      }
    } catch (_) {
      _emitError('Invalid server URL.');
      return;
    }

    await _closeSocketOnly();
    _status = _reconnectAttempts > 0
        ? OnlineConnectionStatus.reconnecting
        : OnlineConnectionStatus.connecting;
    notifyListeners();

    try {
      final channel = _channelFactory(uri);
      _channel = channel;

      await channel.ready;
      if (_channel != channel) return;

      _status = OnlineConnectionStatus.connected;
      _reconnectAttempts = 0;
      _lastError = null;
      notifyListeners();

      _pingTimer?.cancel();
      _pingTimer = Timer.periodic(const Duration(seconds: 15), (_) {
        send({'type': 'ping'});
      });

      _subscription = channel.stream.listen(
        _handleIncomingData,
        onError: (Object error) {
          _handleSocketClosed('Connection lost: $error');
        },
        onDone: () {
          _handleSocketClosed('Disconnected from server.');
        },
      );

      if (initialMessage != null) {
        send(initialMessage);
      }
    } catch (error) {
      _handleSocketClosed('Unable to connect to server ($error).');
    }
  }

  void _handleIncomingData(dynamic raw) {
    if (raw is! String) return;
    Map<String, dynamic> decoded;
    try {
      final dynamic parsed = jsonDecode(raw);
      if (parsed is! Map<String, dynamic>) return;
      decoded = parsed;
    } catch (_) {
      return;
    }

    final String? type = decoded['type'] as String?;
    switch (type) {
      case 'room_state':
        _activeRoomCode = decoded['roomCode'] as String?;
        _lastError = null;
        _roomStateController.add(decoded);
        notifyListeners();
        break;
      case 'room_preview':
        _roomPreviewController.add(decoded);
        notifyListeners();
        break;
      case 'notice':
        final String notice = (decoded['message'] as String?) ?? '';
        if (notice.isNotEmpty) {
          _noticeController.add(notice);
        }
        break;
      case 'error':
        final String message =
            (decoded['message'] as String?) ?? 'Server rejected action.';
        _emitError(message);
        break;
      case 'left_room':
        _activeRoomCode = null;
        _leftRoomController.add(null);
        notifyListeners();
        break;
      case 'call_joined':
      case 'call_peer_joined':
      case 'call_peer_left':
      case 'call_peer_muted':
      case 'rtc_offer':
      case 'rtc_answer':
      case 'rtc_ice':
      case 'rtc_restart_request':
        _callEventController.add(decoded);
        break;
      case 'emote':
        _emoteController.add(decoded);
        break;
      case 'pong':
        break;
    }
  }

  void _handleSocketClosed(String reason) {
    _pingTimer?.cancel();
    _subscription?.cancel();
    _subscription = null;
    _channel = null;

    if (_manualDisconnect) {
      _status = OnlineConnectionStatus.disconnected;
      notifyListeners();
      return;
    }

    if (_activeRoomCode != null &&
        _activeClientId != null &&
        _reconnectAttempts < 30) {
      _reconnectAttempts++;
      _status = OnlineConnectionStatus.reconnecting;
      _lastError = reason;
      notifyListeners();

      final int delaySeconds = (_reconnectAttempts).clamp(1, 5);
      _reconnectTimer?.cancel();
      _reconnectTimer = Timer(Duration(seconds: delaySeconds), () {
        if (_manualDisconnect || _activeRoomCode == null) return;
        _openSocket(
          initialMessage: {
            'type': 'join_room',
            'roomCode': _activeRoomCode,
            'clientId': _activeClientId,
            'playerName': _activePlayerName ?? 'Player',
          },
        );
      });
      return;
    }

    _status = OnlineConnectionStatus.disconnected;
    _emitError(reason);
  }

  /// Triggers an immediate reconnect attempt to the last active room.
  Future<void> retryReconnect() async {
    final String? roomCode = _activeRoomCode;
    final String? clientId = _activeClientId;
    if (roomCode == null || clientId == null) return;
    _manualDisconnect = false;
    _reconnectTimer?.cancel();
    _reconnectAttempts = 0;
    _lastError = null;
    await _openSocket(
      initialMessage: {
        'type': 'join_room',
        'roomCode': roomCode,
        'clientId': clientId,
        'playerName': _activePlayerName ?? 'Player',
      },
    );
  }

  void send(Map<String, dynamic> message) {
    final channel = _channel;
    if (channel == null || _status != OnlineConnectionStatus.connected) {
      return;
    }
    channel.sink.add(jsonEncode(message));
  }

  Future<void> leaveRoom() async {
    send({'type': 'leave_room'});
    _activeRoomCode = null;
    await disconnect();
  }

  Future<void> disconnect() async {
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    _pingTimer?.cancel();
    _activeRoomCode = null;
    _lastError = null;
    await _closeSocketOnly();
    _status = OnlineConnectionStatus.disconnected;
    notifyListeners();
  }

  Future<void> _closeSocketOnly() async {
    _pingTimer?.cancel();
    await _subscription?.cancel();
    _subscription = null;
    try {
      await _channel?.sink.close();
    } catch (_) {}
    _channel = null;
  }

  void _emitError(String message) {
    _lastError = message;
    _errorController.add(message);
    notifyListeners();
  }

  @override
  void dispose() {
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    _pingTimer?.cancel();
    _subscription?.cancel();
    _channel?.sink.close();
    _roomStateController.close();
    _roomPreviewController.close();
    _noticeController.close();
    _errorController.close();
    _leftRoomController.close();
    _callEventController.close();
    super.dispose();
  }
}
