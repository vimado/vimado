# TuiBlock

A screen inside a panel: pre-formatted content under a strip, plus the terminal colour roles.

**Provide** an optional `wm-strip` head and a `<pre>` inside `wm-tui`; `dark` puts it on the bar colours. Inside `wm-term`, colour spans by role: `.p` prompt (`accent`), `.h` host (`teal`), `.w` path (`violet`), `.m` punctuation (`fg-3`), `.ok` (`success`), `.dim` (`fg-2`).

- Box drawing (`┌─┐`) belongs in here, not on panel borders. SFX never sit inside a TUI block.
- Roles map to `ansi-*` in manga, so a transcript recolours with the skin.
