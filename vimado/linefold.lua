-- vimado/linefold.lua — folds of lines (#231, ADR 0021): a fold is a maximal
-- run of adjacent lines sharing one fold id (t.vimado_fold), open or closed
-- (t.vimado_fold_closed, the same on each of its lines). One datum per line, as
-- ADR 0020's ink runs: a move or a sweep needs no range bookkeeping. No
-- nesting: a new fold over part of one takes the whole of it. A closed fold
-- is one line to j / k and in the bars, shown by its first line; viewing a
-- line inside it opens it (vim's foldopen). vimado/widgets' fold (vimado/fold.lua)
-- is another thing. Pure; vimado/liner.lua applies the changes.
--
-- rows    = { [line] = { fold = id?, closed = bool? } }
-- changes = { [line] = { fold = id | false, closed = bool } }, or nil for none
local M = {}

-- the runs of rows: { id, first, last, closed }, top to bottom
function M.runs(rows)
  local out, run = {}, nil
  for i = 1, #rows do
    local id = rows[i].fold
    if id and run and run.id == id and run.last == i - 1 then
      run.last = i
    elseif id then
      run = { id = id, first = i, last = i, closed = rows[i].closed == true }
      out[#out + 1] = run
    else
      run = nil
    end
  end
  return out
end

-- the run holding line i, or nil
function M.find(rows, i)
  for _, r in ipairs(M.runs(rows)) do
    if i >= r.first and i <= r.last then return r end
  end
  return nil
end

local function fresh(rows)
  local top = 0
  for i = 1, #rows do top = math.max(top, rows[i].fold or 0) end
  return top + 1
end

-- changes, or nil when none differs from rows
local function only_changed(rows, changes)
  local out
  for i, c in pairs(changes) do
    local r = rows[i] or {}
    if (r.fold or false) ~= c.fold or (r.closed == true) ~= c.closed then
      out = out or {}
      out[i] = c
    end
  end
  return out
end

-- zf: lines from .. to (either order, clamped) folded closed under a fresh
-- id, with the whole of any fold they touch
function M.create(rows, from, to)
  if #rows == 0 then return nil end
  from, to = math.min(from, to), math.max(from, to)
  from, to = math.max(1, from), math.min(#rows, to)
  for _, r in ipairs(M.runs(rows)) do
    if r.last >= from and r.first <= to then
      from, to = math.min(from, r.first), math.max(to, r.last)
    end
  end
  local id, changes = fresh(rows), {}
  for i = from, to do changes[i] = { fold = id, closed = true } end
  return changes
end

local function each(run, fold, closed)
  local changes = {}
  for i = run.first, run.last do changes[i] = { fold = fold, closed = closed } end
  return changes
end

-- zo / zc / za on line i's fold (how: "open" | "close" | "toggle")
function M.set(rows, i, how)
  local r = M.find(rows, i)
  if not r then return nil end
  local closed = how == "close" or (how == "toggle" and not r.closed)
  return only_changed(rows, each(r, r.id, closed))
end

-- zd: line i's fold goes, its lines stay
function M.delete(rows, i)
  local r = M.find(rows, i)
  return r and each(r, false, false) or nil
end

-- zE: every fold goes
function M.erase(rows)
  local changes = {}
  for _, r in ipairs(M.runs(rows)) do
    for k, c in pairs(each(r, false, false)) do changes[k] = c end
  end
  return next(changes) and changes or nil
end

-- zR (closed false) / zM (true)
function M.all(rows, closed)
  local changes = {}
  for _, r in ipairs(M.runs(rows)) do
    for k, c in pairs(each(r, r.id, closed)) do changes[k] = c end
  end
  return only_changed(rows, changes)
end

-- the lines a closed fold hides: all but its first -> set
function M.hidden(rows)
  local out = {}
  for _, r in ipairs(M.runs(rows)) do
    if r.closed then
      for i = r.first + 1, r.last do out[i] = true end
    end
  end
  return out
end

-- the shown line holding line i: a closed fold's first line, else i
local function shown(rows, i)
  local r = M.find(rows, i)
  return (r and r.closed) and r.first or i
end

-- j / k: the line n shown lines from cur (n < 0: up), clamped; a closed fold
-- is one line, its first
function M.step(rows, cur, n)
  local count = #rows
  if count == 0 then return cur end
  local i, dir = shown(rows, math.max(1, math.min(cur, count))), n < 0 and -1 or 1
  for _ = 1, math.abs(n) do
    local r = M.find(rows, i)
    local j = (dir > 0 and r and r.closed) and r.last + 1 or i + dir
    if j < 1 or j > count then break end
    i = shown(rows, j)
  end
  return i
end

-- foldopen: viewing line i inside a closed fold, not its first line, opens it
function M.opens(rows, i)
  local r = M.find(rows, i)
  if not (r and r.closed and i ~= r.first) then return nil end
  return each(r, r.id, false)
end

-- a line put at i (made, moved there): the fold around it when both
-- neighbours are in one, else none -> { fold?, closed? }
function M.adopt(rows, i)
  local prev, nxt = rows[i - 1], rows[i + 1]
  if prev and nxt and prev.fold and prev.fold == nxt.fold then
    return { fold = prev.fold, closed = prev.closed or nil }
  end
  return {}
end

-- a run whose id an earlier run already has (a restart's rows, a line
-- deleted between): a fresh id, so each fold is one run
function M.normalize(rows)
  local seen, changes, next_id = {}, nil, fresh(rows)
  for _, r in ipairs(M.runs(rows)) do
    if seen[r.id] then
      changes = changes or {}
      for k, c in pairs(each(r, next_id, r.closed)) do changes[k] = c end
      next_id = next_id + 1
    end
    seen[r.id] = true
  end
  return changes
end

-- a closed fold's number in the gutter: its range
function M.label(first, last) return ("%d›%d"):format(first, last) end

return M
