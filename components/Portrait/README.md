# Portrait

On a portrait screen, the manga shell moves the side wibar to the bottom (awesomewm: `awful.wibar{ position = "bottom" }`).

**Provide** `data-aux="bottom"` on the `wm-desktop`. Nothing else changes in the markup.

- The bar takes the top bar's height; tags run left to right with a bottom accent rule instead of a left edge; only the focused and selected tags show their names.
- `cpu/mem/gpu/net/vol` and the player (button, track, 60px progress) lay out horizontally.
- Prefer `tilebottom` on portrait screens.
