# AuxBar

The side wibar from the manga shell, now the document's minimap (ADR 0015): a strip on the left, toggled with `mod+b`. In awesomewm this is a second `awful.wibar{ position = "left" }`.

**Provide** an `aside.wm-auxbar.is-minimap` straight inside `wm-desktop`, holding `wm-aux-tags` (one `wm-aux-line` per line of the document: a `.num`, then one `wm-aux-cell` per client in `mod+j` order; `is-focus`, `is-selected`, `is-occupied` on the line; `is-master`, `is-cursor`, `is-more` on a cell), a `wm-aux-spacer`, `wm-aux-sys` of `wm-aux-widget` (`.lbl` / `.val`, `is-alert` past threshold), and `wm-aux-player` (`wm-aux-play`, `wm-aux-track` with the artist in `<b>`, `wm-aux-prog` with `--p`, `wm-aux-pct`).

- Lines are dynamic and unnamed: as many rows as the screen has lines, from one. A row is a short text line of cells, master first. Clients cut into a register are absent; an empty line is just its number.
- **A cell is a shogi piece (#274):** an upright 17 x 17px pentagon with a 4px roof, the point up in both skins and both bar positions. Its content is the client's **label** (1-2 display columns: two Latin characters or one wide CJK one, as written) with the **class initial** small at its base in a `<small>` (8px, lower case, 0.7). A client with no label shows its class initial alone, centred. Every cell is the same size (no rank size); plain cells sit at 0.75.
  - `is-master`: a dot at the roof's apex, full opacity (it replaces the old underline, which the base mark would hit).
  - `is-marked`, `is-urgent`, `is-agent` (promoted; when several apply, agent > urgent > marked as in `vimado/states.lua`): glyphs and outline in `client-border-marked` / `client-border-urgent` / `agent`, and the roof filled solid in that ink, the piece's red side. A promoted master's dot is knocked out to `aux-bg`.
  - `is-frozen`: a dashed outline in `client-border-frozen` (a promotion still sets the colour).
  - `is-cursor`: the whole pentagon filled with `accent`, glyphs `--wm-on-fg`; a promoted cursor keeps the state ink in its roof only.
  - Row metrics (96 dpi, normal density): a row is 27px tall (25 compact), was 23 / 21. Its width is pad 6 + number + gap 2 + 3 x 17 + 2 x 2 + pad 3 + the 2px edge = 79px with three cells (was 67); every term scales with the chrome font and DPI on its own (`vimado/minimap.width`). The bar's minimum (`aux-w`) is unchanged.
- Width: the strip grows by cells only, up to 3 a row; a longer line shows two cells and a `+n` cell (`is-more`): not a piece but a dashed box as tall as one and at least 17px wide, 8px text, filled with the accent when the focused client is among the hidden (`is-cursor`). The stage keeps the rest.
- Click a cell to focus that client, a number to view its line.
- **manga:** light `paper` strip against the ink top bar, 1.5px `ink` rules and piece outlines (square; the cursor keeps its ink outline), dashed `ink-4` row rules; the viewed line is an `ink` block with a 3px accent edge; lines viewed alongside (shift+click, `V`) get `paper-2` with an `ink` edge.
- **nahui:** `surface-0` strip, hairline rules and 1px piece outlines (1.5px radius at the base; the cursor's outline is the accent); focus = `accent-soft` with a 2px accent edge.
- When the side bar is on, drop the unviewed lines from the top bar (see Bar).
- `is-compact` hides the widgets and progress bar for short screens (the manga shell's 720 / 540px steps); the cells stay.
- Portrait screens (`data-aux="bottom"`): the rows run left to right in a bottom bar, the accent edge at the bottom.
- On a laptop `wm-aux-sys` ends with a `bat` widget (`87`, `+87` while charging), `is-alert` at the low threshold while discharging. No battery, no cell.
- The play button is the one solid `accent` cell besides the cursor; alerts colour the value, never the label.
- `wm-aux-tag` / `wm-aux-name` (the nine named tags) stay in the stylesheet for the legacy layout only.
