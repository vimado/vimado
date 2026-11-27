-- vimado/modes/operate.lua — runs vim's operators on clients (#191, ADR 0012):
-- vimado/operators decides what they take and where puts land, vimado/registers
-- holds what was cut or copied; this applies it (tags, hiding, order) and
-- returns undo closures. Runtime; reached through cmd.operate.
--
-- Hiding: vimado hides only the clients a cut takes off every line, marks
-- them c.vimado_cut (the bar doesn't count them, vimado/states) and keeps them
-- in `held`. After every change and every undo, a held client no register
-- holds as a cut any more is shown again: nothing waits hidden for good.
local awful = require("awful")
local gears = require("gears")
local operators = require("vimado.operators")
local registers = require("vimado.registers")

local M = {}

-- one store for the session; the clients vimado hid (weak: a closed one goes)
M.registers = registers.new()
local held = setmetatable({}, { __mode = "k" })

client.connect_signal("unmanage", function(c)
  M.registers:forget(c.window)
  held[c] = nil
end)
-- a held client can't light its tag or be jumped to by mod+u
client.connect_signal("property::urgent", function(c)
  if c.vimado_cut and c.urgent then c.urgent = false end
end)

local function cmd() return require("vimado.modes.cmd") end

-- a client off the viewed tags would turn urgent instead of focused
local function activate(c)
  if c and c.valid and c:isvisible() then
    c:emit_signal("request::activate", "vimado.modal", { raise = true })
  end
end

local function by_window(id)
  for _, c in ipairs(client.get()) do if c.window == id then return c end end
end

local function ids_of(list)
  local out = {}
  for i, c in ipairs(list) do out[i] = c.window end
  return out
end

local function on_tag(c, t)
  for _, ct in ipairs(c:tags()) do if ct == t then return true end end
  return false
end

local function hide(c)
  held[c] = true
  c.vimado_cut = true
  c.urgent = false
  c.hidden = true
end

local function unhide(c)
  held[c] = nil
  c.vimado_cut = nil
  c.hidden = false
end

-- show the held clients no register keeps as a cut; repaint the taglists
-- (awful's taglist doesn't watch c.hidden)
local function settle(s)
  for c in pairs(held) do
    if not c.valid then held[c] = nil
    elseif not M.registers:holds(c.window) then unhide(c) end
  end
  for _, t in ipairs(s.valid and s.tags or {}) do t:emit_signal("property::urgent") end
end

-- the clients on tag t in mod+j order, hidden ones too (puts order them)
local function line_of(s, t)
  local out = {}
  for _, c in ipairs(client.get(s)) do
    if not c.sticky and awful.client.focus.filter(c) and on_tag(c, t) then out[#out + 1] = c end
  end
  return out
end

-- bring the clients `want` into that order on screen s (the others stay put)
local function arrange(s, want)
  for _, pair in ipairs(operators.swaps(ids_of(client.get(s)), ids_of(want))) do
    local a, b = by_window(pair[1]), by_window(pair[2])
    if a and b then a:swap(b) end
  end
end

-- `clients`' screen, tags and hiding, plus screen s's order, as one string:
-- a change that leaves it equal changed nothing
local function state_of(s, clients)
  local parts = { table.concat(ids_of(client.get(s)), ",") }
  for _, c in ipairs(clients) do
    local tags = {}
    for i, t in ipairs(c:tags()) do tags[i] = tostring(t) end
    parts[#parts + 1] = ("%d:%s:%s:%s"):format(c.window, tostring(c.screen), table.concat(tags, ","),
      tostring(held[c] or false))
  end
  return table.concat(parts, ";")
end

-- -> undo closure for what happens next to `clients` (screen, tags, hiding,
-- screen s's order, the focus), and changed() telling whether anything did
local function checkpoint(s, clients)
  local was, order, focused = {}, client.get(s), client.focus
  for _, c in ipairs(clients) do
    was[c] = { screen = c.screen, tags = c:tags(), held = held[c] or false }
  end
  local before = state_of(s, clients)
  local function undo()
    for c, w in pairs(was) do
      if c.valid then
        if c.screen ~= w.screen and w.screen.valid then c:move_to_screen(w.screen) end
        c:tags(w.tags)
        if w.held then hide(c) elseif held[c] then unhide(c) end
      end
    end
    local still = {}
    for _, c in ipairs(order) do if c.valid and c.screen == s then still[#still + 1] = c end end
    arrange(s, still)
    -- a client the undo hid again that no register keeps comes back
    settle(s)
    activate(focused)
  end
  return undo, function() return state_of(s, clients) ~= before end
end

local function clients_of(ids, by_id)
  local out = {}
  for _, id in ipairs(ids) do
    local c = by_id[id] or by_window(id)
    if c and c.valid then out[#out + 1] = c end
  end
  return out
end

-- tags minus the ones in `drop` (a set) plus t, in order, once each
local function retag(tags, drop, t)
  local out, seen = {}, {}
  for _, x in ipairs(tags) do
    if not drop[x] and not seen[x] then out[#out + 1] = x; seen[x] = true end
  end
  if t and not seen[t] then out[#out + 1] = t end
  return out
end

-- d / c: take the range's lines (tags) off its clients; one left on no line
-- hides, keeping its tags for u. c then launches an app into the gap
-- (vimado/insert, #192), after the mode has recorded the undo and left.
local function cut(s, doc, cur, by_id, r, register, change)
  local list = clients_of(r.words, by_id)
  if #list == 0 then return nil end
  local undo = checkpoint(s, list)
  local lines = {}
  for _, i in ipairs(r.lines) do if s.tags[i] then lines[s.tags[i]] = true end end
  for _, c in ipairs(list) do
    local keep = retag(c:tags(), lines)
    if #keep == 0 then hide(c) else c:tags(keep) end
  end
  M.registers:store({ op = "cut", ids = ids_of(list), linewise = r.linewise }, register)
  settle(s)
  -- the cursor stays on its line, on the word that took the cut one's place
  local words = {}
  for _, w in ipairs(doc.lines[cur.line] and doc.lines[cur.line].words or {}) do
    if not w.hidden and not w.sticky then words[#words + 1] = w.id end
  end
  if change then
    local anchor = by_id[operators.change_anchor(words, ids_of(list))]
    activate(anchor)
    gears.timer.delayed_call(function()
      require("vimado.modes").exit()
      cmd().insert(anchor and "a" or "I")
    end)
  else
    activate(by_id[operators.cursor_after(words, ids_of(list), cur.word)])
  end
  return undo
end

-- p / P: a cut client comes onto the cursor line next to the cursor (a
-- linewise one at the line's end / start), keeping the lines the cut left
-- it; a copy gains the line and keeps its place in the one mod+j order.
-- Another screen's client moves.
local function put(s, cur, where, register)
  local e = M.registers:get(register)
  local t = s.tags[cur.line]
  if not (e and t) then return nil end
  local list = clients_of(e.ids, {})
  if #list == 0 then return nil end
  local undo, changed = checkpoint(s, list)
  local moved = {}
  for _, c in ipairs(list) do
    if c.screen ~= s then
      c:move_to_screen(s)
      c:tags({ t })
      moved[#moved + 1] = c
    elseif e.cut[c.window] then
      -- a held client's tags are the lines it was cut from: it left them all
      c:tags(retag(held[c] and {} or c:tags(), {}, t))
      moved[#moved + 1] = c
    elseif not on_tag(c, t) then
      c:toggle_tag(t)
    end
    if held[c] then unhide(c) end
  end
  if #moved > 0 then
    if e.linewise then where = where == "after" and "end" or "start" end
    local order = operators.order(ids_of(line_of(s, t)), ids_of(moved), cur.word, where)
    if order then arrange(s, clients_of(order, {})) end
  end
  settle(s)
  if not changed() then return nil end
  activate(list[1])
  return undo
end

-- J: the next lines' clients leave them for the cursor line's end
local function join(s, doc, cur, by_id, count)
  local r = operators.join(doc, cur, count)
  local t = s.tags[cur.line]
  local list = r and clients_of(r.words, by_id) or {}
  if #list == 0 or not t then return nil end
  local undo = checkpoint(s, list)
  local lines = {}
  for _, i in ipairs(r.lines) do if s.tags[i] then lines[s.tags[i]] = true end end
  for _, c in ipairs(list) do c:tags(retag(c:tags(), lines, t)) end
  local order = operators.order(ids_of(line_of(s, t)), ids_of(list), nil, "end")
  arrange(s, clients_of(order, {}))
  settle(s)
  return undo
end

local function operate(op, how, register)
  local c = cmd()
  local s = client.focus and client.focus.screen or awful.screen.focused()
  local doc, cur, by_id = c.snapshot(s)
  if op == "put" then return put(s, cur, how.where, register) end
  if op == "join" then return join(s, doc, cur, by_id, how.count) end
  local r = operators.range(doc, cur, how)
  if not r or #r.words == 0 then return nil end
  if r.jump then c.record_jump() end
  if op == "yank" then
    M.registers:store({ op = "yank", ids = r.words, linewise = r.linewise }, register)
    settle(s)
    return nil
  end
  if op == "cut" or op == "change" then return cut(s, doc, cur, by_id, r, register, op == "change") end
  error(("operate: unknown operator %s"):format(tostring(op)), 3)
end

-- the last change, for `.` (#194): every mode's operators come through here
-- (normal's, #160's visual), so one record serves them all
M.last = nil

-- op: "cut" | "change" | "yank" | "put" | "join"; how: a vimado/operators
-- target (cut, change, yank), { where = "after" | "before" } (put) or
-- { count } (join); register: "a" .. "z", "A" .. "Z" (append) or nil.
-- -> the undo closure, or nil when nothing changed. A change that happened
-- (not a yank) becomes M.last.
function M.operate(op, how, register)
  local undo = operate(op, how, register)
  if undo and op ~= "yank" then M.last = { op = op, how = how, register = register } end
  return undo
end

-- `.`: run the last change again, a count replacing its own -> undo or nil
function M.repeat_last(count)
  if not M.last then return nil end
  return M.operate(operators.replay(M.last, count))
end

return M
