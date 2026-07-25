import 'dart:math';

import 'package:flame/game.dart';
import 'package:flame/input.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'audio/game_audio.dart';
import 'skills.dart';
import 'components/player.dart';
import 'components/monster.dart';
import 'components/gem.dart';
import 'components/background.dart';

enum GamePhase { menu, playing, levelup, won, lost }

/// Central game hub — combines the reference project's Level, Inventory,
/// EnemySpawner and Timer responsibilities into one Flame game.
class ZombieGame extends FlameGame
    with HasCollisionDetection, KeyboardEvents {
  ZombieGame();

  final Random rng = Random();
  late Player player;

  GamePhase phase = GamePhase.menu;
  Set<LogicalKeyboardKey> keysPressed = {};

  // ---- HUD-bound state ----
  final ValueNotifier<int> levelN = ValueNotifier(1);
  final ValueNotifier<int> expN = ValueNotifier(0);
  final ValueNotifier<int> expMaxN = ValueNotifier(50);
  final ValueNotifier<double> hpN = ValueNotifier(100);
  final ValueNotifier<double> maxHpN = ValueNotifier(100);
  final ValueNotifier<int> killN = ValueNotifier(0);
  final ValueNotifier<int> timeN = ValueNotifier(0); // seconds survived
  final ValueNotifier<int> inventoryVersion = ValueNotifier(0);
  final ValueNotifier<List<LevelUpOffer>> offers = ValueNotifier([]);

  // ---- chapter 1 config ----
  static const double chapterDuration = 150; // seconds before the boss
  double elapsed = 0;
  int _queuedLevelUps = 0;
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
    // Clear everything from a previous run except the background.
    for (final c in children.toList()) {
      if (c is! GridBackground) c.removeFromParent();
    }

    elapsed = 0;
    _spawnTimer = 0;
    _eliteTimer = 18;
    _queuedLevelUps = 0;
    _bossSpawned = false;
    levelN.value = 1;
    expN.value = 0;
    expMaxN.value = 50;
    hpN.value = 100;
    maxHpN.value = 100;
    killN.value = 0;
    timeN.value = 0;
    inventoryVersion.value = 0;

    player = Player()..position = size / 2;
    add(player);
    player.acquireWeapon('magicwand'); // starting weapon

    phase = GamePhase.playing;
    overlays.remove('start');
    overlays.remove('gameover');
    overlays.remove('victory');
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

    if (!_bossSpawned && elapsed >= chapterDuration) {
      _spawnBoss();
      return;
    }
    if (_bossSpawned) return; // during boss fight, no more normal spawns

    _spawnTimer -= dt;
    if (_spawnTimer <= 0) {
      _spawnTimer = max(0.28, 1.0 - stage * 0.13);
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

  void _spawnNormal() {
    final hpScale = 1 + elapsed / 55;
    // composition by stage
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
    _spawn(type, hpScale);
  }

  void _spawn(MonsterType type, double hpScale) {
    final pos = _edgeSpawn();
    switch (type) {
      case MonsterType.grunt:
        add(Monster(
            position: pos,
            type: type,
            maxHp: 4 * hpScale,
            speed: 42,
            contactDamage: 8,
            gemKind: GemKind.small));
        break;
      case MonsterType.runner:
        add(Monster(
            position: pos,
            type: type,
            maxHp: 3 * hpScale,
            speed: 96,
            contactDamage: 6,
            gemKind: GemKind.small));
        break;
      case MonsterType.spitter:
        add(Monster(
            position: pos,
            type: type,
            maxHp: 6 * hpScale,
            speed: 46,
            contactDamage: 8,
            gemKind: GemKind.mid));
        break;
      case MonsterType.brute:
        add(Monster(
            position: pos,
            type: type,
            maxHp: 26 * hpScale,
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
    final pos = _edgeSpawn();
    add(Monster(
        position: pos,
        type: MonsterType.brute,
        maxHp: 40 * (1 + elapsed / 45),
        speed: 36,
        contactDamage: 18,
        gemKind: GemKind.big,
        gemCount: 3));
  }

  void _spawnBoss() {
    _bossSpawned = true;
    // boss appears -> clear the field, mirroring the source game
    children.whereType<Monster>().forEach((m) => m.removeFromParent());
    add(Monster(
        position: Vector2(size.x / 2, 60),
        type: MonsterType.boss,
        maxHp: 1400,
        speed: 34,
        contactDamage: 26,
        gemKind: GemKind.big,
        gemCount: 18));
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

  List<Monster> nearestEnemies(Vector2 from, int n) {
    final list = children.whereType<Monster>().toList()
      ..sort((a, b) => a.position
          .distanceToSquared(from)
          .compareTo(b.position.distanceToSquared(from)));
    return list.take(n).toList();
  }

  Monster? randomEnemy() {
    final list = children.whereType<Monster>().toList();
    if (list.isEmpty) return null;
    return list[rng.nextInt(list.length)];
  }

  List<Monster> randomEnemies(int n) {
    final list = children.whereType<Monster>().toList()..shuffle(rng);
    return list.take(n).toList();
  }

  // ---------------------------------------------------------------- gems/xp
  void playSfx(String name) => GameAudio.sfx(name);

  void spawnGem(Vector2 position, GemKind kind) =>
      add(Gem(position: position, kind: kind));

  void collectGem(Gem gem) {
    final gained = (gemXp(gem.kind) * player.expAdditional / 100).round();
    expN.value += gained;
    GameAudio.sfx('gem');
    _checkLevelUp();
  }

  void _checkLevelUp() {
    if (phase == GamePhase.levelup) return;
    while (expN.value >= expMaxN.value) {
      expN.value -= expMaxN.value;
      levelN.value++;
      expMaxN.value = 50 * levelN.value;
      _queuedLevelUps++;
    }
    if (_queuedLevelUps > 0) _openLevelUp();
  }

  void _openLevelUp() {
    phase = GamePhase.levelup;
    offers.value = _generateOffers();
    GameAudio.sfx('levelup');
    overlays.add('levelup');
    pauseEngine();
  }

  List<LevelUpOffer> _generateOffers() {
    final pool = <LevelUpOffer>[];
    for (final w in kWeapons) {
      final lvl = player.levelOf(w.id);
      if (lvl == 0) {
        if (player.weaponCount < 6) pool.add(LevelUpOffer(w, 1, isNew: true));
      } else if (lvl < w.maxLevel) {
        pool.add(LevelUpOffer(w, lvl + 1));
      }
    }
    for (final a in kAccessories) {
      final lvl = player.levelOf(a.id);
      if (lvl == 0) {
        if (player.accessoryCount < 6) pool.add(LevelUpOffer(a, 1, isNew: true));
      } else if (lvl < a.maxLevel) {
        pool.add(LevelUpOffer(a, lvl + 1));
      }
    }
    pool.shuffle(rng);
    final count = (rng.nextInt(100) < player.luck) ? 4 : 3;
    return pool.take(count).toList();
  }

  void chooseOffer(LevelUpOffer offer) {
    if (offer.def.isWeapon) {
      player.acquireWeapon(offer.def.id);
    } else {
      player.acquireAccessory(offer.def.id);
    }
    inventoryVersion.value++;
    _queuedLevelUps--;
    if (_queuedLevelUps > 0) {
      offers.value = _generateOffers();
      GameAudio.sfx('levelup');
    } else {
      overlays.remove('levelup');
      phase = GamePhase.playing;
      resumeEngine();
    }
  }

  // ---------------------------------------------------------------- combat
  void damagePlayer(int amount) {
    if (phase != GamePhase.playing) return;
    final dmg = max(1, amount - player.defence);
    hpN.value = (hpN.value - dmg).clamp(0, maxHpN.value);
    GameAudio.sfx('hurt');
    if (hpN.value <= 0) _gameOver();
  }

  void onMonsterKilled(Monster m) {
    killN.value++;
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
