---
status: accepted
---

# 27. The scroll layout: a line as a strip

Date: 2026-12-19

## Status

Accepted (decisions by the maintainer on 2026-12-18 and 2026-12-19, epic #593, #606).
Amended 2026-12-19: both skins run the strip left to right (#610), superseding "Direction per skin".
Amended 2026-12-22: a vertical strip on portrait screens, top to bottom in both skins (#630).

## Context

Tile and fair squeeze a line's words to fit the screen. PaperWM and niri lay a workspace's windows
side by side in columns on a strip that runs past the screen edge; each column keeps its width and
the view follows focus. That is how vim shows a long line with `nowrap`, and it matches ADR 0012:
a tag is a line, its clients are words in `mod+j` order, `j`/`k` move between lines and `h`/`l`
between words. No awesome version exists.

Two constraints come from awesome itself (S0, #593, on 4.3 and somewm):

- A client keeps `c.screen` while its rect meets that screen; otherwise it takes the screen nearest
  its rect's top-left, and awful retags it onto that screen's selected tag. For vimado the word moves
  to another line. somewm also clamps the client into the new screen, so a wrong park is visible.
- X11 origins are int16: x -40000 is silently not applied on 4.3.

`z` is client mode (ADR 0016), so vim's `zh` `zl` `zs` `ze` are taken: `z h` / `z l` move a
floating client and `z s` is sticky.

## Decision

**`scroll` is a vimado layout: a pure strip (`vimado/scroller.lua`) and an awesome layout around it
(`vimado/layouts/scroll.lua`), following ADR 0022's split.**

- **One window per column.** A client stays one word; no stacked columns. Columns are client ids in
  `mod+j` order with a width fraction each, cycled through set fractions as in niri.
- **Direction per skin** (superseded, see the amendment). manga runs right to left: the strip starts at the right edge and new
  windows go to the left. nahui runs left to right. `h`/`l` keep meaning previous / next word;
  only the screen direction flips. The pure module mirrors rects for right to left.
- **The view follows the cursor.** The scroll offset is kept per tag. Focus connects to an arrange
  (focusing a parked client does not arrange by itself), and the view moves just enough to keep
  the focused column plus `sidescrolloff` in view. A scroll is one arrange.
- **No animation.** The view snaps.
- **Default for new tags.** `scroll` becomes the default layout of new lines; tile and the rest
  stay in the switcher. A user's own `layout` setting and tags' saved layouts are kept.
- **Edges: vimado's edge tabs by default.** Columns that do not fit go fully off screen. At each
  screen edge with hidden words vimado draws a tab: the next word's glyph, class or ink and a count
  of the hidden words. It is chrome (one wibox per edge, themed per skin from the tokens), never a
  window, at least `hit_min` wide with its width from `density`; a tap scrolls.
- **Opt-in natural cut.** With one screen, a column that straddles the edge may sit at its true
  strip position, cut by the screen edge (niri). It is checked against the live screen count, so a
  monitor added or removed (RandR) switches between cut and tabs.
- **Parking.** A column that is off screen is parked at a far point whose nearest screen is its
  own (`park_point`, pure, busted-tested): the first of below / above / left / right of the screen
  at +-30000 that passes a nearest-screen check over every screen's geometry. Its size is kept, so
  un-parking is a move. Never `c.hidden` or `c.minimized`: the document skips those words, and a
  minimized client leaves `p.clients`. A screen boxed in on all four sides has no such point; the
  layout then overlaps it by 1px behind the bar or gutter, which keeps the screen. The cut mode
  still parks every fully-off column.
- **Keys under `g`.** vim's `g0` / `gm` / `g$` act on the screen view of a `nowrap` line, so the
  view keys join the `g` (go) prefix: `gh` / `gl` scroll one column toward the strip's start /
  end (logical, mirrored in manga), `gs` / `ge` put the cursor's column at the start / end edge
  (vim's `zs` / `ze`), `gm` centres it. Column width is client mode's existing `z H` / `z L`
  (narrower / wider): the same action as for a floating or tiled client, so no new key.
  ADR 0016 holds: one action, one key, and globals derive as `mod+g h` and so on.
- **Setting:** `scroll = { edge = "tabs" | "cut" }`, default `"tabs"`. The same table takes the
  later knobs (`sidescrolloff`, the width fractions).
- **Minimap.** The gutter's minimap marks the part of a scroll line that is on screen.

## Consequences

- vimado gets a scrolling layout with no dependency, and a long line keeps every word readable.
- Parked X11 clients stay mapped and keep painting; S7 (#612) measures the cost with `make bench`.
- Parked clients are `isvisible()`: `mod+j`/`k`, the tasklist and the minimap keep them as words.
  Sloppy focus cannot reach them. A removed screen moves them to a remaining head, where the
  layout places them; a restart re-manages them onto their own screen.
- Each screen gets up to two edge-tab wiboxes, drawn with vimado/draw and the minimap's cell look.
- `z H` / `z L` mean "this client narrower / wider" across layouts; in scroll they step the
  column's fraction.
- New lines open in a layout users have not seen before; the switcher and `layout` take them back.
- Not in scope: touch swipe (with the tablet epic, #462), stacked columns, animation.

## Amendment: both skins run left to right (2026-12-19, #610)

Decided by the maintainer. In manga only the strip ran right to left: the tasklist, the gutter
minimap, tag order and `h` / `l` all run left to right, so `l` moved focus left on screen while
the tasklist's highlight moved right. Consistency wins over the manga reading direction.

- The strip starts at the left edge in both skins; new words go to its right end.
- The edge tabs and the minimap's viewport mark follow: the start tab is on the left.
- `vimado/scroller.lua` keeps its `rtl` mirroring (pure, specced); no skin sets it and there is
  no knob for it (YAGNI).

## Amendment: a vertical strip on portrait screens (2026-12-22, #630)

Decided by the maintainer (2026-12-19 and 2026-12-21). Portrait screens default to `scroll` (#610),
and a strip of columns there leaves each word a sliver of a narrow screen.

1. **Axis and direction.** A screen taller than it is wide runs the strip top to bottom, one
   window per row across the full width; a landscape one keeps the horizontal strip. The axis
   follows the live screen geometry, so an `xrandr` change or rotation flips it at the next
   arrange. Both skins run it top to bottom: Japanese vertical text runs top to bottom too, so
   manga's right to left mirror (kept unused in `vimado/scroller.lua`) applies only to the
   horizontal axis, and never to the vertical one.
2. **Keys.** `gk` / `gj` scroll the vertical strip one row toward its start / end (`{n}gk`: n
   rows), as `gh` / `gl` do horizontally; each pair acts only on its own axis. `gs` / `ge` / `gm`
   align the focused row to the top / bottom edge or the centre. Client mode `z K` / `z J` step the
   row's height through the `scroll.widths` presets, matching client mode's `K` / `J`
   (shorter / taller); `z H` / `z L` keep stepping the same size.

Consequences: `vimado/scroller.lua` stays one-dimensional and pure: it transposes the work area on
the way in and the rects on the way out (specced on both axes). The edge tabs turn 90 degrees,
`hit_min` high on the top and bottom edges. Parking is unchanged: below the screen first, then
above, then the sides (#593 S0), on one head or several. Several windows stacked in one row
(niri's columns) stay out of scope.
