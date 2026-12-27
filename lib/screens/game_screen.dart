import 'dart:async';

import 'package:ludo_game/logic/board_coordinates.dart';
import 'package:ludo_game/logic/game_controller.dart';
import 'package:ludo_game/models/board_theme.dart';
import 'package:ludo_game/models/match_stats.dart';
import 'package:ludo_game/models/online_models.dart';
import 'package:ludo_game/models/player.dart';
import 'package:ludo_game/models/token.dart';
import 'package:ludo_game/utils/pwa_install.dart';
import 'package:ludo_game/utils/sound_fx.dart';
import 'package:ludo_game/utils/voice_call.dart';
import 'package:ludo_game/widgets/dice_style_picker.dart';
import 'package:ludo_game/widgets/ludo_board.dart';
import 'package:ludo_game/widgets/match_history_dialog.dart';
import 'package:ludo_game/widgets/online_room_dialog.dart';
import 'package:ludo_game/widgets/player_avatar_widget.dart';
import 'package:ludo_game/widgets/player_hud_card.dart';
import 'package:ludo_game/widgets/token_style_picker.dart';
import 'package:ludo_game/widgets/winner_card_dialog.dart';
import 'package:material_ui/material_ui.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final GameController _controller = GameController();
  late final AnimationController _celebrationController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  Player? _announcedWinner;
  StreamSubscription<Map<String, dynamic>>? _callSub;
  bool _wasSocketConnected = false;
  Timer? _voiceResyncTimer;
  // In-memory only call timer — intentionally never persisted to storage.
  DateTime? _callStartedAt;
  Timer? _callDurationTimer;

  void _syncCallTimer() {
    if (VoiceCall.joined) {
      if (_callStartedAt == null) {
        _callStartedAt = DateTime.now();
        _callDurationTimer?.cancel();
        _callDurationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
          if (mounted) setState(() {});
        });
      }
    } else if (_callStartedAt != null) {
      _callStartedAt = null;
      _callDurationTimer?.cancel();
      _callDurationTimer = null;
    }
  }

  String _formatCallDuration() {
    final DateTime? started = _callStartedAt;
    if (started == null) return '00:00';
    final Duration elapsed = DateTime.now().difference(started);
    final int totalSeconds = elapsed.inSeconds < 0 ? 0 : elapsed.inSeconds;
    final int hours = totalSeconds ~/ 3600;
    final int minutes = (totalSeconds % 3600) ~/ 60;
    final int seconds = totalSeconds % 60;
    final String mm = minutes.toString().padLeft(2, '0');
    final String ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:$mm:$ss';
    }
    return '$mm:$ss';
  }

  void _onPwaInstallChanged() {
    if (mounted) setState(() {});
  }

  void _onVoiceChanged() {
    _syncCallTimer();
    if (mounted) setState(() {});
  }

  bool get _allVoicePeersConnected =>
      VoiceCall.peers.isNotEmpty &&
      VoiceCall.connectedPeerCount >= VoiceCall.peers.length;

  String _voiceCallTooltip() {
    if (!VoiceCall.joined) return 'Join voice call';
    if (_allVoicePeersConnected) {
      return 'Leave call (audio connected to all ${VoiceCall.peers.length} players)';
    }
    if (!VoiceCall.signalingJoined) {
      return VoiceCall.signalingError ??
          'Waiting for server call acknowledgment';
    }
    if (VoiceCall.peers.isEmpty) {
      return 'Server joined; waiting for friends to join call';
    }
    final String mutedSummary = VoiceCall.mutedPeerCount > 0
        ? ' · ${VoiceCall.mutedPeerCount} muted'
        : '';
    final String statusSummary = VoiceCall.peerStatusSummary.isEmpty
        ? ''
        : ' · ${VoiceCall.peerStatusSummary}';
    return 'Connecting audio to ${VoiceCall.connectedPeerCount}/${VoiceCall.peers.length} players · '
        '${VoiceCall.turnAvailable ? 'TURN available' : 'STUN only'}'
        '$mutedSummary$statusSummary';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller.addListener(_onControllerChanged);
    PwaInstall.addListener(_onPwaInstallChanged);
    VoiceCall.addListener(_onVoiceChanged);
    VoiceCall.setSend((msg) => _controller.sendMultiplayerMessage(msg));
    _bindCallEvents();
    _controller.onOnlineError = (message) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    };
    _controller.onOnlineNotice = (message) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    };

    final String? initialRoomCode =
        MultiplayerServerConfig.initialRoomCodeFromUrl();
    if (initialRoomCode != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _showOnlineRoomDialog(initialRoomCode: initialRoomCode);
        }
      });
    }
  }

  bool _precachedTokenSprites = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_precachedTokenSprites) return;
    _precachedTokenSprites = true;
    const assetsToPrecache = [
      'assets/tokens/back/runner_back.png',
      'assets/tokens/back/robot_back.png',
      'assets/tokens/back/reaper_back.png',
      'assets/tokens/back/brawler_back.png',
      'assets/tokens/back/dragon_back.png',
      'assets/tokens/back/headless_back.png',
      'assets/tokens/back/starfish_back.png',
      'assets/tokens/runner.png',
      'assets/tokens/robot.png',
      'assets/tokens/reaper.png',
      'assets/tokens/brawler.png',
      'assets/tokens/dragon.png',
      'assets/tokens/ufo.png',
      'assets/tokens/headless.png',
      'assets/tokens/starfish.png',
    ];
    for (final path in assetsToPrecache) {
      precacheImage(AssetImage(path), context);
    }
  }

  Future<void> _showOnlineRoomDialog({String? initialRoomCode}) async {
    await showDialog<void>(
      context: context,
      builder: (context) => OnlineRoomDialog(
        controller: _controller,
        initialRoomCode: initialRoomCode,
      ),
    );
  }

  void _onControllerChanged() {
    if (!mounted) return;
    _bindCallEvents();
    // If the game socket dropped (background tab/network switch) and has
    // reconnected, the server has dropped our call membership. Re-announce
    // it shortly after reconnecting, once the automatic room re-join lands.
    final bool socketConnected =
        _controller.connectionStatus == OnlineConnectionStatus.connected;
    if (socketConnected && !_wasSocketConnected && VoiceCall.joined) {
      _voiceResyncTimer?.cancel();
      _voiceResyncTimer = Timer(const Duration(milliseconds: 800), () {
        if (mounted &&
            _controller.isOnline &&
            _controller.connectionStatus == OnlineConnectionStatus.connected &&
            VoiceCall.joined) {
          VoiceCall.resync();
        }
      });
    }
    _wasSocketConnected = socketConnected;
    if (!_controller.isOnline && VoiceCall.joined) {
      VoiceCall.leave();
    }

    final Player? winner = _controller.winner;
    if (winner != null && _announcedWinner != winner) {
      _announcedWinner = winner;
      _celebrationController.repeat(reverse: true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _controller.winner != null) {
          _showWinnerDialog(_controller.winner!);
        }
      });
    } else if (winner == null && _announcedWinner != null) {
      _announcedWinner = null;
      _celebrationController.stop();
      _celebrationController.reset();
    }

    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed &&
        _controller.isOnline &&
        _controller.connectionStatus != OnlineConnectionStatus.connected) {
      _controller.retryOnlineReconnect();
    }
  }

  void _bindCallEvents() {
    final stream = _controller.onCallEvent;
    if (stream == null || _callSub != null) return;
    _callSub = stream.listen((msg) async {
      await VoiceCall.handleSignal(msg);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _voiceResyncTimer?.cancel();
    _callDurationTimer?.cancel();
    _callSub?.cancel();
    if (VoiceCall.joined) {
      VoiceCall.leave();
    }
    VoiceCall.removeListener(_onVoiceChanged);
    _controller.removeListener(_onControllerChanged);
    PwaInstall.removeListener(_onPwaInstallChanged);
    _celebrationController.dispose();
    _controller.dispose();
    super.dispose();
  }

  Player _playerByColor(LudoColor color) {
    return _controller.players.firstWhere((player) => player.color == color);
  }

  void _showMatchHistoryDialog() {
    showDialog<void>(
      context: context,
      builder: (_) => MatchHistoryDialog(
        onUsernameChanged: () {
          if (mounted) setState(() {});
        },
      ),
    );
  }

  Future<void> _showWinnerDialog(Player winner) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (dialogContext) {
        return ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            return WinnerCardDialog(
              winner: winner,
              players: _controller.players,
              canRestart: !_controller.isOnline || _controller.isOnlineHost,
              isOnline: _controller.isOnline,
              localPlayerColor: _controller.localPlayerColor,
              matchStats: _controller.matchStats,
              rematchReadyColors: _controller.rematchReadyColors,
              onToggleRematchReady: _controller.toggleRematchReady,
              onViewBoard: () => Navigator.of(dialogContext).pop(),
              onPlayAgain: () {
                Navigator.of(dialogContext).pop();
                _controller.resetGame();
              },
            );
          },
        );
      },
    );
  }

  Future<void> _showBotSettingsDialog() async {
    _controller.setEditingSettings(true);
    try {
      await showDialog<void>(
        context: context,
        builder: (context) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              final double maxContentHeight =
                  MediaQuery.of(context).size.height * 0.68;

              Widget sectionCard({required Widget child}) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.42),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.16),
                    ),
                  ),
                  child: child,
                );
              }

              Widget sectionLabel(String text, IconData icon) {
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

              return Dialog(
                backgroundColor: Colors.transparent,
                insetPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 20,
                ),
                child: Container(
                  constraints: BoxConstraints(
                    maxWidth: 440,
                    maxHeight: maxContentHeight + 90,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFF2563EB),
                        Color(0xFF1E3A8A),
                        Color(0xFF172554),
                      ],
                    ),
                    border: Border.all(
                      color: const Color(0xFFFCD34D),
                      width: 2.2,
                    ),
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
                      // Header banner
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
                                  colors: [
                                    Color(0xFFF59E0B),
                                    Color(0xFFFBBF24),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.tune,
                                    size: 14,
                                    color: Color(0xFF0F172A),
                                  ),
                                  SizedBox(width: 5),
                                  Text(
                                    'PLAYERS & RULES',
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
                      // Scrollable body
                      Flexible(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: maxContentHeight,
                          ),
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                sectionLabel(
                                  'Seats & Token Styles',
                                  Icons.groups_rounded,
                                ),
                                ..._controller.players.map((player) {
                                  final Color pColor =
                                      BoardCoordinates.primaryColor(
                                        player.color,
                                      );
                                  return sectionCard(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              width: 12,
                                              height: 12,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: pColor,
                                                border: Border.all(
                                                  color: Colors.white,
                                                  width: 1.4,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                '${player.name.toUpperCase()} · ${player.isBot ? 'BOT' : 'HUMAN'}',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w800,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                            Switch(
                                              value: player.isBot,
                                              activeThumbColor: const Color(
                                                0xFFFBBF24,
                                              ),
                                              activeTrackColor: pColor
                                                  .withValues(alpha: 0.7),
                                              onChanged: (value) {
                                                _controller.setBotEnabled(
                                                  player.color,
                                                  value,
                                                );
                                                setDialogState(() {});
                                              },
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            const Text(
                                              'Token Style',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color: Colors.white70,
                                              ),
                                            ),
                                            TokenStyleButton(
                                              color: player.color,
                                              selected: _controller
                                                  .archetypeForColor(
                                                    player.color,
                                                  ),
                                              onSelected: (value) {
                                                _controller.setPlayerArchetype(
                                                  player.color,
                                                  value,
                                                );
                                                setDialogState(() {});
                                              },
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            const Text(
                                              'Avatar',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color: Colors.white70,
                                              ),
                                            ),
                                            AvatarStyleButton(
                                              color: player.color,
                                              selected: _controller
                                                  .avatarForColor(player.color),
                                              onSelected: (value) {
                                                _controller.setPlayerAvatar(
                                                  player.color,
                                                  value,
                                                );
                                                setDialogState(() {});
                                              },
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                                sectionLabel(
                                  'Bot Difficulty',
                                  Icons.psychology_rounded,
                                ),
                                sectionCard(
                                  child: SegmentedButton<BotDifficulty>(
                                    style: SegmentedButton.styleFrom(
                                      backgroundColor: const Color(0xFF1E3A8A),
                                      foregroundColor: Colors.white70,
                                      selectedBackgroundColor: const Color(
                                        0xFFFBBF24,
                                      ),
                                      selectedForegroundColor: const Color(
                                        0xFF0F172A,
                                      ),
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
                                    selected: {_controller.botDifficulty},
                                    onSelectionChanged: (selection) {
                                      _controller.setBotDifficulty(
                                        selection.first,
                                      );
                                      setDialogState(() {});
                                    },
                                  ),
                                ),
                                sectionLabel('Play Speed', Icons.speed_rounded),
                                sectionCard(
                                  child: SegmentedButton<GameSpeed>(
                                    style: SegmentedButton.styleFrom(
                                      backgroundColor: const Color(0xFF1E3A8A),
                                      foregroundColor: Colors.white70,
                                      selectedBackgroundColor: const Color(
                                        0xFFFBBF24,
                                      ),
                                      selectedForegroundColor: const Color(
                                        0xFF0F172A,
                                      ),
                                    ),
                                    segments: const [
                                      ButtonSegment(
                                        value: GameSpeed.slow,
                                        label: Text('Slow'),
                                      ),
                                      ButtonSegment(
                                        value: GameSpeed.normal,
                                        label: Text('Normal'),
                                      ),
                                    ],
                                    selected: {_controller.gameSpeed},
                                    onSelectionChanged: (selection) {
                                      _controller.setGameSpeed(selection.first);
                                      setDialogState(() {});
                                    },
                                  ),
                                ),
                                sectionLabel('Match Rules', Icons.rule_rounded),
                                sectionCard(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SwitchListTile(
                                        dense: true,
                                        contentPadding: EdgeInsets.zero,
                                        activeThumbColor: const Color(
                                          0xFFFBBF24,
                                        ),
                                        title: const Text(
                                          'Double Dice',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13,
                                          ),
                                        ),
                                        subtitle: const Text(
                                          'Two dice side by side—pick which die to play first',
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 11,
                                          ),
                                        ),
                                        value: _controller.useDoubleDice,
                                        onChanged: (value) {
                                          _controller.setUseDoubleDice(value);
                                          setDialogState(() {});
                                        },
                                      ),
                                      const Divider(
                                        height: 8,
                                        color: Colors.white12,
                                      ),
                                      SwitchListTile(
                                        dense: true,
                                        contentPadding: EdgeInsets.zero,
                                        activeThumbColor: const Color(
                                          0xFFFBBF24,
                                        ),
                                        title: const Text(
                                          'Must capture before home',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13,
                                          ),
                                        ),
                                        subtitle: const Text(
                                          'Requires capturing an opponent before entering home stretch',
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 11,
                                          ),
                                        ),
                                        value: _controller
                                            .requireCaptureBeforeHome,
                                        onChanged: (value) {
                                          _controller
                                              .setRequireCaptureBeforeHome(
                                                value,
                                              );
                                          setDialogState(() {});
                                        },
                                      ),
                                      const Divider(
                                        height: 8,
                                        color: Colors.white12,
                                      ),
                                      SwitchListTile(
                                        dense: true,
                                        contentPadding: EdgeInsets.zero,
                                        activeThumbColor: const Color(
                                          0xFFFBBF24,
                                        ),
                                        title: const Text(
                                          'Bonus roll on home entry',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13,
                                          ),
                                        ),
                                        subtitle: const Text(
                                          'Grants another roll when a token reaches the home triangle',
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 11,
                                          ),
                                        ),
                                        value: _controller.bonusRollOnHomeEntry,
                                        onChanged: (value) {
                                          _controller.setBonusRollOnHomeEntry(
                                            value,
                                          );
                                          setDialogState(() {});
                                        },
                                      ),
                                      const Divider(
                                        height: 10,
                                        color: Colors.white12,
                                      ),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          const Expanded(
                                            child: Text(
                                              'Dice & Board Theme (All Players)',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w700,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ),
                                          DiceStyleButton(
                                            selected: _controller.diceStyle,
                                            onSelected: (value) {
                                              _controller.setDiceStyle(value);
                                              setDialogState(() {});
                                            },
                                          ),
                                        ],
                                      ),
                                      const Divider(
                                        height: 10,
                                        color: Colors.white12,
                                      ),
                                      const Align(
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          'Board style',
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 7,
                                        runSpacing: 4,
                                        children: BoardTheme.values.map((
                                          theme,
                                        ) {
                                          final bool selected =
                                              theme == _controller.boardTheme;
                                          return ChoiceChip(
                                            label: Text(theme.displayName),
                                            selected: selected,
                                            selectedColor: const Color(
                                              0xFFFBBF24,
                                            ),
                                            backgroundColor: const Color(
                                              0xFF1E3A8A,
                                            ),
                                            labelStyle: TextStyle(
                                              color: selected
                                                  ? const Color(0xFF0F172A)
                                                  : Colors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                            ),
                                            onSelected: (_) {
                                              _controller.setBoardTheme(theme);
                                              setDialogState(() {});
                                            },
                                          );
                                        }).toList(),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const Divider(height: 1, color: Colors.white24),
                      // Footer button
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                        child: SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFFBBF24),
                              foregroundColor: const Color(0xFF0F172A),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text(
                              'DONE',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
    } finally {
      if (mounted) {
        _controller.setEditingSettings(false);
      }
    }
  }

  Widget _buildHudCard(LudoColor color, {required bool alignRight}) {
    final Player player = _playerByColor(color);
    final bool isCurrent = _controller.currentPlayer.color == color;
    final bool canHumanInteract =
        isCurrent && _controller.canLocalHumanInteract;

    return PlayerHudCard(
      player: player,
      isCurrentTurn: isCurrent,
      alignRight: alignRight,
      useDoubleDice: _controller.useDoubleDice,
      diceValue: _controller.diceValue,
      dieOne: _controller.dieOne,
      dieTwo: _controller.dieTwo,
      remainingDice: _controller.remainingDice,
      selectedDieIndex: _controller.selectedDieIndex,
      canRoll: canHumanInteract && !_controller.hasRolledThisTurn,
      canPickDie:
          canHumanInteract &&
          _controller.hasRolledThisTurn &&
          !_controller.isAnimatingMove,
      isLocalPlayer:
          _controller.isOnline && _controller.localPlayerColor == color,
      isOnlineMode: _controller.isOnline,
      activeEmote: _controller.activeEmoteFor(color),
      onRoll: _controller.rollDice,
      onSelectDie: _controller.selectDieAt,
    );
  }

  void _showEmotePicker() {
    LudoColor selectedSender = _controller.isOnline
        ? (_controller.localPlayerColor ?? LudoColor.red)
        : (_controller.currentPlayer.isBot
              ? LudoColor.red
              : _controller.currentPlayer.color);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0F172A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.emoji_emotions_rounded,
                          color: Color(0xFFFCD34D),
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _controller.isOnline
                              ? 'Send Emote as ${_playerByColor(selectedSender).name}'
                              : 'Send Quick Emote',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    if (!_controller.isOnline) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (final p in _controller.players.where((p) => p.isActive))
                            Builder(
                              builder: (context) {
                                final bool isSelected = selectedSender == p.color;
                                final Color teamColor =
                                    BoardCoordinates.primaryColor(p.color);
                                final Color textColor = isSelected
                                    ? (p.color == LudoColor.yellow
                                          ? const Color(0xFF0F172A)
                                          : Colors.white)
                                    : Colors.white;
                                return InkWell(
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: () {
                                    setSheetState(() => selectedSender = p.color);
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 140),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? teamColor
                                          : const Color(0xFF1E293B),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: isSelected
                                            ? Colors.white
                                            : teamColor.withValues(alpha: 0.75),
                                        width: isSelected ? 1.8 : 1.2,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 8,
                                          height: 8,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: isSelected
                                                ? textColor
                                                : teamColor,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          p.name,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                            color: textColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final option in EmoteEvent.quickOptions)
                          ActionChip(
                            backgroundColor: const Color(0xFF1E3A8A),
                            side: BorderSide(
                              color: BoardCoordinates.primaryColor(selectedSender)
                                  .withValues(alpha: 0.8),
                            ),
                            label: Text(
                              option,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            onPressed: () {
                              Navigator.of(sheetContext).pop();
                              _controller.sendEmote(
                                option,
                                senderColor: selectedSender,
                              );
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool canInteract =
        _controller.canLocalHumanInteract &&
        _controller.hasRolledThisTurn &&
        !_controller.isAnimatingMove;
    final Player? winner = _controller.winner;
    final bool showLobbyBanner =
        _controller.isOnline &&
        _controller.onlinePhase == OnlineRoomPhase.lobby;
    final bool showReconnectBanner =
        _controller.isOnline &&
        _controller.connectionStatus != OnlineConnectionStatus.connected;
    final bool isCompactScreen = MediaQuery.sizeOf(context).width < 520;
    final bool showSavedRejoin =
        !_controller.isOnline &&
        (_controller.lastSavedRoomCode?.isNotEmpty ?? false);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: isCompactScreen ? 8 : 16,
        title: _controller.isOnline
            ? InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => _showOnlineRoomDialog(),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.primaryContainer.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.public_rounded, size: 16),
                      const SizedBox(width: 6),
                      Text(
                        'Room ${_controller.roomCode ?? ""}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : (PwaInstall.canInstall || PwaInstall.isIosInstall)
            ? TextButton.icon(
                onPressed: () async {
                  if (PwaInstall.isIosInstall && !PwaInstall.canInstall) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'To install: tap Share, then "Add to Home Screen".',
                        ),
                      ),
                    );
                    return;
                  }
                  await PwaInstall.promptInstall();
                },
                icon: const Icon(Icons.download_rounded, size: 18),
                label: const Text(
                  'Install',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
              )
            : const Text(
                'Ludo',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
              ),
        actions: [
          if (_controller.isOnline) ...[
            if (VoiceCall.joined && _callStartedAt != null)
              Center(
                child: Container(
                  margin: const EdgeInsets.only(right: 2),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: _allVoicePeersConnected
                        ? const Color(0xFF14532D)
                        : const Color(0xFF78350F),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: _allVoicePeersConnected
                          ? const Color(0xFF4ADE80)
                          : const Color(0xFFFCD34D),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    _formatCallDuration(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            IconButton(
              tooltip: _voiceCallTooltip(),
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              iconSize: 20,
              icon: Icon(
                VoiceCall.joined ? Icons.call_end_rounded : Icons.call_rounded,
                color: VoiceCall.joined
                    ? (_allVoicePeersConnected
                          ? Colors.greenAccent
                          : Colors.amberAccent)
                    : null,
              ),
              onPressed: () async {
                try {
                  if (VoiceCall.joined) {
                    await VoiceCall.leave();
                  } else {
                    final id = _controller.localClientId;
                    if (id == null) return;
                    VoiceCall.setSend(
                      (msg) => _controller.sendMultiplayerMessage(msg),
                    );
                    await VoiceCall.join(id);
                  }
                } catch (e) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Voice call unavailable: $e')),
                  );
                }
              },
            ),
            if (_controller.isOnline && !VoiceCall.supported)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Icon(Icons.mic_off_rounded, color: Colors.grey),
              ),
            if (VoiceCall.joined)
              IconButton(
                tooltip: VoiceCall.muted ? 'Unmute' : 'Mute',
                icon: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  padding: EdgeInsets.all(VoiceCall.speaking ? 4 : 0),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: VoiceCall.speaking
                        ? [
                            BoxShadow(
                              color: Colors.lightGreenAccent.withValues(
                                alpha: 0.9,
                              ),
                              blurRadius: 10 + (VoiceCall.level * 10),
                              spreadRadius: 1 + (VoiceCall.level * 3),
                            ),
                          ]
                        : const [],
                  ),
                  child: Icon(
                    VoiceCall.muted ? Icons.mic_off_rounded : Icons.mic_rounded,
                    color: VoiceCall.muted
                        ? Colors.redAccent
                        : (VoiceCall.speaking ? Colors.lightGreenAccent : null),
                  ),
                ),
                onPressed: () async {
                  await VoiceCall.toggleMute();
                },
              ),
          ],
          IconButton(
            tooltip: 'Match Record',
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 5),
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            iconSize: 20,
            icon: const Icon(Icons.bar_chart_rounded),
            onPressed: _showMatchHistoryDialog,
          ),
          IconButton(
            tooltip: 'Quick Emote',
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            iconSize: 21,
            icon: const Icon(Icons.emoji_emotions_rounded),
            onPressed: _showEmotePicker,
          ),
          IconButton(
            tooltip: SoundFx.isMuted ? 'Unmute Sound' : 'Mute Sound',
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            iconSize: 21,
            icon: Icon(
              SoundFx.isMuted
                  ? Icons.volume_off_rounded
                  : Icons.volume_up_rounded,
            ),
            onPressed: () {
              setState(() {
                SoundFx.toggleMute();
              });
            },
          ),
          if (isCompactScreen)
            IconButton(
              tooltip: _controller.isOnline ? 'Lobby' : 'Play Online',
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              iconSize: 21,
              icon: Icon(
                _controller.isOnline
                    ? Icons.groups_rounded
                    : Icons.public_rounded,
              ),
              onPressed: () => _showOnlineRoomDialog(),
            )
          else
            TextButton.icon(
              onPressed: () => _showOnlineRoomDialog(),
              icon: Icon(
                _controller.isOnline
                    ? Icons.groups_rounded
                    : Icons.public_rounded,
                size: 19,
              ),
              label: Text(_controller.isOnline ? 'Lobby' : 'Play Online'),
            ),
          IconButton(
            tooltip: 'Players & Rules',
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            iconSize: 21,
            icon: const Icon(Icons.tune),
            onPressed: _controller.isOnline
                ? () => _showOnlineRoomDialog()
                : _showBotSettingsDialog,
          ),
          IconButton(
            tooltip: _controller.isOnline && !_controller.isOnlineHost
                ? 'Only the host can restart'
                : 'Restart Game',
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            iconSize: 21,
            icon: const Icon(Icons.refresh),
            onPressed: (!_controller.isOnline || _controller.isOnlineHost)
                ? _controller.resetGame
                : null,
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final double bannerHeight =
                  (winner != null ? 52.0 : 0.0) +
                  (showLobbyBanner ? 48.0 : 0.0) +
                  (showReconnectBanner || showSavedRejoin ? 42.0 : 0.0);
              const double cardRowEstHeight = 70.0;
              const double gapsHeight = 16.0;
              final double availableBoardHeight =
                  (constraints.maxHeight -
                          bannerHeight -
                          (cardRowEstHeight * 2) -
                          gapsHeight)
                      .clamp(120.0, constraints.maxHeight);
              final double boardSize =
                  constraints.maxWidth < availableBoardHeight
                  ? constraints.maxWidth
                  : availableBoardHeight;

              return Center(
                child: SizedBox(
                  width: boardSize,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (showReconnectBanner)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF92400E),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: const Color(0xFFFCD34D),
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.wifi_off_rounded,
                                size: 16,
                                color: Color(0xFFFCD34D),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  _controller.connectionStatus ==
                                          OnlineConnectionStatus.reconnecting
                                      ? 'Reconnecting to room ${_controller.roomCode ?? ""}...'
                                      : 'Disconnected from room ${_controller.roomCode ?? ""}',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              TextButton(
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xFFFCD34D),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: _controller.retryOnlineReconnect,
                                child: const Text(
                                  'Reconnect',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else if (showSavedRejoin)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E3A8A),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: const Color(0xFF60A5FA),
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.restore_rounded,
                                size: 16,
                                color: Color(0xFF93C5FD),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Resume room ${_controller.lastSavedRoomCode}?',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              TextButton(
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xFFFCD34D),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: _controller.rejoinLastSavedRoom,
                                child: const Text(
                                  'Rejoin',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (showLobbyBanner)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E3A8A),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFFFBBF24),
                              width: 1.4,
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.hourglass_top_rounded,
                                color: Color(0xFFFBBF24),
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Room ${_controller.roomCode} · Lobby open',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                              TextButton(
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xFFFBBF24),
                                  visualDensity: VisualDensity.compact,
                                ),
                                onPressed: () => _showOnlineRoomDialog(),
                                child: Text(
                                  _controller.isOnlineHost
                                      ? 'Open & Start'
                                      : 'Open Lobby',
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (winner != null)
                        AnimatedBuilder(
                          animation: _celebrationController,
                          builder: (context, child) {
                            final double pulse =
                                0.98 + 0.02 * _celebrationController.value;
                            return Transform.scale(scale: pulse, child: child);
                          },
                          child: Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [
                                  Color(0xFF102A6E),
                                  Color(0xFF1E40AF),
                                  Color(0xFF0F2557),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFFFFD54F),
                                width: 1.8,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFFFC107)
                                      .withValues(alpha: 0.35),
                                  blurRadius: 10,
                                  spreadRadius: 0.5,
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                PlayerAvatarBadge(
                                  avatar: winner.avatar,
                                  color: winner.color,
                                  isBot: winner.isBot,
                                  size: 28,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.emoji_events_rounded,
                                        color: Color(0xFFFFD54F),
                                        size: 18,
                                      ),
                                      const SizedBox(width: 5),
                                      Flexible(
                                        child: Text(
                                          '${winner.name} — CHAMPION',
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w900,
                                            fontSize: 13,
                                            letterSpacing: 0.4,
                                            color: Color(0xFFFFF8E1),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
            tooltip: 'Match Record',
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 5),
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            iconSize: 20,
            icon: const Icon(Icons.bar_chart_rounded),
            onPressed: _showMatchHistoryDialog,
          ),
          IconButton(
            tooltip: 'Quick Emote',
            icon: const Icon(Icons.emoji_emotions_rounded),
            onPressed: _showEmotePicker,
          ),
          IconButton(
            tooltip: SoundFx.isMuted ? 'Unmute Sound' : 'Mute Sound',
            icon: Icon(
              SoundFx.isMuted
                  ? Icons.volume_off_rounded
                  : Icons.volume_up_rounded,
            ),
            onPressed: () {
              setState(() {
                SoundFx.toggleMute();
              });
            },
          ),
          TextButton.icon(
                                  style: TextButton.styleFrom(
                                    foregroundColor: const Color(0xFFFFD54F),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: () => _showWinnerDialog(winner),
                                  icon: const Icon(
                                    Icons.workspace_premium_rounded,
                                    size: 16,
                                  ),
                                  label: const Text(
                                    'Card',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                if (!_controller.isOnline ||
                                    _controller.isOnlineHost) ...[
                                  const SizedBox(width: 4),
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: const Color(0xFFFFC107),
                                      foregroundColor: const Color(0xFF102A6E),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    onPressed: _controller.resetGame,
                                    child: const Text(
                                      'New Game',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildHudCard(LudoColor.red, alignRight: false),
                          _buildHudCard(LudoColor.green, alignRight: true),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: boardSize,
                        height: boardSize,
                        child: LudoBoard(
                          boardTheme: _controller.boardTheme,
                          tokens: _controller.allTokens,
                          movableTokens: canInteract
                              ? _controller.validTokensForCurrentTurn.toSet()
                              : const {},
                          isMoving: _controller.isAnimatingMove,
                          captureBurst: _controller.activeCaptureBurst,
                          onTokenTap: canInteract
                              ? _controller.selectToken
                              : null,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildHudCard(LudoColor.blue, alignRight: false),
                          _buildHudCard(LudoColor.yellow, alignRight: true),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
