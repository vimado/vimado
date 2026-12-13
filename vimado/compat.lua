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

-- somewm renamed the client signals manage / unmanage to request::manage /
-- request::unmanage (#388); any other name passes through
local RENAMED = { manage = "request::manage", unmanage = "request::unmanage" }

function C.signal(name)
  return C.somewm and RENAMED[name] or name
end

-- naughty.notify is gone on somewm; its naughty.notification takes the 4.3
-- arguments (text, preset, old-style actions) as they are.
function C.notify(args)
  local naughty = require("naughty")
  if C.somewm then return naughty.notification(args) end
  return naughty.notify(args)
end

-- somewm has awesome.kill but no awesome.unix_signal table of numbers; these
-- are Linux's (x86, arm)
local SIGNUM = { SIGCONT = 18, SIGSTOP = 19 }

function C.unix_signal(name)
  if C.somewm then return SIGNUM[name] end
  return awesome.unix_signal[name]
end

-- somewm's textbox has no get_preferred_size: lay the same text and font out
-- on a fresh Pango layout (the textbox's own one is Clay's measurement cache).
local function pango_size(tb, s)
  local lgi = require("lgi")
  local Pango, PangoCairo = lgi.Pango, lgi.PangoCairo
  local src = tb._private.layout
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
  return tb:get_preferred_size(s)
end

-- w's size within width x height (parent: the fitting widget, else none);
-- somewm has no wibox.widget.base.fit_widget, vimado.measure walks the tree (#390)
function C.fit(ctx, w, width, height, parent)
  if C.somewm then return require("vimado.measure")(ctx, w, width, height) end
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

-- root.keys() as a getter / setter of capi key lists: somewm made it a
-- property whose getter hands back a plain table once set; root._keys is the
-- capi call underneath
function C.root_keys(keys)
  if C.somewm then return root._keys(keys) end
  return root.keys(keys)
end

-- somewm has no awful.rules: its client rules live in ruled.client
function C.client_rules(rules)
  if C.somewm then return require("ruled.client").append_rules(rules) end
  require("awful").rules.rules = rules
end

-- one awful.wallpaper per screen (each is a desktop wibox); the caller finishes
-- its surface right after, so somewm keeps a copy
local walls = setmetatable({}, { __mode = "k" })

function C.wallpaper(surf, s)
  local gears = require("gears")
  if not C.somewm then return gears.wallpaper.maximized(surf, s) end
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

return C
