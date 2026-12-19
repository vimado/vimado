-- vimado/operators.lua — what vim's operators take and where a put lands, over
-- vimado/document (#191, ADR 0012). Pure: no AwesomeWM requires;
-- vimado/modes/operate.lua applies the results to clients.
--
-- A target names what an operator acts on:
--   { motion = name, count = n, arg = c }  d{motion}: from the cursor to where the motion lands
--   { object = name, count = n }           d{object}: iw aw ip ap ic
--   { line = true, count = n }             dd / yy / cc: n lines from the cursor's
--   { ids = { id, ... }, lines = { i, ... }, linewise = bool }
--                                          a selection taken as it is (#160's visual mode)
local luacompat = require("vimado.luacompat")
local document = require("vimado.document")
local linefold = require("vimado.linefold")

local M = {}

local LINEWISE_OBJECTS = { ip = true, ap = true }

-- (doc, cur, target) -> { lines = { index, ... }, words = { id, ... }, linewise, jump }
-- or nil when the motion can't move or the object is missing (vim's beep:
-- the operator does nothing)
function M.range(doc, cur, target)
  if target.ids then
    return { lines = target.lines or {}, words = target.ids, linewise = target.linewise and true or false, jump = false }
  end
  local r, linewise, jump
  if target.motion then
    local mo = document.motions[target.motion]
    if not mo then error(("operators: unknown motion %s"):format(tostring(target.motion)), 2) end
    local to = mo(doc, cur, target.count, target.arg)
    if not to then return nil end
    r, linewise, jump = document.range(doc, cur, to, mo.kind), mo.kind == "linewise", mo.jump
  elseif target.object then
    r = document.object(doc, cur, target.object, target.count)
    if not r then return nil end
    linewise = LINEWISE_OBJECTS[target.object] or false
  elseif target.line then
    if not doc.lines[cur.line] then return nil end
    -- a closed fold is one line, whole (vim's dd on a fold, #231)
    local first = linefold.find(doc.lines, cur.line)
    first = (first and first.closed) and first.first or cur.line
    local last = linefold.step(doc.lines, first, (target.count or 1) - 1)
    local f = linefold.find(doc.lines, last)
    if f and f.closed then last = f.last end
    r, linewise = document.range(doc, { line = first }, { line = last }, "linewise"), true
  else
    error("operators: a target needs motion, object, line or ids", 2)
  end
  r.linewise, r.jump = linewise, jump or false
  return r
end

-- the clients a close takes (#595): the range's words, each once (a client
-- on two lines of a linewise range closes once), in order
function M.closes(r)
  local out, seen = {}, {}
  for _, id in ipairs(r and r.words or {}) do
    if not seen[id] then seen[id], out[#out + 1] = true, id end
  end
  return out
end

-- closing can't be undone: more than one client asks first (#595); one
-- closes at once, as ^W c always has
function M.asks(n) return n > 1 end

-- J / {n}J: the lines joined onto the cursor's, as a linewise range (vim:
-- J and 2J join one line, 3J two), or nil on the last line
function M.join(doc, cur, n)
  local first = cur.line + 1
  if first > #doc.lines then return nil end
  local last = math.min(#doc.lines, cur.line + math.max(1, (n or 2) - 1))
  local r = document.range(doc, { line = first }, { line = last }, "linewise")
  r.linewise = true
  return r
end

local function set_of(list)
  local s = {}
  for _, v in ipairs(list) do s[v] = true end
  return s
end

-- a linewise range's line structure for its register entry (#222): one
-- group per line that has words, { ids = { id, ... }, name = line name?,
-- pinned = true? } (a put brings a pinned line back pinned, #219).
-- An empty line in the range gives no group: a put never brings back an
-- empty line (lines are volatile, ADR 0015). An ap range (`paragraph`, #229)
-- keeps each line's ink, so its put stands as a paragraph of its own; other
-- groups have none and join the paragraph they land in.
function M.groups(doc, r)
  local out = {}
  for _, i in ipairs(r.lines) do
    local ids = {}
    for _, w in ipairs(document.words(doc, i)) do ids[#ids + 1] = w.id end
    local line = doc.lines[i] or {}
    if #ids > 0 then
      out[#out + 1] = { ids = ids, name = line.name, pinned = line.pinned or nil,
                        ink = r.paragraph and line.ink or nil }
    end
  end
  return out
end

-- where a linewise put makes its new lines: p below the cursor line, P above
-- (at the cursor's index) -> the index of the first new line
function M.put_at(cur, where)
  return where == "before" and cur.line or cur.line + 1
end

-- the word the cursor takes after `cut` leaves `line` (ids in order): the
-- one that moved into its place, else the one before; nil when none is left
function M.cursor_after(line, cut, cur)
  local gone, p = set_of(cut), nil
  for i, id in ipairs(line) do if id == cur then p = i end end
  if not p then p = 1 end
  for i = p, #line do if not gone[line[i]] then return line[i] end end
  for i = p - 1, 1, -1 do if not gone[line[i]] then return line[i] end end
  return nil
end

-- the word the cursor takes after a linewise cut took `lines` (indices) away
-- (vim's dd, #375): on the line that moved up into the last cut one's place,
-- else on the new last line; its last focused word, else its first. nil when
-- no line with words is left
function M.line_after(doc, lines)
  local gone, lo, hi = set_of(lines), math.huge, 0
  for _, i in ipairs(lines) do lo, hi = math.min(lo, i), math.max(hi, i) end
  local function pick(i)
    if gone[i] then return nil end
    local list = document.words(doc, i)
    if #list == 0 then return nil end
    local last = doc.lines[i].last
    for _, w in ipairs(list) do if w.id == last then return w.id end end
    return list[1].id
  end
  for i = hi + 1, #doc.lines do
    local id = pick(i)
    if id then return id end
  end
  for i = math.min(lo, #doc.lines + 1) - 1, 1, -1 do
    local id = pick(i)
    if id then return id end
  end
  return nil
end

-- where c's insert goes after its cut: the word before the first cut one on
-- `line` (the new client follows it: placement "a"), or nil for the line's
-- first place ("I")
function M.change_anchor(line, cut)
  local gone, first = set_of(cut), nil
  for i, id in ipairs(line) do if gone[id] then first = i; break end end
  if not first then return line[#line] end
  for i = first - 1, 1, -1 do if not gone[line[i]] then return line[i] end end
  return nil
end

-- `.` (#194): the change to run again, as cmd.operate's (op, how,
-- register). A count replaces the change's own (vim's 3.); a put or a place takes none.
-- A selection (#160) can't be found again: it becomes as many clients
-- (iw) or whole lines from the cursor, as vim repeats a visual change.
function M.replay(change, count)
  local how = {}
  for k, v in pairs(change.how) do how[k] = v end
  if how.ids then
    if how.linewise then
      how = { line = true, count = math.max(1, #(how.lines or {})) }
    else
      how = { object = "iw", count = math.max(1, #how.ids) }
    end
  end
  if count then how.count = count end
  if change.op == "put" or change.op == "place" then how.count = nil end
  return change.op, how, change.register
end

-- the line's new order (ids) after putting `put` there: `where` is "after" /
-- "before" the anchor word (p / P; off the words: the line's start), or
-- "start" / "end" (a linewise put). nil when the anchor is itself put:
-- nothing moves.
function M.order(line, put, anchor, where)
  local putting = set_of(put)
  if anchor and putting[anchor] and (where == "after" or where == "before") then return nil end
  local rest = {}
  for _, id in ipairs(line) do if not putting[id] then rest[#rest + 1] = id end end
  local at = 0
  if where == "end" then
    at = #rest
  elseif where == "after" or where == "before" then
    for i, id in ipairs(rest) do
      if id == anchor then at = where == "after" and i or i - 1 end
    end
  elseif where ~= "start" then
    error(("operators: unknown put place %s"):format(tostring(where)), 2)
  end
  local out = {}
  for i = 1, at do out[#out + 1] = rest[i] end
  for _, id in ipairs(put) do out[#out + 1] = id end
  for i = at + 1, #rest do out[#out + 1] = rest[i] end
  return out
end

-- the swaps that bring the ids of `want` into that order inside `list` (the
-- screen's client order; the other ids keep their places) ->
-- { { a, b }, ... } to apply in turn as a:swap(b)
function M.swaps(list, want)
  local cur, wanted = { luacompat.unpack(list) }, set_of(want)
  local slots = {}
  for i, id in ipairs(cur) do if wanted[id] then slots[#slots + 1] = i end end
  local out = {}
  for k, id in ipairs(want) do
    local slot = slots[k]
    if slot and cur[slot] ~= id then
      local j
      for i, x in ipairs(cur) do if x == id then j = i end end
      out[#out + 1] = { id, cur[slot] }
      cur[slot], cur[j] = id, cur[slot]
    end
  end
  return out
end

return M
