# Gutter

The gutter (the aux bar until #324; vim's sign column, and the space between comic panels): the manga shell's side wibar, now the document's minimap (ADR 0015), a strip on the left toggled with `mod+b`. The CSS keeps the `wm-auxbar` / `wm-aux-*` class names. In awesomewm this is a second `awful.wibar{ position = "left" }`.

**Provide** an `aside.wm-auxbar.is-minimap` straight inside `wm-desktop`, holding `wm-aux-tags` (one `wm-aux-line is-wrap` per line of the document: a `.num`, then a `.cells` box of one `wm-aux-cell` per client in `mod+j` order; `is-focus`, `is-selected`, `is-occupied` on the line; `is-master`, `is-cursor`, `is-more`, `is-big` on a cell, an optional `<i class="mark">` letter), a `wm-aux-spacer`, `wm-aux-sys` of `wm-aux-widget` (`.lbl` / `.val`, `is-alert` past threshold), and `wm-aux-player` (`wm-aux-play`, `wm-aux-track` with the artist in `<b>`, `wm-aux-prog` with `--p`, `wm-aux-pct`).

- Lines are dynamic and unnamed: as many rows as the screen has lines, from one. A row is a short text line of cells, master first. Clients cut into a register are absent; an empty line is just its number.
- **A cell is a shogi piece (#274):** an upright 17 x 17px pentagon with a 4px roof, the point up in both skins and both bar positions. Its content is the client's **label** (1-2 display columns: two Latin characters or one wide CJK one, as written) with the **class initial** small at its base in a `<small>` (8px, lower case, 0.7). A client with no label shows its class initial alone, centred. Every cell is the same size (no rank size); plain cells sit at 0.75.
  - `is-master`: a dot at the roof's apex, full opacity (it replaces the old underline, which the base mark would hit).
  - `is-marked`, `is-urgent`, `is-agent` (promoted; when several apply, agent > urgent > marked as in `vimado/states.lua`): glyphs and outline in `client-border-marked` / `client-border-urgent` / `agent`, and the roof filled solid in that ink, the piece's red side. A promoted master's dot is knocked out to `aux-bg`.
  - `is-frozen`: a dashed outline in `client-border-frozen` (a promotion still sets the colour).
  - `is-cursor`: the whole pentagon filled with `accent`, glyphs `--wm-on-fg`; a promoted cursor keeps the state ink in its roof only.
  - **One-character labels** (`k`, `n`, a class initial alone) are set larger (`is-big`, 13px against 10px), so a lone letter fills its piece.
  - **Mark letters** (`vimado/marks.lua`): a client with a letter mark shows it on its cell's top-right corner, 7px bold `aux-fg` on `aux-bg`, ringed in `task-mark` like the task bubble (knob: mark display).
  - Row metrics (96 dpi, normal density): a one-row line is 27px tall (25 compact), a two-row line 46px. Its width is pad 6 + number + gap 2 + 3 x 17 + 2 x 2 + pad 3 + the 2px edge = 79px with three cells (was 67); every term scales with the chrome font and DPI on its own (`vimado/minimap.width`). The bar's minimum (`aux-w`) is unchanged.
- **Two rows (#325):** a line wraps to at most 2 rows of 3 cells (knob: row count); vertical room is cheaper than width. A longer line shows five cells and a `+n` cell (`is-more`): not a piece but a dashed box as tall as one and at least 17px wide, 8px text, filled with the accent when the focused client is among the hidden (`is-cursor`). The stage keeps the rest.
- **Paragraphs (#361, ADR 0020):** a paragraph is a run of adjacent lines in one ink (`t p`, `t a`). Only while the document has two or more: every line gets `data-para="<ink>"` (red, green, yellow, blue, magenta, cyan, white, black; it sets `--para` to that `ansi-*`), and a paragraph's last line, except the document's, `is-para-end`. One paragraph (the default) draws nothing new.
  - **manga:** a `--wm-aux-mark` (3px) rail in `--para` on the line's left edge, where the viewed line's accent edge sits (viewing a line makes its paragraph's ink the accent, so that edge is the same ink); a line viewed alongside keeps its `aux-fg` edge. The rule under `is-para-end` is a solid `--wm-aux-hair` (1.5px) `aux-fg` rule instead of the dashed one: panels in a comic.
  - **nahui:** one accent, so no rail: `is-para-end` is followed by a 4px `surface-1` band, hairlines both sides, vim's blank line that ADR 0020's ink runs replaced. Height only; the width is unchanged.
  - Portrait: the rail runs along the bottom edge; the solid rule / band sits right of the paragraph's last line.
  - A closed fold's row (`2›3`, #231; its look: below) takes its first line's `data-para`, and is `is-para-end` only when its last line ends a paragraph: a break inside the fold stays hidden, as its lines do.
- **Closed folds (#371, #231, ADR 0021):** a closed fold is one row, `is-fold`, standing on its first line; the lines after it leave the gutter and the top bar. Its `.num` reads the range, its `.cells` hold every window in the fold in line order (past five, the `+n` cell as for a long line). Focus, viewed-alongside and hover fills win over the fold's own marks below; the range and chevron still tell it apart.
  - **manga:** `3›6`, and a folded page edge under the row: its dashed rule becomes a solid 1px `aux-fg` hairline, a second one 2px below it.
  - **nahui:** `›3-6`, the `›` in `fg-3` (written by the stylesheet; `.num` holds `3-6`), and the row on a `surface-1` band.
  - **Meeting a paragraph break** (the fold's last line ends a paragraph, `is-fold is-para-end`): manga's second hairline is the solid `--wm-aux-hair` break rule, so the edge reads as a page edge on a panel border; nahui keeps both bands, the fold's on the row and the 4px blank line under it, its hairline between them.
  - Portrait: the edge sits right of the row (manga); the band is the row's own fill (nahui).
- Click a cell to focus that client, a number to view its line.
- **manga:** light `paper` strip against the ink top bar, 1.5px `ink` rules and piece outlines (square; the cursor keeps its ink outline), dashed `ink-4` row rules; the viewed line is an `ink` block with a 3px accent edge; lines viewed alongside (shift+click, `V`) get `paper-2` with an `ink` edge.
- **nahui:** `surface-0` strip, hairline rules and 1px piece outlines (1.5px radius at the base; the cursor's outline is the accent); focus = `accent-soft` with a 2px accent edge.
- When the gutter is on, drop the unviewed lines from the top bar (see Bar).
- Folded widgets and the stacked now playing: see Widgets. Middle-click on a cell runs the client action (#323).
- `is-compact` hides the widgets and progress bar for short screens (the manga shell's 720 / 540px steps); the cells stay.
- Portrait screens (`data-aux="bottom"`): the rows run left to right in a bottom bar, the accent edge at the bottom.
- On a laptop `wm-aux-sys` ends with a `bat` widget (`87`, `+87` while charging), `is-alert` at the low threshold while discharging. No battery, no cell.
- The play button is the one solid `accent` cell besides the cursor; alerts colour the value, never the label.
- `wm-aux-tag` / `wm-aux-name` (the nine named tags) stay in the stylesheet for the legacy layout only.
