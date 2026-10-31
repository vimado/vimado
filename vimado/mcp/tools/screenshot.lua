-- vimado/mcp/tools/screenshot.lua — PNG of the screen, vimado's bars or a window,
-- returned as MCP image content. awesome 4.3 has no root.content(), so this
-- grabs the root window through Gdk (one synchronous XGetImage: capped size).
local schema = require("vimado.mcp.schema")

local MAX_WIDTH = 1920
local gdk  -- loaded on first use: a second X connection only when asked

local function rect(g) return { x = g.x, y = g.y, width = g.width, height = g.height } end

local function target_rect(args)
  local s = args.screen and screen[args.screen] or require("awful").screen.focused()
  if not s then return nil, "no screen " .. tostring(args.screen) end
  if args.target == "screen" then return rect(s.geometry) end
  if args.target == "wibar" then return rect(s.mywibar) end
  if args.target == "sidebar" then
    if not (s.myauxbar and s.myauxbar.visible) then return nil, "the aux bar is hidden (vimado_ui aux_bar toggle)" end
    return rect(s.myauxbar)
  end
  if not args.id then return nil, "target window needs an id" end
  for _, c in ipairs(client.get()) do
    if c.window == args.id then
      if not c:isvisible() then return nil, "window " .. args.id .. " is not on a viewed tag" end
      return rect(c:geometry())  -- with vimado's border and titlebar
    end
  end
  return nil, "no window with id " .. args.id
end

local function capture(r)
  if not gdk then
    local lgi = require("lgi")
    -- Gdk 3's typelib ships with gtk3, which awesome doesn't depend on
    local ok, Gdk = pcall(lgi.require, "Gdk", "3.0")
    if not ok then return nil, "screenshot needs gtk3 (the Gdk 3.0 typelib)" end
    gdk = { Gdk = Gdk, GdkPixbuf = lgi.GdkPixbuf, GLib = lgi.GLib }
    gdk.Gdk.init({})
  end
  local root = gdk.Gdk.get_default_root_window()
  local pb = gdk.Gdk.pixbuf_get_from_window(root, r.x, r.y, r.width, r.height)
  if not pb then return nil, "capture failed" end
  if pb.width > MAX_WIDTH then
    pb = pb:scale_simple(MAX_WIDTH, math.floor(pb.height * MAX_WIDTH / pb.width), gdk.GdkPixbuf.InterpType.BILINEAR)
  end
  -- lgi drops the gboolean: the PNG bytes come back as a string, or nil, err
  local png, err = pb:save_to_bufferv("png", {}, {})
  if not png then return nil, "png encoding failed: " .. tostring(err) end
  return gdk.GLib.base64_encode(png), pb.width, pb.height
end

return {
  {
    name = "screenshot",
    description = "PNG of the focused (or given) screen, vimado's top bar (wibar), its side "
      .. "bar (sidebar), or one window with its vimado titlebar (window + id: what is on top "
      .. "of it shows too). Wider than 1920px is scaled down. Prefer this over scrot, "
      .. "import or xwd.",
    inputSchema = schema.object({
      target = { type = "string", enum = { "screen", "wibar", "sidebar", "window" } },
      id = { type = "integer", minimum = 1, description = "X window id, for target window" },
      screen = { type = "integer", minimum = 1 },
    }, { "target" }),
    handler = function(args)
      local r, err = target_rect(args)
      if not r then return { ok = false, error = err } end
      local data, w, h = capture(r)
      if not data then return { ok = false, error = w } end
      return { ok = true, content = {
        { type = "image", mimeType = "image/png", data = data },
        { type = "text", text = ("%s %dx%d"):format(args.target, w, h) },
      } }
    end,
  },
}
