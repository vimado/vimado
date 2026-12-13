# 23. somewm: one tree with a drawing layer, or chrome per backend

Date: 2026-12-12

## Status

Proposed (#216). Not decided: the human picks an option before the widget-port epic starts.

## Context

somewm 2.1.0 is a Wayland compositor with AwesomeWM's Lua API (awesome-git flavour). #216 booted vimado on its
headless test host. Since #216, `vimado/compat.lua` covers the API that was dropped or moved: `naughty.notify` ->
`naughty.notification`, textbox `get_preferred_size` -> a Pango measure, `gears.wallpaper` -> `awful.wallpaper`,
`awful.rules` -> `ruled.client`. On awesome 4.3 each call is unchanged, and `make test-somewm` guards it.

Drawing is the larger gap. somewm lays out every wibox with Clay. A widget with its own `fit`, `layout` or `draw`
has no describer, so Clay refuses it and its whole subtree (`wibox.clay: <class> draws itself ... and is left out
of the tree`). `wibox.widget.base.fit_widget` is gone too. Measured on 2026-12-12:

- Refused at boot: `vimado.sidebar` (minimap cells), `vimado.sysmon.folded`, `vimado.player.stack`, `vimado.ui` (rule
  and pictogram boxes).
- Not openable (`fit_widget` nil): the command palette, the desk menu, the OSD.
- Self-drawn in the source (static count): about 20 widgets in `wibar`, `titlebars`, `sidebar`, `ui`, `deskmenu`,
  `cmdpalette`, `widgets/sysmon`, `lineicon`, plus 4 in vimado AI (`vimado/ai/widget`, `wibar_pill`). Add to these
  two `bgimage` painters (wibar tag marks, power screentone).
- Drawn into image surfaces already: the wallpaper, and `ui`'s cairo tiles. An `imagebox` of a surface passes
  Clay, so this code carries over.

Shared either way: every pure module (geometry, hit tests, state, keytables) and the modal layer.
`awful.keygrabber`, `root.keys` and `awesome.xkb_get_group_names` exist on somewm. The open question is how the
drawing code gets there.

## Options

**A. One tree with a drawing layer.** A `vimado/draw` module exposes the few primitives vimado's custom widgets
use (a sized box, a dot, a dashed rule, a cell grid, a pictogram). On awesome they are `fit`/`draw` widgets, as
now. On somewm they are an `imagebox` over a cairo surface that vimado paints itself, or plain Clay-describable
containers.
- One codebase, so every feature lands on both backends, and `make test-somewm` keeps the second backend honest.
- Each self-drawn widget is rewritten once, onto the layer. Some 4.3 widgets get simpler.
- Surface-backed widgets re-raster on every change and size, and hit testing moves to vimado (the pure `rects` and
  `hit` helpers, such as `minimap`, already exist).
- The layer is an abstraction justified by two real backends, not a hypothetical one.

**B. Chrome per backend.** `vimado/chrome/awesome/*` keeps today's widgets. `vimado/chrome/somewm/*` rebuilds them
from Clay containers. `init.lua` picks one at setup.
- 4.3 code is untouched. Each side uses its backend natively: Clay layout and animations, and no surface
  re-rasters on somewm.
- Two copies of about 20 widgets, so every chrome change (the design system ships often) is made twice or drifts.
  The bars, titlebars and palette are where most UI issues land.
- It suits the case where somewm will replace awesome 4.3, because the awesome side then freezes and goes away.

## Decision

Open. To decide: is somewm a second backend kept alongside 4.3 (favours A), or 4.3's successor (favours B)? And
is a re-rastered surface acceptable for the minimap and bar sparklines?

## Consequences

To be written once an option is chosen. Either way, the session daemons (xrandr, xset DPMS, xsettingsd, picom,
xss-lock + i3lock, maim + xclip, Xephyr) get Wayland issues of their own, as #216 lists.
