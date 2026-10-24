# ReaderSettings

The type panel behind the reader bar's `Aa`: size, line spacing, margins, alignment and the page.

**Provide** `.wm-reader-set[role="dialog"]` > a `.wm-strip` header and `.row`s of `.lbl` + a control: `.wm-size-step` (two `A` buttons around four `.dots > i`, `.on` filled), `.wm-segmented` (the Segmented component) for spacing, margins and alignment, and `.wm-page-pick` for the page.

Each control writes one attribute on `.wm-book`: size → `data-size` (s, m, l, xl), spacing → `data-leading`, margins → `data-measure`, alignment → `data-align="justify"`. Page sets the reader's own `data-theme` to one of the active skin's modes: paper and midnight in nahui; kami, sakura, shiro, yoru, yami and kuro in manga. Each swatch carries its own `data-theme`, so it previews the real page, and the current one is `aria-pressed="true"`.

- Defaults: m, normal, normal, ragged. Justified turns on `hyphens: auto`; set `lang` on the book or hyphenation does nothing.
- Settings are per reader, not per book, and persist across books.
- Margins change the measure, not the page padding: the column keeps a readable line length at every window size.
