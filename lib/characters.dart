import 'dart:ui';

/// 플레이어블 여캐릭터 — 초상(assets), 시작 무기, 전투 픽셀 외모 팔레트, 대사.
class GirlDef {
  const GirlDef({
    required this.id,
    required this.name,
    required this.title,
    required this.portrait,
    required this.weaponId,
    required this.hair,
    required this.top,
    required this.skirt,
    this.shoes = const Color(0xFF212121),
    required this.introLines,
    required this.levelupLines,
    required this.victoryLine,
    required this.defeatLine,
  });

  final String id;
  final String name;
  final String title;
  final String portrait; // asset path
  final String weaponId; // 시작 무기
  final Color hair, top, skirt, shoes; // 전투 픽셀 스프라이트 팔레트
  final List<String> introLines; // 선택/출격 대사
  final List<String> levelupLines; // 스킬 선택 대사
  final String victoryLine;
  final String defeatLine;
}

const List<GirlDef> kGirls = [
  GirlDef(
    id: 'momo',
    name: '모모',
    title: '고양이 메이드',
    portrait: 'assets/images/chars/maid.png',
    weaponId: 'whip',
    hair: Color(0xFF2B2B33),
    top: Color(0xFFF5F5F5),
    skirt: Color(0xFF212121),
    introLines: [
      '주인님, 오늘의 청소 대상은... 몬스터인가요?',
      '채찍은 청소 도구예요. 정말이에요?',
      '먼지 한 톨 남기지 않을게요, 냐앙♪',
    ],
    levelupLines: [
      '어떤 걸로 닦아드릴까요, 주인님?',
      '청소 도구는 많을수록 좋아요♪',
      '후후, 오늘은 손님이 많네요.',
      '선택은 신중하게... 냐앙.',
      '이걸로 반짝반짝하게 해드릴게요!',
    ],
    victoryLine: '청소 완료! 칭찬해 주세요♪',
    defeatLine: '죄송해요, 주인님... 다음엔 더 잘할게요...',
  ),
  GirlDef(
    id: 'hana',
    name: '하나',
    title: '신참 경관',
    portrait: 'assets/images/chars/police.png',
    weaponId: 'magicwand',
    hair: Color(0xFF3E2723),
    top: Color(0xFF42A5F5),
    skirt: Color(0xFF212121),
    introLines: [
      '여기서부터는 제 관할입니다!',
      '도망칠 생각은 하지 마세요. 전원 검거합니다!',
      '신고 접수! 몬스터 대량 발생...?!',
    ],
    levelupLines: [
      '본부, 지원 장비 요청합니다!',
      '어느 쪽부터 체포할까요?',
      '무전 감도 양호! 다음 작전은?',
      '규정대로... 아니, 제일 강한 걸로!',
      '증거품이 늘어나네요. 좋아요!',
    ],
    victoryLine: '상황 종료! 전원 검거 완료입니다!',
    defeatLine: '지원이... 늦었네요...',
  ),
  GirlDef(
    id: 'yuri',
    name: '유리',
    title: '신사의 무녀',
    portrait: 'assets/images/chars/miko.png',
    weaponId: 'bible',
    hair: Color(0xFF1A1A22),
    top: Color(0xFFF5F5F5),
    skirt: Color(0xFFE53935),
    introLines: [
      '부정한 것들은... 정화해 드리겠습니다.',
      '신께서 지켜보고 계십니다.',
      '이 땅의 평화는 제가 지킵니다.',
    ],
    levelupLines: [
      '신께서 힘을 내려주셨어요.',
      '어느 부적을 쓸까요...',
      '정화의 시간입니다.',
      '마음을 가다듬고... 선택!',
      '기도가 닿았나 봐요.',
    ],
    victoryLine: '정화 완료... 평화가 찾아왔네요.',
    defeatLine: '신이시여... 제 힘이 부족했습니다...',
  ),
  GirlDef(
    id: 'mina',
    name: '미나',
    title: '폭풍의 항해사',
    portrait: 'assets/images/chars/sailor.png',
    weaponId: 'lightning',
    hair: Color(0xFF26262E),
    top: Color(0xFF3949AB),
    skirt: Color(0xFF3949AB),
    shoes: Color(0xFFF5F5F5),
    introLines: [
      '출항 준비 완료! 폭풍을 부를게!',
      '이 파도, 내가 넘어주겠어!',
      '번개는 두 번 친다? 아니, 내가 치면 계속 쳐!',
    ],
    levelupLines: [
      '번개야, 더 세게!',
      '항로를 정해줘, 선장님!',
      '바람이 바뀌고 있어!',
      '다음 파도는 뭐로 탈까?',
      '천둥소리, 최고의 BGM이야!',
    ],
    victoryLine: '만선이다—! 이제 귀항하자!',
    defeatLine: '배가... 가라앉아...',
  ),
  GirlDef(
    id: 'sora',
    name: '소라',
    title: '방과후 헌터',
    portrait: 'assets/images/chars/school.png',
    weaponId: 'firewand',
    hair: Color(0xFF6D4C41),
    top: Color(0xFFF5F5F5),
    skirt: Color(0xFF283593),
    introLines: [
      '방과후엔... 몬스터 사냥이지!',
      '숙제는 내일의 내가 할 거야. 오늘은 싸운다!',
      '불꽃놀이 좋아해? 나는 엄청 좋아해!',
    ],
    levelupLines: [
      '오늘의 숙제는 이거다!',
      '불꽃놀이 하자!',
      '시험보다 훨씬 쉽네!',
      '다음 교시는... 사냥 시간!',
      '이거 고르면 선생님한테 혼나려나?',
    ],
    victoryLine: '하교 시간~! 오늘도 만점!',
    defeatLine: '선생님... 저 조퇴할게요...',
  ),
];

final Map<String, GirlDef> kGirlById = {for (final g in kGirls) g.id: g};
