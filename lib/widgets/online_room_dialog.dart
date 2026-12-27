import 'dart:async';

import 'package:flutter/services.dart';
import 'package:ludo_game/logic/board_coordinates.dart';
import 'package:ludo_game/logic/game_controller.dart';
import 'package:ludo_game/models/cosmetics.dart';
import 'package:ludo_game/models/online_models.dart';
import 'package:ludo_game/models/player.dart';
import 'package:ludo_game/models/token.dart';
import 'package:ludo_game/services/client_identity.dart';
import 'package:ludo_game/widgets/dice_style_picker.dart';
import 'package:ludo_game/widgets/player_avatar_widget.dart';
import 'package:ludo_game/widgets/token_style_picker.dart';
import 'package:material_ui/material_ui.dart';

class OnlineRoomDialog extends StatefulWidget {
  final GameController controller;
  final String? initialRoomCode;

  const OnlineRoomDialog({
    super.key,
    required this.controller,
    this.initialRoomCode,
  });

  @override
  State<OnlineRoomDialog> createState() => _OnlineRoomDialogState();
}

class _OnlineRoomDialogState extends State<OnlineRoomDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _codeController;
  late final TextEditingController _serverUrlController;

  late bool _isJoinMode;
  LudoColor _preferredColor = LudoColor.red;
  TokenArchetype _preferredArchetype = TokenArchetype.classic;
  PlayerAvatar _preferredAvatar = PlayerAvatar.knight;
  DiceStyle _preferredDiceStyle = DiceStyle.classic;
  bool _showServerConfig = false;
  bool _isSubmitting = false;
  bool _joinSubmitted = false;
  String? _localValidationError;
  Timer? _peekDebounce;

  @override
  void initState() {
    super.initState();
    final String savedName = ClientIdentityStore.getPlayerName();
    final String defaultUrl =
        ClientIdentityStore.getSavedServerUrl() ??
        MultiplayerServerConfig.defaultWsUrl();

    _nameController = TextEditingController(text: savedName);
    _codeController = TextEditingController(
      text: widget.initialRoomCode?.toUpperCase() ?? '',
    );
    _serverUrlController = TextEditingController(text: defaultUrl);
    _isJoinMode =
        widget.initialRoomCode != null && widget.initialRoomCode!.isNotEmpty;

    widget.controller.addListener(_onControllerUpdate);

    if (_isJoinMode && _codeController.text.trim().length >= 4) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !widget.controller.isOnline) {
          _triggerPeek();
        }
      });
    }
  }

  void _triggerPeek() {
    final String code = _codeController.text.trim().toUpperCase();
    final String wsUrl = _serverUrlController.text.trim();
    if (code.length >= 6 && wsUrl.isNotEmpty && !widget.controller.isOnline) {
      widget.controller.peekOnlineRoom(wsUrl: wsUrl, roomCode: code);
    } else if (code.length < 6) {
      widget.controller.clearRoomPreview();
    }
  }

  void _onControllerUpdate() {
    if (!mounted) return;
    // A joiner only needs to choose a seat/style/avatar once in setup. As
    // soon as the server confirms the room snapshot, return to the board;
    // seat/style/avatar changes remain available later from Lobby.
    if (_joinSubmitted &&
        widget.controller.isOnline &&
        widget.controller.roomCode != null) {
      _joinSubmitted = false;
      final String roomCode = widget.controller.roomCode!;
      final LudoColor? joinedColor = widget.controller.localPlayerColor;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              joinedColor == null
                  ? 'Joined room $roomCode as a spectator. Tap Lobby anytime to change your seat or style.'
                  : 'Joined room $roomCode as ${joinedColor.name.toUpperCase()}. Tap Lobby anytime to change your seat, token style, or avatar.',
            ),
          ),
        );
        Navigator.of(context).pop();
      });
      return;
    }
    // If preview reports our selected color is already taken, auto-switch to first open color
    final preview = widget.controller.roomPreview;
    if (_isJoinMode && preview != null && preview['found'] == true) {
      final dynamic rawSeats = preview['seats'];
      if (rawSeats is List) {
        final Map<String, bool> takenByColor = {
          for (final s in rawSeats.whereType<Map>())
            if (s['color'] is String) s['color'] as String: s['taken'] == true,
        };
        if (takenByColor[_preferredColor.name] == true) {
          for (final c in LudoColor.values) {
            if (takenByColor[c.name] != true) {
              _preferredColor = c;
              break;
            }
          }
        }
      }
    }
    setState(() {});
  }

  @override
  void dispose() {
    _peekDebounce?.cancel();
    widget.controller.removeListener(_onControllerUpdate);
    _nameController.dispose();
    _codeController.dispose();
    _serverUrlController.dispose();
    super.dispose();
  }

  Future<void> _submitConnect() async {
    final String name = _nameController.text.trim();
    final String wsUrl = _serverUrlController.text.trim();
    final String code = _codeController.text.trim().toUpperCase();

    if (name.isEmpty) {
      setState(() => _localValidationError = 'Please enter your name.');
      return;
    }
    if (wsUrl.isEmpty) {
      setState(() => _localValidationError = 'Please enter a server URL.');
      return;
    }
    if (_isJoinMode && code.length < 4) {
      setState(() => _localValidationError = 'Enter the room code to join.');
      return;
    }

    setState(() {
      _localValidationError = null;
      _isSubmitting = true;
    });

    try {
      if (_isJoinMode) {
        _joinSubmitted = true;
        await widget.controller.joinOnlineRoom(
          wsUrl: wsUrl,
          roomCode: code,
          playerName: name,
          preferredColor: _preferredColor,
          archetype: _preferredArchetype,
          avatar: _preferredAvatar,
          diceStyle: _preferredDiceStyle,
        );
      } else {
        await widget.controller.createOnlineRoom(
          wsUrl: wsUrl,
          playerName: name,
          preferredColor: _preferredColor,
          archetype: _preferredArchetype,
          avatar: _preferredAvatar,
          diceStyle: _preferredDiceStyle,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _copyText(String text, String confirmation) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(confirmation),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Widget _sectionCard({required Widget child}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: child,
    );
  }

  Widget _sectionLabel(String text, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 15, color: const Color(0xFFFCD34D)),
          const SizedBox(width: 6),
          Text(
            text.toUpperCase(),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              color: Color(0xFFFCD34D),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(color: Colors.white70, fontSize: 12.5),
      hintStyle: const TextStyle(color: Colors.white38, fontSize: 12.5),
      filled: true,
      fillColor: const Color(0xFF1E3A8A).withValues(alpha: 0.65),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Colors.white24),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Colors.white24),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFFBBF24), width: 1.6),
      ),
    );
  }

  Widget _buildSetupBody() {
    final bool isConnecting = _isSubmitting;
    final String? errorText =
        _localValidationError ?? widget.controller.onlineError;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionCard(
          child: SegmentedButton<bool>(
            style: SegmentedButton.styleFrom(
              backgroundColor: const Color(0xFF1E3A8A),
              foregroundColor: Colors.white70,
              selectedBackgroundColor: const Color(0xFFFBBF24),
              selectedForegroundColor: const Color(0xFF0F172A),
            ),
            segments: const [
              ButtonSegment<bool>(
                value: false,
                icon: Icon(Icons.add_circle_outline, size: 16),
                label: Text('Create Room'),
              ),
              ButtonSegment<bool>(
                value: true,
                icon: Icon(Icons.login_rounded, size: 16),
                label: Text('Join Room'),
              ),
            ],
            selected: {_isJoinMode},
            onSelectionChanged: (selection) {
              setState(() {
                _isJoinMode = selection.first;
                _localValidationError = null;
              });
              if (_isJoinMode) {
                _triggerPeek();
              } else {
                widget.controller.clearRoomPreview();
              }
            },
          ),
        ),
        _sectionLabel('Player Setup', Icons.person_rounded),
        _sectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _nameController,
                maxLength: 18,
                style: const TextStyle(color: Colors.white, fontSize: 13.5),
                decoration: _inputDecoration(
                  'Your Name',
                  hint: 'e.g. Kim',
                ).copyWith(counterText: ''),
              ),
              if (_isJoinMode) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _codeController,
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 8,
                  onChanged: (_) {
                    _peekDebounce?.cancel();
                    _peekDebounce = Timer(
                      const Duration(milliseconds: 320),
                      _triggerPeek,
                    );
                  },
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2.0,
                  ),
                  decoration: _inputDecoration(
                    'Room Code',
                    hint: 'e.g. K7M9P2',
                  ).copyWith(counterText: ''),
                ),
              ],
              const SizedBox(height: 10),
              Builder(
                builder: (context) {
                  final preview = _isJoinMode
                      ? widget.controller.roomPreview
                      : null;
                  final bool hasPreview =
                      preview != null &&
                      preview['found'] == true &&
                      preview['roomCode'] ==
                          _codeController.text.trim().toUpperCase();
                  final Map<String, Map<String, dynamic>> previewSeats = {};
                  if (hasPreview && preview['seats'] is List) {
                    for (final s
                        in (preview['seats'] as List).whereType<Map>()) {
                      final key = s['color'] as String?;
                      if (key != null) {
                        previewSeats[key] = Map<String, dynamic>.from(s);
                      }
                    }
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Preferred Color',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Colors.white70,
                            ),
                          ),
                          const Spacer(),
                          if (_isJoinMode && hasPreview)
                            const Text(
                              'Live seat status',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF4ADE80),
                              ),
                            )
                          else if (_isJoinMode &&
                              preview != null &&
                              preview['found'] == false &&
                              _codeController.text.trim().length >= 6)
                            const Text(
                              'Room not found',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFFCA5A5),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: LudoColor.values.map((color) {
                          final seatInfo = previewSeats[color.name];
                          final bool isTaken =
                              seatInfo != null && seatInfo['taken'] == true;
                          final String? occupantName =
                              seatInfo?['occupantName'] as String?;
                          final bool selected =
                              !isTaken && _preferredColor == color;
                          final Color c = BoardCoordinates.primaryColor(color);

                          return ChoiceChip(
                            label: Text(
                              isTaken
                                  ? '${color.name.toUpperCase()} · ${occupantName ?? "TAKEN"}'
                                  : color.name.toUpperCase(),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: isTaken
                                    ? Colors.white38
                                    : (selected
                                          ? const Color(0xFF0F172A)
                                          : Colors.white),
                              ),
                            ),
                            avatar: isTaken
                                ? const Icon(
                                    Icons.lock_rounded,
                                    size: 13,
                                    color: Colors.white54,
                                  )
                                : CircleAvatar(backgroundColor: c, radius: 6),
                            selected: selected,
                            selectedColor: const Color(0xFFFBBF24),
                            disabledColor: const Color(
                              0xFF0F172A,
                            ).withValues(alpha: 0.6),
                            backgroundColor: const Color(0xFF1E3A8A),
                            side: BorderSide(
                              color: isTaken
                                  ? Colors.white12
                                  : (selected
                                        ? const Color(0xFFFBBF24)
                                        : Colors.white24),
                            ),
                            onSelected: isTaken
                                ? null
                                : (_) {
                                    setState(() {
                                      _preferredColor = color;
                                      _preferredAvatar =
                                          PlayerAvatar.defaultForColor(color);
                                    });
                                  },
                          );
                        }).toList(),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Token Style',
                    style: TextStyle(fontSize: 11.5, color: Colors.white70),
                  ),
                  TokenStyleButton(
                    color: _preferredColor,
                    selected: _preferredArchetype,
                    onSelected: (value) =>
                        setState(() => _preferredArchetype = value),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Avatar',
                    style: TextStyle(fontSize: 11.5, color: Colors.white70),
                  ),
                  AvatarStyleButton(
                    color: _preferredColor,
                    selected: _preferredAvatar,
                    onSelected: (value) =>
                        setState(() => _preferredAvatar = value),
                  ),
                ],
              ),
              if (!_isJoinMode) ...[
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Match Dice Theme',
                      style: TextStyle(fontSize: 11.5, color: Colors.white70),
                    ),
                    DiceStyleButton(
                      selected: _preferredDiceStyle,
                      onSelected: (value) =>
                          setState(() => _preferredDiceStyle = value),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        _sectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: () =>
                    setState(() => _showServerConfig = !_showServerConfig),
                child: Row(
                  children: [
                    const Icon(
                      Icons.dns_rounded,
                      size: 15,
                      color: Colors.white70,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Server Connection',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    Icon(
                      _showServerConfig
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      color: Colors.white70,
                    ),
                  ],
                ),
              ),
              if (_showServerConfig) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _serverUrlController,
                  style: const TextStyle(color: Colors.white, fontSize: 12.5),
                  decoration: _inputDecoration(
                    'WebSocket Server URL',
                    hint: 'wss://your-ludo-server.example/ws',
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'On the web, this auto-connects to your hosted server. '
                  'For mobile/local testing, enter your server ws:// or wss:// URL.',
                  style: TextStyle(fontSize: 10.5, color: Colors.white60),
                ),
              ],
            ],
          ),
        ),
        if (errorText != null)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF991B1B).withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFFCA5A5)),
            ),
            child: Text(
              errorText,
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFFBBF24),
            foregroundColor: const Color(0xFF0F172A),
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: isConnecting ? null : _submitConnect,
          icon: isConnecting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(_isJoinMode ? Icons.login_rounded : Icons.add_rounded),
          label: Text(
            isConnecting
                ? 'CONNECTING...'
                : (_isJoinMode ? 'JOIN ROOM' : 'CREATE & SHARE ROOM'),
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              letterSpacing: 0.7,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLobbyOrRoomBody() {
    final GameController ctrl = widget.controller;
    final String roomCode = ctrl.roomCode ?? '------';
    final String wsUrl =
        ctrl.onlineServerUrl ?? MultiplayerServerConfig.defaultWsUrl();
    final String inviteText = MultiplayerServerConfig.shareableInviteText(
      roomCode: roomCode,
      wsUrl: wsUrl,
    );
    final bool isLobby = ctrl.onlinePhase == OnlineRoomPhase.lobby;
    final bool isHost = ctrl.isOnlineHost;
    final String playerName = _nameController.text.trim().isNotEmpty
        ? _nameController.text.trim()
        : ClientIdentityStore.getPlayerName();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionCard(
          child: Column(
            children: [
              Row(
                children: [
                  const Text(
                    'ROOM CODE',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: Colors.white70,
                    ),
                  ),
                  const Spacer(),
                  _connectionBadge(ctrl.connectionStatus),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      roomCode,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 3.0,
                        color: Color(0xFFFCD34D),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copy Room Code',
                    icon: const Icon(Icons.copy_rounded, color: Colors.white),
                    onPressed: () =>
                        _copyText(roomCode, 'Room code $roomCode copied!'),
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFFBBF24),
                      foregroundColor: const Color(0xFF0F172A),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                    ),
                    onPressed: () => _copyText(
                      inviteText,
                      'Invite link/details copied! Share it with friends.',
                    ),
                    icon: const Icon(Icons.share_rounded, size: 16),
                    label: const Text(
                      'Invite',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (ctrl.onlineError != null)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF991B1B).withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              ctrl.onlineError!,
              style: const TextStyle(color: Colors.white, fontSize: 11.5),
            ),
          ),
        _sectionLabel('Seats & Players', Icons.groups_rounded),
        ...ctrl.players.map(
          (seat) => _buildSeatCard(
            seat: seat,
            isLobby: isLobby,
            isHost: isHost,
            playerName: playerName,
          ),
        ),
        if (isHost) ...[
          _sectionLabel('Match Rules (Host)', Icons.rule_rounded),
          _sectionCard(
            child: Column(
              children: [
                Material(
                  color: Colors.transparent,
                  child: SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: const Color(0xFFFBBF24),
                    title: const Text(
                      'Double Dice',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    value: ctrl.useDoubleDice,
                    onChanged: ctrl.setUseDoubleDice,
                  ),
                ),
                const Divider(height: 8, color: Colors.white12),
                Material(
                  color: Colors.transparent,
                  child: SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: const Color(0xFFFBBF24),
                    title: const Text(
                      'Must capture before home',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    value: ctrl.requireCaptureBeforeHome,
                    onChanged: ctrl.setRequireCaptureBeforeHome,
                  ),
                ),
                const Divider(height: 8, color: Colors.white12),
                Material(
                  color: Colors.transparent,
                  child: SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: const Color(0xFFFBBF24),
                    title: const Text(
                      'Bonus roll on home entry',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    value: ctrl.bonusRollOnHomeEntry,
                    onChanged: ctrl.setBonusRollOnHomeEntry,
                  ),
                ),
                const SizedBox(height: 10),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Bot Difficulty',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                SegmentedButton<BotDifficulty>(
                  style: SegmentedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E3A8A),
                    foregroundColor: Colors.white70,
                    selectedBackgroundColor: const Color(0xFFFBBF24),
                    selectedForegroundColor: const Color(0xFF0F172A),
                  ),
                  segments: const [
                    ButtonSegment(
                      value: BotDifficulty.medium,
                      label: Text('Medium'),
                    ),
                    ButtonSegment(
                      value: BotDifficulty.hard,
                      label: Text('Hard'),
                    ),
                    ButtonSegment(
                      value: BotDifficulty.expert,
                      label: Text('Expert'),
                    ),
                  ],
                  selected: {ctrl.botDifficulty},
                  onSelectionChanged: (s) => ctrl.setBotDifficulty(s.first),
                ),
                const SizedBox(height: 10),
                SegmentedButton<GameSpeed>(
                  style: SegmentedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E3A8A),
                    foregroundColor: Colors.white70,
                    selectedBackgroundColor: const Color(0xFFFBBF24),
                    selectedForegroundColor: const Color(0xFF0F172A),
                  ),
                  segments: const [
                    ButtonSegment(value: GameSpeed.slow, label: Text('Slow')),
                    ButtonSegment(
                      value: GameSpeed.normal,
                      label: Text('Normal'),
                    ),
                  ],
                  selected: {ctrl.gameSpeed},
                  onSelectionChanged: (s) => ctrl.setGameSpeed(s.first),
                ),
                const Divider(height: 12, color: Colors.white12),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Dice Theme (All Players)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    DiceStyleButton(
                      selected: ctrl.diceStyle,
                      onSelected: ctrl.setDiceStyle,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ] else ...[
          _sectionLabel('Match Rules', Icons.rule_rounded),
          _sectionCard(
            child: Text(
              'Dice: ${ctrl.diceStyle.displayName}  •  '
              'Double Dice: ${ctrl.useDoubleDice ? "On" : "Off"}  •  '
              'Capture Before Home: ${ctrl.requireCaptureBeforeHome ? "On" : "Off"}  •  '
              'Bot Difficulty: ${ctrl.botDifficulty.name.toUpperCase()}  •  '
              'Speed: ${ctrl.gameSpeed.name.toUpperCase()}',
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSeatCard({
    required Player seat,
    required bool isLobby,
    required bool isHost,
    required String playerName,
  }) {
    final GameController ctrl = widget.controller;
    final Color pColor = BoardCoordinates.primaryColor(seat.color);
    final bool isYou = ctrl.localPlayerColor == seat.color;
    final bool isSeatHost =
        seat.clientId != null && seat.clientId == ctrl.hostClientId;
    final bool canChangeArchetype =
        isYou || (isHost && seat.isBot && seat.isActive);
    final bool canClaimInLobby = isLobby && seat.clientId == null;
    final bool isTakenByOther = seat.clientId != null && !isYou;
    final bool canTakeOverMidGame =
        !isLobby && ctrl.isSpectator && seat.isBot && seat.isActive;

    final List<String> tags = [];
    if (isYou) tags.add('YOU');
    if (isTakenByOther) tags.add('TAKEN');
    if (isSeatHost) tags.add('HOST');
    if (!seat.isActive) {
      tags.add('OFF');
    } else if (seat.isBot) {
      tags.add('BOT');
    } else if (!seat.isConnected) {
      tags.add('AWAY');
    }

    final String seatSubtitle = !seat.isActive
        ? 'Seat disabled'
        : seat.isBot
        ? 'Bot · Open to Claim'
        : (isYou ? 'Claimed by you' : 'Taken by ${seat.name}');

    return _sectionCard(
      child: Column(
        children: [
          Row(
            children: [
              PlayerAvatarBadge(
                avatar: seat.avatar,
                color: seat.color,
                size: 32,
                isCurrentTurn: isYou,
                isBot: seat.isBot,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${seat.color.name.toUpperCase()} · ${seat.name.toUpperCase()}',
                      style: const TextStyle(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      seatSubtitle,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: isTakenByOther
                            ? const Color(0xFFFCA5A5)
                            : Colors.white60,
                      ),
                    ),
                  ],
                ),
              ),
              if (tags.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: isYou
                        ? const Color(0xFFFBBF24)
                        : isTakenByOther
                        ? const Color(0xFF991B1B).withValues(alpha: 0.75)
                        : Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isTakenByOther) ...[
                        const Icon(
                          Icons.lock_rounded,
                          size: 10,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 3),
                      ],
                      Text(
                        tags.join(' · '),
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          color: isYou ? const Color(0xFF0F172A) : Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              if (canClaimInLobby) ...[
                const SizedBox(width: 6),
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFFCD34D),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => ctrl.claimOnlineSeat(seat.color, playerName),
                  child: const Text('Claim'),
                ),
              ] else if (canTakeOverMidGame) ...[
                const SizedBox(width: 6),
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFFCD34D),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () =>
                      ctrl.takeOverOnlineBot(seat.color, playerName),
                  child: const Text('Join Seat'),
                ),
              ],
              if (isLobby && isHost && seat.clientId == null)
                Switch(
                  value: seat.isActive && seat.isBot,
                  activeThumbColor: const Color(0xFFFBBF24),
                  activeTrackColor: pColor.withValues(alpha: 0.7),
                  onChanged: (enabled) =>
                      ctrl.setOnlineSeatBot(seat.color, enabled),
                ),
            ],
          ),
          if (canChangeArchetype) ...[
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Token Style',
                  style: TextStyle(fontSize: 11.5, color: Colors.white70),
                ),
                TokenStyleButton(
                  color: seat.color,
                  selected: ctrl.archetypeForColor(seat.color),
                  onSelected: (value) {
                    ctrl.setPlayerArchetype(seat.color, value);
                  },
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Avatar',
                  style: TextStyle(fontSize: 11.5, color: Colors.white70),
                ),
                AvatarStyleButton(
                  color: seat.color,
                  selected: ctrl.avatarForColor(seat.color),
                  onSelected: (value) {
                    ctrl.setPlayerAvatar(seat.color, value);
                  },
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _connectionBadge(OnlineConnectionStatus status) {
    final (String label, Color color) = switch (status) {
      OnlineConnectionStatus.connected => ('LIVE', const Color(0xFF4ADE80)),
      OnlineConnectionStatus.connecting => (
        'WAKING SERVER',
        const Color(0xFFFBBF24),
      ),
      OnlineConnectionStatus.reconnecting => (
        'RECONNECTING',
        const Color(0xFFF59E0B),
      ),
      OnlineConnectionStatus.disconnected => (
        'OFFLINE',
        const Color(0xFFF87171),
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w900,
          color: color,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final GameController ctrl = widget.controller;
    final double maxContentHeight = MediaQuery.of(context).size.height * 0.68;
    final bool isOnline = ctrl.isOnline;
    final bool isLobby = ctrl.onlinePhase == OnlineRoomPhase.lobby;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: 460,
          maxHeight: maxContentHeight + 100,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2563EB), Color(0xFF1E3A8A), Color(0xFF172554)],
          ),
          border: Border.all(color: const Color(0xFFFCD34D), width: 2.2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.45),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFF59E0B), Color(0xFFFBBF24)],
                      ),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.public_rounded,
                          size: 14,
                          color: Color(0xFF0F172A),
                        ),
                        SizedBox(width: 5),
                        Text(
                          'PLAY WITH FRIENDS',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.7,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Close',
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Colors.white70,
                      size: 20,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Colors.white24),
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxContentHeight),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                  child: isOnline ? _buildLobbyOrRoomBody() : _buildSetupBody(),
                ),
              ),
            ),
            if (isOnline) ...[
              const Divider(height: 1, color: Colors.white24),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                child: Row(
                  children: [
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFFFCA5A5),
                      ),
                      onPressed: () async {
                        await ctrl.leaveOnlineRoom();
                        if (context.mounted) {
                          Navigator.of(context).pop();
                        }
                      },
                      icon: const Icon(Icons.logout_rounded, size: 17),
                      label: const Text('Leave'),
                    ),
                    const Spacer(),
                    if (isLobby && ctrl.isOnlineHost)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFFBBF24),
                          foregroundColor: const Color(0xFF0F172A),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () {
                          ctrl.startOnlineGame();
                          Navigator.of(context).pop();
                        },
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: const Text(
                          'START MATCH',
                          style: TextStyle(fontWeight: FontWeight.w900),
                        ),
                      )
                    else if (isLobby)
                      const Text(
                        'Waiting for host to start...',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    else
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFFBBF24),
                          foregroundColor: const Color(0xFF0F172A),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text(
                          'BACK TO BOARD',
                          style: TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
