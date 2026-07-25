// Item definitions for the Vampire-Survivors-style upgrade system:
// six weapons and six accessories, mirroring the reference project.

enum ItemKind { weapon, accessory }

class ItemDef {
  const ItemDef({
    required this.id,
    required this.name,
    required this.emoji,
    required this.kind,
    required this.blurb,
    this.maxLevel = 7,
  });

  final String id;
  final String name;
  final String emoji;
  final ItemKind kind;
  final String blurb;
  final int maxLevel;

  bool get isWeapon => kind == ItemKind.weapon;
}

const List<ItemDef> kWeapons = [
  ItemDef(
      id: 'whip',
      name: '채찍',
      emoji: '🔗',
      kind: ItemKind.weapon,
      blurb: '바라보는 방향을 휩쓰는 근접 공격'),
  ItemDef(
      id: 'magicwand',
      name: '마법봉',
      emoji: '🪄',
      kind: ItemKind.weapon,
      blurb: '가장 가까운 적을 자동 추적해 발사'),
  ItemDef(
      id: 'firewand',
      name: '화염봉',
      emoji: '🔥',
      kind: ItemKind.weapon,
      blurb: '무작위 방향으로 큰 화염구 발사'),
  ItemDef(
      id: 'axe',
      name: '도끼',
      emoji: '🪓',
      kind: ItemKind.weapon,
      blurb: '포물선으로 던져 관통하는 도끼'),
  ItemDef(
      id: 'bible',
      name: '성경',
      emoji: '📖',
      kind: ItemKind.weapon,
      blurb: '주위를 도는 보호의 책'),
  ItemDef(
      id: 'lightning',
      name: '번개',
      emoji: '⚡',
      kind: ItemKind.weapon,
      blurb: '무작위 적에게 번개를 내리침'),
];

const List<ItemDef> kAccessories = [
  ItemDef(
      id: 'spinach',
      name: '시금치',
      emoji: '🥬',
      kind: ItemKind.accessory,
      blurb: '공격력 +10%',
      maxLevel: 5),
  ItemDef(
      id: 'armor',
      name: '갑옷',
      emoji: '🛡️',
      kind: ItemKind.accessory,
      blurb: '받는 피해 감소',
      maxLevel: 5),
  ItemDef(
      id: 'emptytome',
      name: '빈 책',
      emoji: '📕',
      kind: ItemKind.accessory,
      blurb: '공격 속도 +8%',
      maxLevel: 5),
  ItemDef(
      id: 'wings',
      name: '날개',
      emoji: '🪽',
      kind: ItemKind.accessory,
      blurb: '이동 속도 +10%',
      maxLevel: 5),
  ItemDef(
      id: 'clover',
      name: '클로버',
      emoji: '🍀',
      kind: ItemKind.accessory,
      blurb: '행운 +20%',
      maxLevel: 5),
  ItemDef(
      id: 'crown',
      name: '왕관',
      emoji: '👑',
      kind: ItemKind.accessory,
      blurb: '경험치 획득 +10%',
      maxLevel: 5),
];

final List<ItemDef> kItems = [...kWeapons, ...kAccessories];
final Map<String, ItemDef> kItemById = {for (final i in kItems) i.id: i};

/// One option shown on the level-up screen.
class LevelUpOffer {
  LevelUpOffer(this.def, this.nextLevel, {this.isNew = false});
  final ItemDef def;
  final int nextLevel;
  final bool isNew;
  String get levelLabel => isNew ? 'NEW!' : 'Lv.$nextLevel';
}
