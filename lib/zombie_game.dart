import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flame/input.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'audio/game_audio.dart';
import 'skills.dart';
import 'stats.dart';
import 'meta/meta.dart';
import 'components/player.dart';
import 'components/monster.dart';
import 'components/spawner.dart';
import 'components/gem.dart';
import 'components/effects.dart';
import 'components/background.dart';

enum GamePhase { menu, playing, levelup, chest, clear, won, lost }

/// VS 표준 30분 런 (COMBAT_SYSTEM.md 이식):
/// 14페이즈 각본 + 스웜/포위/스테이지 보스/사신 + 모드 3종(하이퍼/단축/무한).
class ZombieGame extends FlameGame
    with HasCollisionDetection, KeyboardEvents, HasTimeScale {
  ZombieGame();

  // ---- 런 타임라인 (VS 표준 30분) ----
  static const double kRunSeconds = 1800; // 30:00 사신/클리어
  static const double kStageBossAt = 1500; // 25:00 스테이지 보스
  static const double kChestGateAt = 600; // 10:00 진화 상자 개방
  static const double kChestCooldown = 40;

  final Random rng = Random();
  late Player player;
  late MobSpawner spawner;

  GamePhase phase = GamePhase.menu;
  Set<LogicalKeyboardKey> keysPressed = {};

  PlayerStats stats = PlayerStats();

  // ---- 모드 (VS식 해금 토글, 중첩 가능) ----
  MetaProgress meta = MetaProgress.load();
  bool modeHyper = false; // 적 강화 + 골드 +50%
  bool modeTurbo = false; // 2배속 + 경험치 +25%
  bool modeEndless = false; // 사신·클리어 없음, 각본 루프 + 사이클 강화
  final ValueNotifier<int> metaVersion = ValueNotifier(0);

  /// 무한 모드 사이클 (0부터). 일반 모드는 항상 0.
  int get endlessCycle =>
      modeEndless ? (elapsed ~/ kRunSeconds).clamp(0, 99) : 0;

  /// 각본 기준 시간 (무한 모드는 30분마다 반복)
  double get cycleTime => modeEndless ? elapsed % kRunSeconds : elapsed;

  /// 시간 경과 몹 체력 배율 × 저주 × 하이퍼 × 무한 사이클
  double get waveHpMult =>
      (1 + max(0, cycleTime - 120) / 60 * 0.35) *
      stats.curseHp *
      (modeHyper ? 1.5 : 1.0) *
      (1 + endlessCycle);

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

  // ---- 레벨업 보조 ----
  int rerollsLeft = 2, skipsLeft = 2, banishesLeft = 2;
  final Set<String> banished = {};
  bool _leveling = false;

  // ---- 보물상자/클리어 ----
  double lastChestAt = -999;
  List<String> chestLines = [];
  bool cleared = false;
  bool reaperWarned = false;
  bool endlessJustUnlocked = false;

  double elapsed = 0;

  bool get weaponsActive => phase == GamePhase.playing;
  int get enemyCount => children.whereType<Monster>().length;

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
    cleared = false;
    reaperWarned = false;
    endlessJustUnlocked = false;
    banner.value = null;

    // 단축 모드: 전체 2배속 (자식 컴포넌트는 HasTimeScale이 스케일)
    timeScale = modeTurbo ? 2.0 : 1.0;

    player = Player()..position = size / 2;
    add(player);
    player.acquireWeapon('magicwand');

    spawner = MobSpawner();
    add(spawner);
    spawner.reset();

    phase = GamePhase.playing;
    for (final o in ['start', 'gameover', 'victory', 'levelup', 'chest', 'clear']) {
      overlays.remove(o);
    }
    overlays.add('hud');

    GameAudio.init();
    GameAudio.startBgm();
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (phase != GamePhase.playing) return;

    // 주의(COMBAT_SYSTEM A-8): 이 오버라이드는 스케일 전 dt를 받으므로
    // 게임 시계는 직접 배속을 곱한다.
    final sdt = dt * timeScale;
    elapsed += sdt;
    timeN.value = elapsed.floor();

    if (stats.recovery > 0 && hpN.value < maxHpN.value) {
      hpN.value = (hpN.value + stats.recovery * sdt).clamp(0, maxHpN.value);
    }

    // 30:00 도달 = 스테이지 클리어 (무한 모드는 계속 루프)
    if (!modeEndless && !cleared && elapsed >= kRunSeconds) {
      _stageClear();
    }
  }

  // ---------------------------------------------------------------- helpers
  Vector2 edgeSpawn() {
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
    // 하이퍼 모드: 골드 +50%
    goldN.value += (amount * (modeHyper ? 1.5 : 1.0)).round();
    GameAudio.sfx('gem');
  }

  void spawnDamageText(double dmg, Vector2 pos, {bool crit = false}) {
    if (children.whereType<FloatingText>().length > 40) return;
    add(FloatingText(position: pos, text: dmg.round().toString(), crit: crit));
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
    // 단축 모드: 경험치 +25%
    expN.value +=
        amount * stats.growth * stats.curseExp * (modeTurbo ? 1.25 : 1.0);
    if (expN.value >= expMaxN.value) _levelUp();
  }

  void _levelUp() {
    levelN.value++;
    // 해금: 한 판 레벨 30 → 단축 모드
    if (levelN.value >= 30 && !meta.turboUnlocked) {
      meta.turboUnlocked = true;
      meta.save();
      metaVersion.value++;
      showBanner('🔓 단축 모드 해금! (메뉴에서 선택)', 4);
    }
    expN.value -= expMaxN.value;
    expMaxN.value *= 1.3;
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
    if (expN.value >= expMaxN.value) _levelUp();
  }

  void chooseOffer(LevelUpOffer offer) {
    offer.apply();
    recomputeStats();
    inventoryVersion.value++;
    _closeLevelUp();
  }

  void rerollUpgrades() {
    if (rerollsLeft <= 0) return;
    rerollsLeft--;
    offers.value = _buildOptions();
  }

  void skipUpgrade() {
    if (skipsLeft <= 0) return;
    skipsLeft--;
    _closeLevelUp();
  }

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

  double get fourthChance => (0.05 + (stats.luck - 1.0) * 0.5).clamp(0.0, 0.6);

  List<LevelUpOffer> _buildOptions() {
    final pool = <LevelUpOffer>[];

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

  void recomputeStats() {
    stats = PlayerStats.from(player.passives);
    player.applyStats(stats);
  }

  // ---------------------------------------------------------------- chest/evo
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

  /// 분보스 처치 → 10:00 게이트 + 40초 쿨다운 지나면 보물상자, 아니면 금화
  void onEliteKilled(Vector2 position) {
    if (cycleTime >= kChestGateAt && elapsed - lastChestAt > kChestCooldown) {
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

  /// 25:00 스테이지 보스 처치 → 확정 상자 + 금화 소나기 + 하이퍼 해금
  void onStageBossKilled(Vector2 position) {
    lastChestAt = elapsed;
    add(TreasureChest(position: position.clone()));
    for (var i = 0; i < 10; i++) {
      add(GoldCoin(
          position: position +
              Vector2((rng.nextDouble() - 0.5) * 160,
                  (rng.nextDouble() - 0.5) * 120),
          value: 5));
    }
    if (!meta.hyperUnlocked) {
      meta.hyperUnlocked = true;
      meta.save();
      metaVersion.value++;
      showBanner('🔓 하이퍼 모드 해금! (메뉴에서 선택)', 5);
    } else {
      showBanner('💥 스테이지 보스 격파!', 3);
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

  // ---------------------------------------------------------------- clear
  void _stageClear() {
    cleared = true;
    goldN.value += 100; // 클리어 보너스
    if (!meta.endlessUnlocked) {
      meta.endlessUnlocked = true;
      endlessJustUnlocked = true;
      meta.save();
      metaVersion.value++;
    }
    GameAudio.sfx('levelup');
    phase = GamePhase.clear;
    overlays.add('clear');
    pauseEngine();
  }

  /// "계속 도전" — 사신을 피하며 기록 도전
  void continueAfterClear() {
    overlays.remove('clear');
    phase = GamePhase.playing;
    resumeEngine();
    showBanner('☠ 사신이 몰려온다! 얼마나 버틸 수 있을까?', 4);
  }

  /// "여기서 승리" — 승리 화면으로 종료
  void finishRun() {
    overlays.remove('clear');
    _victory();
  }

  // ---------------------------------------------------------------- combat
  void healPlayer(double amount) {
    hpN.value = (hpN.value + amount).clamp(0, maxHpN.value);
  }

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
    if (m.isStageBoss) {
      onStageBossKilled(m.position);
    } else if (m.isElite) {
      onEliteKilled(m.position);
    } else if (m.type != MonsterType.boss && rng.nextDouble() < 0.04) {
      add(GoldCoin(position: m.position.clone(), value: 1));
    }
  }

  void _gameOver() {
    if (phase != GamePhase.playing) return;
    timeScale = 1.0;
    overlays.remove('hud');
    if (cleared) {
      // VS: 클리어 후 사신에게 죽어도 승리로 표시
      phase = GamePhase.won;
      overlays.add('victory');
    } else {
      phase = GamePhase.lost;
      overlays.add('gameover');
    }
    GameAudio.stopBgm();
  }

  void _victory() {
    phase = GamePhase.won;
    timeScale = 1.0;
    overlays.remove('hud');
    overlays.add('victory');
    GameAudio.stopBgm();
  }

  /// 결과 화면 → 메뉴 (모드 다시 고르기)
  void backToMenu() {
    overlays.remove('gameover');
    overlays.remove('victory');
    overlays.remove('hud');
    phase = GamePhase.menu;
    overlays.add('start');
    resumeEngine();
  }

  @override
  KeyEventResult onKeyEvent(
      KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    this.keysPressed = keysPressed;
    return KeyEventResult.handled;
  }
}
