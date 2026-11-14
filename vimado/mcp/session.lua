-- vimado/mcp/session.lua — session_state's commands and parsers: vimado's user
-- units (systemctl show), Xft.dpi (xrdb) and the RandR outputs (xrandr).
-- The tool runs the commands as argv, async; these turn their stdout into
-- tables. Pure: no AwesomeWM requires.
local transport = require("vimado.mcp.transport")

local M = {}

M.MAX_ERROR = 300

function M.units_argv(names)
  local argv = { "systemctl", "--user", "show", "--no-pager",
    "-p", "Id,LoadState,ActiveState,SubState,Result" }
  for _, n in ipairs(names) do argv[#argv + 1] = n end
  return argv
end
M.XRDB = { "xrdb", "-query" }
-- --current: the server's cached state; --query re-probes every output
-- (EDID, DDC), which is slow and can fire hotplug events awesome rebuilds on
M.XRANDR = { "xrandr", "--current" }

-- the unit files in a directory listing (systemd/user/), sorted
function M.unit_names(files)
  local out = {}
  for _, f in ipairs(files) do
    if f:match("^vimado%-.+%.service$") or f:match("^vimado%-.+%.target$") then out[#out + 1] = f end
  end
  table.sort(out)
  return out
end

local LOWER = { Id = "unit", LoadState = "load", ActiveState = "active", SubState = "sub", Result = "result" }

-- systemctl show: one Key=value block per unit, blank-line separated
function M.parse_units(stdout)
  local units, cur = {}, nil
  for line in (stdout .. "\n"):gmatch("([^\n]*)\n") do
    local k, v = line:match("^(%w+)=(.*)$")
    if k and LOWER[k] then
      cur = cur or {}
      cur[LOWER[k]] = v
    elseif line == "" and cur then
      units[#units + 1] = cur
      cur = nil
    end
  end
  if cur then units[#units + 1] = cur end
  return units
end

-- xrdb -query: the dpi Xft reads as a number, nil when unset. Xrm resolves
-- wildcards, so `*dpi` counts too; the most specific line wins.
local DPI_KEYS = { "Xft%.dpi", "Xft%*dpi", "%*%.?dpi" }
function M.parse_dpi(stdout)
  for _, key in ipairs(DPI_KEYS) do
    local v = ("\n" .. stdout):match("\n" .. key .. ":%s*([%d.]+)")
    if v then return tonumber(v) end
  end
end

-- xrandr --current: the screen's current size and each output: connected,
-- primary, geometry (when it has a CRTC), physical mm, current and
-- preferred mode
function M.parse_xrandr(stdout)
  local out = { outputs = {} }
  local cur
  for line in stdout:gmatch("[^\n]+") do
    local cw, ch = line:match("^Screen %d+:.-current (%d+) x (%d+)")
    local name, state, rest = line:match("^(%S+) (connected) ?(.*)$")
    if not name then name, state, rest = line:match("^(%S+) (disconnected) ?(.*)$") end
    -- virtual and some DisplayLink outputs
    if not name then name, state, rest = line:match("^(%S+) (unknown connection) ?(.*)$") end
    if cw then
      out.width, out.height = tonumber(cw), tonumber(ch)
    elseif name then
      cur = { name = name, connected = state ~= "disconnected", primary = rest:match("^primary") ~= nil }
      local w, h, x, y = rest:match("(%d+)x(%d+)%+(%d+)%+(%d+)")
      if w then cur.geometry = { width = tonumber(w), height = tonumber(h), x = tonumber(x), y = tonumber(y) } end
      local mw, mh = rest:match("(%d+)mm x (%d+)mm")
      if mw then cur.mm = { width = tonumber(mw), height = tonumber(mh) } end
      out.outputs[#out.outputs + 1] = cur
    elseif cur then
      local mode, rates = line:match("^%s+(%d+x%d+%S*)%s+(.*)$")
      if mode then
        local rate = rates:match("([%d.]+)%*")
        if rate then cur.mode, cur.rate = mode, tonumber(rate) end
        -- each rate is %6.2f, then '*' (current) or ' ', then '+' (preferred) or ' '
        if rates:match("[%d.]+[%* ]%+") then cur.preferred = mode end
      end
    end
  end
  return out
end

-- a spawn's result -> nil, or the error to report: the spawn error (a
-- string pid: not installed), else stderr or the exit code when it failed
function M.error_of(r)
  if r.spawn_error then return transport.clip(r.spawn_error, M.MAX_ERROR) end
  if r.code == 0 then return nil end
  local err = (r.stderr or ""):gsub("%s+$", "")
  if err == "" then err = "exit " .. tostring(r.code) end
  return transport.clip(err, M.MAX_ERROR)
end

return M
