-- vimado/clientgeom.lua — geometry steps of client mode (#161, after vivid's
-- modes/client.moon): move a floating client, resize it. Pure: no AwesomeWM
-- requires; vimado/clientmode.lua applies the result. Steps are pixels the
-- caller scales (palette.px); a tiled K / J steps window factors (#753).
local idiv = require("vimado.luacompat").idiv
local M = {}

local DIRS = {
  left = { -1, 0 }, right = { 1, 0 }, up = { 0, -1 }, down = { 0, 1 },
}

local function dir_of(dir)
  return DIRS[dir] or error("clientgeom: unknown direction " .. tostring(dir), 3)
end

-- geo = { x, y, width, height }; n steps of `step` px towards dir
function M.move(geo, dir, n, step)
  local d = dir_of(dir)
  return { x = geo.x + d[1] * n * step, y = geo.y + d[2] * n * step,
           width = geo.width, height = geo.height }
end

-- The bottom-right corner moves: right / down grow the client, left / up
-- shrink it (H narrower, L wider, K shorter, J taller), never below `min`
-- px on a side (a client already smaller keeps its size).
function M.resize(geo, dir, n, step, min)
  local d = dir_of(dir)
  local function grow(size, delta)
    local v = size + delta
    if delta < 0 then v = math.max(v, math.min(min, size)) end
    return v
  end
  return { x = geo.x, y = geo.y,
           width = grow(geo.width, d[1] * n * step), height = grow(geo.height, d[2] * n * step) }
end

-- Grid cell n (1-9: top-left ... bottom-right, after vivid's numeric
-- placements) of `area` (the workarea): the client keeps its size and sits
-- at the cell's edge or centre; bw = border width, drawn outside width/height.
function M.place(geo, area, n, bw)
  if type(n) ~= "number" or n < 1 or n > 9 or n % 1 ~= 0 then
    error("clientgeom: no grid cell " .. tostring(n), 2)
  end
  local function at(start, span, size, i)
    local outer = size + 2 * bw
    return start + idiv((span - outer) * i, 2)
  end
  local col, row = (n - 1) % 3, idiv(n - 1, 3)
  return { x = at(area.x, area.width, geo.width, col), y = at(area.y, area.height, geo.height, row),
           width = geo.width, height = geo.height }
end

-- awesome layout names whose arrange reads the tag's windowfact columns (awful's
-- tile family). Elsewhere a tiled K / J has nothing to resize (#753).
M.COLUMN_LAYOUTS = { tile = true, tileleft = true, tilebottom = true, tiletop = true }

-- A tiled K / J (#753): the window factors of one tile column after the
-- client at idx (1..num, from awful.client.idx) grows its share by `add`.
-- awful.client.incwfact raises on a column with missing entries (normalize sums
-- nil) and lets a counted step drive a factor negative; here missing or
-- non-positive entries are seeded as tile's arrange would (the smallest factor
-- before them, 1 first), the share is clamped to [min, 1 - min * (num - 1)]
-- (min lowered to 1 / num when num * min > 1), and the others keep their
-- proportions. Returns a new table (entries past num copied), or nil when the
-- column has nothing to share.
function M.wfact(col, idx, num, add, min)
  if type(num) ~= "number" or num < 2 or type(idx) ~= "number" or idx % 1 ~= 0
    or idx < 1 or idx > num then
    return nil
  end
  local out = {}
  for k, v in pairs(col) do out[k] = v end
  local seed, total = 1, 0
  for i = 1, num do
    local v = out[i]
    if type(v) ~= "number" or not (v > 0) then
      out[i] = seed
    else
      seed = math.min(seed, v)
    end
    total = total + out[i]
  end
  local lo = math.min(min, 1 / num)
  local share = math.max(lo, math.min(1 - lo * (num - 1), out[idx] / total + add))
  local rest = total - out[idx]
  for i = 1, num do
    out[i] = i == idx and share or out[i] / rest * (1 - share)
  end
  return out
end

return M
