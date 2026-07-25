import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../zombie_game.dart';
import '../pixel_art.dart';
import 'weapons.dart';

/// The player: holds percentage-based combat stats (mirroring the reference
/// project's Player/Character) plus the weapon inventory.
class Player extends PositionComponent
    with HasGameReference<ZombieGame>, CollisionCallbacks {
  Player()
      : super(
          size: Vector2.all(28),
          anchor: Anchor.center,
          priority: 10,
        );

  static const double _pixel = 2.8;
  static const double baseSpeed = 165;

  double _animT = 0; // walk-cycle timer
  bool _moving = false;

  // ---- stats (percent-based where noted) ----
  double attackPower = 100; // %
  double attackSpeed = 100; // % (lower = faster)
  double expAdditional = 100; // %
  int luck = 0;
  int defence = 0;
  double moveSpeed = baseSpeed;
  double pickupRadius = 78;

  bool facingLeft = false;

  // ---- inventory ----
  final Map<String, int> skillLevels = {}; // weapon + accessory ids -> level
  final Map<String, WeaponBase> weapons = {};

  int get weaponCount => weapons.length;
  int get accessoryCount =>
      skillLevels.keys.where((k) => !weapons.containsKey(k)).length;
  int levelOf(String id) => skillLevels[id] ?? 0;

  @override
  Future<void> onLoad() async {
    add(CircleHitbox(radius: 12, anchor: Anchor.center, position: size / 2));
  }

  @override
  void update(double dt) {
    super.update(dt);
    final keys = game.keysPressed;
    final dir = Vector2.zero();
    if (keys.contains(LogicalKeyboardKey.keyW) ||
        keys.contains(LogicalKeyboardKey.arrowUp)) {
      dir.y -= 1;
    }
    if (keys.contains(LogicalKeyboardKey.keyS) ||
        keys.contains(LogicalKeyboardKey.arrowDown)) {
      dir.y += 1;
    }
    if (keys.contains(LogicalKeyboardKey.keyA) ||
        keys.contains(LogicalKeyboardKey.arrowLeft)) {
      dir.x -= 1;
    }
    if (keys.contains(LogicalKeyboardKey.keyD) ||
        keys.contains(LogicalKeyboardKey.arrowRight)) {
      dir.x += 1;
    }
    if (dir.x < 0) facingLeft = true;
    if (dir.x > 0) facingLeft = false;
    _moving = !dir.isZero();
    if (_moving) {
      position += dir.normalized() * moveSpeed * dt;
      position.x = position.x.clamp(14, game.size.x - 14);
      position.y = position.y.clamp(14, game.size.y - 14);
      _animT += dt;
    } else {
      _animT = 0;
    }
  }

  // ---- inventory growth ----
  void acquireWeapon(String id) {
    final existing = weapons[id];
    if (existing != null) {
      existing.level++;
      skillLevels[id] = existing.level;
    } else {
      final w = createWeapon(id, 1);
      weapons[id] = w;
      skillLevels[id] = 1;
      game.add(w);
    }
  }

  void acquireAccessory(String id) {
    skillLevels[id] = (skillLevels[id] ?? 0) + 1;
    _applyAccessory(id);
  }

  void _applyAccessory(String id) {
    switch (id) {
      case 'spinach':
        attackPower += 10;
        break;
      case 'crown':
        expAdditional += 10;
        break;
      case 'clover':
        luck += 20;
        break;
      case 'wings':
        moveSpeed += moveSpeed * 0.10;
        break;
      case 'armor':
        defence += 2;
        break;
      case 'emptytome':
        attackSpeed -= attackSpeed * 0.08;
        break;
    }
  }

  @override
  void render(Canvas canvas) {
    final frame = _moving
        ? playerWalkFrames[(_animT / 0.14).floor() % playerWalkFrames.length]
        : playerSideIdle;
    final bob = (_moving && frame == playerSideStride) ? -2.0 : 0.0;
    canvas.save();
    canvas.translate(size.x / 2, size.y / 2 + bob);
    if (facingLeft) canvas.scale(-1, 1);
    frame.render(canvas, _pixel);
    canvas.restore();
  }
}
