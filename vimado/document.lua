-- vimado/document.lua — the desktop as a vim document (#189, ADR 0012): a screen
-- is a document, its tags are lines, the clients on a tag are its words.
-- Motions and text objects over a snapshot; vimado/modes runs them. Pure: no
-- AwesomeWM requires (vimado/modes/cmd.lua builds the snapshot).
--
-- doc    = { lines = { [tag index] = { words = { word, ... }, last = id? } } }
-- word   = { id, class, name, hidden?, sticky? } in mod+j order; `last` is
--          the line's last focused client
-- cursor = { line = tag index, word = id or nil (an empty line) }
--
-- Hidden words (minimized, held in a register) and sticky ones (on every
-- line) are skipped. A motion returns the new cursor, or the same one when it
-- can't move. Counts: nil means 1; G and gg take theirs as a line number.
local M = {}

-- the words a motion sees on line i
local function words(doc, i)
  local out = {}
  for _, w in ipairs(doc.lines[i] and doc.lines[i].words or {}) do
    if not w.hidden and not w.sticky then out[#out + 1] = w end
  end
  return out
end

local function pos(list, id)
  for i, w in ipairs(list) do if w.id == id then return i end end
  return nil
end

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

local function at(line, w) return { line = line, word = w and w.id } end

-- arriving on line i: its last focused word when visible, else the first
local function arrive(doc, i)
  local list = words(doc, i)
  local last = doc.lines[i].last
  if last and pos(list, last) then return { line = i, word = last } end
  return at(i, list[1])
end

-- ── lines ───────────────────────────────────────────────────────────────

local function line_to(doc, i) return arrive(doc, clamp(i, 1, #doc.lines)) end

M.motions = {}

function M.motions.j(doc, cur, n) return line_to(doc, cur.line + (n or 1)) end
function M.motions.k(doc, cur, n) return line_to(doc, cur.line - (n or 1)) end
-- vim's 5G / 5gg: line 5; alone, the last / the first line
function M.motions.G(doc, _, n) return line_to(doc, n or #doc.lines) end
function M.motions.gg(doc, _, n) return line_to(doc, n or 1) end

-- { / }: the n-th empty line back / forward; none left: the first / last line
local function paragraph(doc, cur, n, dir)
  local i = cur.line
  for _ = 1, n or 1 do
    local j = i + dir
    while j >= 1 and j <= #doc.lines and #words(doc, j) > 0 do j = j + dir end
    i = clamp(j, 1, #doc.lines)
  end
  return arrive(doc, i)
end

M.motions["{"] = function(doc, cur, n) return paragraph(doc, cur, n, -1) end
M.motions["}"] = function(doc, cur, n) return paragraph(doc, cur, n, 1) end

-- ── within a line ───────────────────────────────────────────────────────

-- the cursor's place on its line; nil off the words (empty line, sticky)
local function here(doc, cur)
  local list = words(doc, cur.line)
  return list, cur.word and pos(list, cur.word)
end

-- h / l stop at the line's ends, like vim
function M.motions.h(doc, cur, n)
  local list, p = here(doc, cur)
  if #list == 0 then return cur end
  return at(cur.line, list[clamp((p or 1) - (n or 1), 1, #list)])
end

function M.motions.l(doc, cur, n)
  local list, p = here(doc, cur)
  if #list == 0 then return cur end
  return at(cur.line, list[clamp((p or 0) + (n or 1), 1, #list)])
end

M.motions["0"] = function(doc, cur)
  local list = words(doc, cur.line)
  return #list > 0 and at(cur.line, list[1]) or cur
end

M.motions["$"] = function(doc, cur)
  local list = words(doc, cur.line)
  return #list > 0 and at(cur.line, list[#list]) or cur
end

-- ── across lines ────────────────────────────────────────────────────────

-- the next (dir 1) / previous (-1) non-empty line from i, or nil
local function next_line(doc, i, dir)
  i = i + dir
  while i >= 1 and i <= #doc.lines do
    if #words(doc, i) > 0 then return i end
    i = i + dir
  end
  return nil
end

-- one w / b step: within the line, else onto the next / previous non-empty
-- line's first / last word; at the document's end it stays
local function word_step(doc, cur, dir)
  local list, p = here(doc, cur)
  local q = (p or (dir > 0 and 0 or #list + 1)) + dir
  if list[q] then return at(cur.line, list[q]) end
  local i = next_line(doc, cur.line, dir)
  if not i then return cur end
  local other = words(doc, i)
  return at(i, dir > 0 and other[1] or other[#other])
end

local function repeat_step(step)
  return function(doc, cur, n)
    for _ = 1, n or 1 do cur = step(doc, cur) end
    return cur
  end
end

M.motions.w = repeat_step(function(doc, cur) return word_step(doc, cur, 1) end)
M.motions.b = repeat_step(function(doc, cur) return word_step(doc, cur, -1) end)
-- e: the line's last word; from there, the next non-empty line's last (vivid's end_of_tag)
M.motions.e = repeat_step(function(doc, cur)
  local list, p = here(doc, cur)
  if #list > 0 and p ~= #list then return at(cur.line, list[#list]) end
  local i = next_line(doc, cur.line, 1)
  if not i then return cur end
  local other = words(doc, i)
  return at(i, other[#other])
end)

-- ── find by class ───────────────────────────────────────────────────────

local function initial(w) return (w.class or ""):sub(1, 1):lower() end

-- f{c} (dir 1) / F{c} (dir -1): the n-th word after / before the cursor on
-- its line whose class starts with c (any case). ; and , replay the last
-- find with the same / the opposite dir.
function M.find(doc, cur, c, dir, n)
  local list, p = here(doc, cur)
  c = c:lower()
  local left = n or 1
  local i = (p or (dir > 0 and 0 or #list + 1)) + dir
  while list[i] do
    if initial(list[i]) == c then
      left = left - 1
      if left == 0 then return at(cur.line, list[i]) end
    end
    i = i + dir
  end
  return cur
end

-- * (dir 1) / # (-1): the n-th word of the cursor word's class, in document
-- order over every line, wrapping around like vim's search
function M.same_class(doc, cur, dir, n)
  local all = {}
  for i = 1, #doc.lines do
    for _, w in ipairs(words(doc, i)) do all[#all + 1] = { line = i, w = w } end
  end
  local k
  for i, e in ipairs(all) do if e.w.id == cur.word then k = i end end
  if not k then return cur end
  local class, left, i = all[k].w.class, n or 1, k
  for _ = 1, #all do
    i = (i - 1 + dir) % #all + 1
    if all[i].w.class == class then
      left = left - 1
      if left == 0 then return at(all[i].line, all[i].w) end
    end
  end
  return cur
end

-- ── text objects ────────────────────────────────────────────────────────

local function ids(list)
  local out = {}
  for i, w in ipairs(list) do out[i] = w.id end
  return out
end

-- a run of non-empty lines around line i (ip); ap adds the empty lines after
-- it (vim's trailing blank lines), else the ones before
local function paragraph_lines(doc, i, around)
  if #words(doc, i) == 0 then return nil end
  local first, last = i, i
  while first > 1 and #words(doc, first - 1) > 0 do first = first - 1 end
  while last < #doc.lines and #words(doc, last + 1) > 0 do last = last + 1 end
  if around then
    local after = last
    while after < #doc.lines and #words(doc, after + 1) == 0 do after = after + 1 end
    if after > last then
      last = after
    else
      while first > 1 and #words(doc, first - 1) == 0 do first = first - 1 end
    end
  end
  return first, last
end

-- name ("iw", "aw", "ip", "ap", "ic") -> { lines = { index, ... }, words = { id, ... } },
-- or nil when there is nothing to take. iw / aw: n words from the cursor on
-- its line (a client has no surrounding space, so aw = iw); ip / ap: n
-- paragraphs; ic: the words on the line of the cursor word's class.
function M.object(doc, cur, name, n)
  n = n or 1
  local list, p = here(doc, cur)
  if name == "iw" or name == "aw" then
    if not p then return nil end
    local take = {}
    for i = p, math.min(p + n - 1, #list) do take[#take + 1] = list[i] end
    return { lines = { cur.line }, words = ids(take) }
  elseif name == "ic" then
    if not p then return nil end
    local take = {}
    for _, w in ipairs(list) do if w.class == list[p].class then take[#take + 1] = w end end
    return { lines = { cur.line }, words = ids(take) }
  elseif name == "ip" or name == "ap" then
    local first, last = paragraph_lines(doc, cur.line, name == "ap")
    if not first then return nil end
    for _ = 2, n do
      local i = next_line(doc, last, 1)
      if not i then break end
      local _, l = paragraph_lines(doc, i, name == "ap")
      last = l
    end
    local lines, take = {}, {}
    for i = first, last do
      lines[#lines + 1] = i
      for _, w in ipairs(words(doc, i)) do take[#take + 1] = w.id end
    end
    return { lines = lines, words = take }
  end
  error(("document: unknown text object %s"):format(tostring(name)), 2)
end

return M
