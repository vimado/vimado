# Button

Actions inside clients and dialogs: 30px tall, `wm-r-control` corners.

**Provide** a label (and optionally a glyph slot) and one variant: none (secondary), `primary`, `ghost`, `danger`.

- `primary` paints `primary` / `primary-fg`: amber in nahui, solid `ink` in manga. The accent is not the primary colour in manga — it is kept for danger.
- Depth: nahui uses `inner-lift` only; manga a 2px hard shadow that shrinks to 1px and shifts 1px on press (`--wm-btn-shift`).
- One `primary` per surface.
- Hover: manga fills `ink` with `paper` text, as manga (t)ui does; nahui keeps the button as is. manga `danger` is an `accent` block with `paper` text and an `ink` border, `ghost` keeps its `ink` border. On hover both fill `ink` with `paper` text, as manga (t)ui does; nahui keeps them as they are (#367).

- `small` (24px), `block` (full width) and `disabled` are available in both skins. Group related buttons in `wm-btn-group`.
- Never put an emoji in a button. Glyphs are line SVGs in nahui and ASCII in manga, via the glyph slot.
