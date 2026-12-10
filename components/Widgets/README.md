# Widgets

The monitoring widgets folded, and the stacked now playing (#326). The widgets (cpu, mem, gpu, net, vol, bat) sit in the gutter (manga, and nahui with the gutter on) or in the nahui top bar.

**Provide** the usual `wm-aux-sys` / `wm-widgets` with `is-folded`, each widget's `.lbl` cut to one lower-case letter (`c`, `m`, `g`, `n`, `v`, `b`) and its `.val`, then a `wm-fold-toggle`. For now playing, a `wm-aux-player is-stacked` whose `wm-aux-stack` holds the `wm-aux-track` and the `wm-aux-prog`; `is-horiz` on a portrait (bottom) gutter.

- **Folded is the default** (knob: fold default per widget). A folded widget is its letter and its value: two to a row in the gutter, one run on the bar. Alerts colour the value only (`is-alert`), never the letter.
- **Unfold** with the toggle (`▾` / `›`) or a key: the full label, value and (nahui) the sparkline come back, as in Bar and Gutter. The fold state survives `awesome.restart()`.
- Folded widgets poll less often or skip repaints; a hidden value need not be fresh to the second.
- **Now playing stacked:** the track and its progress bar run side by side along one length: text over bar in the bottom gutter, text beside bar in the side gutter (read with the head tilted, as the rotated track is). The bar no longer takes its own 60px run, so more of the title shows. The play button keeps its solid `accent` cell; the percentage follows the stack.
