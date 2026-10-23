# SplitPane

A two-pane split with a draggable bar.

**Provide** exactly two `wm-split-pane` children around one `wm-split-bar`; optionally `v` (stacked), an initial `flex: 0 0 N%` on the first pane and `data-min` (smallest pane in percent, default 15). Give it a height.

- The bar is a 7px strip: manga fills it with 50% screentone so it reads as paper; nahui's `halftone-ink` is transparent, so it is a plain hairline strip.
- Behaviour comes from `Vimado.mount()` in `bundle.js` (pointer drag). Without it the split is static.
