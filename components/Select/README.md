# Select

A single-value picker with a pop-up list; `combo` adds a search/prompt glyph and mono value; `multi` shows chosen values as removable chips.

**Provide** a `wm-select-value` (`placeholder` class when empty), a `wm-select-chev`, and a `wm-select-pop` of `wm-select-opt`s (`is-selected`). For `multi`, `wm-chip solid` children with a `.x`, then an `<input>`.

- Chevron: a muted `▾` in nahui; a solid `ink` block in manga that flips to `▴` while open. Selected option: amber with a trailing `✓` (nahui) or a leading `▸` (manga).
- Option hover uses the menu highlight (`menu-active-*`).
- 32px minimum height in both skins, as Input (#367); manga takes manga (t)ui's 2px corner (`--wm-input-r`). `multi` chips are `solid` in both skins, as in manga (t)ui.
- `Vimado.mount()` opens, picks and removes chips.
