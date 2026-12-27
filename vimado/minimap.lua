-- vimado/minimap.lua — the gutter as the document's minimap (#226, ADR 0015):
-- one row per line, the line number then one cell per word (client) in mod+j
-- order, master first and marked, the cursor's cell lit; a minimized client
-- is a hollow ghost cell at its place (#738), no word. The cells wrap to
-- ROWS rows of COLS (#325); a longer line shows all but one slot and a "+n"
-- cell in the last. Pure: vimado/sidebar.lua
-- draws it (design: the vimado design system's aux card, .wm-aux-line / .wm-aux-cell;
-- the cell is a shogi piece, #274: a 1-2 column label over the class initial).
local luacompat = require("vimado.luacompat")
local utf8, idiv = luacompat.utf8, luacompat.idiv
local lineedit = require("vimado.lineedit")
local lines = require("vimado.lines")
local linefold = require("vimado.linefold")

local M = {}

M.COLS = 3 -- cells a row (the minimap.cols knob)
M.ROWS = 2 -- rows a line (the minimap.rows knob)

-- the cell text for a class: its first character, lower case ("?" without one)
function M.initial(class)
  local c = type(class) == "string" and class:match("^[%z\1-\127\194-\244][\128-\191]*") or nil
  if not c or c == "" then return "?" end
  return c:lower()
end

-- a label as display columns (wide CJK 2, combining marks 0), nil if
-- it is not valid UTF-8 (settings caps a label at 2 columns, #275)
function M.columns(s)
  if not utf8.len(s) then return nil end
  local n = 0
  for _, cp in utf8.codes(s) do n = n + lineedit.width(cp) end
  return n
end

M.NAME_COLS = 3 -- display columns of a line's name under its number (#638)

-- the first `cols` display columns of s, no ellipsis (the hover tip has the
-- whole name): a wide character that would cross the cut is dropped, so
-- "漫画" cuts to "漫" and "music" to "mus"; nil if s is not valid UTF-8
function M.cut(s, cols)
  if not utf8.len(s) then return nil end
  local n = 0
  for pos, cp in utf8.codes(s) do
    n = n + lineedit.width(cp)
    if n > cols then return s:sub(1, pos - 1) end
  end
  return s
end

-- display columns a name may take (#704): NAME_COLS at the default 3 cells a
-- row, plus the columns that fit in the width a wider gutter gains,
-- extra_px = (cols - 3) * (cell + gap), col_px = one display column of the
-- name's font. A narrower gutter keeps NAME_COLS (the name widens the number
-- column anyway, #638)
function M.name_cols(extra_px, col_px)
  if extra_px <= 0 or col_px <= 0 then return M.NAME_COLS end
  return M.NAME_COLS + math.floor(extra_px / col_px)
end

-- the name drawn under a line's number (#638): the user's name (`t r`) cut to
-- `cols` display columns (default NAME_COLS, see name_cols) when the knob is
-- "named", else nil. A class title is no name.
function M.line_name(mode, name, cols)
  if mode ~= "named" or type(name) ~= "string" or name == "" then return nil end
  local cut = M.cut(name, cols or M.NAME_COLS)
  return cut ~= "" and cut or nil
end

-- the hover tip over a number (#638): one `lines.label` per line, one a row.
-- lines = { { label, title }, ... } (a closed fold has several); a line with
-- no title would only repeat its number, so it adds nothing. nil = no tip
function M.tip(lines_)
  local out = {}
  for _, l in ipairs(lines_) do
    if l.title ~= "" then out[#out + 1] = l.label end
  end
  return #out > 0 and table.concat(out, "\n") or nil
end

-- the number column's width: the widest of its terms (the number's 1.4ch
-- minimum, the widest number, a fold's range, the line's name)
function M.num_width(t)
  return math.max(t.min, t.digits, t.fold or 0, t.name or 0)
end

-- a user function's label as a cell takes it (#652): a non-empty string, cut
-- to 2 columns as settings caps a rule's; anything else is no label
function M.fn_label(v)
  if type(v) ~= "string" then return nil end
  local cut = M.cut(v, 2)
  return cut ~= "" and cut or nil
end

-- the label of the first rule matching a client, or nil (#275). rules:
-- { { class, name?, label } | fn, ... } (minimap.labels): class matches
-- exactly, case-insensitive; name is a Lua pattern on the title (settings
-- checks it). A function (#652) is fn(ctx) -> label | nil, ctx = { client };
-- nil (or a raise, which the caller's guard turns into nil) moves on to the
-- next rule, then the class initial. A `program` rule (#710) has no class:
-- vimado/termname.lua matches it against what runs in a terminal
function M.label(rules, class, name, ctx)
  local lc = type(class) == "string" and class:lower() or nil
  for _, r in ipairs(rules or {}) do
    if type(r) == "function" then
      local l = M.fn_label(r(ctx))
      if l then return l end
    elseif lc and r.class and r.class:lower() == lc and (r.name == nil or (name and name:find(r.name))) then
      return r.label
    end
  end
end

-- a cell's mark letter (#325, #652): marks (the minimap.marks knob) false
-- shows none; true vimado's own (`own`, the client's first letter or nil); a
-- function fn(ctx) -> letter | false | nil, ctx = { client, mark = own }: a
-- string's first character, false none, nil (or a raise) vimado's own
function M.letter(marks, ctx, own)
  if marks == false then return nil end
  if type(marks) == "function" then
    local v = marks(ctx)
    if v == false then return nil end
    if type(v) == "string" and v ~= "" then
      return v:match("^[%z\1-\127\194-\244][\128-\191]*") or own
    end
  end
  return own
end

-- the promotion a cell draws in (vimado/states.lua's order: agent > urgent > marked)
local function promotion(w)
  return w.agent and "agent" or w.urgent and "urgent" or w.marked and "marked" or nil
end

-- words: { { id, class, label?, letter?, agent?, urgent?, marked?, frozen?, docked?, inset?, ghost?, raised? },
-- ... } (the line's shown and minimized clients, mod+j order; ghost: a minimized one at
-- its place, #738: a hollow cell, never the cursor nor the master, which is
-- the first word that is no ghost; raised: a lifted one, vimado/layer.lifted,
-- #735: raised at its place, never a ghost); cursor: the focused
-- client's id or nil; cap: the slots (cols * rows); view: the ids on screen
-- of a scroll line with hidden words (vimado/edgetab.shown), else nil -> { cells
-- = { { id, text, label?, mark?, big, letter?, master, cursor, state?, frozen?, docked?, inset? (#712),
-- view?, ghost?, raised? } }, more = n? (clients past the shown ones), more_cursor = bool,
-- view = bool }. text is the label, else the class initial; mark the initial
-- under a label; big a one-column text (set larger, .is-big); letter the
-- client's mark letter (vimado/marks.lua); view (.is-view, #610) on screen, the
-- +n cell never
function M.row(words, cursor, cap, view)
  cap = cap or M.COLS * M.ROWS
  local shown = #words <= cap and #words or cap - 1
  local out = { cells = {}, view = view ~= nil or nil }
  local master
  for i = 1, #words do
    if not words[i].ghost then master = i; break end
  end
  for i = 1, shown do
    local w = words[i]
    local initial = M.initial(w.class)
    local text = w.label or initial
    local ghost = w.ghost or nil
    out.cells[i] = { id = w.id, text = text, label = w.label, mark = w.label and initial or nil,
      big = M.columns(text) == 1, letter = w.letter, master = i == master, cursor = not ghost and w.id == cursor,
      state = promotion(w), frozen = w.frozen or nil, docked = w.docked or nil, inset = w.inset or nil,
      view = view and view[w.id] or nil, ghost = ghost, raised = not ghost and w.raised or nil }
  end
  if shown < #words then
    out.more = #words - shown
    for i = shown + 1, #words do
      if words[i].id == cursor then out.more_cursor = true end
    end
  end
  return out
end

-- each line's paragraph marks (#361, ADR 0020; the artifact's Gutter card):
-- inks, the lines' resolved ink names in order -> { { ink?, last? }, ... }:
-- ink its paragraph's (manga's rail), last on a paragraph's last line but the
-- document's (the break rule / band). Empty while the document is one paragraph.
function M.paragraph_marks(inks)
  local paras, out = lines.paragraphs(inks), {}
  for i = 1, #inks do out[i] = {} end
  if #paras < 2 then return out end
  for n, p in ipairs(paras) do
    for i = p.first, p.last do out[i].ink = p.ink end
    if n < #paras then out[p.last].last = true end
  end
  return out
end

-- a closed fold's row (#371, #231; the artifact's Gutter card, .is-fold):
-- skin, the fold's first and last line, marks from paragraph_marks ->
-- { label, chevron, para }: manga numbers it 3›6, nahui ›3-6 (chevron set,
-- drawn in its own ink); its paragraph mark takes the first line's ink and the
-- last line's break, so a break inside the fold stays hidden, as its lines do.
function M.fold_row(skin, first, last, marks)
  local nahui = skin == "nahui"
  return {
    label = nahui and ("%d-%d"):format(first, last) or linefold.label(first, last),
    chevron = nahui and "›" or nil,
    para = { ink = (marks[first] or {}).ink, last = (marks[last] or {}).last },
  }
end

-- a row as a string: equal keys draw the same cells with the same click
-- targets, so the sidebar leaves that row's widgets alone (#253)
function M.key(row)
  local parts = {}
  for i, c in ipairs(row.cells) do
    parts[i] = table.concat({ tostring(c.id), c.text, c.mark or "", c.letter or "", c.state or "",
      (c.master and "m" or "") .. (c.cursor and "c" or "") .. (c.frozen and "f" or "") .. (c.docked and "d" or "") .. (c.view and "v" or "") .. (c.inset and "i" or "") .. (c.ghost and "g" or "") .. (c.raised and "r" or "") }, "\0")
  end
  return table.concat(parts, "\1") .. "\2" .. (row.more or "") .. (row.more_cursor and "c" or "") .. (row.view and "v" or "")
end

-- a whole line's key (#527): its row and its look = { label, num_w, fg, fill?,
-- stripe?, accent, last?, fold?, name?, tip? } (name: #638). The accent only inks the cursor's cell (or
-- the +n holding it); a line without it draws the same under any accent, so a
-- new ink leaves it alone (fill and stripe already carry their own colour)
function M.line_key(row, look)
  local lit = row.more_cursor
  for _, c in ipairs(row.cells) do lit = lit or c.cursor end
  return table.concat({ M.key(row), look.label, look.num_w, look.fg, look.fill or "", look.stripe or "",
    lit and look.accent or "", look.last and "p" or "", look.fold and "z" or "", look.name or "", look.tip or "" }, "\1")
end

-- a row as words for the MCP widget tree: "HA/f" (label/mark), "k" (an
-- initial), "'a" after a marked one's (its letter), "*" after the cursor's,
-- "_" after one on screen in a scroll line with hidden words (#610), "~"
-- before a ghost's (#738), "^" before a raised one's (#735), "+n" last. Labels and initials only: titles are
-- private (#275)
function M.text(row)
  local out = {}
  for i, c in ipairs(row.cells) do
    out[i] = (c.ghost and "~" or "") .. (c.raised and "^" or "") .. (c.mark and c.text .. "/" .. c.mark or c.text) .. (c.letter and "'" .. c.letter or "")
      .. (c.cursor and "*" or "") .. (c.view and "_" or "")
  end
  if row.more then out[#out + 1] = "+" .. row.more .. (row.more_cursor and "*" or "") end
  return table.concat(out, " ")
end

-- a row's cell boxes in device px, as the sidebar's one cells widget draws
-- them (#262): COLS a row, then the next row a gap below (#325). t = { cell
-- (a cell's side), gap, more (the +n cell's width), cols? } -> { { x, y, w,
-- h, more? }, ..., width, height = the drawn extent }
function M.rects(row, t)
  local cols = t.cols or M.COLS
  local out = { width = 0, height = 0 }
  local function add(w, more)
    local i = #out
    local x, y = (i % cols) * (t.cell + t.gap), idiv(i, cols) * (t.cell + t.gap)
    out[i + 1] = { x = x, y = y, w = w, h = t.cell, more = more }
    out.width, out.height = math.max(out.width, x + w), y + t.cell
  end
  for _ = 1, #row.cells do add(t.cell) end
  if row.more then add(t.more, true) end
  return out
end

-- a raised cell's lift (#735; the Layers card's lift, scaled to a piece),
-- 96-dpi px: manga a solid offset in the cell's ink, nahui a hairline echo,
-- a 1px outline in the cell's ink on aux-bg (the card's border-strong all
-- but vanished at a piece's size and the cells' alpha). fg: a palette.role
-- key, nil the cell's ink; bg likewise
function M.raise(skin)
  if skin == "nahui" then return { kind = "echo", off = 2, line = 1, bg = "aux_bg" } end
  return { kind = "solid", off = 2 }
end

-- a raised cell's piece and its offset copy in cell box r ({ x, y, w }),
-- off device px: both off smaller, the copy off right and down, so the lift
-- stays inside the box as the on-screen lift stays inside the client's frame
-- (no wider row, no relayout) -> { piece = { x, y, w }, copy = { x, y, w } }
function M.raised(r, off)
  local w = r.w - off
  return { piece = { x = r.x, y = r.y, w = w }, copy = { x = r.x + off, y = r.y + off, w = w } }
end

-- the index of the box in `rects` under (x, y), or nil (a gap, outside)
function M.hit(rects, x, y)
  for i, r in ipairs(rects) do
    if x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h then return i end
  end
end

-- a mark letter's badge on cell box r (#705): a solid box at least min_w wide
-- (wider for a wide glyph: text_w plus pad each side), h tall, its top-right
-- corner dx right of and dy over the cell's; kept inside the widget's width w
-- and its top, as 4.3 clips a widget to its box. All device px -> { x, y, w, h }
function M.badge(r, t)
  local bw = math.max(t.min_w, t.text_w + 2 * t.pad)
  local x = math.max(math.min(r.x + r.w + t.dx, t.w) - bw, 0)
  return { x = x, y = math.max(r.y - t.dy, 0), w = bw, h = t.h }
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

-- ── the pin board (#734, epic #731) ──────────────────────────────────────
-- Sticky clients are off every line's words (vimado/document skips them: on
-- every line, they would break counts and motions), so they get one row of
-- their own at the top of the minimap, the same on every line: the pin board.
-- Its header is a dog-ear where a line's number sits, its cells pieces with a
-- dog-ear in the corner (the artifact's Layers card: pin = dog-ear).

-- is c (sticky, hidden, vimado_scratch) on the board? A cut client (hidden) is
-- in a register; a scratchpad (#287) has its own key
function M.on_board(c)
  return (c.sticky and not (c.hidden or c.vimado_scratch)) and true or false
end

-- the board's row: words as M.row takes them (the board's clients, mod+j
-- order; a minimized one a ghost) -> M.row's row, board = true, no master
-- (a board has no layout); nil when there are none: no row
function M.board(words, cursor, cap)
  if #words == 0 then return nil end
  local row = M.row(words, cursor, cap)
  row.board = true
  for _, c in ipairs(row.cells) do c.master = false end
  return row
end

-- the board's key: equal keys draw the same (look = { fg, accent, pin =
-- the dog-ears' colour }). A line switch changes neither the sticky set nor,
-- unless the cursor cell is lit or the pins take the accent, the look
function M.board_key(row, look)
  local lit = row.more_cursor
  for _, c in ipairs(row.cells) do lit = lit or c.cursor end
  return table.concat({ M.key(row), look.fg, lit and look.accent or "", look.pin }, "\1")
end

-- a dog-ear of side d with its corner at the top-right of the box at (x, y)
-- of width w (layer.lua's pin, in the gutter): { cut = the corner's triangle
-- (a cell's dog-ear, in the pin ink), flap = the fold turned down (the
-- header's) }, flat point lists
function M.dogear(x, y, w, d)
  local r = x + w
  return { cut = { r - d, y, r, y, r, y + d }, flap = { r - d, y, r, y + d, r - d, y + d } }
end

-- the line a board cell is dropped on: entries = wibox:find_widgets(x, y)
-- (outermost first) -> the first entry's widget.vimado_line (a minimap row
-- carries its tag), or nil (dropped elsewhere)
function M.drop_line(entries)
  for _, e in ipairs(entries or {}) do
    local t = e.widget and rawget(e.widget, "vimado_line")
    if t then return t end
  end
end

return M
