import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../zombie_game.dart';
import '../pixel_art.dart';
import '../stats.dart';
import '../characters.dart';
import 'weapons.dart';

/// 플레이어: 선택한 여캐릭터의 외모(픽셀 팔레트)로 싸운다.
/// VS 곱연산 스탯(무적/방어/재생/이속/자석) 보유, 조작은 이동뿐.
class Player extends PositionComponent
    with HasGameReference<ZombieGame>, CollisionCallbacks {
  Player({required GirlDef girl})
      : frames = makeGirlFrames(
            hair: girl.hair,
            top: girl.top,
            skirt: girl.skirt,
            shoes: girl.shoes),
        super(
          size: Vector2.all(28),
          anchor: Anchor.center,
          priority: 10,
        );

  final List<PixelSprite> frames; // [idle, stride]

  static const double _pixel = 2.6;
  static const double baseSpeed = 180; // VS 원작 3px/frame ≈ 180/s

  double _animT = 0; // walk-cycle timer
  bool _moving = false;
  double _invuln = 0; // 피격 후 0.5s 무적
  bool facingLeft = false;
  final Vector2 lastMoveDir = Vector2(1, 0);

  double get moveSpeed => baseSpeed * game.stats.moveMult;
  double get pickupRadius => game.stats.magnet;
  bool get invulnerable => _invuln > 0;

  // ---- 인벤토리 ----
  final Map<String, WeaponBase> weapons = {}; // id -> 무기 (level/evolved 보유)
  final Map<String, int> passives = {}; // 장신구 id -> level

  int weaponLevel(String id) => weapons[id]?.level ?? 0;
  bool isEvolved(String id) => weapons[id]?.evolved ?? false;
  int passiveLevel(String id) => passives[id] ?? 0;

  /// HUD 표시용 통합 레벨 맵
  Map<String, int> get skillLevels => {
        for (final e in weapons.entries) e.key: e.value.level,
        ...passives,
      };

  @override
  Future<void> onLoad() async {
    add(CircleHitbox(radius: 12, anchor: Anchor.center, position: size / 2));
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_invuln > 0) _invuln -= dt;

    final keys = game.keysPressed;
    final dir = Vector2.zero();
    if (keys.contains(LogicalKeyboardKey.keyW) ||
        keys.contains(LogicalKeyboardKey.arrowUp)) {
      dir.y -= 1;
    }
    if (keys.contains(LogicalKeyboardKey.keyS) ||
        keys.contains(LogicalKeyboardKey.arrowDown)) {
      dir.y += 1;
    }
    if (keys.contains(LogicalKeyboardKey.keyA) ||
        keys.contains(LogicalKeyboardKey.arrowLeft)) {
      dir.x -= 1;
    }
    if (keys.contains(LogicalKeyboardKey.keyD) ||
        keys.contains(LogicalKeyboardKey.arrowRight)) {
      dir.x += 1;
    }
    if (dir.x < 0) facingLeft = true;
    if (dir.x > 0) facingLeft = false;
    _moving = !dir.isZero();
    if (_moving) {
      dir.normalize();
      lastMoveDir.setFrom(dir);
      position += dir * moveSpeed * dt; // 무한 맵 — 경계 없음, 카메라가 따라온다
      _animT += dt;
    } else {
      _animT = 0;
    }
  }

  /// 피격 시도 — 무적이면 무시. 성공 시 0.5초 무적 시작.
  bool tryHit() {
    if (_invuln > 0) return false;
    _invuln = 0.5;
    return true;
  }

  /// 장신구 변화 반영 (최대체력 증가분은 즉시 회복)
  void applyStats(PlayerStats s) {
    final newMax = 100 * s.maxHpMult;
    if (newMax > game.maxHpN.value) {
      game.hpN.value =
          (game.hpN.value + newMax - game.maxHpN.value).clamp(0, newMax);
    }
    game.maxHpN.value = newMax;
  }

  // ---- 인벤토리 성장 ----
  void acquireWeapon(String id) {
    final existing = weapons[id];
    if (existing != null) {
      existing.level++;
      existing.onLevelChanged();
    } else {
      final w = createWeapon(id, 1);
      weapons[id] = w;
      game.add(w);
    }
  }

  void acquirePassive(String id) {
    passives[id] = (passives[id] ?? 0) + 1;
  }

  /// 진화 발동 (보물상자에서)
  void evolveWeapon(String id) {
    final w = weapons[id];
    if (w == null) return;
    w.evolved = true;
    w.onLevelChanged();
  }

  @override
  void render(Canvas canvas) {
    final frame =
        _moving ? frames[(_animT / 0.14).floor() % frames.length] : frames[0];
    final bob = (_moving && frame == frames[1]) ? -2.0 : 0.0;
    canvas.save();
    canvas.translate(size.x / 2, size.y / 2 + bob);
    if (facingLeft) canvas.scale(-1, 1);
    // 무적 중엔 깜빡임
    final blink = _invuln > 0 && (_invuln * 20).floor().isEven;
    frame.render(canvas, _pixel,
        tint: blink ? const Color(0x66FFFFFF) : null);
    canvas.restore();
  }
}
