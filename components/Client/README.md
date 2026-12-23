# Client

A managed window: titlebar, body, optional footer. Tiled clients fill their cell.

**Provide** a `wm-titlebar is-centered` with, in order: `wm-title-dot`, `wm-props` (see PropGlyphs) in `vimado/clientprops.lua` order, master first, `wm-title-center` (the client title, centred over the whole bar), `wm-title-key` (its `Mod+N`) and the `wm-ctls` group with all five controls. Then `wm-client-body` (`tui`, `flush`). Leave `wm-props` out when the client has no property: the slot takes no width.

**One bar (#522).** A client has one titlebar, the head. The property glyphs sit on its left, focused or not, in both skins; the title stays centred over the whole bar. Class and layout are not in the head: the layout is per screen and the top bar shows it. The old `M` badge (`wm-master`) is gone: the master glyph (`★` manga, a crown nahui) replaces it. The knob `titlebar.props` limits which properties show.

**Opt-in foot (`titlebar.foot = true`, #321).** A `wm-client-foot` after the body: `wm-foot-left` (`wm-foot-class` · `wm-foot-layout`, the layout glyph slot and its label), then the `wm-props`, which leave the head: never in both. The foot never repeats the name or the path.

- **nahui (fllowm shell):** 22px `surface-0` titlebar in mono 11px; a 5px focus dot (accent when focused), then the glyphs as 11px line SVGs; the centred title; the `Mod+N` hint on the right. **No buttons** — the WM is keyboard-driven. Opt back in with `data-ctls` on the titlebar (the standalone titlebar does). 2px border, amber on focus, 2px corner. The opt-in foot is 18px `surface-0` in mono 10px, `fg-3`, class in `fg-2` (`fg-1` on focus).
- **manga (manga shell):** an `ink` titlebar, uppercase mono 11px: the glyphs (`★ ✓`), the title centred, `– □ ×` with close in `accent`; 2.5px `ink` border with a hard shadow, unfocused clients drop to `ink-4`. The opt-in 20px foot strip reads `KITTY · 田 MASTER` then the glyphs.
- **Head inks:** secondary glyphs take `ctl-fg`, the controls' ink. nahui keeps master in `accent` and agent in `agent`; manga draws every head glyph in `ctl-fg`, since those inks fall to 1.0:1 on the unfocused `titlebar-bg` (an icon needs 3:1).
- States: `is-focus` (one per screen), `is-urgent`, `is-marked`, `is-float` → beautiful.border_focus / _urgent / _marked.
- Emit every slot every time; the skin hides what it doesn't draw.
- `is-frozen` (proposed, #169, from vivid): the client's process is stopped (SIGSTOP). Its border turns dashed `client-border-frozen`, and the titlebar carries the frozen glyph (`❄` / snowflake, in the bar's secondary ink; see PropGlyphs), which replaces the `wm-title-frozen` word. The state is never shown by colour alone. The client thaws on unmanage and on exit.
- `data-mode` (proposed, #159): while a modal mode holds, the focused client's border takes that mode's `mode-*` colour instead of `client-border-focus`.
- `wm-task-mark` (proposed, #164): a letter-mark badge on the task (manga), the bar tabs and chips, the nahui titlebar and the gutter cell (see Gutter): a bold `task-mark-fg` letter on solid `task-mark` (#705).
- `is-agent` (proposed): an 800ms `agent` border on a window an MCP agent just moved, resized, retagged or focused. It never overrides `is-focus`.
