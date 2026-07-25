import 'dart:math';

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../zombie_game.dart';
import '../pixel_art.dart';
import 'monster.dart';
import 'player.dart';

bool offscreen(Vector2 p, ZombieGame game, [double m = 80]) =>
    p.x < -m || p.y < -m || p.x > game.size.x + m || p.y > game.size.y + m;

/// MagicWand bolt — flies straight toward where the target was, single hit.
class MagicBolt extends PositionComponent
    with HasGameReference<ZombieGame>, CollisionCallbacks {
  MagicBolt({
    required Vector2 position,
    required this.direction,
    required this.damage,
  }) : super(
            position: position,
            size: Vector2.all(12),
            anchor: Anchor.center,
            priority: 8) {
    angle = atan2(direction.y, direction.x) + pi / 2;
  }

  final Vector2 direction;
  final double damage;
  static const double speed = 420;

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
    boltSprite.render(canvas, 3);
    canvas.restore();
  }

  @override
  void onCollisionStart(
      Set<Vector2> intersectionPoints, PositionComponent other) {
    super.onCollisionStart(intersectionPoints, other);
    if (other is Monster) {
      other.takeDamage(damage, knockFrom: position);
      removeFromParent();
    }
  }
}

/// FireWand fireball — larger, pierces a few enemies.
class Fireball extends PositionComponent
    with HasGameReference<ZombieGame>, CollisionCallbacks {
  Fireball({
    required Vector2 position,
    required this.direction,
    required this.damage,
    this.pierce = 3,
  }) : super(
            position: position,
            size: Vector2.all(22),
            anchor: Anchor.center,
            priority: 8);

  final Vector2 direction;
  final double damage;
  int pierce;
  static const double speed = 260;
  final _hit = <Monster>{};
  double _spin = 0;

  @override
  Future<void> onLoad() async {
    add(CircleHitbox(radius: 9, anchor: Anchor.center, position: size / 2));
  }

  @override
  void update(double dt) {
    super.update(dt);
    position += direction * speed * dt;
    _spin += dt * 8;
    if (offscreen(position, game)) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    canvas.save();
    canvas.translate(size.x / 2, size.y / 2);
    canvas.rotate(_spin);
    fireballSprite.render(canvas, 4.4);
    canvas.restore();
  }

  @override
  void onCollisionStart(
      Set<Vector2> intersectionPoints, PositionComponent other) {
    super.onCollisionStart(intersectionPoints, other);
    if (other is Monster && !_hit.contains(other)) {
      _hit.add(other);
      other.takeDamage(damage, knockFrom: position);
      if (pierce <= 0) {
        removeFromParent();
      } else {
        pierce--;
      }
    }
  }
}

/// Axe — thrown in a parabolic arc, spinning, pierces everything it touches.
class AxeProjectile extends PositionComponent
    with HasGameReference<ZombieGame>, CollisionCallbacks {
  AxeProjectile({
    required Vector2 position,
    required this.velocity,
    required this.damage,
  }) : super(
            position: position,
            size: Vector2.all(20),
            anchor: Anchor.center,
            priority: 8);

  final Vector2 velocity;
  final double damage;
  static const double gravity = 320;
  double _spin = 0;
  double _life = 0;
  final _hit = <Monster>{};

  @override
  Future<void> onLoad() async {
    add(CircleHitbox(radius: 8, anchor: Anchor.center, position: size / 2));
  }

  @override
  void update(double dt) {
    super.update(dt);
    velocity.y += gravity * dt;
    position += velocity * dt;
    _spin += dt * 14;
    _life += dt;
    if (_life > 3 || offscreen(position, game, 140)) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    canvas.save();
    canvas.translate(size.x / 2, size.y / 2);
    canvas.rotate(_spin);
    axeSprite.render(canvas, 3);
    canvas.restore();
  }

  @override
  void onCollisionStart(
      Set<Vector2> intersectionPoints, PositionComponent other) {
    super.onCollisionStart(intersectionPoints, other);
    if (other is Monster && !_hit.contains(other)) {
      _hit.add(other);
      other.takeDamage(damage, knockFrom: position);
    }
  }
}

/// Enemy acid projectile — damages the player on contact.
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
  final int damage;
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
