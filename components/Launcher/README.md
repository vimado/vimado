# Launcher

The keyboard launcher (the native command palette's apps section, in both skins): an input row over a list of matches, mono throughout. vimado draws it itself (`vimado/cmdpalette.lua`); rows come from the installed `.desktop` entries through `vimado/apps.lua`. No numbered column.

**vimado's own card:** the `Mod+R` apps list in the palette. It is not manga (t)ui's `Launcher` (a start menu with tiles); it borrows only that card's accent `>` prompt.

**Provide** a `wm-launcher-query`, a `wm-launcher-count`, `wm-launcher-row`s (glyph slot, `label`, `sub`; one `is-active`) and a `wm-launcher-foot` of `wm-kbd` hints.

- Glyphs, not icons: the glyph slot is a skin pictogram picked from the entry's freedesktop category (never the app's own icon). The hint (`sub`) is a category word in manga (`web`, `files`, `shell`) and the entry's `GenericName` in nahui, the word when it has none.
- The prompt is drawn by the skin: nahui `run »` in `accent`; manga a solid `accent` block with `>`. Both are non-negotiable signatures.
- Active row: `row-active-bg` / `row-active-fg` — amber fill in nahui, an `ink` inversion in manga — with a 3px `accent-press` left rule.
- `Enter` runs; `Shift+Enter` runs in a terminal; `Esc` cancels.

**Grid** (decided on #510). A pick list (the `Mod+R` apps, dmenu, the media library) can show its matches as a `wm-launcher-grid` of `wm-launcher-cell`s instead of rows, so the screen holds as many as fit. The ranking is the list's; the grid lays the ranked matches out row-major. The command palette itself (sections, key chips) and the `/` window search stay lists.

- **Cell**, top to bottom, centred: the glyph slot at twice the row's size (nahui the 24-grid pictogram at 28px, manga the text glyph at 24px), the `label` (13px, one line, ellipsized), the `sub` (11px `fg-3`, one line; the same word as the row). No key chips and no launch count: the order already says how often an app runs.
- **Size** per density (96 dpi): normal 128x88px, 4px apart; touch 160x112px, 6px; tv 200x136px, 8px. Every cell clears `hit_min` both ways.
- **Active cell**: the row's colours, `row-active-bg` / `row-active-fg`, with a 3px `accent-press` bottom rule (the row's left rule, turned for a tile). Danger and AI cells keep their rows' colours.
- **Card**: the grid widens the card to as many columns as fit, at most 8, leaving 40px of the work area each side. Section titles span the grid; loose matches (`more applications`) start a new block.
- **Keys**: `C-t` toggles list and grid while the list is up. Arrows move by cell (`Left`/`Right` keep editing the query); in the query's normal mode (`C-f`) `h` `j` `k` `l` move by cell too. `C-n` / `C-p` still walk in rank order.
- **Knob**: `palette = { view = "grid" }` for every pick list, or per source `{ launcher = "grid", dmenu = "list", media = "list" }`; the launcher defaults to grid, the rest to list.
