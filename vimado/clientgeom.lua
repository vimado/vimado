-- vimado/clientgeom.lua — geometry steps of client mode (#161, after vivid's
-- modes/client.moon): move a floating client, resize it. Pure: no AwesomeWM
-- requires; vimado/clientmode.lua applies the result. Steps are pixels the
-- caller scales (palette.px).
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

return M
