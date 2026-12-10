-- vimado/lines.lua — the rules of dynamic, unnamed lines (#223, #224, ADR 0015):
-- where a new line goes, what a line is called, how a line number moves when
-- lines come and go, and what mod+n reaches. Pure: vimado/liner.lua applies
-- them to tags.
--
-- A place is { line = index, insert = bool }: `insert` makes an empty line
-- at `index` (the lines from there on move down one), else `index` is an
-- existing line to use.
local M = {}

M.MAX = 20 -- max_lines' default (settings validates the knob)

-- line i exists and has no visible word (hidden and sticky ones don't count,
-- as in vimado/document.words; not required here: document requires rowsrc,
-- which requires this)
local function empty(doc, i)
  local line = doc.lines[i]
  if not line then return false end
  for _, w in ipairs(line.words or {}) do
    if not w.hidden and not w.sticky then return false end
  end
  return true
end

-- new line: stay on an empty cursor line, else go to the next line if it is
-- empty, else insert an empty line below. Doesn't pile up empties.
function M.new_line(doc, cur)
  if empty(doc, cur.line) then return { line = cur.line, insert = false } end
  if empty(doc, cur.line + 1) then return { line = cur.line + 1, insert = false } end
  return { line = cur.line + 1, insert = true }
end

-- o (dir 1) / O (-1): the line below / above the cursor's, reusing that
-- neighbour when it is already empty
function M.open(doc, cur, dir)
  local i = cur.line + (dir < 0 and -1 or 1)
  if empty(doc, i) then return { line = i, insert = false } end
  return { line = dir < 0 and cur.line or cur.line + 1, insert = true }
end

-- send to a new line: always a fresh one below (dir 1) / above (-1)
function M.send(cur, dir)
  return { line = dir < 0 and cur.line or cur.line + 1, insert = true }
end

-- whether a screen with `count` lines may get one more
function M.can_create(count, max)
  return count < (max or M.MAX)
end

-- mod+n / {n}G: the line a view of line n reaches (past the end: the last)
function M.view(n, count)
  return math.max(1, math.min(n, count))
end

-- mod+shift+n: line n, or a new line at the end past it
function M.move(n, count)
  if n <= count then return { line = math.max(1, n), insert = false } end
  return { line = count + 1, insert = true }
end

-- a line's title, without its number: the user's name, else the master's
-- class, else "" (an empty line is just its number)
function M.title(name, master_class)
  if name and name ~= "" then return name end
  return master_class or ""
end

-- a line's label where one is printed alone (palette, MCP): "2 firefox", "3"
function M.label(index, name, master_class)
  local t = M.title(name, master_class)
  return t == "" and tostring(index) or ("%d %s"):format(index, t)
end

-- the line that takes what line `at` of `count` leaves when it goes: the one
-- above, the second for the first; nil for a screen's last line (it stays)
function M.fallback(count, at)
  if count <= 1 then return nil end
  return at == 1 and 2 or at - 1
end

-- line number `line` after `delta` lines are inserted (> 0) or deleted (< 0)
-- at `at`: inserted lines push it down from `at` on; deleted ones (at ..
-- at - delta - 1) pull it up, and a line among them -> nil (vim drops the
-- marks of a deleted line)
function M.shift(line, at, delta)
  if delta >= 0 then return line >= at and line + delta or line end
  local last = at - delta - 1
  if line < at then return line end
  if line <= last then return nil end
  return line + delta
end

-- t i (#219): where line `cur` of `count` goes. how: "to" (line n), "down" /
-- "up" (n lines). Clamped to 1 .. count; nil when it stays put.
function M.move_target(cur, count, how, n)
  n = n or 1
  local to = how == "to" and n or how == "down" and cur + n or cur - n
  to = math.max(1, math.min(to, count))
  if to == cur then return nil end
  return to
end

-- line number `line` after line `from` moves to `to` (vim's :m): the moved
-- line goes with it, the ones between close up behind it
function M.reorder(line, from, to)
  if line == from then return to end
  if from < to and line > from and line <= to then return line - 1 end
  if to < from and line >= to and line < from then return line + 1 end
  return line
end

-- undo of a t i move: where line `at` goes back to, next to the neighbours
-- it had before the move. prev / next: their indices now (nil: no such
-- neighbour, or it went), from: its old index, count: lines now. Lines that
-- came or went meanwhile shift the neighbours, not the answer.
function M.move_back(at, prev, nxt, from, count)
  local to
  if prev then to = prev < at and prev + 1 or prev
  elseif nxt then to = nxt < at and nxt or nxt - 1
  else to = from end
  return math.max(1, math.min(to, count))
end

-- t e (#219): a line's words (vimado/document's, mod+j order) -> the groups an
-- explode makes, each a list of ids, in the order their first word comes.
-- by: "class", "name" (the client's title), "client" (one each). Hidden and
-- sticky words stay where they are. The first group stays on the line; the
-- others go to new lines below it, in order.
function M.explode(words, by)
  local groups, at = {}, {}
  for _, w in ipairs(words or {}) do
    if not w.hidden and not w.sticky then
      local key
      if by == "client" then key = {} else key = tostring(w[by] or "") end
      local g = at[key]
      if not g then
        g = {}
        at[key] = g
        groups[#groups + 1] = g
      end
      g[#g + 1] = w.id
    end
  end
  return groups
end

-- volatility: given the client count of each line, the empty lines to
-- delete, highest first (so indices stay valid while deleting); a screen
-- keeps its first line when every line is empty
function M.sweep(counts)
  local out, kept = {}, false
  for i = 1, #counts do if counts[i] > 0 then kept = true end end
  for i = #counts, 1, -1 do
    if counts[i] == 0 and (kept or i > 1) then out[#out + 1] = i end
  end
  return out
end

-- ── paragraphs (#229, ADR 0020) ─────────────────────────────────────────
-- A paragraph is a run of adjacent lines in the same ink. `inks` below is
-- each line's resolved ink name, in line order, without holes (a caller
-- resolves the stored nil = global_ink first). A change is { from, to, ink }:
-- lines from..to take ink.

-- the order a split picks a fresh ink in; black and white only by hand (t a)
M.INKS = { "red", "green", "yellow", "blue", "magenta", "cyan" }

-- a line's ink: its own, else the global one
function M.resolve(name, global) return name or global end

-- what a line keeps: nil for the global ink, so a live global_ink change
-- recolours those lines
function M.stored(name, global)
  if name == global then return nil end
  return name
end

-- the paragraph around line i -> first, last (nil past the document)
function M.paragraph(inks, i)
  if inks[i] == nil then return nil end
  local first, last = i, i
  while first > 1 and inks[first - 1] == inks[i] do first = first - 1 end
  while last < #inks and inks[last + 1] == inks[i] do last = last + 1 end
  return first, last
end

-- every paragraph, in order: { { first, last, ink }, ... }
function M.paragraphs(inks)
  local out, i = {}, 1
  while i <= #inks do
    local first, last = M.paragraph(inks, i)
    out[#out + 1] = { first = first, last = last, ink = inks[i] }
    i = last + 1
  end
  return out
end

-- an ink for lines first..last as a paragraph of their own: the first of
-- INKS the document doesn't use, else the first unlike both neighbours
function M.fresh_ink(inks, first, last)
  local used = {}
  for _, name in ipairs(inks) do used[name] = true end
  for _, name in ipairs(M.INKS) do
    if not used[name] then return name end
  end
  for _, name in ipairs(M.INKS) do
    if name ~= inks[first - 1] and name ~= inks[last + 1] then return name end
  end
end

-- t p: a paragraph starts at line i (the rest of its paragraph splits off in
-- a fresh ink); on a paragraph's first line, it joins the one above (its
-- lines take that ink), like adding / deleting vim's blank line. nil on the
-- document's first line or past its end.
function M.toggle(inks, i)
  local first, last = M.paragraph(inks, i)
  if not first or i == 1 then return nil end
  if i == first then return { from = i, to = last, ink = inks[i - 1] } end
  return { from = i, to = last, ink = M.fresh_ink(inks, i, last) }
end

-- t a{ink}: line i's paragraph takes ink `name` (a neighbour's ink merges
-- it with that neighbour); nil past the end or when it has that ink already
function M.recolor(inks, i, name)
  local first, last = M.paragraph(inks, i)
  if not first or inks[i] == name then return nil end
  return { from = first, to = last, ink = name }
end

-- the ink of a line inserted at index `at` (before the insert) that no one
-- chose one for: the line above's, else the one it pushes down's (it joins
-- their paragraph)
function M.insert_ink(inks, at)
  return inks[at - 1] or inks[at]
end

return M
