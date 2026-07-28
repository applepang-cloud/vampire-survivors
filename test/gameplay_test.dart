import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flame_game/zombie_game.dart';
import 'package:flame_game/characters.dart';
import 'package:flame_game/components/player.dart';
import 'package:flame_game/components/monster.dart';
import 'package:flame_game/components/gem.dart';
import 'package:flame_game/meta/meta.dart';

void registerOverlays(ZombieGame game) {
  for (final name in [
    'start',
    'select',
    'story',
    'hud',
    'levelup',
    'chest',
    'pause',
    'clear',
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
    expect(game.cleared, isFalse);
    expect(game.timeScale, 1.0);
    expect(game.world.children.whereType<Player>().length, 1);
    // 선택된 캐릭터의 시작 무기 1개
    expect(game.player.weaponLevel(game.selectedGirl.weaponId), 1);
  });

  testWithGame<ZombieGame>('each girl starts with her own weapon',
      ZombieGame.new, (game) async {
    await game.ready();
    registerOverlays(game);
    for (final g in kGirls) {
      game.selectedGirl = g;
      game.startGame();
      await game.ready();
      expect(game.player.weaponLevel(g.weaponId), 1,
          reason: '${g.name} should start with ${g.weaponId}');
      expect(game.player.weapons.length, 1);
      expect(game.player.frames.length, 2); // 캐릭터별 걷기 프레임
      expect(game.selectedGirl.levelupLines, isNotEmpty);
    }
  });

  testWithGame<ZombieGame>('every girl has a unique 2-choice story',
      ZombieGame.new, (game) async {
    await game.ready();
    final seenLines = <String>{};
    for (final g in kGirls) {
      expect(g.story, isNotEmpty, reason: '${g.name} 스토리 없음');
      final choices = g.story.where((b) => b.isChoice).toList();
      expect(choices.length, greaterThanOrEqualTo(2),
          reason: '${g.name} 2지선다 부족');
      for (final c in choices) {
        expect(c.choices!.length, 2); // 정확히 2지선다
        for (final ch in c.choices!) {
          expect(ch.reply, isNotEmpty);
        }
      }
      // 캐릭터마다 다른 대화인지 (첫 대사가 서로 달라야 함)
      expect(seenLines.add(g.story.first.line!), isTrue,
          reason: '${g.name} 첫 대사가 다른 캐릭터와 중복');
      // 전투 이벤트 대사 4종
      for (final k in ['swarm', 'ring', 'boss', 'reaper']) {
        expect(g.eventLines[k], isNotEmpty, reason: '${g.name} $k 대사 없음');
      }
    }
  });

  testWithGame<ZombieGame>(
      'weapons are twice as likely while fewer than 3 are owned',
      ZombieGame.new, (game) async {
    await boot(game); // 무기 1종 보유
    var fewWeapon = 0, fewTotal = 0;
    for (var i = 0; i < 400; i++) {
      for (final o in game.buildOptions()) {
        fewTotal++;
        if (o.isWeapon) fewWeapon++;
      }
    }
    // 무기 3종 보유 상태로 만들고 다시 샘플
    game.player.acquireWeapon('axe');
    game.player.acquireWeapon('bible');
    var manyWeapon = 0, manyTotal = 0;
    for (var i = 0; i < 400; i++) {
      for (final o in game.buildOptions()) {
        manyTotal++;
        if (o.isWeapon) manyWeapon++;
      }
    }
    final fewRatio = fewWeapon / fewTotal;
    final manyRatio = manyWeapon / manyTotal;
    // 가중 2배: 10/24≈42% vs 5/19≈26%
    expect(fewRatio, greaterThan(manyRatio + 0.08),
        reason: '무기 3종 미만에서 무기 등장률이 더 높아야 함 '
            '(few=$fewRatio, many=$manyRatio)');
    expect(fewRatio, greaterThan(0.35));
  });

  testWithGame<ZombieGame>('monsters spawn naturally and reach the player',
      ZombieGame.new, (game) async {
    await boot(game);
    for (var i = 0; i < 120; i++) {
      game.update(0.1); // 12초 경과
      // ignore: invalid_use_of_internal_member
    }
    await game.ready();
    final monsters = game.world.children.whereType<Monster>().toList();
    expect(monsters.length, greaterThanOrEqualTo(5),
        reason: '워밍업 단계에서 몹이 자연 스폰되어야 함');
    // 스폰 위치가 화면 시야 근처(가장자리 바로 밖)여야 금방 도착한다
    final maxDist = monsters
        .map((m) => m.position.distanceTo(game.player.position))
        .reduce((a, b) => a > b ? a : b);
    expect(maxDist, lessThan(700),
        reason: '스폰 지점이 너무 멀면 적이 안 나오는 것처럼 보임');
  });

  testWithGame<ZombieGame>('30-min script phase table', ZombieGame.new,
      (game) async {
    await boot(game);
    final s = game.spawner;
    expect(s.phaseForTime(0), 0); // 워밍업
    expect(s.phaseForTime(100), 1); // 첫 분보스
    expect(s.phaseForTime(320), 3); // 약졸 스파이크
    expect(s.phaseForTime(560), 5); // 커트라인
    expect(s.phaseForTime(700), 6); // 진화 개방
    expect(s.phaseForTime(1000), 8); // 소강
    expect(s.phaseForTime(1470), 10); // 프리보스 램프
    expect(s.phaseForTime(1600), 11); // 스테이지 보스 페이즈
    expect(s.phaseForTime(1750), 12); // 최대 물량
    expect(s.phaseForTime(1900), 13); // 계속 도전
  });

  testWithGame<ZombieGame>('swarm rush charges in a fixed direction',
      ZombieGame.new, (game) async {
    await boot(game);
    final before = game.world.children.whereType<Monster>().length;
    game.spawner.spawnSwarm();
    await game.ready();
    final swarm = game.world.children
        .whereType<Monster>()
        .where((m) => m.chargeDir != null)
        .toList();
    expect(swarm.length, 60); // 20열 × 3행
    expect(game.world.children.whereType<Monster>().length, before + 60);
    expect(swarm.first.maxHp, 1);
    expect(swarm.first.lifespan, isNotNull);
  });

  testWithGame<ZombieGame>('ring event surrounds with a timed circle',
      ZombieGame.new, (game) async {
    await boot(game);
    game.spawner.spawnRing();
    await game.ready();
    final ring = game.world.children
        .whereType<Monster>()
        .where((m) => m.lifespan != null && m.chargeDir == null)
        .toList();
    expect(ring.length, 26);
    expect(ring.first.speed, 16);
  });

  testWithGame<ZombieGame>(
      'stage boss kill unlocks hyper and drops a guaranteed chest',
      ZombieGame.new, (game) async {
    await boot(game);
    game.spawner.spawnStageBoss();
    await game.ready();
    final boss =
        game.world.children.whereType<Monster>().firstWhere((m) => m.isStageBoss);
    boss.takeDamage(999999);
    await game.ready();
    expect(game.meta.hyperUnlocked, isTrue);
    expect(game.world.children.whereType<TreasureChest>().length, 1);
    expect(game.world.children.whereType<GoldCoin>().length, greaterThanOrEqualTo(10));
  });

  testWithGame<ZombieGame>('reaper is effectively immortal', ZombieGame.new,
      (game) async {
    await boot(game);
    game.spawner.spawnReaper();
    await game.ready();
    final reaper =
        game.world.children.whereType<Monster>().firstWhere((m) => m.isReaper);
    final hp0 = reaper.hp;
    reaper.takeDamage(99999); // 피해 1로 캡
    expect(reaper.hp, hp0 - 1);
    expect(reaper.hitByStatic(99999), isTrue);
    expect(reaper.hp, hp0 - 2);
  });

  testWithGame<ZombieGame>('turbo mode doubles time and boosts exp',
      ZombieGame.new, (game) async {
    await game.ready();
    registerOverlays(game);
    game.meta.turboUnlocked = true;
    game.modeTurbo = true;
    game.startGame();
    await game.ready();
    expect(game.timeScale, 2.0);
    game.gainExp(40); // ×1.25 = 50 → 레벨업
    expect(game.levelN.value, 2);
  });

  testWithGame<ZombieGame>('endless mode loops the script without clearing',
      ZombieGame.new, (game) async {
    await game.ready();
    registerOverlays(game);
    game.meta.endlessUnlocked = true;
    game.modeEndless = true;
    game.startGame();
    await game.ready();
    game.elapsed = ZombieGame.kRunSeconds + 30;
    game.update(0.016);
    expect(game.cleared, isFalse); // 클리어 없음
    expect(game.endlessCycle, 1);
    expect(game.cycleTime, lessThan(60));
    expect(game.waveHpMult, greaterThan(1.9)); // 사이클 ×2 반영
  });

  testWithGame<ZombieGame>(
      'reaching 30:00 clears, then reapers arrive on continue',
      ZombieGame.new, (game) async {
    await boot(game);
    game.elapsed = ZombieGame.kRunSeconds - 0.1;
    game.update(0.2);
    expect(game.cleared, isTrue);
    expect(game.phase, GamePhase.clear);
    expect(game.meta.endlessUnlocked, isTrue);

    game.continueAfterClear();
    expect(game.phase, GamePhase.playing);
    game.update(0.05); // 스포너가 사신 투입
    await game.ready();
    expect(game.world.children.whereType<Monster>().any((m) => m.isReaper), isTrue);

    // 클리어 후 사망해도 승리 화면 (VS 규칙)
    game.damagePlayer(99999);
    expect(game.phase, GamePhase.won);
  });

  testWithGame<ZombieGame>('pause toggles and quit returns to lobby',
      ZombieGame.new, (game) async {
    await boot(game);
    game.togglePause();
    expect(game.phase, GamePhase.paused);
    game.togglePause();
    expect(game.phase, GamePhase.playing);

    game.togglePause();
    game.quitToLobby();
    expect(game.phase, GamePhase.menu);
    await game.ready(); // 제거 큐 처리 대기
    // 런 정리: 몬스터/플레이어 제거
    expect(game.world.children.whereType<Monster>().isEmpty, isTrue);
    expect(game.world.children.whereType<Player>().isEmpty, isTrue);
  });

  testWithGame<ZombieGame>('meta unlock persists through save/load',
      ZombieGame.new, (game) async {
    await boot(game);
    game.meta.hyperUnlocked = true;
    game.meta.save();
    final loaded = MetaProgress.load();
    expect(loaded.hyperUnlocked, isTrue);
  });

  testWithGame<ZombieGame>(
      'collecting a big gem levels up with the 1.3x curve', ZombieGame.new,
      (game) async {
    await boot(game);
    game.player.position = Vector2(400, 300);
    game.spawnGem(Vector2(400, 300), GemKind.big);
    await game.ready();
    for (var i = 0; i < 4; i++) {
      game.update(0.05);
    }
    expect(game.levelN.value, 2);
    expect(game.expMaxN.value, closeTo(65, 0.001));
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
    game.rerollUpgrades();
    expect(game.rerollsLeft, 1);
    final banishKey = game.offers.value.first.key;
    game.banishUpgrade(game.offers.value.first);
    expect(game.banished.contains(banishKey), isTrue);
    expect(game.offers.value.any((o) => o.key == banishKey), isFalse);
    game.skipUpgrade();
    expect(game.phase, GamePhase.playing);
  });

  testWithGame<ZombieGame>(
      'static hits respect the per-monster 0.5s cooldown', ZombieGame.new,
      (game) async {
    await boot(game);
    final z = grunt(Vector2(300, 300), hp: 100);
    game.world.add(z);
    await game.ready();
    expect(z.hitByStatic(10), isTrue);
    expect(z.hitByStatic(10), isFalse);
    expect(z.hp, 90);
    for (var i = 0; i < 12; i++) {
      z.update(0.05);
    }
    expect(z.hitByStatic(10), isTrue);
    expect(z.hp, 80);
  });

  testWithGame<ZombieGame>('armor and invulnerability gate damage',
      ZombieGame.new, (game) async {
    await boot(game);
    for (var i = 0; i < 5; i++) {
      game.player.acquirePassive('armor');
    }
    game.recomputeStats();
    game.damagePlayer(3);
    expect(game.hpN.value, 99); // max(1, 3-5)
    game.damagePlayer(50);
    expect(game.hpN.value, 99); // 무적
    game.player.update(0.6);
    game.damagePlayer(50);
    expect(game.hpN.value, 54); // 50-5
  });

  testWithGame<ZombieGame>(
      'max-level weapon + matching passive evolves from a chest',
      ZombieGame.new, (game) async {
    await game.ready();
    registerOverlays(game);
    game.selectedGirl = kGirlById['hana']!; // 시작 무기: 마법봉
    game.startGame();
    await game.ready();
    for (var i = 0; i < 7; i++) {
      game.player.acquireWeapon('magicwand'); // Lv.1 → Lv.8
    }
    game.player.acquirePassive('bracer');
    expect(game.evolveEligible(), 'magicwand');
    game.openChest();
    expect(game.player.isEvolved('magicwand'), isTrue);
    game.closeChest();
    expect(game.phase, GamePhase.playing);
  });

  testWithGame<ZombieGame>('losing all health before clear = game over',
      ZombieGame.new, (game) async {
    await boot(game);
    game.damagePlayer(9999);
    expect(game.hpN.value, 0);
    expect(game.phase, GamePhase.lost);
  });
}
