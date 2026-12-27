import 'package:material_ui/material_ui.dart';
import 'screens/game_screen.dart';
import 'widgets/cinematic_intro_overlay.dart';

void main() {
  runApp(const LudoApp());
}

class LudoApp extends StatefulWidget {
  const LudoApp({super.key});

  @override
  State<LudoApp> createState() => _LudoAppState();
}

class _LudoAppState extends State<LudoApp> {
  bool _showIntro = true;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Ludo Game',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: Stack(
        fit: StackFit.expand,
        children: [
          const GameScreen(),
          if (_showIntro)
            CinematicIntroOverlay(
              onComplete: () {
                if (mounted) {
                  setState(() => _showIntro = false);
                }
              },
            ),
        ],
      ),
    );
  }
}
