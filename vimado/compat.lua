-- vimado/compat.lua — the seam between awesome 4.3 and somewm (#216): the calls
-- vimado.setup needs that somewm dropped. On awesome every function is the old
-- call, looked up per call, so 4.3 behaviour is unchanged: vimado's naughty.notify
-- wrappers (vimado.notifications, vimado.mcp.notifylog) still see every toast; on
-- somewm both hook naughty's object signals instead (#398).
-- Requires stay inside the functions, so busted loads this without awesome.
local C = {}

-- somewm answers awesome.release with "somewm" (luaa.c); 4.3 with its codename
function C.detect(aw)
  return type(aw) == "table" and aw.release == "somewm"
end

C.somewm = C.detect(rawget(_G, "awesome"))

-- awesome's development branch (#568): 4.3 has no awesome.api_level, and
-- somewm, which follows that branch, is told apart by C.somewm. Its 4.3 calls
-- still work as deprecated wrappers, so only what differs asks for this.
function C.is_git(aw)
  return type(aw) == "table" and aw.api_level ~= nil and not C.detect(aw)
end

C.git = C.is_git(rawget(_G, "awesome"))

-- somewm renamed the client signals manage / unmanage to request::manage /
-- request::unmanage (#388), and so did awesome's development branch, where the
-- old names are deprecated at API level 5 (#589); any other name passes through
local RENAMED = { manage = "request::manage", unmanage = "request::unmanage" }

function C.signal(name)
  return (C.somewm or C.git) and RENAMED[name] or name
end

-- a textbox's horizontal alignment key: `align` is deprecated for `halign` on
-- the development branch at API level 5 (#589); 4.3 has no halign
C.ALIGN = C.git and "halign" or "align"

-- a background container's border keys: shape_border_* are deprecated for
-- border_* on the development branch at API level 5 (#589)
C.BORDER_W = C.git and "border_width" or "shape_border_width"
C.BORDER_C = C.git and "border_color" or "shape_border_color"

-- 4.3's actions ({ name = callback }, in name order) as naughty.action objects:
-- the development branch deprecates the old forms (#589)
function C.actions(map)
  local names, out = {}, {}
  for name, run in pairs(map) do
    if type(name) == "string" then names[#names + 1] = name
    elseif type(run) == "string" then names[#names + 1] = run end
  end
  table.sort(names)
  for i, name in ipairs(names) do
    local a = require("naughty.action"){ name = name, position = i }
    local run = map[name]
    if type(run) == "function" then a:connect_signal("invoked", function() run() end) end
    out[i] = a
  end
  return out
end

-- a keygrabber's keybinding: { mods, key, callback }, which the development
-- branch deprecates for awful.key objects (#589)
function C.keybinding(mods, key, fn)
  if C.git then return require("awful").key{ modifiers = mods, key = key, on_press = fn } end
  return { mods, key, fn }
end

-- naughty notification objects, not naughty.notify's legacy box: somewm has
-- no naughty.notify, and on awesome's development branch the box, `text` and
-- replace_text are deprecated at API level 5 (#589). Both take a toast from
-- request::display (vimado.notifications); 4.3 keeps the wrappers.
function C.objects()
  return C.somewm or C.git or false
end

-- naughty.notification takes the 4.3 arguments (text, preset, old-style
-- actions) as they are on somewm; the development branch wants `message`
function C.notify(args)
  local naughty = require("naughty")
  if C.somewm then return naughty.notification(args) end
  if C.git then
    local a = {}
    for k, v in pairs(args) do a[k] = v end
    if a.message == nil then a.message, a.text = a.text, nil end
    if a.actions then a.actions = C.actions(a.actions) end
    return naughty.notification(a)
  end
  return naughty.notify(args)
end

-- an icon name -> a file under dirs (a path ending in "/"), or nil. 4.3 keeps
-- awful.util.geticonpath; somewm has no awful.util, so look the file up in the
-- dirs (and their size/apps subdirs) by extension (#503).
function C.icon_path(name, exts, dirs, size)
  if not C.somewm then return require("awful.util").geticonpath(name, exts, dirs, size) end
  local function exists(path)
    local f = io.open(path, "r")
    if f then f:close() end
    return f ~= nil
  end
  if name:sub(1, 1) == "/" and exists(name) then return name end
  for _, dir in ipairs(dirs) do
    for _, sub in ipairs(size and { "", ("%dx%d/apps/"):format(size, size) } or { "" }) do
      for _, ext in ipairs(exts) do
        local path = dir .. sub .. name .. "." .. ext
        if exists(path) then return path end
      end
    end
  end
end

-- the type of a drawin that covers the desktop and its windows (the power
-- dialog's scrim). somewm stacks "splash" in a band below the clients despite
-- ontop; "dialog" is above them (#498). 4.3 keeps splash.
function C.cover_type()
  return C.somewm and "dialog" or "splash"
end

-- somewm and the development branch: a notification destroys itself
function C.destroy(n)
  if C.objects() then return n:destroy() end
  return require("naughty").destroy(n)
end

-- Newer GLib (seen on 2.90) moved Gio.UnixInputStream to GioUnix.InputStream, and 4.3's
-- awful.spawn still indexes the old name: every easy_async raises. Arch patches
-- its awesome package; upstream 4.3 and the AUR awesome-luajit don't (#454).
-- awful.spawn looks the name up per call, so run this before the first spawn.
function C.unix_streams()
  local lgi = require("lgi")
  if not lgi.Gio.UnixInputStream then
    rawset(lgi.Gio, "UnixInputStream", lgi.GioUnix.InputStream)
  end
end

-- On LuaJIT gears.object ties each weak connection to its callback with a new
-- proxy userdata in the callback's environment, and disconnecting never drops
-- it: a bar's hierarchy node collected three more per widget swap (#566).
-- The proxies only mark that the callback lives, so one per callback will do.
-- `make_the_gc_obey` is a local there, and every object holds its own copy of
-- the method: swapping the upvalue reaches them all.
local PROXIES = "_secret_key_used_by_gears_object_in_Lua51"
function C.weak_signals()
  if _VERSION ~= "Lua 5.1" then return end
  local connect = require("gears.object").weak_connect_signal
  local i, name, obey = 0, nil, nil
  repeat
    i = i + 1
    name, obey = debug.getupvalue(connect, i)
  until name == nil or name == "make_the_gc_obey"
  if not name then return end -- an awesome that does it another way
  debug.setupvalue(connect, i, function(func)
    local held = debug.getfenv(func)[PROXIES]
    return held and held[1] or obey(func)
  end)
end

-- somewm has awesome.kill but no awesome.unix_signal table of numbers; these
-- are Linux's (x86, arm)
local SIGNUM = { SIGUSR1 = 10, SIGTERM = 15, SIGCONT = 18, SIGSTOP = 19 }

function C.unix_signal(name)
  if C.somewm then return SIGNUM[name] end
  return awesome.unix_signal[name]
end

-- is there not a single font? Pango then still lists its aliases (Sans, ...),
-- but every metric is 0
function C.no_fonts()
  local lgi = require("lgi")
  local ctx = lgi.PangoCairo.font_map_get_default():create_context()
  local m = ctx:get_metrics(lgi.Pango.FontDescription.from_string("sans 8"), nil)
  return m:get_ascent() + m:get_descent() == 0
end

-- somewm's textbox has no get_preferred_size: lay the same text and font out
-- on a fresh Pango layout (the textbox's own one is Clay's measurement cache).
local function pango_size(tb, s)
  local lgi = require("lgi")
  local Pango, PangoCairo = lgi.Pango, lgi.PangoCairo
  local src = tb._private.layout
  -- vimado.draw.runs: an image already the text's size
  if not src then
    local d = tb._private.default
    return d and d.width or 0, d and d.height or 0
  end
  local ctx = PangoCairo.font_map_get_default():create_context()
  local dpi = s and s.dpi or require("beautiful.xresources").get_dpi(s)
  PangoCairo.context_set_resolution(ctx, dpi)
  local layout = Pango.Layout.new(ctx)
  layout:set_font_description(src:get_font_description())
  layout:set_text(src:get_text(), -1)
  layout:set_attributes(src:get_attributes())
  local _, logical = layout:get_pixel_extents()
  return logical.width, logical.height
end

function C.preferred_size(tb, s)
  if C.somewm then return pango_size(tb, s) end
  -- the development branch asks for a screen (#589)
  if C.git and s == nil then s = screen.primary end
  return tb:get_preferred_size(s)
end

-- w's size within width x height (parent: the fitting widget, else none);
-- somewm has no wibox.widget.base.fit_widget, vimado.measure walks the tree (#390).
-- git's fixed layout returns `width - width_left`, which is inf or NaN for a
-- math.huge width: the desk menu got an infinite size (#603). There an
-- unbounded side is X's largest drawable, larger than anything vimado draws.
C.FIT_MAX = 65535
function C.fit(ctx, w, width, height, parent)
  if C.somewm then return require("vimado.measure")(ctx, w, width, height) end
  if C.git then
    width, height = math.min(width, C.FIT_MAX), math.min(height, C.FIT_MAX)
  end
  local base = require("wibox.widget.base")
  return base.fit_widget(parent or base.no_parent_I_know_what_I_am_doing, ctx, w, width, height)
end

-- somewm only: fn(box) after every solve of wb's drawin, box = the { x, y,
-- width, height } Clay gave `widget` in it (nil while it has none). Clay offers
-- a widget no width to plan against before it solves (#414); menubar reads its
-- boxes the same way. Returns the disconnect.
function C.on_solved(wb, widget, fn)
  local d = wb._drawable
  local function solved()
    local occ = d._clay_wired and d._clay_wired[widget]
    fn(occ and occ[1].element and occ[1].element.box)
  end
  d.drawable:connect_signal("clay::solved", solved)
  return function() d.drawable:disconnect_signal("clay::solved", solved) end
end

-- 4.3 repaints every visible drawable whole on "wallpaper_changed", for the
-- pseudo-transparency under a translucent background; vimado changes the
-- wallpaper when a line's ink differs, and an opaque bar shows none of it
-- (#525). wb: a wibox, or a titlebar's drawable (#524).
-- The wallpaper handler and _inform_visible look _do_complete_repaint up on the
-- drawable and pass it as self; the latter must still repaint (redraws were
-- dropped while hidden), and so must set_bg / set_fg, which pass nothing.
-- _redraw_on_move: set_bg's own "the background is not opaque" flag.
function C.ignore_wallpaper(wb)
  if C.somewm then return end
  local d = wb._drawable or wb
  local repaint, inform, showing = d._do_complete_repaint, d._inform_visible, false
  function d._inform_visible(self, visible)
    showing = true
    inform(self, visible)
    showing = false
  end
  function d._do_complete_repaint(self)
    if self and not showing and not d._redraw_on_move then return end
    repaint()
  end
end

-- somewm only: its keymap as vimado.xkbmap.parse reads it, or nil. somewm has no
-- keymap API (#401): compile the RMLVO it compiled its own from (awful.input's
-- xkb_* settings; unset ones fall to XKB_DEFAULT_*, inherited) with xkbcli.
-- Synchronous, no shell: a few ms, once per map change.
function C.keymap()
  if not C.somewm then return nil end
  local input, xkbmap = require("awful.input"), require("vimado.xkbmap")
  local names = {}
  for _, f in ipairs(xkbmap.FIELDS) do names[f] = input["xkb_" .. f] end
  local Gio = require("lgi").Gio
  local ok, out = pcall(function()
    local p = Gio.Subprocess.new(xkbmap.argv(names),
      { Gio.SubprocessFlags.STDOUT_PIPE, Gio.SubprocessFlags.STDERR_SILENCE })
    local text = p:communicate_utf8(nil, nil)  -- lgi: stdout, stderr
    return p:get_successful() and text or nil
  end)
  return ok and xkbmap.parse(out) or nil
end

-- the root keys with `old` (what awful.key returned) replaced by `new` (or
-- dropped, nil). 4.3: lists of key objects through root.keys(); somewm: its
-- root.keys property, a list of awful.key (#401)
function C.swap_root_keys(old, new)
  if not C.somewm then
    local gone, now = {}, {}
    for _, k in ipairs(old or {}) do gone[k] = true end
    for _, k in ipairs(root.keys()) do if not gone[k] then now[#now + 1] = k end end
    for _, k in ipairs(new or {}) do now[#now + 1] = k end
    root.keys(now)
    return
  end
  local now = {}
  for _, ak in ipairs(root.keys) do if ak ~= old then now[#now + 1] = ak end end
  now[#now + 1] = new
  root.keys = now
end

-- GTK's live settings come over XSETTINGS (xsettingsd) on X11; somewm is
-- Wayland, where GTK reads gsettings (vimado.gtksync, #406)
function C.xsettings()
  return not C.somewm
end

-- a Print key's shot of `variant` to `path` (c: the client for "window"), then
-- done(code, stderr) as awful.spawn reports them. somewm has no X to maim: its
-- awful.screenshot captures (the region picker is its own, so no slurp) and
-- wl-copy takes the file (#405). A cancelled picker never calls done.
function C.screenshot(variant, path, c, done)
  local shot, spawn = require("vimado.screenshot"), require("awful.spawn")
  local function run(cmd)
    spawn.easy_async_with_shell(cmd, function(_, err, _, code) done(code, err) end)
  end
  if not C.somewm then return run(shot.command(variant, path, c and c.window)) end
  require("gears").filesystem.make_directories(path:match("^(.*)/"))
  local pick = variant == "region"
  local o = require("awful").screenshot({ file_path = path, interactive = pick,
    client = variant == "window" and c or nil })
  if not pick then
    o:save()
    return run(shot.copy(path))
  end
  o:connect_signal("file::saved", function() run(shot.copy(path)) end)
  o:refresh()
end

-- somewm has no awful.rules, and awesome's development branch renamed it to
-- ruled.client (#589): the client rules live there. Reading them back is
-- deprecated there (ruled.rules), so vimado keeps the list it set.
local set_rules

function C.client_rules(rules)
  if C.git then set_rules = rules end
  if C.somewm or C.git then return require("ruled.client").append_rules(rules) end
  require("awful").rules.rules = rules
end

-- the client rules in order (list_rules, list_keys, #399)
function C.rules()
  if C.git then return set_rules or {} end
  if C.somewm then return require("ruled.client").rules end
  return require("awful").rules.rules
end

-- a client's id in vimado's MCP tools (#399): its X window on 4.3; somewm's
-- client id there (a Wayland client's window is 0), as somewm-client prints it
function C.client_id(c)
  if C.somewm then return c.id end
  return c.window
end

-- the root key objects (modifiers, key, press / release signals), as 4.3's
-- root.keys() lists them; somewm's root.keys is a list of awful.key, each
-- holding its key objects (#399)
function C.root_keys()
  if not C.somewm then return root.keys() end
  local out = {}
  for _, ak in ipairs(root.keys) do
    for _, k in ipairs(ak) do out[#out + 1] = k end
  end
  return out
end

-- awful.key.hotkeys as 4.3 records them, one { mod, key, press, description,
-- group } per key; the development branch's and somewm's record holds its keys
-- as { { name, argument? }, ... } and the callback as on_press (#399, #568).
-- Other fields read through to the record.
function C.hotkeys()
  local hk = require("awful").key.hotkeys
  if not (C.somewm or C.git) then return hk end
  local out = {}
  for _, r in ipairs(hk) do
    for _, pair in ipairs(r.keys or { { r.key } }) do
      local press, arg = r.on_press, pair[2]
      if press and arg ~= nil then press = function(...) return r.on_press(arg, ...) end end
      out[#out + 1] = setmetatable({ mod = r.mod, key = pair[1], press = press,
        description = r.description, group = r.group }, { __index = r })
    end
  end
  return out
end

-- attach wibar `bar` again where it is, which sets its struts. 4.3 does so on
-- any assignment of the position; the development branch returns early on an
-- unchanged one, so forget it first (#568)
function C.reattach(bar)
  local position = bar.position
  if C.git then bar._position = nil end
  bar.position = position
end

-- reserve `size` px of wibox `wb`'s screen at edge `side` (bottom, top, left,
-- right; 0 frees it) so tiled clients stop at it. somewm keeps drawin:struts()
-- but never reads it: its workarea is solved from drawins declared as bars,
-- and only a bar that is not ontop reserves (declare.c bar_flows), so there
-- `wb` becomes a reserving bar at that edge, below ontop wiboxes (#729)
-- somewm: wibox -> { s, side, size } of each reserving bar edge_strut made,
-- read by C.edge_reserve (#742)
local reserving = setmetatable({}, { __mode = "k" })

local function reserve_changed(s)
  awesome.emit_signal("vimado::reserve", s)
end

local function bar_reserve(wb, side, size)
  local was = reserving[wb]
  if size > 0 then
    wb.ontop = false
    wb.drawin.bar = { edge = side, reserve = true }
    reserving[wb] = { s = wb.screen, side = side, size = size }
  else
    wb.drawin.bar = nil
    reserving[wb] = nil
  end
  if not was or not reserving[wb] or was.size ~= size or was.side ~= side then
    reserve_changed(wb.screen)
  end
end

function C.edge_strut(wb, side, size)
  local s = { left = 0, right = 0, top = 0, bottom = 0 }
  s[side] = size
  wb:struts(s)
  if C.somewm then bar_reserve(wb, side, size) end
end

-- the edge a layer surface's exclusive zone reserves, as wlroots'
-- wlr_layer_surface_v1_get_exclusive_edge: anchored to that edge alone, or to it
-- and both sides across it; nil for no zone or any other anchor
function C.exclusive_edge(anchor, zone)
  if type(zone) ~= "number" or zone <= 0 or type(anchor) ~= "table" then return nil end
  local t, b, l, r = anchor.top, anchor.bottom, anchor.left, anchor.right
  local across_h, across_v = (l and r) or not (l or r), (t and b) or not (t or b)
  if t and not b and across_h then return "top" end
  if b and not t and across_h then return "bottom" end
  if l and not r and across_v then return "left" end
  if r and not l and across_v then return "right" end
end

-- somewm: layer surfaces (an external on-screen keyboard, a panel) come, go and
-- change their zones; each change signals vimado::reserve on the next turn, when
-- an unmanaged one has left layer_surface.get()
local watching = false
local function watch_layers()
  local ls = rawget(_G, "layer_surface")
  if watching or not (ls and ls.connect_signal) then return end
  watching = true
  local function changed(l)
    local s = l and l.screen
    require("gears").timer.delayed_call(function() reserve_changed(s) end)
  end
  for _, name in ipairs{ "request::manage", "request::unmanage", "property::exclusive_zone",
                         "property::anchor", "property::margin", "property::mapped" } do
    ls.connect_signal(name, changed)
  end
end

-- the px screen s holds reserved at edge `side` on somewm: vimado's reserving bars
-- (C.edge_strut) and the layer surfaces' exclusive zones (plus their margin
-- there), which the frame stacks there; 0 on awesome, whose struts the
-- wibars already read. The first call starts watching the layer surfaces:
-- vimado::reserve (s) tells a change (#742)
function C.edge_reserve(s, side)
  if not C.somewm then return 0 end
  watch_layers()
  local n = 0
  for wb, r in pairs(reserving) do
    if r.s == s and r.side == side then n = n + r.size end
  end
  local ls = rawget(_G, "layer_surface")
  for _, l in ipairs(ls and ls.get() or {}) do
    if l.screen == s and l.mapped and C.exclusive_edge(l.anchor, l.exclusive_zone) == side then
      n = n + l.exclusive_zone + ((l.margin or {})[side] or 0)
    end
  end
  return n
end

-- A docked client's strut (vimado/docker.lua, #646): `value` px from the screen's
-- edge `side` (no side: none), the client `extent` px thick across it. somewm
-- stores c:struts() and never reads it (#742): there an invisible reserving bar
-- `extent` thick holds the client's place in the frame's flow, below it.
local spacers = setmetatable({}, { __mode = "k" })  -- client -> its spacer wibox
local wanted = setmetatable({}, { __mode = "k" })  -- spacer -> { side, size } while docked
local watch_shown
local committed = setmetatable({}, { __mode = "k" })  -- spacer -> { side, size } the last solve used

local function spacer(c)
  local wb = spacers[c]
  if wb then return wb end
  local wibox = require("wibox")
  wb = wibox{ screen = c.screen, visible = false, ontop = false, bg = "#00000000",
              input_passthrough = true, width = 1, height = 1, x = c.screen.geometry.x, y = c.screen.geometry.y,
              widget = wibox.widget.textbox() }
  spacers[c] = wb
  c:connect_signal(C.signal("unmanage"), function()
    wanted[wb] = nil
    wb.visible = false
    bar_reserve(wb, "left", 0)
    spacers[c] = nil
  end)
  return wb
end

-- the frame's workarea is the last solve's: a spacer's thickness then is
-- what C.client_reserve reports, on clay::_commit (after both settle)
local committing = false
local function watch_commit()
  if committing then return end
  committing = true
  awesome.connect_signal("clay::_commit", function(s)
    for wb in pairs(committed) do
      local r = reserving[wb]
      if wb.screen == s then
        committed[wb] = (r and wb.visible) and { side = r.side, size = r.size, s = s } or false
      end
    end
  end)
end

-- a strut counts while its client shows, as awesome's (a cut line, minimized):
-- the spacer follows c:isvisible()
local function show(c, wb)
  local w = wanted[wb]
  local on = w and c.valid and c:isvisible() or false
  wb.visible = on
  bar_reserve(wb, w and w.side or "left", on and w.size or 0)
end

local shown_watch = false
watch_shown = function()
  if shown_watch then return end
  shown_watch = true
  local function all()
    for c, wb in pairs(spacers) do show(c, wb) end
  end
  local function one(c) if spacers[c] then show(c, spacers[c]) end end
  tag.connect_signal("property::selected", all)
  tag.connect_signal("property::activated", all)
  for _, name in ipairs{ "property::minimized", "property::hidden", "tagged", "untagged", "property::sticky" } do
    client.connect_signal(name, one)
  end
end

function C.client_strut(c, side, value, extent)
  local st = { left = 0, right = 0, top = 0, bottom = 0 }
  if side then st[side] = value end
  c:struts(st)
  if not C.somewm then return end
  if not side or not extent or extent <= 0 then
    local wb = spacers[c]
    if wb then
      wanted[wb] = nil
      show(c, wb)
    end
    return
  end
  watch_commit()
  watch_shown()
  local wb = spacer(c)
  if committed[wb] == nil then committed[wb] = false end
  if wb.screen ~= c.screen then
    bar_reserve(wb, side, 0)
    wb.screen = c.screen
  end
  local horiz = side == "left" or side == "right"
  if horiz and wb.width ~= extent then wb.width = extent end
  if not horiz and wb.height ~= extent then wb.height = extent end
  wanted[wb] = { side = side, size = extent }
  show(c, wb)
end

-- somewm: { side, size } the last solve of screen s reserved for client c's
-- strut (s.workarea leaves it out), or nil; always nil on awesome, whose
-- workarea reads c:struts() at once
function C.client_reserve(c, s)
  local wb = C.somewm and spacers[c]
  local r = wb and committed[wb]
  return r and r.s == s and r or nil
end

-- a widget's class name as 4.3 gives it (wibox.layout.align, vimado.draw):
-- somewm's still has the install or checkout path in front (#399)
function C.widget_name(name)
  if not (C.somewm and name) then return name end
  return (name:gsub("^.*%.share%.somewm%.", ""):gsub("^.*%.vimado%.", "vimado."))
end

-- an occurrence of somewm's Clay tree as a wibox.hierarchy node (get_widget,
-- get_children, get_size, get_matrix_to_device), for vimado.mcp.widgettree;
-- a refused widget has no element, so no box: size 0 at the origin
local Node = {}
Node.__index = Node
function Node:get_widget() return self.item.widget end
function Node:get_children()
  local out = {}
  for i, c in ipairs(self.item.children or {}) do out[i] = setmetatable({ item = c }, Node) end
  return out
end
function Node:box() return self.item.element and self.item.element.box or { x = 0, y = 0, width = 0, height = 0 } end
function Node:get_size() local b = self:box() return b.width, b.height end
function Node:get_matrix_to_device()
  local b = self:box()
  return { transform_rectangle = function(_, x, y, w, h) return b.x + x, b.y + y, w, h end }
end

-- a wibox.drawable's widget hierarchy (vimado_widget_tree); nil until drawn.
-- somewm has no wibox.hierarchy: its solved Clay tree, boxes in the
-- drawable's own coordinates like 4.3's device ones (#399)
function C.hierarchy(d)
  if not C.somewm then return d._widget_hierarchy end
  local tree = d._clay_tree
  local occ = tree and tree.widgets[d._widget]
  return occ and setmetatable({ item = occ[1] }, Node)
end

-- hold drawable d's repaints while shown() is false: a 4.3 titlebar repaints in
-- full on every focus, unfocus and wallpaper change, its client in view or not.
-- -> flush(), which runs a held one; call it once shown. somewm draws through
-- Clay and gets a no-op.
function C.defer_draw(d, shown)
  if C.somewm then return function() end end
  local draw, held = d.draw, false
  d.draw = function()
    if shown() then return draw() end
    held = true
  end
  return function()
    if held and shown() then held = false; draw() end
  end
end

-- one awful.wallpaper per screen (each is a desktop wibox); the caller finishes
-- its surface right after, so a copy is kept. gears.wallpaper is deprecated on
-- the development branch (#589).
local walls = setmetatable({}, { __mode = "k" })

function C.wallpaper(surf, s)
  local gears = require("gears")
  if not (C.somewm or C.git) then return gears.wallpaper.maximized(surf, s) end
  local copy = gears.surface.duplicate_surface(surf)
  local w = walls[s]
  if w then
    w.widget.image = copy
  else
    local wibox = require("wibox")
    walls[s] = require("awful.wallpaper"){ screen = s,
      widget = wibox.widget{ image = copy, resize = true, widget = wibox.widget.imagebox } }
  end
end

-- awful.layout.layouts is set once, before the first tag exists; the
-- development branch warns about that and takes the list as the defaults (#589)
function C.layouts(list)
  local layout = require("awful").layout
  if C.git then return layout.append_default_layouts(list) end
  layout.layouts = list
end

-- a vertical grid filled up to `cols` columns: grid.vertical(cols) calls the
-- deprecated forced_num_cols setter on the development branch (#589)
function C.grid(cols)
  local wibox = require("wibox")
  if not C.git then return wibox.layout.grid.vertical(cols) end
  return wibox.widget{ layout = wibox.layout.grid, orientation = "vertical", column_count = cols }
end

-- awful.autofocus: deprecated on the development branch, whose shim only grants
-- these autoactivate contexts (awful.permissions._common, #589); the same three
-- here, so focus follows tag switches, history and the mouse as on 4.3.
-- somewm and 4.3 load the module as before.
function C.autofocus()
  if not C.git then return require("awful.autofocus") end
  local common = require("awful.permissions._common")
  for _, context in ipairs({ "mouse_enter", "switch_tag", "history" }) do
    common.set("client", "autoactivate", context, true)
  end
end

-- the on-screen keyboard's key event (#464, #467): `code` an X keycode, `sym`
-- its level-0 keysym name. 4.3: root.fake_input, which XTest routes like a
-- hardware key (grabbers, then the focused client). somewm's root.fake_input
-- notifies the seat directly (root.c), so a running keygrabber gets the key by
-- _keygrabber.inject (input.c's own path) instead. A virtual keyboard leaving
-- (wtype, wvkbd) unsets the seat's keyboard and clients then get keys without
-- a keymap; a fake modifier nobody holds changes the modifiers, and that sets
-- the seat's keyboard again (keypressmod), so a press comes after one. A key
-- the grabber does not take goes on to the client, as input.c passes it.
-- Modifiers always go by root.fake_input: it also updates the xkb state that
-- _keygrabber.inject reads the modifiers from.
local PRIMES = { { "Shift", "Shift_L" }, { "Control", "Control_L" } }

local function modifier(sym)
  return sym:match("^Shift_") or sym:match("^Control_") or sym:match("^Alt_") or sym:match("^Super_")
end

function C.fake_key(press, code, sym)
  local event = press and "key_press" or "key_release"
  if not C.somewm then return root.fake_input(event, code) end
  local kg = rawget(_G, "keygrabber")
  local inject = rawget(_G, "_keygrabber")
  if sym and not modifier(sym) and kg and kg.isrunning() and inject then
    local ok, consumed = pcall(inject.inject, sym, press)
    if ok and consumed then return end
  end
  if press then
    local held = {}
    for _, m in ipairs(awesome._active_modifiers or {}) do held[m] = true end
    for _, p in ipairs(PRIMES) do
      if not held[p[1]] then
        if pcall(root.fake_input, "key_press", p[2]) then root.fake_input("key_release", p[2]) end
        break
      end
    end
  end
  root.fake_input(event, code)
end

return C
