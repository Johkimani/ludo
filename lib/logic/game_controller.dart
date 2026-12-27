import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:ludo_game/logic/board_coordinates.dart';
import 'package:ludo_game/models/board_theme.dart';
import 'package:ludo_game/models/cosmetics.dart';
import 'package:ludo_game/models/match_stats.dart';
import 'package:ludo_game/models/online_models.dart';
import 'package:ludo_game/models/player.dart';
import 'package:ludo_game/models/token.dart';
import 'package:ludo_game/services/client_identity.dart';
import 'package:ludo_game/services/match_history_store.dart';
import 'package:ludo_game/services/multiplayer_client.dart';
import 'package:ludo_game/utils/local_prefs.dart';
import 'package:ludo_game/utils/sound_fx.dart';

enum BotDifficulty { medium, hard, expert }

enum GameSpeed { slow, normal }

class GameController extends ChangeNotifier {
  final Random _rng;
  Timer? _botTimer;
  Timer? _stepTimer;
  Timer? _burstTimer;
  int _nextBurstId = 1;
  int _nextEmoteId = 1;

  final Map<LudoColor, PlayerMatchStats> _matchStats = {
    LudoColor.red: PlayerMatchStats(),
    LudoColor.green: PlayerMatchStats(),
    LudoColor.yellow: PlayerMatchStats(),
    LudoColor.blue: PlayerMatchStats(),
  };
  final Map<LudoColor, EmoteEvent> _activeEmotes = {};
  final Map<LudoColor, Timer> _emoteTimers = {};
  final Set<LudoColor> _rematchReadyColors = {};
  StreamSubscription<Map<String, dynamic>>? _emoteSub;
  int? _lastRemoteBurstId;
  int? _lastRemoteDieOne;
  int? _lastRemoteDieTwo;
  LudoColor? _lastRemoteTurnColor;
  bool _lastRemoteHadWinner = false;

  final List<Player> players = [
    Player(color: LudoColor.red, name: 'Red', isBot: false),
    Player(color: LudoColor.green, name: 'Green', isBot: true),
    Player(color: LudoColor.yellow, name: 'Yellow', isBot: true),
    Player(color: LudoColor.blue, name: 'Blue', isBot: true),
  ];

  int _currentPlayerIndex = 0;
  int? _diceValue;
  int? _dieOne;
  int? _dieTwo;
  List<int> _remainingDice = [];
  int? _selectedDieIndex;
  bool _useDoubleDice = false;
  bool _hasRolledThisTurn = false;
  bool _turnEarnedBonus = false;
  int _consecutiveDoubles = 0;
  bool _isAnimatingMove = false;
  bool _isEditingSettings = false;
  bool _requireCaptureBeforeHome = false;
  bool _bonusRollOnHomeEntry = false;
  BotDifficulty _botDifficulty = BotDifficulty.medium;
  GameSpeed _gameSpeed = GameSpeed.normal;
  DiceStyle _diceStyle = DiceStyle.classic;
  BoardTheme _boardTheme = BoardTheme.classic;
  Player? _winner;
  bool _recordedMatchOutcome = false;
  CaptureBurstEvent? _activeCaptureBurst;

  final Map<LudoColor, bool> _hasCapturedOpponent = {
    LudoColor.red: false,
    LudoColor.green: false,
    LudoColor.yellow: false,
    LudoColor.blue: false,
  };

  MultiplayerClient? _multiplayerClient;
  StreamSubscription<Map<String, dynamic>>? _roomStateSub;
  StreamSubscription<Map<String, dynamic>>? _roomPreviewSub;
  StreamSubscription<String>? _roomNoticeSub;
  StreamSubscription<String>? _roomErrorSub;
  StreamSubscription<void>? _leftRoomSub;
  bool _isOnline = false;
  String? _roomCode;
  OnlineRoomPhase _onlinePhase = OnlineRoomPhase.lobby;
  String? _hostClientId;
  String? _localClientId;
  LudoColor? _localPlayerColor;
  String? _onlineError;
  String? _onlineNotice;
  Map<String, dynamic>? _roomPreview;
  void Function(String message)? onOnlineError;
  void Function(String message)? onOnlineNotice;

  GameController({MultiplayerClient? multiplayerClient, Random? rng})
    : _rng = rng ?? Random() {
    if (multiplayerClient != null) {
      attachMultiplayerClient(multiplayerClient);
    }
    _loadLocalPrefs();
    _applyInitialTurnForHuman(scheduleBotIfNeeded: true);
  }

  void _loadLocalPrefs() {
    for (final player in players) {
      final String? archetypeName = LocalPrefs.getString(
        'ludo.archetype.${player.color.name}',
      );
      if (archetypeName != null) {
        for (final value in TokenArchetype.values) {
          if (value.name == archetypeName) {
            for (final token in player.tokens) {
              token.archetype = value;
            }
            break;
          }
        }
      }

      final String? avatarName = LocalPrefs.getString(
        'ludo.avatar.${player.color.name}',
      );
      if (avatarName != null) {
        for (final value in PlayerAvatar.values) {
          if (value.name == avatarName) {
            player.avatar = value;
            break;
          }
        }
      }
    }

    final String? themeName = LocalPrefs.getString('ludo.boardTheme');
    if (themeName != null) {
      for (final value in BoardTheme.values) {
        if (value.name == themeName) {
          _boardTheme = value;
          break;
        }
      }
    }

    final String? diceName = LocalPrefs.getString('ludo.diceStyle');
    if (diceName != null) {
      for (final value in DiceStyle.values) {
        if (value.name == diceName) {
          _diceStyle = value;
          for (final player in players) {
            player.diceStyle = value;
          }
          break;
        }
      }
    }
  }

  Map<LudoColor, PlayerMatchStats> get matchStats => _matchStats;
  Set<LudoColor> get rematchReadyColors => Set.unmodifiable(_rematchReadyColors);
  EmoteEvent? activeEmoteFor(LudoColor color) => _activeEmotes[color];

  void toggleRematchReady() {
    if (!_isOnline || _localPlayerColor == null) return;
    _multiplayerClient?.send({'type': 'rematch_ready'});
  }

  void sendEmote(String text, {LudoColor? senderColor}) {
    final String clean = text.trim();
    if (clean.isEmpty) return;
    if (_isOnline) {
      if (_localPlayerColor == null) return;
      _multiplayerClient?.send({'type': 'emote', 'text': clean});
      return;
    }
    final LudoColor resolvedColor = senderColor ??
        (currentPlayer.isBot ? LudoColor.red : currentPlayer.color);
    _showEmote(resolvedColor, clean);
  }

  void _showEmote(LudoColor color, String text) {
    _emoteTimers[color]?.cancel();
    _activeEmotes[color] = EmoteEvent(
      id: _nextEmoteId++,
      color: color,
      text: text,
      timestamp: DateTime.now(),
    );
    SoundFx.playEmote();
    notifyListeners();
    _emoteTimers[color] = Timer(const Duration(milliseconds: 2400), () {
      _activeEmotes.remove(color);
      notifyListeners();
    });
  }

  Future<void> retryOnlineReconnect() async {
    final client = _multiplayerClient;
    if (client == null) return;
    await client.retryReconnect();
  }

  String? get lastSavedRoomCode => LocalPrefs.getString('ludo.lastRoomCode');

  Future<void> rejoinLastSavedRoom() async {
    final String? savedCode = LocalPrefs.getString('ludo.lastRoomCode');
    final String? savedUrl = LocalPrefs.getString('ludo.lastRoomWsUrl');
    if (savedCode == null || savedCode.isEmpty) return;
    await joinOnlineRoom(
      wsUrl: (savedUrl != null && savedUrl.isNotEmpty)
          ? savedUrl
          : MultiplayerServerConfig.defaultWsUrl(),
      roomCode: savedCode,
      playerName: ClientIdentityStore.getPlayerName(),
    );
  }

  bool get isOnline => _isOnline;
  String? get roomCode => _roomCode;
  OnlineRoomPhase get onlinePhase => _onlinePhase;
  String? get hostClientId => _hostClientId;
  String? get localClientId => _localClientId;
  LudoColor? get localPlayerColor => _localPlayerColor;
  bool get isOnlineHost =>
      _isOnline && _hostClientId != null && _hostClientId == _localClientId;
  bool get isSpectator => _isOnline && _localPlayerColor == null;
  OnlineConnectionStatus get connectionStatus =>
      _multiplayerClient?.status ?? OnlineConnectionStatus.disconnected;
  String? get onlineServerUrl => _multiplayerClient?.serverUrl;
  String? get onlineError => _onlineError;
  String? get onlineNotice => _onlineNotice;
  Map<String, dynamic>? get roomPreview => _roomPreview;
  Stream<Map<String, dynamic>>? get onCallEvent =>
      _multiplayerClient?.onCallEvent;
  void sendMultiplayerMessage(Map<String, dynamic> message) {
    _multiplayerClient?.send(message);
  }

  bool get canLocalHumanInteract {
    if (!_isOnline) {
      return !currentPlayer.isBot && !isGameOver && !_isEditingSettings;
    }
    return _onlinePhase == OnlineRoomPhase.playing &&
        !isGameOver &&
        !currentPlayer.isBot &&
        _localPlayerColor != null &&
        _localPlayerColor == currentPlayer.color;
  }

  void attachMultiplayerClient(MultiplayerClient client) {
    if (_multiplayerClient == client) return;
    _roomStateSub?.cancel();
    _roomPreviewSub?.cancel();
    _roomNoticeSub?.cancel();
    _roomErrorSub?.cancel();
    _leftRoomSub?.cancel();
    _emoteSub?.cancel();
    _multiplayerClient?.removeListener(_onClientStatusChanged);

    _multiplayerClient = client;
    client.addListener(_onClientStatusChanged);
    _roomStateSub = client.onRoomState.listen(applyRemoteSnapshot);
    _emoteSub = client.onEmote.listen((msg) {
      final LudoColor? color = _parseColor(msg['color'] as String?);
      final String text = ((msg['text'] as String?) ?? '').trim();
      if (color != null && text.isNotEmpty) {
        _showEmote(color, text);
      }
    });
    _roomPreviewSub = client.onRoomPreview.listen((preview) {
      _roomPreview = preview;
      notifyListeners();
    });
    _roomNoticeSub = client.onNotice.listen((message) {
      _onlineNotice = message;
      onOnlineNotice?.call(message);
      notifyListeners();
    });
    _roomErrorSub = client.onError.listen((message) {
      if (message.toLowerCase().contains('was not found') ||
          message.toLowerCase().contains('no longer active')) {
        LocalPrefs.setString('ludo.lastRoomCode', '');
      }
      _onlineError = message;
      onOnlineError?.call(message);
      notifyListeners();
    });
    _leftRoomSub = client.onLeftRoom.listen((_) {
      LocalPrefs.setString('ludo.lastRoomCode', '');
      _resetToLocalOfflineDefaults();
    });
  }

  Future<void> peekOnlineRoom({
    required String wsUrl,
    required String roomCode,
  }) async {
    final String normalized = roomCode.trim().toUpperCase();
    if (normalized.length < 4) {
      _roomPreview = null;
      notifyListeners();
      return;
    }
    final client = _ensureMultiplayerClient();
    await client.peekRoom(wsUrl: wsUrl, roomCode: normalized);
  }

  void clearRoomPreview() {
    _roomPreview = null;
    notifyListeners();
  }

  void _onClientStatusChanged() {
    notifyListeners();
  }

  Future<void> createOnlineRoom({
    required String wsUrl,
    required String playerName,
    LudoColor? preferredColor,
    TokenArchetype? archetype,
    PlayerAvatar? avatar,
    DiceStyle? diceStyle,
  }) async {
    final client = _ensureMultiplayerClient();
    final String clientId = ClientIdentityStore.getOrCreateClientId();
    ClientIdentityStore.setPlayerName(playerName);
    ClientIdentityStore.setSavedServerUrl(wsUrl);
    _localClientId = clientId;
    _onlineError = null;
    _onlineNotice = null;
    notifyListeners();

    await client.connectAndSend(
      wsUrl: wsUrl,
      clientId: clientId,
      playerName: playerName,
      initialMessage: {
        'type': 'create_room',
        'clientId': clientId,
        'playerName': playerName.trim(),
        if (preferredColor != null) 'preferredColor': preferredColor.name,
        if (archetype != null) 'archetype': archetype.name,
        if (avatar != null) 'avatar': avatar.name,
        if (diceStyle != null) 'diceStyle': diceStyle.name,
      },
    );
  }

  Future<void> joinOnlineRoom({
    required String wsUrl,
    required String roomCode,
    required String playerName,
    LudoColor? preferredColor,
    TokenArchetype? archetype,
    PlayerAvatar? avatar,
    DiceStyle? diceStyle,
  }) async {
    final client = _ensureMultiplayerClient();
    final String clientId = ClientIdentityStore.getOrCreateClientId();
    ClientIdentityStore.setPlayerName(playerName);
    ClientIdentityStore.setSavedServerUrl(wsUrl);
    _localClientId = clientId;
    _onlineError = null;
    _onlineNotice = null;
    notifyListeners();

    await client.connectAndSend(
      wsUrl: wsUrl,
      clientId: clientId,
      playerName: playerName,
      initialMessage: {
        'type': 'join_room',
        'roomCode': roomCode.trim().toUpperCase(),
        'clientId': clientId,
        'playerName': playerName.trim(),
        if (preferredColor != null) 'preferredColor': preferredColor.name,
        if (archetype != null) 'archetype': archetype.name,
        if (avatar != null) 'avatar': avatar.name,
        if (diceStyle != null) 'diceStyle': diceStyle.name,
      },
    );
  }

  void claimOnlineSeat(LudoColor color, String playerName) {
    if (!_isOnline) return;
    _multiplayerClient?.send({
      'type': 'claim_seat',
      'color': color.name,
      'playerName': playerName.trim(),
    });
  }

  void takeOverOnlineBot(LudoColor color, String playerName) {
    if (!_isOnline) return;
    _multiplayerClient?.send({
      'type': 'take_over_bot',
      'color': color.name,
      'playerName': playerName.trim(),
    });
  }

  void setOnlineSeatBot(LudoColor color, bool botEnabled) {
    if (!_isOnline || !isOnlineHost) return;
    _multiplayerClient?.send({
      'type': 'update_settings',
      'seatModes': {color.name: botEnabled ? 'bot' : 'off'},
    });
  }

  void startOnlineGame() {
    if (!_isOnline || !isOnlineHost) return;
    _multiplayerClient?.send({'type': 'start_game'});
  }

  Future<void> leaveOnlineRoom() async {
    await _multiplayerClient?.leaveRoom();
    _resetToLocalOfflineDefaults();
  }

  MultiplayerClient _ensureMultiplayerClient() {
    if (_multiplayerClient == null) {
      attachMultiplayerClient(MultiplayerClient());
    }
    return _multiplayerClient!;
  }

  void _resetToLocalOfflineDefaults() {
    _isOnline = false;
    _roomCode = null;
    _onlinePhase = OnlineRoomPhase.lobby;
    _hostClientId = null;
    _localPlayerColor = null;
    _onlineError = null;

    const Map<LudoColor, (String, bool)> defaults = {
      LudoColor.red: ('Red', false),
      LudoColor.green: ('Green', true),
      LudoColor.yellow: ('Yellow', true),
      LudoColor.blue: ('Blue', true),
    };
    for (final player in players) {
      final (name, isBot) = defaults[player.color]!;
      player.name = name;
      player.isBot = isBot;
      player.isActive = true;
      player.isConnected = true;
      player.clientId = null;
      player.avatar = PlayerAvatar.defaultForColor(player.color, isBot: isBot);
      player.diceStyle = DiceStyle.classic;
      for (final token in player.tokens) {
        token.stepIndex = -1;
      }
    }
    _roomPreview = null;
    _onlineNotice = null;
    _recordedMatchOutcome = false;
    _rematchReadyColors.clear();
    for (final color in LudoColor.values) {
      _hasCapturedOpponent[color] = false;
      _matchStats[color]?.reset();
    }
    _applyInitialTurnForHuman(scheduleBotIfNeeded: true);
  }

  void applyRemoteSnapshot(Map<String, dynamic> snapshot) {
    _botTimer?.cancel();
    _stepTimer?.cancel();
    _burstTimer?.cancel();

    _isOnline = true;
    _onlineError = null;
    _roomCode = snapshot['roomCode'] as String?;
    if (_roomCode != null && _roomCode!.isNotEmpty) {
      LocalPrefs.setString('ludo.lastRoomCode', _roomCode!);
      final String? url = _multiplayerClient?.serverUrl;
      if (url != null && url.isNotEmpty) {
        LocalPrefs.setString('ludo.lastRoomWsUrl', url);
      }
    }
    _onlinePhase = OnlineRoomPhase.tryParse(snapshot['phase'] as String?);
    _hostClientId = snapshot['hostClientId'] as String?;
    _localClientId = (snapshot['yourClientId'] as String?) ?? _localClientId;
    _localPlayerColor = _parseColor(snapshot['yourColor'] as String?);

    final dynamic rawPlayers = snapshot['players'];
    if (rawPlayers is List) {
      for (final item in rawPlayers) {
        if (item is! Map<String, dynamic>) continue;
        final LudoColor? color = _parseColor(item['color'] as String?);
        if (color == null) continue;
        final Player seat = players.firstWhere((p) => p.color == color);
        seat.name = (item['name'] as String?) ?? seat.name;
        seat.isBot = (item['isBot'] as bool?) ?? false;
        seat.isActive = (item['isActive'] as bool?) ?? true;
        seat.isConnected = (item['connected'] as bool?) ?? true;
        seat.clientId = item['clientId'] as String?;
        seat.avatar = PlayerAvatar.tryParse(
          item['avatar'] as String?,
          color: color,
          isBot: seat.isBot,
        );
        seat.diceStyle = DiceStyle.tryParse(item['diceStyle'] as String?);

        final TokenArchetype archetype = _parseArchetype(
          item['archetype'] as String?,
        );
        final dynamic rawTokens = item['tokens'];
        if (rawTokens is List) {
          for (final rawToken in rawTokens) {
            if (rawToken is! Map<String, dynamic>) continue;
            final int? id = rawToken['id'] as int?;
            final int? stepIndex = rawToken['stepIndex'] as int?;
            if (id != null && id >= 0 && id < seat.tokens.length) {
              seat.tokens[id].archetype = archetype;
              if (stepIndex != null) {
                seat.tokens[id].stepIndex = stepIndex;
              }
            }
          }
        }
      }
    }

    final LudoColor? currentColor = _parseColor(
      snapshot['currentPlayerColor'] as String?,
    );
    if (currentColor != null) {
      final int idx = players.indexWhere((p) => p.color == currentColor);
      if (idx >= 0) _currentPlayerIndex = idx;
    }

    _diceValue = snapshot['diceValue'] as int?;
    _dieOne = snapshot['dieOne'] as int?;
    _dieTwo = snapshot['dieTwo'] as int?;
    final dynamic rawRemaining = snapshot['remainingDice'];
    _remainingDice = rawRemaining is List
        ? rawRemaining.whereType<int>().toList()
        : <int>[];
    _selectedDieIndex = snapshot['selectedDieIndex'] as int?;
    _hasRolledThisTurn = (snapshot['hasRolledThisTurn'] as bool?) ?? false;
    _isAnimatingMove = (snapshot['isAnimatingMove'] as bool?) ?? false;
    _consecutiveDoubles = (snapshot['consecutiveDoubles'] as int?) ?? 0;

    final dynamic capturedMap = snapshot['hasCapturedOpponent'];
    if (capturedMap is Map) {
      for (final color in LudoColor.values) {
        final val = capturedMap[color.name];
        if (val is bool) {
          _hasCapturedOpponent[color] = val;
        }
      }
    }

    final dynamic rawSettings = snapshot['settings'];
    if (rawSettings is Map) {
      _useDoubleDice = (rawSettings['useDoubleDice'] as bool?) ?? false;
      _requireCaptureBeforeHome =
          (rawSettings['requireCaptureBeforeHome'] as bool?) ?? false;
      _bonusRollOnHomeEntry =
          (rawSettings['bonusRollOnHomeEntry'] as bool?) ?? false;
      _botDifficulty = _parseBotDifficulty(
        rawSettings['botDifficulty'] as String?,
      );
      _gameSpeed = _parseGameSpeed(rawSettings['gameSpeed'] as String?);
      _diceStyle = DiceStyle.tryParse(rawSettings['diceStyle'] as String?);
      for (final seat in players) {
        seat.diceStyle = _diceStyle;
      }
    }

    final LudoColor? winnerColor = _parseColor(
      snapshot['winnerColor'] as String?,
    );
    _winner = winnerColor == null
        ? null
        : players.firstWhere((p) => p.color == winnerColor);

    _rematchReadyColors.clear();
    final dynamic rawRematch = snapshot['rematchReadyColors'];
    if (rawRematch is List) {
      for (final item in rawRematch) {
        final LudoColor? color = _parseColor(item as String?);
        if (color != null) _rematchReadyColors.add(color);
      }
    }

    // Trigger sound effects & basic stats on remote events
    final bool hasWinnerNow = _winner != null;
    if (hasWinnerNow && !_lastRemoteHadWinner) {
      SoundFx.playVictory();
      _recordMatchOutcomeIfNeeded();
    } else if (!hasWinnerNow) {
      _recordedMatchOutcome = false;
    }
    _lastRemoteHadWinner = hasWinnerNow;

    final LudoColor turnColor = currentPlayer.color;
    final bool diceChanged = _dieOne != null &&
        (_dieOne != _lastRemoteDieOne ||
            _dieTwo != _lastRemoteDieTwo ||
            turnColor != _lastRemoteTurnColor);
    if (diceChanged && _onlinePhase == OnlineRoomPhase.playing) {
      SoundFx.playDiceRoll();
      final stats = _matchStats[turnColor];
      if (stats != null) {
        if (_dieOne == 6) stats.sixesRolled++;
        if (_dieTwo == 6) stats.sixesRolled++;
        if (_useDoubleDice && _dieOne != null && _dieTwo == _dieOne) {
          stats.doublesRolled++;
        }
      }
    }
    _lastRemoteDieOne = _dieOne;
    _lastRemoteDieTwo = _dieTwo;
    _lastRemoteTurnColor = turnColor;

    final dynamic rawBurst = snapshot['captureBurst'];
    if (rawBurst is Map<String, dynamic>) {
      final LudoColor? attacker = _parseColor(
        rawBurst['attackerColor'] as String?,
      );
      if (attacker != null) {
        final int burstId = (rawBurst['id'] as int?) ?? _nextBurstId++;
        final TokenArchetype burstArchetype =
            _parseArchetype(rawBurst['archetype'] as String?);
        _activeCaptureBurst = CaptureBurstEvent(
          id: burstId,
          attackerColor: attacker,
          archetype: burstArchetype,
          row: (rawBurst['row'] as int?) ?? 7,
          col: (rawBurst['col'] as int?) ?? 7,
        );
        if (burstId != _lastRemoteBurstId) {
          _lastRemoteBurstId = burstId;
          _matchStats[attacker]?.captures++;
          SoundFx.playCapture(burstArchetype);
        }
      } else {
        _activeCaptureBurst = null;
      }
    } else {
      _activeCaptureBurst = null;
    }

    notifyListeners();
  }

  static LudoColor? _parseColor(String? raw) {
    if (raw == null) return null;
    for (final c in LudoColor.values) {
      if (c.name == raw) return c;
    }
    return null;
  }

  static TokenArchetype _parseArchetype(String? raw) {
    for (final a in TokenArchetype.values) {
      if (a.name == raw) return a;
    }
    return TokenArchetype.classic;
  }

  static BotDifficulty _parseBotDifficulty(String? raw) {
    // Legacy beginner rooms/settings now use Medium.
    if (raw == 'beginner') return BotDifficulty.medium;
    for (final d in BotDifficulty.values) {
      if (d.name == raw) return d;
    }
    return BotDifficulty.medium;
  }

  static GameSpeed _parseGameSpeed(String? raw) {
    // Legacy fast rooms/settings now use Normal.
    if (raw == 'fast') return GameSpeed.normal;
    for (final s in GameSpeed.values) {
      if (s.name == raw) return s;
    }
    return GameSpeed.normal;
  }

  Player get currentPlayer => players[_currentPlayerIndex];
  int? get diceValue => _diceValue;
  int? get dieOne => _dieOne;
  int? get dieTwo => _dieTwo;
  List<int> get remainingDice => List.unmodifiable(_remainingDice);
  int? get selectedDieIndex => _selectedDieIndex;
  bool get useDoubleDice => _useDoubleDice;
  bool get hasRolledThisTurn => _hasRolledThisTurn;
  int get consecutiveDoubles => _consecutiveDoubles;
  bool get isAnimatingMove => _isAnimatingMove;
  bool get isEditingSettings => _isEditingSettings;
  bool get requireCaptureBeforeHome => _requireCaptureBeforeHome;
  bool get bonusRollOnHomeEntry => _bonusRollOnHomeEntry;
  BotDifficulty get botDifficulty => _botDifficulty;
  GameSpeed get gameSpeed => _gameSpeed;
  DiceStyle get diceStyle => _diceStyle;
  BoardTheme get boardTheme => _boardTheme;
  Player? get winner => _winner;
  bool get isGameOver => _winner != null;
  CaptureBurstEvent? get activeCaptureBurst => _activeCaptureBurst;

  int? get selectedDieValue {
    if (_selectedDieIndex == null) return null;
    if (_selectedDieIndex == 0) return _dieOne;
    if (_selectedDieIndex == 1) return _dieTwo;
    return null;
  }

  int get stepDurationMs {
    switch (_gameSpeed) {
      case GameSpeed.slow:
        return 190;
      case GameSpeed.normal:
        return 115;
    }
  }

  int get botDelayMs {
    switch (_gameSpeed) {
      case GameSpeed.slow:
        return 850;
      case GameSpeed.normal:
        return 520;
    }
  }

  List<int> get availableDiceSteps {
    if (!_hasRolledThisTurn) return const [];
    if (!_useDoubleDice) {
      return _remainingDice.isNotEmpty
          ? _remainingDice
          : (_diceValue == null ? const [] : [_diceValue!]);
    }

    final List<int> options = [..._remainingDice];
    if (_remainingDice.length >= 2) {
      options.add(_remainingDice[0] + _remainingDice[1]);
    }
    return options;
  }

  bool hasPlayerCaptured(LudoColor color) =>
      _hasCapturedOpponent[color] ?? false;

  List<LudoToken> get allTokens => players
      .where((player) => player.isActive)
      .expand((player) => player.tokens)
      .toList();

  TokenArchetype archetypeForColor(LudoColor color) {
    for (final player in players) {
      if (player.color == color && player.tokens.isNotEmpty) {
        return player.tokens.first.archetype;
      }
    }
    return TokenArchetype.classic;
  }

  void setPlayerArchetype(LudoColor color, TokenArchetype archetype) {
    LocalPrefs.setString('ludo.archetype.${color.name}', archetype.name);
    if (_isOnline) {
      _multiplayerClient?.send({
        'type': 'set_archetype',
        'color': color.name,
        'archetype': archetype.name,
      });
      return;
    }
    for (final player in players) {
      if (player.color == color) {
        for (final token in player.tokens) {
          token.archetype = archetype;
        }
        break;
      }
    }
    notifyListeners();
  }

  PlayerAvatar avatarForColor(LudoColor color) {
    return players.firstWhere((p) => p.color == color).avatar;
  }

  void setPlayerAvatar(LudoColor color, PlayerAvatar avatar) {
    LocalPrefs.setString('ludo.avatar.${color.name}', avatar.name);
    if (_isOnline) {
      _multiplayerClient?.send({
        'type': 'set_avatar',
        'color': color.name,
        'avatar': avatar.name,
      });
      return;
    }
    for (final player in players) {
      if (player.color == color) {
        player.avatar = avatar;
        break;
      }
    }
    notifyListeners();
  }

  void setBoardTheme(BoardTheme theme) {
    _boardTheme = theme;
    LocalPrefs.setString('ludo.boardTheme', theme.name);
    notifyListeners();
  }

  void setDiceStyle(DiceStyle style) {
    LocalPrefs.setString('ludo.diceStyle', style.name);
    if (_isOnline) {
      if (!isOnlineHost) return;
      _multiplayerClient?.send({
        'type': 'set_dice_style',
        'diceStyle': style.name,
      });
      return;
    }
    _diceStyle = style;
    for (final player in players) {
      player.diceStyle = style;
    }
    LocalPrefs.setString('ludo.diceStyle', style.name);
    notifyListeners();
  }

  void selectDieAt(int index) {
    if (_isOnline) {
      if (!canLocalHumanInteract ||
          !_useDoubleDice ||
          !_hasRolledThisTurn ||
          _isAnimatingMove) {
        return;
      }
      if (index != 0 && index != 1) return;
      final int? chosenFace = index == 0 ? _dieOne : _dieTwo;
      if (chosenFace == null || !_remainingDice.contains(chosenFace)) return;
      _multiplayerClient?.send({'type': 'select_die', 'index': index});
      return;
    }

    if (!_useDoubleDice ||
        !_hasRolledThisTurn ||
        _isAnimatingMove ||
        isGameOver) {
      return;
    }
    if (index != 0 && index != 1) return;

    final int? chosenFace = index == 0 ? _dieOne : _dieTwo;
    if (chosenFace == null || !_remainingDice.contains(chosenFace)) return;

    _selectedDieIndex = _selectedDieIndex == index ? null : index;
    notifyListeners();
  }

  void setUseDoubleDice(bool enabled) {
    if (_isOnline) {
      if (!isOnlineHost) return;
      _multiplayerClient?.send({
        'type': 'update_settings',
        'useDoubleDice': enabled,
      });
      return;
    }
    if (_useDoubleDice == enabled) return;
    _useDoubleDice = enabled;
    _dieOne = null;
    _dieTwo = null;
    _diceValue = null;
    _remainingDice = [];
    _selectedDieIndex = null;
    _turnEarnedBonus = false;
    _consecutiveDoubles = 0;
    _hasRolledThisTurn = false;
    notifyListeners();
  }

  void setGameSpeed(GameSpeed speed) {
    if (_isOnline) {
      if (!isOnlineHost) return;
      _multiplayerClient?.send({
        'type': 'update_settings',
        'gameSpeed': speed.name,
      });
      return;
    }
    if (_gameSpeed == speed) return;
    _gameSpeed = speed;
    notifyListeners();
  }

  int _findHumanPlayerIndex() {
    final int humanIndex = players.indexWhere((player) => !player.isBot);
    return humanIndex >= 0 ? humanIndex : 0;
  }

  void _applyInitialTurnForHuman({required bool scheduleBotIfNeeded}) {
    _botTimer?.cancel();
    _stepTimer?.cancel();
    _burstTimer?.cancel();
    _activeCaptureBurst = null;
    _isAnimatingMove = false;
    _currentPlayerIndex = _findHumanPlayerIndex();
    _diceValue = null;
    _dieOne = null;
    _dieTwo = null;
    _remainingDice = [];
    _selectedDieIndex = null;
    _turnEarnedBonus = false;
    _consecutiveDoubles = 0;
    _hasRolledThisTurn = false;
    _winner = null;
    notifyListeners();

    if (scheduleBotIfNeeded &&
        !_isEditingSettings &&
        !isGameOver &&
        currentPlayer.isBot) {
      _scheduleBotRoll(delayMs: botDelayMs);
    }
  }

  void setEditingSettings(bool editing) {
    if (_isOnline) return;
    if (_isEditingSettings == editing) return;
    _isEditingSettings = editing;

    if (_isEditingSettings) {
      _botTimer?.cancel();
      notifyListeners();
      return;
    }

    if (!isGameOver && !_isAnimatingMove) {
      if (!_hasRolledThisTurn && currentPlayer.isBot) {
        _scheduleBotRoll(delayMs: botDelayMs);
      } else if (_hasRolledThisTurn) {
        final List<LudoToken> movable = validTokensForCurrentTurn;
        if (currentPlayer.isBot || movable.length == 1) {
          _handlePostRoll(movable, isBot: currentPlayer.isBot);
        }
      }
    }
    notifyListeners();
  }

  void setRequireCaptureBeforeHome(bool enabled) {
    if (_isOnline) {
      if (!isOnlineHost) return;
      _multiplayerClient?.send({
        'type': 'update_settings',
        'requireCaptureBeforeHome': enabled,
      });
      return;
    }
    _requireCaptureBeforeHome = enabled;
    notifyListeners();
  }

  void setBonusRollOnHomeEntry(bool enabled) {
    if (_isOnline) {
      if (!isOnlineHost) return;
      _multiplayerClient?.send({
        'type': 'update_settings',
        'bonusRollOnHomeEntry': enabled,
      });
      return;
    }
    _bonusRollOnHomeEntry = enabled;
    notifyListeners();
  }

  void setBotDifficulty(BotDifficulty difficulty) {
    if (_isOnline) {
      if (!isOnlineHost) return;
      _multiplayerClient?.send({
        'type': 'update_settings',
        'botDifficulty': difficulty.name,
      });
      return;
    }
    _botDifficulty = difficulty;
    notifyListeners();
  }

  bool _canTokenMoveSteps(LudoToken token, int steps) {
    if (steps <= 0) return false;
    if (token.color != currentPlayer.color) return false;
    if (token.isFinished) return false;

    if (token.isInYard) {
      return steps == 6;
    }

    final int targetStep = token.stepIndex + steps;
    if (targetStep > 56) return false;

    if (targetStep > 50 &&
        _requireCaptureBeforeHome &&
        !hasPlayerCaptured(token.color)) {
      return false;
    }

    return !_crossesOpponentBarricade(token, steps);
  }

  /// An opponent's same-color stack of two or more tokens on a non-safe outer
  /// square blocks the route: a move may neither land on nor pass through it.
  bool _crossesOpponentBarricade(LudoToken token, int steps) {
    if (token.isInYard || token.stepIndex > 50 || steps <= 0) return false;

    final int lastOuterStep = (token.stepIndex + steps).clamp(0, 50).toInt();
    for (int step = token.stepIndex + 1; step <= lastOuterStep; step++) {
      final int trackIndex =
          (BoardCoordinates.startOffsetFor(token.color) + step) %
          BoardCoordinates.outerTrack.length;
      if (_isOpponentBarricadeAt(trackIndex, token.color)) return true;
    }
    return false;
  }

  bool _isOpponentBarricadeAt(int trackIndex, LudoColor movingColor) {
    if (BoardCoordinates.isSafeOuterTrackIndex(trackIndex)) return false;

    for (final player in players) {
      if (player.color == movingColor) continue;
      int stackCount = 0;
      for (final token in player.tokens) {
        if (BoardCoordinates.outerTrackIndexForToken(token) == trackIndex &&
            ++stackCount >= 2) {
          return true;
        }
      }
    }
    return false;
  }

  int? bestStepsForToken(LudoToken token) {
    if (isGameOver || _isAnimatingMove || !_hasRolledThisTurn) return null;
    if (_remainingDice.isEmpty) return null;

    if (!_useDoubleDice) {
      final int steps = _remainingDice.first;
      return _canTokenMoveSteps(token, steps) ? steps : null;
    }

    final int? explicitFace = selectedDieValue;
    if (explicitFace != null &&
        _remainingDice.contains(explicitFace) &&
        _canTokenMoveSteps(token, explicitFace)) {
      return explicitFace;
    }

    if (token.isInYard) {
      return _remainingDice.contains(6) ? 6 : null;
    }

    for (final int die in _remainingDice) {
      if (_canTokenMoveSteps(token, die) &&
          _wouldCaptureEnemyWithSteps(token, die)) {
        return die;
      }
    }

    for (final int die in _remainingDice) {
      if (_canTokenMoveSteps(token, die)) {
        return die;
      }
    }

    if (_remainingDice.length >= 2) {
      final int sum = _remainingDice[0] + _remainingDice[1];
      if (_canTokenMoveSteps(token, sum)) {
        return sum;
      }
    }

    return null;
  }

  bool canMoveToken(LudoToken token) {
    return bestStepsForToken(token) != null;
  }

  List<LudoToken> get validTokensForCurrentTurn =>
      currentPlayer.tokens.where(canMoveToken).toList();

  void _consumeStepsFromPool(int stepsUsed) {
    final int exactIndex = _remainingDice.indexOf(stepsUsed);
    if (exactIndex >= 0) {
      _remainingDice.removeAt(exactIndex);
    } else if (_remainingDice.length >= 2 &&
        _remainingDice[0] + _remainingDice[1] == stepsUsed) {
      _remainingDice.clear();
    } else if (_remainingDice.isNotEmpty) {
      _remainingDice.removeAt(0);
    }

    if (_selectedDieIndex == 0 &&
        (_dieOne == null || !_remainingDice.contains(_dieOne))) {
      _selectedDieIndex = null;
    } else if (_selectedDieIndex == 1 &&
        (_dieTwo == null || !_remainingDice.contains(_dieTwo))) {
      _selectedDieIndex = null;
    }
  }

  void _handlePostRoll(List<LudoToken> movable, {required bool isBot}) {
    if (movable.isEmpty) {
      _botTimer = Timer(Duration(milliseconds: botDelayMs), () {
        if (_isEditingSettings) return;
        _finishTurnAfterDiceExhausted();
      });
      return;
    }

    if (isBot && !_isEditingSettings) {
      _botTimer = Timer(Duration(milliseconds: botDelayMs), () {
        if (_isEditingSettings) return;
        final LudoToken chosen = _pickBotToken(movable);
        selectToken(chosen, fromBot: true);
      });
      return;
    }

    if (!isBot && !_isEditingSettings && movable.length == 1) {
      _botTimer = Timer(Duration(milliseconds: (botDelayMs * 0.6).round()), () {
        if (_isEditingSettings || isGameOver || _isAnimatingMove) return;
        selectToken(movable.first, fromBot: false);
      });
    }
  }

  void rollDice({bool fromBot = false}) {
    if (_isOnline) {
      if (fromBot ||
          !canLocalHumanInteract ||
          _hasRolledThisTurn ||
          _isAnimatingMove) {
        return;
      }
      _multiplayerClient?.send({'type': 'roll_dice'});
      return;
    }

    if (isGameOver || _hasRolledThisTurn || _isAnimatingMove) return;
    if (_isEditingSettings && !fromBot) return;
    if (currentPlayer.isBot && !fromBot) return;

    _botTimer?.cancel();
    _selectedDieIndex = null;

    if (_useDoubleDice) {
      final int first = _rng.nextInt(6) + 1;
      final int second = _rng.nextInt(6) + 1;
      _dieOne = first;
      _dieTwo = second;
      _diceValue = first + second;
      SoundFx.playDiceRoll();
      final stats = _matchStats[currentPlayer.color];
      if (stats != null) {
        if (first == 6) stats.sixesRolled++;
        if (second == 6) stats.sixesRolled++;
        if (first == second) stats.doublesRolled++;
      }

      if (first == second) {
        _consecutiveDoubles += 1;
        if (_consecutiveDoubles >= 3) {
          // Third consecutive doubles: dismiss the roll and pass turn.
          _consecutiveDoubles = 0;
          _turnEarnedBonus = false;
          _remainingDice = [];
          _hasRolledThisTurn = false;
          _currentPlayerIndex = (_currentPlayerIndex + 1) % players.length;
          notifyListeners();
          if (!_isEditingSettings && !isGameOver && currentPlayer.isBot) {
            _scheduleBotRoll(delayMs: botDelayMs);
          }
          return;
        }
      } else {
        _consecutiveDoubles = 0;
      }

      _remainingDice = [first, second];
    } else {
      final int rolled = _rng.nextInt(6) + 1;
      _dieOne = rolled;
      _dieTwo = null;
      _diceValue = rolled;
      SoundFx.playDiceRoll();
      if (rolled == 6) {
        _matchStats[currentPlayer.color]?.sixesRolled++;
      }
      _consecutiveDoubles = 0;
      _remainingDice = [rolled];
    }

    _hasRolledThisTurn = true;
    notifyListeners();

    final List<LudoToken> movable = validTokensForCurrentTurn;
    _handlePostRoll(movable, isBot: currentPlayer.isBot);
  }

  LudoToken _pickBotToken(List<LudoToken> movable) {
    return _pickScoredToken(movable, difficulty: _botDifficulty);
  }

  LudoToken _pickScoredToken(
    List<LudoToken> movable, {
    required BotDifficulty difficulty,
  }) {
    final bool isExpert = difficulty == BotDifficulty.expert;
    final bool isHardOrExpert = difficulty != BotDifficulty.medium;
    final int activeTokens = currentPlayer.tokens
        .where((t) => !t.isInYard && !t.isFinished)
        .length;

    LudoToken bestToken = movable.first;
    double bestScore = double.negativeInfinity;

    for (final token in movable) {
      final int rolled = bestStepsForToken(token) ?? 1;
      double score = 0;
      final bool leavesYard = token.isInYard && rolled == 6;
      final int nextStep = leavesYard ? 0 : token.stepIndex + rolled;

      if (_wouldCaptureEnemyWithSteps(token, rolled)) {
        score += switch (difficulty) {
          BotDifficulty.medium => 105,
          BotDifficulty.hard => 140,
          BotDifficulty.expert => 175,
        };
        if (!hasPlayerCaptured(token.color) && _requireCaptureBeforeHome) {
          score += isExpert ? 70 : 45;
        }
      }

      if (nextStep == 56) {
        score += switch (difficulty) {
          BotDifficulty.medium => 95,
          BotDifficulty.hard => 120,
          BotDifficulty.expert => 145,
        };
        if (_bonusRollOnHomeEntry) {
          score += isExpert ? 35 : 25;
        }
      }

      if (leavesYard) {
        if (activeTokens == 0) {
          score += switch (difficulty) {
            BotDifficulty.medium => 75,
            BotDifficulty.hard => 95,
            BotDifficulty.expert => 110,
          };
        } else if (activeTokens < 3) {
          score += switch (difficulty) {
            BotDifficulty.medium => 42,
            BotDifficulty.hard => 72,
            BotDifficulty.expert => 88,
          };
        } else {
          score += switch (difficulty) {
            BotDifficulty.medium => 12,
            BotDifficulty.hard => 35,
            BotDifficulty.expert => 55,
          };
        }
      } else {
        score +=
            nextStep *
            switch (difficulty) {
              BotDifficulty.medium => 0.9,
              BotDifficulty.hard => 1.15,
              BotDifficulty.expert => 1.3,
            };
        if (nextStep > 50) {
          score += switch (difficulty) {
            BotDifficulty.medium => 40,
            BotDifficulty.hard => 55,
            BotDifficulty.expert => 75,
          };
        }
      }

      if (nextStep <= 50) {
        final int targetTrackIndex =
            (BoardCoordinates.startOffsetFor(token.color) + nextStep) %
            BoardCoordinates.outerTrack.length;
        if (BoardCoordinates.isSafeOuterTrackIndex(targetTrackIndex)) {
          score += switch (difficulty) {
            BotDifficulty.medium => 25,
            BotDifficulty.hard => 45,
            BotDifficulty.expert => 60,
          };
        } else {
          final int threatCount = _countThreatsToTrackIndex(
            targetTrackIndex,
            movingColor: token.color,
          );
          if (threatCount > 0) {
            score -=
                threatCount *
                switch (difficulty) {
                  BotDifficulty.medium => 32,
                  BotDifficulty.hard => 65,
                  BotDifficulty.expert => 105,
                };
          }
        }

        if (isExpert) {
          score +=
              _countOwnTokensAtTrackIndex(
                targetTrackIndex,
                movingColor: token.color,
                excluding: token,
              ) *
              45;
          if (!token.isInYard && token.stepIndex <= 50) {
            final int? currentTrack = BoardCoordinates.outerTrackIndexForToken(
              token,
            );
            if (currentTrack != null &&
                _countOwnTokensAtTrackIndex(
                      currentTrack,
                      movingColor: token.color,
                      excluding: token,
                    ) >
                    0) {
              score -= 40;
            }
          }
        }
      }

      if (isHardOrExpert && !token.isInYard && token.stepIndex <= 50) {
        final int? currentTrack = BoardCoordinates.outerTrackIndexForToken(
          token,
        );
        if (currentTrack != null &&
            !BoardCoordinates.isSafeOuterTrackIndex(currentTrack)) {
          final int currentThreats = _countThreatsToTrackIndex(
            currentTrack,
            movingColor: token.color,
          );
          if (currentThreats > 0) {
            score += currentThreats * (isExpert ? 65 : 35);
          }
        }
      }

      score += _rng.nextDouble() * (isExpert ? 0.75 : 2.5);

      if (score > bestScore) {
        bestScore = score;
        bestToken = token;
      }
    }

    return bestToken;
  }

  int _countOwnTokensAtTrackIndex(
    int targetTrackIndex, {
    required LudoColor movingColor,
    LudoToken? excluding,
  }) {
    int ownTokens = 0;
    for (final player in players) {
      if (player.color != movingColor) continue;
      for (final own in player.tokens) {
        if (identical(own, excluding) ||
            own.isInYard ||
            own.isFinished ||
            own.stepIndex > 50) {
          continue;
        }
        if (BoardCoordinates.outerTrackIndexForToken(own) == targetTrackIndex) {
          ownTokens++;
        }
      }
    }
    return ownTokens;
  }

  int _countThreatsToTrackIndex(
    int targetTrackIndex, {
    required LudoColor movingColor,
  }) {
    int threats = 0;
    final int trackLen = BoardCoordinates.outerTrack.length;

    for (final player in players) {
      if (player.color == movingColor) continue;
      for (final enemy in player.tokens) {
        if (enemy.isInYard || enemy.isFinished || enemy.stepIndex > 50) {
          continue;
        }
        final int? enemyTrack = BoardCoordinates.outerTrackIndexForToken(enemy);
        if (enemyTrack == null) continue;

        final int distance =
            (targetTrackIndex - enemyTrack + trackLen) % trackLen;
        if (distance >= 1 && distance <= 6) {
          threats++;
        }
      }
    }
    return threats;
  }

  bool _wouldCaptureEnemyWithSteps(LudoToken token, int steps) {
    if (token.isInYard) return false;
    final int nextStep = token.stepIndex + steps;
    if (nextStep > 50) return false;

    final int targetTrackIndex =
        (BoardCoordinates.startOffsetFor(token.color) + nextStep) %
        BoardCoordinates.outerTrack.length;
    if (BoardCoordinates.isSafeOuterTrackIndex(targetTrackIndex) ||
        _isOpponentBarricadeAt(targetTrackIndex, token.color)) {
      return false;
    }

    for (final player in players) {
      if (player.color == token.color) continue;
      for (final enemy in player.tokens) {
        if (!BoardCoordinates.canTokenBeCaptured(enemy)) continue;
        final int? enemyTrack = BoardCoordinates.outerTrackIndexForToken(enemy);
        if (enemyTrack == targetTrackIndex) {
          return true;
        }
      }
    }
    return false;
  }

  void selectToken(LudoToken token, {bool fromBot = false}) {
    if (_isOnline) {
      if (fromBot ||
          !canLocalHumanInteract ||
          bestStepsForToken(token) == null) {
        return;
      }
      _multiplayerClient?.send({'type': 'move_token', 'tokenId': token.id});
      return;
    }

    final int? rolled = bestStepsForToken(token);
    if (rolled == null) return;
    if (_isEditingSettings && !fromBot) return;
    if (currentPlayer.isBot && !fromBot) return;

    _botTimer?.cancel();
    _stepTimer?.cancel();

    final List<int> pathSteps = [];

    if (token.isInYard && rolled == 6) {
      pathSteps.add(0);
    } else {
      final int endStep = (token.stepIndex + rolled).clamp(0, 56);
      for (int step = token.stepIndex + 1; step <= endStep; step++) {
        pathSteps.add(step);
      }
    }

    if (pathSteps.isEmpty) return;

    _consumeStepsFromPool(rolled);
    _isAnimatingMove = true;
    notifyListeners();

    int index = 0;
    void tickStep() {
      token.stepIndex = pathSteps[index];
      SoundFx.playStep();
      notifyListeners();
      index++;

      if (index < pathSteps.length) {
        _stepTimer = Timer(Duration(milliseconds: stepDurationMs), tickStep);
      } else {
        _isAnimatingMove = false;
        _finishTokenMove(token);
      }
    }

    tickStep();
  }

  void _triggerCaptureBurst(LudoToken attacker) {
    final (row, col) = BoardCoordinates.gridPositionForToken(attacker);
    _burstTimer?.cancel();
    _activeCaptureBurst = CaptureBurstEvent(
      id: _nextBurstId++,
      attackerColor: attacker.color,
      archetype: attacker.archetype,
      row: row,
      col: col,
    );
    notifyListeners();

    _burstTimer = Timer(const Duration(milliseconds: 850), () {
      _activeCaptureBurst = null;
      notifyListeners();
    });
  }

  bool _isDoublesRoll() {
    return _useDoubleDice &&
        _dieOne != null &&
        _dieTwo != null &&
        _dieOne == _dieTwo;
  }

  void _finishTokenMove(LudoToken token) {
    final bool capturedOpponent = _captureOpponentsIfApplicable(token);
    if (capturedOpponent) {
      _hasCapturedOpponent[token.color] = true;
      SoundFx.playCapture(token.archetype);
      _triggerCaptureBurst(token);
    } else if (token.isFinished) {
      SoundFx.playHomeEntry();
    } else {
      final int? trackIdx = BoardCoordinates.outerTrackIndexForToken(token);
      if (trackIdx != null && BoardCoordinates.isSafeOuterTrackIndex(trackIdx)) {
        _matchStats[token.color]?.safeLandings++;
        SoundFx.playSafeStar();
      }
    }

    final bool enteredHomeTriangle = _bonusRollOnHomeEntry && token.isFinished;
    if (capturedOpponent || enteredHomeTriangle) {
      _turnEarnedBonus = true;
    }

    if (currentPlayer.hasWon) {
      _winner = currentPlayer;
      SoundFx.playVictory();
      _recordMatchOutcomeIfNeeded();
      _remainingDice = [];
      _selectedDieIndex = null;
      _hasRolledThisTurn = true;
      notifyListeners();
      return;
    }

    // If remaining dice still have legal moves on this turn, continue using them
    // while preserving `_turnEarnedBonus` for when the dice pool finishes.
    if (_remainingDice.isNotEmpty && validTokensForCurrentTurn.isNotEmpty) {
      notifyListeners();
      final List<LudoToken> movable = validTokensForCurrentTurn;
      _handlePostRoll(movable, isBot: currentPlayer.isBot);
      return;
    }

    _finishTurnAfterDiceExhausted();
  }

  void _finishTurnAfterDiceExhausted() {
    final bool rolledBonusSix = !_useDoubleDice && _dieOne == 6;
    final bool grantBonus =
        _turnEarnedBonus ||
        rolledBonusSix ||
        (_isDoublesRoll() && _consecutiveDoubles < 3);

    _remainingDice = [];
    _selectedDieIndex = null;
    _turnEarnedBonus = false;
    _advanceTurn(grantBonusRoll: grantBonus);
  }

  bool _captureOpponentsIfApplicable(LudoToken movedToken) {
    if (movedToken.isInYard ||
        movedToken.isFinished ||
        movedToken.stepIndex > 50) {
      return false;
    }

    final int? targetTrackIndex = BoardCoordinates.outerTrackIndexForToken(
      movedToken,
    );
    if (targetTrackIndex == null) return false;
    if (BoardCoordinates.isSafeOuterTrackIndex(targetTrackIndex) ||
        _isOpponentBarricadeAt(targetTrackIndex, movedToken.color)) {
      return false;
    }

    bool capturedAny = false;
    for (final player in players) {
      if (player.color == movedToken.color) continue;

      for (final enemyToken in player.tokens) {
        if (!BoardCoordinates.canTokenBeCaptured(enemyToken)) continue;
        final int? enemyTrackIndex = BoardCoordinates.outerTrackIndexForToken(
          enemyToken,
        );
        if (enemyTrackIndex == targetTrackIndex) {
          enemyToken.stepIndex = -1;
          _matchStats[movedToken.color]?.captures++;
          _matchStats[enemyToken.color]?.timesCaptured++;
          capturedAny = true;
        }
      }
    }
    return capturedAny;
  }

  void _scheduleBotRoll({int? delayMs}) {
    _botTimer?.cancel();
    _botTimer = Timer(Duration(milliseconds: delayMs ?? botDelayMs), () {
      if (!_isEditingSettings && !isGameOver && currentPlayer.isBot) {
        rollDice(fromBot: true);
      }
    });
  }

  void _advanceTurn({required bool grantBonusRoll}) {
    _hasRolledThisTurn = false;
    _remainingDice = [];
    _selectedDieIndex = null;
    _turnEarnedBonus = false;
    if (!grantBonusRoll) {
      _consecutiveDoubles = 0;
      _currentPlayerIndex = (_currentPlayerIndex + 1) % players.length;
    }
    notifyListeners();

    if (!_isEditingSettings &&
        !isGameOver &&
        currentPlayer.isBot &&
        !_hasRolledThisTurn) {
      _scheduleBotRoll(delayMs: botDelayMs);
    }
  }

  void setBotEnabled(LudoColor color, bool isBot) {
    if (_isOnline) {
      setOnlineSeatBot(color, isBot);
      return;
    }
    for (final player in players) {
      if (player.color == color) {
        player.isBot = isBot;
        player.avatar = PlayerAvatar.defaultForColor(color, isBot: isBot);
        break;
      }
    }

    if (!isGameOver && !_hasRolledThisTurn && _diceValue == null) {
      _currentPlayerIndex = _findHumanPlayerIndex();
      notifyListeners();
      if (!_isEditingSettings && currentPlayer.isBot) {
        _scheduleBotRoll(delayMs: botDelayMs);
      }
      return;
    }

    notifyListeners();
    if (!_isEditingSettings &&
        !isGameOver &&
        currentPlayer.color == color &&
        currentPlayer.isBot &&
        !_hasRolledThisTurn) {
      _scheduleBotRoll(delayMs: botDelayMs);
    }
  }

  void resetGame() {
    if (_isOnline) {
      if (isOnlineHost) {
        _multiplayerClient?.send({'type': 'reset_game'});
      }
      return;
    }
    for (final player in players) {
      for (final token in player.tokens) {
        token.stepIndex = -1;
      }
    }
    _recordedMatchOutcome = false;
    _rematchReadyColors.clear();
    for (final color in LudoColor.values) {
      _hasCapturedOpponent[color] = false;
      _matchStats[color]?.reset();
    }
    _applyInitialTurnForHuman(scheduleBotIfNeeded: true);
  }

  void _recordMatchOutcomeIfNeeded() {
    if (_recordedMatchOutcome || _winner == null) return;
    final LudoColor? myColor = _isOnline
        ? _localPlayerColor
        : players.where((p) => p.isActive && !p.isBot).firstOrNull?.color;
    if (myColor == null) return;

    _recordedMatchOutcome = true;
    final String username = ClientIdentityStore.getPlayerName();
    final bool didWin = _winner!.color == myColor;

    for (final p in players) {
      if (!p.isActive || p.color == myColor) continue;
      MatchHistoryStore.recordMatch(
        username: username,
        opponentName: p.name,
        won: didWin,
        isBot: p.isBot,
      );
    }
  }

  @override
  void dispose() {
    _botTimer?.cancel();
    _stepTimer?.cancel();
    _burstTimer?.cancel();
    for (final timer in _emoteTimers.values) {
      timer.cancel();
    }
    _roomStateSub?.cancel();
    _roomPreviewSub?.cancel();
    _roomNoticeSub?.cancel();
    _roomErrorSub?.cancel();
    _leftRoomSub?.cancel();
    _emoteSub?.cancel();
    _multiplayerClient?.removeListener(_onClientStatusChanged);
    _multiplayerClient?.dispose();
    super.dispose();
  }
}
