---
status: accepted
---

# 28. Dock a client to a screen edge with struts

Date: 2026-12-22

## Status

Accepted (#277, with the plan by the maintainer on 2026-12-22).

## Context

A client docked to a screen edge keeps a strip, and the layout tiles the rest of the screen, like
a manga panel. awesome 4.3 has the parts: `c:struts{}` shrinks the screen's workarea and
`awful.layout` re-arranges on `property::struts` (`awful/layout/init.lua:267`). Unlike fake
screens (#276), this works on one RandR screen.

awesome already docks by mouse: `awful/mouse/snap.lua:212-226` sets `struts[edge] = width` for a
floating `c.dockable` client dragged to an edge. A prototype (vimado on a nested Xvfb, 1280x1024,
gutter 40 px, top bar 28 px, border 2 px, scroll layout) measured what that misses:

- **Struts combine by max from the screen edge**, not by sum. A client at x 40, 400 px wide, with
  `left = 400` gave a workarea at x 400: the gutter's 40 px were swallowed and the tiled rest
  overlapped the client. `left = 40 + 400 + 2 * 2 = 444` gave x 444, the right split. A tiled
  client then sat at x 454 (gap 10).
- **The strut follows the client's visibility for free.** Viewing another line, minimizing, or
  `c.hidden` (what a cut does, `vimado/modes/operate.lua`) gave back the full workarea; viewing the
  line, restoring or showing took it again. Fullscreen on the docked client kept the strut and
  restored the strip after.
- **The strut survives `awesome.restart()`, the placement does not.** After a restart the client
  still had `left = 444`, but manage placed it at x 444, outside its own strip: a dead strut.
- The gutter's width changed (40 to 32 px) while the prototype ran, and `Zb` hides it: a dock's
  x must follow the other struts of its edge.

Client mode (`z`, ADR 0016) holds every action about one client. Its taken keys: `h j k l`
move, `H J K L` resize, `f m n z o \ | t b s y - = , r i`, and the `g1`-`g9` placement prefix.
Free letters include `p` (vivid's "pinned", never ported).

## Decision

**vimado docks a floating client to one screen edge and owns the strut: `vimado/dock.lua` (pure:
geometry, strut, knob check; busted) and `vimado/docker.lua` (runtime).**

- **Shape.** One edge per client. Docking floats the client and places it flush to that edge of
  the workarea *without its own strut*, across the full other axis. Its size is its current width
  (left / right) or height (top / bottom) when it already floats, else `dock.size` (default `1/3`)
  of that workarea. The strut is the distance from the screen edge to the client's far edge,
  border included. The client is not made sticky; `z s` still makes it a dock on every line.
- **Keys.** `z p` ("panel") then `h` / `j` / `k` / `l` docks to the left / bottom / top / right
  edge; the docked edge again, or `z p p`, undocks. `z H` / `z L` / `z K` / `z J` keep meaning
  narrower / wider / shorter / taller, anchored at the docked edge, and the strut follows the
  geometry. No new global: `mod+z p h` derives, and a `keys` path can bind one (ADR 0016).
- **Document (ADR 0012, 0015).** A docked client stays a word on its line, like any floating
  client: `w` / `b`, `dd`, a put and the minimap need no dock case. A cut hides it, which gives
  the strut back; a put shows it again, docked, on its new line. Bars are chrome; a dock is not.
- **Lifecycle.** Close, minimize, another line, a cut: nothing to do (the strut follows
  visibility). Fullscreen or maximized: nothing to do. Tiled again (`z f`): undock. Another
  screen: dock again on the same edge with the same size fraction. A change of the edge's other
  struts (gutter width, `Zb`, zen): place again.
- **Restart.** `c.vimado_dock` (the edge, plus the size) is an `awful.client.property.persist`
  property, as `vimado/scratchpad.lua` keeps its own; on manage vimado docks such a client again. No
  docstate field. A client with struts but no `vimado_dock` (a panel app) is left alone.
- **Look.** Border colours stay `vimado/states.lua`'s. A `docked` property glyph joins
  `vimado/clientprops.lua` (titlebar, tasklist, minimap) per skin, drawn first in the design
  artifact. A manga panel gutter on the dock's inner side is left to the design.
- **Mouse.** Opt-in `dock.snap` (default `false`): a floating client dropped within the snap
  distance of an edge docks through vimado's dock. Never `c.dockable`: its strut ignores the bars.
- **Setting.** `dock = { size = 1/3, snap = false }`.

## Consequences

- One screen can be split without fake screens, and tiled layouts (scroll included) fill the rest
  with no change: they read the workarea.
- Lines keep their docks: a dock belongs to its line's view, so a line can be a reading panel
  plus tiles while another line tiles the whole screen.
- vimado owns one more piece of geometry: the dock is placed again on screen, strut and resize
  changes, so `docker.lua` listens to those signals and undoes them on the screen's `removed`.
- A fullscreen client on the same line covers the dock as usual; its strip stays reserved.
- Not decided here: a dock that spans less than the full edge, two docks on one edge (the second
  goes beside the first, measured from the screen edge), somewm (its struts go through `compat`).
