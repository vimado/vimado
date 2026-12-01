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

-- how many cells a row takes on the bar (the +n cell counts)
function M.width_cells(row)
  return #row.cells + (row.more and 1 or 0)
end

-- the vertical bar's width in 96-dpi px for rows of at most k cells: left
-- pad 6, number 10, gap 2, then 13px cells 2px apart, right pad 5 (the card's
-- .wm-aux-line). The caller keeps it at least metrics.sidebar_width.
function M.width(k)
  return 6 + 10 + 2 + math.max(0, k) * 15 + 3
end

return M
