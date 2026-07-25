import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../zombie_game.dart';

/// Subtle grid floor drawn behind everything.
class GridBackground extends Component with HasGameReference<ZombieGame> {
  GridBackground() : super(priority: -10);

  static const double cell = 40;

  final _line = Paint()
    ..color = const Color(0xFF1e2530)
    ..strokeWidth = 1;

  @override
  void render(Canvas canvas) {
    final s = game.size;
    for (double x = 0; x <= s.x; x += cell) {
      canvas.drawLine(Offset(x, 0), Offset(x, s.y), _line);
    }
    for (double y = 0; y <= s.y; y += cell) {
      canvas.drawLine(Offset(0, y), Offset(s.x, y), _line);
    }
  }
}
