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

/// mob1~mob5 + boss(분보스/스테이지보스/사신) — 30분 각본의 몹 티어
enum MonsterType { grunt, runner, spitter, brute, shade, boss }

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
    this.gemChance = 1.0,
    this.isElite = false, // 분보스: 처치 시 보물상자/금화
    this.isStageBoss = false, // 25:00 보스: 거대·확정 상자·하이퍼 해금
    this.isReaper = false, // 사신: 사실상 불사·접촉 즉사
    this.chargeDir, // 스웜: 고정 방향 직진 (추적 안 함)
    this.lifespan, // 수명(초) — 지나면 조용히 소멸 (드랍/킬 없음)
  })  : hp = maxHp,
        super(position: position, anchor: Anchor.center, priority: 5) {
    final cfg = _config(type, stageBoss: isStageBoss, reaper: isReaper);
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
  final double gemChance;
  final bool isElite;
  final bool isStageBoss;
  final bool isReaper;
  final Vector2? chargeDir;
  double? lifespan;

  late final PixelSprite _sprite;
  late final double _pixel;
  late double radius;

  double _hitFlash = 0;
  double _shootTimer = 1.2;

  // ---- VS 피격 시스템 ----
  bool canBeAttacked = true; // 설치형 공용 0.5s 피격 쿨다운
  double _staticCd = 0;
  final Vector2 _kb = Vector2.zero();

  bool get isRanged =>
      type == MonsterType.spitter ||
      (type == MonsterType.boss && !isReaper);
  bool get showHpBar =>
      !isReaper &&
      (type == MonsterType.brute || type == MonsterType.boss || isElite);
  bool get _noKnock =>
      type == MonsterType.boss || isStageBoss || isReaper;

  @override
  Future<void> onLoad() async {
    add(CircleHitbox(
        radius: radius * 0.85, anchor: Anchor.center, position: size / 2)
      ..collisionType = CollisionType.passive);
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_hitFlash > 0) _hitFlash -= dt;
    if (_staticCd > 0) {
      _staticCd -= dt;
      if (_staticCd <= 0) canBeAttacked = true;
    }

    if (_kb.length2 > 4) {
      position += _kb * dt;
      _kb.scale(max(0, 1 - dt * 7));
    }

    // 수명 만료 → 조용히 소멸 (킬 카운트/드랍 없음)
    if (lifespan != null) {
      lifespan = lifespan! - dt;
      if (lifespan! <= 0) {
        removeFromParent();
        return;
      }
    }

    // 스웜(돌격형): 추적 없이 고정 방향 직진
    if (chargeDir != null) {
      position += chargeDir! * speed * dt;
      return;
    }

    // 너무 멀어진 몹은 스폰 링으로 재배치 (VS 리포지셔닝 — 무한 맵 대응)
    if (!isReaper && !isStageBoss && lifespan == null) {
      final ring = game.spawnRingRadius;
      if (position.distanceToSquared(game.player.position) >
          ring * ring * 2.6) {
        final a = game.rng.nextDouble() * pi * 2;
        position = game.player.position + Vector2(cos(a), sin(a)) * ring;
      }
    }

    final to = game.player.position - position;
    final dist = to.length;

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
        game.world.add(AcidShot(
            position: position.clone(),
            direction: Vector2(cos(a), sin(a)),
            damage: 14));
      }
    } else {
      game.world.add(
          AcidShot(position: position.clone(), direction: dir, damage: 9));
    }
  }

  void takeDamage(double amount,
      {bool crit = false, Vector2? from, double knock = 0}) {
    if (isReaper) amount = min(amount, 1); // 사신은 사실상 불사
    hp -= amount;
    _hitFlash = 0.08;
    _applyKnock(from, knock);
    game.spawnDamageText(amount, position - Vector2(0, radius + 4), crit: crit);
    if (hp <= 0) _die();
  }

  bool hitByStatic(double amount,
      {bool crit = false, Vector2? from, double knock = 0}) {
    if (!canBeAttacked) return false;
    if (isReaper) amount = min(amount, 1);
    canBeAttacked = false;
    _staticCd = 0.5;
    hp -= amount;
    _hitFlash = 0.08;
    _applyKnock(from, knock);
    game.spawnDamageText(amount, position - Vector2(0, radius + 4), crit: crit);
    if (hp <= 0) _die();
    return true;
  }

  void _applyKnock(Vector2? from, double knock) {
    if (knock <= 0 || _noKnock) return;
    final dir = position - (from ?? game.player.position);
    if (dir.length2 < 0.001) return;
    dir.normalize();
    _kb.add(dir * knock * (type == MonsterType.brute ? 0.4 : 1.0));
  }

  bool _dead = false;
  void _die() {
    if (_dead) return;
    _dead = true;
    if (!isReaper && game.rng.nextDouble() < gemChance) {
      for (var i = 0; i < gemCount; i++) {
        final jitter = Vector2((game.rng.nextDouble() - 0.5) * 18,
            (game.rng.nextDouble() - 0.5) * 18);
        game.spawnGem(position + jitter, gemKind);
      }
    }
    game.onMonsterKilled(this);
    game.world.add(DeathBurst(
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
    if (other is Player) {
      game.damagePlayer(contactDamage);
    }
  }

  @override
  void render(Canvas canvas) {
    canvas.save();
    canvas.translate(size.x / 2, size.y / 2);
    if (isReaper) {
      // 사신: 어두운 실루엣 (불길한 그림자)
      _sprite.render(canvas, _pixel, tint: const Color(0xFF2A0A33));
    } else {
      _sprite.render(canvas, _pixel);
      if (isStageBoss) {
        _sprite.render(canvas, _pixel, tint: const Color(0x33FFCC66));
      }
    }
    if (isElite && !isStageBoss) {
      canvas.drawCircle(
          Offset.zero,
          radius + 3,
          Paint()
            ..color = const Color(0xFFFFD54F)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
    }
    if (_hitFlash > 0 && !isReaper) {
      _sprite.render(canvas, _pixel, tint: const Color(0xCCFFFFFF));
    }
    canvas.restore();

    if (showHpBar && hp < maxHp) {
      final w = radius * 2;
      const y = -2.0;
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

_Cfg _config(MonsterType t, {bool stageBoss = false, bool reaper = false}) {
  switch (t) {
    case MonsterType.grunt:
      return _Cfg(zombieSprite, 2.4, 13);
    case MonsterType.runner:
      return _Cfg(runnerSprite, 2.0, 10);
    case MonsterType.brute:
      return _Cfg(bruteSprite, 4.4, 24);
    case MonsterType.spitter:
      return _Cfg(spitterSprite, 2.8, 14);
    case MonsterType.shade:
      return _Cfg(shadeSprite, 3.0, 16);
    case MonsterType.boss:
      if (stageBoss) return _Cfg(bossSprite, 7.0, 46); // 25:00 거대 보스
      if (reaper) return _Cfg(bossSprite, 5.0, 33); // 사신
      return _Cfg(bossSprite, 3.6, 26); // 분보스
  }
}
