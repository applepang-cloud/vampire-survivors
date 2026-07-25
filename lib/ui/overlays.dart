import 'package:flutter/material.dart';

import '../zombie_game.dart';
import '../skills.dart';

String _mmss(int s) =>
    '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

class StartOverlay extends StatelessWidget {
  const StartOverlay({super.key, required this.game});
  final ZombieGame game;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xEE0d1117),
      alignment: Alignment.center,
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
          const Text('CHAPTER 1',
              style: TextStyle(
                  color: Colors.white70, fontSize: 20, letterSpacing: 6)),
          const SizedBox(height: 20),
          const SizedBox(
            width: 420,
            child: Text(
              'WASD / 방향키로 이동. 무기는 자동 공격합니다.\n'
              '몬스터를 처치해 보석을 모으고, 레벨업마다 무기·아이템을 선택하세요.\n'
              '2분 30초를 버티면 보스가 등장합니다!',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white60, fontSize: 14, height: 1.5),
            ),
          ),
          const SizedBox(height: 28),
          _BigButton(label: '게임 시작', onTap: game.startGame),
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
      child: Column(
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
                child: ValueListenableBuilder<int>(
                  valueListenable: game.expN,
                  builder: (_, xp, _) => ValueListenableBuilder<int>(
                    valueListenable: game.expMaxN,
                    builder: (_, mx, _) => LinearProgressIndicator(
                      value: mx == 0 ? 0 : xp / mx,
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
          // timer + kills
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ValueListenableBuilder<int>(
                valueListenable: game.timeN,
                builder: (_, t, _) {
                  final boss = t >= ZombieGame.chapterDuration.toInt();
                  return Text(
                    boss ? '⚔ BOSS' : _mmss(t),
                    style: TextStyle(
                        color: boss ? const Color(0xFFFF5252) : Colors.white,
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
            ],
          ),
          const SizedBox(height: 6),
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
                          value: mx == 0 ? 0 : hp / mx,
                          minHeight: 12,
                          backgroundColor: const Color(0xFF2b1416),
                          valueColor: AlwaysStoppedAnimation(Color.lerp(
                              const Color(0xFFE53935),
                              const Color(0xFF66BB6A),
                              (hp / mx).clamp(0, 1))!),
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
      ),
    );
  }
}

class _InventoryStrip extends StatelessWidget {
  const _InventoryStrip({required this.game});
  final ZombieGame game;

  @override
  Widget build(BuildContext context) {
    final levels = game.player.skillLevels;
    Widget chip(String id) {
      final def = kItemById[id]!;
      return Container(
        margin: const EdgeInsets.only(right: 4),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
        decoration: BoxDecoration(
            color: const Color(0xAA0d1117),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0x33FFFFFF))),
        child: Text('${def.emoji}${levels[id]}',
            style: const TextStyle(fontSize: 14, color: Colors.white)),
      );
    }

    final weaponIds =
        levels.keys.where((k) => kItemById[k]?.isWeapon ?? false).toList();
    final accIds =
        levels.keys.where((k) => !(kItemById[k]?.isWeapon ?? true)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: weaponIds.map(chip).toList()),
        const SizedBox(height: 4),
        Row(children: accIds.map(chip).toList()),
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
            const SizedBox(height: 16),
            for (final o in offers) _OfferCard(offer: o, game: game),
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
    final isNew = offer.isNew;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => game.chooseOffer(offer),
          child: Container(
            width: 380,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF1b2330),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: isNew
                      ? const Color(0xFFFFD54F)
                      : const Color(0xFF3a4a63),
                  width: 2),
            ),
            child: Row(
              children: [
                Text(offer.def.emoji, style: const TextStyle(fontSize: 32)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(offer.def.name,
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
                      Text(offer.def.blurb,
                          style: const TextStyle(
                              color: Colors.white60, fontSize: 13)),
                    ],
                  ),
                ),
                Text(
                  offer.def.isWeapon ? '무기' : '아이템',
                  style: const TextStyle(color: Colors.white30, fontSize: 11),
                ),
              ],
            ),
          ),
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
      game: game,
    );
  }
}

class VictoryOverlay extends StatelessWidget {
  const VictoryOverlay({super.key, required this.game});
  final ZombieGame game;

  @override
  Widget build(BuildContext context) {
    return _EndScreen(
      title: 'CHAPTER 1 CLEAR!',
      titleColor: const Color(0xFFFFD54F),
      game: game,
    );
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
          const SizedBox(height: 16),
          Text(
            'LV ${game.levelN.value}   ·   처치 ${game.killN.value}   ·   생존 ${_mmss(game.timeN.value)}',
            style: const TextStyle(color: Colors.white, fontSize: 18),
          ),
          const SizedBox(height: 28),
          _BigButton(label: '다시 하기', onTap: game.startGame),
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
