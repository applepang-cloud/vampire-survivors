import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../zombie_game.dart';
import '../pixel_art.dart';

enum GemKind { small, mid, big }

/// 보석 경험치 (VS 몹 경험치 스케일: 10~60)
int gemXp(GemKind k) => switch (k) {
      GemKind.small => 10,
      GemKind.mid => 20,
      GemKind.big => 60,
    };

PixelSprite _gemSprite(GemKind k) => switch (k) {
      GemKind.small => gemSmall,
      GemKind.mid => gemMid,
      GemKind.big => gemBig,
    };

/// 경험치 보석 — 획득 반경(자석 스탯) 안에 들면 끌려와 흡수된다.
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
      _drift += dt * 600;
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

/// 보물상자 — 엘리트가 떨어뜨리며, 열면 무기 진화/골드 (VS 진화 시스템)
class TreasureChest extends PositionComponent
    with HasGameReference<ZombieGame> {
  TreasureChest({required Vector2 position})
      : super(
            position: position,
            size: Vector2.all(30),
            anchor: Anchor.center,
            priority: 8);

  double _bob = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _bob += dt * 4;
    if (game.player.position.distanceTo(position) <= 24) {
      removeFromParent();
      game.openChest();
    }
  }

  @override
  void render(Canvas canvas) {
    final bob = sin(_bob) * 2;
    canvas.save();
    canvas.translate(size.x / 2, size.y / 2 + bob);
    // 몸통
    canvas.drawRect(const Rect.fromLTWH(-13, -9, 26, 18),
        Paint()..color = const Color(0xFF6D4C41));
    canvas.drawRect(
        const Rect.fromLTWH(-13, -9, 26, 18),
        Paint()
          ..color = const Color(0xFF3E2723)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    // 금장식 밴드 + 자물쇠
    canvas.drawRect(const Rect.fromLTWH(-13, -2, 26, 4),
        Paint()..color = const Color(0xFFFFC400));
    canvas.drawRect(const Rect.fromLTWH(-3, -4, 6, 8),
        Paint()..color = const Color(0xFFFFD54F));
    canvas.restore();
  }
}

/// 금화 — 획득 반경 안에 들면 끌려온다 (기록용 골드)
class GoldCoin extends PositionComponent with HasGameReference<ZombieGame> {
  GoldCoin({required Vector2 position, this.value = 1})
      : super(
            position: position,
            size: Vector2.all(12),
            anchor: Anchor.center,
            priority: 6);

  final int value;
  bool _magnet = false;

  @override
  void update(double dt) {
    super.update(dt);
    final d = game.player.position.distanceTo(position);
    if (d <= 14) {
      game.gainGold(value);
      removeFromParent();
      return;
    }
    if (d < game.player.pickupRadius) _magnet = true;
    if (_magnet && d > 1) {
      final dir = (game.player.position - position)..normalize();
      position += dir * 340 * dt;
    }
  }

  @override
  void render(Canvas canvas) {
    final c = (size / 2).toOffset();
    canvas.drawCircle(c, 5, Paint()..color = const Color(0xFFFFC400));
    canvas.drawCircle(
        c,
        5,
        Paint()
          ..color = const Color(0xFFFF8F00)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6);
  }
}
