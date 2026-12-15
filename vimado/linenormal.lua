-- vimado/linenormal.lua — normal mode on a one-line field: the palette's query
-- after C-f, as in vim's command-line window (#251). A vimado/modal.lua
-- keytable over vimado/lineedit.lua's state; plain text, not the desktop
-- document (vimado/document.lua). Pure: no AwesomeWM requires.
--
-- The block sits on a char: in normal mode a state's `cursor` is the byte
-- offset before that char (0 on an empty line). Word classes are
-- lineedit.class's, so w stops between 開発 and ターミナル as vim's does.
--
-- new(host) -> an editor { keytable, enter }. The host owns the line:
--   get() -> state          set(state)        the line in normal mode
--   insert(state)           leave for editing, the caret at state.cursor
--   accept() / cancel()     Enter / Escape: run the selection, close
--   yank(text, op)          op "yank" | "cut": into the text registers
--   put() -> text           the unnamed register's text (p, P)
-- Changes return their undo (modal.record); `.` repeats the last change, with
-- the text typed after a c, s, S, C, i, a, I or A. enter(state) -> the state
-- with the block on a char, and the undo of what was typed since normal mode
-- was left, or nil. Counts go before the operator (3dw; d3w is not, as in
-- vimado's modal layer).
local luacompat = require("vimado.luacompat")
local utf8 = luacompat.utf8
local lineedit = require("vimado.lineedit")
local modal = require("vimado.modal")

local M = {}

-- its name on vimado::modal (the bar chip, the keyhint)
M.MODE = "cmdline"

-- a state -> { cs, cls, n, p }: chars, their word classes, the count and the
-- block's 1-based char (n + 1 past the end, only while editing)
local function view(st)
  local cs = lineedit.chars(st.text)
  local cls = {}
  for i, c in ipairs(cs) do cls[i] = lineedit.class(c.cp) end
  return { cs = cs, cls = cls, n = #cs, p = lineedit.index(cs, st.cursor) + 1 }
end

-- W, B, E: a word is any run of non-blanks
local function big(cls)
  local out = {}
  for i, c in ipairs(cls) do out[i] = c == 0 and 0 or 1 end
  return out
end

-- vim's w from char p: past this word, then past the blanks (n + 1 at the end)
local function fwd_word(cls, p, n)
  local c = cls[p]
  if c ~= 0 then while p <= n and cls[p] == c do p = p + 1 end end
  while p <= n and cls[p] == 0 do p = p + 1 end
  return p
end

-- e: at least one char on, past the blanks, to that word's last char
local function end_word(cls, p, n)
  p = p + 1
  while p <= n and cls[p] == 0 do p = p + 1 end
  if p > n then return n end
  local c = cls[p]
  while p < n and cls[p + 1] == c do p = p + 1 end
  return p
end

-- b: back past the blanks to that word's first char
local function back_word(cls, p)
  p = p - 1
  while p >= 1 and cls[p] == 0 do p = p - 1 end
  if p < 1 then return 1 end
  local c = cls[p]
  while p > 1 and cls[p - 1] == c do p = p - 1 end
  return p
end

-- the run of one class around char p: first, last
local function run_at(cls, p, n)
  local a, b = p, p
  while a > 1 and cls[a - 1] == cls[p] do a = a - 1 end
  while b < n and cls[b + 1] == cls[p] do b = b + 1 end
  return a, b
end

local function repeat_n(count, fn, p)
  for _ = 1, count do p = fn(p) end
  return p
end

-- a key name -> the char it types, or nil (f{char}, r{char})
local function char_of(name)
  if name == "space" then return " " end
  if utf8.len(name) == 1 then return name end
  return nil
end

-- the count-th `ch` from p in direction dir (+1 / -1), from `skip` chars on
local function find(v, ch, dir, count, skip)
  local i, seen = v.p + dir * skip, 0
  while i >= 1 and i <= v.n do
    if v.cs[i].s == ch then
      seen = seen + 1
      if seen == count then return i end
    end
    i = i + dir
  end
  return nil
end

-- f F t T as a motion -> to, inclusive (nil: not found)
local FINDS = { f = { 1, 0, true }, F = { -1, 0, false }, t = { 1, -1, true }, T = { -1, 1, false } }
local REVERSE = { f = "F", F = "f", t = "T", T = "t" }

local function find_motion(v, kind, ch, count, again)
  local dir, back, incl = luacompat.unpack(FINDS[kind])
  -- ; after t / T doesn't stick on the char next to the block (vim's cpo
  -- without ;): the search starts as if the block were one char on
  local skip = (again and back ~= 0) and 2 or 1
  local i = find(v, ch, dir, count, skip)
  if not i then return nil end
  return i + back, incl
end

-- a motion's keys (after any operator) -> to (1-based, n + 1 = the end),
-- inclusive; nil when it doesn't move. ed holds the last find (; ,).
local function motion(ed, v, keys, count, op)
  local k, cls, p, n = keys[1], v.cls, v.p, v.n
  local wc = (k == "W" or k == "B" or k == "E") and big(cls) or cls
  if k == "h" then return math.max(1, p - count), false end
  if k == "l" then return math.min(n + 1, p + count), false end
  if k == "0" then return 1, false end
  if k == "^" then
    local i = 1
    while i < n and cls[i] == 0 do i = i + 1 end
    return i, false
  end
  if k == "$" then return n > 0 and n or nil, true end
  if k == "w" or k == "W" then
    -- cw on a word changes to its end, not up to the next one (vim's cw)
    if op == "c" and cls[p] and cls[p] ~= 0 then
      local _, last = run_at(wc, p, n)
      return repeat_n(count - 1, function(q) return end_word(wc, q, n) end, last), true
    end
    return repeat_n(count, function(q) return fwd_word(wc, q, n) end, p), false
  end
  if k == "e" or k == "E" then return repeat_n(count, function(q) return end_word(wc, q, n) end, p), true end
  if k == "b" or k == "B" then return repeat_n(count, function(q) return back_word(wc, q) end, p), false end
  if FINDS[k] then
    local ch = char_of(keys[2] or "")
    if not ch then return nil end
    ed.find = { kind = k, ch = ch }
    return find_motion(v, k, ch, count, false)
  end
  if k == ";" or k == "," then
    if not ed.find then return nil end
    local kind = k == "," and REVERSE[ed.find.kind] or ed.find.kind
    return find_motion(v, kind, ed.find.ch, count, true)
  end
  return nil
end

-- the last char of the run after char b (b at the end: b)
local function next_run(cls, b, n)
  if b >= n then return b end
  local _, e = run_at(cls, b + 1, n)
  return e
end

-- iw / aw (count words) -> first, last. A blank run counts as a word for
-- iw; aw takes a word's trailing blanks, or its leading ones at the end.
local function object(v, kind, count)
  local cls, p, n = v.cls, v.p, v.n
  local a, b = run_at(cls, p, n)
  if kind == "i" then
    for _ = 2, count do b = next_run(cls, b, n) end
    return a, b
  end
  if cls[p] == 0 then
    b = next_run(cls, b, n)
    for _ = 2, count do b = next_run(cls, next_run(cls, b, n), n) end
    return a, b
  end
  for i = 1, count do
    if i > 1 then b = next_run(cls, b, n) end
    if b < n and cls[b + 1] == 0 then b = next_run(cls, b, n) end
  end
  if cls[b] ~= 0 and a > 1 and cls[a - 1] == 0 then a = run_at(cls, a - 1, n) end
  return a, b
end

-- chars a .. b (1-based, inclusive) as byte offsets: from, to
local function bytes(v, a, b)
  return lineedit.offset(v.cs, a - 1), lineedit.offset(v.cs, b)
end

-- byte offset of the block in `text` on char k (1-based), clamped to a char
local function block_at(text, k)
  local cs = lineedit.chars(text)
  k = math.max(1, math.min(k, #cs))
  return #cs == 0 and 0 or cs[k].at - 1
end

local OPS = { d = true, c = true, y = true }
local SHORT = { x = { "d", "l" }, X = { "d", "h" }, D = { "d", "$" }, C = { "c", "$" }, s = { "c", "l" },
                S = { "c", "c" } }

-- st, keys, count -> a result, or nil (nothing happens):
--   { text, cursor (byte), insert = true?, yank = { text, op }?, change = true? }
-- insert: leave for editing with the caret at cursor
local function compute(ed, st, keys, count)
  local v = view(st)
  local k = keys[1]
  local n = v.n
  local text = st.text
  local c = count or 1
  if SHORT[k] then keys, k = SHORT[k], SHORT[k][1] end
  if k == "i" or k == "a" or k == "I" or k == "A" then
    local at = ({ i = v.p, a = math.min(n, v.p) + 1, A = n + 1 })[k]
    if k == "I" then
      at = 1
      while at <= n and v.cls[at] == 0 do at = at + 1 end
    end
    return { text = text, cursor = lineedit.offset(v.cs, at - 1), insert = true, change = true }
  end
  if k == "~" then
    if n == 0 then return nil end
    local last = math.min(n, v.p + c - 1)
    local from, to = bytes(v, v.p, last)
    local mid = text:sub(from + 1, to):gsub("%a", function(ch)
      return ch:match("%l") and ch:upper() or ch:lower()
    end)
    text = text:sub(1, from) .. mid .. text:sub(to + 1)
    return { text = text, cursor = block_at(text, math.min(n, last + 1)), change = true }
  end
  if k == "r" then
    local ch = char_of(keys[2] or "")
    local last = v.p + c - 1
    if not ch or n == 0 or last > n then return nil end
    local from, to = bytes(v, v.p, last)
    text = text:sub(1, from) .. ch:rep(c) .. text:sub(to + 1)
    return { text = text, cursor = from + #ch * (c - 1), change = true }
  end
  if k == "p" or k == "P" then
    local put = (ed.host.put() or ""):gsub("%c+", " ")
    if put == "" then return nil end
    local at = (k == "p" and n > 0) and lineedit.offset(v.cs, v.p) or lineedit.offset(v.cs, v.p - 1)
    local all = put:rep(c)
    text = text:sub(1, at) .. all .. text:sub(at + 1)
    return { text = text, cursor = block_at(text, lineedit.index(lineedit.chars(text), at + #all)), change = true }
  end
  if OPS[k] then
    local rest = { luacompat.unpack(keys, 2) }
    local a, b
    if rest[1] == k then
      a, b = 1, n                                    -- dd cc yy: the whole line
    elseif rest[1] == "i" or rest[1] == "a" then
      if n == 0 or rest[2] ~= "w" then return nil end
      a, b = object(v, rest[1], c)
    else
      local to, incl = motion(ed, v, rest, c, k)
      if not to then return nil end
      if to >= v.p then
        a, b = v.p, incl and to or to - 1
      else
        a, b = to, v.p - 1
      end
      b = math.min(b, n)
    end
    if b < a then
      if k ~= "c" then return nil end
      a, b = v.p, v.p - 1                            -- c on nothing: just insert
    end
    local from, to = bytes(v, a, b)
    local cut = text:sub(from + 1, to)
    local yank = cut ~= "" and { cut, k == "y" and "yank" or "cut" } or nil
    if k == "y" then return { text = text, cursor = from, yank = yank } end
    text = text:sub(1, from) .. text:sub(to + 1)
    if k == "c" then return { text = text, cursor = from, insert = true, yank = yank, change = true } end
    return { text = text, cursor = block_at(text, a), yank = yank, change = true }
  end
  -- a motion
  local to = motion(ed, v, keys, c)
  if not to then return nil end
  return { text = text, cursor = block_at(text, to) }
end

-- the block on a char of st
local function block(st)
  return lineedit.new(st.text, block_at(st.text, lineedit.index(lineedit.chars(st.text), st.cursor) + 1))
end

-- run keys on the host's line: a live key (ctx) or `.` (replay)
local function apply(ed, keys, count, replay)
  local host = ed.host
  local old = host.get()
  local res = compute(ed, old, keys, count)
  if not res then return nil end
  if res.yank then host.yank(res.yank[1], res.yank[2]) end
  local undo
  if res.change and not replay then ed.last = { keys = keys, count = count } end
  if res.insert and replay then
    -- `.`: the text typed after it goes in too, the block on its last char
    local typed = ed.last.typed or ""
    local text = res.text:sub(1, res.cursor) .. typed .. res.text:sub(res.cursor + 1)
    res = { text = text, cursor = block_at(text, lineedit.index(lineedit.chars(text), res.cursor + #typed)) }
  end
  if res.text ~= old.text then undo = function() host.set(block(old)) end end
  if res.insert and not replay then
    ed.pending = { at = res.cursor, base = res.text, undone = undo ~= nil }
    host.insert(lineedit.new(res.text, res.cursor))
  else
    host.set(lineedit.new(res.text, res.cursor))
  end
  return undo
end

-- labels for the keyhint strip and the palette's `modes` rows
local MOTIONS = {
  h = "left", l = "right", w = "word", b = "word back", e = "word end",
  W = "WORD", B = "WORD back", E = "WORD end", ["0"] = "line start", ["^"] = "first non-blank",
  ["$"] = "line end", [";"] = "find again", [","] = "find back",
}
local FIND_LABELS = { f = "find char", F = "find char back", t = "till char", T = "till char back" }
local OP_LABELS = { d = "delete", c = "change", y = "yank" }

function M.new(host)
  local ed = { host = host }
  local function act(ctx) return apply(ed, ctx.keys, ctx.count) end
  local function char_table(label)
    return { label = label, ["*"] = { act, label = "char" } }
  end
  -- the motions, in the root and after an operator
  local function motions(t)
    for k, label in pairs(MOTIONS) do t[k] = { act, label = label } end
    for k, label in pairs(FIND_LABELS) do t[k] = char_table(label) end
    return t
  end

  local kt = motions({ label = "cmdline" })
  for op, label in pairs(OP_LABELS) do
    local t = motions({ label = label })
    t[op] = { act, label = "whole line" }
    t.i = { label = "inner", w = { act, label = "word" } }
    t.a = { label = "around", w = { act, label = "word" } }
    kt[op] = t
  end
  local KEYS = {
    x = "delete char", X = "delete back", D = "delete to end", C = "change to end",
    s = "substitute char", S = "substitute line", ["~"] = "toggle case", p = "put after", P = "put before",
    i = "insert", a = "append", I = "insert at start", A = "append at end",
  }
  for k, label in pairs(KEYS) do kt[k] = { act, label = label } end
  kt.r = char_table("replace char")
  kt.u = { modal.undo, label = "undo" }
  kt["."] = { function(ctx)
    if not ed.last then return nil end
    return apply(ed, ed.last.keys, ctx.count or ed.last.count, true)
  end, label = "repeat change" }
  kt.Return = { function() host.accept() end, label = "run" }
  kt.Escape = { function() host.cancel() end, label = "close" }
  ed.keytable = kt

  -- C-f: back in normal mode; what was typed since the last insert left it
  -- is that change's text (for `.`) and one undo step
  function ed.enter(st)
    local p, undo = ed.pending, nil
    ed.pending = nil
    if p then
      local base, text = p.base, st.text
      local grew = #text - #base
      local typed
      if grew >= 0 and text:sub(1, p.at) == base:sub(1, p.at) and text:sub(p.at + grew + 1) == base:sub(p.at + 1) then
        typed = text:sub(p.at + 1, p.at + grew)
      end
      if ed.last then ed.last.typed = typed or "" end
      if text ~= base and not p.undone then
        local before = lineedit.new(base, p.at)
        undo = function() host.set(block(before)) end
      end
    end
    -- vim's Esc: the block on the char before the caret
    local cs = lineedit.chars(st.text)
    local k = lineedit.index(cs, st.cursor)
    return lineedit.new(st.text, block_at(st.text, k)), undo
  end
  return ed
end

return M
