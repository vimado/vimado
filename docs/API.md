# vimado.api: the API for your own modules

`vimado.api` is the one vimado module promised to your Lua code (ADR 0029). Everything else under `vimado.*`
can be required, but it is internal: it may change or go in any release.

```lua
local api = require("vimado.api")
```

- [Rules](#rules)
- [Versioning](#versioning)
- [init](#init)
- [Entries](#entries): [version](#apiversion), [on](#apionname-fn), [ink](#apiinkcurrent),
  [client](#apiclientfocused), [line](#apilineactives), [toast](#apitoasttext-opts), [pick](#apipickrows-on_pick-opts),
  [spawn](#apispawnargv-on_exit), [draw](#apidraw)
- [Signals](#signals)
- [A whole module](#a-whole-module)

## Rules

- **Your config and modules are plain Lua.** `config.lua` returns a table; where a knob takes behaviour its
  value is a function.
- **Loading has no side effects.** vimado loads your config again, in the live session, every time you save
  it (to check it before a restart). A module's body may define functions and tables, never subscribe, spawn
  or build widgets. That code goes in a function listed in [`init`](#init).
- **One ctx table.** Every function of yours that vimado calls gets one table, `ctx`. A ctx gains fields over
  minor releases; none is removed or changes meaning without a major one. Helpers come from
  `require("vimado.api")`, never as extra arguments.
- **Errors are contained.** Every function of yours that vimado calls runs guarded: an error is written to
  awesome's stderr (and MCP's `vimado_log`) with your file and line, and toasted once per place per session;
  vimado carries on. A function you trigger yourself (an `api.pick` choice) toasts every time.
  A wrong argument to an `api` entry raises in your code, so you see it at once.
- **Not contained:** an endless loop or a blocking call (`io.popen`, `os.execute`, reading a pipe) freezes
  the whole window manager. Run long work with [`api.spawn`](#apispawnargv-on_exit).

## Versioning

`api.version` is a [semver](https://semver.org) string. Each release's CHANGELOG has an `### API` part:

- an addition (an entry, a ctx field, a signal, a payload field) bumps the minor version;
- a change or a removal bumps the major version and is repeated under `Breaking`. A removed name keeps a
  deprecated alias, with a startup toast, for one release.

Promised: the entries below, the ctx fields listed with them, and the [signals](#signals) with the payload
listed. Anything else a table happens to hold (a client's or tag's own awesome properties aside) is not.

## init

`init` in `config.lua` is a list of functions. vimado calls each `fn(ctx)` once its setup is done, on every
start, a restart too (unlike `autostart`, which runs once per login). `ctx` has no fields yet.

```lua
-- ~/.config/vimado/config.lua
local mine = require("mine")   -- a module on your package.path
return {
  init = { mine.start },
}
```

The settings check refuses a non-list or a non-function entry (the whole file, as any bad knob).

Other knobs that take a function document their ctx with the knob, and those fields are promised too:
`notifications.template` ([CUSTOMIZING.md "Notifications"](CUSTOMIZING.md#notifications)), the bar's
`wibar.left` / `center` / `right` cells ([CUSTOMIZING.md](CUSTOMIZING.md#wibar-slots)), the `cells` knob's `fn` and
`parse` ([CUSTOMIZING.md](CUSTOMIZING.md#user-cells)).

## Entries

### api.version

`"1.0.0"`: the API version this vimado implements.

```lua
if api.version:match("^1%.") then api.toast("vimado.api 1.x") end
```

### api.on(name, fn)

Calls `fn(ctx)` on every emit of the public signal `name` (see [Signals](#signals) for each ctx); returns
`undo()`, which unsubscribes (calling it twice is fine). An unknown or internal name raises.

```lua
local undo = api.on("vimado::zen", function(ctx)
  api.toast(ctx.on and "zen" or "back")
end)
-- later: undo()
```

### api.ink.current()

The active accent as a new table `{ name, color, soft }`: an ANSI ink name (`"red"` ... ; nahui skins:
`"accent"`), its `#rrggbb` and its soft tint.

```lua
local ink = api.ink.current()
print(ink.name, ink.color)
```

### api.ink.subscribe(fn)

Calls `fn(ctx)` with `ctx = { name, color, soft }` whenever the accent changes (a line of another ink got
focus); returns `undo()`.

```lua
local undo = api.ink.subscribe(function(ctx) my_bar.bg = ctx.soft end)
```

### api.client.focused()

The focused client (awesome's `client` object), or `nil`.

```lua
local c = api.client.focused()
if c then api.toast(c.class or "?") end
```

### api.client.move(c, n)

Moves client `c` (`nil`: the focused one) to line `n` of its screen. Past the last line it makes a new last
line, as `mod+shift+n` does. `n` must be a whole number from 1.

```lua
api.client.move(nil, 2)
```

### api.line.active([s])

The active line (awesome's `tag`) of screen `s`, default the focused screen.

```lua
local t = api.line.active()
api.toast(("line %d"):format(t.index))
```

### api.line.new([opts])

Makes a new last line on `opts.screen` (default the focused screen), named `opts.name` (default: named by
its master client, as any line), and returns its tag. Returns `nil` at `max_lines`; vimado toasts why.

```lua
local t = api.line.new{ name = "mail" }
if t then t:view_only() end
```

### api.toast(text, [opts])

Shows `text` as a notification. `text` and `opts.title` are plain text (no Pango markup). `opts.critical`:
the critical style, which stays until dismissed.

```lua
api.toast("backup done", { title = "restic" })
api.toast("disk full", { title = "df", critical = true })
```

### api.pick(rows, on_pick, [opts])

Shows `rows` in the command palette's pick list: each row is a table with a string `label` and an optional
`hint` (shown on the right); fuzzy search ranks them. Enter calls `on_pick(ctx)` with `ctx = { row, query }`,
`row` being your own table (other fields you put on it are yours). Escape calls nothing. `opts.title` names
the list. It opens on the next main-loop turn, so a key's action may call it.

```lua
api.pick({ { label = "lock", cmd = { "loginctl", "lock-session" } },
           { label = "suspend", hint = "zzz", cmd = { "systemctl", "suspend" } } },
  function(ctx) api.spawn(ctx.row.cmd) end, { title = "session" })
```

### api.spawn(argv, [on_exit])

Starts `argv`, a list of strings run without a shell (pass `{ "sh", "-c", script }` to want one). Returns
the pid, or `nil` when it can't start (vimado toasts why). With `on_exit`, calls `on_exit(ctx)` when the process
ends, with `ctx = { stdout, stderr, reason, code }` (`reason` is `"exit"` or `"signal"`). Without it, the
program is launched as an app (startup notification).

```lua
api.spawn({ "firefox" })
api.spawn({ "git", "-C", os.getenv("HOME") .. "/notes", "status", "--short" }, function(ctx)
  if ctx.code == 0 and ctx.stdout ~= "" then api.toast("notes: uncommitted") end
end)
```

### api.draw

vimado's drawing primitives, the same widgets vimado's own bar and gutter cells are made of; they work on
awesome 4.3 and somewm alike. They return wibox widgets. Only the options listed are promised.

#### api.draw.canvas(o)

A box that paints itself. `o.size(width, height) -> w, h`: its size for the space offered.
`o.paint(self, cr, w, h, ctx)`: draws with cairo `cr`. `o.props = { name = default }`: properties that
repaint when set (`w.name = v`; `false` for unset). Call `w:redraw()` to repaint otherwise.

```lua
local dot = api.draw.canvas{
  props = { color = api.ink.current().color },
  size = function(_, h) return h, h end,
  paint = function(self, cr, w, h)
    cr:set_source(require("gears").color(self.color))
    cr:arc(w / 2, h / 2, h / 4, 0, 2 * math.pi)
    cr:fill()
  end,
}
-- in an init function: api.ink.subscribe(function(ctx) dot.color = ctx.color end)
```

#### api.draw.row(o)

A horizontal row of widgets, `o.spacing` px apart; add children with `:add(w)`.

```lua
local r = api.draw.row{ spacing = 4 }
r:add(dot)
```

#### api.draw.spark(o)

A sparkline of `o.n` bars, `o.bar` px wide and `o.gap` px apart, `o.height` px tall. `o.heights()` returns
the bar heights in px, oldest first, read at every paint; `o.color` is a colour or a function read at every
paint. Call `:redraw()` after new data.

```lua
local hist = {}
local spark = api.draw.spark{ n = 12, bar = 2, gap = 1, height = 16,
  color = function() return api.ink.current().color end,
  heights = function() return hist end }
```

#### api.draw.label(o)

A one-line text a canvas paints. `o.font` (a Pango font name), `o.align` (`"left"`, `"center"`, `"right"`),
`o.valign`, `o.markup` (true: the text is Pango markup). `:draw(cr, ctx, text, x, y, w, h)` paints `text`
ellipsized in that box (`ctx` is the canvas's paint ctx); `:width(ctx, text)` is its natural width.

```lua
local lbl = api.draw.label{ font = "monospace 9", align = "left" }
local cell = api.draw.canvas{ props = { text = "" },
  size = function(w, h) return 80, h end,
  paint = function(self, cr, w, h, ctx) lbl:draw(cr, ctx, self.text, 0, 0, w, h) end }
cell.text = "hello"
```

## Signals

`api.on(name, fn)` takes these names. Each handler gets one ctx; only the fields below are promised.

<!-- gen:api:signals:start -->
| Signal | When | ctx |
|---|---|---|
| `vimado::modal` | a modal mode enters, changes state or exits | `event` (`"enter"`, `"state"`, `"exit"`), `mode`, `mode_label`, `label`, `pending`, `count`, `keys` (the keys typed so far), `once`, `recording` (the macro register, or nil) |
| `vimado::lines` | a line is made or deleted | `screen`, `at` (its index), `delta` (`1` made, `-1` deleted) |
| `vimado::line_moved` | a line is moved | `screen`, `from`, `to` |
| `vimado::zen` | zen mode turns on or off on a screen | `screen`, `on` |
| `vimado::battery` | every battery poll with a reading | `level` (`"ok"`, `"low"`, `"critical"`), `pct` (0-100), `charging` |
| `vimado::registers` | a register's content changed | none |
<!-- gen:api:signals:end -->

Every other `vimado::*` and `manga::*` signal is internal (`vimado::config_changed` too: it means an MCP agent
applied live keys).

```lua
api.on("vimado::modal", function(ctx)
  if ctx.event == "enter" then print("mode", ctx.mode) end
end)
```

## A whole module

`~/.config/vimado/lua/mine.lua` (any directory on `package.path`):

```lua
local api = require("vimado.api")
local M = {}

-- nothing runs at load: only functions
function M.start(ctx)
  api.on("vimado::lines", function(c)
    if c.delta > 0 then api.toast(("line %d made"):format(c.at)) end
  end)
  api.on("vimado::battery", function(c)
    if c.level == "low" and not c.charging then api.toast(("battery %d%%"):format(c.pct)) end
  end)
end

return M
```

`config.lua`:

```lua
-- config.lua is loaded again on every save: add the directory once
local dir = os.getenv("HOME") .. "/.config/vimado/lua/?.lua;"
if not package.path:find(dir, 1, true) then package.path = dir .. package.path end
return { init = { require("mine").start } }
```
