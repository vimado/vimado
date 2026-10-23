# Icons

nahui's app icons: 32×32 line pictograms, 1.75px rounded strokes, one accent stroke each — `accent` amber (#F5A524) for system apps, `ai` violet (#B488E8) for the vimado AI icons (`ai-*`). Accent strokes are fixed in the files; outlines are `currentColor`.

- Through `<img>` the outlines render black, so on dark grounds inline the SVG and set `color: var(--fg-1)` on its container (the Icons card does this).
- manga has no icon files: each app is one ASCII glyph in the same tile — terminal `▣`, files `◐`, browser `◇`, editor `¶`, mail `✉`, music `▷`, notes `≡`, monitor `▢`, settings `⌬`, AI `✦`, prompt `»`, tags `#`, layout `▤`, context `◎`.
- Use at 32px in a 48px tile, 64px for empty states. System glyphs in menus, toolbars and the bar are Lucide lines (nahui) or ASCII (manga) via the glyph slot, not these files.
