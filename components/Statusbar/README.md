# Statusbar

The full-width bottom strip of an editor or terminal client (vim / tmux mood), built from segments.

**Provide** `wm-statusbar-seg` children (`accent`, `mid`, `paper`; a `.dot` for a leading `●`) and a `wm-statusbar-spacer` to push the rest right.

- It uses the bar colours (`wibar-bg` / `wibar-fg`), so it matches the WM bar in each skin.
- One `accent` segment — usually the mode. Segments are concrete: branch, file, encoding, line:col.
- `line-height: 1` in both skins: it is fixed-height chrome; manga (t)ui inherits its page's line height (#367).
