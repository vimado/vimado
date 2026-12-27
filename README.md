# Architecture decision records

Why [vimado](https://github.com/vimado/vimado) is built the way it is: one file per decision, with its context and
consequences. When a decision changes, a newer record amends or replaces the old one, and says so under *Status*.

**`#N`** in a record, and **`old-N`** in a commit message, are numbers from a private tracker from before the first
public release. They are not GitHub issues.

| ADR | decision | date | status |
|-----|----------|------|--------|
| [0001](0001-keep-fennel-and-lua.md) | Keep Fennel and Lua side by side; Lua is primary | 2026-10-22 | superseded by [0025](0025-vimado-ai-in-lua.md) |
| [0002](0002-density-merges-into-palette-metrics-in-place.md) | Density merges into palette.metrics in place | 2026-10-28 | accepted |
| [0003](0003-skin-dispatch.md) | Skin dispatch: the theme id prefix names the skin | 2026-10-28 | accepted |
| [0004](0004-mcp-control-over-a-unix-socket.md) | MCP control of the live session over a Unix socket | 2026-10-30 | accepted |
| [0005](0005-native-mcp-patterns-for-dev-tools.md) | Native MCP patterns for tools that develop vimado | 2026-11-01 | accepted |
| [0006](0006-watcher-registry-and-widget-tree.md) | A watcher registry and a widget-tree adapter for chrome introspection | 2026-11-01 | accepted |
| [0007](0007-private-tier-for-notification-content.md) | A private tier for notification content | 2026-11-07 | accepted |
| [0008](0008-dev-tier-restart-overlay-and-binding-keys.md) | Dev tier: a restart overlay, and keys sent through bindings | 2026-11-16 | accepted |
| [0009](0009-desktop-companion-stack.md) | Desktop companion stack: GTK-first, Qt theming opt-in, no LXQt or power daemon | 2026-11-24 | accepted |
| [0010](0010-session-daemons-as-systemd-user-units.md) | Session daemons are systemd user units | 2026-11-24 | accepted |
| [0011](0011-absorb-vivid-into-vimado.md) | Absorb vivid into vimado as Lua; vivid freezes | 2026-11-26 | accepted |
| [0012](0012-the-desktop-as-a-vim-document.md) | The desktop as a vim document | 2026-11-27 | accepted |
| [0013](0013-component-ownership-manifest.md) | A component ownership manifest between vimado and manga (t)ui | 2026-11-27 | accepted |
| [0014](0014-one-keybinding-source-modal-by-default.md) | One keybinding source: mode actions export the global keys; modal by default | 2026-11-27 | accepted |
| [0015](0015-dynamic-unnamed-lines.md) | Dynamic, unnamed lines | 2026-11-30 | accepted |
| [0016](0016-one-action-one-key.md) | One action, one key: globals are mod + the normal key | 2026-12-01 | accepted |
| [0017](0017-design-sync-follow-ups.md) | Design sync follow-ups: the Splash spec, vimado-owned form rows, cards follow the WM | 2026-12-01 | accepted |
| [0018](0018-vimado-tutor.md) | vimado tutor: lessons on real windows in a nested vimado | 2026-12-02 | accepted |
| [0019](0019-screensaver-inhibit-in-awesome.md) | vimado serves org.freedesktop.ScreenSaver inside awesome | 2026-12-05 | accepted |
| [0020](0020-paragraphs-are-ink-runs.md) | Paragraphs are ink runs | 2026-12-10 | accepted |
| [0021](0021-line-folds.md) | Line folds are runs of a fold id | 2026-12-10 | accepted |
| [0022](0022-own-bsp-layout.md) | vimado owns its BSP layout | 2026-12-12 | accepted |
| [0023](0023-somewm-chrome-one-tree-or-fork.md) | somewm: one tree with a drawing layer, or chrome per backend | 2026-12-12 | accepted |
| [0024](0024-lua-floor-luajit.md) | The Lua floor is LuaJIT 2.1: 5.1 syntax plus vimado.luacompat | 2026-12-14 | accepted |
| [0025](0025-vimado-ai-in-lua.md) | vimado AI is Lua; nothing is compiled to Lua | 2026-12-15 | accepted |
| [0026](0026-own-on-screen-keyboard.md) | vimado draws its own on-screen keyboard; an external one is a knob | 2026-12-19 | accepted |
| [0027](0027-scroll-layout.md) | The scroll layout: a line as a strip | 2026-12-19 | accepted |
| [0028](0028-dock-a-client-to-a-screen-edge.md) | Dock a client to a screen edge with struts | 2026-12-22 | accepted |
| [0029](0029-extension-model-plain-modules.md) | Extension model: plain modules, functions as knob values | 2026-12-22 | accepted |
| [0030](0030-bar-tabs.md) | Bar tabs: the focused task as an inlaid titlebar | 2026-12-22 | accepted |
| [0031](0031-tui-first.md) | TUI first: the terminal is vimado's normal window | 2026-12-23 | accepted |
