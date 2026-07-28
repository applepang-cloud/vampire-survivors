import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flame/input.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'audio/game_audio.dart';
import 'skills.dart';
import 'stats.dart';
import 'characters.dart';
import 'meta/meta.dart';
import 'components/player.dart';
import 'components/monster.dart';
import 'components/spawner.dart';
import 'components/weapons.dart';
import 'components/gem.dart';
import 'components/effects.dart';
import 'components/background.dart';

enum GamePhase { menu, select, playing, paused, levelup, chest, clear, won, lost }

/// VS 표준 30분 런 — 무한 맵(카메라 추적) + 여캐릭터 5인 + 모드 3종.
class ZombieGame extends FlameGame
    with HasCollisionDetection, KeyboardEvents, HasTimeScale {
  ZombieGame();

  static const double kRunSeconds = 1800;
  static const double kStageBossAt = 1500;
  static const double kChestGateAt = 600;
  static const double kChestCooldown = 40;

  final Random rng = Random();
  late Player player;
  late MobSpawner spawner;

  GamePhase phase = GamePhase.menu;
  Set<LogicalKeyboardKey> keysPressed = {};

  PlayerStats stats = PlayerStats();

  // ---- 캐릭터 ----
  GirlDef selectedGirl = kGirls.first;
  String levelupLine = '';

  // ---- 모드 ----
  MetaProgress meta = MetaProgress.load();
  bool modeHyper = false;
  bool modeTurbo = false;
  bool modeEndless = false;
  final ValueNotifier<int> metaVersion = ValueNotifier(0);

  int get endlessCycle =>
      modeEndless ? (elapsed ~/ kRunSeconds).clamp(0, 99) : 0;
  double get cycleTime => modeEndless ? elapsed % kRunSeconds : elapsed;

  double get waveHpMult =>
      (1 + max(0, cycleTime - 120) / 60 * 0.35) *
      stats.curseHp *
      (modeHyper ? 1.5 : 1.0) *
      (1 + endlessCycle);

  /// 스폰 링 반경 — 화면 대각선 절반 + 여유 (VS getRandomPosition)
  double get spawnRingRadius =>
      sqrt(size.x * size.x + size.y * size.y) / 2 + 40;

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
  int get enemyCount => world.children.whereType<Monster>().length;

  @override
  Color backgroundColor() => const Color(0xFF12161d);

  @override
  Future<void> onLoad() async {
    world.add(GridBackground());
  }

  // ---- 화면 흐름: start → select → story(VN 대화) → play ----
  void openSelect() {
    overlays.remove('start');
    phase = GamePhase.select;
    overlays.add('select');
  }

  void backToStart() {
    overlays.remove('select');
    phase = GamePhase.menu;
    overlays.add('start');
  }

  /// 출격 전 VN 대화 (스토리가 없으면 바로 시작)
  void openStory() {
    if (selectedGirl.story.isEmpty) {
      startGame();
      return;
    }
    overlays.remove('select');
    overlays.add('story');
  }

  void backToSelect() {
    overlays.remove('story');
    overlays.add('select');
  }

  /// 전투 이벤트 캐릭터 대사 (스웜/포위/보스/사신) — 배너 + 음성
  void girlEvent(String key, [String? fallback]) {
    final line = selectedGirl.eventLines[key];
    if (line != null) {
      showBanner('${selectedGirl.name}: $line', 4);
      GameAudio.speak(line);
    } else if (fallback != null) {
      showBanner(fallback, 4);
    }
  }

  /// 런의 월드/로직 컴포넌트 정리 (배경 제외)
  void _clearRun() {
    for (final c in world.children.toList()) {
      if (c is! GridBackground) c.removeFromParent();
    }
    for (final c in children.toList()) {
      if (c is WeaponBase || c is MobSpawner || c is TimerComponent) {
        c.removeFromParent();
      }
    }
  }

  void startGame() {
    _clearRun();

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

    timeScale = modeTurbo ? 2.0 : 1.0;

    player = Player(girl: selectedGirl)..position = Vector2.zero();
    world.add(player);
    camera.follow(player, snap: true);
    player.acquireWeapon(selectedGirl.weaponId); // 캐릭터별 시작 무기

    spawner = MobSpawner();
    add(spawner);
    spawner.reset();

    phase = GamePhase.playing;
    for (final o in [
      'start', 'select', 'gameover', 'victory', 'levelup', 'chest', 'clear'
    ]) {
      overlays.remove(o);
    }
    overlays.add('hud');

    GameAudio.init();
    GameAudio.startBgm();
    final intro =
        selectedGirl.introLines[rng.nextInt(selectedGirl.introLines.length)];
    showBanner('${selectedGirl.name}: $intro', 4);
    GameAudio.speak(intro); // 출격 대사 음성
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (phase != GamePhase.playing) return;

    final sdt = dt * timeScale; // HasTimeScale: 자기 update는 스케일 전 dt
    elapsed += sdt;
    timeN.value = elapsed.floor();

    if (stats.recovery > 0 && hpN.value < maxHpN.value) {
      hpN.value = (hpN.value + stats.recovery * sdt).clamp(0, maxHpN.value);
    }

    if (!modeEndless && !cleared && elapsed >= kRunSeconds) {
      _stageClear();
    }
  }

  // ---------------------------------------------------------------- helpers
  /// 카메라 시야 사각형 바로 밖(+60px)의 무작위 지점 — 몹이 금방 화면에 들어온다.
  /// (대각선 링 스폰은 큰 화면에서 도착까지 10초 이상 걸려 "적이 안 나옴"처럼 보였음)
  Vector2 ringSpawn() {
    final a = rng.nextDouble() * pi * 2;
    final dx = cos(a), dy = sin(a);
    final hw = size.x / 2 + 60, hh = size.y / 2 + 60;
    final tx = dx.abs() < 1e-6 ? double.infinity : hw / dx.abs();
    final ty = dy.abs() < 1e-6 ? double.infinity : hh / dy.abs();
    final t = min(tx, ty);
    return player.position + Vector2(dx, dy) * t;
  }

  Monster? nearestEnemy(Vector2 from) {
    Monster? best;
    double bestD = double.infinity;
    for (final m in world.children.whereType<Monster>()) {
      final d = m.position.distanceToSquared(from);
      if (d < bestD) {
        bestD = d;
        best = m;
      }
    }
    return best;
  }

  Monster? randomEnemy() {
    final list = world.children.whereType<Monster>().toList();
    if (list.isEmpty) return null;
    return list[rng.nextInt(list.length)];
  }

  // ---------------------------------------------------------------- economy
  void playSfx(String name) => GameAudio.sfx(name);
  void speakLine(String text) => GameAudio.speak(text);

  void spawnGem(Vector2 position, GemKind kind) =>
      world.add(Gem(position: position, kind: kind));

  void gainGold(int amount) {
    goldN.value += (amount * (modeHyper ? 1.5 : 1.0)).round();
    GameAudio.sfx('gem');
  }

  void spawnDamageText(double dmg, Vector2 pos, {bool crit = false}) {
    if (world.children.whereType<FloatingText>().length > 40) return;
    world.add(
        FloatingText(position: pos, text: dmg.round().toString(), crit: crit));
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
    expN.value +=
        amount * stats.growth * stats.curseExp * (modeTurbo ? 1.25 : 1.0);
    if (expN.value >= expMaxN.value) _levelUp();
  }

  void _levelUp() {
    levelN.value++;
    if (levelN.value >= 30 && !meta.turboUnlocked) {
      meta.turboUnlocked = true;
      meta.save();
      metaVersion.value++;
      showBanner('🔓 단축 모드 해금! (메뉴에서 선택)', 4);
    }
    expN.value -= expMaxN.value;
    expMaxN.value *= 1.3;
    offers.value = buildOptions();
    levelupLine = selectedGirl
        .levelupLines[rng.nextInt(selectedGirl.levelupLines.length)];
    _leveling = true;
    phase = GamePhase.levelup;
    GameAudio.sfx('levelup');
    GameAudio.speak(levelupLine); // 스킬 선택 대사 음성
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
    offers.value = buildOptions();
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

  List<LevelUpOffer> buildOptions() {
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

    // 보유 무기가 3종 미만이면 공격 스킬(무기) 등장 확률 2배 가중
    final weaponWeight = player.weapons.length < 3 ? 2.0 : 1.0;
    final n = rng.nextDouble() < fourthChance ? 4 : 3;
    final candidates = [...pool];
    final weights = [
      for (final o in candidates) o.isWeapon ? weaponWeight : 1.0
    ];
    final picked = <LevelUpOffer>[];
    while (picked.length < n && candidates.isNotEmpty) {
      final total = weights.fold(0.0, (a, b) => a + b);
      var roll = rng.nextDouble() * total;
      var idx = 0;
      for (; idx < candidates.length - 1; idx++) {
        roll -= weights[idx];
        if (roll <= 0) break;
      }
      picked.add(candidates.removeAt(idx));
      weights.removeAt(idx);
    }
    return picked;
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

  void onEliteKilled(Vector2 position) {
    if (cycleTime >= kChestGateAt && elapsed - lastChestAt > kChestCooldown) {
      lastChestAt = elapsed;
      world.add(TreasureChest(position: position.clone()));
    } else {
      for (var i = 0; i < 3; i++) {
        world.add(GoldCoin(
            position: position +
                Vector2((rng.nextDouble() - 0.5) * 50,
                    (rng.nextDouble() - 0.5) * 36),
            value: 5));
      }
    }
  }

  void onStageBossKilled(Vector2 position) {
    lastChestAt = elapsed;
    world.add(TreasureChest(position: position.clone()));
    for (var i = 0; i < 10; i++) {
      world.add(GoldCoin(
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
    goldN.value += 100;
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

  void continueAfterClear() {
    overlays.remove('clear');
    phase = GamePhase.playing;
    resumeEngine();
    showBanner('☠ 사신이 몰려온다! 얼마나 버틸 수 있을까?', 4);
  }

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
      world.add(GoldCoin(position: m.position.clone(), value: 1));
    }
  }

  void _gameOver() {
    if (phase != GamePhase.playing) return;
    timeScale = 1.0;
    overlays.remove('hud');
    if (cleared) {
      phase = GamePhase.won;
      overlays.add('victory');
      GameAudio.speak(selectedGirl.victoryLine);
    } else {
      phase = GamePhase.lost;
      overlays.add('gameover');
      GameAudio.speak(selectedGirl.defeatLine);
    }
    GameAudio.stopBgm();
  }

  void _victory() {
    phase = GamePhase.won;
    timeScale = 1.0;
    overlays.remove('hud');
    overlays.add('victory');
    GameAudio.speak(selectedGirl.victoryLine);
    GameAudio.stopBgm();
  }

  void backToMenu() {
    overlays.remove('gameover');
    overlays.remove('victory');
    overlays.remove('hud');
    phase = GamePhase.menu;
    overlays.add('start');
    resumeEngine();
  }

  // ---------------------------------------------------------------- pause
  /// ⏸ 일시정지 토글 (플레이 ↔ 일시정지)
  void togglePause() {
    if (phase == GamePhase.playing) {
      phase = GamePhase.paused;
      overlays.add('pause');
      GameAudio.stopBgm();
      pauseEngine();
    } else if (phase == GamePhase.paused) {
      phase = GamePhase.playing;
      overlays.remove('pause');
      GameAudio.startBgm();
      resumeEngine();
    }
  }

  /// 일시정지 → 로비(시작 화면)로 나가기
  void quitToLobby() {
    overlays.remove('pause');
    overlays.remove('hud');
    timeScale = 1.0;
    GameAudio.stopBgm();
    _clearRun();
    phase = GamePhase.menu;
    overlays.add('start');
    resumeEngine();
  }

  @override
  KeyEventResult onKeyEvent(
      KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    this.keysPressed = keysPressed;
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      togglePause();
    }
    return KeyEventResult.handled;
  }
}
