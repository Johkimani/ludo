import 'models.dart';

class BoardMath {
  static const List<(int, int)> outerTrack = [
    (6, 1),  // 0: Red start tile
    (6, 2),  // 1
    (6, 3),  // 2
    (6, 4),  // 3
    (6, 5),  // 4
    (5, 6),  // 5
    (4, 6),  // 6
    (3, 6),  // 7
    (2, 6),  // 8: Safe star
    (1, 6),  // 9
    (0, 6),  // 10
    (0, 7),  // 11
    (0, 8),  // 12
    (1, 8),  // 13: Green start tile
    (2, 8),  // 14
    (3, 8),  // 15
    (4, 8),  // 16
    (5, 8),  // 17
    (6, 9),  // 18
    (6, 10), // 19
    (6, 11), // 20
    (6, 12), // 21: Safe star
    (6, 13), // 22
    (6, 14), // 23
    (7, 14), // 24
    (8, 14), // 25
    (8, 13), // 26: Yellow start tile
    (8, 12), // 27
    (8, 11), // 28
    (8, 10), // 29
    (8, 9),  // 30
    (9, 8),  // 31
    (10, 8), // 32
    (11, 8), // 33
    (12, 8), // 34: Safe star
    (13, 8), // 35
    (14, 8), // 36
    (14, 7), // 37
    (14, 6), // 38
    (13, 6), // 39: Blue start tile
    (12, 6), // 40
    (11, 6), // 41
    (10, 6), // 42
    (9, 6),  // 43
    (8, 5),  // 44
    (8, 4),  // 45
    (8, 3),  // 46
    (8, 2),  // 47: Safe star
    (8, 1),  // 48
    (8, 0),  // 49
    (7, 0),  // 50
    (6, 0),  // 51
  ];

  static const Set<int> _safeOuterTrackIndices = {
    0,
    8,
    13,
    21,
    26,
    34,
    39,
    47,
  };

  static bool isSafeOuterTrackIndex(int trackIndex) {
    return _safeOuterTrackIndices.contains(trackIndex);
  }

  static int startOffsetFor(LudoColor color) {
    switch (color) {
      case LudoColor.red:
        return 0;
      case LudoColor.green:
        return 13;
      case LudoColor.yellow:
        return 26;
      case LudoColor.blue:
        return 39;
    }
  }

  static List<(int, int)> homeStretchFor(LudoColor color) {
    switch (color) {
      case LudoColor.red:
        return const [(7, 1), (7, 2), (7, 3), (7, 4), (7, 5)];
      case LudoColor.green:
        return const [(1, 7), (2, 7), (3, 7), (4, 7), (5, 7)];
      case LudoColor.yellow:
        return const [(7, 13), (7, 12), (7, 11), (7, 10), (7, 9)];
      case LudoColor.blue:
        return const [(13, 7), (12, 7), (11, 7), (10, 7), (9, 7)];
    }
  }

  static (int, int) finishCellFor(LudoColor color) {
    switch (color) {
      case LudoColor.red:
        return (7, 6);
      case LudoColor.green:
        return (6, 7);
      case LudoColor.yellow:
        return (7, 8);
      case LudoColor.blue:
        return (8, 7);
    }
  }

  static int? outerTrackIndexForToken(TokenState token) {
    if (token.isInYard || token.stepIndex > 50 || token.isFinished) {
      return null;
    }
    return (startOffsetFor(token.color) + token.stepIndex) % outerTrack.length;
  }

  static bool canTokenBeCaptured(TokenState token) {
    if (token.isInYard || token.isFinished || token.stepIndex > 50) {
      return false;
    }
    final int? trackIndex = outerTrackIndexForToken(token);
    if (trackIndex == null) return false;
    return !isSafeOuterTrackIndex(trackIndex);
  }

  static (int, int) gridPositionForToken(TokenState token) {
    if (token.isFinished) {
      return finishCellFor(token.color);
    }
    if (token.stepIndex > 50) {
      final int stretchIndex = (token.stepIndex - 51).clamp(0, 4);
      return homeStretchFor(token.color)[stretchIndex];
    }
    final int trackIndex =
        (startOffsetFor(token.color) + token.stepIndex) % outerTrack.length;
    return outerTrack[trackIndex];
  }
}
