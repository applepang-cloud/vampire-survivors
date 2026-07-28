import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../zombie_game.dart';

/// VS식 무한 평원 배경 — 카메라 가시 영역에 맞춰 격자+체커를 계속 그린다.
/// (뱀서 1스테이지 Mad Forest처럼 맵은 사실상 무한)
class GridBackground extends Component with HasGameReference<ZombieGame> {
  GridBackground() : super(priority: -10);

  static const double cell = 48;

  final _line = Paint()
    ..color = const Color(0xFF1e2530)
    ..strokeWidth = 1;
  final _checker = Paint()..color = const Color(0xFF161b24);

  @override
  void render(Canvas canvas) {
    final rect = game.camera.visibleWorldRect.inflate(cell * 2);
    final x0 = (rect.left / cell).floor();
    final x1 = (rect.right / cell).ceil();
    final y0 = (rect.top / cell).floor();
    final y1 = (rect.bottom / cell).ceil();

    // 체커 무늬 (은은한 바닥 타일 느낌)
    for (var gx = x0; gx < x1; gx++) {
      for (var gy = y0; gy < y1; gy++) {
        if ((gx + gy).isOdd) {
          canvas.drawRect(
              Rect.fromLTWH(gx * cell, gy * cell, cell, cell), _checker);
        }
      }
    }
    // 격자선
    for (var gx = x0; gx <= x1; gx++) {
      canvas.drawLine(Offset(gx * cell, rect.top),
          Offset(gx * cell, rect.bottom), _line);
    }
    for (var gy = y0; gy <= y1; gy++) {
      canvas.drawLine(Offset(rect.left, gy * cell),
          Offset(rect.right, gy * cell), _line);
    }
  }
}
