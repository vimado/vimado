-- vimado/document.lua — the desktop as a vim document (#189, ADR 0012): a screen
-- is a document, its tags are lines, the clients on a tag are its words.
-- Motions, searches, text objects and operator ranges over a snapshot;
-- vimado/modes runs them. Pure: no AwesomeWM requires (vimado/modes/cmd.lua
-- builds the snapshot).
--
-- doc    = { lines = { [tag index] = { words = { word, ... }, last = id?, selected = bool?,
--            name = string?, pinned = bool?, ink = string?, fold = id?, closed = bool? } } }
--          (fold: #231)
-- word   = { id, class, name, hidden?, sticky? } in mod+j order; `last` is the
--          line's last focused client. A client on several tags (a yank)
--          is a word on each of those lines, under the same id.
-- cursor = { line = tag index, word = id or nil }
--
-- Words: hidden ones (minimized, held in a register) and sticky ones (on
-- every line) are skipped, so a line holding only those counts as empty.
-- Off the words: a cursor whose word is nil or skipped (an empty line, a
-- sticky client focused) sits before the line's first word: l, w, e and f
-- go to the first word (or onward), h, b and F find nothing on the line.
--
-- Results: a motion returns the new cursor, or nil when it can't move at
-- all (the caller beeps; an operator aborts). Relative motions (j k h l w b
-- e { } f F * #) fail that way; absolute ones (G gg 0 $) always succeed and
-- return `cur` itself when already there. Counts: nil means 1; a count past
-- the end goes as far as it can; G and gg take theirs as a line number.
--
-- Where this differs from vim, on purpose (ADR 0012):
-- - a client is one character and one word, so e means "end of line, then
--   the next line's end" (vivid's end_of_tag); de is d$ on a line;
-- - iw = aw (no surrounding space); ic (same class on the line) is new and
--   takes no count;
-- - dw at a line's last word doesn't stop at the line end (vim's special case);
-- - a paragraph is a run of lines in one ink, not text between empty lines
--   (lines are volatile, ADR 0015; #229): { } land on its first / last line
--   and are linewise, ip = ap but for the ink an ap register keeps.
local linerules = require("vimado.lines")
local rowsrc = require("vimado.rowsrc")
local linefold = require("vimado.linefold")

local M = {}

-- the words a motion sees on line i
local function words(doc, i)
  local out = {}
  local line = doc.lines[i]
  for _, w in ipairs(line and line.words or {}) do
    if not w.hidden and not w.sticky then out[#out + 1] = w end
  end
  return out
end

-- the words a motion sees (hidden and sticky skipped), for vimado/placement
M.words = words

local function pos(list, id)
  if id == nil then return nil end
  for i, w in ipairs(list) do if w.id == id then return i end end
  return nil
end

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

local function at(line, w) return { line = line, word = w and w.id } end

-- the cursor's place on its line: its index, or 0 off the words
local function here(doc, cur)
  local list = words(doc, cur.line)
  return list, pos(list, cur.word) or 0
end

-- arriving on line i from elsewhere: its last focused word when visible,
-- else the first; on the cursor's own line nothing changes
local function arrive(doc, cur, i)
  if i == cur.line then return cur end
  local list = words(doc, i)
  local last = doc.lines[i] and doc.lines[i].last
  if pos(list, last) then return { line = i, word = last } end
  return at(i, list[1])
end

-- the next (dir 1) / previous (-1) non-empty line from i, or nil
local function next_line(doc, i, dir)
  i = i + dir
  while i >= 1 and i <= #doc.lines do
    if #words(doc, i) > 0 then return i end
    i = i + dir
  end
  return nil
end

-- ── motion functions: (doc, cur, n, arg) -> cursor or nil ────────────────

-- j / k: a closed fold is one line, its first (vimado/linefold, #231)
local function line_rel(dir)
  return function(doc, cur, n)
    if #doc.lines == 0 then return nil end
    local i = linefold.step(doc.lines, cur.line, dir * (n or 1))
    if i == cur.line then return nil end
    return arrive(doc, cur, i)
  end
end

local function line_abs(default)
  return function(doc, cur, n)
    if #doc.lines == 0 then return nil end
    return arrive(doc, cur, clamp(n or default(doc), 1, #doc.lines))
  end
end

-- each line's ink in order (false where the snapshot has none), for
-- vimado/lines' paragraph rules
local function inks(doc)
  local out = {}
  for i = 1, #doc.lines do out[i] = doc.lines[i].ink or false end
  return out
end

-- } / { (#229): a paragraph is a run of lines in one ink (lines are
-- volatile, so no empty line parts them). } goes to the last line of the
-- cursor's paragraph, from there the next one's last; { to its first line,
-- from there the previous one's first
local function paragraph(dir)
  return function(doc, cur, n)
    local list = inks(doc)
    if list[cur.line] == nil then return nil end
    local i = cur.line
    for _ = 1, n or 1 do
      local first, last = linerules.paragraph(list, i)
      local edge = dir > 0 and last or first
      if i ~= edge then
        i = edge
      elseif dir > 0 and last < #list then
        local _, l = linerules.paragraph(list, last + 1)
        i = l
      elseif dir < 0 and first > 1 then
        i = linerules.paragraph(list, first - 1)
      else
        break
      end
    end
    if i == cur.line then return nil end
    return arrive(doc, cur, i)
  end
end

-- h / l stop at the line's ends
local function within(dir)
  return function(doc, cur, n)
    local list, p = here(doc, cur)
    if #list == 0 then return nil end
    if dir < 0 and p <= 1 then return nil end
    if dir > 0 and p >= #list then return nil end
    return at(cur.line, list[clamp(p + dir * (n or 1), 1, #list)])
  end
end

local function line_end(first)
  return function(doc, cur)
    local list, p = here(doc, cur)
    if #list == 0 then return nil end
    local q = first and 1 or #list
    if p == q then return cur end
    return at(cur.line, list[q])
  end
end

-- repeat a one-step motion n times; nil when the first step fails
local function counted(step)
  return function(doc, cur, n)
    local out = step(doc, cur)
    if not out then return nil end
    for _ = 2, n or 1 do
      local nxt = step(doc, out)
      if not nxt then break end
      out = nxt
    end
    return out
  end
end

-- one w / b step: within the line, else the next / previous non-empty
-- line's first / last word
local function word_step(dir)
  return function(doc, cur)
    local list, p = here(doc, cur)
    if list[p + dir] and p + dir >= 1 then return at(cur.line, list[p + dir]) end
    local i = next_line(doc, cur.line, dir)
    if not i then return nil end
    local other = words(doc, i)
    return at(i, dir > 0 and other[1] or other[#other])
  end
end

local function end_step(doc, cur)
  local list, p = here(doc, cur)
  if #list > 0 and p ~= #list then return at(cur.line, list[#list]) end
  local i = next_line(doc, cur.line, 1)
  if not i then return nil end
  local other = words(doc, i)
  return at(i, other[#other])
end

local function initial(w) return (w.class or ""):sub(1, 1):lower() end

-- f{c} / F{c}: the n-th word after / before the cursor on its line whose
-- class starts with c (any case). The caller keeps { c, dir } for ; and ,
local function find(dir)
  return function(doc, cur, n, c)
    local list, p = here(doc, cur)
    c = tostring(c or ""):lower()
    local left, i = n or 1, p + dir
    while i >= 1 and list[i] do
      if initial(list[i]) == c then
        left = left - 1
        if left == 0 then return at(cur.line, list[i]) end
      end
      i = i + dir
    end
    return nil
  end
end

-- every visible word in document order, with its line
local function all_words(doc)
  local all = {}
  for i = 1, #doc.lines do
    for _, w in ipairs(words(doc, i)) do all[#all + 1] = { line = i, w = w } end
  end
  return all
end

-- the n-th word after (dir 1) / before (-1) the cursor matching pred(word),
-- in document order over every line, wrapping like vim's search; the
-- cursor's own word counts when the search comes back round to it. nil
-- without a cursor word or another match. For * / # and #193's / n N.
function M.search(doc, cur, pred, dir, n)
  local all, k = all_words(doc), nil
  for i, e in ipairs(all) do
    if e.line == cur.line and e.w.id == cur.word then k = i; break end
  end
  if not k then return nil end
  local hits = {}
  for i, e in ipairs(all) do if pred(e.w) then hits[#hits + 1] = i end end
  -- the cursor's place among the hits (between two when it doesn't match)
  local below = 0
  for _, i in ipairs(hits) do if i < k then below = below + 1 end end
  local self_hit = pred(all[k].w)
  if #hits == 0 or (#hits == 1 and self_hit) then return nil end
  local j
  if dir > 0 then
    j = (below + (self_hit and 1 or 0) + (n or 1) - 1) % #hits + 1
  else
    j = (below - (n or 1)) % #hits + 1
  end
  local e = all[hits[j]]
  return at(e.line, e.w)
end

local function same_class(dir)
  return function(doc, cur, n)
    local list, p = here(doc, cur)
    if p == 0 then return nil end
    local class = list[p].class
    return M.search(doc, cur, function(w) return w.class == class end, dir, n)
  end
end

-- n / N (#193): arg is the last / query; a client matches by class or name,
-- as the palette's window rows do (vimado/rowsrc.lua)
local function query_search(dir)
  return function(doc, cur, n, arg)
    if type(arg) ~= "string" or arg:match("^%s*$") then return nil end
    return M.search(doc, cur, function(w) return rowsrc.score(arg, w.class, w.name) ~= nil end, dir, n)
  end
end

-- name -> { fn(doc, cur, n, arg), kind, jump }: kind is how an operator
-- takes the motion (linewise, exclusive, inclusive, as in vim), jump
-- whether it goes on the jumplist. Callable: motions.j(doc, cur, n).
local function motion(fn, kind, jump)
  return setmetatable({ fn = fn, kind = kind, jump = jump or false },
    { __call = function(self, ...) return self.fn(...) end })
end

M.motions = {
  j = motion(line_rel(1), "linewise"),
  k = motion(line_rel(-1), "linewise"),
  G = motion(line_abs(function(doc) return #doc.lines end), "linewise", true),
  gg = motion(line_abs(function() return 1 end), "linewise", true),
  ["}"] = motion(paragraph(1), "linewise", true),
  ["{"] = motion(paragraph(-1), "linewise", true),
  h = motion(within(-1), "exclusive"),
  l = motion(within(1), "exclusive"),
  ["0"] = motion(line_end(true), "exclusive"),
  ["$"] = motion(line_end(false), "inclusive"),
  w = motion(counted(word_step(1)), "exclusive"),
  b = motion(counted(word_step(-1)), "exclusive"),
  e = motion(counted(end_step), "inclusive"),
  f = motion(find(1), "inclusive"),
  F = motion(find(-1), "exclusive"),
  ["*"] = motion(same_class(1), "exclusive", true),
  ["#"] = motion(same_class(-1), "exclusive", true),
  n = motion(query_search(1), "exclusive", true),
  N = motion(query_search(-1), "exclusive", true),
}

-- ── ranges ──────────────────────────────────────────────────────────────

-- unique ids, first seen first: a yanked client is on several lines
local function uniq(list)
  local out, seen = {}, {}
  for _, id in ipairs(list) do
    if not seen[id] then seen[id] = true; out[#out + 1] = id end
  end
  return out
end

local function span(a, b)
  local lines = {}
  for i = math.min(a, b), math.max(a, b) do lines[#lines + 1] = i end
  return lines
end

-- a cursor's place in document order: (line, index), 0 off the words
local function key(doc, cur)
  local _, p = here(doc, cur)
  return cur.line, p
end

local function before(l1, p1, l2, p2) return l1 < l2 or (l1 == l2 and p1 < p2) end

-- the range an operator takes from `from` to `to` (a motion's result) ->
-- { lines, words } like object(). linewise: whole lines; exclusive: the
-- words from the earlier cursor up to, not including, the later one;
-- inclusive: including it.
function M.range(doc, from, to, kind)
  if kind == "linewise" then
    local lines, take = span(from.line, to.line), {}
    for _, i in ipairs(lines) do
      for _, w in ipairs(words(doc, i)) do take[#take + 1] = w.id end
    end
    return { lines = lines, words = uniq(take) }
  end
  if kind ~= "exclusive" and kind ~= "inclusive" then
    error(("document: unknown range kind %s"):format(tostring(kind)), 2)
  end
  local la, pa = key(doc, from)
  local lb, pb = key(doc, to)
  if before(lb, pb, la, pa) then la, pa, lb, pb = lb, pb, la, pa end
  local take = {}
  for i = la, lb do
    for q, w in ipairs(words(doc, i)) do
      local after_start = not before(i, q, la, pa)
      local before_end = before(i, q, lb, pb) or (kind == "inclusive" and i == lb and q == pb)
      if after_start and before_end then take[#take + 1] = w.id end
    end
  end
  return { lines = span(la, lb), words = uniq(take) }
end

-- ── text objects ────────────────────────────────────────────────────────

-- name ("iw", "aw", "ip", "ap", "ic") -> { lines = { index, ... }, words = { id, ... } }
-- or nil when there is nothing to take.
-- iw / aw: n words from the cursor on its line (a count past the line's end
-- takes to the end). ic: the line's words of the cursor word's class.
-- ip / ap: n paragraphs from the cursor's (#229); ap's range is flagged
-- `paragraph`, so its register keeps the lines' inks and a put brings it back
-- as a paragraph of its own (vim's ap takes the blank line that parts it).
function M.object(doc, cur, name, n)
  n = n or 1
  if name == "iw" or name == "aw" or name == "ic" then
    local list, p = here(doc, cur)
    if p == 0 then return nil end
    local take = {}
    if name == "ic" then
      for _, w in ipairs(list) do if w.class == list[p].class then take[#take + 1] = w.id end end
    else
      for i = p, math.min(p + n - 1, #list) do take[#take + 1] = list[i].id end
    end
    return { lines = { cur.line }, words = take }
  end
  if name ~= "ip" and name ~= "ap" then
    error(("document: unknown text object %s"):format(tostring(name)), 2)
  end
  local list = inks(doc)
  local first, last = linerules.paragraph(list, cur.line)
  if not first then return nil end
  for _ = 2, n do
    if last >= #list then break end
    local _, l = linerules.paragraph(list, last + 1)
    last = l
  end
  local r = M.range(doc, { line = first }, { line = last }, "linewise")
  r.paragraph = name == "ap" or nil
  return r
end

return M
