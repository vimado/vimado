-- vimado/visualmode.lua — visual mode (#160, ADR 0012): `v` in normal mode
-- selects clients, `V` lines; Escape returns to normal. The selection is
-- `c.marked` (client-border-marked), drawn from vimado/visual.lua's pure model
-- and cleared on exit. A keytable on vimado/modes.lua, effects as arguments
-- like vimado/clientmode.lua; awful is required inside functions only.
--
--   motions       extend the selection (normal mode's, f / ; / n too)
--   iw aw ip ap ic  select the object        space  toggle one client
--   v / V         switch kind; the same key leaves
--   d x / y / c   cut / copy / change the selection (cmd.operate, which
--                 records the change for `.`), then back to normal;
--                 "{a-z0-9} before it names the register
--   ^W c          close the selection's clients (#595): normal's ^W c, so
--                 one action, one key (ADR 0016); more than one asks first
-- V views its lines together (multi-tag view). The undo of an operator goes
-- on normal's stack (modes: share_undo), so `u` works after leaving.
local compat = require("vimado.compat")
local normal = require("vimado.modes.normal")
local operators = require("vimado.modes.normal.operators")

local M = {}

-- fx: motion(name, count, arg), object(name, count), toggle(), kind(k),
-- operate(op, register, key) -> undo
-- shared: normal mode's (find, search: f ; n)
function M.keytable(fx, shared)
  local kt = normal.motion_keys(function(name, count, arg) fx.motion(name, count, arg) end, shared)
  normal.merge(kt, normal.object_keys(function(name, count) fx.object(name, count) end))
  kt.label = "visual"
  -- from a once-run (mod+v) it stays until an operator or Escape ends it
  kt.after = "insert"
  kt.space = { function() fx.toggle() end, label = "toggle client" }
  kt.v = { function() fx.kind("v") end, label = "clients" }
  kt.V = { function() fx.kind("V") end, label = "lines" }

  local function op(name, label)
    return { function(ctx)
      local reg = operators.register(ctx.keys)
      -- cmd.operate records the change for `.` (#194)
      return fx.operate(name, reg, ctx.key)
    end, exit = true, label = label }
  end
  local ops = {
    d = op("cut", "cut"), x = op("cut", "cut"), y = op("yank", "copy"), c = op("change", "change"),
  }
  for k, v in pairs(ops) do kt[k] = v end
  -- "{a-z0-9} then the operator; anything else cancels, as in normal mode
  local named = { label = "register", patterns = { { ".*", function() end } } }
  for k, v in pairs(ops) do named[k] = v end
  kt['"'] = { label = "register", patterns = { { "%w", named, label = "register a-z (A-Z appends), 0-9" } } }
  -- #595: close the selection; several clients ask first (the close? mode)
  kt["Control+w"] = { label = "window", c = op("close", "close selection") }
  -- docs/KEYBINDINGS.md's rows (bin/gen-keys.lua, #272): every motion is one
  -- row, a sub-state (gg, f{c}) one key of it
  local MOTIONS = "normal-mode motions (`j k G gg h l 0 $ w b e { } f F ; , * # n N`)"
  for k, e in pairs(kt) do
    if type(e) == "table" and k ~= "patterns" and not e.row then e.row = MOTIONS end
  end
  for _, p in ipairs(kt.patterns or {}) do p.row = MOTIONS end
  kt.j.doc = "extend the selection"
  kt.i.row, kt.a.row = "`iw` `aw` `ip` `ap` `ic`", "`iw` `aw` `ip` `ap` `ic`"
  kt.i.doc = "select that text object"
  kt.space.row, kt.space.doc = nil, "toggle the client under the cursor"
  kt.v.row, kt.V.row = "`v` / `V`", "`v` / `V`"
  kt.v.doc = "switch to clients / lines; the current kind's key leaves"
  for _, k in ipairs({ "d", "x", "y", "c" }) do kt[k].row = "`d` `x` / `y` / `c`" end
  kt.d.doc = "cut / copy / change the selection, then normal mode"
  kt["Control+w"].row, kt["Control+w"].c.row = "`^W` `c`", "`^W` `c`"
  kt["Control+w"].doc = "close the selection's clients (`v`) or lines (`V`); more than one asks first (`enter` or "
    .. "`c` again closes them, `esc` backs out). They can't come back: `u` restores only the lines that went"
  kt['"'].row = '`"{a-z0-9}` then `d` `x` `y` `c`'
  kt['"'].doc = 'the same into that register (`"{A-Z}` appends)'
  return kt
end

-- cmd: vimado/modes/cmd
function M.effects(cmd)
  local visual = require("vimado.visual")
  local aux = require("vimado.aux")
  local st            -- visual.new(...) while the mode runs
  local ours = {}     -- client id -> true: marks this mode set

  local function by_window(id)
    for _, c in ipairs(client.get()) do if compat.client_id(c) == id then return c end end
  end

  -- view only the cursor's tag: a multi-tag view (V) hides where the cursor is
  local function collapse()
    local s = client.focus and client.focus.screen or require("awful").screen.focused()
    local t = aux.primary_tag(s)
    if t and #s.selected_tags > 1 then t:view_only() end
  end

  -- V views its lines together; the cursor's tag stays the primary one
  local function view(lines, cursor_line)
    local s = client.focus and client.focus.screen or require("awful").screen.focused()
    if #lines < 2 then return end
    for _, i in ipairs(lines) do if s.tags[i] then s.tags[i].selected = true end end
    if s.tags[cursor_line] then s.manga_primary = s.tags[cursor_line] end
  end

  local function sync()
    if not st then return end
    local doc, cur, by_id = cmd.snapshot()
    local sel = visual.selection(st, doc, cur)
    local want = {}
    for _, id in ipairs(sel.ids) do want[id] = true end
    for id, c in pairs(by_id) do
      if want[id] and not c.marked then c.marked = true; ours[id] = true
      elseif not want[id] and ours[id] then c.marked = false; ours[id] = nil end
    end
    if st.kind == "V" then view(sel.lines, cur.line) end
    return sel
  end

  local fx = {}

  function fx.start(kind)
    st = visual.new(kind, cmd.here())
    require("vimado.modes").enter("visual")
    sync()
  end

  function fx.motion(name, count, arg)
    if not st then return end
    collapse()
    cmd.motion(name, count, arg)
    sync()
  end

  function fx.object(name, count)
    if not st then return end
    collapse()
    local doc, cur = cmd.snapshot()
    local a, c, kind, drop = visual.object(doc, cur, name, count)
    if not a then return end
    st.kind, st.extra = kind, {}
    for _, id in ipairs(drop or {}) do visual.toggle(st, id) end
    cmd.move_to({ screen = cmd.here().screen, line = c.line, word = c.word })
    st.anchor = a
    sync()
  end

  function fx.toggle()
    if not st then return end
    local _, cur = cmd.snapshot()
    visual.toggle(st, cur.word)
    sync()
  end

  function fx.kind(kind)
    if st and not visual.switch(st, kind) then return require("vimado.modes").enter("normal") end
    sync()
  end

  -- -> the undo closure, or nil when nothing changed
  function fx.operate(op, register, key)
    local sel = sync()
    if not sel then return nil end
    return cmd.operate(op, { ids = sel.ids, lines = sel.lines, linewise = sel.linewise }, register, key)
  end

  -- on_exit: unmark what the selection marked
  function fx.clear()
    for id in pairs(ours) do
      local c = by_window(id)
      if c and c.valid then c.marked = false end
    end
    ours, st = {}, nil
  end

  return fx
end

-- from normal mode's v / V (cmd.visual): the effects registered below
function M.start(kind) M.fx.start(kind) end

function M.register(modes, cmd, shared)
  local fx = M.effects(cmd)
  M.fx = fx
  modes.register("visual", M.keytable(fx, shared), { parent = "normal", share_undo = true, on_exit = fx.clear })
  return fx
end

return M
