# Library

The shelf: typographic covers in a grid, each with its reading state underneath.

**Manga side follows manga (t)ui `Library` (`Shelf`, `ShelfBook`).** Change the manga spec there first, then port it here; vimado owns the nahui side.

Set the page theme on `.wm-shelf` or above.

**Provide** `.wm-shelf` > `a.wm-book-item` > `.wm-cover` (`.tone`, `.vol`, `.ttl`, `.by > span`), then a Progress bar while reading and a `.meta` line: state · percentage, "Not started" · page count, or "Finished" · ✓. Add `is-new` for an unopened book (a `New` tab, `fg-1` on `bg` inverted).

Covers are drawn, not fetched: the system has no cover art, and a set-in-type cover keeps the shelf calm. If a book ships real art, put an `<img>` as the cover's first child at `object-fit: cover` and drop `.ttl`.

| | nahui (paper shown; midnight follows the roles) | manga (kami shown; yoru … sakura follow the roles) |
|---|---|---|
| Cover | `surface-1`, hairline, 8px corner, `shadow-sm`, 6px `surface-3` spine | `paper-2`, 2.5px ink border, 2px hard shadow, screentone fading up from the foot |
| Title | Inter Tight 700 19px, a 28px `accent` rule under it | Darumadrop One 26px, no rule |
| Volume label | quiet `fg-3` strip text | inverted ink strip |

- One accent per surface still holds on a shelf: nahui's amber appears in each cover's rule and in progress fills only.
- Sort by last opened. Finished books drop to the end unless the reader pins them.
