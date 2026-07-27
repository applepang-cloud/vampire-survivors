import 'dart:io';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flame_game/zombie_game.dart';
import 'package:flame_game/components/monster.dart';
import 'package:flame_game/components/gem.dart';

void main() {
  testWithGame<ZombieGame>('render a scene to PNG', ZombieGame.new,
      (game) async {
    await game.ready();
    for (final name in [
      'start',
      'hud',
      'levelup',
      'chest',
      'clear',
      'gameover',
      'victory'
    ]) {
      game.overlays.addEntry(name, (context, g) => const SizedBox());
    }
    game.startGame();
    await game.ready();

    final center = game.size / 2;
    game.player.position = center;

    Monster m(MonsterType t, Vector2 pos, double hp, double spd) => Monster(
        position: pos,
        type: t,
        maxHp: hp,
        speed: spd,
        contactDamage: 8,
        gemKind: GemKind.small);

    game.add(m(MonsterType.grunt, center + Vector2(-90, -40), 5, 40));
    game.add(m(MonsterType.runner, center + Vector2(90, -50), 3, 90));
    game.add(m(MonsterType.spitter, center + Vector2(120, 40), 6, 40));
    game.add(m(MonsterType.brute, center + Vector2(-120, 50), 30, 30));
    game.add(m(MonsterType.shade, center + Vector2(0, 110), 50, 60));
    game.add(m(MonsterType.boss, center + Vector2(0, -130), 1000, 30));
    game.add(Monster(
        position: center + Vector2(-170, -110),
        type: MonsterType.boss,
        maxHp: 99999,
        speed: 120,
        contactDamage: 99999,
        gemKind: GemKind.big,
        gemChance: 0,
        isReaper: true));
    game.spawnGem(center + Vector2(-40, 30), GemKind.small);
    game.spawnGem(center + Vector2(40, 30), GemKind.mid);
    game.spawnGem(center + Vector2(0, 60), GemKind.big);
    await game.ready();

    for (var i = 0; i < 4; i++) {
      game.update(0.016);
    }

    const win = 520.0;
    const scale = 2.2;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(const Rect.fromLTWH(0, 0, win, win),
        Paint()..color = game.backgroundColor());
    canvas.translate(win / 2, win / 2);
    canvas.scale(scale);
    canvas.translate(-center.x, -center.y);
    game.render(canvas);
    final picture = recorder.endRecording();
    final image = await picture.toImage(win.toInt(), win.toInt());
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('test/preview_scene.png')
        .writeAsBytes(bytes!.buffer.asUint8List());
    expect(File('test/preview_scene.png').existsSync(), isTrue);
  });
}
