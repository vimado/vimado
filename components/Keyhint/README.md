# Keyhint

What the keys do, at the bottom centre of the screen: a one-line strip, or a panel listing every key of the current mode.

**Provide** a `wm-keyhint` of spans: `.mod` (`Mod`, in `accent`), `+`, `.k` (the key) and `.sep` (what it does). For the panel, add `is-panel` and give it a `.head` (the open sub-state: `.k` keys typed, `.sep` its label) and a `.cols` grid of the same `.k` + `.sep` spans, `--wm-kh-rows` rows per column.

- nahui: glass strip like the bar, 1px border, 4px corner. manga: the `ink` bar colours.
- Inside `wm-desktop` it positions itself; elsewhere it's an inline strip.
- The strip outside a mode keeps to the five or six globals someone needs on a fresh session. Since #220 every global is `Mod` + its normal-mode key, so they read as one keymap: `Mod+w` opens the window keys (`^W`), `Mod+space` the next layout.

**Triggers** (#220). The `keyhint` knob is off by default.

| `keyhint` | shows |
|---|---|
| `false` | nothing |
| `true` / `{ show = "always" }` | the strip: the five globals while no client has focus, a mode's keys while one holds |
| `{ show = "timeout", timeout = 600 }` | the panel, when no key follows within the timeout (ms) of entering a mode or a sub-state (which-key style) |
| `{ show = "key", key = "F1" }` | the panel, toggled by the key in any mode |

**Panel.** Every labelled key of the current mode, or of the open sub-state, in columns: a column fills top to bottom, then the next starts. The `.head` names the sub-state (`^W window`) and is absent at a mode's root. Keys that open a sub-state end in `…`. `esc` is last: `leave` at the root and `back` in a sub-state. The panel fits the work area: it takes as many columns as the width allows, then rows. It never drops a key, which the strip does.

**In a mode** (#162): the strip shows that mode's keys, or the open sub-state's, taken from the keytable labels. Those keys have no `Mod`, so drop the `.mod` span and the `+` and keep `.k` and `.sep`. It shows whether or not a client has focus, and goes away with the mode. See Modal.

**Tap** (#465, code #632). Every strip item and panel row takes a tap: the idle globals run their key, a mode's items feed theirs to the mode. While the finger is down the item is held: add `is-pressed` to its span. Lifting over the same item acts; sliding off and lifting does nothing. The held look is the Keyboard card's pressed key: nahui `accent-soft` under `fg-1`, manga the ink strip inverted (`wibar-fg` ground, `wibar-bg` text). In the strip one ground covers the whole item (keys, `+`, label); in the panel the key and the label take it each, the gap between them stays unlit. No corner and no padding: vimado draws it as a Pango span background. The panel's `.head` and pattern keys (`0-9`, `{c}`: a tap can't say which key) never hold.

**Mode palette.** `?` in any mode opens the Palette with only that mode's keys, as runnable rows: the same list as the panel, searchable.

**Tokens:** `wibar-bg`, `wibar-fg`, `fg-3`, `task-fg-minimized`, `accent`, `border-default`.
