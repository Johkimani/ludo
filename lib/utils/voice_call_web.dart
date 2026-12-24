import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

class VoiceCall {
  static final List<void Function()> _listeners = <void Function()>[];
  static void Function(Map<String, dynamic> message)? _send;
  static bool _initialized = false;
  static bool _joined = false;
  static bool _signalingJoined = false;
  static String? _signalingError;
  static bool _muted = false;
  static bool _speaking = false;
  static double _level = 0.0;
  static bool _connected = false;
  static int _connectedPeerCount = 0;
  static List<String> _mutedPeers = const [];
  static bool _turnAvailable = false;
  static List<String> _peers = const [];
  static List<String> _peerStatuses = const [];

  static JSObject? get _api {
    final JSAny? value = web.window.getProperty('ludoVoice'.toJS);
    if (value == null || value.isUndefinedOrNull) return null;
    return value as JSObject;
  }

  static void _ensureInit() {
    if (_initialized) return;
    _initialized = true;
    web.window.setProperty(
      'ludoVoiceOnSend'.toJS,
      ((JSString json) {
        final raw = json.toDart;
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic>) {
            _send?.call(decoded);
          } else if (decoded is Map) {
            _send?.call(Map<String, dynamic>.from(decoded));
          }
        } catch (_) {}
      }).toJS,
    );
    web.window.setProperty(
      'ludoVoiceOnState'.toJS,
      ((JSString json) {
        try {
          final decoded = jsonDecode(json.toDart);
          if (decoded is Map) {
            _joined = decoded['joined'] == true;
            _signalingJoined = decoded['signalingJoined'] == true;
            _signalingError = decoded['signalingError'] as String?;
            _muted = decoded['muted'] == true;
            _speaking = decoded['speaking'] == true;
            _connected = decoded['connected'] == true;
            final connectedCount = decoded['connectedPeerCount'];
            if (connectedCount is num) {
              _connectedPeerCount = connectedCount.toInt();
            }
            final mutedPeers = decoded['mutedPeers'];
            if (mutedPeers is List) {
              _mutedPeers = mutedPeers.map((e) => '$e').toList();
            }
            _turnAvailable = decoded['turnAvailable'] == true;
            final level = decoded['level'];
            if (level is num) _level = level.toDouble();
            final peers = decoded['peers'];
            if (peers is List) {
              _peers = peers
                  .map((e) => e is Map ? '${e['id']}' : '$e')
                  .toList();
              _peerStatuses = peers
                  .whereType<Map>()
                  .map(
                    (e) =>
                        'PC ${e['state'] ?? 'new'}, ICE ${e['iceState'] ?? 'new'}, signaling ${e['signalingState'] ?? 'stable'}',
                  )
                  .toList();
              if (connectedCount is! num) {
                _connectedPeerCount = peers
                    .whereType<Map>()
                    .where((e) => e['state'] == 'connected')
                    .length;
              }
            }
          }
        } catch (_) {}
        for (final l in List<void Function()>.of(_listeners)) {
          l();
        }
      }).toJS,
    );
  }

  static bool get supported => _api != null;
  static bool get joined => _joined;
  static bool get signalingJoined => _signalingJoined;
  static String? get signalingError => _signalingError;
  static bool get muted => _muted;
  static bool get speaking => _speaking;
  static double get level => _level;
  static bool get connected => _connected;
  static int get connectedPeerCount => _connectedPeerCount;
  static int get mutedPeerCount => _mutedPeers.length;
  static bool get turnAvailable => _turnAvailable;
  static List<String> get peers => _peers;
  static String get peerStatusSummary => _peerStatuses.join('; ');

  static void setSend(void Function(Map<String, dynamic> message) send) {
    _ensureInit();
    _send = send;
  }

  static void addListener(void Function() listener) {
    _ensureInit();
    _listeners.add(listener);
  }

  static void removeListener(void Function() listener) {
    _listeners.remove(listener);
  }

  static Future<void> join(String clientId) async {
    _ensureInit();
    final JSAny? fn = _api?.getProperty('join'.toJS);
    if (fn == null || fn.isUndefinedOrNull) return;
    final result = (fn as JSFunction).callAsFunction(_api, clientId.toJS);
    if (result != null && !result.isUndefinedOrNull) {
      try {
        await (result as JSPromise).toDart;
      } catch (_) {
        rethrow;
      }
    }
  }

  static Future<bool> resync() async {
    _ensureInit();
    final JSAny? fn = _api?.getProperty('resync'.toJS);
    if (fn == null || fn.isUndefinedOrNull) return false;
    final result = (fn as JSFunction).callAsFunction(_api);
    if (result == null || result.isUndefinedOrNull) return false;
    try {
      final JSBoolean value = await (result as JSPromise<JSBoolean>).toDart;
      return value.toDart;
    } catch (_) {
      return false;
    }
  }

  static Future<void> leave() async {
    _ensureInit();
    final JSAny? fn = _api?.getProperty('leave'.toJS);
    if (fn == null || fn.isUndefinedOrNull) return;
    final result = (fn as JSFunction).callAsFunction(_api);
    if (result != null && !result.isUndefinedOrNull) {
      try {
        await (result as JSPromise).toDart;
      } catch (_) {}
    }
    _joined = false;
    _signalingJoined = false;
    _connected = false;
    _connectedPeerCount = 0;
    _mutedPeers = const [];
    _muted = false;
    _peers = const [];
    _peerStatuses = const [];
  }

  static Future<void> toggleMute() async {
    _ensureInit();
    final JSAny? fn = _api?.getProperty('toggleMute'.toJS);
    if (fn == null || fn.isUndefinedOrNull) return;
    (fn as JSFunction).callAsFunction(_api);
  }

  static Future<void> handleSignal(Map<String, dynamic> msg) async {
    _ensureInit();
    final JSAny? fn = _api?.getProperty('handleSignal'.toJS);
    if (fn == null || fn.isUndefinedOrNull) return;
    final jsObj = msg.jsify();
    final result = (fn as JSFunction).callAsFunction(_api, jsObj);
    if (result != null && !result.isUndefinedOrNull) {
      try {
        await (result as JSPromise).toDart;
      } catch (_) {}
    }
  }
}
