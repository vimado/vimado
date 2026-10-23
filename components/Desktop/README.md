# Desktop

The whole shell: `wm-desktop` is a grid — the `wm-bar` across the top, an optional `wm-auxbar` down the left, the `wm-stage` filling the rest. The stage holds one `wm-tile`.

**Provide** the bar, optionally the side wibar, one layout and its clients. Optional: a `wm-keyhint` (bottom-centre) and, for manga, one `wm-sfx` inside the stage.

- Both WM designs put the wibar on top. The side wibar is the manga shell's `mod+b` aux bar; the nahui skin draws it too, in its own colours, when you include it.
- **Per-tag ink** (manga shell): set `data-ink` on the desktop to re-ink everything for the viewed tag — `red`, `green`, `yellow`, `blue`, `magenta`, `cyan`.
- The stage ground carries the skin's texture: manga's screentone over `paper`; nahui stays clean.
- manga frames the desktop in a 3px `ink` border; nahui is borderless.
- The key hint strip is vimado's: show it when nothing is focused, hide it otherwise.
