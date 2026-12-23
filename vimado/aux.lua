-- vimado/aux.lua — aux side wibar variant for a screen size. Pure.
-- Mirrors the mockup's @container awm queries (styles.css): the bar is a
-- 32px left column, compacted by screen height, and a bottom row in portrait.
local A = {}

function A.mode(w, h)
  if h > w then
    return { orient = "horizontal", compact = false, names = true, sys = true }
  end
  return {
    orient  = "vertical",
    compact = h < 860,
    names   = h >= 720,
    sys     = h >= 540,
  }
end

function A.same_mode(a, b)
  if not (a and b) then return false end
  return a.orient == b.orient and a.compact == b.compact
     and a.names == b.names and a.sys == b.sys
end

-- The "active" tag among the viewed ones. AwesomeWM's s.selected_tag is just
-- the lowest selected index, so viewing tag 1 alongside tag 4 would make 1
-- active; the mockup keeps 4 (activeTag) and treats 1 as an extra.
function A.primary(prev, selected)
  for _, t in ipairs(selected) do
    if t == prev then return prev end
  end
  return selected[1]
end

-- Is the manga tasklist worth drawing? `minimized` = one bool per client on the
-- viewed tags. With one client it repeats the titlebar (#168), so hide below
-- `min` clients; min 0 always shows it. A minimized client keeps it shown: the
-- tasklist is the only way back for it.
function A.tasklist_shown(min, minimized)
  if min <= 0 or #minimized >= min then return true end
  for _, m in ipairs(minimized) do if m then return true end end
  return false
end

-- primary for a screen-like table, remembered on it between calls
function A.primary_tag(s)
  s.manga_primary = A.primary(s.manga_primary, s.selected_tags)
  return s.manga_primary
end

-- the client with X window `id` (somewm: client id, vimado.compat.client_id),
-- or nil (reads the client global at call time)
function A.client_by_window(id)
  local client_id = require("vimado.compat").client_id
  for _, c in ipairs(client.get()) do
    if client_id(c) == id then return c end
  end
end

-- the gutter's side (#706, the gutter_side knob): the screen edge the side
-- bar sits on; the portrait bar stays at the bottom whatever the side
A.SIDES = { left = true, right = true }

function A.check_side(v)
  if not A.SIDES[v] then return ("'gutter_side' must be \"left\" or \"right\", got %s"):format(tostring(v)) end
end

-- the gutter wibar's position for a mode's orient and the side
function A.position(orient, side)
  if orient == "horizontal" then return "bottom" end
  return side == "right" and "right" or "left"
end

-- the px a side bar of `width` takes off the screen's left and right ends
function A.inset(orient, side, width)
  if orient == "horizontal" then return 0, 0 end
  if side == "right" then return 0, width end
  return width, 0
end

-- the gutter's sections (#652, the gutter_sections knob): built-in ids and
-- user builders, function(ctx) -> widget (ADR 0029); the bar's items that
-- move into it while it shows (#766, vimado/gutteritems.lua) too
A.SECTIONS = { taglist = true, sys = true, player = true,
  launcher = true, palette = true, osk = true, kbd = true, tray = true, clock = true }

local function ids()
  local out = {}
  for id in pairs(A.SECTIONS) do out[#out + 1] = id end
  table.sort(out)
  return table.concat(out, ", ")
end

-- nil if `list` is a valid gutter_sections value, else the error; `cells`:
-- the set of `cells` names (#655), sections too
function A.check_sections(list, cells)
  cells = cells or {}
  local hint = "a list of section ids (" .. ids() .. ") or function(ctx) -> widget"
  if type(list) ~= "table" then return "'gutter_sections' must be " .. hint end
  local n, seen = 0, {}
  for _ in pairs(list) do n = n + 1 end
  if n ~= #list then return "'gutter_sections' must be " .. hint end
  for i, v in ipairs(list) do
    if type(v) == "string" then
      if not A.SECTIONS[v] and not cells[v] then
        return ("'gutter_sections[%d]': unknown section %q (one of: %s, or a 'cells' name)"):format(i, v, ids())
      end
      if seen[v] then return ("'gutter_sections' lists %q twice"):format(v) end
      seen[v] = true
    elseif type(v) ~= "function" then
      return ("'gutter_sections[%d]' must be a section id or a function, got %s"):format(i, type(v))
    end
  end
end

-- where each section goes: the bar's head (up to and with the minimap, at the
-- top / left) and its tail (after it, at the bottom / right), as the sys
-- column and the player always were; without "taglist" all go in the head.
-- `sys` drops while the screen is too short for it (mode.sys) -> head, tail:
-- { { id = "taglist" | ..., i } | { fn, i }, ... } (i: the knob index)
function A.sections(list, mode)
  local cut = #list
  for i, v in ipairs(list) do if v == "taglist" then cut = i end end
  local head, tail = {}, {}
  for i, v in ipairs(list) do
    if not (v == "sys" and not mode.sys) then
      local into = i <= cut and head or tail
      into[#into + 1] = type(v) == "function" and { fn = v, i = i } or { id = v, i = i }
    end
  end
  return head, tail
end

return A
