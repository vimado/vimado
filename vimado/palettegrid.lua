-- vimado/palettegrid.lua — a pick list's ranked rows as a grid of cells (#510):
-- the `palette.view` knob, the cell size per density, columns and the card's
-- width, the grid's lines, moves by cell and the cell under a pointer.
-- Pure; vimado/cmdpalette.lua paints the cells. The rows keep rowsrc.rank's
-- order: the grid lays them out row-major.
local M = {}

-- the sources a pick list names (cmdpalette.open's opts.source)
M.SOURCES = { launcher = true, dmenu = true, media = true }
M.VIEWS = { list = true, grid = true }
-- the Launcher card's cell: 96-dpi px per density (the design's table)
M.CELL = {
  normal = { w = 128, h = 88, gap = 4 },
  touch  = { w = 160, h = 112, gap = 6 },
  tv     = { w = 200, h = 136, gap = 8 },
}
M.MAX_COLS = 8

local function sorted(t)
  local out = {}
  for k in pairs(t) do out[#out + 1] = k end
  table.sort(out)
  return table.concat(out, ", ")
end

-- the knob: "list" | "grid", or { <source> = "list" | "grid" } -> nil | error
function M.check(v)
  if type(v) == "string" then
    if M.VIEWS[v] then return nil end
    return ("'palette.view' must be one of: %s, or a table by source"):format(sorted(M.VIEWS))
  end
  if type(v) ~= "table" then return "'palette.view' must be a string or a table" end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = tostring(k) end
  table.sort(keys)
  for _, k in ipairs(keys) do
    if not M.SOURCES[k] then
      return ("unknown key 'palette.view.%s' (one of: %s)"):format(k, sorted(M.SOURCES))
    end
    if not M.VIEWS[v[k]] then
      return ("'palette.view.%s' must be one of: %s"):format(k, sorted(M.VIEWS))
    end
  end
end

-- whether a pick list from `source` opens as a grid
function M.grid(knob, source)
  if type(knob) == "string" then return source ~= nil and knob == "grid" end
  return source ~= nil and type(knob) == "table" and knob[source] == "grid"
end

-- the cell for a density, scaled by px (a 96-dpi px -> px function)
function M.cell(density, px)
  local c = M.CELL[density] or M.CELL.normal
  return { w = px(c.w), h = px(c.h), gap = px(c.gap) }
end

-- how many cells of `c` fit across `width`, at least one
function M.columns(width, c)
  return math.max(1, math.floor((width + c.gap) / (c.w + c.gap)))
end

-- the width of `cols` cells and their gaps
function M.span(cols, c) return cols * c.w + (cols - 1) * c.gap end

-- the card's inner width: as many columns as `avail` holds (pad each side),
-- at most MAX_COLS, never narrower than the list's `min_w` (within avail)
function M.card_width(avail, min_w, pad, c)
  local cols = math.min(M.MAX_COLS, M.columns(avail - 2 * pad, c))
  return math.max(math.min(min_w, avail), 2 * pad + M.span(cols, c))
end

-- the columns across an inner width and the first cell's x: the grid centred
function M.fit(inner, pad, c)
  local cols = math.min(M.MAX_COLS, M.columns(inner - 2 * pad, c))
  return cols, math.floor((inner - M.span(cols, c)) / 2)
end

-- groups ({ title, note?, items }) -> lines, the selection's line, cell count.
-- A line is { sep = true }, { group = g } or { cells = { { it, index } ... } }
-- with up to `cols` cells (index counts cells across the groups, as the
-- selection does); every group starts a new grid row.
function M.lines(groups, sel, cols)
  local lines, sel_line, n = {}, 1, 0
  for gi, g in ipairs(groups) do
    if gi > 1 then lines[#lines + 1] = { sep = true } end
    lines[#lines + 1] = { group = g }
    local row
    for _, it in ipairs(g.items) do
      if not row or #row.cells == cols then
        row = { cells = {} }
        lines[#lines + 1] = row
      end
      n = n + 1
      row.cells[#row.cells + 1] = { it = it, index = n }
      if n == sel then sel_line = #lines end
    end
  end
  return lines, sel_line, n
end

-- the selection after a move by cell: left / right step in rank order (and
-- wrap across rows), up / down keep the column, clamped to a shorter row;
-- at an edge it stays
function M.move(lines, sel, dir)
  local at, rows = nil, {}
  for _, l in ipairs(lines) do
    if l.cells then
      rows[#rows + 1] = l
      for c, cell in ipairs(l.cells) do
        if cell.index == sel then at = { row = #rows, col = c } end
      end
    end
  end
  if not at then return sel end
  local last = rows[#rows].cells[#rows[#rows].cells].index
  if dir == "left" then return math.max(1, sel - 1) end
  if dir == "right" then return math.min(last, sel + 1) end
  local to = rows[at.row + (dir == "up" and -1 or 1)]
  if not to then return sel end
  return to.cells[math.min(at.col, #to.cells)].index
end

-- the cell under x in a placed grid row (vimado.palettebody.place's { line, y, h }),
-- whose cells start at x0: nil in a gap or past the last cell
function M.hit_x(placed, x, x0, c)
  local cells = placed and placed.line.cells
  if not cells then return nil end
  local dx = x - x0
  if dx < 0 then return nil end
  local col = math.floor(dx / (c.w + c.gap)) + 1
  if dx - (col - 1) * (c.w + c.gap) >= c.w then return nil end
  return cells[col]
end

-- a cell's x in its row
function M.cell_x(col, x0, c) return x0 + (col - 1) * (c.w + c.gap) end

return M
