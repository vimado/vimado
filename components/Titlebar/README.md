# Titlebar

The standalone titlebar for a fullscreen client without a frame (`awful.titlebar` on a `max` / fullscreen client).

**Provide** a `wm-titlebar standalone` with the glyph slot, name, an optional `wm-titlebar-menu` of `wm-titlebar-menu-item` buttons, and the full `wm-ctls` group.

- It always draws the focused titlebar colours (`titlebar-bg-focus` / `titlebar-fg-focus`).
- Menu items keep sentence case even in manga, where the titlebar text is uppercase.
- Padding is `0 6px 0 10px` in both skins, the margins `vimado/titlebars.lua` draws; manga (t)ui's `4px 6px 4px 12px` is not taken (#242).
- It carries `data-ctls`: with no frame around it, nahui shows its controls here (`s ^ _ x`) even though framed vimado titlebars have none.
- manga's controls are 22x18, shared with the 26px framed client titlebars; manga (t)ui's 24x20 is not taken (#367).
