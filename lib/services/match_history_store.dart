import 'dart:convert';

import 'package:ludo_game/utils/local_prefs.dart';

class OpponentRecord {
  final String name;
  final int wins;
  final int losses;
  final bool isBot;
  final String lastPlayedIso;

  const OpponentRecord({
    required this.name,
    required this.wins,
    required this.losses,
    required this.isBot,
    required this.lastPlayedIso,
  });

  int get totalGames => wins + losses;

  double get winRate => totalGames == 0 ? 0.0 : wins / totalGames;

  Map<String, dynamic> toJson() => {
    'name': name,
    'wins': wins,
    'losses': losses,
    'isBot': isBot,
    'lastPlayedIso': lastPlayedIso,
  };

  factory OpponentRecord.fromJson(Map<String, dynamic> json) {
    return OpponentRecord(
      name: (json['name'] as String?) ?? 'Opponent',
      wins: (json['wins'] as int?) ?? 0,
      losses: (json['losses'] as int?) ?? 0,
      isBot: (json['isBot'] as bool?) ?? false,
      lastPlayedIso: (json['lastPlayedIso'] as String?) ?? '',
    );
  }
}

/// Lightweight username-only win/loss tracker stored locally per device.
/// No passwords, emails, or external database required.
class MatchHistoryStore {
  static const String _storageKey = 'ludo.matchHistory.v1';

  static String _normalizeKey(String raw) {
    final trimmed = raw.trim().toLowerCase();
    return trimmed.isEmpty ? 'player' : trimmed;
  }

  static Map<String, Map<String, OpponentRecord>> _loadAll() {
    final String? raw = LocalPrefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return {};
      final result = <String, Map<String, OpponentRecord>>{};
      for (final userEntry in decoded.entries) {
        final opponentsMap = userEntry.value;
        if (opponentsMap is! Map<String, dynamic>) continue;
        final parsed = <String, OpponentRecord>{};
        for (final oppEntry in opponentsMap.entries) {
          if (oppEntry.value is Map<String, dynamic>) {
            parsed[oppEntry.key] = OpponentRecord.fromJson(
              oppEntry.value as Map<String, dynamic>,
            );
          }
        }
        result[userEntry.key] = parsed;
      }
      return result;
    } catch (_) {
      return {};
    }
  }

  static void _saveAll(Map<String, Map<String, OpponentRecord>> all) {
    final encoded = <String, dynamic>{};
    for (final userEntry in all.entries) {
      encoded[userEntry.key] = {
        for (final oppEntry in userEntry.value.entries)
          oppEntry.key: oppEntry.value.toJson(),
      };
    }
    LocalPrefs.setString(_storageKey, jsonEncode(encoded));
  }

  static void recordMatch({
    required String username,
    required String opponentName,
    required bool won,
    required bool isBot,
  }) {
    final String cleanOpponent = opponentName.trim();
    if (cleanOpponent.isEmpty) return;

    final String userKey = _normalizeKey(username);
    final String oppKey = _normalizeKey(cleanOpponent);
    final all = _loadAll();
    final userRecords = all.putIfAbsent(userKey, () => {});
    final existing = userRecords[oppKey];

    userRecords[oppKey] = OpponentRecord(
      name: cleanOpponent,
      wins: (existing?.wins ?? 0) + (won ? 1 : 0),
      losses: (existing?.losses ?? 0) + (won ? 0 : 1),
      isBot: isBot,
      lastPlayedIso: DateTime.now().toUtc().toIso8601String(),
    );

    _saveAll(all);
  }

  static List<OpponentRecord> recordsFor(String username) {
    final String userKey = _normalizeKey(username);
    final all = _loadAll();
    final list = (all[userKey]?.values ?? const <OpponentRecord>[]).toList();
    list.sort((a, b) {
      final byGames = b.totalGames.compareTo(a.totalGames);
      if (byGames != 0) return byGames;
      return b.wins.compareTo(a.wins);
    });
    return list;
  }

  static ({int wins, int losses}) totalsFor(String username) {
    int wins = 0;
    int losses = 0;
    for (final rec in recordsFor(username)) {
      wins += rec.wins;
      losses += rec.losses;
    }
    return (wins: wins, losses: losses);
  }

  static void clearFor(String username) {
    final String userKey = _normalizeKey(username);
    final all = _loadAll();
    all.remove(userKey);
    _saveAll(all);
  }
}
