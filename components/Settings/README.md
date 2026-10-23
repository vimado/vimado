# Settings

Settings rows and the pickers from nahui's Settings app, made skin-aware.

**Provide** a `wm-settings` box of `wm-setting` rows (`.text` with `.title` and an optional `.sub`, then one control). Pickers: `wm-theme-picker` of `wm-theme-opt` buttons (a two-tone `.swatch`; `is-selected`), and `wm-ink-picker` of `wm-ink` buttons (one per ANSI ink; `is-selected`).

- The skin picker sets `data-theme`; the ink picker sets `data-ink`. Density uses `Segmented` and sets `data-density`.
- Rows divide with `--wm-row-rule` (hairline / dashed).
