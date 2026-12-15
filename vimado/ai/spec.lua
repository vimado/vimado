-- vimado/ai/spec.lua — the AwesomeWM API reference in the system prompt (Markdown). Pure data.
return [[
# AwesomeWM Lua API Mini-Spec (v4.3)

## Globals
- `client` — focused client (nil if none). Properties: `name`, `class`, `instance`, `pid`, `window` (X id), `minimized`, `maximized`, `floating`, `sticky`, `ontop`, `fullscreen`, `screen`, `geometry()`.
- `screen` — indexed by number. `screen[1]`, `screen.count()`. Properties: `geometry`, `tags`, `selected_tag`.
- `tag` — tag object. Properties: `name`, `index`, `selected`, `layout`, `screen`.
- `awesome` — global. `awesome.restart()`, `awesome.quit()`, `awesome.version`.
- `mouse.screen` — screen under mouse pointer.
- `root.tags()` — all tags.

## awful.client
- `awful.client.focus.byidx(n)` — focus relative client.
- `awful.client.getmaster()` — get master client.
- `client.get()` — returns array of all clients (use to iterate).

## awful.tag
- `awful.tag.add(name, { screen=s, layout=layout })` — create tag.
- `awful.tag.find_by_name(screen, name)` — find tag by name.
- `awful.tag.delete(tag)` — delete tag.
- `awful.tag.viewonly(tag)` — focus tag.

## awful.spawn
- `awful.spawn(cmd)` — spawn a program.
- `awful.spawn.easy_async(cmd, callback)` — async spawn; callback(stdout, stderr, reason, code).

## awful.layout
- `awful.layout.set(layout, tag)` — set layout for tag.
- `awful.layout.layouts` — table of available layouts.
- Common layouts: `awful.layout.suit.tile`, `awful.layout.suit.floating`, `awful.layout.suit.max`, `awful.layout.suit.spiral`, `awful.layout.suit.fair`; also `suit.tile.left`, `suit.tile.bottom`, `suit.spiral.dwindle`, `suit.fair.horizontal`.

## awful.screen
- `awful.screen.focused()` — screen with keyboard focus.

## beautiful
- `beautiful.init(theme_path)` — load theme.
- `beautiful.<key>` — access theme property (e.g. `beautiful.bg_normal`, `beautiful.font`).

## naughty
- `naughty.notify({ title="t", text="body" })` — desktop notification.

## wibox
- `wibox({ ... })` — create floating window. Props: `x`, `y`, `width`, `height`, `visible`, `ontop`, `type`.
- `wibox.widget.textbox()` — text widget.
- `wibox.layout.fixed.vertical()` — vertical stacking layout.
- `wibox.layout.fixed.horizontal()` — horizontal layout.
- `wibox.container.constraint(widget, "exact", w, h)` — constrain size.
- `wibox.container.margin(widget, left, right, top, bottom)` — add margin.
- `wibox.widget.separator()` — horizontal line.
- `layout:add(widget)` — add child widget.
- `layout:reset()` — remove all children.

## gears
- `gears.table.join(t1, t2, ...)` — merge tables.
- `gears.filesystem.get_xdg_data_home()` — returns `$XDG_DATA_HOME` or `~/.local/share/`.
- `gears.filesystem.make_directories(path)` — create directory and parents.
- `gears.debug.print_warning(msg)` — log a warning.

## awful.prompt
- `awful.prompt.run({ prompt, textbox, exe_callback, history_path, keypressed_callback, done_callback })` — interactive prompt inside a textbox widget.

## Common Patterns

### Iterate all clients
```lua
for _, c in ipairs(client.get()) do
  -- use c.name, c.class, c.window, etc.
end
```

### Move client to tag
```lua
local t = awful.tag.find_by_name(awful.screen.focused(), "2")
c:move_to_tag(t)
```

### Close a client
```lua
c:kill()
```

### Minimize / unminimize
```lua
c.minimized = true
c.minimized = false
```

### Set layout
```lua
local t = awful.screen.focused().selected_tag
awful.layout.set(awful.layout.suit.tile, t)
```

### Create tag
```lua
awful.tag.add("dev", { screen = awful.screen.focused(), layout = awful.layout.suit.tile })
```

### Spawn app
```lua
awful.spawn("firefox")
```
]]
