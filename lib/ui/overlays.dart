import 'package:flutter/material.dart';

import '../zombie_game.dart';
import '../skills.dart';
import '../stats.dart';
import '../characters.dart';

String _mmss(int s) =>
    '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

class StartOverlay extends StatefulWidget {
  const StartOverlay({super.key, required this.game});
  final ZombieGame game;

  @override
  State<StartOverlay> createState() => _StartOverlayState();
}

class _StartOverlayState extends State<StartOverlay> {
  ZombieGame get game => widget.game;

  Widget _modeChip({
    required String emoji,
    required String name,
    required String desc,
    required bool unlocked,
    required String unlockHint,
    required bool active,
    required VoidCallback toggle,
  }) {
    return Tooltip(
      message: unlocked ? desc : '해금: $unlockHint',
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: unlocked ? () => setState(toggle) : null,
        child: Container(
          width: 148,
          margin: const EdgeInsets.symmetric(horizontal: 5),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: active ? const Color(0xFF33430f) : const Color(0xFF1b2330),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
                color: active
                    ? const Color(0xFFFFC400)
                    : const Color(0xFF3a4a63),
                width: 2),
          ),
          child: Column(
            children: [
              Text(unlocked ? emoji : '🔒',
                  style: const TextStyle(fontSize: 22)),
              const SizedBox(height: 3),
              Text(name,
                  style: TextStyle(
                      color: unlocked ? Colors.white : Colors.white38,
                      fontSize: 14,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 2),
              Text(unlocked ? desc : unlockHint,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: unlocked ? Colors.white54 : Colors.white30,
                      fontSize: 10)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xEE0d1117),
      alignment: Alignment.center,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('VAMPIRE SURVIVORS',
                style: TextStyle(
                    color: Color(0xFFFFC400),
                    fontSize: 40,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 3)),
            const SizedBox(height: 8),
            const Text('30분 생존전',
                style: TextStyle(
                    color: Colors.white70, fontSize: 20, letterSpacing: 6)),
            const SizedBox(height: 18),
            const SizedBox(
              width: 500,
              child: Text(
                'WASD / 방향키로 이동. 무기는 자동 공격합니다.\n'
                '무기(8레벨)+장신구 조합, 만렙+대응 장신구 = 보물상자에서 진화!\n'
                '5분 약졸 스파이크 · 13/21분 포위 · 25분 스테이지 보스 · 28분 최대 물량\n'
                '30분을 버티면 STAGE CLEAR — 그 뒤엔 사신이 온다.',
                textAlign: TextAlign.center,
                style:
                    TextStyle(color: Colors.white60, fontSize: 14, height: 1.6),
              ),
            ),
            const SizedBox(height: 20),
            // 모드 토글 (해금제, 중첩 가능)
            ValueListenableBuilder<int>(
              valueListenable: game.metaVersion,
              builder: (_, _, _) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _modeChip(
                    emoji: '🔥',
                    name: '하이퍼',
                    desc: '적 강화 · 골드 +50%',
                    unlocked: game.meta.hyperUnlocked,
                    unlockHint: '25분 스테이지 보스 처치',
                    active: game.modeHyper,
                    toggle: () => game.modeHyper = !game.modeHyper,
                  ),
                  _modeChip(
                    emoji: '⏩',
                    name: '단축',
                    desc: '2배속 · 경험치 +25%',
                    unlocked: game.meta.turboUnlocked,
                    unlockHint: '한 판에 레벨 30 도달',
                    active: game.modeTurbo,
                    toggle: () => game.modeTurbo = !game.modeTurbo,
                  ),
                  _modeChip(
                    emoji: '♾️',
                    name: '무한',
                    desc: '사신 없음 · 각본 루프',
                    unlocked: game.meta.endlessUnlocked,
                    unlockHint: '30분 생존 클리어',
                    active: game.modeEndless,
                    toggle: () => game.modeEndless = !game.modeEndless,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            _BigButton(label: '대원 선택', onTap: game.openSelect),
          ],
        ),
      ),
    );
  }
}

/// 캐릭터 선택 — 초상 카드 5장, 선택 시 대사, 출격.
class SelectOverlay extends StatefulWidget {
  const SelectOverlay({super.key, required this.game});
  final ZombieGame game;

  @override
  State<SelectOverlay> createState() => _SelectOverlayState();
}

class _SelectOverlayState extends State<SelectOverlay> {
  ZombieGame get game => widget.game;
  late GirlDef _picked = game.selectedGirl;
  int _lineIdx = 0;

  void _pick(GirlDef g) {
    setState(() {
      if (_picked.id == g.id) {
        // 같은 캐릭터를 다시 탭하면 다음 대사
        _lineIdx = (_lineIdx + 1) % g.introLines.length;
      } else {
        _picked = g;
        _lineIdx = 0;
      }
      game.selectedGirl = _picked;
    });
  }

  @override
  Widget build(BuildContext context) {
    final weapon = kWeaponById[_picked.weaponId]!;
    return Container(
      color: const Color(0xF20d1117),
      alignment: Alignment.center,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('대원 선택',
                style: TextStyle(
                    color: Color(0xFFFFC400),
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 4)),
            const SizedBox(height: 16),
            // 초상 카드 5장
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final g in kGirls)
                  GestureDetector(
                    onTap: () => _pick(g),
                    child: Container(
                      width: 108,
                      margin: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: _picked.id == g.id
                                ? const Color(0xFFFFC400)
                                : const Color(0xFF3a4a63),
                            width: _picked.id == g.id ? 3 : 2),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Column(
                          children: [
                            Image.asset(g.portrait,
                                width: 108,
                                height: 150,
                                fit: BoxFit.cover,
                                alignment: Alignment.topCenter),
                            Container(
                              width: double.infinity,
                              color: const Color(0xFF1b2330),
                              padding:
                                  const EdgeInsets.symmetric(vertical: 4),
                              child: Column(
                                children: [
                                  Text(g.name,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold)),
                                  Text(
                                      kWeaponById[g.weaponId]!.emoji +
                                          kWeaponById[g.weaponId]!.name,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                          color: Colors.white54,
                                          fontSize: 11)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            // 선택된 캐릭터 대사 말풍선
            Container(
              width: 520,
              padding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF1b2330),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF3a4a63)),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.asset(_picked.portrait,
                        width: 52,
                        height: 52,
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${_picked.name} · ${_picked.title}',
                            style: const TextStyle(
                                color: Color(0xFFFFD54F),
                                fontSize: 13,
                                fontWeight: FontWeight.bold)),
                        const SizedBox(height: 3),
                        Text('"${_picked.introLines[_lineIdx]}"',
                            style: const TextStyle(
                                color: Colors.white, fontSize: 15)),
                        const SizedBox(height: 3),
                        Text('시작 무기: ${weapon.emoji} ${weapon.name} — ${weapon.desc}',
                            style: const TextStyle(
                                color: Colors.white54, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _BigButton(label: '출격!', onTap: game.openStory),
                const SizedBox(width: 12),
                OutlinedButton(
                  onPressed: game.backToStart,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFF3a4a63)),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 26, vertical: 16),
                  ),
                  child: const Text('뒤로', style: TextStyle(fontSize: 17)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 출격 전 VN 대화 — 캐릭터 대사 + 플레이어 2지선다.
class StoryOverlay extends StatefulWidget {
  const StoryOverlay({super.key, required this.game});
  final ZombieGame game;

  @override
  State<StoryOverlay> createState() => _StoryOverlayState();
}

class _StoryOverlayState extends State<StoryOverlay> {
  ZombieGame get game => widget.game;
  late final GirlDef girl = game.selectedGirl;
  int _beat = 0;
  String? _reply; // 선택 후 캐릭터 반응 표시 중이면 non-null

  @override
  void initState() {
    super.initState();
    _speakCurrent();
  }

  void _speakCurrent() {
    if (_beat >= girl.story.length) return;
    final b = girl.story[_beat];
    if (!b.isChoice) game.speakLine(b.line!);
  }

  void _next() {
    setState(() {
      _reply = null;
      _beat++;
      if (_beat >= girl.story.length) {
        game.startGame();
      } else {
        _speakCurrent();
      }
    });
  }

  void _choose(StoryChoice c) {
    setState(() {
      _reply = c.reply;
      game.speakLine(c.reply);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_beat >= girl.story.length) return const SizedBox();
    final b = girl.story[_beat];
    final showChoices = b.isChoice && _reply == null;
    final text = _reply ?? (b.isChoice ? '(무슨 말을 할까...)' : b.line!);

    return Container(
      color: const Color(0xF20d1117),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 큰 초상
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.asset(girl.portrait,
                width: 220,
                height: 300,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter),
          ),
          const SizedBox(height: 14),
          // 대사 박스
          Container(
            width: 560,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF1b2330),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF3a4a63), width: 2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${girl.name} · ${girl.title}',
                    style: const TextStyle(
                        color: Color(0xFFFFD54F),
                        fontSize: 13,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text(text,
                    style:
                        const TextStyle(color: Colors.white, fontSize: 17)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // 선택지 2개 or 다음/출격
          if (showChoices)
            Column(
              children: [
                for (final c in b.choices!)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: SizedBox(
                      width: 480,
                      child: OutlinedButton(
                        onPressed: () => _choose(c),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          backgroundColor: const Color(0xFF232f42),
                          side:
                              const BorderSide(color: Color(0xFFFFC400)),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                        ),
                        child: Text('💬 ${c.text}',
                            style: const TextStyle(fontSize: 15)),
                      ),
                    ),
                  ),
              ],
            )
          else
            _BigButton(
                label: _beat == girl.story.length - 1 && _reply == null
                    ? '출격!'
                    : '다음 ▶',
                onTap: _next),
          const SizedBox(height: 10),
          TextButton(
            onPressed: game.startGame,
            child: const Text('건너뛰고 바로 출격 ≫',
                style: TextStyle(color: Colors.white38, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

class Hud extends StatelessWidget {
  const Hud({super.key, required this.game});
  final ZombieGame game;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Stack(
        children: [
          _hudBody(),
          // ⏸ 일시정지 버튼 (우상단)
          Align(
            alignment: Alignment.topRight,
            child: Padding(
              padding: const EdgeInsets.only(top: 26, right: 10),
              child: IconButton(
                onPressed: game.togglePause,
                icon: const Icon(Icons.pause_circle_filled,
                    color: Colors.white70, size: 34),
                tooltip: '일시정지 (ESC)',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _hudBody() {
    return Column(
        children: [
          // EXP bar + level
          Row(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: ValueListenableBuilder<int>(
                  valueListenable: game.levelN,
                  builder: (_, lv, _) => Text('LV $lv',
                      style: const TextStyle(
                          color: Color(0xFFFFD54F),
                          fontWeight: FontWeight.bold,
                          fontSize: 16)),
                ),
              ),
              Expanded(
                child: ValueListenableBuilder<double>(
                  valueListenable: game.expN,
                  builder: (_, xp, _) => ValueListenableBuilder<double>(
                    valueListenable: game.expMaxN,
                    builder: (_, mx, _) => LinearProgressIndicator(
                      value: mx == 0 ? 0 : (xp / mx).clamp(0.0, 1.0),
                      minHeight: 10,
                      backgroundColor: const Color(0xFF1b2330),
                      valueColor:
                          const AlwaysStoppedAnimation(Color(0xFF42A5F5)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
          const SizedBox(height: 6),
          // timer + kills + gold
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ValueListenableBuilder<int>(
                valueListenable: game.timeN,
                builder: (_, t, _) {
                  final danger = !game.modeEndless &&
                      t >= ZombieGame.kRunSeconds.toInt() - 10;
                  final modes = [
                    if (game.modeHyper) '🔥',
                    if (game.modeTurbo) '⏩',
                    if (game.modeEndless) '♾️',
                  ].join();
                  return Text(
                    '${danger ? '☠ ' : ''}${_mmss(t)}${modes.isEmpty ? '' : '  $modes'}',
                    style: TextStyle(
                        color: danger ? const Color(0xFFFF5252) : Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold),
                  );
                },
              ),
              const SizedBox(width: 16),
              ValueListenableBuilder<int>(
                valueListenable: game.killN,
                builder: (_, k, _) => Text('☠ $k',
                    style: const TextStyle(
                        color: Colors.white70, fontSize: 16)),
              ),
              const SizedBox(width: 16),
              ValueListenableBuilder<int>(
                valueListenable: game.goldN,
                builder: (_, g, _) => Text('🪙 $g',
                    style: const TextStyle(
                        color: Color(0xFFFFD54F), fontSize: 16)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          // banner (경고/진화 알림)
          ValueListenableBuilder<String?>(
            valueListenable: game.banner,
            builder: (_, text, _) => text == null
                ? const SizedBox(height: 22)
                : Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 3),
                    decoration: BoxDecoration(
                        color: const Color(0xCC1b2330),
                        borderRadius: BorderRadius.circular(12)),
                    child: Text(text,
                        style: const TextStyle(
                            color: Color(0xFFFFD54F),
                            fontSize: 15,
                            fontWeight: FontWeight.bold)),
                  ),
          ),
          const SizedBox(height: 2),
          // HP bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: ValueListenableBuilder<double>(
              valueListenable: game.hpN,
              builder: (_, hp, _) => ValueListenableBuilder<double>(
                valueListenable: game.maxHpN,
                builder: (_, mx, _) => Row(
                  children: [
                    const Text('HP ',
                        style: TextStyle(color: Colors.white70, fontSize: 12)),
                    SizedBox(
                      width: 180,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: LinearProgressIndicator(
                          value: mx == 0 ? 0 : (hp / mx).clamp(0.0, 1.0),
                          minHeight: 12,
                          backgroundColor: const Color(0xFF2b1416),
                          valueColor: AlwaysStoppedAnimation(Color.lerp(
                              const Color(0xFFE53935),
                              const Color(0xFF66BB6A),
                              (hp / mx).clamp(0.0, 1.0))!),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text('${hp.ceil()}/${mx.toInt()}',
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 11)),
                  ],
                ),
              ),
            ),
          ),
          const Spacer(),
          // inventory
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: ValueListenableBuilder<int>(
                valueListenable: game.inventoryVersion,
                builder: (_, _, _) => _InventoryStrip(game: game),
              ),
            ),
          ),
        ],
    );
  }
}

/// ⏸ 일시정지 — 계속하기 / 로비로
class PauseOverlay extends StatelessWidget {
  const PauseOverlay({super.key, required this.game});
  final ZombieGame game;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xCC0d1117),
      alignment: Alignment.center,
      child: Container(
        width: 320,
        padding: const EdgeInsets.all(26),
        decoration: BoxDecoration(
          color: const Color(0xFF1b2330),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF3a4a63), width: 2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('⏸ 일시정지',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w900)),
            const SizedBox(height: 20),
            _BigButton(label: '계속하기', onTap: game.togglePause),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: game.quitToLobby,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Color(0xFF3a4a63)),
                padding:
                    const EdgeInsets.symmetric(horizontal: 34, vertical: 14),
              ),
              child: const Text('🏠 로비로 나가기',
                  style: TextStyle(fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }
}

class _InventoryStrip extends StatelessWidget {
  const _InventoryStrip({required this.game});
  final ZombieGame game;

  @override
  Widget build(BuildContext context) {
    Widget chip(String emoji, String label, {bool highlight = false}) =>
        Container(
          margin: const EdgeInsets.only(right: 4),
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
          decoration: BoxDecoration(
              color: const Color(0xAA0d1117),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                  color: highlight
                      ? const Color(0xFFFFD54F)
                      : const Color(0x33FFFFFF))),
          child: Text('$emoji$label',
              style: const TextStyle(fontSize: 14, color: Colors.white)),
        );

    final weaponChips = <Widget>[];
    for (final e in game.player.weapons.entries) {
      final def = kWeaponById[e.key]!;
      final evolved = e.value.evolved;
      final emoji = evolved ? kEvolutions[e.key]!.emoji : def.emoji;
      weaponChips.add(chip(emoji, evolved ? 'MAX' : '${e.value.level}',
          highlight: evolved));
    }
    final passiveChips = <Widget>[];
    for (final e in game.player.passives.entries) {
      final def = kPassiveById[e.key]!;
      passiveChips.add(chip(def.emoji, '${e.value}'));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: weaponChips),
        const SizedBox(height: 4),
        Row(children: passiveChips),
      ],
    );
  }
}

class LevelUpOverlay extends StatelessWidget {
  const LevelUpOverlay({super.key, required this.game});
  final ZombieGame game;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xE60d1117),
      alignment: Alignment.center,
      child: ValueListenableBuilder<List<LevelUpOffer>>(
        valueListenable: game.offers,
        builder: (_, offers, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('LEVEL UP!',
                style: TextStyle(
                    color: Color(0xFFFFD54F),
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2)),
            const SizedBox(height: 10),
            // 캐릭터 대사 말풍선
            Container(
              width: 400,
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF232f42),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  ClipOval(
                    child: Image.asset(game.selectedGirl.portrait,
                        width: 40,
                        height: 40,
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${game.selectedGirl.name}: "${game.levelupLine}"',
                      style: const TextStyle(
                          color: Colors.white, fontSize: 14),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            for (final o in offers) _OfferCard(offer: o, game: game),
            const SizedBox(height: 14),
            // 새로고침 / 건너뛰기 (VS RNG 통제 소모품)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _SmallButton(
                  label: '🔄 새로고침 ${game.rerollsLeft}',
                  enabled: game.rerollsLeft > 0,
                  onTap: game.rerollUpgrades,
                ),
                const SizedBox(width: 10),
                _SmallButton(
                  label: '⏭ 건너뛰기 ${game.skipsLeft}',
                  enabled: game.skipsLeft > 0,
                  onTap: game.skipUpgrade,
                ),
              ],
            ),
            if (game.banishesLeft > 0)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('🗑 = 이번 판에서 그 선택지를 다시 안 보기',
                    style: TextStyle(color: Colors.white38, fontSize: 12)),
              ),
          ],
        ),
      ),
    );
  }
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({required this.offer, required this.game});
  final LevelUpOffer offer;
  final ZombieGame game;

  @override
  Widget build(BuildContext context) {
    final isNew = offer.levelLabel == 'NEW!';
    // 공격 스킬(무기) = 주황 계열 / 패시브(장신구) = 청록 계열로 구분
    final borderColor = offer.isWeapon
        ? (isNew ? const Color(0xFFFFB74D) : const Color(0xFFB25F2A))
        : (isNew ? const Color(0xFF80CBC4) : const Color(0xFF2A7A72));
    final bgColor = offer.isWeapon
        ? const Color(0xFF2a1d18) // 붉은 어둠 (공격)
        : const Color(0xFF16262b); // 청록 어둠 (패시브)
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => game.chooseOffer(offer),
          child: Container(
            width: 400,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor, width: isNew ? 3 : 2),
            ),
            child: Row(
              children: [
                Text(offer.emoji, style: const TextStyle(fontSize: 32)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(offer.title,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold)),
                          const SizedBox(width: 8),
                          Text(offer.levelLabel,
                              style: TextStyle(
                                  color: isNew
                                      ? const Color(0xFFFFD54F)
                                      : const Color(0xFF80CBC4),
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold)),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(offer.desc,
                          style: const TextStyle(
                              color: Colors.white60, fontSize: 13)),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: offer.isWeapon
                        ? const Color(0x33FF8A50)
                        : const Color(0x334DB6AC),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(offer.isWeapon ? '⚔ 공격' : '✦ 패시브',
                      style: TextStyle(
                          color: offer.isWeapon
                              ? const Color(0xFFFFB74D)
                              : const Color(0xFF80CBC4),
                          fontSize: 11,
                          fontWeight: FontWeight.bold)),
                ),
                if (game.banishesLeft > 0) ...[
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () => game.banishUpgrade(offer),
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child:
                          Text('🗑', style: TextStyle(fontSize: 16)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ChestOverlay extends StatelessWidget {
  const ChestOverlay({super.key, required this.game});
  final ZombieGame game;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xE60d1117),
      alignment: Alignment.center,
      child: Container(
        width: 380,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: const Color(0xFF1b2330),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFFFC400), width: 2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🎁 보물상자!',
                style: TextStyle(
                    color: Color(0xFFFFC400),
                    fontSize: 26,
                    fontWeight: FontWeight.w900)),
            const SizedBox(height: 14),
            for (final line in game.chestLines)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Text(line,
                    textAlign: TextAlign.center,
                    style:
                        const TextStyle(color: Colors.white, fontSize: 16)),
              ),
            const SizedBox(height: 18),
            _BigButton(label: '확인', onTap: game.closeChest),
          ],
        ),
      ),
    );
  }
}

/// 30:00 도달 — 여기서 승리 or 사신 기록전 (VS STAGE CLEAR 팝업)
class ClearOverlay extends StatelessWidget {
  const ClearOverlay({super.key, required this.game});
  final ZombieGame game;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xE60d1117),
      alignment: Alignment.center,
      child: Container(
        width: 420,
        padding: const EdgeInsets.all(26),
        decoration: BoxDecoration(
          color: const Color(0xFF1b2330),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFFFD54F), width: 2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🏆 STAGE CLEAR!',
                style: TextStyle(
                    color: Color(0xFFFFD54F),
                    fontSize: 30,
                    fontWeight: FontWeight.w900)),
            const SizedBox(height: 10),
            const Text('30분 생존 달성! 보너스 🪙 +100',
                style: TextStyle(color: Colors.white, fontSize: 15)),
            if (game.endlessJustUnlocked)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text('🔓 무한 모드 해금!',
                    style:
                        TextStyle(color: Color(0xFF80CBC4), fontSize: 14)),
              ),
            const SizedBox(height: 20),
            _BigButton(label: '여기서 승리', onTap: game.finishRun),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: game.continueAfterClear,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Color(0xFF3a4a63)),
                padding:
                    const EdgeInsets.symmetric(horizontal: 30, vertical: 14),
              ),
              child: const Text('☠ 계속 도전 (사신이 몰려온다)',
                  style: TextStyle(fontSize: 15)),
            ),
          ],
        ),
      ),
    );
  }
}

class GameOverOverlay extends StatelessWidget {
  const GameOverOverlay({super.key, required this.game});
  final ZombieGame game;

  @override
  Widget build(BuildContext context) {
    return _EndScreen(
        title: 'GAME OVER',
        titleColor: const Color(0xFFE53935),
        game: game);
  }
}

class VictoryOverlay extends StatelessWidget {
  const VictoryOverlay({super.key, required this.game});
  final ZombieGame game;

  @override
  Widget build(BuildContext context) {
    return _EndScreen(
        title: '🏆 STAGE CLEAR!',
        titleColor: const Color(0xFFFFD54F),
        game: game);
  }
}

class _EndScreen extends StatelessWidget {
  const _EndScreen(
      {required this.title, required this.titleColor, required this.game});
  final String title;
  final Color titleColor;
  final ZombieGame game;

  @override
  Widget build(BuildContext context) {
    final won = title.contains('CLEAR');
    final girl = game.selectedGirl;
    return Container(
      color: const Color(0xEE0d1117),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title,
              style: TextStyle(
                  color: titleColor,
                  fontSize: 42,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2)),
          const SizedBox(height: 14),
          // 캐릭터 대사
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipOval(
                child: Image.asset(girl.portrait,
                    width: 52,
                    height: 52,
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter),
              ),
              const SizedBox(width: 10),
              Text(
                '${girl.name}: "${won ? girl.victoryLine : girl.defeatLine}"',
                style: const TextStyle(color: Colors.white70, fontSize: 16),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'LV ${game.levelN.value}   ·   처치 ${game.killN.value}   ·   '
            '🪙 ${game.goldN.value}   ·   생존 ${_mmss(game.timeN.value)}',
            style: const TextStyle(color: Colors.white, fontSize: 18),
          ),
          const SizedBox(height: 28),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _BigButton(label: '다시 하기', onTap: game.startGame),
              const SizedBox(width: 12),
              OutlinedButton(
                onPressed: game.backToMenu,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFF3a4a63)),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 30, vertical: 16),
                ),
                child: const Text('메뉴로', style: TextStyle(fontSize: 18)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BigButton extends StatelessWidget {
  const _BigButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: onTap,
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFFFFC400),
        foregroundColor: Colors.black,
        padding: const EdgeInsets.symmetric(horizontal: 44, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: Text(label,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
    );
  }
}

class _SmallButton extends StatelessWidget {
  const _SmallButton(
      {required this.label, required this.enabled, required this.onTap});
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: enabled ? onTap : null,
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        disabledForegroundColor: Colors.white24,
        side: BorderSide(
            color: enabled ? const Color(0xFF3a4a63) : Colors.white12),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      ),
      child: Text(label, style: const TextStyle(fontSize: 14)),
    );
  }
}
