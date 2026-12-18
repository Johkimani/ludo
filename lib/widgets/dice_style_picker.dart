import 'package:ludo_game/logic/board_coordinates.dart';
import 'package:ludo_game/models/cosmetics.dart';
import 'package:ludo_game/models/token.dart';
import 'package:ludo_game/widgets/styled_dice_face.dart';
import 'package:material_ui/material_ui.dart';

class DiceStyleButton extends StatelessWidget {
  final LudoColor color;
  final DiceStyle selected;
  final ValueChanged<DiceStyle> onSelected;

  const DiceStyleButton({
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
        final DiceStyle? picked = await showDiceStylePickerDialog(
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
            StyledDiceFace(value: 6, style: selected, size: 22),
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
              Icons.casino_rounded,
              size: 14,
              color: Color(0xFFFCD34D),
            ),
          ],
        ),
      ),
    );
  }
}

Future<DiceStyle?> showDiceStylePickerDialog({
  required BuildContext context,
  required LudoColor color,
  required DiceStyle current,
}) {
  final Color teamColor = BoardCoordinates.primaryColor(color);

  return showDialog<DiceStyle>(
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
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.5),
                blurRadius: 20,
                offset: const Offset(0, 8),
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
                        '${color.name.toUpperCase()} DICE THEME',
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
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(12),
                  itemCount: DiceStyle.values.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final DiceStyle style = DiceStyle.values[index];
                    final bool isSelected = style == current;

                    return InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => Navigator.of(dialogContext).pop(style),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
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
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        style.displayName,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        style.tagline,
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 10.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? const Color(0xFFFBBF24)
                                        : Colors.white.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    isSelected ? 'EQUIPPED' : 'OWNED',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.7,
                                      color: isSelected
                                          ? const Color(0xFF0F172A)
                                          : const Color(0xFF4ADE80),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                for (int face = 1; face <= 6; face++)
                                  StyledDiceFace(
                                    value: face,
                                    style: style,
                                    size: 40,
                                  ),
                              ],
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
