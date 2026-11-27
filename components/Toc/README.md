# Toc

A book's contents: parts, chapters with dotted leaders and page numbers, sections under the current chapter, and the reader's place.

**Manga side follows manga (t)ui `Toc`.** Change the manga spec there first, then port it here; vimado owns the nahui side.

It opens from the reader bar's contents button, as a side panel or a popover.

**Provide** `nav.wm-toc` > a `.wm-strip` header (label · book progress), `.wm-toc-book` (`b` title, `span` author · count), `.wm-toc-part` labels, and `a.wm-toc-row` rows of `.mk` (state mark), `.no`, `.t`, `.lead`, `.pg`. States: `is-done` (✓, dimmed title), `is-current` with `aria-current="true"` and an optional `.sub` line (page · time left), `lvl-2` for sections.

| | nahui (paper shown; midnight follows the roles) | manga (kami shown; yoru … sakura follow the roles) |
|---|---|---|
| Current chapter | `accent-soft` row, `fg-1` text, `accent` dot | inverted `ink` row, `paper` text, `▸` |
| Numbers | JetBrains Mono `fg-2` | Darumadrop One `fg-2` |
| Leaders | 1px dotted `fg-4` | 1.5px dashed `fg-3` |
| Done | `fg-2` title, ✓ | `fg-3` title, ✓ |

- Show sections only under the current chapter; the rest stay collapsed.
- Page numbers are the book's own; for reflowable books without print pages, show the chapter's percentage instead.
