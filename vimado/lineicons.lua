-- vimado/lineicons.lua — nahui's 24-grid line pictograms as draw ops (#322).
-- The shapes are the design's SVG (components/PropGlyphs: 1.75px stroke, round
-- caps and joins, no fill); parse() reads the path subset they use (M L H V Z,
-- absolute and relative, implicit lineto). Several shapes are Lucide's (ISC, docs/CREDITS.md).
-- Pure: vimado/lineicon.lua draws them.
local M = {}

-- 24-unit stroke width the design draws them with
M.STROKE = 1.75

-- id -> shapes: a path string, { rect = { x, y, w, h, r } } or
-- { ellipse = { cx, cy, rx, ry? } } (ry defaults to rx; the paths have no arcs)
M.ICONS = {
  master     = { "M3 7l4 4 5-7 5 7 4-4-2 11H5Z", "M5 21h14" },
  floating   = { { rect = { 2, 4, 20, 16, 2 } }, { rect = { 12, 11, 7, 6, 0 } } },
  docked     = { { rect = { 3, 3, 18, 18, 2 } }, "M9 3v18" },
  sticky     = { "M12 17v5", "M5 17h14l-2-5V4H7v8Z" },
  ontop      = { "M5 3h14", "M12 21V7", "m6 13 6-6 6 6" },
  maximized  = { "M15 3h6v6", "M9 21H3v-6", "M21 3l-7 7", "M3 21l7-7" },
  fullscreen = { "M3 8V3h5", "M16 3h5v5", "M21 16v5h-5", "M8 21H3v-5" },
  frozen     = { "M12 2v20", "M4.9 7l14.2 10", "M19.1 7 4.9 17", "m9 4 3 3 3-3", "m9 20 3-3 3 3" },
  marked     = { "M20 6 9 17l-5-5" },
  scratch    = { { rect = { 3, 3, 18, 18, 2 } }, "M3 9h18", "m9 14 3 3 3-3" },
  -- the launcher mark, ビ (#848, design FullGutter 6): the body's two strokes
  -- and the two ticks; manga draws the same shape heavy (drawgeom.MARK_BODY)
  launcher   = { "M4.15 6.3V19.42H17.7", "M4.15 12.88H12.6", "M13.9 3.1L15.3 7.8", "M18.8 3.1L20.2 7.8" },
  agent      = { "M8 3 4 7l4 4", "M4 7h16", "m16 21 4-4-4-4", "M20 17H4" },

  -- the app pictograms (design assets/Icons, 32 grid scaled to 24; #487): the
  -- file's accent stroke is the one colour here, so a row paints one ink
  terminal   = { { rect = { 2, 4, 20, 17, 2 } }, "M2 7.5h20", "m6 11.5 3 2.5-3 2.5", "M11 17h5" },
  browser    = { { ellipse = { 12, 12, 9 } }, "M3 12h18", { ellipse = { 12, 12, 4, 9 } } },
  files      = { "M3 7h6l2 2h10v10H3Z", "M7 14h10" },
  editor     = { "M5 2.5h9l5 5V21H5Z", "M14 2.5v5h5", "M8 12h4", "M8 15h8", "M8 18h6" },
  mail       = { { rect = { 2, 6, 20, 14, 2 } }, "m2 8 10 7 10-7" },
  monitor    = { { rect = { 2, 4, 20, 13, 2 } }, "M9 20h6", "M12 17v3", "m5 12 2-3 2 4.5 2-2.5 3 1" },
  music      = { { rect = { 2, 5, 20, 14, 2 } }, { ellipse = { 9, 12, 4 } }, "M15 9h5", "M15 12h4", "M15 15h5" },
  notes      = { { rect = { 4, 2, 16, 20, 2 } }, "M8 6h8", "M8 9h6", "M8 12h8", "M8 15h6", "M8 18h4" },
  settings   = { { ellipse = { 12, 12, 7 } }, { ellipse = { 12, 12, 2.5 } }, "M12 3v2", "M12 19v2", "M3 12h2", "M19 12h2" },
  ["ai-chat"]    = { "M3 4h18v12H8l-5 4Z", "M12 7v5", "M9.5 9.5h5" },
  ["ai-context"] = { { ellipse = { 12, 12, 3 } }, { ellipse = { 4.5, 7, 2 } }, { ellipse = { 19.5, 7, 2 } },
                     { ellipse = { 4.5, 17, 2 } }, { ellipse = { 19.5, 17, 2 } },
                     "M6.2 8l3.8 2.5", "M17.8 8 14 10.5", "M6.2 16l3.8-2.5", "M17.8 16 14 13.5" },
  ["ai-layout"]  = { { rect = { 2, 2, 20, 20, 2 } }, { rect = { 4.5, 4.5, 9, 15, 1 } },
                     { rect = { 15.5, 4.5, 4, 6.5, 1 } }, { rect = { 15.5, 13, 4, 6.5, 1 } } },
  ["ai-prompt"]  = { { rect = { 2, 9, 20, 8, 2 } }, "M6 13h7", "M19 2v5", "M16.5 4.5h5" },
  ["ai-tags"]    = { "M3 3h8l10 10-8 8L3 11Z", "M7.5 7.5h1", "M18 2v4", "M16 4h4" },

  -- menu and pick-list glyphs: the manga set's text glyphs as lines
  close      = { "M6 6l12 12", "M18 6 6 18" },
  restart    = { { ellipse = { 12, 12, 8 } }, "M16 3l3 4-5 1" },
  power      = { { ellipse = { 12, 13, 8 } }, "M12 2v10" },
  palette    = { "m6 7 5 5-5 5", "M13 18h6" },
  layout     = { { rect = { 3, 3, 18, 18, 2 } }, "M12 3v18", "M12 12h9" },
  line       = { "M9 3 7 21", "M17 3l-2 18", "M4 9h17", "M3 15h17" },
  client     = { { rect = { 3, 4, 18, 16, 2 } }, "M3 8h18" },
  app        = { { rect = { 4, 4, 16, 16, 3 } }, "M9 12h6" },
  mode       = { "m9 6 6 6-6 6" },
  plus       = { "M12 5v14", "M5 12h14" },
  daynight   = { { ellipse = { 12, 12, 9 } }, "M12 3v18" },
  -- the bar's on-screen keyboard button (#464): a keyboard, two rows of keys and a space bar
  keyboard   = { { rect = { 2, 5, 20, 14, 2 } }, "M5.5 9h1", "M9.5 9h1", "M13.5 9h1", "M17.5 9h1",
                 "M5.5 12.5h1", "M9.5 12.5h1", "M13.5 12.5h1", "M17.5 12.5h1", "M8 16h8" },

  -- EmptyState's inbox tray (components/EmptyState/preview.html). The design's
  -- two arcs are flattened here: the parser has no arc command (r=2 corners)
  empty      = { "M22 12h-6l-2 3h-4l-2-3H2",
                 "M5.45 5.11 2 12v6l.27 1 .73.73 1 .27h16l1-.27.73-.73.27-1v-6l-3.45-6.89L16.76 4H7.24Z" },

  -- the toasts' glyphs (#479): a bell (no arcs in the subset), the AI spark, and the
  -- agent toast's marks (a started call reuses `marked`)
  notify     = { "M12 3v2", "M7 17v-6l2-4h6l2 4v6", "M4 17h16", "M10 20h4" },
  spark      = { "M12 3l2 6 6 3-6 3-2 6-2-6-6-3 6-3Z" },
  closed     = { "M6 6l12 12", "M18 6 6 18" },

  -- the bar's window controls (#517, design Bar `wm-task-ctls`; the dash #701): a dash, a square, an ×
  ctl_minimize = { "M6 17h12" },
  ctl_maximize = { { rect = { 5, 5, 14, 14, 1 } } },
  ctl_close    = { "M7 7l10 10", "M17 7 7 17" },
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

-- ops(id) -> { { kind = "path", points, closed } | { kind = "rect", x, y, w, h, r }
-- | { kind = "ellipse", cx, cy, rx, ry } }
-- in 24-grid units, parsed once per id. Raises on an unknown id.
function M.ops(id)
  if cache[id] then return cache[id] end
  local shapes = M.ICONS[id]
  if not shapes then error(("vimado.lineicons: unknown icon %q"):format(tostring(id)), 2) end
  local out = {}
  for _, s in ipairs(shapes) do
    if type(s) == "table" then
      local r, e = s.rect, s.ellipse
      if r then
        out[#out + 1] = { kind = "rect", x = r[1], y = r[2], w = r[3], h = r[4], r = r[5] }
      else
        out[#out + 1] = { kind = "ellipse", cx = e[1], cy = e[2], rx = e[3], ry = e[4] or e[3] }
      end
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
