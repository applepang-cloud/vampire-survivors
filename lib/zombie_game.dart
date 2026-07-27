import 'dart:math';

import 'package:flame/game.dart';
import 'package:flame/input.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'audio/game_audio.dart';
import 'skills.dart';
import 'stats.dart';
import 'components/player.dart';
import 'components/monster.dart';
import 'components/gem.dart';
import 'components/effects.dart';
import 'components/background.dart';

enum GamePhase { menu, playing, levelup, chest, won, lost }

/// 챕터1 게임 허브 — 기존 웨이브 데이터(150초·스테이지 구성·엘리트·보스) 위에
/// VS 전투 방식(COMBAT_SYSTEM.md: 곱연산 스탯·8레벨 무기·진화·보물상자·
/// 새로고침/건너뛰기/지우기)을 얹었다.
class ZombieGame extends FlameGame
    with HasCollisionDetection, KeyboardEvents {
  ZombieGame();

  final Random rng = Random();
  late Player player;

  GamePhase phase = GamePhase.menu;
  Set<LogicalKeyboardKey> keysPressed = {};

  // ---- VS 곱연산 스탯 (장신구로 성장) ----
  PlayerStats stats = PlayerStats();

  // ---- HUD-bound state ----
  final ValueNotifier<int> levelN = ValueNotifier(1);
  final ValueNotifier<double> expN = ValueNotifier(0);
  final ValueNotifier<double> expMaxN = ValueNotifier(50);
  final ValueNotifier<double> hpN = ValueNotifier(100);
  final ValueNotifier<double> maxHpN = ValueNotifier(100);
  final ValueNotifier<int> killN = ValueNotifier(0);
  final ValueNotifier<int> goldN = ValueNotifier(0);
  final ValueNotifier<int> timeN = ValueNotifier(0);
  final ValueNotifier<int> inventoryVersion = ValueNotifier(0);
  final ValueNotifier<List<LevelUpOffer>> offers = ValueNotifier([]);
  final ValueNotifier<String?> banner = ValueNotifier(null);

  // ---- 레벨업 보조 (VS: 새로고침/건너뛰기/지우기) ----
  int rerollsLeft = 2, skipsLeft = 2, banishesLeft = 2;
  final Set<String> banished = {};
  bool _leveling = false;

  // ---- 보물상자/진화 ----
  static const double kChestGateAt = 50; // 챕터의 1/3 지점부터 상자 개방
  static const double kChestCooldown = 40;
  double lastChestAt = -999;
  List<String> chestLines = [];

  // ---- 챕터1 웨이브 데이터 (기존 그대로) ----
  static const double chapterDuration = 150; // 보스 등장 시점
  double elapsed = 0;
  double _spawnTimer = 0;
  double _eliteTimer = 18;
  bool _bossSpawned = false;

  bool get weaponsActive => phase == GamePhase.playing;
  int get enemyCount => children.whereType<Monster>().length;
  int get stage => min(5, 1 + elapsed ~/ 30);

  @override
  Color backgroundColor() => const Color(0xFF12161d);

  @override
  Future<void> onLoad() async {
    await add(GridBackground());
  }

  void startGame() {
    for (final c in children.toList()) {
      if (c is! GridBackground) c.removeFromParent();
    }

    elapsed = 0;
    _spawnTimer = 0;
    _eliteTimer = 18;
    _bossSpawned = false;
    _leveling = false;
    stats = PlayerStats();
    levelN.value = 1;
    expN.value = 0;
    expMaxN.value = 50;
    hpN.value = 100;
    maxHpN.value = 100;
    killN.value = 0;
    goldN.value = 0;
    timeN.value = 0;
    inventoryVersion.value = 0;
    rerollsLeft = 2;
    skipsLeft = 2;
    banishesLeft = 2;
    banished.clear();
    lastChestAt = -999;
    chestLines = [];
    banner.value = null;

    player = Player()..position = size / 2;
    add(player);
    player.acquireWeapon('magicwand'); // 시작 무기

    phase = GamePhase.playing;
    overlays.remove('start');
    overlays.remove('gameover');
    overlays.remove('victory');
    overlays.remove('levelup');
    overlays.remove('chest');
    overlays.add('hud');

    GameAudio.init();
    GameAudio.startBgm();
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (phase != GamePhase.playing) return;

    elapsed += dt;
    timeN.value = elapsed.floor();

    // 회복 스탯: 초당 재생 (VS Recovery)
    if (stats.recovery > 0 && hpN.value < maxHpN.value) {
      hpN.value = (hpN.value + stats.recovery * dt).clamp(0, maxHpN.value);
    }

    if (!_bossSpawned && elapsed >= chapterDuration) {
      _spawnBoss();
      return;
    }
    if (_bossSpawned) return; // 보스전 중에는 일반 스폰 없음

    // 기존 웨이브 데이터 + 저주(스폰 가속)
    _spawnTimer -= dt;
    if (_spawnTimer <= 0) {
      _spawnTimer = max(0.28, 1.0 - stage * 0.13) / stats.curseSpawn;
      _spawnNormal();
    }
    _eliteTimer -= dt;
    if (_eliteTimer <= 0) {
      _eliteTimer = 22;
      _spawnElite();
    }
  }

  // ---------------------------------------------------------------- spawning
  Vector2 _edgeSpawn() {
    final p = player.position;
    switch (rng.nextInt(4)) {
      case 0:
        return Vector2(p.x + (rng.nextDouble() - 0.5) * size.x, -30);
      case 1:
        return Vector2(p.x + (rng.nextDouble() - 0.5) * size.x, size.y + 30);
      case 2:
        return Vector2(-30, p.y + (rng.nextDouble() - 0.5) * size.y);
      default:
        return Vector2(size.x + 30, p.y + (rng.nextDouble() - 0.5) * size.y);
    }
  }

  double get _hpScale => (1 + elapsed / 55) * stats.curseHp;

  void _spawnNormal() {
    final roll = rng.nextDouble();
    MonsterType type;
    if (stage <= 1) {
      type = MonsterType.grunt;
    } else if (stage == 2) {
      type = roll < 0.6 ? MonsterType.grunt : MonsterType.runner;
    } else if (stage == 3) {
      type = roll < 0.45
          ? MonsterType.grunt
          : (roll < 0.8 ? MonsterType.runner : MonsterType.spitter);
    } else if (stage == 4) {
      type = roll < 0.35
          ? MonsterType.grunt
          : roll < 0.6
              ? MonsterType.runner
              : roll < 0.85
                  ? MonsterType.spitter
                  : MonsterType.brute;
    } else {
      type = roll < 0.3
          ? MonsterType.runner
          : roll < 0.55
              ? MonsterType.grunt
              : roll < 0.8
                  ? MonsterType.spitter
                  : MonsterType.brute;
    }
    _spawn(type);
  }

  void _spawn(MonsterType type) {
    final pos = _edgeSpawn();
    switch (type) {
      case MonsterType.grunt:
        add(Monster(
            position: pos,
            type: type,
            maxHp: 12 * _hpScale,
            speed: 42,
            contactDamage: 8,
            gemKind: GemKind.small));
        break;
      case MonsterType.runner:
        add(Monster(
            position: pos,
            type: type,
            maxHp: 8 * _hpScale,
            speed: 96,
            contactDamage: 6,
            gemKind: GemKind.small));
        break;
      case MonsterType.spitter:
        add(Monster(
            position: pos,
            type: type,
            maxHp: 18 * _hpScale,
            speed: 46,
            contactDamage: 8,
            gemKind: GemKind.mid));
        break;
      case MonsterType.brute:
        add(Monster(
            position: pos,
            type: type,
            maxHp: 70 * _hpScale,
            speed: 30,
            contactDamage: 16,
            gemKind: GemKind.mid,
            gemCount: 2));
        break;
      case MonsterType.boss:
        break;
    }
  }

  void _spawnElite() {
    if (stage < 2) return;
    add(Monster(
        position: _edgeSpawn(),
        type: MonsterType.brute,
        maxHp: 110 * _hpScale,
        speed: 36,
        contactDamage: 18,
        gemKind: GemKind.big,
        gemCount: 3,
        isElite: true));
  }

  void _spawnBoss() {
    _bossSpawned = true;
    // 보스 등장 시 필드 몹 전멸 (기존 규칙)
    children.whereType<Monster>().forEach((m) => m.removeFromParent());
    add(Monster(
        position: Vector2(size.x / 2, 60),
        type: MonsterType.boss,
        maxHp: 3600,
        speed: 34,
        contactDamage: 26,
        gemKind: GemKind.big,
        gemCount: 18));
    showBanner('👹 보스가 나타났다!');
    GameAudio.sfx('boss');
  }

  // ---------------------------------------------------------------- enemies
  Monster? nearestEnemy(Vector2 from) {
    Monster? best;
    double bestD = double.infinity;
    for (final m in children.whereType<Monster>()) {
      final d = m.position.distanceToSquared(from);
      if (d < bestD) {
        bestD = d;
        best = m;
      }
    }
    return best;
  }

  Monster? randomEnemy() {
    final list = children.whereType<Monster>().toList();
    if (list.isEmpty) return null;
    return list[rng.nextInt(list.length)];
  }

  // ---------------------------------------------------------------- economy
  void playSfx(String name) => GameAudio.sfx(name);

  void spawnGem(Vector2 position, GemKind kind) =>
      add(Gem(position: position, kind: kind));

  void gainGold(int amount) {
    goldN.value += amount;
    GameAudio.sfx('gem');
  }

  /// 데미지 숫자 — 동시 표시 40개 제한 (VS 후반 프레임 보호)
  void spawnDamageText(double dmg, Vector2 pos, {bool crit = false}) {
    if (children.whereType<FloatingText>().length > 40) return;
    add(FloatingText(
        position: pos, text: dmg.round().toString(), crit: crit));
  }

  void showBanner(String text, [double seconds = 3.5]) {
    banner.value = text;
    Future.delayed(Duration(milliseconds: (seconds * 1000).round()), () {
      if (banner.value == text) banner.value = null;
    });
  }

  // ---------------------------------------------------------------- xp/level
  void collectGem(Gem gem) {
    GameAudio.sfx('gem');
    gainExp(gemXp(gem.kind).toDouble());
  }

  void gainExp(double amount) {
    if (_leveling) return;
    expN.value += amount * stats.growth * stats.curseExp;
    if (expN.value >= expMaxN.value) _levelUp();
  }

  void _levelUp() {
    levelN.value++;
    expN.value -= expMaxN.value;
    expMaxN.value *= 1.3; // VS 곡선: 50 × 1.3^(lvl-1)
    offers.value = _buildOptions();
    _leveling = true;
    phase = GamePhase.levelup;
    GameAudio.sfx('levelup');
    overlays.add('levelup');
    pauseEngine();
  }

  void _closeLevelUp() {
    offers.value = [];
    _leveling = false;
    overlays.remove('levelup');
    phase = GamePhase.playing;
    resumeEngine();
    if (expN.value >= expMaxN.value) _levelUp(); // 연속 레벨업
  }

  void chooseOffer(LevelUpOffer offer) {
    offer.apply();
    recomputeStats();
    inventoryVersion.value++;
    _closeLevelUp();
  }

  /// 새로고침 (VS Reroll)
  void rerollUpgrades() {
    if (rerollsLeft <= 0) return;
    rerollsLeft--;
    offers.value = _buildOptions();
  }

  /// 건너뛰기 (VS Skip)
  void skipUpgrade() {
    if (skipsLeft <= 0) return;
    skipsLeft--;
    _closeLevelUp();
  }

  /// 지우기 (VS Banish) — 이번 판에서 해당 선택지 영구 제거
  void banishUpgrade(LevelUpOffer offer) {
    if (banishesLeft <= 0) return;
    banishesLeft--;
    banished.add(offer.key);
    final rest = offers.value.where((o) => o.key != offer.key).toList();
    if (rest.isEmpty) {
      _closeLevelUp();
    } else {
      offers.value = rest;
    }
  }

  /// 4번째 선택지 확률 — 행운의 영향
  double get fourthChance => (0.05 + (stats.luck - 1.0) * 0.5).clamp(0.0, 0.6);

  List<LevelUpOffer> _buildOptions() {
    final pool = <LevelUpOffer>[];

    // 무기 강화 / 신규
    for (final w in kWeapons) {
      final key = 'w:${w.id}';
      if (banished.contains(key)) continue;
      final lv = player.weaponLevel(w.id);
      if (lv > 0 && lv < kMaxWeaponLevel) {
        pool.add(LevelUpOffer(
            key: key,
            title: w.name,
            desc: w.desc,
            emoji: w.emoji,
            isWeapon: true,
            levelLabel: 'Lv.${lv + 1}',
            apply: () => player.acquireWeapon(w.id)));
      } else if (lv == 0 && player.weapons.length < kMaxWeaponSlots) {
        pool.add(LevelUpOffer(
            key: key,
            title: w.name,
            desc: w.desc,
            emoji: w.emoji,
            isWeapon: true,
            levelLabel: 'NEW!',
            apply: () => player.acquireWeapon(w.id)));
      }
    }

    // 장신구 강화 / 신규 (슬롯 6)
    for (final p in kPassives) {
      final key = 'p:${p.id}';
      if (banished.contains(key)) continue;
      final lv = player.passiveLevel(p.id);
      if (lv > 0 && lv < p.maxLevel) {
        pool.add(LevelUpOffer(
            key: key,
            title: p.name,
            desc: p.desc,
            emoji: p.emoji,
            isWeapon: false,
            levelLabel: 'Lv.${lv + 1}',
            apply: () => player.acquirePassive(p.id)));
      } else if (lv == 0 && player.passives.length < kMaxPassiveSlots) {
        pool.add(LevelUpOffer(
            key: key,
            title: p.name,
            desc: p.desc,
            emoji: p.emoji,
            isWeapon: false,
            levelLabel: 'NEW!',
            apply: () => player.acquirePassive(p.id)));
      }
    }

    // 전부 만렙 → 보급 (VS: 치킨/골드)
    if (pool.isEmpty) {
      return [
        LevelUpOffer(
            key: 'chicken',
            title: '치킨',
            desc: '체력 30 회복',
            emoji: '🍗',
            isWeapon: false,
            levelLabel: '보급',
            apply: () => healPlayer(30)),
        LevelUpOffer(
            key: 'goldbag',
            title: '금화 주머니',
            desc: '골드 +25',
            emoji: '🪙',
            isWeapon: false,
            levelLabel: '보급',
            apply: () => goldN.value += 25),
      ];
    }

    pool.shuffle(rng);
    final n = rng.nextDouble() < fourthChance ? 4 : 3;
    return pool.take(n).toList();
  }

  /// 장신구 변화 반영 — 곱연산 스탯 재계산
  void recomputeStats() {
    stats = PlayerStats.from(player.passives);
    player.applyStats(stats);
  }

  // ---------------------------------------------------------------- chest/evo
  /// 진화 가능한 무기 (만렙 8 + 대응 장신구 보유)
  String? evolveEligible() {
    for (final id in player.weapons.keys) {
      final evo = kEvolutions[id];
      if (evo == null) continue;
      if (player.weaponLevel(id) >= kMaxWeaponLevel &&
          !player.isEvolved(id) &&
          player.passives.containsKey(evo.passiveId)) {
        return id;
      }
    }
    return null;
  }

  /// 엘리트 처치 → 보물상자(게이트/쿨다운) 또는 금화 (VS 분보스 규칙)
  void onEliteKilled(Vector2 position) {
    if (elapsed >= kChestGateAt && elapsed - lastChestAt > kChestCooldown) {
      lastChestAt = elapsed;
      add(TreasureChest(position: position.clone()));
    } else {
      for (var i = 0; i < 3; i++) {
        add(GoldCoin(
            position: position +
                Vector2((rng.nextDouble() - 0.5) * 50,
                    (rng.nextDouble() - 0.5) * 36),
            value: 5));
      }
    }
  }

  void openChest() {
    chestLines = [];
    final id = evolveEligible();
    if (id != null) {
      player.evolveWeapon(id);
      final evo = kEvolutions[id]!;
      chestLines
          .add('무기 진화! ${kWeaponById[id]!.emoji} → ${evo.emoji} ${evo.name}');
      chestLines.add(evo.desc);
      inventoryVersion.value++;
      GameAudio.sfx('levelup');
    } else {
      GameAudio.sfx('gem');
    }
    final g = 20 + rng.nextInt(41);
    goldN.value += g;
    chestLines.add('🪙 골드 +$g');
    phase = GamePhase.chest;
    overlays.add('chest');
    pauseEngine();
  }

  void closeChest() {
    overlays.remove('chest');
    phase = GamePhase.playing;
    resumeEngine();
  }

  // ---------------------------------------------------------------- combat
  void healPlayer(double amount) {
    hpN.value = (hpN.value + amount).clamp(0, maxHpN.value);
  }

  /// 접촉/투사체 피해 — 무적 0.5s 게이트 + 방어력 고정 감소(최소 1)
  void damagePlayer(double amount) {
    if (phase != GamePhase.playing) return;
    if (!player.tryHit()) return;
    final eff = max(1.0, amount - stats.armor);
    hpN.value = (hpN.value - eff).clamp(0, maxHpN.value);
    GameAudio.sfx('hurt');
    if (hpN.value <= 0) _gameOver();
  }

  void onMonsterKilled(Monster m) {
    killN.value++;
    if (m.isElite) onEliteKilled(m.position);
    // 일반 몹 4% 금화 드랍
    if (!m.isElite && m.type != MonsterType.boss && rng.nextDouble() < 0.04) {
      add(GoldCoin(position: m.position.clone(), value: 1));
    }
    if (m.type == MonsterType.boss) _victory();
  }

  void _gameOver() {
    if (phase != GamePhase.playing) return;
    phase = GamePhase.lost;
    overlays.remove('hud');
    overlays.add('gameover');
    GameAudio.stopBgm();
  }

  void _victory() {
    phase = GamePhase.won;
    goldN.value += 100; // 클리어 보너스
    overlays.remove('hud');
    overlays.add('victory');
    GameAudio.stopBgm();
  }

  @override
  KeyEventResult onKeyEvent(
      KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    this.keysPressed = keysPressed;
    return KeyEventResult.handled;
  }
}
