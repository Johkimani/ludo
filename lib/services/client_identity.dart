import 'dart:math';

import 'client_identity_io.dart'
    if (dart.library.js_interop) 'client_identity_web.dart' as storage;

class ClientIdentityStore {
  static const String _clientIdKey = 'ludo_client_id';
  static const String _playerNameKey = 'ludo_player_name';
  static const String _serverUrlKey = 'ludo_server_url';

  static String? _memoryClientId;
  static String? _memoryPlayerName;
  static String? _memoryServerUrl;

  static String getOrCreateClientId() {
    if (_memoryClientId != null) return _memoryClientId!;
    final String? stored = storage.readStoredValue(_clientIdKey);
    if (stored != null && stored.trim().isNotEmpty) {
      _memoryClientId = stored.trim();
      return _memoryClientId!;
    }
    final Random rng = Random();
    final String generated =
        'p_${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}_${rng.nextInt(1 << 24).toRadixString(36)}';
    _memoryClientId = generated;
    storage.writeStoredValue(_clientIdKey, generated);
    return generated;
  }

  static String getPlayerName() {
    return _memoryPlayerName ??
        storage.readStoredValue(_playerNameKey) ??
        'Player';
  }

  static void setPlayerName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    _memoryPlayerName = trimmed;
    storage.writeStoredValue(_playerNameKey, trimmed);
  }

  static String? getSavedServerUrl() {
    return _memoryServerUrl ?? storage.readStoredValue(_serverUrlKey);
  }

  static void setSavedServerUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return;
    _memoryServerUrl = trimmed;
    storage.writeStoredValue(_serverUrlKey, trimmed);
  }
}
