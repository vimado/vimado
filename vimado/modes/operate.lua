-- vimado/modes/operate.lua — runs vim's operators on clients (#191, ADR 0012):
-- vimado/operators decides what they take and where puts land, vimado/registers
-- holds what was cut or copied; this applies it (tags, c.hidden, order) and
-- returns undo closures. Runtime; reached through cmd.operate.
local awful = require("awful")
local operators = require("vimado.operators")
local registers = require("vimado.registers")

local M = {}

-- one store for the session; a closed client leaves every register
M.registers = registers.new()
client.connect_signal("unmanage", function(c) M.registers:forget(c.window) end)

local function cmd() return require("vimado.modes.cmd") end

local function activate(c)
  if c and c.valid then c:emit_signal("request::activate", "vimado.modal", { raise = true }) end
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

-- a closure undoing what happens next to `clients`: their screen, tags and
-- hidden state, screen s's client order and the focus
local function checkpoint(s, clients)
  local was, order, focused = {}, client.get(s), client.focus
  for _, c in ipairs(clients) do
    was[c] = { screen = c.screen, tags = c:tags(), hidden = c.hidden }
  end
  return function()
    for c, w in pairs(was) do
      if c.valid then
        if c.screen ~= w.screen and w.screen.valid then c:move_to_screen(w.screen) end
        c:tags(w.tags)
        c.hidden = w.hidden
      end
    end
    local still = {}
    for _, c in ipairs(order) do if c.valid and c.screen == s then still[#still + 1] = c end end
    arrange(s, still)
    activate(focused)
  end
end

-- cut clients nothing holds any more come back where they are
local function show(ids)
  for _, id in ipairs(ids) do
    local c = by_window(id)
    if c and c.hidden then c.hidden = false end
  end
end

local function clients_of(ids, by_id)
  local out = {}
  for _, id in ipairs(ids) do
    local c = by_id[id] or by_window(id)
    if c and c.valid then out[#out + 1] = c end
  end
  return out
end

-- d / c: take the range's lines (tags) off its clients; one left on no line
-- hides, keeping its tags for u
local function cut(s, doc, cur, by_id, r, register)
  local list = clients_of(r.words, by_id)
  if #list == 0 then return nil end
  local undo = checkpoint(s, list)
  local lines = {}
  for _, i in ipairs(r.lines) do if s.tags[i] then lines[s.tags[i]] = true end end
  for _, c in ipairs(list) do
    local keep = {}
    for _, t in ipairs(c:tags()) do if not lines[t] then keep[#keep + 1] = t end end
    if #keep == 0 then c.hidden = true else c:tags(keep) end
  end
  show(M.registers:store({ op = "cut", ids = ids_of(list), linewise = r.linewise }, register))
  -- the cursor stays on its line, on the word that took the cut one's place
  local words = {}
  for _, w in ipairs(doc.lines[cur.line] and doc.lines[cur.line].words or {}) do
    if not w.hidden and not w.sticky then words[#words + 1] = w.id end
  end
  activate(by_id[operators.cursor_after(words, ids_of(list), cur.word)])
  return undo
end

-- p / P: a cut moves its clients onto the cursor line, next to the cursor (a
-- linewise one at the line's end / start); a copy adds the line to them
-- and keeps their place in the one mod+j order. Another screen's client moves.
local function put(s, cur, where, register)
  local e = M.registers:get(register)
  local t = s.tags[cur.line]
  if not (e and t) then return nil end
  local list = clients_of(e.ids, {})
  if #list == 0 then return nil end
  local undo = checkpoint(s, list)
  local moved = {}
  for _, c in ipairs(list) do
    if e.op == "cut" or c.screen ~= s then
      if c.screen ~= s then c:move_to_screen(s) end
      c:tags({ t })
      moved[#moved + 1] = c
    elseif not on_tag(c, t) then
      c:toggle_tag(t)
    end
    c.hidden = false
  end
  if #moved > 0 then
    if e.linewise then where = where == "after" and "end" or "start" end
    local order = operators.order(ids_of(line_of(s, t)), ids_of(moved), cur.word, where)
    if order then arrange(s, clients_of(order, {})) end
  end
  activate(list[1])
  return undo
end

-- J: the next lines' clients move to the end of the cursor line
local function join(s, doc, cur, by_id, count)
  local r = operators.join(doc, cur, count)
  local t = s.tags[cur.line]
  local list = r and clients_of(r.words, by_id) or {}
  if #list == 0 or not t then return nil end
  local undo = checkpoint(s, list)
  for _, c in ipairs(list) do c:tags({ t }) end
  local order = operators.order(ids_of(line_of(s, t)), ids_of(list), nil, "end")
  arrange(s, clients_of(order, {}))
  return undo
end

-- op: "cut" | "change" | "yank" | "put" | "join"; how: a vimado/operators
-- target (cut, change, yank), { where = "after" | "before" } (put) or
-- { count } (join); register: "a" .. "z", "A" .. "Z" (append) or nil.
-- -> the undo closure, or nil when nothing changed
function M.operate(op, how, register)
  local c = cmd()
  local s = client.focus and client.focus.screen or awful.screen.focused()
  local doc, cur, by_id = c.snapshot(s)
  if op == "put" then return put(s, cur, how.where, register) end
  if op == "join" then return join(s, doc, cur, by_id, how.count) end
  local r = operators.range(doc, cur, how)
  if not r or #r.words == 0 then return nil end
  if r.jump then c.record_jump() end
  if op == "yank" then
    show(M.registers:store({ op = "yank", ids = r.words, linewise = r.linewise }, register))
    return nil
  end
  if op == "cut" or op == "change" then return cut(s, doc, cur, by_id, r, register) end
  error(("operate: unknown operator %s"):format(tostring(op)), 2)
end

return M
