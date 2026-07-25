import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flame_game/zombie_game.dart';
import 'package:flame_game/components/player.dart';
import 'package:flame_game/components/monster.dart';
import 'package:flame_game/components/gem.dart';

void registerOverlays(ZombieGame game) {
  for (final name in ['start', 'hud', 'levelup', 'gameover', 'victory']) {
    game.overlays.addEntry(name, (context, g) => const SizedBox());
  }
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
  testWithGame<ZombieGame>('startGame sets up a fresh run', ZombieGame.new,
      (game) async {
    await game.ready();
    registerOverlays(game);
    game.startGame();
    await game.ready();

    expect(game.phase, GamePhase.playing);
    expect(game.levelN.value, 1);
    expect(game.hpN.value, 100);
    expect(game.children.whereType<Player>().length, 1);
    // starting weapon
    expect(game.player.weapons.containsKey('magicwand'), isTrue);
  });

  testWithGame<ZombieGame>('a monster chases the player', ZombieGame.new,
      (game) async {
    await game.ready();
    registerOverlays(game);
    game.startGame();
    await game.ready();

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
    await game.ready();
    registerOverlays(game);
    game.startGame();
    await game.ready();

    final z = grunt(Vector2(300, 300), hp: 1);
    game.add(z);
    await game.ready();

    expect(game.killN.value, 0);
    z.takeDamage(5);
    await game.ready();
    expect(game.killN.value, 1);
    expect(game.children.whereType<Gem>().length, greaterThan(0));
  });

  testWithGame<ZombieGame>('collecting exp triggers a level-up choice',
      ZombieGame.new, (game) async {
    await game.ready();
    registerOverlays(game);
    game.startGame();
    await game.ready();

    // big gem = 10xp; need 50 -> drop several on top of the player
    game.player.position = Vector2(400, 300);
    for (var i = 0; i < 6; i++) {
      game.spawnGem(Vector2(400, 300), GemKind.big);
    }
    await game.ready();
    for (var i = 0; i < 10; i++) {
      game.update(0.05);
    }

    expect(game.levelN.value, greaterThan(1));
    expect(game.phase, GamePhase.levelup);
    expect(game.offers.value.isNotEmpty, isTrue);

    final before = game.player.skillLevels.length +
        (game.player.weapons['magicwand']?.level ?? 0);
    game.chooseOffer(game.offers.value.first);
    final after = game.player.skillLevels.length +
        (game.player.weapons['magicwand']?.level ?? 0);
    expect(after, greaterThanOrEqualTo(before));
  });

  testWithGame<ZombieGame>('losing all health ends the run', ZombieGame.new,
      (game) async {
    await game.ready();
    registerOverlays(game);
    game.startGame();
    await game.ready();

    game.damagePlayer(9999);
    expect(game.hpN.value, 0);
    expect(game.phase, GamePhase.lost);
  });
}
