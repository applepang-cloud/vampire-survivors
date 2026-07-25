import 'dart:math';

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../zombie_game.dart';
import '../pixel_art.dart';
import 'player.dart';
import 'gem.dart';
import 'effects.dart';
import 'projectiles.dart';

enum MonsterType { grunt, runner, brute, spitter, boss }

class Monster extends PositionComponent
    with HasGameReference<ZombieGame>, CollisionCallbacks {
  Monster({
    required Vector2 position,
    required this.type,
    required this.maxHp,
    required this.speed,
    required this.contactDamage,
    required this.gemKind,
    this.gemCount = 1,
  })  : hp = maxHp,
        super(position: position, anchor: Anchor.center, priority: 5) {
    final cfg = _config(type);
    _sprite = cfg.sprite;
    _pixel = cfg.pixel;
    radius = cfg.radius;
    size = Vector2.all(radius * 2);
  }

  final MonsterType type;
  double hp;
  final double maxHp;
  final double speed;
  final double contactDamage;
  final GemKind gemKind;
  final int gemCount;

  late final PixelSprite _sprite;
  late final double _pixel;
  late double radius;

  double _hitFlash = 0;
  double _attackTimer = 0;
  double _shootTimer = 1.2;
  final Vector2 _knock = Vector2.zero();

  bool get isRanged => type == MonsterType.spitter || type == MonsterType.boss;
  bool get showHpBar => type == MonsterType.brute || type == MonsterType.boss;

  @override
  Future<void> onLoad() async {
    add(CircleHitbox(
        radius: radius * 0.85, anchor: Anchor.center, position: size / 2)
      ..collisionType = CollisionType.passive);
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_attackTimer > 0) _attackTimer -= dt;
    if (_hitFlash > 0) _hitFlash -= dt;

    final to = game.player.position - position;
    final dist = to.length;

    // knockback decay
    if (!_knock.isZero()) {
      position += _knock * dt;
      _knock.scale(max(0, 1 - dt * 8));
      if (_knock.length < 2) _knock.setZero();
    }

    final keepRange = type == MonsterType.spitter ? 170.0 : 0.0;
    if (dist > keepRange && dist > 0.001) {
      position += to.normalized() * speed * dt;
    }

    if (isRanged) {
      _shootTimer -= dt;
      final fireRange = type == MonsterType.boss ? 9999.0 : 280.0;
      if (_shootTimer <= 0 && dist <= fireRange) {
        _shootTimer = type == MonsterType.boss ? 1.5 : 2.2;
        _fire(to.normalized());
      }
    }
  }

  void _fire(Vector2 dir) {
    if (type == MonsterType.boss) {
      for (var i = -2; i <= 2; i++) {
        final a = atan2(dir.y, dir.x) + i * 0.22;
        game.add(AcidShot(
            position: position.clone(),
            direction: Vector2(cos(a), sin(a)),
            damage: 14));
      }
    } else {
      game.add(
          AcidShot(position: position.clone(), direction: dir, damage: 9));
    }
  }

  void takeDamage(double amount, {Vector2? knockFrom}) {
    final dmg = amount.round();
    hp -= amount;
    _hitFlash = 0.08;
    game.add(FloatingText(
        position: Vector2(position.x, position.y - radius - 4),
        text: '$dmg',
        color: const Color(0xFFFFF176)));
    if (knockFrom != null && type != MonsterType.boss) {
      final push = position - knockFrom;
      if (!push.isZero()) {
        _knock.setFrom(push.normalized() * (type == MonsterType.brute ? 40 : 90));
      }
    }
    if (hp <= 0) _die();
  }

  void _die() {
    for (var i = 0; i < gemCount; i++) {
      final jitter = Vector2((game.rng.nextDouble() - 0.5) * 18,
          (game.rng.nextDouble() - 0.5) * 18);
      game.spawnGem(position + jitter, gemKind);
    }
    game.onMonsterKilled(this);
    game.add(DeathBurst(
        position: position.clone(),
        color: type == MonsterType.boss
            ? const Color(0xFFFF8A80)
            : const Color(0xFFAED581)));
    removeFromParent();
  }

  @override
  void onCollision(
      Set<Vector2> intersectionPoints, PositionComponent other) {
    super.onCollision(intersectionPoints, other);
    if (other is Player && _attackTimer <= 0) {
      _attackTimer = 0.6;
      game.damagePlayer(contactDamage.round());
    }
  }

  @override
  void render(Canvas canvas) {
    canvas.save();
    canvas.translate(size.x / 2, size.y / 2);
    _sprite.render(canvas, _pixel);
    if (_hitFlash > 0) {
      _sprite.render(canvas, _pixel, tint: const Color(0xCCFFFFFF));
    }
    canvas.restore();

    if (showHpBar && hp < maxHp) {
      final w = radius * 2;
      final y = -2.0;
      canvas.drawRect(Rect.fromLTWH(size.x / 2 - w / 2, y, w, 4),
          Paint()..color = const Color(0xCC000000));
      canvas.drawRect(
          Rect.fromLTWH(size.x / 2 - w / 2, y, w * (hp / maxHp).clamp(0, 1), 4),
          Paint()..color = const Color(0xFFE53935));
    }
  }
}

class _Cfg {
  const _Cfg(this.sprite, this.pixel, this.radius);
  final PixelSprite sprite;
  final double pixel;
  final double radius;
}

_Cfg _config(MonsterType t) => switch (t) {
      MonsterType.grunt => _Cfg(zombieSprite, 2.4, 13),
      MonsterType.runner => _Cfg(runnerSprite, 2.0, 10),
      MonsterType.brute => _Cfg(bruteSprite, 4.4, 24),
      MonsterType.spitter => _Cfg(spitterSprite, 2.8, 14),
      MonsterType.boss => _Cfg(bossSprite, 7.0, 46),
    };
