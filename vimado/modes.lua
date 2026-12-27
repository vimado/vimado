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
-- Macros (#281, vimado/macros.lua): while recording, every press the grabber
-- gets is kept as its keyname (a global as its key path, normalised to the
-- root keys), and so is a global's path from insert (run_once) and a mode
-- palette row's keys; releases, bare modifiers and reserved keys are not.
-- A q at a mode's root stops (normal binds q as the q{reg} sub-state, so
-- it is caught here). macro_play replays one key at a time, re-entering
-- normal when a step left the mode; it stops with a toast at the first key
-- that nothing takes, whose action errs or returns modal.FAIL, at the
-- palette (its input isn't recorded) or past a cap, and waits while a
-- launch is armed (vimado/insert.busy) until "vimado::launch" says how it went.
-- Signal: awesome "vimado::macro" (chip text "rec @a", or nil when it stops).
--
-- Runtime module: nothing grabs or connects until setup() / enter().
local awful = require("awful")
local T = require("vimado.skin").t
local gears = require("gears")
local modal = require("vimado.modal")
local bindings = require("vimado.bindings")
local digitrow = require("vimado.digitrow")
local settings = require("vimado.settings")
local keymap = require("vimado.mcp.keymap")
local logring = require("vimado.mcp.logring")
local macros = require("vimado.macros")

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
local store = macros.new()  -- the macro registers (#281)
local rec                   -- the recording, or nil
local play                  -- the replay: { p (player), reg, key, from, once, feeding, failed, waiting }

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
           keys = keys, table = cur.table, once = cur.once or false, recording = rec and rec.reg or nil }
end

-- the registered modes, normal first, then by name: { { name, label, keytable } }
-- (the palette's `modes` section, #162)
function M.modes()
  local out = {}
  for name, m in pairs(registry) do
    if not m.opts.transient then
      out[#out + 1] = { name = name, label = m.keytable.label or name, keytable = m.keytable }
    end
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
-- visual mode's operators undo from normal), on_enter(info), on_exit(),
-- transient (a question an action asks, #595's close?: left out of modes()).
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
    if play and play.feeding and not play.failed and (not ok or ret == modal.FAIL) then
      play.failed = T(ok and "macro_why_nothing" or "macro_why_failed")
    end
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

-- ── macro recording (#281) ──────────────────────────────────────────────

local function macro_signal() awesome.emit_signal("vimado::macro", macros.chip(rec)) end

-- keys typed while recording; every typed key path also signals vimado::keys
-- (keys), which vimado/tutorrun counts against par (#271)
local function note(keys)
  awesome.emit_signal("vimado::keys", keys)
  if not rec then return end
  for _, k in ipairs(keys) do macros.push(rec, k) end
end

-- does this key path stop the recording? a lone q at the root of normal, or
-- of a mode that doesn't bind q itself (a global's q switches to normal)
local function stops(keys, global)
  if not (rec and #keys == 1 and keys[1] == "q") then return false end
  if not cur then return true end
  if modal.pending(cur) ~= "" then return false end
  return global or cur.name == "normal" or not modal.binds(cur, "q")
end

local function stop_recording()
  store = macros.finish(store, rec)
  log("macro @" .. rec.reg .. " recorded")
  rec = nil
  macro_signal()
  if cur then emit("state", M.info()) end
end

-- Ctrl+Shift hands the keyboard to a nested X window (Xephyr), which can't take
-- it while a mode grabs it, and the next keys would act on the windows here
local function hands_over(mods, key)
  local other = key:find("^Shift_") and "Control" or key:find("^Control_") and "Shift"
  if not other or modal.pending(cur) ~= "" then return false end
  local c = client.focus
  if not (c and c.class == "Xephyr") then return false end
  local held = {}
  for _, m in ipairs(mods) do held[m] = true end
  return held[other] and not (held.Mod1 or held.Mod4) or false
end

local function on_key(mods, key, event)
  if not cur then return end
  if event == "press" and hands_over(mods, key) then return M.exit() end
  local name = modal.keyname(mods, key)
  if event == "press" then
    local fn = reserved[name] or (name == "question" and reserved["?"])
    if fn then return protected(fn, M.info()) end
  end
  -- Escape always cancels, then leaves, whatever modifiers are held: it
  -- never passes through (mod+Escape is no global: last line is mod+BackSpace)
  if event == "press" and globals and key ~= "Escape" then
    local b = bindings.passthrough(globals, mods, key, awful.key.ignore_modifiers, digitrow.fold())
    if b and not modal.binds(cur, name) then
      local keys = b.mode == "normal" and b.keys or { name }
      if stops(keys, true) then return stop_recording() end
      note(keys)
      return pass(b)
    end
  end
  if event == "press" and not modal.modifier(key) then
    if stops({ name }) then return stop_recording() end
    note({ name })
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
  if stops(keys) then return stop_recording() end
  note(keys)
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

-- run `keys` in mode `name` from insert, once: the palette's `modes` rows
-- (#507). Keys that stop before a pattern leave the mode waiting for yours.
function M.run_in(name, keys)
  if name == "normal" then return M.run_once(keys) end
  if M.enter(name, { once = true }) and #keys > 0 then M.feed(keys, name) end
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
  if cur and (mode == nil or cur.name == mode) then
    note(keys)
    return apply(modal.feed_keys(cur, keys))
  end
  gears.debug.print_warning(("vimado: modal: %s is no longer running; %s not run"):format(
    tostring(mode), table.concat(keys, " ")))
end

-- one key tapped on the keyhint (#465): a reserved key (?, the hint key) runs
-- its function as on_key does, any other is fed to `mode` (feed's rule)
function M.press(name, mode)
  local fn = reserved[name] or (name == "question" and reserved["?"])
  if fn and cur and (mode == nil or cur.name == mode) then return protected(fn, M.info()) end
  return M.feed({ name }, mode)
end

-- pause the running mode's timeout (a once-run's after_timeout too) while
-- `who` holds the user's attention; unhold re-arms it from zero
function M.hold(who) holds[who] = true; stop_timer() end
function M.unhold(who)
  if not holds[who] then return end
  holds[who] = nil
  arm()
end

-- ── macro replay (#281) ─────────────────────────────────────────────────

-- q{a-z} / q{A-Z} (append): start recording; a replay can't record
function M.macro_record(letter)
  if play then return modal.FAIL end
  if rec then stop_recording() end
  rec = macros.record(letter)
  if not rec then return modal.FAIL end
  log("macro @" .. rec.reg .. " recording")
  macro_signal()
  if cur then emit("state", M.info()) end
end

local function toast(text) require("vimado.compat").notify{ title = T("t_macro"), text = text } end

-- the palette's opens so far, and is a launch armed? (both only when loaded:
-- a replay never loads them, the keys it feeds do)
local function palette_opens()
  local cp = package.loaded["vimado.cmdpalette"]
  return cp and cp.opened or 0
end
local function launch_busy()
  local ins = package.loaded["vimado.insert"]
  return ins and ins.busy and ins.busy() or false
end

local on_launch

-- the replay ends (err: why it stopped); the mode is put back as @ found it
local function finish(err)
  local p = play
  play = nil
  if on_launch then awesome.disconnect_signal("vimado::launch", on_launch); on_launch = nil end
  if err then
    local line = T("macro_stopped"):format(p.reg, macros.step(p.p), modal.display(p.key or "?"), err)
    log("macro " .. line)
    toast(line)
  end
  if p.once then
    M.exit()
  elseif p.from and not cur then
    M.enter(p.from)
  elseif not p.from and cur then
    M.exit()
  end
end

-- one replayed key, as on_key takes a press (no reserved keys: none is recorded)
local function feed_one(name)
  local mods, key = modal.split(name)
  if globals and key ~= "Escape" then
    local b = bindings.passthrough(globals, mods, key, awful.key.ignore_modifiers, digitrow.fold())
    if b and not modal.binds(cur, name) then return pass(b) end
  end
  local st, acts = modal.feed(cur, mods, key, "press")
  if st.miss then play.failed = T("macro_why_unbound") end
  apply(st, acts)
end

local step

-- a launch is armed: go on once its client is placed, stop when it isn't
local function wait()
  play.waiting = true
  on_launch = function(outcome)
    awesome.disconnect_signal("vimado::launch", on_launch)
    on_launch = nil
    if not play then return end
    play.waiting = false
    if outcome ~= "placed" then return finish(T("macro_why_launch")) end
    gears.timer.delayed_call(step)
  end
  awesome.connect_signal("vimado::launch", on_launch)
end

function step()
  while play and not play.waiting do
    local name, err = macros.next(play.p)
    if not name then return finish(err) end
    play.key = name
    if not cur and not M.enter("normal") then return finish(T("macro_why_grabbed")) end
    local opens = palette_opens()
    play.feeding = true
    feed_one(name)
    if not play then return end
    play.feeding = false
    if play.failed then return finish(play.failed) end
    if palette_opens() ~= opens then
      return finish(T("macro_why_palette"))
    end
    if launch_busy() then return wait() end
  end
end

-- @{a-z} / @@: replay a macro count times. Inside a replay (a nested @) its
-- keys go next, up to the depth cap. An empty register -> modal.FAIL.
function M.macro_play(letter, count)
  local reg = macros.resolve(store, letter)
  local keys = macros.get(store, reg)
  if not keys then
    toast(letter == "@" and T("macro_none") or T("macro_empty"):format(tostring(letter)))
    return modal.FAIL
  end
  store = macros.played(store, reg)
  if play then
    local ok, err = macros.splice(play.p, keys, count)
    if not ok then play.failed = err end
    return
  end
  play = { p = macros.player(keys, count), reg = reg, from = cur and cur.name, once = cur and cur.once }
  -- after the @ key's own action is done with the mode
  gears.timer.delayed_call(step)
end

-- the macro registers, for specs and persistence
function M.macros() return store end

-- the register recording into, or nil (the bar chip)
function M.macro_recording() return rec and rec.reg or nil end

-- name: a keyname ("?", "F1"); fn(info) runs on its press in every mode,
-- before the mode's own tables; nil frees it
function M.reserve(name, fn) reserved[name] = fn end

local keysym = bindings.keysym

-- the awful.key that enters `mode` on `combo` (config.modal.key), or nil
-- with a warning when the combo is already bound in one of `taken` (lists
-- of key objects or { modifiers, key } records, compared as
-- vimado/mcp/keymap.lua's list_keys does). A keysym the layout types with
-- Shift is bound as Shift + its key (de mod+; is mod+Shift+comma, #344);
-- at: bindings.level_combo's, read from the live keymap when nil.
function M.entry_key(combo, mode, taken, at)
  local mods, key = settings.key_combo(combo)
  if at == nil then at = digitrow.levels(key) end
  mods, key = bindings.level_combo(mods, key, at)
  local ignore = awful.key.ignore_modifiers
  local want = keymap.combo(mods, keysym(key), ignore)
  for _, set in ipairs(taken or {}) do
    for _, k in ipairs(set) do
      if keymap.combo(k.modifiers, keysym(k.key), ignore) == want then
        local knob = mode == "normal" and "modal.key" or ("modes." .. mode .. ".enter")
        gears.debug.print_warning(("vimado: %s %s is bound already; entry not bound"):format(knob, combo))
        return nil
      end
    end
  end
  return awful.key(mods, key, function() M.enter(mode) end,
    { description = "enter " .. mode .. " mode", group = "modal", vimado_entry = mode })
end

-- every awful.key adds a hotkeys record (somewm clones its data, so it is
-- found by vimado_entry): keep `mode`'s newest, or none when unbound
local function prune_entry_records(mode, keep)
  local hk = awful.key.hotkeys
  for i = #hk, 1, -1 do
    if hk[i].vimado_entry == mode then
      if keep then keep = false else table.remove(hk, i) end
    end
  end
end

-- entry_key, bound again whenever the layout changes (setxkbmap): ; moves
-- between levels. keys: the entry key bound now (in root.keys), or nil.
function M.follow_layout(keys, combo, mode, taken)
  local function id(ks) return ks and keymap.combo(ks[1].modifiers, ks[1].key) end
  digitrow.on_keys_changed(function()
    local new = M.entry_key(combo, mode, taken)
    prune_entry_records(mode, new ~= nil)
    if id(new) == id(keys) then return end
    require("vimado.compat").swap_root_keys(keys, new)
    keys = new
  end)
end

local connected = false

-- the macros survive awesome.restart() (#281): a 0600 file in the runtime
-- dir (gone at logout), tied to this awesome's pid as vimado/docstate's is
local function macro_path() return macros.path(os.getenv("XDG_RUNTIME_DIR"), os.getenv("DISPLAY")) end

local function own_pid()
  local f = io.open("/proc/self/stat", "r")
  if not f then return nil end
  local stat = f:read("l") or ""
  f:close()
  return tonumber(stat:match("^(%d+)"))
end

local function save_macros()
  local path = macro_path()
  if not path or next(store.macros) == nil then return end
  gears.filesystem.make_directories(path:match("^(.*)/"))
  local Gio = require("lgi").Gio
  local ok, err = pcall(function()
    assert(Gio.File.new_for_path(path):replace_contents(macros.encode(store, own_pid()), nil, false,
      Gio.FileCreateFlags.PRIVATE, nil))
  end)
  if not ok then gears.debug.print_warning("vimado: macros: can't keep them: " .. tostring(err)) end
end

-- read once and delete: a crash later must not bring them back
local function load_macros()
  local path = macro_path()
  local f = path and io.open(path, "r")
  if not f then return end
  local text = f:read("a")
  f:close()
  os.remove(path)
  local got, err = macros.decode(text, own_pid())
  if not got then return gears.debug.print_warning("vimado: macros: ignoring " .. path .. ": " .. tostring(err)) end
  store = got
end

-- leave the mode on restart and when a screen goes (a mode may hold per-screen
-- state); keep the macros across a restart; once per session
function M.setup()
  if connected then return end
  connected = true
  load_macros()
  awesome.connect_signal("exit", function(restart)
    M.exit()
    if rec then stop_recording() end
    if restart then save_macros() end
  end)
  screen.connect_signal("removed", function() M.exit() end)
end

return M
