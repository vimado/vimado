# Badge

A status word with its state colour.

**Provide** `data-state` = `ok` | `warn` | `danger` | `info` (or none for neutral) and the word.

- The word always carries the meaning; colour never does it alone.
- nahui: a dot + word on the state's `-soft` fill. manga: an uppercase `[ STATUS ]` chip with a 2px `ink` border.

**Count badge** (`wm-count`): a number on a tab, a task or a tray item — `accent` by default, `solid`, or `dot` for presence only. Pill in nahui, square block in manga.
