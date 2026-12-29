# Credits

vimado's own code is MIT ([LICENSE](../LICENSE)). Bundled third-party work keeps its own licence: the fonts (SIL OFL 1.1,
Permanent Marker: Apache 2.0; texts in `fonts/`), Lucide icon shapes (ISC and MIT), the Atelier Forest colours, dkjson
and the virtual keyboard protocol (MIT). Where each comes from:

- **Design:** "Awesome WM · Manga Theme" — Claude Design handoff bundle.
- **Wallpapers:** `wallpapers/city.svg` — from the same Claude Design project (it carries its C2PA
  provenance manifest). `wallpapers/cat-warrior.svg` — drawn for vimado in code by its AI agent, vimi, at the
  author's direction; its lettering is hand-drawn paths, no font.
- **Fonts:**
  - Inter Tight, Inter, JetBrains Mono — SIL Open Font License 1.1 (fonts/*-OFL.txt), shipped
    unmodified. https://github.com/googlefonts/inter-gf-tight,
    https://github.com/rsms/inter, https://github.com/JetBrains/JetBrainsMono
  - Full table with versions, sha256 and packages: docs/ASSETS.md
  - Iosevka Charon, Iosevka Charon Mono — SIL Open Font License 1.1 (fonts/IosevkaCharon-LICENSE.md,
    fonts/IosevkaCharonMono-OFL.txt). https://github.com/be5invis/Iosevka
  - Darumadrop One — SIL Open Font License 1.1. https://fonts.google.com/specimen/Darumadrop+One
  - Yusei Magic — SIL Open Font License 1.1. https://fonts.google.com/specimen/Yusei+Magic
  - Permanent Marker — Apache License 2.0 (fonts/PermanentMarker-LICENSE.txt). https://fonts.google.com/specimen/Permanent+Marker
  - Caveat Brush — SIL Open Font License 1.1 (fonts/CaveatBrush-OFL.txt). https://fonts.google.com/specimen/Caveat+Brush
- **Themes:** `nahui-vivid` and `nahui-vivid-light` use the Atelier Forest base16 palette by Bram de Haan
  (MIT, docs/licenses/AtelierSchemes-LICENSE.txt, https://github.com/atelierbram/base16-atelier-schemes), via
  vivid's vital theme. `nahui-aero` and `nahui-vaporwave`, and their wallpapers, are drawn from the author's Cool
  Chess design system.
- **Icons:** nahui's line pictograms (`vimado/lineicons.lua`) use shapes from Lucide (https://lucide.dev), ISC, some
  of them from Feather by Cole Bemis, MIT; both texts are in docs/licenses/Lucide-LICENSE.txt. The same as Lucide's:
  `agent` (arrow-left-right), `marked` (check), `maximized` (maximize-2), `ontop` (arrow-up-to-line), `docked`
  (panel-left), `scratch` (panel-top-open), `mode` (chevron-right), `plus`, `close` and `closed` (x). `empty` is
  Lucide's inbox with its corners cut straight. The others are vimado's, some with a stroke in common.
- **WM:** AwesomeWM — https://awesomewm.org
- **Earlier work, by the author:** vivid, a modal setup for awesome in MoonScript (2017 to 2026), where vimado's modal
  layer comes from, and fllowm, an AI layer for awesome, where vimado AI comes from. Neither is public.
- **Earlier work, by others:** howm by Harvey Hunt (2014, https://github.com/HarveyHunt/howm), an early window manager
  with vim's operators, counts and motions on windows. vimado uses none of its code (howm is GPL-2.0, vimado is MIT).
- **MCP core:** `vimado/mcp/` is ported from AwesomeCPWM, the author's earlier MCP server for awesome (MIT).
- **JSON:** `vimado/vendor/dkjson.lua` by David Heiko Kolf (MIT, text in the file). http://dkolf.de/dkjson-lua/
- **Protocol:** `bin/protocol/virtual-keyboard-unstable-v1.xml` from wlroots (MIT, text in the file).
