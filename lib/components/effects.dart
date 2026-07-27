import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../zombie_game.dart';

/// Quick expanding ring shown when a monster dies.
class DeathBurst extends PositionComponent {
  DeathBurst({required Vector2 position, this.color = const Color(0xFFAED581)})
      : super(position: position, anchor: Anchor.center, priority: 4);

  final Color color;
  double _t = 0;
  static const double _life = 0.28;

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    if (_t >= _life) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final p = (_t / _life).clamp(0.0, 1.0);
    canvas.drawCircle(
        Offset.zero,
        6 + p * 22,
        Paint()
          ..color = color.withValues(alpha: 1 - p)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
  }
}

/// Rising, fading damage number above a monster.
/// 치명타는 노란색 + 큰 글씨 (VS 규칙).
class FloatingText extends PositionComponent {
  FloatingText({
    required Vector2 position,
    required this.text,
    this.color = const Color(0xFFFFFFFF),
    this.fontSize = 14,
    bool crit = false,
  }) : super(position: position, priority: 20) {
    if (crit) {
      color = const Color(0xFFFFD54F);
      fontSize = 21;
    }
  }

  final String text;
  Color color;
  double fontSize;
  double _t = 0;
  static const double _life = 0.55;

  @override
  void update(double dt) {
    super.update(dt);
    position.y -= 34 * dt;
    _t += dt;
    if (_t >= _life) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final alpha = (1 - _t / _life).clamp(0.0, 1.0);
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color.withValues(alpha: alpha),
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          shadows: [
            Shadow(
                color: const Color(0xFF000000).withValues(alpha: alpha * 0.8),
                blurRadius: 2)
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(-tp.width / 2, 0));
  }
}

/// A lightning strike line that jumps between several points.
class LightningBolt extends PositionComponent
    with HasGameReference<ZombieGame> {
  LightningBolt({
    required this.origin,
    required this.targets,
    required this.damage,
  }) : super(priority: 7);

  final Vector2 origin;
  final List<Vector2> targets;
  final double damage;
  double _t = 0;
  static const double _life = 0.18;

  @override
  void render(Canvas canvas) {
    final paint = Paint()
      ..color = const Color(0xFFB388FF)
          .withValues(alpha: (1 - _t / _life).clamp(0.0, 1.0))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    var from = origin;
    final rnd = Random(targets.length + 1);
    for (final t in targets) {
      final path = Path()..moveTo(from.x, from.y);
      const segs = 5;
      for (var i = 1; i < segs; i++) {
        final f = i / segs;
        final p = from + (t - from) * f;
        final off = (rnd.nextDouble() - 0.5) * 16;
        path.lineTo(p.x + off, p.y - off);
      }
      path.lineTo(t.x, t.y);
      canvas.drawPath(path, paint);
      from = t;
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    if (_t >= _life) removeFromParent();
  }
}
