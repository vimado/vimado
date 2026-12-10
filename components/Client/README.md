# Client

A managed window: titlebar, body, optional footer. Tiled clients fill their cell.

**Provide** a `wm-titlebar is-centered` with, in order: `wm-title-dot`, `wm-title-center` (the client title, centred over the whole bar), `wm-title-key` (its `Mod+N`) and the `wm-ctls` group with all five controls. Then `wm-client-body` (`tui`, `flush`) and a `wm-client-foot`: `wm-foot-left` (`wm-foot-class` · `wm-foot-layout`, the layout glyph slot and its label), then `wm-props` (see PropGlyphs) in `vimado/clientprops.lua` order, master first.

**Top bar and foot (#321).** The top bar shows only the title, centred; the foot shows class, current layout, the master glyph and the property glyphs. The foot never repeats the name or the path, and the old `M` badge (`wm-master`) is gone: the master glyph (`★` manga, a crown nahui) in the foot replaces it. Both skins draw the foot. A knob may limit which properties show (#321).

- **nahui (fllowm shell):** 22px `surface-0` titlebar in mono 11px; a 5px focus dot (accent when focused); the centred title; the `Mod+N` hint on the right. **No buttons** — the WM is keyboard-driven. Opt back in with `data-ctls` on the titlebar (the standalone titlebar does). 2px border, amber on focus, 2px corner. An 18px `surface-0` foot in mono 10px, `fg-3`, class in `fg-2` (`fg-1` on focus), glyphs as 11px line SVGs.
- **manga (manga shell):** an `ink` titlebar, uppercase mono 11px, the title centred; `– □ ×` with close in `accent`; 2.5px `ink` border with a hard shadow, unfocused clients drop to `ink-4`. The 20px foot strip reads `KITTY · 田 MASTER` then the glyphs (`★ ✓`); it replaces the old `● STACK · MASTER` strip and the `M` badge.
- States: `is-focus` (one per screen), `is-urgent`, `is-marked`, `is-float` → beautiful.border_focus / _urgent / _marked.
- Emit every slot every time; the skin hides what it doesn't draw.
- `is-frozen` (proposed, #169, from vivid): the client's process is stopped (SIGSTOP). Its border turns dashed `client-border-frozen`, and the foot carries the frozen glyph (`❄` / snowflake, in the foot's secondary ink; see PropGlyphs), which replaces the `wm-title-frozen` word. The state is never shown by colour alone. The client thaws on unmanage and on exit.
- `data-mode` (proposed, #159): while a modal mode holds, the focused client's border takes that mode's `mode-*` colour instead of `client-border-focus`.
- `wm-task-mark` (proposed, #164): a letter-mark bubble on the task (manga) and on the gutter cell (see Gutter): an `fg-1` letter on `surface-3`, ringed in `task-mark`.
- `is-agent` (proposed): an 800ms `agent` border on a window an MCP agent just moved, resized, retagged or focused. It never overrides `is-focus`.
