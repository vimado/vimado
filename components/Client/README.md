# Client

A managed window: titlebar, body, optional footer. Tiled clients fill their cell.

**Provide** a `wm-titlebar` with, in order: `wm-title-dot`, `wm-title-icon` (glyph slot), the app name, optional `wm-title-path`, `wm-title-key` (its `Mod+N`), `wm-master` on the master client, and the `wm-ctls` group with all five controls. Then `wm-client-body` (`tui`, `flush`) and an optional `wm-client-foot`.

- **nahui (fllowm shell):** 22px `surface-0` titlebar in mono 11px; a 5px focus dot (accent when focused); `app · path`; the `Mod+N` hint on the right. **No buttons** — the WM is keyboard-driven. Opt back in with `data-ctls` on the titlebar (the standalone titlebar does). 2px border, amber on focus, 2px corner. No footer.
- **manga (manga shell):** an `ink` titlebar, uppercase mono 11px; the master client gets a red `M` badge; `– □ ×` with close in `accent`; 2.5px `ink` border with a hard shadow, unfocused clients drop to `ink-4`. The footer strip (`● STACK · MASTER`) shows.
- States: `is-focus` (one per screen), `is-urgent`, `is-marked`, `is-float` → beautiful.border_focus / _urgent / _marked.
- Emit every slot every time; the skin hides what it doesn't draw.
- `is-agent` (proposed): an 800ms `agent` border on a window an MCP agent just moved, resized, retagged or focused. It never overrides `is-focus`.
