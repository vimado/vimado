-- vimado/modes/operate.lua — runs vim's operators on clients (#191, ADR 0012):
-- vimado/operators decides what they take and where puts land, vimado/registers
-- holds what was cut or copied; this applies it (tags, hiding, order) and
-- returns undo closures. Runtime; reached through cmd.operate.
--
-- Hiding: vimado hides only the clients a cut takes off every line, marks
-- them c.vimado_cut (the bar doesn't count them, vimado/states) and keeps them
-- in `held`. After every change and every undo, a held client no register
-- holds as a cut any more is shown again: nothing waits hidden for good.
--
-- Lines are dynamic (ADR 0015): a line an operator empties goes (vimado/liner's
-- volatility, which doesn't count cut clients), a linewise put makes new
-- lines, and undo brings deleted lines back at their index.
local awful = require("awful")
local gears = require("gears")
local liner = require("vimado.liner")
local operators = require("vimado.operators")
local placement = require("vimado.placement")
local registers = require("vimado.registers")
local compat = require("vimado.compat")

local M = {}

-- one store for the session; the clients vimado hid (weak: a closed one goes)
M.registers = registers.new()
local held = setmetatable({}, { __mode = "k" })

-- client -> the close in flight that waits for it (#595)
local closing = setmetatable({}, { __mode = "k" })

-- what the registers hold changed (#596): the bar's register chip repaints
-- on it (vimado/wibar.lua), never polling
local function regs_changed() awesome.emit_signal("vimado::registers") end

-- the clients a cut hides now: id -> true (vimado/regchip.lua's `hidden`)
function M.held_ids()
  local out = {}
  for c in pairs(held) do if c.valid then out[compat.client_id(c)] = true end end
  return out
end

client.connect_signal(compat.signal("unmanage"), function(c)
  M.registers:forget(compat.client_id(c))
  local was = held[c]
  held[c] = nil
  if was then regs_changed() end
  local job = closing[c]
  if job then
    closing[c] = nil
    job.left = job.left - 1
    -- after liner's own unmanage handler has marked the lines it left
    if job.left == 0 then gears.timer.delayed_call(job.done) end
  end
end)
-- a held client can't light its tag or be jumped to by gu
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
  for _, c in ipairs(client.get()) do if compat.client_id(c) == id then return c end end
end

local function ids_of(list)
  local out = {}
  for i, c in ipairs(list) do out[i] = compat.client_id(c) end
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
    elseif not M.registers:holds(compat.client_id(c)) then unhide(c) end
  end
  for _, t in ipairs(s.valid and s.tags or {}) do t:emit_signal("property::urgent") end
  regs_changed()
end

-- the clients on tag t in mod+j order, hidden ones too (puts order them)
local function line_of(s, t)
  local out = {}
  for _, c in ipairs(client.get(s)) do
    if not (c.sticky or c.vimado_scratch) and awful.client.focus.filter(c) and on_tag(c, t) then out[#out + 1] = c end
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

-- `clients`' screen, tags and hiding, plus screen s's order and lines, as
-- one string: a change that leaves it equal changed nothing (a deleted empty
-- line changes only the lines)
local function state_of(s, clients)
  local lines = {}
  for i, t in ipairs(s.tags) do lines[i] = tostring(t) end
  local parts = { table.concat(ids_of(client.get(s)), ","), table.concat(lines, ",") }
  for _, c in ipairs(clients) do
    local tags = {}
    for i, t in ipairs(c:tags()) do tags[i] = tostring(t) end
    parts[#parts + 1] = ("%d:%s:%s:%s:%s"):format(compat.client_id(c), tostring(c.screen), table.concat(tags, ","),
      tostring(held[c] or false), tostring(c.sticky))
  end
  return table.concat(parts, ";")
end

-- a line deleted since may have come back as another tag (an undo makes it
-- again): follow it there
local reborn = setmetatable({}, { __mode = "k" })
local function current(t)
  while t and not t.activated and reborn[t] do t = reborn[t] end
  return t
end

-- tags as they are now (current()), the deleted ones left out
local function live_tags(tags)
  local out = {}
  for _, t in ipairs(tags) do
    t = current(t)
    if t and t.activated then out[#out + 1] = t end
  end
  return out
end

-- the checkpoints of the change in flight: M.operate seals them once its
-- sweep is done, so each knows the lines its own change deleted
local unsealed = {}

-- -> undo closure for what happens next to `clients` (screen, tags, hiding,
-- stickiness, screen s's lines and order, the focus), and changed() telling whether
-- anything did
-- later: the caller seals it itself (a close, whose lines go only once its
-- clients have unmanaged), returned third
local function checkpoint(s, clients, later)
  local was, order, focused = {}, client.get(s), client.focus
  for _, c in ipairs(clients) do
    was[c] = { screen = c.screen, tags = c:tags(), held = held[c] or false, sticky = c.sticky }
  end
  local lines_was = {}
  for i, t in ipairs(s.tags) do
    lines_was[i] = { tag = t, name = t.vimado_name, layout = t.layout, pinned = t.vimado_pinned, ink = t.vimado_ink }
  end
  local before = state_of(s, clients)
  -- the lines this change deleted, not ones volatility took later (a
  -- client closed since): only those come back
  local gone
  local function seal()
    if gone then return end
    gone = {}
    for i, l in ipairs(lines_was) do
      if not l.tag.activated then gone[#gone + 1] = { i = i, l = l } end
    end
  end
  if not later then unsealed[#unsealed + 1] = seal end
  local function undo()
    seal()
    -- the lines the change deleted come back where they were
    if s.valid then
      for _, g in ipairs(gone) do
        local i, l = g.i, g.l
        local t = current(l.tag)
        if not (t and t.activated) then
          local nt = liner.insert(s, i, { name = l.name, layout = l.layout, pinned = l.pinned })
          if nt then
            nt.vimado_ink = l.ink -- as stored: nil is global_ink (#229)
            reborn[l.tag] = nt
          end
        end
      end
    end
    for c, w in pairs(was) do
      if c.valid then
        if c.screen ~= w.screen and w.screen.valid then c:move_to_screen(w.screen) end
        -- its lines gone and none made back (max_lines): it stays where it
        -- is, never on no line (it would be unreachable)
        local tags = live_tags(w.tags)
        if #tags == 0 then tags = live_tags(c:tags()) end
        if #tags == 0 and s.tags[1] then tags = { s.tags[1] } end
        c:tags(tags)
        c.sticky = w.sticky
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
  return undo, function() return state_of(s, clients) ~= before end, seal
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
  M.registers:store({ op = "cut", ids = ids_of(list), linewise = r.linewise,
    lines = r.linewise and operators.groups(doc, r) or nil }, register)
  settle(s)
  -- a line the cut emptied goes, as vim's dd takes the line; c keeps it for
  -- the client it launches (vim's cc leaves an empty line)
  if not change then
    -- dd takes a pinned line too (vim's dd always takes the line)
    for t in pairs(lines) do liner.mark(t, r.linewise) end
    if s.tags[cur.line] then liner.mark(s.tags[cur.line]) end
  end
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
  elseif r.linewise then
    -- the cut took its lines: the cursor goes where vim's dd leaves it (#375),
    -- on a line that may not be in view: show it first, activate needs that
    local c = by_id[operators.line_after(doc, r.lines)]
    if c and c.valid and c.first_tag and not c.first_tag.selected then c.first_tag:view_only() end
    activate(c)
  else
    activate(by_id[operators.cursor_after(words, ids_of(list), cur.word)])
  end
  return undo
end

-- dd on empty lines: they go (vim deletes an empty line too); the register
-- keeps nothing, a put never brings an empty line back
local function cut_empty(s, r)
  local undo, changed = checkpoint(s, {})
  for k = #r.lines, 1, -1 do liner.delete(s.tags[r.lines[k]]) end
  return changed() and undo or nil
end

-- p / P of a linewise entry with lines (ADR 0015): its lines come back as
-- new lines below / above the cursor line, each with its clients in order;
-- a cut client leaves where it is held, a copy gains the new line. The view
-- goes to the first new line.
local function put_lines(s, cur, where, e)
  local list = clients_of(e.ids, {})
  if #list == 0 then return nil end
  local undo = checkpoint(s, list)
  local at, made = operators.put_at(cur, where), {}
  -- an ap entry's lines keep their inks; others join the cursor's paragraph (#229)
  local here = liner.ink(s.tags[cur.line])
  for _, g in ipairs(e.lines) do
    local cs = clients_of(g.ids, {})
    if #cs > 0 then
      local t = liner.insert(s, at + #made, { name = g.name, pinned = g.pinned, ink = g.ink or here })
      if not t then break end
      made[#made + 1] = { tag = t, clients = cs }
    end
  end
  if #made == 0 then return nil end
  local onto = {}
  for _, m in ipairs(made) do
    for _, c in ipairs(m.clients) do
      onto[c] = onto[c] or {}
      onto[c][#onto[c] + 1] = m.tag
    end
  end
  for c, ts in pairs(onto) do
    if c.screen ~= s then
      c:move_to_screen(s)
      c:tags(ts)
    elseif e.cut[compat.client_id(c)] then
      local tags = held[c] and {} or c:tags()
      for _, t in ipairs(ts) do tags = retag(tags, {}, t) end
      c:tags(tags)
    else
      for _, t in ipairs(ts) do if not on_tag(c, t) then c:toggle_tag(t) end end
    end
    if held[c] then unhide(c) end
  end
  for _, m in ipairs(made) do arrange(s, m.clients) end
  settle(s)
  made[1].tag:view_only()
  activate(made[1].clients[1])
  return undo
end

-- p / P: a cut client comes onto the cursor line next to the cursor (a
-- linewise one without lines at the line's end / start), keeping the lines
-- the cut left it; a copy gains the line and keeps its place in the one
-- mod+j order. Another screen's client moves.
local function put(s, cur, where, register)
  local e = M.registers:get(register)
  if e and e.linewise and e.lines and #e.lines > 0 then return put_lines(s, cur, where, e) end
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
    elseif e.cut[compat.client_id(c)] then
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
  for x in pairs(lines) do liner.mark(x) end -- the joined lines are empty: they go
  return undo
end

-- t e (#219): the cursor line's clients split by class, title or one each
-- (vimado/lines explode); the first group stays, the others go to new lines
-- below it in order. Past max_lines the rest stays (liner toasts).
local function explode(s, doc, cur, by_id, by)
  local t = s.tags[cur.line]
  local groups = require("vimado.lines").explode(doc.lines[cur.line] and doc.lines[cur.line].words, by)
  if not t or #groups < 2 then return nil end
  local all = {}
  for _, g in ipairs(groups) do
    for _, c in ipairs(clients_of(g, by_id)) do all[#all + 1] = c end
  end
  local undo, changed = checkpoint(s, all)
  for k = 2, #groups do
    local nt = liner.insert(s, cur.line + k - 1, { ink = liner.ink(t) }) -- same paragraph (#229)
    if not nt then break end
    -- a client also on other lines (a yank) keeps them
    for _, c in ipairs(clients_of(groups[k], by_id)) do c:tags(retag(c:tags(), { [t] = true }, nt)) end
  end
  settle(s)
  -- the cap refused every new line: nothing for u or `.`
  return changed() and undo or nil
end

-- ^W C, visual ^W c, g/pat/close (#595): close the range's clients through
-- the freezer (a frozen one is thawed first, as ^W c). They can't come
-- back: the undo restores only the lines that went, which happens once the
-- clients have unmanaged, so the checkpoint seals then (an app asking to
-- save first may take its time; an undo before seals what went so far).
local function close(s, r)
  local list = clients_of(operators.closes(r), {})
  if #list == 0 then return nil end
  local undo, _, seal = checkpoint(s, {}, true)
  local lines = {}
  if r.linewise then
    for _, i in ipairs(r.lines) do if s.tags[i] then lines[#lines + 1] = s.tags[i] end end
  end
  local job = { left = #list }
  function job.done()
    -- a linewise close takes its lines, pinned ones too (as dd does)
    for _, t in ipairs(lines) do liner.mark(t, true) end
    liner.sweep_now()
    seal()
  end
  local freezer = require("vimado.freezer")
  for _, c in ipairs(list) do
    closing[c] = job
    freezer.close(c)
  end
  return undo
end

-- the confirmation in flight: its token, or nil (a stale close? keytable runs nothing)
local asking

-- more than one client: the close? mode asks first (vimado/modes/confirm);
-- `enter` or the key that asked runs `run`, anything else backs out
local function ask(n, key, run)
  local modes = require("vimado.modes")
  local T = require("vimado.skin").t
  local token = {}
  asking = token
  local function go()
    if asking ~= token then return nil end
    asking = nil
    return run()
  end
  modes.register("close", require("vimado.modes.confirm").keytable(T("close_ask"):format(n), T("close_run"), key, go),
    { parent = "normal", share_undo = true, single_shot = true, transient = true,
      on_exit = function() if asking == token then asking = nil end end })
  modes.enter("close")
end

-- the insert keys' picker (#282): client how.id goes to how.kind's place
-- (a A I o O, vimado/placement.put), as a launch would. A move leaves its
-- other lines (a cut plus a put); a copy (how.copy) gains the line and keeps
-- its place in the mod+j order, as a yank plus a put does. No register is
-- touched: `.` places the same client again from the new cursor. A move
-- unpins a sticky client (#737): it lands on the line, a word again.
local function place(s, doc, cur, by_id, how)
  local c = by_id[how.id] or by_window(how.id)
  if not (c and c.valid) then return nil end
  local plan = placement.put(doc, cur, how.kind, compat.client_id(c))
  local undo, changed = checkpoint(s, { c })
  if not how.copy then c.sticky = false end
  local t = plan.insert and liner.insert(s, plan.line, { ink = liner.ink(s.tags[cur.line]) }) or s.tags[plan.line]
  if not t then return nil end
  if c.screen ~= s then
    c:move_to_screen(s)
    c:tags({ t })
  elseif how.copy then
    if not on_tag(c, t) then c:toggle_tag(t) end
  else
    local left = c:tags()
    c:tags({ t })
    -- a line the move emptied goes, as after a dd
    for _, x in ipairs(left) do if x ~= t then liner.mark(x) end end
  end
  if held[c] then unhide(c) end
  if plan.order and not how.copy then arrange(s, clients_of(plan.order, by_id)) end
  settle(s)
  if not changed() then return nil end
  if not t.selected then t:view_only() end
  activate(c)
  return undo
end

-- pin (#737): the range's clients leave the line's words for the pin board
-- (sticky). They keep their tags, so u (and unpin's fallback) has them; a
-- line left holding only pinned clients stays, as after M.sticky did.
local function pin(s, by_id, r)
  local list = clients_of(r.words, by_id)
  local undo, changed = checkpoint(s, list)
  for _, c in ipairs(list) do c.sticky = true end
  return changed() and undo or nil
end

-- unpin (#737): the focused sticky client (how.id: that one) lands after the
-- cursor's word on the cursor line, as `a` and :term place (vimado/placement
-- anchor: with the sticky client focused, the line's last focused word).
-- how.line (a pin board cell dropped on a line, #734): that line instead,
-- after its last focused word
local function unpin(s, doc, cur, by_id, how)
  local c = how.id and (by_id[how.id] or by_window(how.id)) or client.focus
  if not (c and c.valid and c.sticky and not c.vimado_scratch) then return nil end
  if how.line then
    if not doc.lines[how.line] then return nil end
    cur = { line = how.line }
  end
  return place(s, doc, placement.anchor(doc, cur), by_id, { kind = "a", id = compat.client_id(c) })
end

-- a change as `.` repeats it: a close's target, without what the confirm added
local function record(op, how, register)
  if op == "close" then
    local h = {}
    for k, v in pairs(how) do if k ~= "confirmed" then h[k] = v end end
    how = h
  end
  M.last = { op = op, how = how, register = register }
end

local function operate(op, how, register, key)
  local c = cmd()
  local s = client.focus and client.focus.screen or awful.screen.focused()
  local doc, cur, by_id = c.snapshot(s)
  if op == "put" then return put(s, cur, how.where, register) end
  if op == "join" then return join(s, doc, cur, by_id, how.count) end
  if op == "explode" then return explode(s, doc, cur, by_id, how.by) end
  if op == "place" then return place(s, doc, cur, by_id, how) end
  if op == "unpin" then return unpin(s, doc, cur, by_id, how) end
  local r = operators.range(doc, cur, how)
  if r and #r.words == 0 and r.linewise and op == "cut" then return cut_empty(s, r) end
  if not r or #r.words == 0 then return nil end
  if r.jump then c.record_jump() end
  if op == "yank" then
    M.registers:store({ op = "yank", ids = r.words, linewise = r.linewise,
      lines = r.linewise and operators.groups(doc, r) or nil }, register)
    settle(s)
    return nil
  end
  if op == "cut" or op == "change" then return cut(s, doc, cur, by_id, r, register, op == "change") end
  if op == "pin" then return pin(s, by_id, r) end
  if op == "close" then
    local n = #operators.closes(r)
    if how.confirmed or not operators.asks(n) then return close(s, r) end
    -- the mode records the confirmed close's undo; `.` repeats it, asking again
    ask(n, key, function()
      local undo = close(s, r)
      liner.sweep_now()
      if undo then record(op, how, register) end
      return undo
    end)
    return nil
  end
  error(("operate: unknown operator %s"):format(tostring(op)), 3)
end

-- the last change, for `.` (#194): every mode's operators come through here
-- (normal's, #160's visual), so one record serves them all
M.last = nil

-- op: "cut" | "change" | "yank" | "put" | "join" | "explode" | "place" | "close" | "pin" | "unpin";
-- how: a vimado/operators target (cut, change, yank, close, pin: `confirmed` skips
-- the question, the palette asked already), { where = "after" | "before" }
-- (put), { count } (join), { by = "class" | "name" | "client" } (explode) or
-- { kind, id, copy? } (place, #282), { id?, line? } (unpin, #737; line: #734); register: "a" .. "z", "A" .. "Z" (append) or nil;
-- key: the keyname that ran it (a close's question takes it again, #595).
-- -> the undo closure, or nil when nothing changed (or a close asks first).
-- A change that happened (not a yank) becomes M.last.
function M.operate(op, how, register, key)
  local undo = operate(op, how, register, key)
  liner.sweep_now()
  for _, seal in ipairs(unsealed) do seal() end
  unsealed = {}
  if undo and op ~= "yank" then record(op, how, register) end
  return undo
end

-- `.`: run the last change again, a count replacing its own -> undo or nil
-- (a close of several clients asks again; `.` again runs it)
function M.repeat_last(count, key)
  if not M.last then return nil end
  local op, how, register = operators.replay(M.last, count)
  return M.operate(op, how, register, key)
end

return M
