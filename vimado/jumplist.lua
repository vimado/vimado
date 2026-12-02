-- vimado/jumplist.lua — vim's jumplist over vimado/document positions (#190,
-- ADR 0012): jump motions (G gg { } * #, marks) record where they left;
-- <C-o> / <C-i> walk back and forward, '' swaps with the last jump.
-- A position is { screen, line, word } (word: a client id or nil).
-- Pure: no AwesomeWM requires; one list per session (vimado/modes/cmd.lua).
local lines = require("vimado.lines")

local M = {}
M.__index = M

M.DEPTH = 100 -- vim's jumplist keeps 100

local function same(a, b)
  return a.screen == b.screen and a.line == b.line and a.word == b.word
end

function M.new() return setmetatable({ list = {}, idx = 1 }, M) end

-- a jump leaves `pos`: append it (an older copy is dropped, like vim) and
-- go back to the end of the list
function M:push(pos)
  for i = #self.list, 1, -1 do
    if same(self.list[i], pos) then table.remove(self.list, i) end
  end
  self.list[#self.list + 1] = pos
  while #self.list > M.DEPTH do table.remove(self.list, 1) end
  self.idx = #self.list + 1
end

-- <C-o>: n entries back from `cur` -> position or nil. Leaving the end
-- records `cur`, so <C-i> can come back to it.
function M:back(cur, n)
  if self.idx > #self.list then
    self:push(cur)
    self.idx = #self.list
  end
  local i = self.idx - (n or 1)
  if i < 1 then return nil end
  self.idx = i
  return self.list[i]
end

-- <C-i>: n entries forward -> position or nil
function M:forward(n)
  local i = self.idx + (n or 1)
  if i > #self.list then return nil end
  self.idx = i
  return self.list[i]
end

-- '': the latest jump position other than `cur` -> position or nil; `cur`
-- becomes the last jump, so '' again comes back
function M:previous(cur)
  for i = #self.list, 1, -1 do
    local p = self.list[i]
    if not same(p, cur) then
      table.remove(self.list, i)
      self:push(cur)
      return p
    end
  end
  return nil
end

-- a client closed: its entries keep the line and lose the word; positions
-- that became the same keep their latest copy
function M:forget(word)
  local at_end = self.idx > #self.list
  for _, p in ipairs(self.list) do
    if p.word == word then p.word = nil end
  end
  local out, dropped = {}, 0
  for i = #self.list, 1, -1 do
    local p, dup = self.list[i], false
    for _, q in ipairs(out) do if same(p, q) then dup = true; break end end
    if dup then
      if i < self.idx then dropped = dropped + 1 end
    else
      table.insert(out, 1, p)
    end
  end
  self.list = out
  self.idx = at_end and #out + 1 or math.max(1, self.idx - dropped)
end

-- lines came or went on `screen` (#222, ADR 0015): `delta` inserted (> 0) or
-- deleted (< 0) at `at`. Later lines' entries move with them (vimado/lines
-- shift); an entry on a deleted line is dropped, like vim's marks.
function M:shift(screen, at, delta)
  local at_end = self.idx > #self.list
  local out, dropped = {}, 0
  for i, p in ipairs(self.list) do
    local line = p.line
    if p.screen == screen then line = lines.shift(p.line, at, delta) end
    if line then
      p.line = line
      out[#out + 1] = p
    elseif i < self.idx then
      dropped = dropped + 1
    end
  end
  self.list = out
  self.idx = at_end and #out + 1 or math.max(1, self.idx - dropped)
end

-- line `from` on `screen` moved to `to` (t i, #219): entries go with their
-- line, as vim's marks follow :m
function M:reorder(screen, from, to)
  for _, p in ipairs(self.list) do
    if p.screen == screen then p.line = lines.reorder(p.line, from, to) end
  end
end

return M
