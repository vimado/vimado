-- vimado/modes.lua — runs vimado/modal keytables on awful.keygrabber (#156, ADR 0011).
-- One mode runs at a time. A mode is registered by name with its keytable;
-- enter() starts it, and the automaton ends it: Escape from the root, the
-- keytable's timeout or an `exit = true` entry. A mode registered with a
-- `parent` then enters its parent (visual -> normal); exit() leaves outright.
--
-- Actions: an action may enter() another mode or exit(), but then its
-- returned undo is dropped: to leave after an undoable action use
-- `exit = true`. on_exit must not enter() (it errors): use `parent`. An entry
-- that spawns something grabbing the keyboard itself (a launcher_cmd such as
-- rofi, i3lock) needs `exit = true`, or it can't grab while the mode holds
-- the keyboard; vimado's own grabbers (cmdpalette, power) stack over the mode
-- and hand the keys back when they close.
--
-- Signal: awesome "vimado::modal" (event, info), for the bar chip, the keyhint
-- and MCP. event is "enter", "state" (the pending keys, count or sub-state
-- changed) or "exit". info is M.info() at that moment: { mode, mode_label
-- (the root keytable's label), label (the current table's), pending ("3g"),
-- count, keys (the pending sub-state keys), table (the current keytable: it
-- holds functions, so serialize it through modal.help) }; on "exit" it is
-- { mode } only. A switch emits the old mode's exit before the new enter.
--
-- Global keys (ADR 0014, 0016): mod+<key> is <key> in normal mode.
-- run_once(keys) feeds a global's key path to normal mode, as vivid's
-- run_once did: a path that completes an action runs it without a grab; a
-- prefix (mod+w, mod+t) enters normal mode as a once-run, which returns to
-- insert after one action unless the mode declares `after` (vimado/modal.lua).
-- A mode an action enters during a once-run inherits it.
-- The keygrabber holds the keyboard, so root keys don't fire while a mode
-- runs. set_globals(index) hands over vimado/bindings' index; a press whose
-- combo is a global runs it, unless a table on the current stack binds that
-- key exactly: the pending keys clear, then in normal mode the global is its
-- key; another mode is left for normal mode and the key fed there. Another
-- mode's own global (media's XF86 keys) runs as itself. Escape, with any
-- modifiers, never passes through: it is the way out of every mode.
-- reserve(name, fn): a key every mode hands to fn(info) before its own
-- tables, as Escape is reserved: ? opens the mode palette, the keyhint key.
--
-- Releases: awful.keygrabber (4.3) reports keysyms, not keycodes, so a
-- { press=, release= } entry matches its release by the case-folded keysym
-- (vimado/modal.lua). A shifted symbol (">") released after Shift arrives as
-- another keysym ("period") and its release entry doesn't run.
--
-- Runtime module: nothing grabs or connects until setup() / enter().
local awful = require("awful")
local gears = require("gears")
local modal = require("vimado.modal")
local bindings = require("vimado.bindings")
local settings = require("vimado.settings")
local keymap = require("vimado.mcp.keymap")
local logring = require("vimado.mcp.logring")

local M = {}

local registry = {}  -- name -> { keytable, opts, undo }
local cur            -- the running modal state, or nil
local globals        -- vimado/bindings index: combo -> binding
local grabber, timer
local exiting = false  -- inside an on_exit
local once_next = false  -- a direct run_once is running: an enter() is a once-run
local reserved = {}      -- keyname -> fn(info), before any mode's tables
-- bumped on every enter and exit: a batch of actions stops once one of them
-- switched or left the mode, so the rest don't run against a stale state
local run = 0

-- enter/exit lines only: the session log (stderr) and vimado_log over MCP.
-- Keys are not logged.
local function log(line)
  io.stderr:write("vimado: modal: ", line, "\n")
  logring.default:push("info", "modal", line)
end

local function protected(fn, ...)
  local ok, ret = xpcall(fn, debug.traceback, ...)
  if not ok then gears.debug.print_warning("vimado: modal: " .. tostring(ret)) end
  return ok, ret
end

local function emit(event, info) awesome.emit_signal("vimado::modal", event, info) end

local function stop_timer()
  if timer then timer:stop(); timer = nil end
end

-- the running mode as the chrome reads it, or nil
function M.info()
  if not cur then return nil end
  local keys = {}
  for i, k in ipairs(cur.path) do keys[i] = k end
  return { mode = cur.name, mode_label = registry[cur.name].keytable.label, label = cur.label, pending = modal.pending(cur), count = cur.count,
           keys = keys, table = cur.table, once = cur.once or false }
end

-- the registered modes, normal first, then by name: { { name, label, keytable } }
-- (the palette's `modes` section, #162)
function M.modes()
  local out = {}
  for name, m in pairs(registry) do
    out[#out + 1] = { name = name, label = m.keytable.label or name, keytable = m.keytable }
  end
  table.sort(out, function(a, b)
    if (a.name == "normal") ~= (b.name == "normal") then return a.name == "normal" end
    return a.name < b.name
  end)
  return out
end

-- name -> keytable [, opts]: timeout (seconds of no key before the pending
-- keys clear, then the mode exits), single_shot, parent (the mode the
-- automaton's exit returns to), share_undo (the undo stack is the parent's:
-- visual mode's operators undo from normal), on_enter(info), on_exit().
-- Registering again replaces the mode (the next enter() uses it).
-- fn(name, keytable): merges the user's mode_keys into a keytable as it
-- registers (vimado/init.lua, #288)
local user_keys
function M.set_user_keys(fn) user_keys = fn end

function M.register(name, keytable, opts)
  opts = opts or {}
  if user_keys then user_keys(name, keytable) end
  for _, k in ipairs({ "on_enter", "on_exit" }) do
    if opts[k] ~= nil and type(opts[k]) ~= "function" then
      error(("modes: %s: %s must be a function"):format(tostring(name), k), 2)
    end
  end
  if opts.parent ~= nil and (type(opts.parent) ~= "string" or opts.parent == name) then
    error(("modes: %s: parent must be another mode's name"):format(tostring(name)), 2)
  end
  -- fail at registration, not at the first mod+;
  modal.start(keytable, { name = name, timeout = opts.timeout, single_shot = opts.single_shot })
  registry[name] = { keytable = keytable, opts = opts, undo = registry[name] and registry[name].undo }
end

local arm, leave
-- who pauses the running mode's timeout (M.hold): a reserved UI the user is
-- reading, the mode palette or the key hint panel (#220)
local holds = {}

-- run one feed/cancel result: the actions in order, then signal and re-arm
local function apply(st, actions)
  local id, before = run, cur
  cur = st
  for _, a in ipairs(actions) do
    if a.kind == "exit" then leave(a.to); return end
    local ok, ret = protected(a.fn, a.ctx)
    if run ~= id then return end
    if ok and a.kind == "run" then cur = modal.record(cur, ret) end
  end
  if cur.table ~= before.table or modal.pending(cur) ~= modal.pending(before) then
    emit("state", M.info())
  end
  arm()
end

-- the automaton's timeout restarts on every key
function arm()
  stop_timer()
  if next(holds) or not (cur and cur.timeout) then return end
  local id = run
  timer = gears.timer.start_new(cur.timeout, function()
    timer = nil
    if cur and run == id then apply(modal.cancel(cur)) end
    return false
  end)
end

-- is the active xkb group a US layout? (bindings.grabbed folds mod+shift+!
-- to the tag key only there)
local function us_layout()
  if not (awesome.xkb_get_group_names and awesome.xkb_get_layout_group) then return false end
  local groups = require("vimado.xkb").groups(awesome.xkb_get_group_names())
  return groups[awesome.xkb_get_layout_group() + 1] == "us"
end

-- a global key pressed while the mode holds
local function pass(b)
  local own = b.mode ~= "normal"  -- another mode's own global (a system key)
  if own and b.exit then
    M.exit()
  elseif modal.pending(cur) ~= "" then
    apply(modal.cancel(cur))
  end
  if own then
    return protected(b.fn, { client = client.focus, keys = b.keys, captures = {}, global = true })
  end
  if not cur then return end
  if cur.name ~= "normal" then
    local once = cur.once
    M.exit()
    if once then return M.run_once(b.keys) end
    if not M.enter("normal") then return end
  end
  apply(modal.feed_keys(cur, b.keys))
end

local function on_key(mods, key, event)
  if not cur then return end
  if event == "press" then
    local name = modal.keyname(mods, key)
    local fn = reserved[name] or (name == "question" and reserved["?"])
    if fn then return protected(fn, M.info()) end
  end
  -- Escape always cancels, then leaves, whatever modifiers are held: it
  -- never passes through (mod+Escape is no global: last line is mod+BackSpace)
  if event == "press" and globals and key ~= "Escape" then
    local b = globals[bindings.grabbed(mods, key, awful.key.ignore_modifiers, us_layout())]
    if b and not modal.binds(cur, modal.keyname(mods, key)) then return pass(b) end
  end
  apply(modal.feed(cur, mods, key, event))
end

-- the global keys to run while a mode holds: bindings.index(...) or nil
function M.set_globals(index) globals = index end

-- leave the running mode outright (restart, screen removal, an action)
function M.exit()
  if not cur then return end
  local name = cur.name
  local m = registry[name]
  local owner = m.opts.share_undo and registry[m.opts.parent] or m
  owner.undo = cur.undo
  run = run + 1
  cur = nil
  stop_timer()
  if grabber then awful.keygrabber.stop(grabber); grabber = nil end
  log("exit " .. name)
  -- signal first: whatever on_exit does comes after the exit
  emit("exit", { mode = name })
  if m.opts.on_exit then
    exiting = true
    protected(m.opts.on_exit)
    exiting = false
  end
end

-- the automaton's exit: back to the parent mode, if any
-- (to = "insert": a once-run's exit goes back to insert)
function leave(to)
  local parent = to ~= "insert" and registry[cur.name].opts.parent or nil
  M.exit()
  if parent then M.enter(parent) end
end

-- start mode `name`, leaving the running one first. opts: state (a modal
-- state to run instead of a fresh one: run_once's fed prefix), once. A mode
-- entered during a once-run is a once-run too.
-- -> true, or false (warned) when the keyboard can't be grabbed
function M.enter(name, opts)
  opts = opts or {}
  if exiting then error("modes: on_exit must not enter(); register a parent instead", 2) end
  local m = registry[name]
  if not m then error(("modes: no mode %q"):format(tostring(name)), 2) end
  if m.opts.parent and not registry[m.opts.parent] then
    error(("modes: %s: no parent mode %q"):format(name, m.opts.parent), 2)
  end
  local once = opts.once or once_next or (cur ~= nil and cur.once) or nil
  M.exit()
  run = run + 1
  cur = opts.state or modal.start(m.keytable, { name = name, timeout = m.opts.timeout,
                                  single_shot = m.opts.single_shot, once = once,
                                  undo = (m.opts.share_undo and registry[m.opts.parent] or m).undo })
  -- the entry key's own releases reach the grabber too; modal drops releases
  -- it holds no entry for. The grab fails while another client holds the
  -- keyboard (rofi, i3lock): awful has queued on_key by then, so unqueue it,
  -- or every later awful.keygrabber.run would wait behind it
  local ok, err = pcall(awful.keygrabber.run, on_key)
  if not ok then
    pcall(awful.keygrabber.stop, on_key)
    cur = nil
    run = run + 1
    gears.debug.print_warning(("vimado: modal: %s not entered: %s"):format(name, tostring(err)))
    return false
  end
  grabber = on_key
  log("enter " .. name)
  local id = run
  if m.opts.on_enter then protected(m.opts.on_enter, M.info()) end
  if run ~= id then return true end
  emit("enter", M.info())
  arm()
  return true
end

-- feed a global's key path to normal mode (vivid's run_once, ADR 0016).
-- In a mode, the passthrough rule above. From insert: a path that completes
-- an action runs it here, with no grab (its undo goes on normal's stack); a
-- prefix enters normal mode as a once-run holding the fed keys.
-- ctx: fields for the actions (client: the client a client key got)
function M.run_once(keys, ctx)
  if cur then return pass({ mode = "normal", keys = keys }) end
  local m = registry.normal
  if not m then error("modes: run_once needs the normal mode registered", 2) end
  local st, acts = modal.feed_keys(modal.start(m.keytable, { name = "normal", timeout = m.opts.timeout,
                                                            once = true, undo = m.undo }), keys)
  if st.active then
    if M.enter("normal", { state = st }) then apply(cur, acts) end
    return
  end
  once_next = true
  for _, a in ipairs(acts) do
    if a.kind ~= "exit" then
      local c = a.ctx or {}
      for k, v in pairs(ctx or {}) do if c[k] == nil then c[k] = v end end
      local ok, ret = protected(a.fn, c)
      if ok and a.kind == "run" then st = modal.record(st, ret) end
    end
  end
  once_next = false
  m.undo = st.undo
end

-- put an undo on normal's stack from outside the modes: a change made after
-- its key left the mode (the insert keys' picker, #282). Into the running
-- state when that is normal's stack, so the mode's exit doesn't drop it.
function M.record_undo(fn)
  local m = registry.normal
  if not m then error("modes: record_undo needs the normal mode registered", 2) end
  local owner = cur and registry[cur.name]
  if owner and owner.opts.share_undo then owner = registry[owner.opts.parent] end
  if owner == m then
    cur = modal.record(cur, fn)
  else
    m.undo = modal.record({ undo = m.undo or {} }, fn).undo
  end
end

-- feed keynames to the running mode as if typed (the mode palette's rows,
-- #220). mode: the mode they were picked in; when it is gone (left by a
-- timeout or a signal while the palette was up) they are dropped, warned
function M.feed(keys, mode)
  if cur and (mode == nil or cur.name == mode) then return apply(modal.feed_keys(cur, keys)) end
  gears.debug.print_warning(("vimado: modal: %s is no longer running; %s not run"):format(
    tostring(mode), table.concat(keys, " ")))
end

-- pause the running mode's timeout (a once-run's after_timeout too) while
-- `who` holds the user's attention; unhold re-arms it from zero
function M.hold(who) holds[who] = true; stop_timer() end
function M.unhold(who)
  if not holds[who] then return end
  holds[who] = nil
  arm()
end

-- name: a keyname ("?", "F1"); fn(info) runs on its press in every mode,
-- before the mode's own tables; nil frees it
function M.reserve(name, fn) reserved[name] = fn end

local keysym = bindings.keysym

-- the awful.key that enters `mode` on `combo` (config.modal.key), or nil
-- with a warning when the combo is already bound in one of `taken` (lists
-- of key objects or { modifiers, key } records, compared as
-- vimado/mcp/keymap.lua's list_keys does)
function M.entry_key(combo, mode, taken)
  local mods, key = settings.key_combo(combo)
  local ignore = awful.key.ignore_modifiers
  local want = keymap.combo(mods, keysym(key), ignore)
  for _, set in ipairs(taken or {}) do
    for _, k in ipairs(set) do
      if keymap.combo(k.modifiers, keysym(k.key), ignore) == want then
        gears.debug.print_warning(("vimado: modal.key %s is bound already; modal entry not bound"):format(combo))
        return nil
      end
    end
  end
  return awful.key(mods, key, function() M.enter(mode) end,
    { description = "enter " .. mode .. " mode", group = "modal" })
end

local connected = false

-- leave the mode on restart and when a screen goes (a mode may hold per-screen
-- state); once per session
function M.setup()
  if connected then return end
  connected = true
  awesome.connect_signal("exit", function() M.exit() end)
  screen.connect_signal("removed", function() M.exit() end)
end

return M
