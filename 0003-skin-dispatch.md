---
status: accepted
---

# 3. Skin dispatch: the theme id prefix names the skin

Date: 2026-10-28

## Status

Accepted

## Context

vimado has two skins, manga and nahui (#32). The design system's eight themes are skin × mode:
`manga-kami` … `manga-sakura`, `nahui-midnight`, `nahui-paper` (README "Themes = skin × mode").
Both skins share one token contract (the role tokens in `vimado/tokens.lua` have the same keys),
but differ in copy (sentence case vs lowercase with kaomoji), per-tag inks (manga only), metrics
(screen edge 8 vs 10px, bar 26 vs 28px, titlebar 22 vs 26px), fonts and the drawing of the bar,
titlebars and wallpaper. The question was where the skin is chosen and how modules branch on it.

## Decision

- No `skin` setting. `vimado/skin.lua` (pure) derives it from the theme id prefix: `skin.of(id)`,
  raising on an unknown prefix. `palette.apply` sets `palette.skin`; it changes only with the theme
  (restart, like theme and density).
- What differs as data lives in `vimado/skin.lua`, keyed by skin: `traits` (behaviour flags such as
  `tag_inks`), `strings` (one table per skin with the same keys, never one string transformed),
  `metrics` (overrides merged over the density table, per density, by `skin.apply_metrics` after
  `density.apply`).
- Colours stay in the role tokens: a module that only paints roles needs no skin branch.
- Runtime modules whose drawing differs branch on `palette.skin` inside their own construction
  functions (wibar, titlebars, wallpaper); no per-skin module files until a rule of three shows
  a shared shape.

## Consequences

- One knob (`theme`) selects everything; an invalid combination (manga theme, nahui skin) can't
  be configured. A future third skin is a new prefix plus a `traits`/`strings`/`metrics` entry.
- Pure modules (rofi, kitty, settings) take the skin as an argument or read it from `palette`, so
  busted covers both skins without awesome.
- `strings` key parity is enforced by `spec/skin_spec.lua`; a string added for one skin fails
  until the other has it.
- Selecting a nahui theme before the later slices land gives manga chrome in nahui colours. The
  docs say so; it is reversible by switching the theme back.
- The per-skin metric table only holds values the spec gives (nahui normal density). touch and tv
  keep the density table in both skins until the design source states nahui values.
- Branching in drawing code spreads `if palette.skin == "nahui"` across the wibar, titlebars and
  wallpaper. If those branches grow past a few per module, revisit with per-skin builders.
