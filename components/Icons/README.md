# Icons

App icons. nahui draws 32×32 line pictograms with one accent stroke (amber for system apps, violet for vimado AI); manga draws a single ASCII glyph in the same tile.

**Provide** a `wm-appicon` with a `.tile` holding both: the nahui `<img>` in a `wm-only-nahui` slot and the manga glyph in `wm-only-manga`, then the name.

- The SVGs are in `assets/Icons/`; outline strokes are `currentColor`, which renders black through `<img>` — inline them where the icon must follow a dark theme.
- manga glyph map: terminal `▣`, files `◐`, browser `◇`, editor `¶`, mail `✉`, music `▷`, notes `≡`, monitor `▢`, settings `⌬`, AI `✦`.
