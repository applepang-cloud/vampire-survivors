import 'dart:ui';

/// A tiny pixel-art sprite: a grid of single-character cells mapped to colors
/// through [palette]. A '.' (or any char absent from the palette) is
/// transparent. Sprites are authored facing NORTH (up); the game rotates them.
class PixelSprite {
  PixelSprite(this.rows, this.palette)
      : assert(
          rows.every((r) => r.length == rows.first.length),
          'all rows must have the same length',
        );

  final List<String> rows;
  final Map<String, Color> palette;

  int get cols => rows.first.length;
  int get rowCount => rows.length;

  /// Draws the sprite centered on the current canvas origin (0,0).
  /// [pixel] is the size of one cell in logical pixels. When [tint] is given,
  /// every non-transparent cell is painted with that color (used for the
  /// hit flash) while preserving the sprite's shape.
  void render(Canvas canvas, double pixel, {Color? tint}) {
    final paint = Paint()..isAntiAlias = false;
    final ox = -cols * pixel / 2;
    final oy = -rowCount * pixel / 2;
    for (var y = 0; y < rows.length; y++) {
      final row = rows[y];
      for (var x = 0; x < row.length; x++) {
        final color = palette[row[x]];
        if (color == null) continue;
        paint.color = tint ?? color;
        // +0.6 overdraw hides seams between neighboring cells.
        canvas.drawRect(
          Rect.fromLTWH(ox + x * pixel, oy + y * pixel, pixel + 0.6, pixel + 0.6),
          paint,
        );
      }
    }
  }
}

// ---------------------------------------------------------------------------
// Player: a top-down soldier seen from above, facing north (gun points up).
// ---------------------------------------------------------------------------
const _playerPalette = <String, Color>{
  'g': Color(0xFF2B2F33), // gun metal
  'f': Color(0xFFFFCC80), // skin
  'h': Color(0xFF455A64), // helmet
  'b': Color(0xFF1E88E5), // vest / body
  'p': Color(0xFF37474F), // legs
  'm': Color(0xFFFFF176), // muzzle flash
};

final playerSprite = PixelSprite(
  const [
    '.....g.....',
    '.....g.....',
    '....fgf....',
    '....hhh....',
    '...hhhhh...',
    '...hfffh...',
    '..bhfffhb..',
    '..bbfffbb..',
    '..bbbbbbb..',
    '...bbbbb...',
    '....ppp....',
  ],
  _playerPalette,
);

/// Brief flash drawn at the muzzle when firing (authored north-facing).
final playerMuzzleSprite = PixelSprite(
  const [
    '....m....',
    '...mmm...',
    '..mm.mm..',
    '....m....',
  ],
  _playerPalette,
);

// ---------------------------------------------------------------------------
// Side-view player for left/right walk animation (authored facing RIGHT).
// ---------------------------------------------------------------------------
const _sidePalette = <String, Color>{
  'h': Color(0xFF37474F), // helmet
  'f': Color(0xFFFFCC80), // face
  'b': Color(0xFF1E88E5), // vest
  'a': Color(0xFF1565C0), // back arm
  'p': Color(0xFF455A64), // legs
  'k': Color(0xFF212121), // boots
  'g': Color(0xFF2B2F33), // gun
};

const _sideUpper = [
  '..hhhh...',
  '.hhhhhh..',
  '.hffff...',
  '.hffff...',
  '.hfff....',
  '..bbbb...',
  '.bbbbbb..',
  'abbbbbgg.',
  'abbbbb...',
  '.bbbbb...',
  '.pppp....',
];

/// Standing / passing pose (legs together).
final playerSideIdle = PixelSprite(
  const [
    ..._sideUpper,
    '..p.p....',
    '..p.p....',
    '..k.k....',
  ],
  _sidePalette,
);

/// Mid-stride pose (legs spread) — used as the second walk frame.
final playerSideStride = PixelSprite(
  const [
    ..._sideUpper,
    '.p...p...',
    '.p...p...',
    '.k...k...',
  ],
  _sidePalette,
);

/// Walk cycle: idle(pass) -> stride -> idle -> stride.
final playerWalkFrames = [playerSideIdle, playerSideStride];

// ---------------------------------------------------------------------------
// Female heroine, side view facing RIGHT — palette-parameterized so each
// playable girl gets her own hair/outfit colors in battle.
// h=hair f=skin t=top s=skirt k=shoes
// ---------------------------------------------------------------------------
const _girlUpper = [
  '..hhhhh....',
  '.hhhhhhh...',
  '.hhffffh...',
  '.hhffffh...',
  '.hhfff.hh..',
  '.httttt.h..',
  '.htttttth..',
  '..ttttt.h..',
  '..ssssss...',
  '.sssssss...',
  '.sssssss...',
];

const _girlLegsIdle = [
  '...f.f.....',
  '...f.f.....',
  '...k.k.....',
];

const _girlLegsStride = [
  '..f...f....',
  '..f...f....',
  '..k...k....',
];

/// Builds the two walk frames (idle/stride) for a girl's color scheme.
List<PixelSprite> makeGirlFrames({
  required Color hair,
  required Color top,
  required Color skirt,
  required Color shoes,
}) {
  final palette = <String, Color>{
    'h': hair,
    'f': const Color(0xFFFFCC9C), // skin
    't': top,
    's': skirt,
    'k': shoes,
  };
  return [
    PixelSprite(const [..._girlUpper, ..._girlLegsIdle], palette),
    PixelSprite(const [..._girlUpper, ..._girlLegsStride], palette),
  ];
}

// ---------------------------------------------------------------------------
// Monster: a fanged green creature with horns and claws, facing north.
// ---------------------------------------------------------------------------
const _zombiePalette = <String, Color>{
  'd': Color(0xFF33691E), // dark green outline / horns
  'G': Color(0xFF7CB342), // body green
  'e': Color(0xFFFF1744), // glowing eyes
  'm': Color(0xFF1B5E20), // mouth
  't': Color(0xFFECEFF1), // teeth / claws
};

const _zombieRows = [
  '..d.....d..',
  '..d.....d..',
  '..dGGGGGd..',
  '.GGGGGGGGG.',
  '.GeGGGGGeG.',
  '.GGGGGGGGG.',
  '.GdmmmmmdG.',
  '.GtGtGtGtG.',
  'tdGGGGGGGdt',
  '..dGGGGGd..',
  '...dGGGd...',
];

/// Basic grunt (green).
final zombieSprite = PixelSprite(_zombieRows, _zombiePalette);

/// Runner: small & fast, recolored red.
final runnerSprite = PixelSprite(_zombieRows, const {
  'd': Color(0xFF8E0000),
  'G': Color(0xFFE53935),
  'e': Color(0xFFFFEB3B),
  'm': Color(0xFF4A0000),
  't': Color(0xFFFFFFFF),
});

/// Brute: big & tanky, recolored brown/grey.
final bruteSprite = PixelSprite(_zombieRows, const {
  'd': Color(0xFF3E2723),
  'G': Color(0xFF6D4C41),
  'e': Color(0xFFFF5252),
  'm': Color(0xFF1B0E0A),
  't': Color(0xFFCFD8DC),
});

/// Shade (mob5): strongest regular — violet recolor with cyan eyes.
final shadeSprite = PixelSprite(_zombieRows, const {
  'd': Color(0xFF4527A0),
  'G': Color(0xFF7E57C2),
  'e': Color(0xFF00E5FF),
  'm': Color(0xFF311B92),
  't': Color(0xFFEDE7F6),
});

// ---------------------------------------------------------------------------
// Spitter: a floating purple blob with one big eye; fires projectiles.
// ---------------------------------------------------------------------------
final spitterSprite = PixelSprite(
  const [
    '...mmm...',
    '..pPPPp..',
    '.pPPPPPp.',
    '.pPeeePp.',
    '.pPekePp.',
    '.pPPPPPp.',
    '.pPPPPPp.',
    '..pPPPp..',
    '...ppp...',
  ],
  const {
    'P': Color(0xFF8E24AA), // body purple
    'p': Color(0xFF4A148C), // dark purple
    'e': Color(0xFFE1BEE7), // eye
    'k': Color(0xFF12005E), // pupil
    'm': Color(0xFF311B92), // spit opening
  },
);

// ---------------------------------------------------------------------------
// Boss: a large horned crimson demon, facing north.
// ---------------------------------------------------------------------------
final bossSprite = PixelSprite(
  const [
    '.H.........H.',
    '.HH.......HH.',
    '.dHH.....HHd.',
    '..dGGGGGGGd..',
    '.dGGGGGGGGGd.',
    '.GGeeGGGeeGG.',
    '.GGeeGGGeeGG.',
    '.GGGGGGGGGGG.',
    '.GdmmmmmmmdG.',
    '.GtGtGtGtGtG.',
    '.dGGGGGGGGGd.',
    '..dGGGGGGGd..',
    '...dGGGGGd...',
  ],
  const {
    'H': Color(0xFF212121), // horns
    'd': Color(0xFF7F0000), // dark outline
    'G': Color(0xFFC62828), // crimson body
    'e': Color(0xFFFFEB3B), // eyes
    'm': Color(0xFF1A0000), // mouth
    't': Color(0xFFFFFFFF), // teeth
  },
);

// ---------------------------------------------------------------------------
// Pickups & projectiles
// ---------------------------------------------------------------------------
const _gemRows = [
  '..l..',
  '.lGl.',
  'lGGGl',
  'lGGGl',
  '.dGd.',
  '..d..',
];

PixelSprite _gem(Color light, Color body, Color dark) =>
    PixelSprite(_gemRows, {'l': light, 'G': body, 'd': dark});

final gemSmall = _gem(// green, common
    const Color(0xFFB9F6CA), const Color(0xFF00E676), const Color(0xFF00963f));
final gemMid = _gem(// blue, uncommon
    const Color(0xFFB3E5FC), const Color(0xFF29B6F6), const Color(0xFF0277BD));
final gemBig = _gem(// gold, from elites/boss
    const Color(0xFFFFF59D), const Color(0xFFFFC400), const Color(0xFFFF8F00));

/// Kunai blade, authored pointing north.
final kunaiSprite = PixelSprite(
  const [
    '.b.',
    '.b.',
    '.b.',
    'ggg',
    '.h.',
    '.h.',
  ],
  const {
    'b': Color(0xFFECEFF1), // blade
    'g': Color(0xFF455A64), // guard
    'h': Color(0xFF6D4C41), // handle
  },
);

/// Rocket, authored pointing north (flame at the tail).
final rocketSprite = PixelSprite(
  const [
    '.r.',
    'rrr',
    'rrr',
    'drd',
    '.y.',
  ],
  const {
    'r': Color(0xFFD32F2F),
    'd': Color(0xFF616161),
    'y': Color(0xFFFFEB3B),
  },
);

/// Spitter's acid orb projectile.
final acidSprite = PixelSprite(
  const [
    '.e.',
    'eke',
    '.e.',
  ],
  const {
    'e': Color(0xFFAB47BC),
    'k': Color(0xFF4A148C),
  },
);

// ---- Vampire-Survivors weapon sprites (authored pointing north) ----

/// Axe (thrown weapon).
final axeSprite = PixelSprite(
  const [
    '..bbb..',
    '.bbbbb.',
    'bbbbbbb',
    'b.bbb.b',
    '...h...',
    '...h...',
    '...h...',
  ],
  const {
    'b': Color(0xFFE0E0E0),
    'h': Color(0xFF6D4C41),
  },
);

/// Bible / holy book (orbits the player).
final bookSprite = PixelSprite(
  const [
    'yyyyy',
    'ywwwy',
    'ywcwy',
    'ywwwy',
    'yyyyy',
  ],
  const {
    'y': Color(0xFF6D4C41),
    'w': Color(0xFFFFF8E1),
    'c': Color(0xFFFFD700),
  },
);

/// Fireball projectile.
final fireballSprite = PixelSprite(
  const [
    '.ooo.',
    'ooyoo',
    'oyyyo',
    'ooyoo',
    '.ooo.',
  ],
  const {
    'o': Color(0xFFFF6D00),
    'y': Color(0xFFFFEB3B),
  },
);

/// Magic bolt projectile.
final boltSprite = PixelSprite(
  const [
    '.c.',
    '.c.',
    'ccc',
    '.m.',
  ],
  const {
    'c': Color(0xFF40C4FF),
    'm': Color(0xFF0277BD),
  },
);
