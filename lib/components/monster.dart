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
    this.isElite = false,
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
  final bool isElite; // 엘리트: 처치 시 보물상자/금화 (VS 분보스 역할)

  late final PixelSprite _sprite;
  late final double _pixel;
  late double radius;

  double _hitFlash = 0;
  double _shootTimer = 1.2;

  // ---- VS 피격 시스템 ----
  /// 설치형(static) 무기 공용 피격 쿨다운 — 몹당 0.5초 (원작 Survivor 방식)
  bool canBeAttacked = true;
  double _staticCd = 0;
  final Vector2 _kb = Vector2.zero(); // 넉백 잔여 속도 (감쇠)

  bool get isRanged => type == MonsterType.spitter || type == MonsterType.boss;
  bool get showHpBar =>
      type == MonsterType.brute || type == MonsterType.boss || isElite;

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

    // 넉백 적용 + 감쇠 (COMBAT_SYSTEM: ×(1−7dt))
    if (_kb.length2 > 4) {
      position += _kb * dt;
      _kb.scale(max(0, 1 - dt * 7));
    }

    final to = game.player.position - position;
    final dist = to.length;

    // 스피터는 사거리를 유지하고, 나머지는 직진 추적 (기존 웨이브 데이터)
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

  /// 투사체(dynamic) 직접 피해
  void takeDamage(double amount,
      {bool crit = false, Vector2? from, double knock = 0}) {
    hp -= amount;
    _hitFlash = 0.08;
    _applyKnock(from, knock);
    game.spawnDamageText(amount, position - Vector2(0, radius + 4), crit: crit);
    if (hp <= 0) _die();
  }

  /// 설치형(static) 무기 피해 — 몹당 0.5초 쿨다운. 적용 여부를 반환(흡혈용).
  bool hitByStatic(double amount,
      {bool crit = false, Vector2? from, double knock = 0}) {
    if (!canBeAttacked) return false;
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
    if (knock <= 0 || type == MonsterType.boss) return;
    final dir = position - (from ?? game.player.position);
    if (dir.length2 < 0.001) return;
    dir.normalize();
    // 탱커는 넉백 저항
    _kb.add(dir * knock * (type == MonsterType.brute ? 0.4 : 1.0));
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
    // VS 방식: 접촉 피해는 플레이어의 0.5초 무적이 게이트한다
    if (other is Player) {
      game.damagePlayer(contactDamage);
    }
  }

  @override
  void render(Canvas canvas) {
    canvas.save();
    canvas.translate(size.x / 2, size.y / 2);
    _sprite.render(canvas, _pixel);
    if (isElite) {
      // 엘리트 표식: 금색 링
      canvas.drawCircle(
          Offset.zero,
          radius + 3,
          Paint()
            ..color = const Color(0xFFFFD54F)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
    }
    if (_hitFlash > 0) {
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

_Cfg _config(MonsterType t) => switch (t) {
      MonsterType.grunt => _Cfg(zombieSprite, 2.4, 13),
      MonsterType.runner => _Cfg(runnerSprite, 2.0, 10),
      MonsterType.brute => _Cfg(bruteSprite, 4.4, 24),
      MonsterType.spitter => _Cfg(spitterSprite, 2.8, 14),
      MonsterType.boss => _Cfg(bossSprite, 7.0, 46),
    };
