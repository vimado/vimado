# BookProse

The elements a book's text column holds beyond paragraphs: epigraph, block quote, ruby, inline code, a code listing with its caption, and the scene break.

**Manga side follows manga (t)ui `BookProse` (`Epigraph`, `BookFigure`, `SceneBreak`).** Change the manga spec there first, then port it here; vimado owns the nahui side.

**Use inside a `.wm-book-text`.** Write plain semantic HTML; the column styles it.

**Provide**
- `p.wm-book-epigraph` with a `cite` (the dash is added).
- `blockquote` > `p` for quoted passages.
- `ruby` / `rt` for readings. `rt` is Inter Tight in nahui and Yusei Magic in manga, both `fg-2`.
- `code` inline; `figure.wm-book-fig` > `pre` + `figcaption` (`<b>Listing 3.1</b> · what it shows`) for listings. Listings take the TUI block's border, so they match terminals in the same skin.
- `hr.wm-book-break` for a scene break: `·   ·   ·` in `fg-3` (nahui), `◇  ◇  ◇` in ink (manga).

| | nahui (paper shown; midnight follows the roles) | manga (kami shown; yoru … sakura follow the roles) |
|---|---|---|
| Epigraph | Inter 14px `fg-2`, right-aligned | Caveat Brush 21px `fg-2`, right-aligned |
| Block quote | indented both sides, `fg-2`, no rule, no box | `paper-2` box, 2px ink border |
| Listing | JetBrains Mono 13px on `surface-0`, hairline, 4px corner | Iosevka Charon 13px on `paper`, 2px ink border, square |

- Captions are numbered and say what the listing shows, not "Example".
- No left-border quote bars in either skin; nahui indents, manga boxes.
- Listings scroll sideways; never wrap code to fit the measure.
