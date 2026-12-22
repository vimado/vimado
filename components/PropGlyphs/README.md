# PropGlyphs

The client property glyphs: eleven states a window can be in, one glyph each, in one fixed order. The titlebar (Client: its head, or the opt-in foot), a titlebar-less task (Tasklist) and the gutter use the same set; `vimado/clientprops.lua` (#320) turns a client into the ordered list.

**Provide** a `wm-props` group of `wm-prop[data-prop]`, each holding a `wm-glyph` slot: the nahui line SVG in `wm-only-nahui`, the manga glyph in `wm-only-manga`. Emit only the properties the client has, in the order below.

| # | id | manga | nahui (24 grid, 1.75px stroke) | ink |
| --- | --- | --- | --- | --- |
| 1 | `master` | `★` | crown: `M3 7l4 4 5-7 5 7 4-4-2 11H5Z`, `M5 21h14` | `accent` |
| 2 | `floating` | `⧉` | picture-in-picture: rect 2,4 20x16 r2; rect 12,11 7x6 | secondary |
| 3 | `docked` | `⊏` | panel left: rect 3,3 18x18 r2; `M9 3v18` | secondary |
| 4 | `sticky` | `▪` | pin: `M12 17v5`, `M5 17h14l-2-5V4H7v8Z` | secondary |
| 5 | `ontop` | `⌃` | arrow up to line: `M5 3h14`, `M12 21V7`, `m6 13 6-6 6 6` | secondary |
| 6 | `maximized` | `⤢` | maximize: `M15 3h6v6`, `M9 21H3v-6`, `M21 3l-7 7`, `M3 21l7-7` | secondary |
| 7 | `fullscreen` | `⛶` | corners: `M3 8V3h5`, `M16 3h5v5`, `M21 16v5h-5`, `M8 21H3v-5` | secondary |
| 8 | `frozen` | `❄` | snowflake: `M12 2v20`, `M4.9 7l14.2 10`, `M19.1 7 4.9 17`, `m9 4 3 3 3-3`, `m9 20 3-3 3 3` | secondary |
| 9 | `marked` | `✓` | check: `M20 6 9 17l-5-5` | secondary |
| 10 | `scratch` | `≋` | dropdown panel: rect 3,3 18x18 r2; `M3 9h18`, `m9 14 3 3 3-3` | secondary |
| 11 | `agent` | `⇄` | arrows: `M8 3 4 7l4 4`, `M4 7h16`, `m16 21 4-4-4-4`, `M20 17H4` | `agent` |

- **Master** replaces the old `M` badge. In the gutter the master keeps its roof dot (see Gutter); the glyph is for bars.
- **Secondary** is the surface's own secondary text: `ctl-fg` in the titlebar head, `fg-3` in the foot, `task-fg-minimized` on a task. manga's head sets master and agent in `ctl-fg` too (see Client). Frozen and marked stay secondary on purpose: `client-border-frozen` is 2.0:1 on nahui's `surface-0` and `client-border-marked` 2.4:1 on nahui-paper, under the 3:1 an icon needs; the client's border still carries those inks.
- **manga** glyphs are set in the mono face (Iosevka Charon Mono carries all eleven); `▪` and `⌃` are AwesomeWM's own tasklist markers, `⇄` matches the Agent chip. None collides with an app glyph (Icons) or a layout glyph (Layouts).
- **nahui** draws 11px line pictograms, `currentColor` stroke, round caps and joins, no fill.
- `marked` is the client's awful `marked` flag; letter marks (`m{a-z}`) are a different thing and show as letters (Tasklist, Gutter).
- **Docked** (ADR 0028, #651): a client docked to a screen edge (`z p`, `vimado/docker.lua`). It replaces `floating`, which docking sets, as maximized and fullscreen do. One glyph for all four edges: where the client sits shows the edge. manga `⊏` (an open box against its wall; `◧` is the tileleft layout glyph, `▌` the palette caret), nahui a panel-left pictogram. Candidates on the card: B `⇤` / arrow to line (`M3 4v16`, `M21 12H7`, `m12 7-5 5 5 5`), C `▐` / wall + window (`M3 3v18`, rect 7,6 14x12 r2). In the gutter a docked piece is `is-docked` (see Gutter). No panel gutter is drawn on the dock's inner side: the gap between the dock and the tiled rest is already the panel gutter, as between tiled clients.
- Never colour alone: every state here is a glyph, the inks only reinforce it.
