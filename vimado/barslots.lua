-- vimado/barslots.lua — the top bar's slots as data (#650, ADR 0029): the
-- `wibar.left` / `center` / `right` lists, built-in cell ids or user builders
-- function(ctx) -> widget. One list for both skins: an id a skin has no cell
-- for draws nothing there (vimado/wibar.lua holds each skin's cells). Pure.
local M = {}

M.SIDES = { "left", "center", "right" }

-- every built-in id; manga-only: aux; nahui-only: hint, sys
M.IDS = { "launcher", "aux", "taglist", "layout", "mode", "reg", "hint", "tasks", "ctls",
  "sys", "tray", "palette", "osk", "kbd", "agent", "ai", "clock" }
local KNOWN = {}
for _, id in ipairs(M.IDS) do KNOWN[id] = true end

-- the cell that takes the bar's free width: only in the center list
M.FILL = "tasks"

-- wibar (the merged knob), cells (set of `cells` names, #655) -> nil | error string
function M.check(wibar, cells)
  cells = cells or {}
  local seen = {}
  for _, side in ipairs(M.SIDES) do
    local list, knob = wibar[side], "wibar." .. side
    local hint = ("'%s' must be a list of cell ids or function(ctx) -> widget"):format(knob)
    if type(list) ~= "table" then return hint end
    local n = 0
    for _ in pairs(list) do n = n + 1 end
    if n ~= #list then return hint end
    for i, v in ipairs(list) do
      if type(v) == "string" then
        if not KNOWN[v] and not cells[v] then
          return ("'%s[%d]': unknown cell %q (one of: %s, or a 'cells' name)"):format(knob, i, v,
            table.concat(M.IDS, ", "))
        end
        if seen[v] then return ("'wibar' lists %q twice (%s and %s)"):format(v, seen[v], knob) end
        if v == M.FILL and side ~= "center" then
          return ("'%s[%d]': %q fills the bar's middle, so it goes in 'wibar.center'"):format(knob, i, v)
        end
        seen[v] = knob
      elseif type(v) ~= "function" then
        return ("'%s[%d]' must be a cell id or a function, got %s"):format(knob, i, type(v))
      end
    end
  end
end

local function entry(v, side, i)
  if type(v) == "function" then return { fn = v, side = side, i = i } end
  return { id = v, side = side, i = i }
end

-- a `cells` name is an id here too: vimado/wibar.lua draws it with vimado/widgets/usercell.lua
-- wibar (checked) -> { left = { e }, right = { e }, center = { first, middle, third } },
-- e = { id, side, i } | { fn, side, i } (i: the knob index). The center is an
-- align: cells before "tasks" go first, "tasks" in the middle (it fills),
-- those after it third; without "tasks" every center cell is the middle.
function M.plan(wibar)
  local out = { left = {}, right = {}, center = { first = {}, middle = {}, third = {} } }
  for _, side in ipairs{ "left", "right" } do
    for i, v in ipairs(wibar[side]) do out[side][i] = entry(v, side, i) end
  end
  local fill
  for i, v in ipairs(wibar.center) do
    if v == M.FILL then fill = i break end
  end
  local c = out.center
  for i, v in ipairs(wibar.center) do
    local part = (not fill or i == fill) and c.middle or i < fill and c.first or c.third
    part[#part + 1] = entry(v, "center", i)
  end
  return out
end

return M
