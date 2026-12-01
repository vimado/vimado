# Launcher

The keyboard launcher (rofi, in both skins): an input row over a list of matches, mono throughout. It draws what `rofi/vimado.rasi` draws: no numbered column.

**vimado's own card:** the `Mod+R` rofi prompt. It is not manga (t)ui's `Launcher` (a start menu with tiles); it borrows only that card's accent `>` prompt.

**Provide** a `wm-launcher-query`, a `wm-launcher-count`, `wm-launcher-row`s (glyph slot, `label`, `sub`; one `is-active`) and a `wm-launcher-foot` of `wm-kbd` hints.

- The prompt is drawn by the skin: nahui `run »` in `accent`; manga a solid `accent` block with `>`. Both are non-negotiable signatures.
- Active row: `row-active-bg` / `row-active-fg` — amber fill in nahui, an `ink` inversion in manga — with a 3px `accent-press` left rule.
- `Enter` runs; `Shift+Enter` runs in a terminal; `Esc` cancels.
