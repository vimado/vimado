-- vimado/mcp/tools/dev.lua — the `dev` tier: tools that reshape the session for
-- testing vimado. Served only when config.mcp.allow names them AND awesome runs
-- nested (VIMADO_NESTED=1, set by bin/test-xephyr.sh and the integration
-- harness): see vimado.mcp.policy.allowed_set.
local schema = require("vimado.mcp.schema")
local transport = require("vimado.mcp.transport")
local settings = require("vimado.settings")
local config = require("vimado.config")

local RESTART_KEYS = {}
for k in pairs(settings.RESTART_KEYS) do RESTART_KEYS[#RESTART_KEYS + 1] = k end
table.sort(RESTART_KEYS)

local RESTART_DELAY = 0.5  -- s: the reply goes out before awesome execs itself

-- write `t` as JSON to `path`: atomic (Gio writes a temp file and renames)
-- and 0600 (PRIVATE), in vimado's 0700 socket dir. REPLACE_DESTINATION: replace
-- a symlink at `path` instead of writing through it, and drop an existing
-- file's mode instead of keeping it
local function write_json(path, t)
  local Gio = require("lgi").Gio
  local ok, err = Gio.File.new_for_path(path):replace_contents(
    require("vimado.vendor.dkjson").encode(t), nil, false, { "PRIVATE", "REPLACE_DESTINATION" })
  return ok, err
end

local ENOENT = 2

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
  },  {
    name = "vimado_restart",
    description = "Restart awesome (like mod+ctrl+r) with an overlay layered over config.lua, "
      .. "for keys that need a restart: theme, density, tags (the list), aux_bar, keyhint and "
      .. "the other looks (" .. table.concat(RESTART_KEYS, ", ") .. "). Nothing that runs a command or "
      .. "grants tools. Kept in $XDG_RUNTIME_DIR for this display until the next "
      .. "vimado_restart (without overlay: back to config.lua alone) or logout; config.lua is "
      .. "never written. The MCP connection drops: reconnect, then vimado_state.overlay lists the "
      .. "overlay's keys in effect.",
    inputSchema = schema.object({ overlay = { type = "object" } }),
    handler = function(args)
      local over = args.overlay
      if over and next(over) == nil then over = nil end
      if over then
        -- against what the restart will layer it on (defaults < config.lua),
        -- not the live config: vimado_config_apply and add_tag change that, and
        -- an overlay valid only there would be dropped at startup
        local base = settings.resolve(nil, { root = config.root, path = settings.user_path(os.getenv) })
        local err = settings.restart_overlay(base, over)
        if err then return { ok = false, error = err } end
      end
      local path, err = transport.overlay_path(os.getenv)
      if not path then return { ok = false, error = err } end
      if over then
        local ok, werr = write_json(path, over)
        if not ok then return { ok = false, error = "can't write the overlay: " .. tostring(werr) } end
      else
        local ok, rerr, code = os.remove(path)
        if not ok and code ~= ENOENT then  -- none yet is fine
          return { ok = false, error = "can't remove the overlay: " .. tostring(rerr) }
        end
      end
      require("gears").timer.start_new(RESTART_DELAY, function() awesome.restart() end)
      local keys = {}
      for k in pairs(over or {}) do keys[#keys + 1] = k end
      table.sort(keys)
      return { ok = true, result = { restarting = true, overlay = keys } }
    end,
  },
}
