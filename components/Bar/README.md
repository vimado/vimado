# Bar

The top wibar. Both WM designs keep it on top: the fllowm awesomewm shell (26px glass strip) and the manga shell (28px `ink` strip). One markup tree; the skin chooses which regions show.

**Provide**, left to right: `wm-bar-launch` (both marks, in skin slots), `wm-taglist` of `wm-tag` cells (each a `wm-tag-num` plus an optional `wm-tag-name`; `is-focus`, `is-occupied`, `is-urgent`), `wm-bar-layout` (layout glyph + `.label`), `wm-bar-prompt`, `wm-bar-title` (`.app` · title), `wm-tasklist` of `wm-task` cells (focused one may carry a `.path`), `wm-widgets` of `wm-widget` (`.lbl` / `.val`, optional `wm-spark`), `wm-tray`, optional `wm-ai-pill`, `wm-clock` with a `.day`.

- **nahui (fllowm shell):** the nahui compass mark in `accent`; tags show tiny names in `fg-3`; the focused tag is `accent-soft` with a 2px accent bracket on top and a round 3px occupied dot; layoutbox glyph only; a `Mod+r launcher` hint; the focused client's title centred; widgets with a CPU sparkline; plain clock (`Thu, Oct 22 · 14:22`). No tasklist.
- **manga (manga shell):** an `accent` `▣` launch block; tag numerals inked in `accent`, the focused tag inverts to `paper`; square occupied dot top-right; `田 MASTER` layout cell (manga's label for `tile`, see Layouts); a tasklist of centred tasks whose focused one shows its class only, on `ink-2` with the accent underline (see Tasklist); the clock is an `accent` block with an `ink` day badge. No centred title, no prompt hint.
- **With the side wibar on** (`mod+b`), the side bar carries all nine tags, so the top bar keeps only the viewed tag(s), named. Generate that by emitting only those `wm-tag`s.
- Accent budget: launch, focused tag mark, focused task rule, clock. Nothing else on the bar.
- In manga-yoru, -yami and -kuro the bar is a light strip (it inverts `ink`); accent marks on it are 2.2–2.6:1, and 2.6:1 in sakura. See the README's contrast gaps.

**Density.** `data-density="touch"` and `"tv"` resize the bar in both skins.

**AI indicator.** While vimado AI is active, add `wm-ai-pill` before the clock (in `ai`, never the accent).

**Density.** `data-density="touch"` (40px bar, 44px tag hit floor, 12px gaps, 3px client borders) and `data-density="tv"` (64px, 18px labels, 20/24px gaps, 4px borders) come from nahui's wibar and apply to both skins. Put it on `<html>` or the desktop.

**AI indicator.** While vimado AI is active, the tray shows a `wm-ai-dot` (or a `wm-ai-pill` with the word vimado) in `ai`.

**Agent indicator.** While an MCP agent is connected, the bar shows an `Agent` cell between the tray and the vimado AI pill (see Agent). It uses `agent`, never the accent, so it stays outside the accent budget above.

**Battery and keyboard layout.** On a laptop, nahui's `wm-widgets` end with a `bat` `wm-widget` after `net` (`87%`, `+87%` while charging); the value turns `danger` at the low threshold while discharging. manga shows the battery in the gutter instead (see Gutter). With more than one keyboard layout loaded, a layout cell sits between the tray and the Agent cell: nahui a `wm-widget` (`KEY` / `es`), manga the layout name alone in mono on the bar. With one layout there is no cell. Neither takes the accent.

**Mode chip** (proposed, #159). While a modal mode holds (see Modal), a `wm-mode` cell sits right after `wm-bar-layout`. In nahui it is the mode name in `fg-1` with a 2px `mode-*` rule; in manga an inverted chip with a 3px `mode-*` rule, like the Agent chip. Mode colours are outside the accent budget. No mode, no cell.

**Tasklist with one client** (proposed, #168, from vivid). manga hides the tasklist while the viewed tag has fewer than `wibar.tasklist_min` clients (default 2), because one task only repeats the titlebar. The middle of the bar stays empty. nahui draws no tasklist anyway. A task can carry a `wm-task-mark` letter bubble (#164).

**Edge gradient** (from vivid's vital taskbar, #158). In `nahui-forest` and `nahui-forest-light`, while a client on the screen has focus, the bar's top edge is `wibar-edge` (the theme accent): solid for the top 12% of the bar, blending into `wibar-bg` by 20%, then flat. vital drew it with alpha fading to transparent at the bottom; vimado has no compositor guarantee, so the fade is dropped and the body stays opaque. With no focused client the bar is flat `wibar-bg`. Other themes set `wibar-edge` to `wibar-bg`, so nothing changes there. The gradient is a mark outside the accent budget. The gutter (Gutter) takes the same gradient from the screen edge, `wibar-edge` into `aux-bg`, always (not only with focus) and opaque: left edge for the side strip, bottom edge for the portrait one (#180).

**vivid: window controls, mode edge, focused screen** (proposed, #516; code #517-#519). From vivid's bar, in vimado's tokens.

- **Window controls (V1, #517).** The focused client's maximize and close, a `wm-task-ctls` group of two `wm-ctl` (`data-ctl="maximize"`, `"close"`), right after `wm-tasklist`, so after the `+n` task when there is one. Always shown on the focused screen's bar while a client there has focus; no focused client, no group; never on the other screens' bars. manga: `□ ×` in mono, `wibar-fg`, close in `ctl-close-fg` (the accent; its 2.2–2.6:1 on the light bars is the known gap). nahui: 24-grid line pictograms (a square, an ×) in `fg-2`. Hover as on the titlebar controls. The group never shrinks: its width is set aside before the tasklist's overflow plan (see Tasklist). Hit box: the bar's height by `--wm-task-ctl-hit` wide (22px, touch 44px, tv 56px). nahui has no tasklist: the group follows `wm-bar-title`.
- **Mode edge (V2, #518).** While a mode holds, the focused screen's top bar carries `data-mode` and its edge takes `--wm-mode`: nahui the top-edge gradient below in the mode's ink, manga a 3px rule along the bar's bottom (manga's bar takes no hue fill at 3:1). The gutter keeps its own edge. The Modal chip still names the mode: the edge is a mark, never the only cue.
- **Focused screen (V3, #519).** With two or more screens, each bar carries `data-screen="focus"` or `"other"`; the focused one is `awful.screen.focused{client = true}`: the focused client's screen, else the mouse's. The focused bar has the edge in the accent: nahui the top-edge gradient (every nahui theme, so `wibar-edge` becomes the accent in all of them, #519's token change), manga a 2px rule along the bottom. The other bars are flat and lose their marks: nahui's title and widget values go `fg-3`, manga's tag numerals go from the accent to `wibar-fg`. A single head sets neither, and the bar looks as before. A mode's edge (V2) replaces the focus edge.
