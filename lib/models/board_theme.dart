import 'package:material_ui/material_ui.dart';

enum BoardTheme {
  classic,
  dragonFlame,
  flame,
  weather,
  space;

  String get displayName {
    switch (this) {
      case BoardTheme.classic:
        return 'Classic';
      case BoardTheme.dragonFlame:
        return 'Dragon Flame';
      case BoardTheme.flame:
        return 'Flame';
      case BoardTheme.weather:
        return 'Weather';
      case BoardTheme.space:
        return 'Space';
    }
  }

  String get tagline {
    switch (this) {
      case BoardTheme.classic:
        return 'The familiar tabletop';
      case BoardTheme.dragonFlame:
        return 'Elemental flame and frost';
      case BoardTheme.flame:
        return 'Jungle, earth, and water';
      case BoardTheme.weather:
        return 'Sunshine, storm, and sea';
      case BoardTheme.space:
        return 'A cosmic board among the stars';
    }
  }

  String? get artAssetPath {
    switch (this) {
      case BoardTheme.classic:
        return null;
      case BoardTheme.dragonFlame:
        return 'assets/boards/dragon_flame.png';
      case BoardTheme.flame:
        return 'assets/boards/flame.png';
      case BoardTheme.weather:
        return 'assets/boards/weather.png';
      case BoardTheme.space:
        return 'assets/boards/space.png';
    }
  }

  Color get trackColor {
    switch (this) {
      case BoardTheme.classic:
        return const Color(0xFFFAFAFA);
      case BoardTheme.dragonFlame:
        return const Color(0xFF332B29);
      case BoardTheme.flame:
        return const Color(0xFFE9E2C8);
      case BoardTheme.weather:
        return const Color(0xFFFFF8E8);
      case BoardTheme.space:
        return const Color(0xFF101A3A);
    }
  }

  Color get gridColor {
    switch (this) {
      case BoardTheme.classic:
        return Colors.black26;
      case BoardTheme.dragonFlame:
        return const Color(0xFFFFB74D).withValues(alpha: 0.62);
      case BoardTheme.flame:
        return const Color(0xFF536B42).withValues(alpha: 0.55);
      case BoardTheme.weather:
        return const Color(0xFF82766C).withValues(alpha: 0.48);
      case BoardTheme.space:
        return const Color(0xFF8DA8FF).withValues(alpha: 0.52);
    }
  }

  Color get frameColor {
    switch (this) {
      case BoardTheme.classic:
        return const Color(0xFF1E293B);
      case BoardTheme.dragonFlame:
        return const Color(0xFF3A211B);
      case BoardTheme.flame:
        return const Color(0xFF253C2A);
      case BoardTheme.weather:
        return const Color(0xFF364B62);
      case BoardTheme.space:
        return const Color(0xFF11152E);
    }
  }

  Color get centerColor {
    switch (this) {
      case BoardTheme.classic:
        return const Color(0xFF263238);
      case BoardTheme.dragonFlame:
        return const Color(0xFF2A201E);
      case BoardTheme.flame:
        return const Color(0xFF40523D);
      case BoardTheme.weather:
        return const Color(0xFF435A68);
      case BoardTheme.space:
        return const Color(0xFF151B45);
    }
  }

  Color get yardCardColor {
    switch (this) {
      case BoardTheme.classic:
        return Colors.white;
      case BoardTheme.dragonFlame:
        return const Color(0xFF251D1B);
      case BoardTheme.flame:
        return const Color(0xFFF0EBCF);
      case BoardTheme.weather:
        return const Color(0xFFFFF9EA);
      case BoardTheme.space:
        return const Color(0xFF172149);
    }
  }

  Color get safeMarkColor {
    switch (this) {
      case BoardTheme.classic:
        return Colors.black45;
      case BoardTheme.dragonFlame:
        return const Color(0xFFFFD180);
      case BoardTheme.flame:
        return const Color(0xFF50744A);
      case BoardTheme.weather:
        return const Color(0xFF527B9B);
      case BoardTheme.space:
        return const Color(0xFFFFD166);
    }
  }

  IconData get safeMarkIcon {
    switch (this) {
      case BoardTheme.classic:
        return Icons.star_rounded;
      case BoardTheme.dragonFlame:
        return Icons.local_fire_department_rounded;
      case BoardTheme.flame:
        return Icons.eco_rounded;
      case BoardTheme.weather:
        return Icons.wb_sunny_rounded;
      case BoardTheme.space:
        return Icons.auto_awesome_rounded;
    }
  }

  IconData get yardMotifIcon {
    switch (this) {
      case BoardTheme.classic:
        return Icons.stars_rounded;
      case BoardTheme.dragonFlame:
        return Icons.local_fire_department_rounded;
      case BoardTheme.flame:
        return Icons.park_rounded;
      case BoardTheme.weather:
        return Icons.thunderstorm_rounded;
      case BoardTheme.space:
        return Icons.public_rounded;
    }
  }

  /// Blend the standard team color into the selected world's environment.
  Color laneColor(Color teamColor) {
    if (this == BoardTheme.classic) return teamColor;
    final Color blendTo = switch (this) {
      BoardTheme.classic => Colors.white,
      BoardTheme.dragonFlame => const Color(0xFF3B2119),
      BoardTheme.flame => const Color(0xFFD8D6A9),
      BoardTheme.weather => const Color(0xFFFFF4D6),
      BoardTheme.space => const Color(0xFF111B47),
    };
    final double amount = switch (this) {
      BoardTheme.classic => 0.0,
      BoardTheme.dragonFlame => 0.30,
      BoardTheme.flame => 0.28,
      BoardTheme.weather => 0.30,
      BoardTheme.space => 0.27,
    };
    return Color.lerp(teamColor, blendTo, amount)!;
  }

  Color yardColor(Color teamColor) {
    if (this == BoardTheme.classic) return teamColor;
    final Color blendTo = switch (this) {
      BoardTheme.classic => Colors.white,
      BoardTheme.dragonFlame => const Color(0xFF1C1716),
      BoardTheme.flame => const Color(0xFF263C27),
      BoardTheme.weather => const Color(0xFFEDF4E8),
      BoardTheme.space => const Color(0xFF101832),
    };
    return Color.lerp(teamColor, blendTo, 0.23)!;
  }

  List<Color> yardGradient(Color teamColor) {
    final Color base = yardColor(teamColor);
    if (this == BoardTheme.classic) return [base, base];
    return [Color.lerp(base, Colors.white, 0.12)!, base];
  }
}
