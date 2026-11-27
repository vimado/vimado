# Annotations

The reader's marks on a book: highlights in three colours and an underline, the selection menu that makes them, and the note attached to a highlight.

**Manga side follows manga (t)ui `Annotations` (`Highlight`, `SelectionMenu`, `ReaderNote`).** Change the manga spec there first, then port it here; vimado owns the nahui side.

**Provide**
- `mark.wm-hl` around the passage; `data-hl="blue|green|line"` (yellow is the default). Add `has-note` when a note is attached (draws `✎`), `is-selecting` while the selection is live.
- `.wm-book-sel[role="toolbar"]` with swatch buttons (`.sw[data-hl]` > `i`, `is-active` on the current one), a `.sep`, then text actions. Place it above the selection; its tail points down.
- `aside.wm-book-note` > `q > span` (the quoted passage), `.body` (the reader's note), `.meta` (page · date).

| | nahui (paper shown; midnight follows the roles) | manga (kami shown; yoru … sakura follow the roles) |
|---|---|---|
| Highlight | full line height, 2px corner | lower 58% of the line, square: a felt-tip pass |
| Underline | 2px solid `accent` | 1.5px wavy ink |
| Selection menu | `surface-4`, `border-strong`, `shadow-lg`, 8px corner | inverted `ink` bar, `paper` type, 4px `paper-edge` offset |
| Note | `surface-1` card, Inter 13px | no box, Caveat Brush 20px with `↳`, tilted 1.5° |

- Highlight colours are each skin's `warn-soft`, `info-soft` and `success-soft`, laid twice (about 26% in nahui, 33% in manga). They carry no meaning; never use them to mark state elsewhere.
- Text over a highlight stays `fg-1`: 12:1 or better in both themes.
- Swatches are labelled (`aria-label`); colour alone never identifies one.
