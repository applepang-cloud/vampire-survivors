import 'dart:math';

import 'package:flame/components.dart';

import '../zombie_game.dart';
import 'monster.dart';
import 'gem.dart';

class SpawnRule {
  SpawnRule(this.type, this.gap, this.gemChance, {bool immediate = false}) {
    if (immediate) timer = gap; // 페이즈 진입 즉시 1회 (분보스용)
  }
  final MonsterType type;
  final double gap; // 초
  final double gemChance;
  double timer = 0;
}

/// VS 표준 30분 각본 (VS_BALANCE.md 14페이즈):
/// 워밍업 → 1:00 분보스 → 5:00 약졸 스파이크 → 9:00 커트라인 → 10:00 진화 개방
/// → 13:00/21:00 포위 → 16:00~20:00 소강 → 25:00 스테이지 보스
/// → 28:00 최대 물량 → 30:00 사신. + 스웜 러시(2:00부터 45초).
class MobSpawner extends Component with HasGameReference<ZombieGame> {
  List<SpawnRule> _rules = [];
  int _phase = -1;
  int _cycle = 0;
  int reaperCount = 0;
  bool ring1Done = false, ring2Done = false;
  bool stageBossSpawned = false;
  double _swarmTimer = 0;
  bool _swarmAnnounced = false;

  double get spawnRadius {
    final s = game.size;
    return sqrt(s.x * s.x + s.y * s.y) / 2;
  }

  /// 몹 티어별 기본 스펙 (COMBAT_SYSTEM kMobs: hp 10~60, 접촉 5~50)
  Monster _make(MonsterType t, Vector2 pos, double gemChance) {
    final mult = game.waveHpMult;
    switch (t) {
      case MonsterType.grunt:
        return Monster(
            position: pos,
            type: t,
            maxHp: 10 * mult,
            speed: 60,
            contactDamage: 5,
            gemKind: GemKind.small,
            gemChance: gemChance);
      case MonsterType.runner:
        return Monster(
            position: pos,
            type: t,
            maxHp: 20 * mult,
            speed: 92,
            contactDamage: 10,
            gemKind: GemKind.mid,
            gemChance: gemChance);
      case MonsterType.spitter:
        return Monster(
            position: pos,
            type: t,
            maxHp: 30 * mult,
            speed: 46,
            contactDamage: 20,
            gemKind: GemKind.mid,
            gemChance: gemChance);
      case MonsterType.brute:
        return Monster(
            position: pos,
            type: t,
            maxHp: 40 * mult,
            speed: 30,
            contactDamage: 25,
            gemKind: GemKind.mid,
            gemCount: 2,
            gemChance: gemChance);
      case MonsterType.shade:
        return Monster(
            position: pos,
            type: t,
            maxHp: 50 * mult,
            speed: 60,
            contactDamage: 33,
            gemKind: GemKind.big,
            gemChance: gemChance);
      case MonsterType.boss: // 분보스
        return Monster(
            position: pos,
            type: t,
            maxHp: 60 * mult * 3,
            speed: 50,
            contactDamage: 50,
            gemKind: GemKind.big,
            gemCount: 2,
            gemChance: gemChance,
            isElite: true);
    }
  }

  void reset() {
    _phase = -1;
    _cycle = 0;
    _rules = [];
    reaperCount = 0;
    ring1Done = ring2Done = false;
    stageBossSpawned = false;
    _swarmTimer = 0;
    _swarmAnnounced = false;
    _applyPhase(0);
    _spawn(MonsterType.grunt, 0.9); // 시작 즉시 한 마리
  }

  List<SpawnRule> _rulesForPhase(int phase) {
    switch (phase) {
      // 초반(~9:00)은 원본 각본보다 스폰을 완화 — 빌드가 서기 전에
      // 압사당하지 않도록 (레벨업 여유 확보)
      case 0: // 0:00~1:00 워밍업
        return [SpawnRule(MonsterType.grunt, 1.0, 0.9)];
      case 1: // 1:00~3:00 첫 분보스 + 램프업
        return [
          SpawnRule(MonsterType.grunt, 0.60, 0.9),
          SpawnRule(MonsterType.runner, 1.10, 0.8),
          SpawnRule(MonsterType.boss, 9999, 0.5, immediate: true),
        ];
      case 2: // 3:00~5:00 상승
        return [
          SpawnRule(MonsterType.runner, 0.60, 0.8),
          SpawnRule(MonsterType.spitter, 1.20, 0.7),
        ];
      case 3: // 5:00~5:40 ★약졸 스파이크 (완화판)
        return [
          SpawnRule(MonsterType.grunt, 0.12, 0.8),
          SpawnRule(MonsterType.runner, 0.20, 0.7),
        ];
      case 4: // 5:40~9:00 본 게임 + 6:00 분보스
        return [
          SpawnRule(MonsterType.spitter, 0.50, 0.7),
          SpawnRule(MonsterType.brute, 0.90, 0.6),
          SpawnRule(MonsterType.boss, 9999, 0.5, immediate: true),
        ];
      case 5: // 9:00~10:00 ★커트라인(튼튼몹)
        return [SpawnRule(MonsterType.brute, 0.45, 0.6)];
      case 6: // 10:00~13:00 진화 개방 + 2분 보스
        return [
          SpawnRule(MonsterType.spitter, 0.30, 0.7),
          SpawnRule(MonsterType.brute, 0.50, 0.6),
          SpawnRule(MonsterType.boss, 120, 0.5, immediate: true),
        ];
      case 7: // 13:00~16:00 (13:00 포위)
        return [
          SpawnRule(MonsterType.brute, 0.35, 0.6),
          SpawnRule(MonsterType.shade, 0.55, 0.5),
          SpawnRule(MonsterType.boss, 120, 0.5, immediate: true),
        ];
      case 8: // 16:00~20:00 ★소강 — 빌드 완성 구간
        return [
          SpawnRule(MonsterType.brute, 0.85, 0.6),
          SpawnRule(MonsterType.shade, 1.10, 0.5),
        ];
      case 9: // 20:00~24:00 재상승 (21:00 포위)
        return [
          SpawnRule(MonsterType.brute, 0.40, 0.6),
          SpawnRule(MonsterType.shade, 0.50, 0.5),
          SpawnRule(MonsterType.boss, 120, 0.5, immediate: true),
        ];
      case 10: // 24:00~25:00 프리보스 램프
        return [
          SpawnRule(MonsterType.spitter, 0.25, 0.7),
          SpawnRule(MonsterType.shade, 0.30, 0.5),
        ];
      case 11: // 25:00~28:00 ★스테이지 보스 페이즈
        return [
          SpawnRule(MonsterType.brute, 0.35, 0.6),
          SpawnRule(MonsterType.shade, 0.40, 0.5),
          SpawnRule(MonsterType.boss, 90, 0.5, immediate: true),
        ];
      case 12: // 28:00~30:00 ★최대 물량 피날레
        return [
          SpawnRule(MonsterType.grunt, 0.12, 0.9),
          SpawnRule(MonsterType.spitter, 0.15, 0.7),
          SpawnRule(MonsterType.brute, 0.18, 0.6),
          SpawnRule(MonsterType.shade, 0.20, 0.5),
          SpawnRule(MonsterType.boss, 45, 0.5, immediate: true),
        ];
      default: // 30:00~ 계속 도전 구간
        return [
          SpawnRule(MonsterType.shade, 0.18, 0.5),
          SpawnRule(MonsterType.boss, 30, 0.5, immediate: true),
        ];
    }
  }

  void _applyPhase(int phase) {
    if (phase == _phase) return;
    _phase = phase;
    _rules = _rulesForPhase(phase);
  }

  int phaseForTime(double sec) {
    if (sec < 60) return 0;
    if (sec < 180) return 1;
    if (sec < 300) return 2;
    if (sec < 340) return 3;
    if (sec < 540) return 4;
    if (sec < 600) return 5;
    if (sec < 780) return 6;
    if (sec < 960) return 7;
    if (sec < 1200) return 8;
    if (sec < 1440) return 9;
    if (sec < 1500) return 10;
    if (sec < 1680) return 11;
    if (sec < 1800) return 12;
    return 13;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (game.phase != GamePhase.playing) return;
    final tc = game.cycleTime;
    final total = game.elapsed;

    // 무한 모드: 사이클 전환 → 이벤트 플래그 리셋 + 배너
    if (game.endlessCycle != _cycle) {
      _cycle = game.endlessCycle;
      ring1Done = ring2Done = false;
      stageBossSpawned = false;
      _phase = -1;
      game.showBanner('🔄 사이클 ${_cycle + 1} — 적들이 훨씬 강해진다!', 5);
    }

    _applyPhase(phaseForTime(tc));

    // 저주·하이퍼·사이클: 스폰 간격 단축
    final spawnMult = game.stats.curseSpawn *
        (game.modeHyper ? 1.5 : 1.0) *
        (1 + _cycle * 0.5);
    for (final r in _rules) {
      r.timer += dt;
      if (r.timer >= r.gap / spawnMult) {
        r.timer = 0;
        _spawn(r.type, r.gemChance);
      }
    }

    // ── 스웜 러시: 3:00부터 45초마다 (초반 완화, 사신 직전 10초 제외)
    if (tc >= 180 && tc < 1790) {
      _swarmTimer += dt;
      if (_swarmTimer >= 45) {
        _swarmTimer = 0;
        spawnSwarm();
      }
    }

    // ── 포위 이벤트: 13:00, 21:00
    if (!ring1Done && tc >= 780) {
      ring1Done = true;
      spawnRing();
    }
    if (!ring2Done && tc >= 1260) {
      ring2Done = true;
      spawnRing();
    }

    // ── 25:00 스테이지 보스
    if (!stageBossSpawned && tc >= ZombieGame.kStageBossAt) {
      stageBossSpawned = true;
      spawnStageBoss();
    }

    // ── 사신 (무한 모드 제외): 29:50 예고, 30:00부터 1분마다 +1
    if (!game.modeEndless) {
      if (!game.reaperWarned && total >= ZombieGame.kRunSeconds - 10) {
        game.reaperWarned = true;
        game.girlEvent('reaper', '☠ 무언가 무시무시한 것이 다가온다...');
      }
      while (game.cleared &&
          total >= ZombieGame.kRunSeconds + reaperCount * 60) {
        spawnReaper();
        reaperCount++;
        if (reaperCount > 60) break;
      }
    }
  }

  /// 떼 러시 — 체력 1짜리 60마리가 한 방향으로 화면을 관통 (경험치 사탕)
  void spawnSwarm() {
    if (!_swarmAnnounced) {
      _swarmAnnounced = true;
      game.girlEvent('swarm');
    }
    final rng = game.rng;
    final a = rng.nextDouble() * pi * 2;
    final dir = Vector2(cos(a), sin(a));
    final origin = game.player.position - dir * spawnRadius;
    final perp = Vector2(-dir.y, dir.x);
    const cols = 20, rows = 3;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final off = perp * ((c - (cols - 1) / 2) * 55.0) - dir * (r * 70.0);
        game.world.add(Monster(
          position: origin + off,
          type: MonsterType.grunt,
          maxHp: 1,
          speed: 175 + rng.nextDouble() * 30,
          contactDamage: 3,
          gemKind: GemKind.small,
          gemChance: 0.3,
          chargeDir: dir.clone(),
          lifespan: (spawnRadius * 2 + 400) / 175,
        ));
      }
    }
  }

  /// 포위 이벤트 — 고체력 저속 링이 조여온다 (화력이 아니라 동선 검사)
  void spawnRing() {
    const count = 26;
    final radius = min(560.0, spawnRadius * 0.95);
    final hp = 40 * game.waveHpMult * 5;
    for (var i = 0; i < count; i++) {
      final a = pi * 2 * i / count;
      game.world.add(Monster(
        position: game.player.position + Vector2(cos(a), sin(a)) * radius,
        type: MonsterType.brute,
        maxHp: hp,
        speed: 16,
        contactDamage: 6,
        gemKind: GemKind.mid,
        gemChance: 0.6,
        lifespan: 55,
      ));
    }
    game.girlEvent('ring', '⚠ 포위당했다! 틈을 찾아 빠져나가라!');
  }

  /// 25:00 스테이지 보스 — 처치 시 확정 상자 + 하이퍼 해금
  void spawnStageBoss() {
    final a = game.rng.nextDouble() * pi * 2;
    game.world.add(Monster(
      position: game.player.position +
          Vector2(cos(a), sin(a)) * (spawnRadius * 0.8),
      type: MonsterType.boss,
      maxHp: 1500 * game.waveHpMult,
      speed: 45,
      contactDamage: 55,
      gemKind: GemKind.big,
      gemCount: 10,
      isStageBoss: true,
    ));
    game.girlEvent('boss', '👹 스테이지 보스가 나타났다!');
    game.playSfx('boss');
  }

  void spawnReaper() {
    final a = game.rng.nextDouble() * pi * 2;
    game.world.add(Monster(
      position:
          game.player.position + Vector2(cos(a), sin(a)) * spawnRadius,
      type: MonsterType.boss,
      maxHp: 99999,
      speed: 120,
      contactDamage: 99999,
      gemKind: GemKind.big,
      gemChance: 0,
      isReaper: true,
    ));
    game.playSfx('boss');
  }

  void _spawn(MonsterType t, double gemChance) {
    game.world.add(_make(t, game.ringSpawn(), gemChance));
  }
}
