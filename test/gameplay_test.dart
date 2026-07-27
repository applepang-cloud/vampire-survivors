import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flame_game/zombie_game.dart';
import 'package:flame_game/components/player.dart';
import 'package:flame_game/components/monster.dart';
import 'package:flame_game/components/gem.dart';

void registerOverlays(ZombieGame game) {
  for (final name in [
    'start',
    'hud',
    'levelup',
    'chest',
    'gameover',
    'victory'
  ]) {
    game.overlays.addEntry(name, (context, g) => const SizedBox());
  }
}

Future<ZombieGame> boot(ZombieGame game) async {
  await game.ready();
  registerOverlays(game);
  game.startGame();
  await game.ready();
  return game;
}

Monster grunt(Vector2 pos, {double hp = 5, double speed = 40}) => Monster(
      position: pos,
      type: MonsterType.grunt,
      maxHp: hp,
      speed: speed,
      contactDamage: 8,
      gemKind: GemKind.small,
    );

void main() {
  testWithGame<ZombieGame>('startGame sets up a fresh VS run', ZombieGame.new,
      (game) async {
    await boot(game);
    expect(game.phase, GamePhase.playing);
    expect(game.levelN.value, 1);
    expect(game.expMaxN.value, 50);
    expect(game.hpN.value, 100);
    expect(game.goldN.value, 0);
    expect(game.children.whereType<Player>().length, 1);
    expect(game.player.weaponLevel('magicwand'), 1); // 시작 무기
    expect(game.stats.might, 1);
  });

  testWithGame<ZombieGame>('a monster chases the player', ZombieGame.new,
      (game) async {
    await boot(game);
    game.player.position = Vector2(250, 250);
    final z = grunt(Vector2(0, 0), hp: 999, speed: 100);
    game.add(z);
    await game.ready();
    final before = z.position.distanceTo(game.player.position);
    for (var i = 0; i < 10; i++) {
      game.update(0.1);
    }
    expect(z.position.distanceTo(game.player.position), lessThan(before));
  });

  testWithGame<ZombieGame>('killing a monster drops a gem and counts a kill',
      ZombieGame.new, (game) async {
    await boot(game);
    final z = grunt(Vector2(300, 300), hp: 1);
    game.add(z);
    await game.ready();
    z.takeDamage(5);
    await game.ready();
    expect(game.killN.value, 1);
    expect(game.children.whereType<Gem>().length, greaterThan(0));
  });

  testWithGame<ZombieGame>(
      'collecting a big gem levels up with the 1.3x curve', ZombieGame.new,
      (game) async {
    await boot(game);
    game.player.position = Vector2(400, 300);
    game.spawnGem(Vector2(400, 300), GemKind.big); // 60xp >= 50
    await game.ready();
    for (var i = 0; i < 4; i++) {
      game.update(0.05);
    }
    expect(game.levelN.value, 2);
    expect(game.expMaxN.value, closeTo(65, 0.001)); // 50 × 1.3
    expect(game.phase, GamePhase.levelup);
    expect(game.offers.value.length, inInclusiveRange(3, 4));

    game.chooseOffer(game.offers.value.first);
    expect(game.phase, GamePhase.playing);
  });

  testWithGame<ZombieGame>('reroll, skip and banish consume charges',
      ZombieGame.new, (game) async {
    await boot(game);
    game.gainExp(60);
    expect(game.phase, GamePhase.levelup);

    // reroll
    expect(game.rerollsLeft, 2);
    game.rerollUpgrades();
    expect(game.rerollsLeft, 1);
    expect(game.offers.value, isNotEmpty);

    // banish removes the option from this run
    final banishKey = game.offers.value.first.key;
    game.banishUpgrade(game.offers.value.first);
    expect(game.banishesLeft, 1);
    expect(game.banished.contains(banishKey), isTrue);
    expect(game.offers.value.any((o) => o.key == banishKey), isFalse);

    // skip closes the level-up
    game.skipUpgrade();
    expect(game.skipsLeft, 1);
    expect(game.phase, GamePhase.playing);
  });

  testWithGame<ZombieGame>(
      'static hits respect the per-monster 0.5s cooldown', ZombieGame.new,
      (game) async {
    await boot(game);
    final z = grunt(Vector2(300, 300), hp: 100);
    game.add(z);
    await game.ready();

    expect(z.hitByStatic(10), isTrue);
    expect(z.hp, 90);
    expect(z.hitByStatic(10), isFalse); // 쿨다운 중
    expect(z.hp, 90);

    for (var i = 0; i < 12; i++) {
      z.update(0.05); // 0.6s 경과
    }
    expect(z.hitByStatic(10), isTrue);
    expect(z.hp, 80);
  });

  testWithGame<ZombieGame>('armor reduces damage to a minimum of 1 and '
      'invulnerability gates repeat hits', ZombieGame.new, (game) async {
    await boot(game);
    for (var i = 0; i < 5; i++) {
      game.player.acquirePassive('armor');
    }
    game.recomputeStats();
    expect(game.stats.armor, 5);

    game.damagePlayer(3); // max(1, 3-5) = 1
    expect(game.hpN.value, 99);
    game.damagePlayer(50); // 무적 0.5s 중 — 무시
    expect(game.hpN.value, 99);

    game.player.update(0.6); // 무적 해제
    game.damagePlayer(50); // max(1, 50-5) = 45
    expect(game.hpN.value, 54);
  });

  testWithGame<ZombieGame>(
      'max-level weapon + matching passive evolves from a chest',
      ZombieGame.new, (game) async {
    await boot(game);
    for (var i = 0; i < 7; i++) {
      game.player.acquireWeapon('magicwand'); // Lv.8
    }
    expect(game.player.weaponLevel('magicwand'), 8);
    expect(game.evolveEligible(), isNull); // 장신구 없음
    game.player.acquirePassive('bracer');
    expect(game.evolveEligible(), 'magicwand');

    game.openChest();
    expect(game.phase, GamePhase.chest);
    expect(game.player.isEvolved('magicwand'), isTrue);
    expect(game.chestLines.first.contains('진화'), isTrue);
    game.closeChest();
    expect(game.phase, GamePhase.playing);
  });

  testWithGame<ZombieGame>('losing all health ends the run', ZombieGame.new,
      (game) async {
    await boot(game);
    game.damagePlayer(9999);
    expect(game.hpN.value, 0);
    expect(game.phase, GamePhase.lost);
  });
}
