-- vimado/mcp/grab.lua — a piece of the screen as a GdkPixbuf, for the
-- screenshot and screenshot_diff tools. awesome 4.3 has no root.content(),
-- so this grabs the root window through Gdk (one synchronous XGetImage:
-- capped size). somewm crops its root.content() instead: Gdk must not open a
-- display there (a Wayland one is somewm itself, which then waits on its own
-- reply; #399). Runtime: reads the screen and client globals.
local compat = require("vimado.compat")

local M = {}

M.MAX_WIDTH = 1920
local gdk  -- loaded on first use: a second X connection only when asked

local function rect(g) return { x = g.x, y = g.y, width = g.width, height = g.height } end

function M.target_rect(args)
  local s = args.screen and screen[args.screen] or require("awful").screen.focused()
  if not s then return nil, "no screen " .. tostring(args.screen) end
  if args.target == "screen" then return rect(s.geometry) end
  if args.target == "wibar" then return rect(s.mywibar) end
  if args.target == "sidebar" then
    if not (s.mygutter and s.mygutter.visible) then return nil, "the gutter is hidden (vimado_ui gutter toggle)" end
    return rect(s.mygutter)
  end
  if not args.id then return nil, "target window needs an id" end
  for _, c in ipairs(client.get()) do
    if compat.client_id(c) == args.id then
      if not c:isvisible() then return nil, "window " .. args.id .. " is not on a viewed tag" end
      return rect(c:geometry())  -- with vimado's border and titlebar
    end
  end
  return nil, "no window with id " .. args.id
end

local function lib()
  if not gdk then
    local lgi = require("lgi")
    -- Gdk 3's typelib ships with gtk3, which awesome doesn't depend on
    local ok, Gdk = pcall(lgi.require, "Gdk", "3.0")
    if not ok then return nil, "screenshot needs gtk3 (the Gdk 3.0 typelib)" end
    gdk = { Gdk = Gdk, GdkPixbuf = lgi.GdkPixbuf, GLib = lgi.GLib }
    if not compat.somewm then gdk.Gdk.init({}) end
  end
  return gdk
end
M.lib = lib

-- rect -> pixbuf (scaled down past MAX_WIDTH), or nil, err
function M.capture(r)
  local g, err = lib()
  if not g then return nil, err end
  local pb
  if compat.somewm then
    local cairo = require("lgi").cairo
    local src = cairo.Surface(root.content(), true)
    local img = cairo.ImageSurface(cairo.Format.RGB24, r.width, r.height)
    local cr = cairo.Context(img)
    cr:set_source_surface(src, -r.x, -r.y)
    cr:paint()
    pb = g.Gdk.pixbuf_get_from_surface(img, 0, 0, r.width, r.height)
  else
    pb = g.Gdk.pixbuf_get_from_window(g.Gdk.get_default_root_window(), r.x, r.y, r.width, r.height)
  end
  if not pb then return nil, "capture failed" end
  if pb.width > M.MAX_WIDTH then
    pb = pb:scale_simple(M.MAX_WIDTH, math.floor(pb.height * M.MAX_WIDTH / pb.width), g.GdkPixbuf.InterpType.BILINEAR)
  end
  return pb
end

-- pixbuf -> base64 PNG, or nil, err
function M.png64(pb)
  -- lgi drops the gboolean: the PNG bytes come back as a string, or nil, err
  local png, err = pb:save_to_bufferv("png", {}, {})
  if not png then return nil, "png encoding failed: " .. tostring(err) end
  return lib().GLib.base64_encode(png)
end

return M
