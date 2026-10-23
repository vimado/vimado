# Menu

A flat, rectangular context menu (awful.menu).

**Provide** `wm-menu-item`s (glyph slot, label, optional `.key`), `wm-menu-sep` separators, and the item states `is-active`, `danger`, `is-disabled`.

- Highlight: `menu-active-bg` / `menu-active-fg` — `accent-soft` with amber text in nahui, an `ink` inversion in manga.
- Separators are a hairline in nahui and a dashed `ink` rule in manga (`--wm-rule-style`).
- Keys in `mono` 10px `fg-3`; modifiers as text (`Mod`, `Ctrl`).
