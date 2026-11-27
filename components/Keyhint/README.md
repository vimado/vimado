# Keyhint

The fllowm shell's keybinding strip: bottom-centre over the desktop, shown when no client has focus.

**Provide** a `wm-keyhint` of spans: `.mod` (`Mod`, in `accent`), `+`, `.k` (the key) and `.sep` (what it does).

- nahui: glass strip like the bar, 1px border, 4px corner. manga: the `ink` bar colours.
- Inside `wm-desktop` it positions itself; elsewhere it's an inline strip.
- Keep it to the five or six bindings someone needs on a fresh session.

**In a mode** (proposed, #162): while a modal mode holds, the strip shows that mode's keys, or the open submap's, taken from the keytable labels. Those keys have no `Mod`, so drop the `.mod` span and the `+` and keep `.k` and `.sep`. It shows whether or not a client has focus, and goes away with the mode. See Modal.
