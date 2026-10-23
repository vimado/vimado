# Koma

Panel layouts named by panel count, the way a manga script names them. nahui uses the same grid for dashboards.

**Provide** `wm-panel` children and `data-count` = `1` | `2` | `3` | `4` | `5` | `stack` | `2x2` | `mix`, plus `data-bias` (`even`, `flipped` for 2; `lead`, `tail`, `bias` for 3). Span cells with `wm-cell-2` / `wm-cell-3`.

- Gap: `--wm-koma-gap` (16px nahui, 18px manga gutter). Everything collapses to one column under 900px.
- `Koma` is for panels inside a client; `Layouts` (`wm-tile`) is for clients on the desktop.
