import 'package:ludo_game/logic/board_coordinates.dart';
import 'package:ludo_game/models/cosmetics.dart';
import 'package:ludo_game/models/token.dart';
import 'package:material_ui/material_ui.dart';

class PlayerAvatarBadge extends StatelessWidget {
  final PlayerAvatar avatar;
  final LudoColor color;
  final double size;
  final bool isCurrentTurn;
  final bool isBot;

  const PlayerAvatarBadge({
    super.key,
    required this.avatar,
    required this.color,
    this.size = 32,
    this.isCurrentTurn = false,
    this.isBot = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color teamColor = BoardCoordinates.primaryColor(color);
    final Color darkBg = Color.lerp(teamColor, const Color(0xFF0F172A), 0.65)!;
    final String? spritePath = avatar.spriteAssetPath;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(size * 0.28),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [teamColor, darkBg],
            ),
            border: Border.all(
              color: isCurrentTurn
                  ? const Color(0xFFFCD34D)
                  : Colors.white.withValues(alpha: 0.72),
              width: isCurrentTurn ? 2.0 : 1.3,
            ),
            boxShadow: [
              BoxShadow(
                color: isCurrentTurn
                    ? const Color(0xFFFBBF24).withValues(alpha: 0.45)
                    : Colors.black26,
                blurRadius: isCurrentTurn ? 8 : 3,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(size * 0.24),
            child: spritePath != null
                ? (avatar.isFullPortraitAsset
                    ? Image.asset(
                        spritePath,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => _VectorAvatarPortrait(
                          avatar: avatar,
                          teamColor: teamColor,
                          size: size,
                        ),
                      )
                    : Transform.scale(
                        scale: 1.32,
                        alignment: const Alignment(0.0, -0.55),
                        child: Image.asset(
                          spritePath,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => _VectorAvatarPortrait(
                            avatar: avatar,
                            teamColor: teamColor,
                            size: size,
                          ),
                        ),
                      ))
                : _VectorAvatarPortrait(
                    avatar: avatar,
                    teamColor: teamColor,
                    size: size,
                  ),
          ),
        ),
        if (isBot)
          Positioned(
            right: -3,
            bottom: -3,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.0),
              ),
              child: Icon(
                Icons.smart_toy_rounded,
                size: (size * 0.30).clamp(8.0, 12.0),
                color: const Color(0xFF38BDF8),
              ),
            ),
          ),
      ],
    );
  }
}

class _VectorAvatarPortrait extends StatelessWidget {
  final PlayerAvatar avatar;
  final Color teamColor;
  final double size;

  const _VectorAvatarPortrait({
    required this.avatar,
    required this.teamColor,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _AvatarPortraitPainter(avatar: avatar, teamColor: teamColor),
    );
  }
}

class _AvatarPortraitPainter extends CustomPainter {
  final PlayerAvatar avatar;
  final Color teamColor;

  const _AvatarPortraitPainter({
    required this.avatar,
    required this.teamColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    if (avatar == PlayerAvatar.bot) {
      // Sleek AI Bot face with glowing cyan visor
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.20, h * 0.24, w * 0.60, h * 0.56),
          Radius.circular(w * 0.16),
        ),
        Paint()..color = const Color(0xFFE2E8F0),
      );
      canvas.drawLine(
        Offset(w * 0.5, h * 0.24),
        Offset(w * 0.5, h * 0.11),
        Paint()
          ..color = const Color(0xFF38BDF8)
          ..strokeWidth = 2.0,
      );
      canvas.drawCircle(
        Offset(w * 0.5, h * 0.10),
        w * 0.06,
        Paint()..color = const Color(0xFF38BDF8),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.28, h * 0.38, w * 0.44, h * 0.20),
          Radius.circular(w * 0.06),
        ),
        Paint()..color = const Color(0xFF0F172A),
      );
      for (final double ex in [0.39, 0.61]) {
        canvas.drawCircle(
          Offset(w * ex, h * 0.48),
          w * 0.055,
          Paint()..color = const Color(0xFF38BDF8),
        );
      }
      return;
    }

    // Royal Knight portrait (steel helm, golden crown crest, purple/team shield shoulder)
    // Shoulders & armor
    final Path shoulders = Path()
      ..moveTo(w * 0.12, h * 1.0)
      ..quadraticBezierTo(w * 0.22, h * 0.66, w * 0.5, h * 0.66)
      ..quadraticBezierTo(w * 0.78, h * 0.66, w * 0.88, h * 1.0)
      ..close();
    canvas.drawPath(
      shoulders,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFCBD5E1), Color(0xFF64748B)],
        ).createShader(Rect.fromLTWH(0, h * 0.6, w, h * 0.4)),
    );

    // Head & face
    canvas.drawCircle(
      Offset(w * 0.5, h * 0.44),
      w * 0.21,
      Paint()..color = const Color(0xFFFDE68A),
    );
    // Steel helmet crest & cheek guards
    final Path helm = Path()
      ..moveTo(w * 0.27, h * 0.45)
      ..quadraticBezierTo(w * 0.28, h * 0.16, w * 0.50, h * 0.15)
      ..quadraticBezierTo(w * 0.72, h * 0.16, w * 0.73, h * 0.45)
      ..lineTo(w * 0.66, h * 0.42)
      ..quadraticBezierTo(w * 0.50, h * 0.31, w * 0.34, h * 0.42)
      ..close();
    canvas.drawPath(
      helm,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF8FAFC), Color(0xFF94A3B8)],
        ).createShader(Rect.fromLTWH(w * 0.25, h * 0.15, w * 0.5, h * 0.35)),
    );
    // Plume / crown crest
    canvas.drawCircle(
      Offset(w * 0.5, h * 0.16),
      w * 0.08,
      Paint()..color = const Color(0xFFFBBF24),
    );
    // Eyes
    for (final double ex in [0.43, 0.57]) {
      canvas.drawCircle(
        Offset(w * ex, h * 0.45),
        w * 0.035,
        Paint()..color = const Color(0xFF0F172A),
      );
    }
    // Mini round shield emblem on chest
    canvas.drawCircle(
      Offset(w * 0.5, h * 0.80),
      w * 0.14,
      Paint()..color = const Color(0xFFD946EF),
    );
    canvas.drawCircle(
      Offset(w * 0.5, h * 0.80),
      w * 0.14,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  @override
  bool shouldRepaint(covariant _AvatarPortraitPainter oldDelegate) {
    return oldDelegate.avatar != avatar || oldDelegate.teamColor != teamColor;
  }
}

class AvatarStyleButton extends StatelessWidget {
  final LudoColor color;
  final PlayerAvatar selected;
  final ValueChanged<PlayerAvatar> onSelected;

  const AvatarStyleButton({
    super.key,
    required this.color,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () async {
        final PlayerAvatar? picked = await showAvatarPickerDialog(
          context: context,
          color: color,
          current: selected,
        );
        if (picked != null) {
          onSelected(picked);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF1E3A8A), Color(0xFF1D4ED8)],
          ),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PlayerAvatarBadge(avatar: selected, color: color, size: 22),
            const SizedBox(width: 7),
            Text(
              selected.displayName,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.face_retouching_natural_rounded,
              size: 14,
              color: Color(0xFFFCD34D),
            ),
          ],
        ),
      ),
    );
  }
}

Future<PlayerAvatar?> showAvatarPickerDialog({
  required BuildContext context,
  required LudoColor color,
  required PlayerAvatar current,
}) {
  final Color teamColor = BoardCoordinates.primaryColor(color);

  return showDialog<PlayerAvatar>(
    context: context,
    builder: (dialogContext) {
      final double maxHeight =
          (MediaQuery.of(dialogContext).size.height * 0.82).clamp(320.0, 620.0);

      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Container(
          constraints: BoxConstraints(maxWidth: 460, maxHeight: maxHeight),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF1E1B4B),
                Color(0xFF1E3A8A),
                Color(0xFF172554),
              ],
            ),
            border: Border.all(color: const Color(0xFFFCD34D), width: 2.0),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 10, 8),
                child: Row(
                  children: [
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: teamColor,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${color.name.toUpperCase()} PLAYER AVATAR',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                          color: Color(0xFFFCD34D),
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.white70,
                        size: 20,
                      ),
                      onPressed: () => Navigator.of(dialogContext).pop(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: Colors.white24),
              Flexible(
                child: GridView.builder(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(12),
                  itemCount: PlayerAvatar.values.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.15,
                  ),
                  itemBuilder: (context, index) {
                    final PlayerAvatar avatar = PlayerAvatar.values[index];
                    final bool isSelected = avatar == current;

                    return InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => Navigator.of(dialogContext).pop(avatar),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: isSelected
                                ? const [Color(0xFF2563EB), Color(0xFF1D4ED8)]
                                : const [Color(0xFF1E40AF), Color(0xFF172554)],
                          ),
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFFFBBF24)
                                : Colors.white.withValues(alpha: 0.22),
                            width: isSelected ? 2.2 : 1.2,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            PlayerAvatarBadge(
                              avatar: avatar,
                              color: color,
                              size: 56,
                              isCurrentTurn: isSelected,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              avatar.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
