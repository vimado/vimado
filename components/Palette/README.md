# Palette

The manga shell's command palette (`mod+p`): one searchable list of applications, WM actions and keybindings, grouped. It's the Launcher with sections and key chips.

**Provide** a `wm-launcher wm-palette` with a `wm-palette-head` (`user@host:~`, a hint at the end), the usual `wm-launcher-input`, then `wm-palette-section` headings (title · count, a note on the right) between `wm-launcher-row`s. A row may end in a `.keys` group of `wm-kbd`. Destructive rows take `is-danger`.

- Sections, in order: applications (`mod+r`), the WM's own actions (layout, side bar, restart, tags, power), keybindings.
- Rows without an action stay listed as reference (the manga shell's inert rows), so the palette doubles as the keymap.
- The desktop context menu (right-click root) shows the same WM actions — build both from one list.
- The active row inverts (`row-active-*`); its key chips flip to `bg`.

**From vivid** (shipped, #167). Three more row sources answer to the query. Their sections come after the static ones, so the first row stays a harmless command:
- **Windows:** open clients and tags, ranked by class before name. Enter jumps there (restoring a minimized client), and the row ends in the client's `Mod+N` chip (none past tag 9).
- **Kill a process:** only behind `kill <name>` (two characters or more), over the user's own processes by command name. Enter shows one `is-danger` confirmation row (`Kill firefox (2 processes)` / `kill firefox ×2`) before anything is signalled; a second Enter, after the first was released, kills. Any other key backs out.
- **Rename tag:** `rename <name>` renames the focused tag for the session. The new name shows on the bar and the side bar.

Also: **Dismiss all notifications** (`mod+shift+n`, #170), **Freeze / thaw window** (`mod+shift+z`, #169), and a `modes` section listing each modal mode's keys (#162). Eval stays out: the palette never runs typed code.
