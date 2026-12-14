// Four 2.0: Home › Theme. Five skins, switched live; every card keeps real depth (Settings › Look › Flat is the
// opt-out for very old phones).
import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/page.dart';
import 'routes.dart';

void openThemePicker(BuildContext context) => HighNav.of(context).push(const ThemePickerPage());

class ThemePickerPage extends StatelessWidget {
  const ThemePickerPage({super.key});

  static const _blurb = {
    'frost': 'Luminous frosted glass, crystal horizon, Awet quick-ask bar.',
    'clay': 'Puffy 3D clay, Asmara and Fiat Tagliero, chunky teal dock.',
    'playful': 'Bold coral-tangerine block, high-contrast cards, obsidian dock.',
    'forest': 'Dark matte pine, sculpted highland ridges, sand-gold numbers.',
    'botanical': 'Ivory and sage, deep emerald plants, terracotta badges.',
  };

  @override
  Widget build(BuildContext context) {
    final k = Kit.of(context), p = k.p, s = k.s;
    return PageShell(
      top: const TopBar(title: 'Theme', sub: 'Pick a look. It changes right away.'),
      body: ScreenList(
        children: [
          for (final id in Palette.skinIds) _SkinCard(id: id, on: s.skin == id, blurb: _blurb[id]!, onTap: () => s.setSkin(id)),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
            child: Text('Very old phone feeling slow? Settings › Look › Flat turns the shadows off.', style: ts(12.5, w700, p.ink3, height: 1.4)),
          ),
        ],
      ),
    );
  }
}

class _SkinCard extends StatelessWidget implements Spaced {
  const _SkinCard({required this.id, required this.on, required this.blurb, required this.onTap});
  final String id, blurb;
  final bool on;
  final VoidCallback onTap;
  @override
  EdgeInsets get blockMargin => const EdgeInsets.symmetric(vertical: 8);

  @override
  Widget build(BuildContext context) {
    final k = Kit.of(context), p = k.p;
    final sp = Palette.forSkin(id);
    final art = sp.heroArt;
    Widget swatch(Color c) => Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: withA(black, .12))),
    );
    return Press(
      onTap: onTap,
      label: Palette.skinNames[id],
      selected: on,
      deco: k.d.card(),
      pressedDeco: k.d.cardPressed(),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          spacing: 12,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                width: 112,
                height: 72,
                child: art != null
                    ? Image.asset(art, fit: BoxFit.cover, cacheWidth: 240, filterQuality: FilterQuality.medium)
                    : DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [sp.heroA!, sp.heroB!]))),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Row(
                    spacing: 6,
                    children: [
                      Expanded(child: Text(Palette.skinNames[id]!, style: ts(15.5, w900, p.ink))),
                      if (on)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: p.coral, borderRadius: BorderRadius.circular(99)),
                          child: Text('On', style: ts(11.5, w900, p.onCoral)),
                        ),
                    ],
                  ),
                  Text(blurb, style: ts(12.5, w700, p.ink2, height: 1.35)),
                  Row(spacing: 5, children: [swatch(sp.bg), swatch(sp.surface), swatch(sp.coral), swatch(sp.dock ?? sp.sage.mid), swatch(sp.ink)]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
