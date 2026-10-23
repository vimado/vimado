# Logos

Each skin keeps its own mark; vimado itself has none yet, so the product name is set in type (`--wm-font-display`).

- `nahui-mark.svg`, `nahui-wordmark.svg` — the nahui compass mark with fixed `accent` amber (#F5A524) strokes; the outline and dots are `currentColor`, which renders black through `<img>`. Inline the SVG on dark grounds.
- `manga-wordmark.svg` — "manga tui" in Darumadrop One, `ink` offset over `ansi-red`, inks fixed in the file. Through `<img>` it loses its font (an image can't load page fonts), so in UI use the type version, `wm-logo-manga` (see the Logo card). Keep the SVG for contexts that embed the font.
- Never show both skins' logos side by side as one brand.
