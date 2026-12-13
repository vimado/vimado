# Toolbar

A horizontal strip of grouped actions (nahui's Files toolbar, manga's tmux-style `Toolbar`).

**Provide** `wm-toolbar-group`s of `wm-toolbar-btn` (glyph slot and/or label; `is-active`), `wm-toolbar-divider`, `wm-toolbar-spacer` and a `wm-toolbar-title` after the spacer. `dark` puts it on the bar colours.

- Hover: `--wm-press-bg` (a tonal step in nahui, an `ink` inversion in manga). Active: `--wm-on-bg` (`surface-3` in nahui, the `accent` in manga).
- Icon-only buttons need an `aria-label`.
- nahui: a hairline under the strip; manga: a 2px `ink` box.
- `dark`: the bar colours (`wibar-bg` / `wibar-fg`); dividers turn `fg-4` in manga, as manga (t)ui's `ink-4` (#367).
