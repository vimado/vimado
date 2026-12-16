-- vimado/lineicons.lua — nahui's 24-grid line pictograms as draw ops (#322).
-- The shapes are the design's SVG (components/PropGlyphs: 1.75px stroke, round
-- caps and joins, no fill); parse() reads the path subset they use (M L H V Z,
-- absolute and relative, implicit lineto). Pure: vimado/lineicon.lua draws them.
local M = {}

-- 24-unit stroke width the design draws them with
M.STROKE = 1.75

-- id -> shapes: a path string, or { rect = { x, y, w, h, r } }
M.ICONS = {
  master     = { "M3 7l4 4 5-7 5 7 4-4-2 11H5Z", "M5 21h14" },
  floating   = { { rect = { 2, 4, 20, 16, 2 } }, { rect = { 12, 11, 7, 6, 0 } } },
  sticky     = { "M12 17v5", "M5 17h14l-2-5V4H7v8Z" },
  ontop      = { "M5 3h14", "M12 21V7", "m6 13 6-6 6 6" },
  maximized  = { "M15 3h6v6", "M9 21H3v-6", "M21 3l-7 7", "M3 21l7-7" },
  fullscreen = { "M3 8V3h5", "M16 3h5v5", "M21 16v5h-5", "M8 21H3v-5" },
  frozen     = { "M12 2v20", "M4.9 7l14.2 10", "M19.1 7 4.9 17", "m9 4 3 3 3-3", "m9 20 3-3 3 3" },
  marked     = { "M20 6 9 17l-5-5" },
  scratch    = { { rect = { 3, 3, 18, 18, 2 } }, "M3 9h18", "m9 14 3 3 3-3" },
  agent      = { "M8 3 4 7l4 4", "M4 7h16", "m16 21 4-4-4-4", "M20 17H4" },
  -- the toasts' glyphs (#479): a bell (no arcs in the subset), the AI spark, and the
  -- agent toast's marks (a started call reuses `marked`)
  notify     = { "M12 3v2", "M7 17v-6l2-4h6l2 4v6", "M4 17h16", "M10 20h4" },
  spark      = { "M12 3l2 6 6 3-6 3-2 6-2-6-6-3 6-3Z" },
  closed     = { "M6 6l12 12", "M18 6 6 18" },
  refused    = { "M12 4v10", "M12 19v1" },
}

local function tokens(d)
  local out = {}
  for cmd, args in d:gmatch("([MmLlHhVvZz])([^MmLlHhVvZz]*)") do
    local nums = {}
    for n in args:gmatch("-?%d*%.?%d+") do nums[#nums + 1] = tonumber(n) end
    out[#out + 1] = { cmd = cmd, nums = nums }
  end
  return out
end

-- parse(d) -> { { points = { {x, y}, ... }, closed = bool }, ... }, one per
-- subpath, absolute. Raises on a command outside the subset or a dangling number.
function M.parse(d)
  if d:find("[^MmLlHhVvZz%d%s%.,%-]") then
    error(("vimado.lineicons: unsupported path %q"):format(d), 2)
  end
  local subs, cur = {}, nil
  local x, y, sx, sy = 0, 0, 0, 0
  local function start()
    cur = { points = { { x, y } }, closed = false }
    subs[#subs + 1] = cur
    sx, sy = x, y
  end
  local function line()
    if not cur then start() else cur.points[#cur.points + 1] = { x, y } end
  end
  for _, t in ipairs(tokens(d)) do
    local c, n = t.cmd, t.nums
    local rel = c:lower() == c
    local C = c:upper()
    local step = (C == "M" or C == "L") and 2 or (C == "Z" and 0 or 1)
    if step > 0 and (#n == 0 or #n % step ~= 0) then
      error(("vimado.lineicons: bad arguments to %s in %q"):format(c, d), 2)
    end
    if C == "Z" then
      if cur then cur.closed = true end
      x, y, cur = sx, sy, nil
    elseif C == "M" or C == "L" then
      for i = 1, #n, 2 do
        x = rel and x + n[i] or n[i]
        y = rel and y + n[i + 1] or n[i + 1]
        -- pairs after a moveto are linetos (SVG implicit commands)
        if C == "M" and i == 1 then start() else line() end
      end
    elseif C == "H" then
      for i = 1, #n do x = rel and x + n[i] or n[i]; line() end
    else -- V
      for i = 1, #n do y = rel and y + n[i] or n[i]; line() end
    end
  end
  return subs
end

local cache = {}

-- ops(id) -> { { kind = "path", points, closed } | { kind = "rect", x, y, w, h, r } }
-- in 24-grid units, parsed once per id. Raises on an unknown id.
function M.ops(id)
  if cache[id] then return cache[id] end
  local shapes = M.ICONS[id]
  if not shapes then error(("vimado.lineicons: unknown icon %q"):format(tostring(id)), 2) end
  local out = {}
  for _, s in ipairs(shapes) do
    if type(s) == "table" then
      local r = s.rect
      out[#out + 1] = { kind = "rect", x = r[1], y = r[2], w = r[3], h = r[4], r = r[5] }
    else
      for _, sub in ipairs(M.parse(s)) do
        out[#out + 1] = { kind = "path", points = sub.points, closed = sub.closed }
      end
    end
  end
  cache[id] = out
  return out
end

return M
