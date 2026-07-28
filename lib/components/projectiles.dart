import 'dart:math';

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../zombie_game.dart';
import '../pixel_art.dart';
import 'hit.dart';
import 'monster.dart';
import 'player.dart';

/// 무한 맵: 플레이어에서 충분히 멀어진 투사체는 정리한다.
bool offscreen(Vector2 p, ZombieGame game, [double m = 0]) =>
    p.distanceToSquared(game.player.position) > (1100 + m) * (1100 + m);

/// 마법봉 탄환 — 최근접 조준 dynamic. 관통은 진화(천 개의 칼날)에서.
class MagicBolt extends PositionComponent
    with HasGameReference<ZombieGame>, CollisionCallbacks {
  MagicBolt({
    required Vector2 position,
    required this.direction,
    required this.spec,
    this.speed = 420,
    double scale = 1,
  })  : _scale = scale,
        super(
            position: position,
            size: Vector2.all(12 * scale),
            anchor: Anchor.center,
            priority: 8) {
    angle = atan2(direction.y, direction.x) + pi / 2;
  }

  final Vector2 direction;
  final HitSpec spec;
  final double speed;
  final double _scale;
  final _hit = <Monster>{};
  double _life = 1.5;

  @override
  Future<void> onLoad() async {
    _life = 1.5 * game.stats.duration;
    add(CircleHitbox(
        radius: 5 * _scale, anchor: Anchor.center, position: size / 2));
  }

  @override
  void update(double dt) {
    super.update(dt);
    position += direction * speed * dt;
    _life -= dt;
    if (_life <= 0 || offscreen(position, game)) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    canvas.save();
    canvas.translate(size.x / 2, size.y / 2);
    boltSprite.render(canvas, 3 * _scale);
    canvas.restore();
  }

  @override
  void onCollisionStart(
      Set<Vector2> intersectionPoints, PositionComponent other) {
    super.onCollisionStart(intersectionPoints, other);
    if (other is Monster && !_hit.contains(other)) {
      _hit.add(other);
      applyHit(game, other, spec, position);
      if (!spec.pierce) removeFromParent();
    }
  }
}

/// 화염봉 화염구 — 무작위 몹을 향해 비행하는 dynamic.
/// 비진화는 명중 시 소멸, 지옥불(진화)은 전부 관통.
class Fireball extends PositionComponent
    with HasGameReference<ZombieGame>, CollisionCallbacks {
  Fireball({
    required Vector2 position,
    required this.direction,
    required this.spec,
    double scale = 1,
  })  : _scale = scale,
        super(
            position: position,
            size: Vector2.all(22 * scale),
            anchor: Anchor.center,
            priority: 8);

  final Vector2 direction;
  final HitSpec spec;
  final double _scale;
  static const double baseSpeed = 220;
  final _hit = <Monster>{};
  double _spin = 0;
  double _life = 5.0;

  @override
  Future<void> onLoad() async {
    _life = 5.0 * game.stats.duration;
    add(CircleHitbox(
        radius: 9 * _scale, anchor: Anchor.center, position: size / 2));
  }

  @override
  void update(double dt) {
    super.update(dt);
    position += direction * baseSpeed * game.stats.projSpeed * dt;
    _spin += dt * 8;
    _life -= dt;
    if (_life <= 0 || offscreen(position, game, 160)) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    canvas.save();
    canvas.translate(size.x / 2, size.y / 2);
    canvas.rotate(_spin);
    fireballSprite.render(canvas, 4.4 * _scale);
    canvas.restore();
  }

  @override
  void onCollisionStart(
      Set<Vector2> intersectionPoints, PositionComponent other) {
    super.onCollisionStart(intersectionPoints, other);
    if (other is Monster && !_hit.contains(other)) {
      _hit.add(other);
      applyHit(game, other, spec, position);
      if (!spec.pierce) removeFromParent();
    }
  }
}

/// 도끼 — 포물선 회전 투척, 닿는 모든 적 관통.
/// 죽음의 나선(진화)은 8방향 직선 모드([fixedDir])로 발사된다.
class AxeProjectile extends PositionComponent
    with HasGameReference<ZombieGame>, CollisionCallbacks {
  AxeProjectile({
    required Vector2 position,
    required this.velocity,
    required this.spec,
    this.fixedDir,
    double scale = 1,
  })  : _scale = scale,
        super(
            position: position,
            size: Vector2.all(20 * scale),
            anchor: Anchor.center,
            priority: 8);

  final Vector2 velocity;
  final HitSpec spec;
  final Vector2? fixedDir; // 진화: 중력 없는 8방향 직선
  final double _scale;
  static const double gravity = 320;
  double _spin = 0;
  double _life = 0;
  late double _maxLife;
  final _hit = <Monster>{};

  @override
  Future<void> onLoad() async {
    _maxLife = 3.0 * game.stats.duration;
    add(CircleHitbox(
        radius: 8 * _scale, anchor: Anchor.center, position: size / 2));
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (fixedDir == null) velocity.y += gravity * dt;
    position += velocity * dt;
    _spin += dt * 14;
    _life += dt;
    if (_life > _maxLife || offscreen(position, game, 140)) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    canvas.save();
    canvas.translate(size.x / 2, size.y / 2);
    canvas.rotate(_spin);
    axeSprite.render(canvas, 3 * _scale);
    canvas.restore();
  }

  @override
  void onCollisionStart(
      Set<Vector2> intersectionPoints, PositionComponent other) {
    super.onCollisionStart(intersectionPoints, other);
    if (other is Monster && !_hit.contains(other)) {
      _hit.add(other);
      applyHit(game, other, spec, position);
    }
  }
}

/// 적 산성탄 — 플레이어 접촉 시 피해 (기존 웨이브 데이터 그대로)
class AcidShot extends PositionComponent
    with HasGameReference<ZombieGame>, CollisionCallbacks {
  AcidShot({
    required Vector2 position,
    required this.direction,
    required this.damage,
  }) : super(
            position: position,
            size: Vector2.all(12),
            anchor: Anchor.center,
            priority: 7);

  final Vector2 direction;
  final double damage;
  static const double speed = 220;

  @override
  Future<void> onLoad() async {
    add(CircleHitbox(radius: 5, anchor: Anchor.center, position: size / 2));
  }

  @override
  void update(double dt) {
    super.update(dt);
    position += direction * speed * dt;
    if (offscreen(position, game)) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    canvas.save();
    canvas.translate(size.x / 2, size.y / 2);
    acidSprite.render(canvas, 4);
    canvas.restore();
  }

  @override
  void onCollisionStart(
      Set<Vector2> intersectionPoints, PositionComponent other) {
    super.onCollisionStart(intersectionPoints, other);
    if (other is Player) {
      game.damagePlayer(damage);
      removeFromParent();
    }
  }
}
