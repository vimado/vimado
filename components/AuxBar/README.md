# AuxBar

The side wibar from the manga shell: a 32px strip on the left, toggled with `mod+b`. In awesomewm this is a second `awful.wibar{ position = "left" }`.

**Provide** an `aside.wm-auxbar` straight inside `wm-desktop`, holding `wm-aux-tags` (nine `wm-aux-tag`, each a number and a `wm-aux-name`; `is-focus`, `is-selected`, `is-occupied`), a `wm-aux-spacer`, `wm-aux-sys` of `wm-aux-widget` (`.lbl` / `.val`, `is-alert` past threshold), and `wm-aux-player` (`wm-aux-play`, `wm-aux-track` with the artist in `<b>`, `wm-aux-prog` with `--p`, `wm-aux-pct`).

- Tag names and the track title run bottom-to-top (rotated 180° vertical writing), as in the source.
- **manga:** light `paper` strip against the ink top bar, 1.5px `ink` rules, dashed `ink-4` cell rules; the focused tag is an `ink` block with a 3px accent edge; tags viewed alongside (shift+click) get `paper-2` with an `ink` edge.
- **nahui:** `surface-0` strip, hairline rules; focus = `accent-soft` with a 2px accent edge.
- When the side bar is on, drop the unviewed tags from the top bar (see Bar).
- `is-compact` hides the names, widgets and progress bar for short screens (the manga shell's 720 / 540px steps).
- On a laptop `wm-aux-sys` ends with a `bat` widget (`87`, `+87` while charging), `is-alert` at the low threshold while discharging. No battery, no cell.
- The play button is the one solid `accent` cell; alerts colour the value, never the label.
