// Design tokens from the Warsay Prep template (:root / [data-theme="dark"]) plus High's 3D clay variables
// (design/clay3d.css). Keep in sync with those two files.
import 'package:flutter/widgets.dart';

/// color-mix(in srgb, a p, b) with premultiplied alpha, as browsers do it.
Color mix(Color a, double p, Color b) {
  final q = 1 - p;
  final aa = a.a * p + b.a * q;
  if (aa == 0) return const Color(0x00000000);
  double ch(double x, double y) => (x * a.a * p + y * b.a * q) / aa;
  return Color.from(alpha: aa, red: ch(a.r, b.r), green: ch(a.g, b.g), blue: ch(a.b, b.b));
}

Color withA(Color c, double a) => c.withValues(alpha: a);
const transparent = Color(0x00000000);
const white = Color(0xFFFFFFFF);
const black = Color(0xFF000000);

/// CSS `transparent` inside a gradient next to colour c (browsers interpolate premultiplied, so it is c at alpha 0)
Color clear(Color c) => withA(c, 0);

/// `.t-<tone>`: --tile / --mid / --deep
class Tone {
  final String name;
  final Color tile, mid, deep;
  const Tone(this.name, this.tile, this.mid, this.deep);

  /// --tone-edge: light = mix(mid 55%, deep); dark = mix(tile 55%, #000)
  Color edge(bool dark) => dark ? mix(tile, .55, black) : mix(mid, .55, deep);
}

class Palette {
  final bool dark;
  final Color desk, bg, surface, surface2, line, ink, ink2, ink3;
  final Tone sage, peach, butter, blue, lilac, rose, mint;
  final Color coral, coral2, onCoral;
  final Color tint; // --shadow-tint (Warsay --clay shadows)
  final Color hi, hi2, lift, shade, edgeN, coralEdge, avatarEdge; // 3D layer
  final List<Color> phone;

  const Palette._({
    required this.dark,
    required this.desk,
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.line,
    required this.ink,
    required this.ink2,
    required this.ink3,
    required this.sage,
    required this.peach,
    required this.butter,
    required this.blue,
    required this.lilac,
    required this.rose,
    required this.mint,
    required this.coral,
    required this.coral2,
    required this.onCoral,
    required this.tint,
    required this.hi,
    required this.hi2,
    required this.lift,
    required this.shade,
    required this.edgeN,
    required this.coralEdge,
    required this.avatarEdge,
    required this.phone,
    this.skin = 'classic',
    this.cardDeep = const Color(0xFF9C7A5B),
    this.canvas,
    this.heroArt,
    this.heroInk,
    this.heroA,
    this.heroB,
    this.dock,
    this.dockKey,
    this.dockKeyOn,
  });

  /// 2.0 skin id (frost | clay | playful | forest | botanical | classic)
  final String skin;

  /// colour of the soft card shadows (themed shadow colour)
  final Color cardDeep;

  /// luminous page background gradient (Frost Glass), or null for [bg]
  final List<Color>? canvas;

  /// Home hero artwork asset, its text colour and its colour-block tints
  final String? heroArt;
  final Color? heroInk, heroA, heroB;

  /// sculpted bottom dock, its keys and the pressed key (null = the classic dock)
  final Color? dock, dockKey, dockKeyOn;

  static const light = Palette._(
    dark: false,
    desk: Color(0xFFEFE5D6),
    bg: Color(0xFFF7F0E5),
    surface: Color(0xFFFFFAF2),
    surface2: Color(0xFFF3EADC),
    line: Color.fromRGBO(120, 90, 60, .10),
    ink: Color(0xFF3E3129),
    ink2: Color(0xFF6F6055),
    ink3: Color(0xFFA3938A),
    sage: Tone('sage', Color(0xFFDCEBD5), Color(0xFFA9CBA4), Color(0xFF5B8C63)),
    peach: Tone('peach', Color(0xFFFADAD0), Color(0xFFF4A58E), Color(0xFFD56A50)),
    butter: Tone('butter', Color(0xFFFBEBC1), Color(0xFFF5D27A), Color(0xFFB08316)),
    blue: Tone('blue', Color(0xFFDCE7F2), Color(0xFFA8C4E0), Color(0xFF4F7BA6)),
    lilac: Tone('lilac', Color(0xFFE8DFF4), Color(0xFFC6B3E3), Color(0xFF8466B5)),
    rose: Tone('rose', Color(0xFFF8DCE3), Color(0xFFEDAFBF), Color(0xFFBD5577)),
    mint: Tone('mint', Color(0xFFD5EEE9), Color(0xFF9FD6CB), Color(0xFF3C8C7D)),
    coral: Color(0xFFEE7B5F),
    coral2: Color(0xFFF59A7F),
    onCoral: Color(0xFFFFFFFF),
    tint: Color.fromRGBO(120, 85, 55, 1),
    hi: Color.fromRGBO(255, 255, 255, .78),
    hi2: Color.fromRGBO(255, 255, 255, .5),
    lift: Color(0xFFFFFFFF),
    shade: Color.fromRGBO(120, 85, 55, 1),
    edgeN: Color(0xFFE5D5BF),
    coralEdge: Color(0xFFC65A40),
    avatarEdge: Color(0xFF467550),
    phone: [Color(0xFFFBF5EC), Color(0xFFF7F0E5), Color(0xFFF2E9DB)],
  );

  static const darkP = Palette._(
    dark: true,
    desk: Color(0xFF15110E),
    bg: Color(0xFF211C18),
    surface: Color(0xFF2C2621),
    surface2: Color(0xFF362F29),
    line: Color.fromRGBO(255, 235, 210, .07),
    ink: Color(0xFFF4EADC),
    ink2: Color(0xFFCDBFB0),
    ink3: Color(0xFF978A7D),
    sage: Tone('sage', Color(0xFF33433A), Color(0xFF7FAF84), Color(0xFFA9D4AB)),
    peach: Tone('peach', Color(0xFF4B3530), Color(0xFFD98C77), Color(0xFFF5AE99)),
    butter: Tone('butter', Color(0xFF4A4029), Color(0xFFD4B25E), Color(0xFFF3D27F)),
    blue: Tone('blue', Color(0xFF2F3D4C), Color(0xFF7EA2C8), Color(0xFFA9C8EA)),
    lilac: Tone('lilac', Color(0xFF3E3549), Color(0xFFA08BC6), Color(0xFFCDB8EE)),
    rose: Tone('rose', Color(0xFF4A323A), Color(0xFFC98699), Color(0xFFF0B3C3)),
    mint: Tone('mint', Color(0xFF2D4541), Color(0xFF6FB3A6), Color(0xFFA2DCD1)),
    coral: Color(0xFFE9826A),
    coral2: Color(0xFFF09A83),
    onCoral: Color(0xFF2A1B16),
    tint: Color.fromRGBO(0, 0, 0, 1),
    hi: Color.fromRGBO(255, 236, 214, .10),
    hi2: Color.fromRGBO(255, 236, 214, .06),
    lift: Color(0xFF5A4E44),
    shade: Color.fromRGBO(0, 0, 0, 1),
    edgeN: Color(0xFF15110E),
    coralEdge: Color(0xFFA85A44),
    avatarEdge: Color(0xFF2F4A36),
    phone: [Color(0xFF27211C), Color(0xFF211C18), Color(0xFF1B1714)],
  );


  // ───────────────────────────────────────────── Four 2.0 skins (Home › Theme). Depth (clay) is ON by default.
  static const skinIds = ['frost', 'clay', 'playful', 'forest', 'botanical'];
  static const skinNames = {
    'frost': 'Frost Glass',
    'clay': 'Warm Clay',
    'playful': 'Playful Study',
    'forest': 'Forest & Sand',
    'botanical': 'Asmara Botanical',
  };

  static Palette forSkin(String? id) => switch (id) {
    'clay' => clay,
    'playful' => playful,
    'forest' => forest,
    'botanical' => botanical,
    'classic' => light,
    _ => frost,
  };

  /// 1. luminous glassmorphic canvas, frosted cards, crystal horizon hero
  static const frost = Palette._(
    dark: false,
    skin: 'frost',
    desk: Color(0xFFE3ECF8),
    bg: Color(0xFFEDF3FC),
    surface: Color(0xFFFAFCFF),
    surface2: Color(0xFFEAF1FB),
    line: Color.fromRGBO(70, 100, 160, .12),
    ink: Color(0xFF1C2840),
    ink2: Color(0xFF4A5A77),
    ink3: Color(0xFF8A98B2),
    sage: Tone('sage', Color(0xFFDDF1EC), Color(0xFF9FD8C9), Color(0xFF3E8F7E)),
    peach: Tone('peach', Color(0xFFFFE6DC), Color(0xFFFFB79E), Color(0xFFD9694A)),
    butter: Tone('butter', Color(0xFFFFF1CF), Color(0xFFF7D684), Color(0xFFB0851B)),
    blue: Tone('blue', Color(0xFFDCE9FF), Color(0xFFA3C3FF), Color(0xFF3F6FD8)),
    lilac: Tone('lilac', Color(0xFFE9E3FF), Color(0xFFC3B5FA), Color(0xFF6E58C9)),
    rose: Tone('rose', Color(0xFFFFE1EA), Color(0xFFF6AFC4), Color(0xFFC2507A)),
    mint: Tone('mint', Color(0xFFD9F4F6), Color(0xFF98DCE3), Color(0xFF2F8C99)),
    coral: Color(0xFF4A7BFF),
    coral2: Color(0xFF6E96FF),
    onCoral: Color(0xFFFFFFFF),
    tint: Color.fromRGBO(60, 90, 150, 1),
    hi: Color.fromRGBO(255, 255, 255, .92),
    hi2: Color.fromRGBO(255, 255, 255, .6),
    lift: Color(0xFFFFFFFF),
    shade: Color.fromRGBO(55, 85, 145, 1),
    edgeN: Color(0xFFD2DDEE),
    coralEdge: Color(0xFF2F5CD6),
    avatarEdge: Color(0xFF3E6FA8),
    phone: [Color(0xFFE7F0FF), Color(0xFFF2EEFF), Color(0xFFFFF1EA)],
    cardDeep: Color(0xFF6F86B8),
    canvas: [Color(0xFFE4EFFF), Color(0xFFF1ECFF), Color(0xFFFFF0E8)],
    heroArt: 'assets/high/hero/hero_frost_glass.webp',
    heroInk: Color(0xFF1C2840),
    heroA: Color(0xFFF4F8FF),
    dockKeyOn: Color(0xFFDCE9FF),
  );

  /// 2. 3D clay Asmara + Fiat Tagliero, puffy clay cards, chunky deep-teal dock
  static const clay = Palette._(
    dark: false,
    skin: 'clay',
    desk: Color(0xFFEBDCC8),
    bg: Color(0xFFF5E9DA),
    surface: Color(0xFFFFF5E9),
    surface2: Color(0xFFF0DFCB),
    line: Color.fromRGBO(130, 80, 45, .12),
    ink: Color(0xFF3A281D),
    ink2: Color(0xFF6E5444),
    ink3: Color(0xFFA48B7A),
    sage: Tone('sage', Color(0xFFDDEBD9), Color(0xFFA6C99E), Color(0xFF557F55)),
    peach: Tone('peach', Color(0xFFF9D7C4), Color(0xFFEE9F7A), Color(0xFFC65A33)),
    butter: Tone('butter', Color(0xFFFBE7BA), Color(0xFFF0C66B), Color(0xFFA8790F)),
    blue: Tone('blue', Color(0xFFD3E8E8), Color(0xFF8FC2C3), Color(0xFF1F6E73)),
    lilac: Tone('lilac', Color(0xFFEADDEB), Color(0xFFC9A9CC), Color(0xFF85578A)),
    rose: Tone('rose', Color(0xFFF7D9D6), Color(0xFFE8A39C), Color(0xFFB2504A)),
    mint: Tone('mint', Color(0xFFD2EDE6), Color(0xFF94D0C2), Color(0xFF2D7F70)),
    coral: Color(0xFFD7633A),
    coral2: Color(0xFFE88259),
    onCoral: Color(0xFFFFFFFF),
    tint: Color.fromRGBO(140, 80, 45, 1),
    hi: Color.fromRGBO(255, 250, 240, .85),
    hi2: Color.fromRGBO(255, 250, 240, .55),
    lift: Color(0xFFFFFFFF),
    shade: Color.fromRGBO(140, 80, 45, 1),
    edgeN: Color(0xFFE2C9AE),
    coralEdge: Color(0xFFA9431F),
    avatarEdge: Color(0xFF1F6E73),
    phone: [Color(0xFFFAF0E3), Color(0xFFF5E9DA), Color(0xFFEFDFCB)],
    cardDeep: Color(0xFFA5643F),
    heroArt: 'assets/high/hero/hero_clay_asmara.webp',
    heroInk: Color(0xFF3A281D),
    heroA: Color(0xFFF9E6D3),
    dock: Color(0xFF1F5E63),
    dockKey: Color(0xFFF7EADB),
    dockKeyOn: Color(0xFFF3C9A9),
  );

  /// 3. bold coral-tangerine hero block, high-contrast grade cards, obsidian bottom nav
  static const playful = Palette._(
    dark: false,
    skin: 'playful',
    desk: Color(0xFFF7EDE2),
    bg: Color(0xFFFFF6EE),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFF6ECE3),
    line: Color.fromRGBO(30, 30, 45, .10),
    ink: Color(0xFF1B1B26),
    ink2: Color(0xFF4A4A5C),
    ink3: Color(0xFF8E8E9E),
    sage: Tone('sage', Color(0xFFCFF2DF), Color(0xFF6FD6A0), Color(0xFF15935A)),
    peach: Tone('peach', Color(0xFFFFDCC7), Color(0xFFFFA77A), Color(0xFFE2581F)),
    butter: Tone('butter', Color(0xFFFFE9B8), Color(0xFFFFC94D), Color(0xFFB98300)),
    blue: Tone('blue', Color(0xFFDCE0FF), Color(0xFF9EA8FF), Color(0xFF4B55D6)),
    lilac: Tone('lilac', Color(0xFFE2E2EA), Color(0xFF9E9EB0), Color(0xFF34344A)),
    rose: Tone('rose', Color(0xFFFFD9E2), Color(0xFFFF97B0), Color(0xFFD23B65)),
    mint: Tone('mint', Color(0xFFCBF1EE), Color(0xFF66D3CA), Color(0xFF0E8C82)),
    coral: Color(0xFFFF6A3D),
    coral2: Color(0xFFFF9442),
    onCoral: Color(0xFFFFFFFF),
    tint: Color.fromRGBO(40, 30, 40, 1),
    hi: Color.fromRGBO(255, 255, 255, .85),
    hi2: Color.fromRGBO(255, 255, 255, .55),
    lift: Color(0xFFFFFFFF),
    shade: Color.fromRGBO(40, 30, 40, 1),
    edgeN: Color(0xFFE5D8CB),
    coralEdge: Color(0xFFC94418),
    avatarEdge: Color(0xFF15935A),
    phone: [Color(0xFFFFF9F3), Color(0xFFFFF6EE), Color(0xFFFCEFE3)],
    cardDeep: Color(0xFF5A4A52),
    heroInk: Color(0xFFFFFFFF),
    heroA: Color(0xFFFF6A3D),
    heroB: Color(0xFFFFA340),
    dock: Color(0xFF16161E),
    dockKey: Color(0xFFF4F1EE),
    dockKeyOn: Color(0xFFFFD2BC),
  );

  /// 4. matte dark pine, sculpted highland ridges, warm sand-gold numerals, recessed cards (dark)
  static const forest = Palette._(
    dark: true,
    skin: 'forest',
    desk: Color(0xFF0A1310),
    bg: Color(0xFF101C17),
    surface: Color(0xFF18261F),
    surface2: Color(0xFF203029),
    line: Color.fromRGBO(230, 210, 170, .08),
    ink: Color(0xFFF2E6CF),
    ink2: Color(0xFFCABDA3),
    ink3: Color(0xFF8E8A78),
    sage: Tone('sage', Color(0xFF26392F), Color(0xFF7FAE88), Color(0xFFF0D49A)),
    peach: Tone('peach', Color(0xFF3B3022), Color(0xFFD7A564), Color(0xFFE9C987)),
    butter: Tone('butter', Color(0xFF3A3523), Color(0xFFD9B26F), Color(0xFFF3DDA8)),
    blue: Tone('blue', Color(0xFF223238), Color(0xFF7FA8B0), Color(0xFFE2BE7A)),
    lilac: Tone('lilac', Color(0xFF2E2C34), Color(0xFFA39BB5), Color(0xFFEED39C)),
    rose: Tone('rose', Color(0xFF3A2A28), Color(0xFFC98D7E), Color(0xFFE6C690)),
    mint: Tone('mint', Color(0xFF1F3833), Color(0xFF6FB3A0), Color(0xFFF1D7A2)),
    coral: Color(0xFFD9B26F),
    coral2: Color(0xFFE8C88F),
    onCoral: Color(0xFF16201B),
    tint: Color.fromRGBO(0, 0, 0, 1),
    hi: Color.fromRGBO(240, 225, 190, .09),
    hi2: Color.fromRGBO(240, 225, 190, .05),
    lift: Color(0xFF3A4A40),
    shade: Color.fromRGBO(0, 0, 0, 1),
    edgeN: Color(0xFF07100C),
    coralEdge: Color(0xFFA4823F),
    avatarEdge: Color(0xFF2C4A3A),
    phone: [Color(0xFF13211B), Color(0xFF101C17), Color(0xFF0C1612)],
    cardDeep: Color(0xFF000000),
    heroArt: 'assets/high/hero/hero_forest_sand.webp',
    heroInk: Color(0xFFF2E6CF),
    heroA: Color(0xFF0E1814),
    dock: Color(0xFF0B1511),
    dockKey: Color(0xFF1E2E27),
    dockKeyOn: Color(0xFF3A3420),
  );

  /// 5. airy ivory-sage canvas, deep emerald botanical hero card, terracotta & forest badges
  static const botanical = Palette._(
    dark: false,
    skin: 'botanical',
    desk: Color(0xFFEAE9DD),
    bg: Color(0xFFF5F4EB),
    surface: Color(0xFFFFFEF8),
    surface2: Color(0xFFECEFE2),
    line: Color.fromRGBO(40, 80, 55, .10),
    ink: Color(0xFF1E3A2B),
    ink2: Color(0xFF4D6656),
    ink3: Color(0xFF8C9D90),
    sage: Tone('sage', Color(0xFFDCEBDD), Color(0xFF9BC7A0), Color(0xFF2F7448)),
    peach: Tone('peach', Color(0xFFF6DCCD), Color(0xFFE5A17F), Color(0xFFB9572F)),
    butter: Tone('butter', Color(0xFFF5ECCB), Color(0xFFE2CB7E), Color(0xFF9C7B1D)),
    blue: Tone('blue', Color(0xFFDDE8E6), Color(0xFFA2C3BE), Color(0xFF3E7069)),
    lilac: Tone('lilac', Color(0xFFE6E2EC), Color(0xFFBCB1CC), Color(0xFF6C5D86)),
    rose: Tone('rose', Color(0xFFF3DED8), Color(0xFFDCA79A), Color(0xFFA65744)),
    mint: Tone('mint', Color(0xFFD5ECE2), Color(0xFF93CDB4), Color(0xFF237556)),
    coral: Color(0xFFC4633A),
    coral2: Color(0xFFD9825C),
    onCoral: Color(0xFFFFFFFF),
    tint: Color.fromRGBO(40, 75, 50, 1),
    hi: Color.fromRGBO(255, 255, 250, .85),
    hi2: Color.fromRGBO(255, 255, 250, .55),
    lift: Color(0xFFFFFFFF),
    shade: Color.fromRGBO(40, 75, 50, 1),
    edgeN: Color(0xFFD9DCCB),
    coralEdge: Color(0xFF94441F),
    avatarEdge: Color(0xFF1F5A3A),
    phone: [Color(0xFFF9F8F1), Color(0xFFF5F4EB), Color(0xFFEEEFE2)],
    cardDeep: Color(0xFF55745C),
    heroArt: 'assets/high/hero/hero_botanical_asmara.webp',
    heroInk: Color(0xFFFFFFFF),
    heroA: Color(0xFF1C4A33),
    dock: Color(0xFF1F4A34),
    dockKey: Color(0xFFF7F6EE),
    dockKeyOn: Color(0xFFF1CDB8),
  );

  List<Tone> get tones => [sage, peach, butter, blue, lilac, rose, mint];

  Tone tone(String name) => switch (name) {
    'sage' => sage,
    'peach' => peach,
    'butter' => butter,
    'blue' => blue,
    'lilac' => lilac,
    'rose' => rose,
    'mint' => mint,
    _ => sage,
  };

  /// rgba(var(--shade), a)
  Color sh(double a) => withA(shade, a);

  /// rgba(var(--shadow-tint), a)
  Color ti(double a) => withA(tint, a);

  /// CSS custom property lookup for inline SVG art: var(--sage) etc.
  Color? cssVar(String name) => switch (name) {
    'bg' => bg,
    'surface' => surface,
    'surface-2' => surface2,
    'ink' => ink,
    'ink-2' => ink2,
    'ink-3' => ink3,
    'coral' => coral,
    _ => () {
      final m = RegExp(r'^(sage|peach|butter|blue|lilac|rose|mint)(?:-(2|3))?$').firstMatch(name);
      if (m == null) return null;
      final t = tone(m[1]!);
      return m[2] == null ? t.tile : (m[2] == '2' ? t.mid : t.deep);
    }(),
  };
}

/// Radii (CSS --r-*)
class R {
  static const xl = 28.0, lg = 24.0, md = 18.0, sm = 14.0, pill = 999.0;
}

/// Nunito, bundled under a High-only family name so it cannot clash with the host app.
const kFont = 'HighNunito';

/// [normal] = CSS `line-height: normal` (Nunito: ascent + descent = 1.364 em).
/// CSS `line-height: normal` as Chrome computes it for Nunito: round(ascent) + round(descent) (1011 / 353 per 1000 em)
double chromeNormal(double size) => ((size * 1.011).roundToDouble() + (size * .353).roundToDouble()) / size;

/// bundled math/symbol fallback (Greek, arrows incl. ⇌, super/subscripts, operators …) – see tool/build_symbols.py
const kSymbolFallback = ['HighSymbols', 'HighSymbols2', 'HighSymbols3', 'HighGeez'];

TextStyle ts(double size, FontWeight w, Color color, {double? height, double? spacing, FontStyle? style, TextDecoration? decoration}) => TextStyle(
  inherit: false,
  fontFamily: kFont,
  fontFamilyFallback: kSymbolFallback,
  fontSize: size,
  fontWeight: w,
  color: color,
  height: height ?? chromeNormal(size),
  letterSpacing: spacing,
  fontStyle: style ?? FontStyle.normal,
  textBaseline: TextBaseline.alphabetic,
  decoration: decoration ?? TextDecoration.none,
  decorationColor: color,
  leadingDistribution: TextLeadingDistribution.even,
);

/// Chrome line boxes: a fixed line-height makes every line exactly size × line-height (forced strut).
StrutStyle strutOf(TextStyle s) => StrutStyle(
  fontFamily: kFont,
  fontSize: s.fontSize,
  height: s.height,
  leadingDistribution: TextLeadingDistribution.even,
  fontWeight: s.fontWeight,
  forceStrutHeight: s.height != null && (s.height! - chromeNormal(s.fontSize!)).abs() > 1e-9,
);

const w600 = FontWeight.w600, w700 = FontWeight.w700, w800 = FontWeight.w800, w900 = FontWeight.w900;
