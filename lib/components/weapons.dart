import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../zombie_game.dart';
import '../pixel_art.dart';
import 'monster.dart';
import 'projectiles.dart';
import 'effects.dart';

/// Mirrors the reference project's WeaponSpawner: an auto-firing weapon whose
/// damage scales with the player's attackPower% and whose cadence scales with
/// attackSpeed%. Per-level growth is defined by each subclass.
abstract class WeaponBase extends Component with HasGameReference<ZombieGame> {
  WeaponBase(this.level);
  int level;
  double _timer = 0.3; // small initial delay

  double get baseInterval;
  double get interval => baseInterval * game.player.attackSpeed / 100;
  double get dmgScale => game.player.attackPower / 100;

  void attack();

  @override
  void update(double dt) {
    super.update(dt);
    if (!game.weaponsActive) return;
    _timer -= dt;
    if (_timer <= 0) {
      _timer = interval;
      attack();
    }
  }

  /// Optional cleanup when the weapon is replaced/removed (drones, orbiters...).
  void dispose() {}
}

class MagicWandWeapon extends WeaponBase {
  MagicWandWeapon(super.level);
  @override
  double get baseInterval => 1.0;
  int get bolts =>
      1 +
      (level >= 2 ? 1 : 0) +
      (level >= 3 ? 1 : 0) +
      (level >= 5 ? 1 : 0) +
      (level >= 7 ? 1 : 0);
  double get damage => (6 + 2.0 * level) * dmgScale;

  @override
  void attack() {
    final targets = game.nearestEnemies(game.player.position, bolts);
    if (targets.isEmpty) return;
    for (var i = 0; i < bolts; i++) {
      final t = targets[i % targets.length];
      final d = (t.position - game.player.position).normalized();
      game.add(MagicBolt(
          position: game.player.position + d * 14, direction: d, damage: damage));
    }
    game.playSfx('shoot');
  }
}

class FireWandWeapon extends WeaponBase {
  FireWandWeapon(super.level);
  @override
  double get baseInterval => 1.4;
  int get count => 1 + level ~/ 2;
  int get pierce => 2 + level ~/ 2;
  double get damage => (10 + 4.0 * level) * dmgScale;

  @override
  void attack() {
    if (game.enemyCount == 0) return;
    for (var i = 0; i < count; i++) {
      final a = game.rng.nextDouble() * 2 * pi;
      final d = Vector2(cos(a), sin(a));
      game.add(Fireball(
          position: game.player.position + d * 14,
          direction: d,
          damage: damage,
          pierce: pierce));
    }
  }
}

class AxeWeapon extends WeaponBase {
  AxeWeapon(super.level);
  @override
  double get baseInterval => 1.5;
  int get count => 1 + (level + 1) ~/ 2;
  double get damage => (12 + 4.0 * level) * dmgScale;

  @override
  void attack() {
    for (var i = 0; i < count; i++) {
      final vx = (game.rng.nextDouble() - 0.5) * 260 +
          (game.player.facingLeft ? -60 : 60);
      final vy = -360 - game.rng.nextDouble() * 90;
      game.add(AxeProjectile(
          position: game.player.position.clone(),
          velocity: Vector2(vx, vy),
          damage: damage));
    }
  }
}

class LightningWeapon extends WeaponBase {
  LightningWeapon(super.level);
  @override
  double get baseInterval => 1.2;
  int get targets => 1 + level;
  double get damage => (10 + 4.0 * level) * dmgScale;

  @override
  void attack() {
    final enemies = game.randomEnemies(targets);
    if (enemies.isEmpty) return;
    for (final e in enemies) {
      e.takeDamage(damage, knockFrom: e.position - Vector2(0, 30));
      game.add(LightningBolt(
          origin: Vector2(e.position.x, e.position.y - 60),
          targets: [e.position.clone()],
          damage: damage));
    }
  }
}

class WhipWeapon extends WeaponBase {
  WhipWeapon(super.level);
  @override
  double get baseInterval => 1.1;
  double get damage => (9 + 3.0 * level) * dmgScale;
  double get reach => 90 + 8.0 * level;

  @override
  void attack() {
    final left = game.player.facingLeft;
    game.add(WhipSlash(
        player: game.player, toLeft: left, damage: damage, reach: reach));
    if (level >= 2) {
      game.add(WhipSlash(
          player: game.player, toLeft: !left, damage: damage, reach: reach));
    }
  }
}

class BibleWeapon extends WeaponBase {
  BibleWeapon(super.level);
  final List<BibleOrbiter> _orbiters = [];

  @override
  double get baseInterval => 9999; // orbiters live continuously
  int get count => 1 + (level + 1) ~/ 2; // 1..4
  double get damage => (5 + 2.0 * level) * dmgScale;
  double get orbitRadius => 60 + 6.0 * level;

  @override
  void update(double dt) {
    super.update(dt);
    _orbiters.removeWhere((o) => o.parent == null);
    while (_orbiters.length < count) {
      final o = BibleOrbiter(this, _orbiters.length * 2 * pi / count);
      _orbiters.add(o);
      game.add(o);
    }
    // keep phase spacing roughly even as count grows
    for (var i = 0; i < _orbiters.length; i++) {
      _orbiters[i].slot = i;
      _orbiters[i].total = _orbiters.length;
    }
  }

  @override
  void attack() {}

  @override
  void dispose() {
    for (final o in _orbiters) {
      o.removeFromParent();
    }
    _orbiters.clear();
  }
}

/// A whip swing: a rectangle of damage to one side of the player, brief.
class WhipSlash extends PositionComponent with HasGameReference<ZombieGame> {
  WhipSlash({
    required this.player,
    required this.toLeft,
    required this.damage,
    required this.reach,
  }) : super(priority: 9);

  final PositionComponent player;
  final bool toLeft;
  final double damage;
  final double reach;
  double _t = 0;
  static const double _life = 0.18;
  bool _applied = false;
  static const double halfHeight = 34;

  @override
  void update(double dt) {
    super.update(dt);
    if (!_applied) {
      _applied = true;
      final dir = toLeft ? -1 : 1;
      for (final m in game.children.whereType<Monster>().toList()) {
        final dx = m.position.x - player.position.x;
        final dy = (m.position.y - player.position.y).abs();
        if (dy <= halfHeight + m.radius &&
            ((dir > 0 && dx > -m.radius && dx < reach) ||
                (dir < 0 && dx < m.radius && dx > -reach))) {
          m.takeDamage(damage, knockFrom: player.position);
        }
      }
    }
    _t += dt;
    if (_t >= _life) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final p = (_t / _life).clamp(0.0, 1.0);
    final dir = toLeft ? -1.0 : 1.0;
    final rect = Rect.fromLTWH(
      player.position.x + (toLeft ? -reach : 0),
      player.position.y - halfHeight,
      reach,
      halfHeight * 2,
    );
    final paint = Paint()
      ..shader = LinearGradient(
        begin: toLeft ? Alignment.centerRight : Alignment.centerLeft,
        end: toLeft ? Alignment.centerLeft : Alignment.centerRight,
        colors: [
          const Color(0xFFFFFFFF).withValues(alpha: (1 - p) * 0.8),
          const Color(0x00FFFFFF),
        ],
      ).createShader(rect);
    canvas.drawArc(
        Rect.fromCircle(
            center: player.position.toOffset(), radius: reach),
        toLeft ? pi - 0.5 : -0.5,
        1.0 * dir.abs(),
        true,
        paint);
  }
}

/// A holy book that orbits the player and damages monsters it sweeps over.
class BibleOrbiter extends PositionComponent with HasGameReference<ZombieGame> {
  BibleOrbiter(this.weapon, this.phase)
      : super(size: Vector2.all(16), anchor: Anchor.center, priority: 9);

  final BibleWeapon weapon;
  double phase;
  int slot = 0;
  int total = 1;
  double _angle = 0;
  final Map<Monster, double> _cooldown = {};

  @override
  void update(double dt) {
    super.update(dt);
    if (!game.weaponsActive) return;
    _angle += dt * 2.6;
    final a = _angle + slot * 2 * pi / total;
    position =
        game.player.position + Vector2(cos(a), sin(a)) * weapon.orbitRadius;

    _cooldown.removeWhere((m, t) => m.parent == null || t <= 0);
    _cooldown.updateAll((m, t) => t - dt);
    for (final m in game.children.whereType<Monster>()) {
      if ((_cooldown[m] ?? 0) > 0) continue;
      if (m.position.distanceTo(position) <= 12 + m.radius) {
        m.takeDamage(weapon.damage, knockFrom: position);
        _cooldown[m] = 0.5;
      }
    }
  }

  @override
  void render(Canvas canvas) {
    canvas.save();
    canvas.translate(size.x / 2, size.y / 2);
    canvas.rotate(_angle * 2);
    bookSprite.render(canvas, 3.2);
    canvas.restore();
  }
}

WeaponBase createWeapon(String id, int level) => switch (id) {
      'magicwand' => MagicWandWeapon(level),
      'firewand' => FireWandWeapon(level),
      'axe' => AxeWeapon(level),
      'lightning' => LightningWeapon(level),
      'whip' => WhipWeapon(level),
      'bible' => BibleWeapon(level),
      _ => throw ArgumentError('unknown weapon $id'),
    };
