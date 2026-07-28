import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../zombie_game.dart';
import '../pixel_art.dart';
import '../skills.dart';
import 'hit.dart';
import 'monster.dart';
import 'projectiles.dart';
import 'effects.dart';

/// VS 발사 파이프라인 (COMBAT_SYSTEM.md):
///   쿨다운 = 기본CD × stats.cooldown × 진화보정, 하한 0.08
///   피해   = 기본피해(레벨) × stats.might × (진화 ×1.5)
///   발수   = 기본count(레벨) + stats.amount
///   크기   = 기본scale × stats.area
abstract class WeaponBase extends Component with HasGameReference<ZombieGame> {
  WeaponBase(this.id, this.level);
  final String id;
  int level;
  bool evolved = false;
  double _timer = 0.3;

  WStats get ws => weaponStats(id, level);
  double get evoCdMult => evolved ? (id == 'magicwand' ? 0.4 : 0.75) : 1.0;
  double get cooldown =>
      max(0.08, ws.cooldown * game.stats.cooldown * evoCdMult);
  double get damage => ws.damage * game.stats.might * (evolved ? 1.5 : 1.0);
  int get count => ws.count + game.stats.amount;
  double get scale => ws.scale * game.stats.area;
  double get critChance =>
      (id == 'whip' && evolved) ? 0.10 : kWeaponCrit[id]!;

  HitSpec buildSpec({bool pierce = false}) => HitSpec(
        damage,
        critChance: critChance,
        knock: kWeaponKnock[id]!,
        pierce: pierce,
        healOnHit: id == 'whip' && evolved,
      );

  void fire();

  /// 레벨업/진화 직후 훅 (성경 궤도 재구성 등)
  void onLevelChanged() {}

  @override
  void update(double dt) {
    super.update(dt);
    if (!game.weaponsActive) return;
    if (ws.cooldown == 0) return; // 상시형(성경)은 fire 루프 없음
    _timer -= dt;
    if (_timer <= 0) {
      _timer = cooldown;
      fire();
    }
  }
}

/// 🪄 마법봉 — 최근접 몹 조준, 발수만큼 부채꼴 (진화: 관통+발수+1+연사)
class MagicWandWeapon extends WeaponBase {
  MagicWandWeapon(int level) : super('magicwand', level);

  @override
  void fire() {
    final target = game.nearestEnemy(game.player.position);
    if (target == null) return;
    final base = target.position - game.player.position;
    final a0 = atan2(base.y, base.x);
    final n = count + (evolved ? 1 : 0);
    final spec = buildSpec(pierce: evolved);
    for (var i = 0; i < n; i++) {
      final a = a0 + (i - (n - 1) / 2) * 0.18;
      final d = Vector2(cos(a), sin(a));
      game.world.add(MagicBolt(
        position: game.player.position + d * 14,
        direction: d,
        spec: spec,
        speed: 420 * game.stats.projSpeed,
        scale: scale,
      ));
    }
    game.playSfx('shoot');
  }
}

/// 🔥 화염봉 — 무작위 몹을 향해 발사 (진화 지옥불: 관통+크기 ×1.6)
class FireWandWeapon extends WeaponBase {
  FireWandWeapon(int level) : super('firewand', level);

  @override
  void fire() {
    if (game.enemyCount == 0) return;
    final spec = buildSpec(pierce: evolved);
    final sc = scale * (evolved ? 1.6 : 1.0);
    for (var i = 0; i < count; i++) {
      final target = game.randomEnemy();
      if (target == null) return;
      final d = (target.position - game.player.position).normalized();
      game.world.add(Fireball(
        position: game.player.position + d * 14,
        direction: d,
        spec: spec,
        scale: sc,
      ));
    }
    game.playSfx('shoot');
  }
}

/// 🪓 도끼 — 포물선 관통 투척 (진화 죽음의 나선: 8방향 직선 관통)
class AxeWeapon extends WeaponBase {
  AxeWeapon(int level) : super('axe', level);

  @override
  void fire() {
    final spec = buildSpec(pierce: true);
    if (evolved) {
      for (var i = 0; i < 8; i++) {
        final a = pi * 2 / 8 * i;
        final d = Vector2(cos(a), sin(a));
        game.world.add(AxeProjectile(
          position: game.player.position.clone(),
          velocity: d * 420 * game.stats.projSpeed,
          spec: spec,
          fixedDir: d,
          scale: scale,
        ));
      }
    } else {
      for (var i = 0; i < count; i++) {
        final vx = ((game.rng.nextDouble() - 0.5) * 260 +
                (game.player.facingLeft ? -60 : 60)) *
            game.stats.projSpeed;
        final vy =
            (-360 - game.rng.nextDouble() * 90) * game.stats.projSpeed;
        game.world.add(AxeProjectile(
          position: game.player.position.clone(),
          velocity: Vector2(vx, vy),
          spec: spec,
          scale: scale,
        ));
      }
    }
    game.playSfx('shoot');
  }
}

/// ⚡ 번개 — 무작위 몹 위치 강타 + 0.2초 후 재강타 (진화: 강타 수 ×2)
class LightningWeapon extends WeaponBase {
  LightningWeapon(int level) : super('lightning', level);

  @override
  void fire() {
    final strikes = evolved ? count * 2 : count;
    _strike(strikes);
    game.world.add(TimerComponent(
      period: 0.2,
      repeat: false,
      removeOnFinish: true,
      onTick: () {
        if (game.weaponsActive) _strike(strikes);
      },
    ));
    game.playSfx('shoot');
  }

  void _strike(int n) {
    final spec = buildSpec();
    final radius = 45 * scale;
    for (var i = 0; i < n; i++) {
      final target = game.randomEnemy();
      if (target == null) return;
      final pos = target.position.clone();
      // 강타 지점 주변의 모든 몹에 static 피해
      for (final m in game.world.children.whereType<Monster>().toList()) {
        if (m.position.distanceTo(pos) <= radius + m.radius) {
          applyHit(game, m, spec, pos, isStatic: true);
        }
      }
      game.world.add(LightningBolt(
        origin: Vector2(pos.x, pos.y - 70),
        targets: [pos],
        damage: spec.damage,
      ));
    }
  }
}

/// 🔗 채찍 — 좌우 고정 휩쓸기 존, 발수↑시 상하/대각 추가 (static)
class WhipWeapon extends WeaponBase {
  WhipWeapon(int level) : super('whip', level);

  @override
  void fire() {
    final spec = buildSpec();
    final dirs = <Vector2>[Vector2(1, 0), Vector2(-1, 0)];
    if (count >= 2) dirs.addAll([Vector2(0, 1), Vector2(0, -1)]);
    if (count >= 3) dirs.addAll([Vector2(1, 1)..normalize(), Vector2(-1, -1)..normalize()]);
    for (final d in dirs) {
      game.world.add(WhipSlash(direction: d, spec: spec, reach: 95 * scale));
    }
    game.playSfx('shoot');
  }
}

/// 📖 성경 — 상시 궤도 static (진화 수호자의 서약: 개수+2·크기/피해 ×1.5·고속)
class BibleWeapon extends WeaponBase {
  BibleWeapon(int level) : super('bible', level);
  final List<BibleOrbiter> _orbiters = [];

  int get orbCount => ws.count + game.stats.amount + (evolved ? 2 : 0);
  double get orbitRadius => evolved ? 150.0 : 120.0;
  double get spinSpeed => 2.6 * (evolved ? 1.7 : 1.0);
  double get orbDamage => damage * (evolved ? 1.5 : 1.0);
  double get orbScale => scale * (evolved ? 1.5 : 1.0);

  @override
  void fire() {}

  @override
  void onLevelChanged() => _rebuild();

  @override
  void update(double dt) {
    super.update(dt);
    if (!game.weaponsActive) return;
    _orbiters.removeWhere((o) => o.parent == null);
    if (_orbiters.length != orbCount) _rebuild();
  }

  void _rebuild() {
    for (final o in _orbiters) {
      o.removeFromParent();
    }
    _orbiters.clear();
    for (var i = 0; i < orbCount; i++) {
      final o = BibleOrbiter(this, i);
      _orbiters.add(o);
      game.world.add(o);
    }
  }
}

/// 채찍 휩쓸기 존 — 방향 반원 범위에 static 일괄 타격
class WhipSlash extends PositionComponent with HasGameReference<ZombieGame> {
  WhipSlash({
    required this.direction,
    required this.spec,
    required this.reach,
  }) : super(priority: 9);

  final Vector2 direction;
  final HitSpec spec;
  final double reach;
  double _t = 0;
  bool _applied = false;
  double get _life => 0.2 * game.stats.duration;

  @override
  void update(double dt) {
    super.update(dt);
    if (!_applied) {
      _applied = true;
      final center = game.player.position + direction * (reach * 0.62);
      final r = reach * 0.62;
      for (final m in game.world.children.whereType<Monster>().toList()) {
        if (m.position.distanceTo(center) <= r + m.radius) {
          applyHit(game, m, spec, game.player.position, isStatic: true);
        }
      }
    }
    _t += dt;
    if (_t >= _life) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final p = (_t / _life).clamp(0.0, 1.0);
    final base = atan2(direction.y, direction.x);
    final rect = Rect.fromCircle(
        center: game.player.position.toOffset(), radius: reach);
    canvas.drawArc(
        rect,
        base - 0.65,
        1.3,
        true,
        Paint()
          ..color = const Color(0xFFFFFFFF).withValues(alpha: (1 - p) * 0.55));
  }
}

/// 성경 오브 — 플레이어 궤도를 돌며 스치는 몹에 static 피해
class BibleOrbiter extends PositionComponent
    with HasGameReference<ZombieGame> {
  BibleOrbiter(this.weapon, this.slot)
      : super(size: Vector2.all(16), anchor: Anchor.center, priority: 9);

  final BibleWeapon weapon;
  final int slot;
  double _angle = 0;

  @override
  void update(double dt) {
    super.update(dt);
    if (!game.weaponsActive) return;
    _angle += dt * weapon.spinSpeed;
    final total = max(1, weapon.orbCount);
    final a = _angle + slot * 2 * pi / total;
    position =
        game.player.position + Vector2(cos(a), sin(a)) * weapon.orbitRadius;

    final spec = HitSpec(
      weapon.orbDamage,
      knock: kWeaponKnock['bible']!,
    );
    final hitR = 12 * weapon.orbScale;
    for (final m in game.world.children.whereType<Monster>().toList()) {
      if (m.position.distanceTo(position) <= hitR + m.radius) {
        applyHit(game, m, spec, position, isStatic: true);
      }
    }
  }

  @override
  void render(Canvas canvas) {
    canvas.save();
    canvas.translate(size.x / 2, size.y / 2);
    canvas.rotate(_angle * 2);
    bookSprite.render(canvas, 3.2 * weapon.orbScale);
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
