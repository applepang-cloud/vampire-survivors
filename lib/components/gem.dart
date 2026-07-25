import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../zombie_game.dart';
import '../pixel_art.dart';

enum GemKind { small, mid, big }

int gemXp(GemKind k) => switch (k) {
      GemKind.small => 1,
      GemKind.mid => 3,
      GemKind.big => 10,
    };

PixelSprite _gemSprite(GemKind k) => switch (k) {
      GemKind.small => gemSmall,
      GemKind.mid => gemMid,
      GemKind.big => gemBig,
    };

/// XP gem dropped by monsters. Drifts toward the player once within pickup
/// range (the "magnet" effect), then grants experience on contact.
class Gem extends PositionComponent with HasGameReference<ZombieGame> {
  Gem({required Vector2 position, required this.kind})
      : super(
          position: position,
          size: Vector2.all(16),
          anchor: Anchor.center,
          priority: 2,
        );

  final GemKind kind;
  late final PixelSprite _sprite = _gemSprite(kind);
  double _drift = 30;

  @override
  void update(double dt) {
    super.update(dt);
    final player = game.player;
    final to = player.position - position;
    final dist = to.length;
    if (dist <= 16) {
      game.collectGem(this);
      removeFromParent();
      return;
    }
    if (dist <= player.pickupRadius) {
      _drift += dt * 600; // accelerate toward the player
      position += to.normalized() * _drift.clamp(0, 520) * dt;
    }
  }

  @override
  void render(Canvas canvas) {
    canvas.save();
    canvas.translate(size.x / 2, size.y / 2);
    _sprite.render(canvas, 2.4);
    canvas.restore();
  }
}
