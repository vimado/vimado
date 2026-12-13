# Avatar

A mark for a person or a bot: initials, a glyph, a kaomoji or an image.

**Provide** the initials (or `<img alt>`), a size (`sm` 24, default 36, `lg` 56) and optionally `solid`, `accent` (the user in chat) or `ai` (vimado). Group with `wm-avatar-row`.

- Round in nahui; square with a 2px `ink` border in manga (1.5px at `sm`); manga's `accent` is a solid `accent` block with `paper` initials. Images are greyscale in both.
- In manga a kaomoji reads better than initials for a bot (`ʕ•ᴥ•ʔ` is the mascot).
- manga's `accent` has the regular `ink` border; manga (t)ui's accent-coloured border is not taken (#367).
