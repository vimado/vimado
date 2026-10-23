# List

Rows with a prefix or glyph, a label, an optional sub-line, metadata and a tail. It merges manga's `List` and nahui's `ListRow`.

**Provide** `wm-list-item`s (`.prefix` or a glyph slot, `.main` with an optional `.sub`, `.meta`, `.end`; `is-active`, `is-disabled`), an optional `wm-strip` head as the first item, and `bare` for an unframed file list (nahui ListRow). `zebra` stripes it.

- Prefixes are ASCII: `$` commands, `·` plain rows. Put timestamps, `wm-kbd` keys and counts in `.end`.
- Selected: `accent-soft` with everything in amber (nahui ListRow) or an `ink` inversion (manga).
