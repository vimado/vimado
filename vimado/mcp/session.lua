-- vimado/mcp/session.lua — session_state's commands and parsers: vimado's user
-- units (systemctl show), Xft.dpi (xrdb) and the RandR outputs (xrandr; on
-- somewm wlr-randr, #402).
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
-- somewm's outputs through wlr-output-management: the Lua output objects
-- list no modes for headless and nested outputs
M.WLR_RANDR = { "wlr-randr", "--json" }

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

-- wlr-randr --json -> parse_xrandr's shape: the layout's size and each head
-- (all connected): enabled, primary (named by the caller: Wayland has no
-- primary output), logical geometry (mode / scale, turned by the transform),
-- mm, current and preferred mode, rate, scale and transform
local QUARTER = { ["90"] = true, ["270"] = true, ["flipped-90"] = true, ["flipped-270"] = true }

function M.parse_wlr_randr(stdout, primary)
  local heads = require("vimado.vendor.dkjson").decode(stdout)
  if type(heads) ~= "table" then return { error = "wlr-randr: not JSON" } end
  local out = { outputs = {}, width = 0, height = 0 }
  for _, h in ipairs(heads) do
    local o = { name = h.name, connected = true, enabled = h.enabled == true, primary = h.name == primary,
      scale = h.scale, transform = h.transform }
    local size = h.physical_size
    if size and size.width > 0 and size.height > 0 then o.mm = { width = size.width, height = size.height } end
    for _, m in ipairs(h.modes or {}) do
      local mode = ("%dx%d"):format(m.width, m.height)
      if m.preferred then o.preferred = mode end
      if m.current then
        o.mode = mode
        -- a custom mode (headless, nested) has no rate
        if m.refresh and m.refresh > 0 then o.rate = m.refresh end
        if o.enabled then
          local w, hh = math.floor(m.width / h.scale + 0.5), math.floor(m.height / h.scale + 0.5)
          if QUARTER[h.transform] then w, hh = hh, w end
          o.geometry = { width = w, height = hh, x = h.position.x, y = h.position.y }
          out.width = math.max(out.width, o.geometry.x + w)
          out.height = math.max(out.height, o.geometry.y + hh)
        end
      end
    end
    out.outputs[#out.outputs + 1] = o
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
