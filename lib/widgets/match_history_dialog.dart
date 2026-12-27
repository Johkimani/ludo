import 'package:ludo_game/services/client_identity.dart';
import 'package:ludo_game/services/match_history_store.dart';
import 'package:material_ui/material_ui.dart';

class MatchHistoryDialog extends StatefulWidget {
  final VoidCallback? onUsernameChanged;

  const MatchHistoryDialog({super.key, this.onUsernameChanged});

  @override
  State<MatchHistoryDialog> createState() => _MatchHistoryDialogState();
}

class _MatchHistoryDialogState extends State<MatchHistoryDialog> {
  late String _username = ClientIdentityStore.getPlayerName();
  late final TextEditingController _nameController = TextEditingController(
    text: _username,
  );

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _saveUsername() {
    final String next = _nameController.text.trim();
    if (next.isEmpty) return;
    final String sanitized = next.length > 18 ? next.substring(0, 18) : next;
    ClientIdentityStore.setPlayerName(sanitized);
    setState(() {
      _username = sanitized;
      _nameController.text = sanitized;
    });
    widget.onUsernameChanged?.call();
  }

  void _clearRecord() {
    MatchHistoryStore.clearFor(_username);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final totals = MatchHistoryStore.totalsFor(_username);
    final int totalGames = totals.wins + totals.losses;
    final int winPercent =
        totalGames == 0 ? 0 : ((totals.wins / totalGames) * 100).round();
    final List<OpponentRecord> records = MatchHistoryStore.recordsFor(_username);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 580),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1E1B4B), Color(0xFF1E3A8A), Color(0xFF0F172A)],
          ),
          border: Border.all(color: const Color(0xFFFCD34D), width: 2),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.bar_chart_rounded,
                    color: Color(0xFFFCD34D),
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Match Record',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close_rounded, color: Colors.white70),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Username-only profile bar (no password needed!)
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _nameController,
                      maxLength: 18,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                      decoration: InputDecoration(
                        counterText: '',
                        isDense: true,
                        labelText: 'Username (no password)',
                        labelStyle: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11.5,
                        ),
                        prefixIcon: const Icon(
                          Icons.person_rounded,
                          color: Color(0xFFFCD34D),
                          size: 18,
                        ),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.08),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Colors.white24),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Colors.white24),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              const BorderSide(color: Color(0xFFFCD34D)),
                        ),
                      ),
                      onSubmitted: (_) => _saveUsername(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFFBBF24),
                      foregroundColor: const Color(0xFF0F172A),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _saveUsername,
                    child: const Text(
                      'Save',
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _SummaryTile(
                    label: 'WINS',
                    value: '${totals.wins}',
                    color: const Color(0xFF4ADE80),
                  ),
                  const SizedBox(width: 8),
                  _SummaryTile(
                    label: 'LOSSES',
                    value: '${totals.losses}',
                    color: const Color(0xFFF87171),
                  ),
                  const SizedBox(width: 8),
                  _SummaryTile(
                    label: 'WIN RATE',
                    value: '$winPercent%',
                    color: const Color(0xFFFCD34D),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'HEAD-TO-HEAD OPPONENTS',
                style: TextStyle(
                  color: Color(0xFFFCD34D),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 6),
              if (records.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 20,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Finish a match to start tracking your wins and losses against friends and bots.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                )
              else
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: records.length,
                    itemBuilder: (context, index) {
                      final rec = records[index];
                      final int ratePct = (rec.winRate * 100).round();
                      return Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.12),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          rec.name,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 5,
                                          vertical: 1,
                                        ),
                                        decoration: BoxDecoration(
                                          color: rec.isBot
                                              ? Colors.white12
                                              : const Color(0xFF2563EB),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          rec.isBot ? 'BOT' : 'FRIEND',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 8.5,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${rec.wins}W – ${rec.losses}L',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(999),
                                    child: LinearProgressIndicator(
                                      value: rec.winRate,
                                      minHeight: 5,
                                      backgroundColor: Colors.white12,
                                      valueColor:
                                          const AlwaysStoppedAnimation<Color>(
                                            Color(0xFF4ADE80),
                                          ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '$ratePct%',
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              if (records.isNotEmpty) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFFF87171),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: _clearRecord,
                    icon: const Icon(Icons.delete_outline_rounded, size: 16),
                    label: const Text(
                      'Reset Record',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SummaryTile({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A).withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.45)),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white60,
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
