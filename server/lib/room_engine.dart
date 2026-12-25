import 'dart:async';
import 'dart:math';

import 'board_math.dart';
import 'models.dart';

class LudoRoom {
  final String roomCode;
  final Random _rng;
  final void Function(LudoRoom room) onStateChanged;

  RoomPhase phase = RoomPhase.lobby;
  String hostClientId;
  DateTime lastActivityAt = DateTime.now();

  final List<PlayerSeat> seats = [
    PlayerSeat(color: LudoColor.red, name: 'Red', isBot: false, isActive: true),
    PlayerSeat(
      color: LudoColor.green,
      name: 'Green',
      isBot: true,
      isActive: true,
    ),
    PlayerSeat(
      color: LudoColor.yellow,
      name: 'Yellow',
      isBot: true,
      isActive: true,
    ),
    PlayerSeat(
      color: LudoColor.blue,
      name: 'Blue',
      isBot: true,
      isActive: true,
    ),
  ];

  final RoomSettings settings = RoomSettings();

  int _currentPlayerIndex = 0;
  int? _diceValue;
  int? _dieOne;
  int? _dieTwo;
  List<int> _remainingDice = [];
  int? _selectedDieIndex;
  bool _hasRolledThisTurn = false;
  bool _turnEarnedBonus = false;
  int _consecutiveDoubles = 0;
  bool _isAnimatingMove = false;
  LudoColor? _winnerColor;
  CaptureBurst? _activeCaptureBurst;
  int _nextBurstId = 1;
  final Set<LudoColor> _rematchReadyColors = {};

  final Map<LudoColor, bool> _hasCapturedOpponent = {
    LudoColor.red: false,
    LudoColor.green: false,
    LudoColor.yellow: false,
    LudoColor.blue: false,
  };

  Timer? _botTimer;
  Timer? _stepTimer;
  Timer? _burstTimer;

  LudoRoom({
    required this.roomCode,
    required this.hostClientId,
    required this.onStateChanged,
    Random? rng,
  }) : _rng = rng ?? Random();

  PlayerSeat get currentPlayer => seats[_currentPlayerIndex];
  bool get isGameOver => _winnerColor != null;

  int get stepDurationMs {
    switch (settings.gameSpeed) {
      case GameSpeed.slow:
        return 190;
      case GameSpeed.normal:
        return 115;
    }
  }

  int get botDelayMs {
    switch (settings.gameSpeed) {
      case GameSpeed.slow:
        return 850;
      case GameSpeed.normal:
        return 520;
    }
  }

  PlayerSeat seatForColor(LudoColor color) =>
      seats.firstWhere((seat) => seat.color == color);

  PlayerSeat? seatForClient(String clientId) {
    for (final seat in seats) {
      if (seat.clientId == clientId) return seat;
    }
    return null;
  }

  List<PlayerSeat> get activeHumanSeats =>
      seats.where((s) => s.isHuman).toList();

  void touch() {
    lastActivityAt = DateTime.now();
  }

  void assignHostSeat({
    required String clientId,
    required String playerName,
    LudoColor? preferredColor,
    TokenArchetype? archetype,
    PlayerAvatar? avatar,
    DiceStyle? diceStyle,
  }) {
    final LudoColor color = preferredColor ?? LudoColor.red;
    for (final seat in seats) {
      if (seat.color == color) {
        seat.name = _sanitizeName(playerName, color);
        seat.isBot = false;
        seat.isActive = true;
        seat.clientId = clientId;
        seat.connected = true;
        seat.avatar =
            avatar ?? PlayerAvatar.defaultForColor(color, isBot: false);
        if (archetype != null) {
          seat.archetype = archetype;
        }
      } else {
        seat.name = _defaultColorName(seat.color);
        seat.isBot = true;
        seat.isActive = true;
        seat.clientId = null;
        seat.connected = false;
        seat.avatar = PlayerAvatar.defaultForColor(seat.color, isBot: true);
      }
    }
    if (diceStyle != null) {
      settings.diceStyle = diceStyle;
    }
    touch();
  }

  /// Attempts to assign or reconnect a player into the room.
  /// Returns `(seat, notice)` where `notice` explains if a requested seat was already taken.
  (PlayerSeat?, String?) joinOrReconnect({
    required String clientId,
    required String playerName,
    LudoColor? preferredColor,
    TokenArchetype? archetype,
    PlayerAvatar? avatar,
    DiceStyle? diceStyle,
  }) {
    touch();

    // 1. Reconnect to existing seat if clientId already belongs to one.
    final PlayerSeat? existingSeat = seatForClient(clientId);
    if (existingSeat != null) {
      PlayerSeat existing = existingSeat;
      existing.connected = true;
      // A reconnecting client occupies its seat as a human, even if the seat
      // was flagged as a bot while the socket was away.
      existing.isBot = false;
      existing.isActive = true;
      if (playerName.trim().isNotEmpty) {
        existing.name = _sanitizeName(playerName, existing.color);
      }
      String? reconnectNotice;
      if (phase == RoomPhase.lobby &&
          preferredColor != null &&
          preferredColor != existing.color) {
        final String? claimError = claimSeat(
          clientId,
          preferredColor,
          playerName,
        );
        if (claimError == null) {
          existing = seatForClient(clientId) ?? existing;
        } else {
          reconnectNotice = claimError;
        }
      }
      if (archetype != null && phase == RoomPhase.lobby) {
        existing.archetype = archetype;
      }
      if (avatar != null && phase == RoomPhase.lobby) {
        existing.avatar = avatar;
      }
      if (diceStyle != null && phase == RoomPhase.lobby) {
        existing.diceStyle = diceStyle;
      }
      onStateChanged(this);
      return (existing, reconnectNotice);
    }

    String? notice;
    // 2. If in lobby, claim preferred seat if unoccupied, otherwise first bot/inactive seat.
    if (phase == RoomPhase.lobby) {
      PlayerSeat? target;
      if (preferredColor != null) {
        final candidate = seatForColor(preferredColor);
        if (candidate.clientId == null) {
          target = candidate;
        } else {
          notice =
              '${_defaultColorName(preferredColor)} is already taken by ${candidate.name}.';
        }
      }
      target ??= _firstAvailableSeat();
      if (target != null) {
        target.clientId = clientId;
        target.isBot = false;
        target.isActive = true;
        target.connected = true;
        target.name = _sanitizeName(playerName, target.color);
        target.avatar =
            avatar ?? PlayerAvatar.defaultForColor(target.color, isBot: false);
        target.diceStyle = diceStyle ?? DiceStyle.classic;
        if (archetype != null) {
          target.archetype = archetype;
        }
        if (notice != null) {
          notice =
              '$notice Assigned you to ${_defaultColorName(target.color)}.';
        }
        onStateChanged(this);
        return (target, notice);
      }
    }

    // 3. Match already started: immediately take over the preferred bot seat
    // (or the first available bot seat) so the setup color/style choice is
    // honored on join instead of spectating until a manual lobby takeover.
    if (phase == RoomPhase.playing) {
      PlayerSeat? target;
      String? takeoverNotice;
      if (preferredColor != null) {
        final PlayerSeat candidate = seatForColor(preferredColor);
        if (candidate.clientId == null &&
            candidate.isActive &&
            candidate.isBot) {
          target = candidate;
        } else {
          takeoverNotice =
              '${_defaultColorName(preferredColor)} is not available to take over.';
        }
      }
      target ??= _firstAvailableBotSeat();
      if (target != null) {
        target.clientId = clientId;
        target.isBot = false;
        target.isActive = true;
        target.connected = true;
        target.name = _sanitizeName(playerName, target.color);
        target.avatar =
            avatar ?? PlayerAvatar.defaultForColor(target.color, isBot: false);
        target.diceStyle = diceStyle ?? target.diceStyle;
        if (archetype != null) {
          target.archetype = archetype;
        }
        if (takeoverNotice != null) {
          takeoverNotice =
              '$takeoverNotice Assigned you to ${_defaultColorName(target.color)}.';
        }
        onStateChanged(this);
        return (target, takeoverNotice);
      }
    }

    // Spectating (all 4 human seats taken or game already started).
    onStateChanged(this);
    return (
      null,
      phase == RoomPhase.lobby
          ? 'All 4 seats are already taken — joined as spectator.'
          : 'Match already started — joined as spectator.',
    );
  }

  PlayerSeat? _firstAvailableBotSeat() {
    for (final seat in seats) {
      if (seat.clientId == null && seat.isActive && seat.isBot) return seat;
    }
    return null;
  }

  PlayerSeat? _firstAvailableSeat() {
    for (final seat in seats) {
      if (seat.clientId == null && seat.isActive) return seat;
    }
    for (final seat in seats) {
      if (seat.clientId == null) return seat;
    }
    return null;
  }

  String? claimSeat(String clientId, LudoColor targetColor, String playerName) {
    touch();
    if (phase != RoomPhase.lobby) {
      return 'Seats can only be switched before the match starts.';
    }
    final PlayerSeat target = seatForColor(targetColor);
    if (target.clientId != null && target.clientId != clientId) {
      return '${_defaultColorName(targetColor)} is already taken by ${target.name}.';
    }

    final PlayerSeat? current = seatForClient(clientId);
    final TokenArchetype preservedArchetype =
        current?.archetype ?? TokenArchetype.classic;
    final PlayerAvatar preservedAvatar =
        current?.avatar ??
        PlayerAvatar.defaultForColor(targetColor, isBot: false);
    final DiceStyle preservedDice = current?.diceStyle ?? DiceStyle.classic;

    if (current != null && current.color != targetColor) {
      current.clientId = null;
      current.isBot = true;
      current.isActive = true;
      current.connected = false;
      current.name = _defaultColorName(current.color);
      current.avatar = PlayerAvatar.defaultForColor(current.color, isBot: true);
    }

    target.clientId = clientId;
    target.isBot = false;
    target.isActive = true;
    target.connected = true;
    target.name = _sanitizeName(current?.name ?? playerName, target.color);
    target.archetype = preservedArchetype;
    target.avatar = preservedAvatar;
    target.diceStyle = preservedDice;

    onStateChanged(this);
    return null;
  }

  String? takeOverBot(
    String clientId,
    LudoColor targetColor,
    String playerName,
  ) {
    touch();
    if (seatForClient(clientId) != null) {
      return 'You already occupy a seat in this room.';
    }
    final PlayerSeat target = seatForColor(targetColor);
    if (target.clientId != null || !target.isActive || !target.isBot) {
      return 'That seat is not available to take over.';
    }
    target.clientId = clientId;
    target.isBot = false;
    target.connected = true;
    target.name = _sanitizeName(playerName, target.color);
    target.avatar = PlayerAvatar.defaultForColor(target.color, isBot: false);
    onStateChanged(this);
    return null;
  }

  void handleDisconnect(String clientId) {
    final PlayerSeat? seat = seatForClient(clientId);
    if (seat != null) {
      seat.connected = false;
      onStateChanged(this);
    }
  }

  /// Removes a player cleanly when they explicitly leave the room.
  void removeClient(String clientId) {
    touch();
    final PlayerSeat? seat = seatForClient(clientId);
    if (seat != null) {
      seat.clientId = null;
      seat.connected = false;
      seat.isBot = true;
      seat.name = _defaultColorName(seat.color);
      seat.avatar = PlayerAvatar.defaultForColor(seat.color, isBot: true);
      if (phase == RoomPhase.playing &&
          currentPlayer.color == seat.color &&
          !_hasRolledThisTurn &&
          !_isAnimatingMove) {
        _scheduleBotRoll(delayMs: botDelayMs);
      }
    }

    if (hostClientId == clientId) {
      final remainingHumans = seats.where((s) => s.isHuman).toList();
      if (remainingHumans.isNotEmpty) {
        remainingHumans.sort((a, b) {
          if (a.connected == b.connected) return 0;
          return a.connected ? -1 : 1;
        });
        hostClientId = remainingHumans.first.clientId!;
      }
    }
    onStateChanged(this);
  }

  String? setArchetype(
    String clientId,
    LudoColor color,
    TokenArchetype archetype,
  ) {
    touch();
    final PlayerSeat seat = seatForColor(color);
    final bool isHost = clientId == hostClientId;
    if (seat.clientId != clientId && !(isHost && seat.isBot)) {
      return 'You can only change your own token style.';
    }
    seat.archetype = archetype;
    onStateChanged(this);
    return null;
  }

  String? setAvatar(String clientId, LudoColor color, PlayerAvatar avatar) {
    touch();
    final PlayerSeat seat = seatForColor(color);
    final bool isHost = clientId == hostClientId;
    if (seat.clientId != clientId && !(isHost && seat.isBot)) {
      return 'You can only change your own avatar.';
    }
    seat.avatar = avatar;
    onStateChanged(this);
    return null;
  }

  String? setDiceStyle(String clientId, DiceStyle diceStyle) {
    touch();
    if (clientId != hostClientId) {
      return 'Only the host can change the match dice theme.';
    }
    settings.diceStyle = diceStyle;
    onStateChanged(this);
    return null;
  }

  String? updateSettings(
    String clientId, {
    bool? useDoubleDice,
    bool? requireCaptureBeforeHome,
    bool? bonusRollOnHomeEntry,
    BotDifficulty? botDifficulty,
    GameSpeed? gameSpeed,
    DiceStyle? diceStyle,
    Map<String, dynamic>? seatModes,
  }) {
    touch();
    if (clientId != hostClientId) {
      return 'Only the host can change match settings.';
    }

    if (useDoubleDice != null && settings.useDoubleDice != useDoubleDice) {
      settings.useDoubleDice = useDoubleDice;
      if (phase == RoomPhase.lobby) {
        _dieOne = null;
        _dieTwo = null;
        _diceValue = null;
        _remainingDice = [];
        _selectedDieIndex = null;
        _turnEarnedBonus = false;
        _consecutiveDoubles = 0;
        _hasRolledThisTurn = false;
      }
    }
    if (requireCaptureBeforeHome != null) {
      settings.requireCaptureBeforeHome = requireCaptureBeforeHome;
    }
    if (bonusRollOnHomeEntry != null) {
      settings.bonusRollOnHomeEntry = bonusRollOnHomeEntry;
    }
    if (botDifficulty != null) {
      settings.botDifficulty = botDifficulty;
    }
    if (gameSpeed != null) {
      settings.gameSpeed = gameSpeed;
    }
    if (diceStyle != null) {
      settings.diceStyle = diceStyle;
    }

    if (seatModes != null && phase == RoomPhase.lobby) {
      for (final entry in seatModes.entries) {
        final LudoColor? color = LudoColor.tryParse(entry.key);
        if (color == null) continue;
        final PlayerSeat seat = seatForColor(color);
        if (seat.clientId != null) continue; // Cannot overwrite human seat.
        final String mode = entry.value.toString();
        if (mode == 'bot') {
          seat.isActive = true;
          seat.isBot = true;
        } else if (mode == 'off') {
          final int activeOthers = seats
              .where((s) => s.color != color && s.isActive)
              .length;
          if (activeOthers >= 2) {
            seat.isActive = false;
            seat.isBot = false;
          }
        }
      }
    }

    onStateChanged(this);
    return null;
  }

  String? startGame(String clientId) {
    touch();
    if (clientId != hostClientId) {
      return 'Only the host can start the match.';
    }
    if (phase != RoomPhase.lobby) {
      return 'The match has already started.';
    }

    final int activeCount = seats.where((s) => s.isActive).length;
    if (activeCount < 2) {
      return 'At least 2 active players or bots are needed to start.';
    }

    _resetBoardState(nextPhase: RoomPhase.playing);
    return null;
  }

  String? resetGame(String clientId) {
    touch();
    if (clientId != hostClientId) {
      return 'Only the host can restart the match.';
    }
    _resetBoardState(nextPhase: RoomPhase.playing);
    return null;
  }

  String? toggleRematchReady(String clientId) {
    touch();
    if (phase != RoomPhase.finished) {
      return 'Rematch voting is only available after the match ends.';
    }
    final PlayerSeat? seat = seatForClient(clientId);
    if (seat == null) {
      return 'Only seated players can mark ready for a rematch.';
    }
    if (_rematchReadyColors.contains(seat.color)) {
      _rematchReadyColors.remove(seat.color);
    } else {
      _rematchReadyColors.add(seat.color);
    }
    onStateChanged(this);
    return null;
  }

  void _resetBoardState({required RoomPhase nextPhase}) {
    _botTimer?.cancel();
    _stepTimer?.cancel();
    _burstTimer?.cancel();
    _activeCaptureBurst = null;
    _isAnimatingMove = false;
    _winnerColor = null;
    _rematchReadyColors.clear();
    _diceValue = null;
    _dieOne = null;
    _dieTwo = null;
    _remainingDice = [];
    _selectedDieIndex = null;
    _turnEarnedBonus = false;
    _consecutiveDoubles = 0;
    _hasRolledThisTurn = false;

    for (final seat in seats) {
      for (final token in seat.tokens) {
        token.stepIndex = -1;
      }
    }
    for (final color in LudoColor.values) {
      _hasCapturedOpponent[color] = false;
    }

    phase = nextPhase;
    _currentPlayerIndex = _findInitialTurnIndex();
    onStateChanged(this);

    if (phase == RoomPhase.playing && currentPlayer.isBot) {
      _scheduleBotRoll(delayMs: botDelayMs);
    }
  }

  int _findInitialTurnIndex() {
    final int humanIdx = seats.indexWhere((s) => s.isActive && !s.isBot);
    if (humanIdx >= 0) return humanIdx;
    final int activeIdx = seats.indexWhere((s) => s.isActive);
    return activeIdx >= 0 ? activeIdx : 0;
  }

  String? selectDie(String clientId, int index) {
    touch();
    if (phase != RoomPhase.playing || isGameOver) return null;
    if (currentPlayer.clientId != clientId) {
      return 'It is ${currentPlayer.name}\'s turn.';
    }
    if (!settings.useDoubleDice || !_hasRolledThisTurn || _isAnimatingMove) {
      return null;
    }
    if (index != 0 && index != 1) return null;

    final int? chosenFace = index == 0 ? _dieOne : _dieTwo;
    if (chosenFace == null || !_remainingDice.contains(chosenFace)) return null;

    _selectedDieIndex = _selectedDieIndex == index ? null : index;
    onStateChanged(this);
    return null;
  }

  String? rollDice({String? clientId, bool fromBot = false}) {
    touch();
    if (phase != RoomPhase.playing || isGameOver) return null;
    if (_hasRolledThisTurn || _isAnimatingMove) return null;

    if (!fromBot) {
      if (currentPlayer.isBot || currentPlayer.clientId != clientId) {
        return 'Wait for ${currentPlayer.name}\'s turn.';
      }
    } else if (!currentPlayer.isBot) {
      return null;
    }

    _botTimer?.cancel();
    _selectedDieIndex = null;

    if (settings.useDoubleDice) {
      final int first = _rng.nextInt(6) + 1;
      final int second = _rng.nextInt(6) + 1;
      _dieOne = first;
      _dieTwo = second;
      _diceValue = first + second;

      if (first == second) {
        _consecutiveDoubles += 1;
        if (_consecutiveDoubles >= 3) {
          _consecutiveDoubles = 0;
          _turnEarnedBonus = false;
          _remainingDice = [];
          _hasRolledThisTurn = false;
          _currentPlayerIndex = _nextActivePlayerIndex();
          onStateChanged(this);
          if (!isGameOver && currentPlayer.isBot) {
            _scheduleBotRoll(delayMs: botDelayMs);
          }
          return null;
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
      _consecutiveDoubles = 0;
      _remainingDice = [rolled];
    }

    _hasRolledThisTurn = true;
    onStateChanged(this);

    final List<TokenState> movable = validTokensForCurrentTurn;
    _handlePostRoll(movable, isBot: currentPlayer.isBot);
    return null;
  }

  String? moveToken({
    required int tokenId,
    String? clientId,
    bool fromBot = false,
  }) {
    touch();
    if (phase != RoomPhase.playing || isGameOver || _isAnimatingMove) {
      return null;
    }
    if (!fromBot) {
      if (currentPlayer.isBot || currentPlayer.clientId != clientId) {
        return 'It is ${currentPlayer.name}\'s turn.';
      }
    } else if (!currentPlayer.isBot) {
      return null;
    }

    TokenState? token;
    for (final candidate in currentPlayer.tokens) {
      if (candidate.id == tokenId) {
        token = candidate;
        break;
      }
    }
    if (token == null) return 'Invalid token.';

    final int? rolled = bestStepsForToken(token);
    if (rolled == null) return 'That token cannot move right now.';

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
    if (pathSteps.isEmpty) return null;

    _consumeStepsFromPool(rolled);
    _isAnimatingMove = true;
    onStateChanged(this);

    final TokenState movingToken = token;
    int index = 0;
    void tickStep() {
      movingToken.stepIndex = pathSteps[index];
      onStateChanged(this);
      index++;

      if (index < pathSteps.length) {
        _stepTimer = Timer(Duration(milliseconds: stepDurationMs), tickStep);
      } else {
        _isAnimatingMove = false;
        _finishTokenMove(movingToken);
      }
    }

    tickStep();
    return null;
  }

  bool _canTokenMoveSteps(TokenState token, int steps) {
    if (steps <= 0) return false;
    if (token.color != currentPlayer.color) return false;
    if (token.isFinished) return false;

    if (token.isInYard) {
      return steps == 6;
    }

    final int targetStep = token.stepIndex + steps;
    if (targetStep > 56) return false;

    if (targetStep > 50 &&
        settings.requireCaptureBeforeHome &&
        !(_hasCapturedOpponent[token.color] ?? false)) {
      return false;
    }

    return true;
  }

  int? bestStepsForToken(TokenState token) {
    if (isGameOver || _isAnimatingMove || !_hasRolledThisTurn) return null;
    if (_remainingDice.isEmpty) return null;

    if (!settings.useDoubleDice) {
      final int steps = _remainingDice.first;
      return _canTokenMoveSteps(token, steps) ? steps : null;
    }

    final int? explicitFace = _selectedDieIndex == 0
        ? _dieOne
        : (_selectedDieIndex == 1 ? _dieTwo : null);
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

  List<TokenState> get validTokensForCurrentTurn =>
      currentPlayer.tokens.where((t) => bestStepsForToken(t) != null).toList();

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

  void _handlePostRoll(List<TokenState> movable, {required bool isBot}) {
    if (movable.isEmpty) {
      _botTimer = Timer(Duration(milliseconds: botDelayMs), () {
        if (phase != RoomPhase.playing) return;
        _finishTurnAfterDiceExhausted();
      });
      return;
    }

    if (isBot) {
      _botTimer = Timer(Duration(milliseconds: botDelayMs), () {
        if (phase != RoomPhase.playing) return;
        final TokenState chosen = _pickBotToken(movable);
        moveToken(tokenId: chosen.id, fromBot: true);
      });
      return;
    }

    if (movable.length == 1) {
      _botTimer = Timer(Duration(milliseconds: (botDelayMs * 0.6).round()), () {
        if (phase != RoomPhase.playing || isGameOver || _isAnimatingMove) {
          return;
        }
        moveToken(
          tokenId: movable.first.id,
          clientId: currentPlayer.clientId,
          fromBot: false,
        );
      });
    }
  }

  void _finishTokenMove(TokenState token) {
    final bool capturedOpponent = _captureOpponentsIfApplicable(token);
    if (capturedOpponent) {
      _hasCapturedOpponent[token.color] = true;
      _triggerCaptureBurst(token);
    }

    final bool enteredHomeTriangle =
        settings.bonusRollOnHomeEntry && token.isFinished;
    if (capturedOpponent || enteredHomeTriangle) {
      _turnEarnedBonus = true;
    }

    if (currentPlayer.hasWon) {
      _winnerColor = currentPlayer.color;
      phase = RoomPhase.finished;
      _remainingDice = [];
      _selectedDieIndex = null;
      _hasRolledThisTurn = true;
      onStateChanged(this);
      return;
    }

    if (_remainingDice.isNotEmpty && validTokensForCurrentTurn.isNotEmpty) {
      onStateChanged(this);
      final List<TokenState> movable = validTokensForCurrentTurn;
      _handlePostRoll(movable, isBot: currentPlayer.isBot);
      return;
    }

    _finishTurnAfterDiceExhausted();
  }

  void _finishTurnAfterDiceExhausted() {
    final bool rolledBonusSix = !settings.useDoubleDice && _dieOne == 6;
    final bool grantBonus =
        _turnEarnedBonus ||
        rolledBonusSix ||
        (_isDoublesRoll() && _consecutiveDoubles < 3);

    _remainingDice = [];
    _selectedDieIndex = null;
    _turnEarnedBonus = false;
    _advanceTurn(grantBonusRoll: grantBonus);
  }

  bool _isDoublesRoll() {
    return settings.useDoubleDice &&
        _dieOne != null &&
        _dieTwo != null &&
        _dieOne == _dieTwo;
  }

  void _advanceTurn({required bool grantBonusRoll}) {
    _hasRolledThisTurn = false;
    _remainingDice = [];
    _selectedDieIndex = null;
    _turnEarnedBonus = false;
    if (!grantBonusRoll) {
      _consecutiveDoubles = 0;
      _currentPlayerIndex = _nextActivePlayerIndex();
    }
    onStateChanged(this);

    if (phase == RoomPhase.playing &&
        !isGameOver &&
        currentPlayer.isBot &&
        !_hasRolledThisTurn) {
      _scheduleBotRoll(delayMs: botDelayMs);
    }
  }

  int _nextActivePlayerIndex() {
    for (int offset = 1; offset <= seats.length; offset++) {
      final int idx = (_currentPlayerIndex + offset) % seats.length;
      if (seats[idx].isActive) return idx;
    }
    return (_currentPlayerIndex + 1) % seats.length;
  }

  void _scheduleBotRoll({int? delayMs}) {
    _botTimer?.cancel();
    _botTimer = Timer(Duration(milliseconds: delayMs ?? botDelayMs), () {
      if (phase == RoomPhase.playing && !isGameOver && currentPlayer.isBot) {
        rollDice(fromBot: true);
      }
    });
  }

  void _triggerCaptureBurst(TokenState attacker) {
    final (row, col) = BoardMath.gridPositionForToken(attacker);
    _burstTimer?.cancel();
    _activeCaptureBurst = CaptureBurst(
      id: _nextBurstId++,
      attackerColor: attacker.color,
      archetype: attacker.archetype,
      row: row,
      col: col,
    );
    onStateChanged(this);

    _burstTimer = Timer(const Duration(milliseconds: 850), () {
      _activeCaptureBurst = null;
      onStateChanged(this);
    });
  }

  bool _captureOpponentsIfApplicable(TokenState movedToken) {
    if (movedToken.isInYard ||
        movedToken.isFinished ||
        movedToken.stepIndex > 50) {
      return false;
    }

    final int? targetTrackIndex = BoardMath.outerTrackIndexForToken(movedToken);
    if (targetTrackIndex == null) return false;
    if (BoardMath.isSafeOuterTrackIndex(targetTrackIndex)) {
      return false;
    }

    bool capturedAny = false;
    for (final seat in seats) {
      if (!seat.isActive || seat.color == movedToken.color) continue;
      for (final enemyToken in seat.tokens) {
        if (!BoardMath.canTokenBeCaptured(enemyToken)) continue;
        final int? enemyTrackIndex = BoardMath.outerTrackIndexForToken(
          enemyToken,
        );
        if (enemyTrackIndex == targetTrackIndex) {
          enemyToken.stepIndex = -1;
          capturedAny = true;
        }
      }
    }
    return capturedAny;
  }

  bool _wouldCaptureEnemyWithSteps(TokenState token, int steps) {
    if (token.isInYard) return false;
    final int nextStep = token.stepIndex + steps;
    if (nextStep > 50) return false;

    final int targetTrackIndex =
        (BoardMath.startOffsetFor(token.color) + nextStep) %
        BoardMath.outerTrack.length;
    if (BoardMath.isSafeOuterTrackIndex(targetTrackIndex)) return false;

    for (final seat in seats) {
      if (!seat.isActive || seat.color == token.color) continue;
      for (final enemy in seat.tokens) {
        if (!BoardMath.canTokenBeCaptured(enemy)) continue;
        final int? enemyTrack = BoardMath.outerTrackIndexForToken(enemy);
        if (enemyTrack == targetTrackIndex) return true;
      }
    }
    return false;
  }

  TokenState _pickBotToken(List<TokenState> movable) {
    return _pickScoredToken(movable, difficulty: settings.botDifficulty);
  }

  TokenState _pickScoredToken(
    List<TokenState> movable, {
    required BotDifficulty difficulty,
  }) {
    final bool isExpert = difficulty == BotDifficulty.expert;
    final bool isHardOrExpert = difficulty != BotDifficulty.medium;
    final int activeTokens = currentPlayer.tokens
        .where((t) => !t.isInYard && !t.isFinished)
        .length;

    TokenState bestToken = movable.first;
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
        if (!(_hasCapturedOpponent[token.color] ?? false) &&
            settings.requireCaptureBeforeHome) {
          score += isExpert ? 70 : 45;
        }
      }

      if (nextStep == 56) {
        score += switch (difficulty) {
          BotDifficulty.medium => 95,
          BotDifficulty.hard => 120,
          BotDifficulty.expert => 145,
        };
        if (settings.bonusRollOnHomeEntry) {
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
            (BoardMath.startOffsetFor(token.color) + nextStep) %
            BoardMath.outerTrack.length;
        if (BoardMath.isSafeOuterTrackIndex(targetTrackIndex)) {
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
            final int? currentTrack = BoardMath.outerTrackIndexForToken(token);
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
        final int? currentTrack = BoardMath.outerTrackIndexForToken(token);
        if (currentTrack != null &&
            !BoardMath.isSafeOuterTrackIndex(currentTrack)) {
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
    TokenState? excluding,
  }) {
    int ownTokens = 0;
    for (final seat in seats) {
      if (!seat.isActive || seat.color != movingColor) continue;
      for (final own in seat.tokens) {
        if (identical(own, excluding) ||
            own.isInYard ||
            own.isFinished ||
            own.stepIndex > 50) {
          continue;
        }
        if (BoardMath.outerTrackIndexForToken(own) == targetTrackIndex) {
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
    final int trackLen = BoardMath.outerTrack.length;

    for (final seat in seats) {
      if (!seat.isActive || seat.color == movingColor) continue;
      for (final enemy in seat.tokens) {
        if (enemy.isInYard || enemy.isFinished || enemy.stepIndex > 50) {
          continue;
        }
        final int? enemyTrack = BoardMath.outerTrackIndexForToken(enemy);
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

  Map<String, dynamic> toPreviewJson() {
    return {
      'type': 'room_preview',
      'roomCode': roomCode,
      'found': true,
      'phase': phase.name,
      'seats': seats
          .map(
            (s) => {
              'color': s.color.name,
              'taken': s.clientId != null,
              'occupantName': s.name,
              'isBot': s.isBot,
              'isActive': s.isActive,
              'avatar': s.avatar.name,
            },
          )
          .toList(),
    };
  }

  Map<String, dynamic> toSnapshotFor(String clientId) {
    final PlayerSeat? viewerSeat = seatForClient(clientId);
    return {
      'type': 'room_state',
      'roomCode': roomCode,
      'phase': phase.name,
      'hostClientId': hostClientId,
      'yourClientId': clientId,
      'yourColor': viewerSeat?.color.name,
      'players': seats.map((s) => s.toJson()).toList(),
      'currentPlayerColor': currentPlayer.color.name,
      'diceValue': _diceValue,
      'dieOne': _dieOne,
      'dieTwo': _dieTwo,
      'remainingDice': List<int>.from(_remainingDice),
      'selectedDieIndex': _selectedDieIndex,
      'hasRolledThisTurn': _hasRolledThisTurn,
      'isAnimatingMove': _isAnimatingMove,
      'consecutiveDoubles': _consecutiveDoubles,
      'hasCapturedOpponent': {
        for (final entry in _hasCapturedOpponent.entries)
          entry.key.name: entry.value,
      },
      'settings': settings.toJson(),
      'winnerColor': _winnerColor?.name,
      'rematchReadyColors': _rematchReadyColors.map((c) => c.name).toList(),
      'captureBurst': _activeCaptureBurst?.toJson(),
    };
  }

  static String _defaultColorName(LudoColor color) {
    switch (color) {
      case LudoColor.red:
        return 'Red';
      case LudoColor.green:
        return 'Green';
      case LudoColor.yellow:
        return 'Yellow';
      case LudoColor.blue:
        return 'Blue';
    }
  }

  static String _sanitizeName(String raw, LudoColor fallbackColor) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return _defaultColorName(fallbackColor);
    return trimmed.length > 18 ? trimmed.substring(0, 18) : trimmed;
  }

  void dispose() {
    _botTimer?.cancel();
    _stepTimer?.cancel();
    _burstTimer?.cancel();
  }
}
