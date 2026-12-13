-- vimado/compat.lua — the seam between awesome 4.3 and somewm (#216): the calls
-- vimado.setup needs that somewm dropped. On awesome every function is the old
-- call, looked up per call, so 4.3 behaviour is unchanged: vimado's naughty.notify
-- wrappers (vimado.notifications, vimado.mcp.notifylog) still see every toast.
-- Requires stay inside the functions, so busted loads this without awesome.
local C = {}

-- somewm answers awesome.release with "somewm" (luaa.c); 4.3 with its codename
function C.detect(aw)
  return type(aw) == "table" and aw.release == "somewm"
end

C.somewm = C.detect(rawget(_G, "awesome"))

-- naughty.notify is gone on somewm; its naughty.notification takes the 4.3
-- arguments (text, preset, old-style actions) as they are.
function C.notify(args)
  local naughty = require("naughty")
  if C.somewm then return naughty.notification(args) end
  return naughty.notify(args)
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

-- somewm has no awful.rules: its client rules live in ruled.client
local somewm_rules = {}

function C.client_rules(rules)
  if C.somewm then
    somewm_rules = rules
    return require("ruled.client").append_rules(rules)
  end
  require("awful").rules.rules = rules
end

-- the rules vimado installed (list_keys, list_rules); ruled.client keeps its own
function C.rules()
  if C.somewm then return somewm_rules end
  return require("awful").rules.rules
end

-- the installed global keys as capi keys (4.3's root.keys()); on somewm
-- root.keys is a property holding the awful.key objects
function C.root_keys()
  if C.somewm then return root._keys() end
  return root.keys()
end

-- the id MCP tools name a client by: its X window on awesome; on somewm a
-- Wayland client's window is 0, so somewm's own client id (#389)
function C.window_id(c)
  if C.somewm then return c.id end
  return c.window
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
