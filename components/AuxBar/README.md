# AuxBar

The side wibar from the manga shell, now the document's minimap (ADR 0015): a strip on the left, toggled with `mod+b`. In awesomewm this is a second `awful.wibar{ position = "left" }`.

**Provide** an `aside.wm-auxbar.is-minimap` straight inside `wm-desktop`, holding `wm-aux-tags` (one `wm-aux-line` per line of the document: a `.num`, then one `wm-aux-cell` per client in `mod+j` order; `is-focus`, `is-selected`, `is-occupied` on the line; `is-master`, `is-cursor`, `is-more` on a cell), a `wm-aux-spacer`, `wm-aux-sys` of `wm-aux-widget` (`.lbl` / `.val`, `is-alert` past threshold), and `wm-aux-player` (`wm-aux-play`, `wm-aux-track` with the artist in `<b>`, `wm-aux-prog` with `--p`, `wm-aux-pct`).

- Lines are dynamic and unnamed: as many rows as the screen has lines, from one. A row is a short text line: a cell is the client's class initial, the master first and underlined (`is-master`), the focused client filled with the accent (`is-cursor`). Clients cut into a register are absent; an empty line is just its number.
- Width: the strip grows by cells only, up to 3 a row; a longer line shows two cells and a dashed `+n` cell (`is-more`, which takes `is-cursor` when the focused client is among them). The stage keeps the rest.
- Click a cell to focus that client, a number to view its line.
- **manga:** light `paper` strip against the ink top bar, 1.5px `ink` rules, dashed `ink-4` row rules; the viewed line is an `ink` block with a 3px accent edge; lines viewed alongside (shift+click, `V`) get `paper-2` with an `ink` edge.
- **nahui:** `surface-0` strip, hairline rules; focus = `accent-soft` with a 2px accent edge.
- When the side bar is on, drop the unviewed lines from the top bar (see Bar).
- `is-compact` hides the widgets and progress bar for short screens (the manga shell's 720 / 540px steps); the cells stay.
- Portrait screens (`data-aux="bottom"`): the rows run left to right in a bottom bar, the accent edge at the bottom.
- On a laptop `wm-aux-sys` ends with a `bat` widget (`87`, `+87` while charging), `is-alert` at the low threshold while discharging. No battery, no cell.
- The play button is the one solid `accent` cell besides the cursor; alerts colour the value, never the label.
- `wm-aux-tag` / `wm-aux-name` (the nine named tags) stay in the stylesheet for the legacy layout only.
