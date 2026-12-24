# FullGutter

Full-height gutter (#789; built by #790 and #791): the side gutter runs the screen's full height and owns the top-left corner, the top bar starts where it ends, and the launcher sits in the corner. It also tightens the bar's layout cell and mode chip. It builds on BarSpace (1A foot block, 2A deck, 5A plain swap).

**Picked (2026-12-24): 1A, 2 P-A + H-A, 3B, 4B, 5B.**

- **Corner (#790).** The gutter's corner: the corner cell is the gutter's head, gutter-wide (80px at normal density) and bar-high.
  - It is `aux-bg` with the 22px launcher mark centred: manga the `launch-bg` `▣` block, nahui the accent compass. Click opens the launcher (mod+r).
  - Under it is an `aux-rule` like a line's (nahui `border-subtle`).
  - The gutter's keyline (`aux-border`) runs from the screen's top to its bottom.
  - The bar starts at the gutter's edge, one gutter width shorter. Its edge starts there too: nahui's focused-bar top-edge gradient (`wibar-edge`, #519) and manga's 3px mode rule (#518). The corner never paints the bar's edge.
  - manga's `▮` Zb cell stays in the bar.
- **Gutter hidden.** This covers `gutter = "auto"` with one line, `Zb`, or `gutter = false`.
  - The bar runs the full width and its first cell is the launcher (today's bar launcher, 28px), in the corner.
  - Toggling the gutter changes the corner from paper to bar and moves the launcher mark 26px.
- **Portrait and multi-head (#790).**
  - P-A, portrait: the gutter stays a bottom row the full width. The bar is full width on top with the launcher as its first cell, so the launcher is always the top-left cell. BarSpace's gutter items stay in the bar in portrait.
  - H-A, multi-head: every head is the same, with its own full-height gutter on `gutter_side` and its corner launcher. On a head right of another, the corner sits on the seam: an edge target there, not a corner.
- **Layout cell (#791).** The cell shows the glyph only (`vimado/glyphs.lua` `layout`), with 6px pads a side.
  - Width: at least `hit_min`, fixed at the widest glyph (#674). That is 26 / 33 / 56px at normal / touch / tv, against about 103px today.
  - Tooltip: the name and key, `master · mod+space`.
  - Left / right click step to the next / previous layout, as today. The switcher and the palette name every layout.
- **Mode chip (#791).** The chip stays fixed-width (#581).
  - Reserve: the widest mode word plus four pending keys (`12dd`). A longer pending line shows `…` and its last three keys.
  - Recording: an `@a` badge in `client-border-urgent` after the word, in place of the `rec @a` text. With no mode, the badge shows alone.
  - Pads: manga 6 → 3 a side and 6 → 4 inside the inverted chip; nahui 10 → 6. About 30px narrower.
- **Zen and fullscreen reveal (#790).** One chrome.
  - In zen, a hover on the top edge, the left edge or the corner reveals the bar and the gutter together, as one L with the corner launcher. The pointer leaving the L hides both.
  - A mode holding raises the same L, also over a fullscreen client.
- No new tokens. The preview's widths are estimates from character counts; the code measures them (`compat.fit`).
- **Not taken:**
  1. B, the bar-toned corner with the edge across it; C, the corner as one launcher block.
  2. P-B, the launcher in the portrait row's bottom-left; P-C, a full-height side gutter in portrait; H-B, gutters mirrored at the outer edges; H-C, one launcher on the outer head.
  3. A, two rows; C, the glyph with a three-letter name.
  4. A, pads only; C, two rows.
  5. A, each edge reveals its own bar; C, the top edge gives the full-width bar.
