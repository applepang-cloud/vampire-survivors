import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import 'zombie_game.dart';
import 'ui/overlays.dart';

void main() {
  runApp(const GameApp());
}

class GameApp extends StatelessWidget {
  const GameApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Vampire Survivors',
      home: Scaffold(
        backgroundColor: const Color(0xFF0d1117),
        body: GameWidget<ZombieGame>.controlled(
          gameFactory: ZombieGame.new,
          overlayBuilderMap: {
            'start': (context, game) => StartOverlay(game: game),
            'select': (context, game) => SelectOverlay(game: game),
            'story': (context, game) => StoryOverlay(game: game),
            'hud': (context, game) => Hud(game: game),
            'levelup': (context, game) => LevelUpOverlay(game: game),
            'chest': (context, game) => ChestOverlay(game: game),
            'pause': (context, game) => PauseOverlay(game: game),
            'clear': (context, game) => ClearOverlay(game: game),
            'gameover': (context, game) => GameOverOverlay(game: game),
            'victory': (context, game) => VictoryOverlay(game: game),
          },
          initialActiveOverlays: const ['start'],
        ),
      ),
    );
  }
}
