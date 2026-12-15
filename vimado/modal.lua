-- vimado/modal.lua — the keytable automaton behind the modal layer (#155, ADR 0011).
-- A mode is a keytable; feed it keys and it returns the next state plus the
-- actions to run. It runs nothing itself and owns no timer or keygrabber:
-- vimado/modes.lua (#156) runs the actions and arms the timeout from state.timeout.
-- Pure: no AwesomeWM requires.
--
-- A keytable maps a key name (modal.keyname) to an entry:
--   function                      an action, called as fn(ctx)
--   { fn, label=, exit=, noexit= } an action with options; the global-key
--                                 fields (global=, group=, client=,
--                                 description=) are vimado/bindings.lua's (ADR 0014,
--                                 0016); a sub-state may set global too;
--                                 enters= names the mode the action enters
--                                 (a key path follows into it: bindings, #269)
--   { press=entry, release=entry } separate press and release entries
--   any other table               a sub-state (a nested keytable)
-- and may set: label (help text), timeout (seconds), single_shot,
-- doc / row (an entry or a sub-state: its docs/KEYBINDINGS.md row, #272;
-- only help() passes them on),
-- patterns = { { "%d", entry, label= }, ... } and ["*"] = entry (any other key).
-- A mode's root may set after / after_timeout: what a once-run (opts.once,
-- vivid's run_once: a global feeding its keys, ADR 0016) does after an
-- action. Unset: exit to insert. "normal": stay, as an ordinary session.
-- "insert": stay until the mode exits, or after_timeout idle seconds.
-- Bind modal.undo to pop the undo stack.
--
-- Lookup in the current table: exact key, then patterns in order, then "*".
-- A pattern matches one keyname, whole (no ^ or $ of its own): "g then a
-- digit" is g = { patterns = { { "%d", fn } } }, not a root pattern "g%d".
-- No match: the key drops to the parent table and is replayed there; at the
-- root it is ignored (or ends a single_shot mode).
-- Modifier keysyms (Shift_L, Control_R, ...) skip patterns, "*" and the
-- fallback: they run only when the current table binds them exactly.
-- Counts: digits collect at the root only (3dd, 10j; d3d is not 3dd), and a
-- digit the root binds is a key until a count has started.
-- Escape (with any modifiers) bound in the current table runs; otherwise it
-- cancels like the timeout: it clears the pending keys and count, and exits
-- only when nothing is pending. A root Escape binding runs only from the root.
-- vimado/modes.lua never hands Escape to a global key (mod+Escape included), so
-- this always holds in a running mode (ADR 0014).
local utf8 = require("vimado.luacompat").utf8
local M = {}

-- an action's undo closures kept per state; the oldest fall off
M.UNDO_DEPTH = 50
-- a count prefix clamps here so a stray 99999 can't stall awesome
M.MAX_COUNT = 999

-- the undo binding: a unique function so { modal.undo, label = "undo" } works
function M.undo() end

-- an action returns this when it did nothing (a motion that can't move, an
-- empty register): a macro replay stops there (#281). record ignores it.
M.FAIL = setmetatable({}, { __tostring = function() return "modal.FAIL" end })

-- doc / row are docs/KEYBINDINGS.md's (bin/gen-keys.lua): data only, never read here
local RESERVED = { label = true, timeout = true, single_shot = true, patterns = true,
                   after = true, after_timeout = true, global = true, doc = true, row = true }

-- modifier keysyms arrive as presses of their own; they only build a chord
local MODIFIER_KEYS = {}
for _, k in ipairs({ "Shift_L", "Shift_R", "Control_L", "Control_R", "Alt_L", "Alt_R",
  "Super_L", "Super_R", "Meta_L", "Meta_R", "Hyper_L", "Hyper_R", "ISO_Level3_Shift",
  "ISO_Level5_Shift", "Caps_Lock", "Num_Lock", "Mode_switch" }) do
  MODIFIER_KEYS[k] = true
end

-- is keysym `key` a bare modifier? (a macro doesn't record them, #281)
function M.modifier(key) return MODIFIER_KEYS[key] == true end

-- the chord prefixes, in a fixed order; Lock and Mod2 (NumLock) never count
local MOD_ORDER = { "Control", "Mod1", "Mod4", "Mod5", "Shift" }

-- (mods, key) from awful.keygrabber -> the keytable key: "g", "G", "Control+i",
-- "Shift+Return". Shift is dropped for one-character keys: the keysym already
-- carries it ("G", ">"). Other keys keep it, even when the keysym is already
-- shifted ("Shift+ISO_Left_Tab").
function M.keyname(mods, key)
  -- awesome may name space by its character; Shift doesn't change it, so
  -- keep the name (and Shift: "Shift+space")
  if key == " " then key = "space" end
  local held = {}
  for _, m in ipairs(mods or {}) do held[m] = true end
  -- a Control chord is case-blind, as in vim: Caps Lock turns ^W into
  -- Control+W otherwise
  if held.Control and key:match("^%a$") then key = key:lower() end
  local parts = {}
  for _, m in ipairs(MOD_ORDER) do
    if held[m] and not (m == "Shift" and utf8.len(key) == 1) then parts[#parts + 1] = m end
  end
  parts[#parts + 1] = key
  return table.concat(parts, "+")
end

local function is_pair(t) return t.press ~= nil or t.release ~= nil end
local function is_spec(t) return type(t[1]) == "function" end

-- entry -> { run=, label=, exit=, noexit= } | { sub= } | { press=, release= }
local function normalize(e)
  if type(e) == "function" then return { run = e } end
  if is_spec(e) then
    return { run = e[1], label = e.label, exit = e.exit, noexit = e.noexit, enters = e.enters }
  end
  if is_pair(e) then
    return { press = e.press and normalize(e.press), release = e.release and normalize(e.release) }
  end
  return { sub = e, label = e.label }
end

local validate_table

-- an action's global-key fields (ADR 0014) and the type each must have
local SPEC_FIELDS = { global = "string", group = "string", description = "string", client = "boolean",
                      enters = "string", doc = "string", row = "string" }

local function validate_spec(e, where)
  for k, want in pairs(SPEC_FIELDS) do
    -- global = false opts an entry out of the derived globals (ADR 0016)
    if e[k] ~= nil and type(e[k]) ~= want and not (k == "global" and e[k] == false) then
      error(("modal: %s: %s must be a %s"):format(where, k, want), 0)
    end
  end
end

local function validate_entry(e, where, seen)
  local t = type(e)
  if t == "function" then return end
  if t ~= "table" then
    error(("modal: %s: expected a function or a table, got %s"):format(where, t), 0)
  end
  if is_spec(e) then return validate_spec(e, where) end
  if is_pair(e) then
    local r = e.release
    if type(r) == "table" and not is_spec(r) then
      error(("modal: %s.release: a release can't open a sub-state"):format(where), 0)
    end
    for _, ev in ipairs({ "press", "release" }) do
      if e[ev] ~= nil then validate_entry(e[ev], where .. "." .. ev, seen) end
    end
    return
  end
  validate_table(e, where, seen)
end

function validate_table(kt, where, seen)
  if seen[kt] then return end -- a sub-state may point back up
  seen[kt] = true
  if kt.timeout ~= nil and (type(kt.timeout) ~= "number" or kt.timeout <= 0) then
    error(("modal: %s: timeout must be a positive number"):format(where), 0)
  end
  if kt.global ~= nil and kt.global ~= false and type(kt.global) ~= "string" then
    error(("modal: %s: global must be a string or false"):format(where), 0)
  end
  if kt.after ~= nil and kt.after ~= "normal" and kt.after ~= "insert" then
    error(("modal: %s: after must be \"normal\" or \"insert\""):format(where), 0)
  end
  if kt.after_timeout ~= nil and (type(kt.after_timeout) ~= "number" or kt.after_timeout <= 0) then
    error(("modal: %s: after_timeout must be a positive number"):format(where), 0)
  end
  if kt.patterns ~= nil then
    if type(kt.patterns) ~= "table" then
      error(("modal: %s: patterns must be a list"):format(where), 0)
    end
    for i, item in ipairs(kt.patterns) do
      if type(item) ~= "table" then
        error(("modal: %s.patterns[%d]: expected { pattern, entry }"):format(where, i), 0)
      end
      local p = item[1]
      -- anchors are added on lookup; one of their own would never match
      if type(p) ~= "string" or not pcall(string.match, "", p)
          or p:match("^%^") or (p:match("%$$") and not p:match("%%%$$")) then
        error(("modal: %s.patterns[%d]: bad pattern %s"):format(where, i, tostring(p)), 0)
      end
      validate_entry(item[2], ("%s.patterns[%d]"):format(where, i), seen)
    end
  end
  for k, e in pairs(kt) do
    if not RESERVED[k] then validate_entry(e, where .. "." .. tostring(k), seen) end
  end
end

-- a pattern item { "%d", entry, label=, exit=, noexit= } -> an entry
local function pattern_entry(item)
  local e = item[2]
  if type(e) == "function" then
    return { e, label = item.label, exit = item.exit, noexit = item.noexit }
  end
  if item.label ~= nil and e.label == nil and is_spec(e) then
    return { e[1], label = item.label, exit = e.exit, noexit = e.noexit }
  end
  return e
end

-- the entry for name in one table, or nil: exact, then patterns, then "*"
local function lookup(kt, name)
  local e = kt[name]
  if e ~= nil and not RESERVED[name] then return e, {} end
  for _, item in ipairs(kt.patterns or {}) do
    local caps = { name:match("^" .. item[1] .. "$") }
    if caps[1] ~= nil then return pattern_entry(item), caps end
  end
  return nil
end

local function copy(t)
  local c = {}
  for k, v in pairs(t) do c[k] = v end
  return c
end

-- the effective timeout: the innermost table that sets one, else the mode's
local function timeout_of(st)
  for i = #st.stack, 1, -1 do
    if st.stack[i].timeout then return st.stack[i].timeout end
  end
  return st.opts.timeout
end

local function single_shot(st)
  if st.opts.single_shot then return true end
  for _, kt in ipairs(st.stack) do
    if kt.single_shot then return true end
  end
  return false
end

local function pending(st) return st.count ~= nil or #st.path > 0 end

-- st with its derived fields (table, label, timeout) refreshed. A once-run
-- staying under after = "insert" idles out after after_timeout.
local function settle(st)
  st.table = st.stack[#st.stack]
  st.label = st.table.label
  local t = st.active and timeout_of(st) or nil
  if st.active and st.once and not (pending(st) and t) then
    t = st.stack[1].after_timeout or t
  end
  st.timeout = t
  return st
end

local function to_root(st)
  st.stack = { st.stack[1] }
  st.path = {}
  st.count = nil
  return st
end

-- a once-run's exit goes to insert; any other names no target (the driver
-- enters the mode's parent)
local function exit(st, actions)
  st.active = false
  actions[#actions + 1] = { kind = "exit", to = st.once and "insert" or nil }
  return st
end

-- keytable [, opts] -> the mode's first state.
-- opts: name (for signals), timeout (seconds), single_shot, undo (a stack to
-- carry over from the previous run), once (a once-run: see after).
-- state fields the driver and the chrome read: active, name, table (current
-- keytable), label, path (pending keys), count (pending count or nil),
-- timeout (seconds or nil: arm it after every step, call cancel when it fires),
-- once, undo and miss (true after a press nothing bound, at the root).
function M.start(keytable, opts)
  if type(keytable) ~= "table" then error("modal: keytable must be a table", 0) end
  opts = opts or {}
  if opts.timeout ~= nil and (type(opts.timeout) ~= "number" or opts.timeout <= 0) then
    error("modal: opts.timeout must be a positive number", 0)
  end
  validate_table(keytable, opts.name or "root", {})
  local undo = {}
  for i, u in ipairs(opts.undo or {}) do undo[i] = u end
  return settle({
    active = true, name = opts.name, opts = opts, once = opts.once or nil,
    stack = { keytable }, path = {}, count = nil, undo = undo, held = {},
  })
end

-- Escape and the timeout: drop the pending keys and count; with nothing
-- pending, leave the mode. -> state, actions
function M.cancel(st)
  if not st.active then error("modal: the mode has exited", 0) end
  st = copy(st)
  local actions = {}
  if pending(st) then to_root(st) else exit(st, actions) end
  return settle(st), actions
end

-- one resolved action entry -> actions; st moves back to the root or exits
local function fire(st, e, ctx, actions)
  if e.run == M.undo then
    local n = math.min(ctx.count or 1, #st.undo)
    local undo = copy(st.undo)
    for _ = 1, n do
      actions[#actions + 1] = { kind = "undo", fn = table.remove(undo) }
    end
    st.undo = undo
  else
    actions[#actions + 1] = { kind = "run", fn = e.run, ctx = ctx }
  end
  if e.exit or (single_shot(st) and not e.noexit) then return exit(st, actions) end
  if st.once then
    local after = st.stack[1].after
    if after == nil then return exit(st, actions) end
    if after == "normal" then st.once = nil end
  end
  return to_root(st)
end

-- releases match by the bare key, case-folded: Control may lift before x,
-- Shift before G (released as g). A shifted symbol (">") released after Shift
-- is reported as another keysym and doesn't match.
local function held_key(key) return key:lower() end

local function press(st, name, key, actions)
  -- Escape cancels (as the timeout does) unless the current table binds it,
  -- before "*" or the parent fallback can swallow it
  if key == "Escape" and st.table[name] == nil then
    if pending(st) then return to_root(st) end
    return exit(st, actions)
  end
  -- a bare modifier only builds a chord: "*", a broad pattern or the
  -- fallback must not see it, nor drop the pending keys or count
  if MODIFIER_KEYS[key] and st.table[name] == nil then return st end
  -- innermost table first; an unknown key drops to the parent and replays there
  while true do
    local e, caps = lookup(st.table, name)
    local root = #st.stack == 1
    -- a digit starts a count unless the root binds it; once a count has
    -- started every digit continues it (vim: 0 is a key, 10j a count)
    local digit = name:match("^%d$")
    if root and digit and (st.count or (e == nil and digit ~= "0")) then
      st.count = math.min((st.count or 0) * 10 + tonumber(digit), M.MAX_COUNT)
      return st
    end
    if e == nil then
      e, caps = st.table["*"], { name }
    end
    if e == nil then
      if root then
        st.miss = true -- nothing took the key: a replay stops (#281)
        if single_shot(st) then return exit(st, actions) end
        st.count = nil -- an unbound key ends the command, like vim's beep
        return st
      end
      table.remove(st.stack)
      table.remove(st.path)
      st.table = st.stack[#st.stack]
    else
      local n = normalize(e)
      if n.press or n.release then
        st.held = copy(st.held)
        st.held[held_key(key)] = n.release
        n = n.press
        if not n then return st end
      end
      if n.sub then
        st.stack = copy(st.stack)
        st.stack[#st.stack + 1] = n.sub
        st.path = copy(st.path)
        st.path[#st.path + 1] = name
        st.table = n.sub
        return st
      end
      local keys = copy(st.path)
      keys[#keys + 1] = name
      return fire(st, n, { key = name, keys = keys, count = st.count, captures = caps, label = n.label,
                           enters = n.enters }, actions)
    end
  end
end

-- (state, mods, key, event) -> state, actions. event is "press" or "release".
-- Each action is { kind = "run", fn, ctx = { key, keys, count, captures, label, enters } },
-- { kind = "undo", fn } or { kind = "exit" }. Run them in order; a run's
-- return value goes back through modal.record. The input state is not changed.
-- A release still held when the mode exits is dropped: the driver stops
-- feeding an exited state.
function M.feed(st, mods, key, event)
  if not st.active then error("modal: the mode has exited", 0) end
  st = copy(st)
  st.miss = nil
  local actions = {}
  local name = M.keyname(mods, key)
  if event == "release" then
    local e = st.held[held_key(key)]
    if e ~= nil then
      st.held = copy(st.held)
      st.held[held_key(key)] = nil
      -- a release runs in place: it doesn't end the pending command
      local ctx = { key = name, keys = { name }, captures = {}, label = e.label }
      actions[#actions + 1] = { kind = "run", fn = e.run, ctx = ctx }
      if e.exit then exit(st, actions) end
    end
    return settle(st), actions
  end
  if event ~= "press" then error(("modal: unknown event %s"):format(tostring(event)), 0) end
  st.stack = copy(st.stack)
  st.path = copy(st.path)
  return settle(press(st, name, key, actions)), actions
end

-- a run action's return value: a function is its undo and goes on the stack
function M.record(st, undo)
  if type(undo) ~= "function" then return st end
  st = copy(st)
  local u = copy(st.undo)
  u[#u + 1] = undo
  while #u > M.UNDO_DEPTH do table.remove(u, 1) end
  st.undo = u
  return st
end

-- does a table on the current stack bind keyname `name` exactly? (vimado/modes.lua
-- runs a global key in a mode only when not: the mode's own binding wins)
function M.binds(st, name)
  if RESERVED[name] then return false end
  for i = #st.stack, 1, -1 do
    if st.stack[i][name] ~= nil then return true end
  end
  return false
end

-- does keytable kt bind keyname `name` anywhere, root or sub-state? (a key
-- reserved in every mode must not hide one: vimado/init.lua's keyhint key)
function M.uses(kt, name)
  for k, v in pairs(kt) do
    if not RESERVED[k] then
      if k == name then return true end
      if type(v) == "table" and type(v[1]) ~= "function" and M.uses(v, name) then return true end
    end
  end
  return false
end

-- a keyname -> the (mods, key) that feed() turns back into it: "Control+w" ->
-- { "Control" }, "w"; "+" -> {}, "+"
function M.split(name)
  local mods, rest = {}, name
  while true do
    local m, tail = rest:match("^(%w+)%+(.+)$")
    if not m then break end
    mods[#mods + 1] = m
    rest = tail
  end
  return mods, rest
end

-- feed a key path (keynames) as presses -> state, every action in order.
-- An exited state stops the feed.
function M.feed_keys(st, names)
  local all = {}
  for _, name in ipairs(names) do
    if not st.active then break end
    local mods, key = M.split(name)
    local acts
    st, acts = M.feed(st, mods, key, "press")
    for _, a in ipairs(acts) do all[#all + 1] = a end
  end
  return st, all
end

-- a keyname as vim shows it: "Control+w" -> "^W", "Mod1+x" -> "M-x",
-- "Shift+space" -> "S-space"; other names as they are
function M.display(name)
  local c = name:match("^Control%+(.)$")
  if c then return "^" .. c:upper() end
  local a = name:match("^Mod1%+(.+)$")
  if a then return "M-" .. a end
  local sh = name:match("^Shift%+(.+)$")
  if sh then return "S-" .. sh end
  return name
end

-- the pending keys as typed, for the bar chip and keyhint: "3g", "^W", ""
function M.pending(st)
  local keys = {}
  for i, k in ipairs(st.path) do keys[i] = M.display(k) end
  return (st.count and tostring(st.count) or "") .. table.concat(keys)
end

-- an entry's doc / row (#272), or nil: a plain function has none
local function docs(e, field) return type(e) == "table" and e[field] or nil end

-- keytable -> { { key=, label=, sub=bool, doc=, row= }, ... } sorted by key, for
-- the keyhint and bin/gen-keys.lua; patterns list under their pattern and come
-- after the keys, in order
function M.help(kt)
  local out = {}
  for k, e in pairs(kt) do
    if not RESERVED[k] then
      local n = normalize(e)
      local p = n.press or n.release or n
      out[#out + 1] = { key = k, label = n.label or p.label, sub = p.sub ~= nil, doc = docs(e, "doc"),
                        row = docs(e, "row") }
    end
  end
  table.sort(out, function(a, b) return a.key < b.key end)
  for _, item in ipairs(kt.patterns or {}) do
    local n = normalize(pattern_entry(item))
    out[#out + 1] = { key = item[1], label = item.label or n.label, sub = n.sub ~= nil,
                      doc = item.doc or docs(item[2], "doc"), row = item.row or docs(item[2], "row") }
  end
  return out
end

return M
