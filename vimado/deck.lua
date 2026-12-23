-- vimado/deck.lua — the bar's minimap while the gutter hides (#767; the vimado
-- artifact's BarSpace card, 2A spine): the lines as a deck of cards, the
-- viewed one on top with its clients as pieces, the lines before it peeking
-- out on its left and those after on its right as numbered slivers, each a
-- step lower the farther it is. Pure: which lines show (a closed fold is its
-- first line, numbered by its range; the lines it hides are gone), their
-- boxes, the hit test and the repaint key. vimado/bardeck.lua draws it.
local minimap = require("vimado.minimap")
local linefold = require("vimado.linefold")

local M = {}

-- the deck's lines. tags = { { fold = id?, closed = bool?, urgent = bool?,
-- letter = string? }, ... } in line order (t.vimado_fold, t.vimado_fold_closed,
-- states.tag_urgent, the first mark letter among the line's clients); inks the
-- lines' resolved inks (liner.inks); view the viewed line's index; skin
-- manga | nahui -> { lines = { { index, last_index, label, fold?, ink?, last?,
-- urgent?, letter? }, ... }, view = the viewed entry's position }. A closed
-- fold is its first line (label its range, urgent / letter from any line in
-- it), its paragraph mark taken as the gutter's (minimap.fold_row); a viewed
-- line inside a closed fold is its fold's entry
function M.lines(tags, inks, view, skin)
  local rows = {}
  for i, t in ipairs(tags) do rows[i] = { fold = t.fold, closed = t.closed } end
  local marks = minimap.paragraph_marks(inks)
  local out, at = {}, nil
  local runs = {}
  for _, r in ipairs(linefold.runs(rows)) do
    if r.closed then runs[r.first] = r end
  end
  local i = 1
  while i <= #tags do
    local r = runs[i]
    local last = r and r.last or i
    local e = { index = i, last_index = last }
    if r then
      local fr = minimap.fold_row(skin, r.first, r.last, marks)
      e.label, e.fold, e.ink, e.last = fr.label, true, fr.para.ink, fr.para.last
    else
      e.label, e.ink, e.last = tostring(i), marks[i].ink, marks[i].last
    end
    for j = i, last do
      e.urgent = e.urgent or tags[j].urgent or nil
      e.letter = e.letter or tags[j].letter
    end
    out[#out + 1] = e
    if view and view >= i and view <= last then at = #out end
    i = last + 1
  end
  return { lines = out, view = at or 1 }
end

-- the cards' boxes in device px. deck = M.lines' result; t = {
--   x0, right   the deck's margins left and right
--   top, h      the viewed card's top, every card's height
--   drop        a sliver's step down per line away from the viewed card (rounded
--               to whole px per sliver)
--   num         { label = its width } (each label's text width), num_min the floor
--   inner       a card's border + padding before its number
--   sliver      a sliver's width past its number (number + this = the step's base)
--   pad         a sliver's extra width under its neighbour
--   mark        a marked sliver's extra step before the viewed card (its badge shows)
--   gap         number to pieces; piece, piece_gap; cells (the viewed line's
--               pieces), more (the +n cell's width, nil without one); tail
--               the viewed card's room after its last piece
--   overlap     how far the first later sliver tucks under the viewed card
--   para_gap    the gap between paragraphs (nahui), 0 for none }
-- -> { cards = { { line, x, y, w, h, num = { x, w }, top?, pieces?, more? }, ... }
-- in paint order (the viewed card last), width }. The spine of the card:
-- before the viewed one each sliver steps sliver - 2 (+ mark), after it
-- sliver + 2; a sliver is sliver + pad wide, so the next one covers its tail
function M.layout(deck, t)
  local ls, vi = deck.lines, deck.view
  local function num_w(l) return math.max(t.num_min, t.num[l.label] or 0) end
  local function gap_after(i) return (ls[i] and ls[i].last and t.para_gap) or 0 end
  local x, before, after = t.x0, {}, {}
  local view
  for i, l in ipairs(ls) do
    local nw = num_w(l)
    -- whole px: a half-px edge blurs into the bar
    local y = t.top + math.floor(math.abs(i - vi) * t.drop + 0.5)
    if i == vi then
      local n = t.cells or 0
      local px = x + t.inner + nw + t.gap
      local pieces = {}
      for k = 1, n do
        pieces[k] = { x = px + (k - 1) * (t.piece + t.piece_gap), y = y + (t.h - t.piece) / 2, w = t.piece, h = t.piece }
      end
      local more
      local w = t.inner + nw + t.gap + n * (t.piece + t.piece_gap) + t.tail
      if t.more then
        more = { x = px + n * (t.piece + t.piece_gap), y = y + (t.h - t.piece) / 2, w = t.more, h = t.piece }
        w = w + t.more + t.piece_gap
      end
      view = { line = i, x = x, y = y, w = w, h = t.h, top = true, num = { x = x + t.inner, w = nw },
        pieces = pieces, more = more }
      x = x + w - t.overlap
    else
      local sl = nw + t.sliver
      local c = { line = i, x = x, y = y, w = sl + t.pad, h = t.h, num = { x = x + t.inner, w = nw } }
      if i < vi then
        before[#before + 1] = c
        x = x + sl - 2 + (ls[i].letter and t.mark or 0)
      else
        after[#after + 1] = c
        x = x + sl + 2
      end
    end
    x = x + gap_after(i)
  end
  local cards = {}
  for _, c in ipairs(before) do cards[#cards + 1] = c end
  for k = #after, 1, -1 do cards[#cards + 1] = after[k] end
  cards[#cards + 1] = view
  -- the extent: the farthest card's right edge, then the margin
  local width = 0
  for _, c in ipairs(cards) do width = math.max(width, c.x + c.w) end
  return { cards = cards, width = width + t.right }
end

-- the deck's widest extent over every viewed line, the viewed card at
-- cells / more pieces (the most any line shows): a bar cell this wide keeps
-- its width across line switches, so a switch repaints the deck and never
-- relays out the bar. t as M.layout's
function M.extent(deck, t)
  local w = 0
  for v = 1, #deck.lines do
    w = math.max(w, M.layout({ lines = deck.lines, view = v }, t).width)
  end
  return w
end

-- the card under (x, y): the topmost (painted last) holding the point, or nil
function M.hit(plan, x, y)
  for k = #plan.cards, 1, -1 do
    local c = plan.cards[k]
    if x >= c.x and x < c.x + c.w and y >= c.y and y < c.y + c.h then return c end
  end
end

-- a mark badge's box on card c: its top-right corner inside c's border
-- (b = the border's width), w x h
function M.badge(c, b, w, h)
  return { x = c.x + c.w - b - w, y = c.y + b, w = w, h = h }
end

-- the deck as a string: equal keys draw the same deck with the same click
-- targets. row is the viewed line's (minimap.row), look what colours it
-- takes ({ accent, ... } as strings)
function M.key(deck, row, look)
  local parts = {}
  for i, l in ipairs(deck.lines) do
    parts[i] = table.concat({ l.index, l.last_index, l.label, l.fold and "z" or "", l.ink or "",
      l.last and "p" or "", l.urgent and "u" or "", l.letter or "" }, "\0")
  end
  return table.concat(parts, "\1") .. "\2" .. deck.view .. "\2" .. minimap.key(row) .. "\2"
    .. table.concat(look or {}, "\0")
end

-- the deck as words for the MCP widget tree: each line's label ("!" after
-- an urgent one's, "'a" after a marked one's), the viewed one's as
-- "[2: <its row as minimap.text>]"
function M.text(deck, row)
  local out = {}
  for i, l in ipairs(deck.lines) do
    local s = l.label .. (l.urgent and "!" or "") .. (l.letter and "'" .. l.letter or "")
    if i == deck.view then
      local cells = minimap.text(row)
      s = "[" .. s .. (cells ~= "" and ": " .. cells or "") .. "]"
    end
    out[i] = s
  end
  return table.concat(out, " ")
end

return M
