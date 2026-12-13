# Input

A single-line field: `wm-input` with an optional `wm-field-label` above and a `wm-field-hint` below.

**Provide** the value or placeholder, an optional leading glyph slot and trailing key hint, and the states `is-focus` / `is-disabled`.

- Values are `mono` in both skins.
- Focus: nahui = `accent` border + 2px `accent-soft` glow; manga = `ink` border + the 2px dashed `focus-ring` offset 3px.
- Labels: nahui `ui` 12px sentence case; manga mono 11px uppercase, tracked. Hints: nahui `fg-3` 11px; manga handwritten (`hand`) 17px.
- Height is 32px in both skins, shared with nahui, where manga (t)ui sizes by padding; manga takes manga (t)ui's 2px corner (`--wm-input-r`) (#367).
