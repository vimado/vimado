# Sidebar

A navigation column: an optional head strip, grouped rows and an optional foot. Both skins have one: nahui's comes from the Files and Settings apps, manga's from `Sidebar`.

**Provide** `wm-sidebar-head` (glyph slot + title), `wm-sidebar-group` labels, `wm-sidebar-item` buttons (glyph slot or a `.swatch` for a tag colour, `.label`, optional `.end`; one `is-active`) and an optional `wm-sidebar-foot`. `rail` makes a 52px glyph-only rail; `dark` puts it on the bar colours.

- Active row: `--wm-sel-bg` / `--wm-sel-fg` — `accent-soft` with amber text in nahui, an `ink` inversion with a `▸` marker in manga.
- Group labels are 10px uppercase in both skins (nahui ui 600, manga mono).
- nahui draws it on `surface-0` with a hairline edge; manga on `paper` with a 2px `ink` edge and an inverted head strip.
- Glyphs: Lucide lines in nahui, ASCII in manga (`▣ ▢ ▷ ◐ ◇ ⌬`). Tag swatches are square in both.
- `dark` paints the bar colours (`wibar-bg` / `wibar-fg`, rows in `task-fg-normal`) in both skins, so a dark sidebar matches the WM bar; manga (t)ui's has no `dark` (#367).
