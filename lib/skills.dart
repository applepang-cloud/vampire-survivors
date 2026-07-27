// VS 방식 무기 데이터층 (COMBAT_SYSTEM.md 이식):
// 무기 6종 × 레벨 1~8 테이블 + 치명/넉백 + 진화 조합.
// 장신구는 stats.dart의 kPassives(14종)를 사용한다.

const int kMaxWeaponLevel = 8;
const int kMaxWeaponSlots = 6;
const int kMaxPassiveSlots = 6;

class WeaponDef {
  const WeaponDef(this.id, this.name, this.emoji, this.desc);
  final String id;
  final String name;
  final String emoji;
  final String desc;
}

const List<WeaponDef> kWeapons = [
  WeaponDef('magicwand', '마법봉', '🪄', '가장 가까운 적에게 발사'),
  WeaponDef('whip', '채찍', '🔗', '좌우를 넓게 휩쓴다'),
  WeaponDef('axe', '도끼', '🪓', '포물선으로 던져 관통'),
  WeaponDef('firewand', '화염봉', '🔥', '무작위 적을 향해 날아간다'),
  WeaponDef('bible', '성경', '📖', '주위를 회전하며 보호'),
  WeaponDef('lightning', '번개', '⚡', '무작위 적을 강타'),
];

final Map<String, WeaponDef> kWeaponById = {for (final w in kWeapons) w.id: w};

/// 무기 레벨별 능력치 (l = lvl-1)
class WStats {
  const WStats(this.damage, this.cooldown, this.scale, this.count);
  final double damage;
  final double cooldown; // 초 (0 = 상시형)
  final double scale; // 크기 배율 (area 곱 전)
  final int count;
}

WStats weaponStats(String id, int lvl) {
  final l = lvl - 1;
  double lo(double v, double m) => v < m ? m : v;
  switch (id) {
    case 'magicwand': // 화살 역할: 최근접 조준 dynamic
      return WStats(10 + l * 6, lo(1.0 - l * 0.1, 0.2), 1.0, 1 + l ~/ 2);
    case 'axe': // 포물선 관통
      return WStats(
          12 + l * 7, lo(1.4 - l * 0.12, 0.5), 1.0 + l * 0.08, 1 + (l + 1) ~/ 2);
    case 'whip': // 좌우 고정 static
      return WStats(
          10 + l * 8, lo(1.0 - l * 0.08, 0.4), 1.0 + l * 0.13, 1 + l ~/ 3);
    case 'firewand': // 무작위 몹 조준 dynamic
      return WStats(
          20 + l * 10, lo(1.0 - l * 0.08, 0.4), 1.0 + l * 0.12, 1 + l ~/ 3);
    case 'lightning': // 무작위 몹 강타 static
      return WStats(10 + l * 7, lo(1.0 - l * 0.08, 0.4), 1.0, 1 + l ~/ 2);
    case 'bible': // 상시 궤도 static, 개수 = 레벨
      return WStats(10 + l * 5, 0, 1.0 + l * 0.1, lvl);
    default:
      throw ArgumentError('unknown weapon $id');
  }
}

/// 무기 기본 치명타 확률 (행운 곱, 성공 시 피해 ×2)
const Map<String, double> kWeaponCrit = {
  'magicwand': 0.05,
  'axe': 0.05,
  'whip': 0.0,
  'firewand': 0.0,
  'lightning': 0.0,
  'bible': 0.0,
};

/// 무기별 넉백 강도
const Map<String, double> kWeaponKnock = {
  'magicwand': 90,
  'axe': 90,
  'whip': 50,
  'firewand': 130,
  'lightning': 0,
  'bible': 150,
};

/// 진화: 만렙(8) 무기 + 지정 장신구 보유 → 보물상자에서 발동
class EvoDef {
  const EvoDef(this.passiveId, this.name, this.emoji, this.desc);
  final String passiveId;
  final String name;
  final String emoji;
  final String desc;
}

const Map<String, EvoDef> kEvolutions = {
  'whip': EvoDef('hollowheart', '피의 눈물', '🩸', '치명타가 터지고 명중 시 체력 회복'),
  'magicwand': EvoDef('bracer', '천 개의 칼날', '⚔️', '적을 관통하는 마탄 폭풍'),
  'axe': EvoDef('candelabra', '죽음의 나선', '🌀', '8방향으로 회전하며 관통'),
  'firewand': EvoDef('spinach', '지옥불', '☄️', '거대한 화염구가 모든 것을 관통'),
  'lightning': EvoDef('duplicator', '뇌운 고리', '🌩️', '번개가 두 배로 강타'),
  'bible': EvoDef('armor', '수호자의 서약', '✨', '더 크고 빠른 수호의 책'),
};

/// 레벨업 선택지 한 칸
class LevelUpOffer {
  LevelUpOffer({
    required this.key,
    required this.title,
    required this.desc,
    required this.emoji,
    required this.isWeapon,
    required this.levelLabel,
    required this.apply,
  });
  final String key; // 지우기(banish) 식별자
  final String title;
  final String desc;
  final String emoji;
  final bool isWeapon;
  final String levelLabel;
  final void Function() apply;
}
