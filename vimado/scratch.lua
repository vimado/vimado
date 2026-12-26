-- vimado/scratch.lua — scratchpads (#287): toggled single-instance windows
-- (a dropdown terminal, a monitor, notes) from the `scratch` knob. Pure:
-- vimado/scratchpad.lua spawns, claims, shows and hides them.
--
-- entry = { key, cmd, class?, instance?, placement?, width?, height?,
--           sticky?, ontop?, opacity?, per_line?, hide_on_unfocus? }
--   key        the letter after the scratch leader (vimado/modes/normal/scratch.lua)
--   cmd        string, spawned without a shell (awesome.spawn's argv parse);
--              %line expands to the line's label
--   class / instance  claim a client by WM_CLASS too: apps that detach or
--              hand off to a running process (#264) map under another pid
--   placement  "top" | "center" | "bottom"; width / height a fraction of the
--              workarea (<= 1) or 96-dpi px (> 1)
--   per_line   one instance per line, keyed by its label (title, else number)
--   hide_on_unfocus  hide it when another client takes the focus (#459)
local utf8 = require("vimado.luacompat").utf8
local placement = require("vimado.placement")

local M = {}

M.PLACEMENTS = { top = true, center = true, bottom = true }

M.DEFAULTS = { placement = "top", width = 1, height = 0.4, sticky = true, ontop = true, per_line = false,
               hide_on_unfocus = true }

M.FIELDS = {
  key = "string", cmd = "string", class = "string", instance = "string", placement = "string",
  width = "number", height = "number", sticky = "boolean", ontop = "boolean", opacity = "number",
  per_line = "boolean", hide_on_unfocus = "boolean",
}

local function sorted(t)
  local out = {}
  for k in pairs(t) do out[#out + 1] = k end
  table.sort(out, function(a, b) return tostring(a) < tostring(b) end)
  return out
end

-- the `scratch` knob -> nil | error string
function M.check(scratch)
  local taken = {}  -- letter -> entry name
  for _, name in ipairs(sorted(scratch)) do
    local e = scratch[name]
    local function at(f) return ("'scratch.%s%s'"):format(tostring(name), f and "." .. f or "") end
    local where = at()
    if type(name) ~= "string" or not name:match("^[%w_-]+$") then
      return ("%s: a name is letters, digits, _ or -"):format(where)
    end
    if type(e) ~= "table" then return where .. " must be a table" end
    for _, f in ipairs(sorted(e)) do
      if not M.FIELDS[f] then return ("%s: unknown field '%s'"):format(where, tostring(f)) end
      if type(e[f]) ~= M.FIELDS[f] then return ("%s must be a %s"):format(at(f), M.FIELDS[f]) end
    end
    if type(e.key) ~= "string" or utf8.len(e.key) ~= 1 or e.key:match("%s") then
      return at("key") .. " must be one character"
    end
    if taken[e.key] then
      return ("'scratch.%s' and %s both use the key %s"):format(taken[e.key], where, e.key)
    end
    taken[e.key] = name
    if type(e.cmd) ~= "string" or e.cmd:match("^%s*$") then return at("cmd") .. " must be a command" end
    if e.placement and not M.PLACEMENTS[e.placement] then
      return at("placement") .. " must be one of: bottom, center, top"
    end
    for _, f in ipairs({ "width", "height" }) do
      if e[f] and e[f] <= 0 then return at(f) .. " must be > 0" end
    end
    if e.opacity and not (e.opacity > 0 and e.opacity <= 1) then
      return at("opacity") .. " must be in (0, 1]"
    end
  end
  return nil
end

-- entry with the defaults filled in (a new table); a per_line instance
-- lives on its line, so it isn't sticky unless asked
function M.entry(e)
  local out = {}
  for k, v in pairs(M.DEFAULTS) do out[k] = v end
  if e.per_line then out.sticky = false end
  for k, v in pairs(e) do out[k] = v end
  return out
end

-- the scratch knob -> list of { name, entry (filled) } sorted by key
function M.entries(scratch)
  local out = {}
  for name, e in pairs(scratch or {}) do out[#out + 1] = { name = name, entry = M.entry(e) } end
  table.sort(out, function(a, b) return a.entry.key < b.entry.key end)
  return out
end

-- a line's label for %line and per_line: its title (vimado_name) when
-- renamed, else its number; kept to [%w_-] so it is one argv word and a
-- valid tmux session name (tmux rejects . and :)
function M.label(index, name)
  local s = name and name:gsub("[^%w_-]+", "-"):gsub("^-+", ""):gsub("-+$", "") or ""
  if s == "" then return tostring(index) end
  return s
end

-- the instance key: the name, plus the line label for a per_line entry
function M.instance_key(name, e, label)
  if e.per_line then return name .. "@" .. label end
  return name
end

-- cmd with %line expanded (label already sanitised)
function M.command(e, label)
  return (e.cmd:gsub("%%line", function() return label or "" end))
end

-- does a new client belong to the pending spawn? st = { pid?, snid? } from
-- awesome.spawn; info as placement.claims' plus class / instance. pid,
-- ancestor or startup id claim; an entry's class / instance claim too
-- (both must match when both are set).
function M.claims(e, st, info)
  if (st.pid or st.snid) and placement.claims(st, info) then return true end
  if not (e.class or e.instance) then return false end
  if e.class and info.class ~= e.class then return false end
  if e.instance and info.instance ~= e.instance then return false end
  return true
end

-- a size: fraction of `total` (<= 1) or 96-dpi px through `px`
local function size(v, total, px)
  local n = v <= 1 and math.floor(v * total + 0.5) or px(v)
  return math.max(1, math.min(n, total))
end

-- the client geometry in workarea wa = { x, y, width, height }; px scales a
-- 96-dpi px value (palette.px at runtime); bw the border width. -> { x, y,
-- width, height } (awesome's client geometry: without the borders)
function M.geometry(e, wa, px, bw)
  px, bw = px or function(v) return v end, bw or 0
  local w, h = size(e.width, wa.width, px), size(e.height, wa.height, px)
  local x = wa.x + math.floor((wa.width - w) / 2)
  local y
  if e.placement == "center" then
    y = wa.y + math.floor((wa.height - h) / 2)
  elseif e.placement == "bottom" then
    y = wa.y + wa.height - h
  else
    y = wa.y
  end
  return { x = x, y = y, width = math.max(1, w - 2 * bw), height = math.max(1, h - 2 * bw) }
end

-- does focus now on `to` (nil: no client, as under vimado's popups) hide the
-- scratch client c? mode: a modal mode holds. Its transients keep it, and so
-- does a mode that took the focus to another screen.
function M.hides(e, c, to, mode)
  if not e.hide_on_unfocus or c.hidden or c.minimized or not to then return false end
  if mode and to.screen ~= c.screen then return false end
  while to do
    if to == c then return false end
    to = to.transient_for
  end
  return true
end

-- what a toggle does with the instance's client state: nil (none) ->
-- "spawn"; shown and focused on this screen -> "hide"; else "show"
function M.action(st)
  if not st then return "spawn" end
  if st.visible and st.focused and st.here then return "hide" end
  return "show"
end

return M
