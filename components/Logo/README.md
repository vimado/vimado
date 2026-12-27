# Logo

Each skin shows its own mark; the WM's own is its launcher mark, ビ (FullGutter 6), and the product name is set in type.

**The manga wordmark follows manga (t)ui `Logo`.** Change it there first, then port it here; vimado owns the nahui mark.

- nahui: the compass mark on a `surface-2` tile and the `nahui.os` wordmark. Its strokes are fixed amber and `currentColor` (black through `<img>`): inline the SVG on dark grounds.
- manga: the "manga tui" wordmark **set as type** (`wm-logo-manga`): Darumadrop One in `ink` with a hard `ansi-red` offset, `VOL.05 · ONE SOURCE OF TRUTH` under it in bold mono. Never show `manga-wordmark.svg` through `<img>`: an SVG in `<img>` can't load the page's fonts, so it falls back to a generic cursive (manga (t)ui's own README says the same). The SVG is kept only for contexts that embed fonts.
- The type version follows the theme: in the light-ink themes (yoru, yami, kuro) the ink and paper swap, the red offset stays `ansi-red`.
- Files: `assets/Logos/`.
