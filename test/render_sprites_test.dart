import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flame_game/pixel_art.dart';
import 'package:flame_game/characters.dart';

Future<void> dump(
  PixelSprite sprite,
  String path, {
  double pixel = 14,
  Color bg = const Color(0xFF12161D),
}) async {
  final w = sprite.cols * pixel;
  final h = sprite.rowCount * pixel;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = bg);
  canvas.translate(w / 2, h / 2);
  sprite.render(canvas, pixel);
  final picture = recorder.endRecording();
  final image = await picture.toImage(w.ceil(), h.ceil());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  await File(path).writeAsBytes(bytes!.buffer.asUint8List());
}

/// Lays many sprites onto one labeled sheet for quick visual review.
Future<void> sheet(List<(String, PixelSprite, double)> items, String path) async {
  const cell = 120.0;
  const cols = 4;
  final rows = (items.length / cols).ceil();
  final w = cols * cell;
  final h = rows * cell;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF12161D));
  for (var i = 0; i < items.length; i++) {
    final (name, sprite, px) = items[i];
    final cx = (i % cols) * cell + cell / 2;
    final cy = (i ~/ cols) * cell + cell / 2;
    canvas.save();
    canvas.translate(cx, cy - 8);
    sprite.render(canvas, px);
    canvas.restore();
    final tp = TextPainter(
      text: TextSpan(
          text: name,
          style: const TextStyle(color: Color(0xB3FFFFFF), fontSize: 13)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(cx - tp.width / 2, cy + cell / 2 - 22));
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(w.ceil(), h.ceil());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  await File(path).writeAsBytes(bytes!.buffer.asUint8List());
}

void main() {
  test('dump sprite previews', () async {
    await dump(playerSprite, 'test/preview_player.png');
    await dump(zombieSprite, 'test/preview_zombie.png');
    // 여캐릭터 5명 걷기 프레임 시트
    final girlItems = <(String, PixelSprite, double)>[];
    for (final g in kGirls) {
      final frames = makeGirlFrames(
          hair: g.hair, top: g.top, skirt: g.skirt, shoes: g.shoes);
      girlItems.add(('${g.name}-idle', frames[0], 6));
      girlItems.add(('${g.name}-walk', frames[1], 6));
    }
    await sheet(girlItems, 'test/preview_girls.png');

    await sheet([
      ('topdown', playerSprite, 5),
      ('walk-idle', playerSideIdle, 7),
      ('walk-stride', playerSideStride, 7),
      ('grunt', zombieSprite, 5),
      ('runner', runnerSprite, 4),
      ('brute', bruteSprite, 6),
      ('spitter', spitterSprite, 6),
      ('boss', bossSprite, 5),
      ('gemS', gemSmall, 8),
      ('gemM', gemMid, 8),
      ('gemB', gemBig, 8),
      ('kunai', kunaiSprite, 8),
      ('rocket', rocketSprite, 8),
      ('acid', acidSprite, 10),
    ], 'test/preview_sheet.png');
    expect(File('test/preview_sheet.png').existsSync(), isTrue);
  });
}
