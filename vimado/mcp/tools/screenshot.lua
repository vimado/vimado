-- vimado/mcp/tools/screenshot.lua — PNG of the screen, vimado's bars or a window,
-- returned as MCP image content (the capture is vimado.mcp.grab).
local schema = require("vimado.mcp.schema")
local grab = require("vimado.mcp.grab")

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
      local r, err = grab.target_rect(args)
      if not r then return { ok = false, error = err } end
      local pb, cerr = grab.capture(r)
      if not pb then return { ok = false, error = cerr } end
      local data, perr = grab.png64(pb)
      if not data then return { ok = false, error = perr } end
      local w, h = pb.width, pb.height
      return { ok = true, content = {
        { type = "image", mimeType = "image/png", data = data },
        { type = "text", text = ("%s %dx%d"):format(args.target, w, h) },
      } }
    end,
  },
}
