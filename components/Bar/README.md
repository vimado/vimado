# Bar

The top wibar. Both WM designs keep it on top: the fllowm awesomewm shell (26px glass strip) and the manga shell (28px `ink` strip). One markup tree; the skin chooses which regions show.

**Provide**, left to right: `wm-bar-launch` (both marks, in skin slots), `wm-taglist` of `wm-tag` cells (each a `wm-tag-num` plus an optional `wm-tag-name`; `is-focus`, `is-occupied`, `is-urgent`), `wm-bar-layout` (layout glyph + `.label`), `wm-bar-prompt`, `wm-bar-title` (`.app` · title), `wm-tasklist` of `wm-task` cells (focused one may carry a `.path`), `wm-widgets` of `wm-widget` (`.lbl` / `.val`, optional `wm-spark`), `wm-tray`, optional `wm-ai-pill`, `wm-clock` with a `.day`.

- **nahui (fllowm shell):** the nahui compass mark in `accent`; tags show tiny names in `fg-3`; the focused tag is `accent-soft` with a 2px accent bracket on top and a round 3px occupied dot; layoutbox glyph only; a `Mod+r launcher` hint; the focused client's title centred; widgets with a CPU sparkline; plain clock (`Thu, Oct 22 · 14:22`). No tasklist.
- **manga (manga shell):** an `accent` `▣` launch block; tag numerals inked in `accent`, the focused tag inverts to `paper`; square occupied dot top-right; `田 MASTER` layout cell (manga's label for `tile`, see Layouts); a tasklist whose focused task grows, sits on `ink-2` with the accent underline and shows its path; the clock is an `accent` block with an `ink` day badge. No centred title, no prompt hint.
- **With the side wibar on** (`mod+b`), the side bar carries all nine tags, so the top bar keeps only the viewed tag(s), named. Generate that by emitting only those `wm-tag`s.
- Accent budget: launch, focused tag mark, focused task rule, clock. Nothing else on the bar.
- In manga-yoru, -yami and -kuro the bar is a light strip (it inverts `ink`); accent marks on it are 2.2–2.6:1, and 2.6:1 in sakura. See the README's contrast gaps.

**Density.** `data-density="touch"` and `"tv"` resize the bar in both skins.

**AI indicator.** While vimado AI is active, add `wm-ai-pill` before the clock (in `ai`, never the accent).

**Density.** `data-density="touch"` (40px bar, 44px tag hit floor, 12px gaps, 3px client borders) and `data-density="tv"` (64px, 18px labels, 20/24px gaps, 4px borders) come from nahui's wibar and apply to both skins. Put it on `<html>` or the desktop.

**AI indicator.** While vimado AI is active, the tray shows a `wm-ai-dot` (or a `wm-ai-pill` with the word vimado) in `ai`.

**Agent indicator.** While an MCP agent is connected, the bar shows an `Agent` cell between the tray and the vimado AI pill (see Agent). The shipped chip (PR #90) wears the current ink, which spends accent outside the budget above; that is an open finding. The proposed cell uses `agent`, never the accent.
