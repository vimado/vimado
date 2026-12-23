# Tasklist

The manga bar's tasklist after the chrome refactor (#322): one task per client on the viewed line, centred text, no repeat of the titlebar. nahui draws no tasklist. Since #701 this is the old look, with `titlebars_on_tiled` on; by default both skins draw BarTabs.

**Provide** a `wm-tasklist` of `wm-task is-centered` cells: the app glyph slot, a `wm-task-text`, and for a client whose titlebar is hidden its `wm-props` (see PropGlyphs) and a `wm-task-close` button. The overflow is one `wm-task is-more` (`+n`, `is-cursor` when the focused client is among the hidden).

- **Focused task:** the class only (`firefox`), because the titlebar already shows the title. It keeps the `task-bg-focus` ground and the accent underline, but no longer grows to fill the bar.
- **Other tasks:** the name, or the class when there is no name, cut to `tasklist.max_chars` (a knob; default about 12 columns) with an ellipsis.
- **Many clients:** tasks shrink to `--wm-task-min` (56px at 96 dpi, normal density), then the rest fold into a `+n` task, as the gutter does.
- **No titlebar:** a client with its titlebar hidden would lose its controls and glyphs, so its task carries them: the property glyphs (master in the accent, the rest `task-fg-minimized`; a docked client's `docked`, #651) then a close `×` in `ctl-close-fg`.
- **Middle-click** on a task runs the client action (#323).
- With fewer than `wibar.tasklist_min` clients the tasklist still hides (see Bar). A task can carry a `wm-task-mark` letter bubble (#164).
- **Window controls (proposed, #516 V1):** the bar's `wm-task-ctls` (`□ ×`) follow the tasklist, after `+n`. Their width is taken off the tasklist before the overflow plan, so they never shrink or fold. They act on the focused client whether its task is a cell or inside `+n` (`is-cursor`). The focused task then drops its own `wm-task-close`: the group carries it.
