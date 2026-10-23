# Titlebar

The standalone titlebar for a fullscreen client without a frame (`awful.titlebar` on a `max` / fullscreen client).

**Provide** a `wm-titlebar standalone` with the glyph slot, name, an optional `wm-titlebar-menu` of `wm-titlebar-menu-item` buttons, and the full `wm-ctls` group.

- It always draws the focused titlebar colours (`titlebar-bg-focus` / `titlebar-fg-focus`).
- Menu items keep sentence case even in manga, where the titlebar text is uppercase.
- It carries `data-ctls`: with no frame around it, nahui shows its controls here (`s ^ _ x`) even though framed vimado titlebars have none.
