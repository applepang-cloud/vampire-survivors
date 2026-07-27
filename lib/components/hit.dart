import 'package:flame/components.dart';

import '../zombie_game.dart';
import 'monster.dart';

/// 한 발의 공격 사양 — 피해/치명타/넉백/관통/흡혈 (VS 전투 규칙)
class HitSpec {
  const HitSpec(
    this.damage, {
    this.critChance = 0,
    this.knock = 0,
    this.pierce = false,
    this.healOnHit = false,
  });
  final double damage;
  final double critChance; // 행운 곱 전 기본 확률
  final double knock;
  final bool pierce;
  final bool healOnHit; // 피의 눈물: 명중 시 회복
}

/// 명중 처리 공통 — 치명타 굴림(×행운) 후 몹에 피해 적용.
/// dynamic = 투사체(명중 즉시 소멸, 관통 제외),
/// static = 설치형(몹당 0.5초 피격 쿨다운).
void applyHit(ZombieGame game, Monster mob, HitSpec spec, Vector2 from,
    {bool isStatic = false}) {
  final crit = spec.critChance > 0 &&
      game.rng.nextDouble() < spec.critChance * game.stats.luck;
  final dmg = crit ? spec.damage * 2 : spec.damage;
  if (isStatic) {
    final applied =
        mob.hitByStatic(dmg, crit: crit, from: from, knock: spec.knock);
    if (applied && spec.healOnHit) game.healPlayer(1);
  } else {
    mob.takeDamage(dmg, crit: crit, from: from, knock: spec.knock);
    if (spec.healOnHit) game.healPlayer(1);
  }
}
