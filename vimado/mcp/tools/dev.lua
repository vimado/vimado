-- vimado/mcp/tools/dev.lua — the `dev` tier: tools that reshape the session for
-- testing vimado. Served only when config.mcp.allow names them AND awesome runs
-- nested (VIMADO_NESTED=1, set by bin/test-xephyr.sh and the integration
-- harness): see vimado.mcp.policy.allowed_set.
local schema = require("vimado.mcp.schema")
local transport = require("vimado.mcp.transport")

-- xrandr's stderr minus Xephyr's harmless gamma noise
local function xrandr_error(err)
  local lines = {}
  for l in tostring(err or ""):gmatch("[^\n]+") do
    if not l:find("gamma", 1, true) then lines[#lines + 1] = l end
  end
  return transport.clip(table.concat(lines, "; "), 300)
end

return {
  {
    name = "set_screen_size",
    description = "Resize the nested X screen (xrandr -s), to test the bars' breakpoints and "
      .. "orientation. The size must be a mode the server lists (Xephyr: 1600x1200, 1280x1024, "
      .. "1024x768, 800x600, 480x640...); the error names the problem otherwise. Read the new "
      .. "geometry back with list_screens.",
    inputSchema = schema.object({
      width = { type = "integer", minimum = 160, maximum = 7680 },
      height = { type = "integer", minimum = 160, maximum = 4320 },
    }, { "width", "height" }),
    handler = function(args)
      local size = ("%dx%d"):format(args.width, args.height)
      local r = coroutine.yield(function(done)
        local pid = require("awful").spawn.easy_async({ "xrandr", "-s", size }, function(_, err, _, code)
          done({ code = code, err = err })
        end)
        -- not started (no xrandr): the callback never runs, so answer now
        if type(pid) ~= "number" then done({ code = -1, err = tostring(pid) }) end
      end)
      if r.code ~= 0 then
        return { ok = false, error = ("xrandr -s %s failed: %s"):format(size, xrandr_error(r.err)) }
      end
      return { ok = true, result = { width = args.width, height = args.height } }
    end,
  },
}
