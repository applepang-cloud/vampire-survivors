/// 뱀파이어 서바이버즈의 능력치 체계 (C:\c_c\survivor COMBAT_SYSTEM.md 이식).
/// 모든 무기는 캐릭터 스탯(피해량/쿨타임/범위/탄속/지속/투사체수)을
/// 곱연산으로 공유한다.
library;

/// 장신구(패시브) 정의 — VS 대응 아이템 14종
class PassiveDef {
  const PassiveDef(this.id, this.name, this.emoji, this.desc, this.maxLevel);
  final String id;
  final String name;
  final String emoji;
  final String desc;
  final int maxLevel;
}

const List<PassiveDef> kPassives = [
  PassiveDef('spinach', '시금치', '🥬', '피해량 +10%', 5),
  PassiveDef('emptytome', '빈 책', '📖', '무기 쿨타임 -8%', 5),
  PassiveDef('candelabra', '촛대', '🕯️', '공격 범위 +10%', 5),
  PassiveDef('bracer', '팔 보호대', '💪', '투사체 속도 +10%', 5),
  PassiveDef('spellbinder', '주문속박기', '🔮', '지속시간 +10%', 5),
  PassiveDef('duplicator', '복제 반지', '💍', '투사체 수 +1', 2),
  PassiveDef('hollowheart', '검은 심장', '🖤', '최대 체력 +20%', 5),
  PassiveDef('pummarola', '붉은 심장', '🍅', '초당 체력 회복 +0.2', 5),
  PassiveDef('armor', '갑옷', '🥋', '받는 피해 -1', 5),
  PassiveDef('wings', '날개', '🪽', '이동 속도 +10%', 5),
  PassiveDef('attractorb', '매혹구', '🧲', '경험치 획득 반경 +20', 5),
  PassiveDef('crown', '왕관', '👑', '경험치 획득량 +8%', 5),
  PassiveDef('clover', '클로버', '🍀', '행운 +10% (4번째 선택지·치명타)', 5),
  PassiveDef('skull', '미치광이의 두개골', '💀',
      '저주: 적 스폰 +25%·체력 +20%, 경험치 +15%', 3),
];

final Map<String, PassiveDef> kPassiveById = {
  for (final p in kPassives) p.id: p
};

/// 캐릭터 종합 스탯 — 장신구 레벨로부터 산출 (전부 곱연산)
class PlayerStats {
  double might = 1; // 피해량 배율
  double cooldown = 1; // 쿨타임 배율 (하한 0.4)
  double area = 1; // 공격범위 배율
  double projSpeed = 1; // 투사체 속도 배율
  double duration = 1; // 지속시간 배율
  int amount = 0; // 추가 투사체 수
  double armor = 0; // 고정 피해 감소
  double recovery = 0; // 초당 체력 재생
  double maxHpMult = 1;
  double moveMult = 1;
  double magnet = 60; // 획득 반경(px)
  double growth = 1; // 경험치 배율
  double luck = 1; // 행운 (치명타·4번째 선택지)
  // 저주: 적 스폰·체력을 올리는 대신 경험치 가속 (리스크 교환)
  double curseSpawn = 1;
  double curseHp = 1;
  double curseExp = 1;

  static PlayerStats from(Map<String, int> p) {
    int l(String id) => p[id] ?? 0;
    final s = PlayerStats();
    s.might = 1 + 0.10 * l('spinach');
    s.cooldown = (1 - 0.08 * l('emptytome')).clamp(0.4, 1.0);
    s.area = 1 + 0.10 * l('candelabra');
    s.projSpeed = 1 + 0.10 * l('bracer');
    s.duration = 1 + 0.10 * l('spellbinder');
    s.amount = l('duplicator');
    s.armor = l('armor').toDouble();
    s.recovery = 0.2 * l('pummarola');
    s.maxHpMult = 1 + 0.20 * l('hollowheart');
    s.moveMult = 1 + 0.10 * l('wings');
    s.magnet = 60 + 20.0 * l('attractorb');
    s.growth = 1 + 0.08 * l('crown');
    s.luck = 1 + 0.10 * l('clover');
    s.curseSpawn = 1 + 0.25 * l('skull');
    s.curseHp = 1 + 0.20 * l('skull');
    s.curseExp = 1 + 0.15 * l('skull');
    return s;
  }
}
