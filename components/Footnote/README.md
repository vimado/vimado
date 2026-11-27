# Footnote

A note reference in the text, the note it opens in place, and the chapter's note list.

**Manga side follows manga (t)ui `Footnote`.** Change the manga spec there first, then port it here; vimado owns the nahui side.

**Provide** `a.wm-book-ref` with the number as its text and an `href` to the note; `aside.wm-book-fn[role="note"]` with `.n` (label), the note text and an optional `.go` link to the full list; `section.wm-book-notes` > `ol[start]` at the chapter end. Position the popover yourself, under the reference line.

| | nahui (paper shown; midnight follows the roles) | manga (kami shown; yoru … sakura follow the roles) |
|---|---|---|
| Reference | superscript mono 700 in `fg-2` | `※3`, `paper` type on an `ink` chip |
| Note | `surface-4` card, `border-strong`, 8px corner, `shadow-md`; Inter 13px `fg-2` | `paper` box, 2px ink border, 4px hard shadow; Caveat Brush 20px `fg-2` |

- The reference never uses `accent`: the chapter kicker already spends nahui's one accent per page, and manga keeps the accent for focus and danger.
- Keep notes short enough to read in the popover; anything longer than ~60 words belongs in the text.
- Footnotes are the author's. Reader notes are a different thing: see Annotations.
