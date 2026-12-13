# Menu

A flat, rectangular context menu (awful.menu).

**Provide** `wm-menu-item`s (glyph slot, label, optional `.key` holding one `wm-kbd` per key), `wm-menu-sep` separators, and the item states `is-active`, `danger`, `is-disabled`.

- Highlight: `menu-active-bg` / `menu-active-fg` — `accent-soft` with amber text in nahui, an `ink` inversion in manga.
- Separators are a hairline in nahui and a dashed `ink` rule in manga (`--wm-rule-style`).
- Shortcuts are `wm-kbd` keycaps, one per key with no `+` (manga (t)ui's `KbdSeq`); modifiers as text (`Mod`, `Ctrl`).
- Width: 240px in nahui; manga sizes to its content with manga (t)ui's 220px minimum (#367).
- `danger` paints `danger` in both skins, not manga (t)ui's `ink-accent`: a destructive row must not follow the per-tag ink (`data-ink`) (#367).
