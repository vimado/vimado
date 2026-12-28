# BookPage

The reading surface: one page of a book, with a running head, an optional chapter opener, the text column and a folio.

**Manga side follows manga (t)ui `BookPage` / `BookSpread`** (adopted in its v5.2 from this card). Change the manga spec there first, then port it here; vimado owns the nahui side.

**Works in all twelve themes.** The book layer is a `--wm-book-*` block per skin and its colours are roles, so midnight, yoru, yami, kuro, shiro and sakura draw a dark or tinted page with no extra rules; nahui-paper and manga-kami are the reference pages. A reader can pin its own page theme, like an e-reader's page colour: put `data-theme` on `.wm-reader`, `.wm-book` or `.wm-shelf` and it nests inside any desktop theme.

**Provide** `.wm-book` > `.wm-book-head` (book · chapter), `.wm-book-text` (the prose), `.wm-book-folio` (page number). For a chapter's first page add `hgroup.wm-book-opener` with `.wm-book-kicker`, `h1.wm-book-title` and `.wm-book-sub`, and mark the first paragraph `.lead`. `.wm-book-ribbon` hangs a bookmark from the top edge. Two pages side by side: wrap two `.wm-book` in `.wm-book-spread` (collapses to one page under 720px).

**Reader settings are attributes on `.wm-book`:** `data-size="s|m|l|xl"`, `data-leading="tight|loose"`, `data-measure="narrow|wide"`, `data-align="justify"`. Everything scales from `--wm-book-fs` and `--wm-book-measure`, so the column keeps its character count when the size changes.

| | nahui (paper shown; midnight follows the roles) | manga (kami shown; yoru … sakura follow the roles) |
|---|---|---|
| Text | Inter 17px / 1.62, `fg-1`, 62ch | Iosevka Charon 700 15.5px / 1.7, `fg-1`, 58ch |
| Opener | amber kicker, Inter Tight 700 34px, no rule | ink-strip `CH.03`, Darumadrop One 46px, Yusei Magic subtitle, 2px ink rule |
| Lead-in | first line at weight 500, no drop cap | drop cap: Darumadrop on an `ink` block, 3px hard shadow |
| Running head, folio | Inter Tight 11px `fg-2` | mono 10.5px uppercase `fg-3`, dashed ink rule, `— 41 —` |
| Page | `bg` + 4% grain, hairline edge, `shadow-sm`, 4px corner | `bg` + paper noise, 2.5px ink edge, 2px hard shadow |
| Ribbon | `accent` | `ink` |

- Book text is the author's, not chrome: never run it through a skin's string table. Only the kicker, subtitle and other chrome strings switch with `.wm-only-*`.
- Paragraphs indent (1.5em / 2ch) with no gap between them; the first paragraph after an opener, break, quote or figure is flush.
- Numbers in running text use old-style figures; tables, folios and code use lining tabular figures.
- manga reads in a bold monospace at chapter length. That is the skin's voice, so it stays, but it reads slower than a proportional face: keep its measure at 58ch or narrower and don't drop it below `data-size="m"`.
