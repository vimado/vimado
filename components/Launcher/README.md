# Launcher

The keyboard launcher (the native command palette's apps section, in both skins): an input row over a list of matches, mono throughout. vimado draws it itself (`vimado/cmdpalette.lua`); rows come from the installed `.desktop` entries through `vimado/apps.lua`. No numbered column.

**vimado's own card:** the `Mod+R` apps list in the palette. It is not manga (t)ui's `Launcher` (a start menu with tiles); it borrows only that card's accent `>` prompt.

**Provide** a `wm-launcher-query`, a `wm-launcher-count`, `wm-launcher-row`s (glyph slot, `label`, `sub`; one `is-active`) and a `wm-launcher-foot` of `wm-kbd` hints.

- Glyphs, not icons: the glyph slot is a skin pictogram picked from the entry's freedesktop category (never the app's own icon). The hint (`sub`) is a category word in manga (`web`, `files`, `shell`) and the entry's `GenericName` in nahui, the word when it has none.
- The prompt is drawn by the skin: nahui `run »` in `accent`; manga a solid `accent` block with `>`. Both are non-negotiable signatures.
- Active row: `row-active-bg` / `row-active-fg` — amber fill in nahui, an `ink` inversion in manga — with a 3px `accent-press` left rule.
- `Enter` runs; `Shift+Enter` runs in a terminal; `Esc` cancels.
