-- vimado/minimap.lua — the aux bar as the document's minimap (#226, ADR 0015):
-- one row per line, the line number then one cell per word (client) in mod+j
-- order, master first and marked, the cursor's cell lit. A row shows at most
-- CAP cells; a longer one shows CAP - 1 and a "+n" cell. Pure: vimado/sidebar.lua
-- draws it (design: the vimado artifact's AuxBar card, .wm-aux-line / .wm-aux-cell).
local M = {}

M.CAP = 3

-- the cell text for a class: its first character, lower case ("?" without one)
function M.initial(class)
  local c = type(class) == "string" and class:match("^[%z\1-\127\194-\244][\128-\191]*") or nil
  if not c or c == "" then return "?" end
  return c:lower()
end

-- words: { { id, class }, ... } (the line's visible clients, mod+j order);
-- cursor: the focused client's id or nil -> { cells = { { id, text, master,
-- cursor } }, more = n? (clients past the shown ones), more_cursor = bool }
function M.row(words, cursor, cap)
  cap = cap or M.CAP
  local shown = #words <= cap and #words or cap - 1
  local out = { cells = {} }
  for i = 1, shown do
    local w = words[i]
    out.cells[i] = { id = w.id, text = M.initial(w.class), master = i == 1, cursor = w.id == cursor }
  end
  if shown < #words then
    out.more = #words - shown
    for i = shown + 1, #words do
      if words[i].id == cursor then out.more_cursor = true end
    end
  end
  return out
end

-- a row as a string: equal keys draw the same cells with the same click
-- targets, so the sidebar leaves that row's widgets alone (#253)
function M.key(row)
  local parts = {}
  for i, c in ipairs(row.cells) do
    parts[i] = tostring(c.id) .. "\0" .. c.text .. (c.master and "\0m" or "\0") .. (c.cursor and "c" or "")
  end
  return table.concat(parts, "\1") .. "\2" .. (row.more or "") .. (row.more_cursor and "c" or "")
end

-- a row's cell boxes along x in device px, as the sidebar's one cells widget
-- draws them (#262): t = { cell (a cell's side), gap, more (the +n cell's
-- width) } -> { { x, w, more? }, ..., width = the drawn extent }
function M.rects(row, t)
  local out, x = {}, 0
  local function add(w, more)
    if #out > 0 then x = x + t.gap end
    out[#out + 1] = { x = x, w = w, more = more }
    x = x + w
  end
  for _ = 1, #row.cells do add(t.cell) end
  if row.more then add(t.more, true) end
  out.width = x
  return out
end

-- the index of the box in `rects` under x, or nil (a gap, outside)
function M.hit(rects, x)
  for i, r in ipairs(rects) do
    if x >= r.x and x < r.x + r.w then return i end
  end
end

-- a row's width in device px, summed from the same rounded terms the row is
-- drawn with (each px() rounds on its own: rounding the total once came out
-- 1-3px short at non-integer scales). t = { pad_l, num (the number's width:
-- 2 digits from line 10), gap (number to cells, always: 4.3's fixed layout
-- spaces every pair), cells = { width, ... } (a +n cell is wider),
-- cell_gap, pad_r, edge (the bar's ink edge) }
function M.width(t)
  local w = t.pad_l + t.num + t.gap + t.pad_r + (t.edge or 0)
  for i, cw in ipairs(t.cells) do w = w + cw + (i > 1 and t.cell_gap or 0) end
  return w
end

return M
