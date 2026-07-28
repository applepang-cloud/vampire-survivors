import 'dart:ui';

/// VN식 출격 전 대화의 한 비트 — 캐릭터 대사 또는 플레이어 2지선다.
class StoryBeat {
  const StoryBeat.line(this.line)
      : choices = null;
  const StoryBeat.choice(this.choices) : line = null;
  final String? line; // 캐릭터 대사
  final List<StoryChoice>? choices; // 플레이어 선택지 2개
  bool get isChoice => choices != null;
}

/// 플레이어 선택지 → 캐릭터의 반응 대사
class StoryChoice {
  const StoryChoice(this.text, this.reply);
  final String text; // 플레이어가 고르는 말
  final String reply; // 캐릭터 반응
}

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
    this.story = const [],
    this.eventLines = const {},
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
  final List<StoryBeat> story; // 출격 전 VN 대화 (2지선다 포함)
  final Map<String, String> eventLines; // 전투 이벤트 대사: swarm/ring/boss/reaper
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
    story: [
      StoryBeat.line('어서 오세요, 주인님! 오늘도 절 데리러 와주신 거죠? 냐앙♪'),
      StoryBeat.line('바깥이 몬스터로 가득해서... 청소할 게 아주 많아요.'),
      StoryBeat.choice([
        StoryChoice('청소는 내가 도와줄게', '정말요?! 주인님이랑 같이라면 100마리도 문제없어요!'),
        StoryChoice('무리하지 말고 내 뒤에 있어', '후훗, 걱정해 주시는 거예요? 하지만 청소는 메이드의 일인걸요!'),
      ]),
      StoryBeat.line('참, 채찍 손질도 끝냈어요. 반짝반짝하죠?'),
      StoryBeat.choice([
        StoryChoice('그건 청소 도구가 아니잖아...', '에이~ 먼지도 털고 몬스터도 털고, 일석이조예요!'),
        StoryChoice('믿음직하네', '헤헤, 그럼 출발해요! 오늘 저녁은 케이크 구워드릴게요♪'),
      ]),
      StoryBeat.line('그럼 주인님, 청소 시작합니다!'),
    ],
    eventLines: {
      'swarm': '으엣, 먼지 떼가 몰려와요! 한꺼번에 쓸어버릴게요!',
      'ring': '포, 포위됐어요! 주인님, 제 손 잡아요!',
      'boss': '엄청 큰 손님이네요... 특대형 청소 시작해요!',
      'reaper': '저건... 청소할 수 없는 것이에요. 도망쳐요, 주인님!',
    },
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
    story: [
      StoryBeat.line('아! 오셨군요. 신고 접수된 몬스터 대량 발생 건... 담당은 저, 하나입니다!'),
      StoryBeat.line('사실... 이런 대형 사건은 처음이라 조금 긴장돼요.'),
      StoryBeat.choice([
        StoryChoice('내가 파트너로 가줄게', '정말요?! 든든합니다! 2인 1조, 규정에도 딱 맞아요!'),
        StoryChoice('긴장한 얼굴인데?', '아, 아닙니다! 이 하나, 훈련 성적 수석이었다구요? ...아마도요.'),
      ]),
      StoryBeat.line('작전은 간단해요. 제가 쏘고, 몬스터가 쓰러지고. 끝!'),
      StoryBeat.choice([
        StoryChoice('작전이 너무 대충인데', '괜찮아요! 현장에서 제일 중요한 건 기세라고 배웠어요!'),
        StoryChoice('완벽한 작전이야', '그렇죠?! 역시 알아주시는군요. 자신감 +100 충전!'),
      ]),
      StoryBeat.line('그럼... 작전 개시! 전원 검거하러 갑니다!'),
    ],
    eventLines: {
      'swarm': '떼로 몰려온다?! 전원... 전원 체포합니다!',
      'ring': '포위됐어요! 침착하게... 포위망 돌파 훈련대로!',
      'boss': '거대 용의자 발견! 지원 요청... 아니, 제가 잡습니다!',
      'reaper': '저건 체포 불가... 전략적 후퇴! 후퇴입니다!',
    },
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
    story: [
      StoryBeat.line('잘 오셨습니다. 신사의 무녀, 유리라고 합니다.'),
      StoryBeat.line('요즘 부정한 기운이 짙어져서... 결계 밖은 몬스터로 가득합니다.'),
      StoryBeat.choice([
        StoryChoice('함께 정화하러 가자', '...감사합니다. 당신과 함께라면 신께서도 기뻐하실 거예요.'),
        StoryChoice('위험하지 않아?', '무녀는 도망치지 않습니다. ...조금 무섭긴 하지만요.'),
      ]),
      StoryBeat.line('이 성서는 대대로 내려오는 수호의 보물이에요. 절 지켜줄 거예요.'),
      StoryBeat.choice([
        StoryChoice('책이 빙글빙글 돈다니 신기하네', '후훗, 신앙심이 깊을수록 빨리 돈답니다. ...농담이에요.'),
        StoryChoice('나도 지켜줄게', '...! 그, 그런 말을 갑자기... 마음이 든든해지네요.'),
      ]),
      StoryBeat.line('그럼, 정화의 의식을 시작하겠습니다.'),
    ],
    eventLines: {
      'swarm': '부정한 무리가 몰려옵니다... 한 번에 정화하죠.',
      'ring': '사방이 막혔군요... 신이시여, 길을 열어주소서!',
      'boss': '거대한 원념... 이번 정화는 쉽지 않겠어요.',
      'reaper': '저것은 죽음 그 자체... 피하세요! 어서!',
    },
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
    story: [
      StoryBeat.line('오! 왔구나! 오늘 바람 완전 좋다? 출항하기 딱 좋은 날이야!'),
      StoryBeat.line('...근데 항로에 몬스터 떼가 쫙 깔렸대. 어쩔래?'),
      StoryBeat.choice([
        StoryChoice('뚫고 간다', '그렇지! 그게 뱃사람이지! 폭풍처럼 밀어붙이자!'),
        StoryChoice('돌아가는 길은 없어?', '없어! ...라기보단, 돌아가는 건 재미없잖아?'),
      ]),
      StoryBeat.line('내 번개 봤어? 하늘에서 콰광! 하고 떨어지는 거.'),
      StoryBeat.choice([
        StoryChoice('멋있더라', '헤헤, 그치? 오늘은 특별히 두 배로 콰광 해줄게!'),
        StoryChoice('시끄럽던데...', '뭐?! 그, 그건 박력이라고 하는 거야! 박력!'),
      ]),
      StoryBeat.line('좋아, 닻 올려! 폭풍의 항해, 출발이야!'),
    ],
    eventLines: {
      'swarm': '우현에 몬스터 떼! 파도처럼 밀려온다!',
      'ring': '빙 둘러싸였어?! 소용돌이 한가운데네... 뚫자!',
      'boss': '초대형이다! 저건 태풍급이야... 번개로 맞서자!',
      'reaper': '저건 안 돼! 전속력으로 도망쳐!!',
    },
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
    story: [
      StoryBeat.line('아, 딱 맞춰 왔네! 방과후 사냥 파트너 구하고 있었거든.'),
      StoryBeat.line('오늘 수업? 다 잤어. 대신 사냥 계획은 3교시 내내 짰지!'),
      StoryBeat.choice([
        StoryChoice('공부도 좀 해...', '에이~ 몬스터 잡는 게 실전 공부라구! 체육+과학+수학!'),
        StoryChoice('계획 들어볼까?', '불 지르고, 터뜨리고, 또 불 지른다! 완벽하지?'),
      ]),
      StoryBeat.line('참, 새 화염봉 개조했다? 화력 2배! ...아마 2배.'),
      StoryBeat.choice([
        StoryChoice('폭발하는 거 아니야?', '괜찮아괜찮아~ 지난번엔 눈썹만 조금 탔어!'),
        StoryChoice('기대되는데?', '역시 너야! 오늘 불꽃놀이 제대로 보여줄게!'),
      ]),
      StoryBeat.line('그럼 방과후 사냥, 스타트~!'),
    ],
    eventLines: {
      'swarm': '우와 단체손님! 불꽃놀이 관람료는 비싸다구~!',
      'ring': '둘러싸였네?! 이럴 땐... 전방위 불꽃놀이다!',
      'boss': '보스 등장! 쟤 잡으면 내신 만점 아냐?',
      'reaper': '저건 진짜 안 돼! 조퇴! 조퇴하자!!',
    },
  ),
];

final Map<String, GirlDef> kGirlById = {for (final g in kGirls) g.id: g};
