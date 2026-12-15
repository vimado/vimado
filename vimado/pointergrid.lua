-- vimado/pointergrid.lua — geometry of the pointer mode's recursive 3x3 grid
-- (#166, after vivid's mouseless.moon). Pure: no AwesomeWM requires.
-- A state is { rect = { x, y, w, h }, depth, at_min }. Keys pick a cell:
--   u i o
--   j k l
--   m , .
-- and the grid narrows into it, until a cell would be smaller than `min`
-- pixels on a side: then the rect stays and only the pick moves.
local idiv = require("vimado.luacompat").idiv
local M = {}

M.ROWS = { { "u", "i", "o" }, { "j", "k", "l" }, { "m", ",", "." } }

-- key -> { col, row } (0-based)
local POS = {}
for r, row in ipairs(M.ROWS) do
  for c, key in ipairs(row) do POS[key] = { c - 1, r - 1 } end
end

-- awesome may name the punctuation keys by keysym
local ALIASES = { comma = ",", period = ".", slash = "/" }

function M.key(name) return ALIASES[name] or name end

function M.is_key(name) return POS[M.key(name)] ~= nil end

function M.start(rect)
  return { rect = { x = rect.x, y = rect.y, w = rect.w, h = rect.h }, depth = 0, at_min = false }
end

-- the cell (col, row 0-based) of a rect: integer edges, so 3 cells always
-- tile the rect exactly
local function cell(rect, col, row)
  local x0 = rect.x + idiv(rect.w * col, 3)
  local x1 = rect.x + idiv(rect.w * (col + 1), 3)
  local y0 = rect.y + idiv(rect.h * row, 3)
  local y1 = rect.y + idiv(rect.h * (row + 1), 3)
  return { x = x0, y = y0, w = x1 - x0, h = y1 - y0 }
end

function M.center(rect)
  return rect.x + idiv(rect.w, 2), rect.y + idiv(rect.h, 2)
end

-- the nine cells of the state's rect, for drawing: { key, x, y, w, h }
function M.cells(state)
  local out = {}
  for r, row in ipairs(M.ROWS) do
    for c, key in ipairs(row) do
      local cl = cell(state.rect, c - 1, r - 1)
      cl.key = key
      out[#out + 1] = cl
    end
  end
  return out
end

-- Pick a cell. Returns the next state and the pointer target (the picked
-- cell's centre), or nil for a key that is not a grid key. Past `min` the
-- rect stays, so a miss can be corrected by picking again inside it.
function M.narrow(state, key, min)
  local p = POS[M.key(key)]
  if not p then return nil end
  local cl = cell(state.rect, p[1], p[2])
  local x, y = M.center(cl)
  if cl.w < (min or 1) or cl.h < (min or 1) then
    return { rect = state.rect, depth = state.depth, at_min = true }, x, y
  end
  return { rect = cl, depth = state.depth + 1, at_min = false }, x, y
end

-- The grid's strokes as rects in the state's rect (relative to its x, y):
-- an outer frame of `outer` px and the four inner dividers of `inner` px.
function M.lines(state, outer, inner)
  local w, h = state.rect.w, state.rect.h
  local out = {
    { x = 0, y = 0, w = w, h = outer }, { x = 0, y = h - outer, w = w, h = outer },
    { x = 0, y = 0, w = outer, h = h }, { x = w - outer, y = 0, w = outer, h = h },
  }
  for i = 1, 2 do
    local x = idiv(w * i, 3) - idiv(inner, 2)
    local y = idiv(h * i, 3) - idiv(inner, 2)
    out[#out + 1] = { x = x, y = 0, w = inner, h = h }
    out[#out + 1] = { x = 0, y = y, w = w, h = inner }
  end
  return out
end

return M
